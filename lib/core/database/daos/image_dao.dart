import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../app_database.dart';

/// The few images the parlour uploads. They are kept in the database, as text,
/// so that backups include them.
class ImageDao {
  static const logo = 'logo';
  static const paymentCode = 'payment_code';

  Future<Map<String, Uint8List>> getAll() async {
    final db = await AppDatabase.instance.database;
    return {
      for (final row in await db.query('images'))
        row['name'] as String: base64Decode(row['data'] as String),
    };
  }

  Future<void> save(String name, Uint8List bytes) async {
    final db = await AppDatabase.instance.database;
    await db.insert('images', {'name': name, 'data': base64Encode(bytes)},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String name) async {
    final db = await AppDatabase.instance.database;
    await db.delete('images', where: 'name = ?', whereArgs: [name]);
  }
}
