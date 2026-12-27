import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database.dart';

/// Backup files the app writes in order to share them. The real copy is
/// wherever the user sent it, so ours are temporary and are removed later:
/// they hold every customer's details.
///
/// Without photos a backup is one JSON file. With photos it is a zip file with
/// that JSON as [_dataName] and the pictures under [_photoFolder].
class BackupFiles {
  BackupFiles({
    Future<Directory> Function()? temporary,
    Future<Directory> Function()? documents,
  })  : _temporary = temporary ?? getTemporaryDirectory,
        _documents = documents ?? getApplicationDocumentsDirectory;

  static const _prefix = 'beauty_parlour_backup_';
  static const _dataName = 'data.json';
  static const _photoFolder = 'photos/';

  /// The kinds of file a restore can read.
  static const extensions = ['json', 'zip'];

  /// The receiving app may still be reading a file that was just shared.
  static const _keepFor = Duration(hours: 1);

  final Future<Directory> Function() _temporary;

  /// Older versions left every backup here.
  final Future<Directory> Function() _documents;

  Future<File> write(DateTime at, String json, {List<File> photos = const []}) async {
    String two(int n) => n.toString().padLeft(2, '0');
    final name = '$_prefix${at.year}${two(at.month)}${two(at.day)}'
        '_${two(at.hour)}${two(at.minute)}';
    final path = p.join((await _temporary()).path, name);
    if (photos.isEmpty) return File('$path.json').writeAsString(json, flush: true);
    // One picture at a time, because all of them may not fit in memory.
    final zip = ZipFileEncoder()..create('$path.zip');
    final data = utf8.encode(json);
    zip.addArchiveFile(ArchiveFile(_dataName, data.length, data));
    for (final photo in photos) {
      // Pictures are compressed already.
      await zip.addFile(
          photo, '$_photoFolder${p.basename(photo.path)}', ZipFileEncoder.STORE);
    }
    await zip.close();
    return File('$path.zip');
  }

  /// The JSON in a backup [file] of either kind. Throws a [FormatException] for
  /// a file that is neither.
  static Future<String> readData(File file) async {
    if (!await _isZip(file)) return file.readAsString();
    return _inZip(file, (archive) {
      final data = archive.findFile(_dataName);
      if (data == null) throw const FormatException('No data in the backup');
      return utf8.decode(data.content as List<int>);
    });
  }

  /// Puts the pictures in a backup [file] into the app's folder. Those already
  /// there stay as they are.
  static Future<void> restorePhotos(File file) async {
    if (!await _isZip(file)) return;
    final folder = await PhotoDao.folder();
    await folder.create(recursive: true);
    await _inZip(file, (archive) async {
      for (final entry in archive.files) {
        if (!entry.isFile || !entry.name.startsWith(_photoFolder)) continue;
        final name = entry.name.substring(_photoFolder.length);
        final target = File(p.join(folder.path, name));
        if (!PhotoDao.isValidName(name) || await target.exists()) continue;
        await target.writeAsBytes(entry.content as List<int>, flush: true);
        entry.clear();
      }
    });
  }

  static Future<bool> _isZip(File file) async {
    final start = await file.openRead(0, 2).expand((bytes) => bytes).toList();
    return start.length == 2 && start[0] == 0x50 && start[1] == 0x4B; // PK
  }

  static Future<T> _inZip<T>(File file, FutureOr<T> Function(Archive archive) read) async {
    final input = InputFileStream(file.path);
    try {
      return await read(ZipDecoder().decodeBuffer(input));
    } on ArchiveException catch (e) {
      throw FormatException('Damaged backup: ${e.message}');
    } finally {
      await input.close();
    }
  }

  Future<void> deleteOld({DateTime? now}) async {
    final limit = (now ?? DateTime.now()).subtract(_keepFor);
    for (final directory in [await _temporary(), await _documents()]) {
      if (!await directory.exists()) continue;
      await for (final entry in directory.list()) {
        final name = p.basename(entry.path);
        if (entry is File &&
            name.startsWith(_prefix) &&
            extensions.any((e) => name.endsWith('.$e')) &&
            (await entry.lastModified()).isBefore(limit)) {
          await entry.delete();
        }
      }
    }
  }
}
