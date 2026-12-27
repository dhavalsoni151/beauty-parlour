import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/photo.dart';
import '../app_database.dart';
import 'db_exceptions.dart';

/// Photos of visits and expenses. The pictures are files in the app's private
/// folder, where the gallery and other apps can't see them; the database only
/// has their names. A name is never used twice, so a restore can't replace one
/// picture with another.
///
/// A customer must agree before a photo of them is kept.
class PhotoDao {
  static final _validName = RegExp(r'^[0-9]{10,20}_[0-9]{1,10}\.jpg$');

  /// Whether a name from a backup is one the app could have made, so that a
  /// file can't be written anywhere else.
  static bool isValidName(String name) => _validName.hasMatch(name);

  static Future<Directory> folder() async => Directory(p.join(
      await getDatabasesPath(), AppDatabase.instance.isDemo ? 'demo_photos' : 'photos'));

  Future<List<Photo>> getForVisit(int visitId) => _get('f.visit_id = ?', visitId);
  Future<List<Photo>> getForExpense(int expenseId) => _get('f.expense_id = ?', expenseId);

  /// Those of every visit of the customer, latest visit first.
  Future<List<Photo>> getForCustomer(int customerId) => _get('v.customer_id = ?', customerId);

  Future<List<Photo>> _get(String where, int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT f.*, v.visit_date FROM photos f LEFT JOIN visits v ON v.id = f.visit_id
      WHERE $where ORDER BY v.visit_date DESC, v.id DESC, f.id
    ''', [id]);
    final directory = await folder();
    return [for (final r in rows) Photo.fromMap(r, directory)];
  }

  /// Keeps a copy of [picture] with a visit. Throws and keeps nothing when the
  /// customer hasn't agreed.
  Future<void> addToVisit(int visitId, PhotoKind kind, File picture) async {
    final db = await AppDatabase.instance.database;
    final agreed = await db.rawQuery('''
      SELECT 1 FROM visits v JOIN customers c ON c.id = v.customer_id
      WHERE v.id = ? AND c.photo_consent_date IS NOT NULL
    ''', [visitId]);
    if (agreed.isEmpty) {
      throw BillException(tr('The customer has not agreed to photos yet.'));
    }
    await _add(picture, {'visit_id': visitId, 'kind': kind.name});
  }

  Future<void> addToExpense(int expenseId, File picture) =>
      _add(picture, {'expense_id': expenseId, 'kind': PhotoKind.bill.name});

  Future<void> _add(File picture, Map<String, Object?> values) async {
    final db = await AppDatabase.instance.database;
    final directory = await folder();
    await directory.create(recursive: true);
    final now = DateTime.now();
    final name = '${now.microsecondsSinceEpoch}_${Random().nextInt(1 << 30)}.jpg';
    final copy = await picture.copy(p.join(directory.path, name));
    try {
      await db.insert('photos',
          {...values, 'file_name': name, 'created_date': now.toIso8601String()});
    } catch (_) {
      await _deleteFile(copy);
      rethrow;
    }
  }

  Future<void> delete(Photo photo) async {
    if (photo.id case final id?) {
      final db = await AppDatabase.instance.database;
      await db.delete('photos', where: 'id = ?', whereArgs: [id]);
    }
    await _deleteFile(photo.file);
  }

  /// Deletes the pictures of [photos] whose rows are already gone.
  static Future<void> deleteFiles(Iterable<Photo> photos) async {
    for (final photo in photos) {
      await _deleteFile(photo.file);
    }
  }

  /// A picture that can't be deleted now is found by [deleteUnused] later.
  static Future<void> _deleteFile(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (e) {
      debugPrint('Deleting a photo failed: $e');
    }
  }

  // ── Consent ──────────────────────────────────────────────────────────────

  /// When the customer agreed to photos, or null if they haven't.
  Future<DateTime?> getConsent(int customerId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('customers',
        columns: ['photo_consent_date'], where: 'id = ?', whereArgs: [customerId]);
    return DateTime.tryParse(rows.firstOrNull?['photo_consent_date'] as String? ?? '');
  }

  Future<void> giveConsent(int customerId) async {
    final db = await AppDatabase.instance.database;
    await db.update('customers', {'photo_consent_date': DateTime.now().toIso8601String()},
        where: 'id = ?', whereArgs: [customerId]);
  }

  /// Deletes every photo of the customer. New ones need them to agree again.
  Future<void> withdrawConsent(int customerId) async {
    final photos = await getForCustomer(customerId);
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.update('customers', {'photo_consent_date': null},
          where: 'id = ?', whereArgs: [customerId]);
      await txn.rawDelete('''
        DELETE FROM photos WHERE visit_id IN (SELECT id FROM visits WHERE customer_id = ?)
      ''', [customerId]);
    });
    await deleteFiles(photos);
  }

  // ── Files ────────────────────────────────────────────────────────────────

  /// The pictures to put in a backup.
  Future<List<File>> getFiles() async {
    final db = await AppDatabase.instance.database;
    final directory = await folder();
    return [
      for (final r in await db.query('photos', columns: ['file_name']))
        if (File(p.join(directory.path, r['file_name'] as String)) case final file
            when await file.exists())
          file,
    ];
  }

  /// Deletes pictures that nothing uses, such as those a restore replaced. The
  /// ones named in [safetyCopies] stay, because that restore can be undone.
  Future<void> deleteUnused(Future<List<File>> Function() safetyCopies) async {
    final directory = await folder();
    if (!await directory.exists()) return;
    final db = await AppDatabase.instance.database;
    final used = {
      for (final r in await db.query('photos', columns: ['file_name'])) r['file_name'],
    };
    final unused = [
      await for (final f in directory.list())
        if (f is File && !used.contains(p.basename(f.path))) f,
    ];
    if (unused.isEmpty) return;
    final copies = [for (final f in await safetyCopies()) await f.readAsString()];
    for (final file in unused) {
      final name = p.basename(file.path);
      if (!copies.any((text) => text.contains(name))) await _deleteFile(file);
    }
  }
}
