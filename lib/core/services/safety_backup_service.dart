import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database.dart';

/// Keeps a private copy of the current data before every restore, so a restore
/// can be undone. The newest [keep] copies are kept in app storage.
class SafetyBackupService {
  SafetyBackupService({Future<Directory> Function()? baseDirectory})
      : _baseDirectory = baseDirectory ?? getApplicationDocumentsDirectory;

  static const int keep = 3;
  static const String _prefix = 'before_restore_';

  final Future<Directory> Function() _baseDirectory;
  final _backup = BackupService();

  Future<Directory> _directory() async =>
      Directory(p.join((await _baseDirectory()).path, 'safety_backups'));

  /// Saves the current data. Returns null when there are no records to save.
  /// Throws if the copy cannot be written or read back, in which case the
  /// restore must not go ahead.
  Future<File?> save() async {
    if (!await _backup.hasRecords()) return null;
    final dir = await _directory();
    await dir.create(recursive: true);

    final stamp = DateTime.now().microsecondsSinceEpoch;
    final file = File(p.join(dir.path, '$_prefix$stamp.json'));
    await file.writeAsString(jsonEncode(await _backup.exportAllData()),
        flush: true);
    BackupService.validate(jsonDecode(await file.readAsString()));

    for (final old in (await _list()).skip(keep)) {
      await old.delete();
    }
    return file;
  }

  /// The most recent copy, or null if no restore has replaced any data yet.
  Future<File?> latest() async {
    final files = await _list();
    return files.isEmpty ? null : files.first;
  }

  /// Every copy, newest first.
  Future<List<File>> all() => _list();

  /// Newest first. The timestamps in the names all have the same length, so
  /// sorting by name sorts by time.
  Future<List<File>> _list() async {
    final dir = await _directory();
    if (!await dir.exists()) return [];
    final files = await dir
        .list()
        .where((e) => e is File && p.basename(e.path).startsWith(_prefix))
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }
}
