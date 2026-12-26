import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Backup files the app writes in order to share them. The real copy is
/// wherever the user sent it, so ours are temporary and are removed later:
/// they hold every customer's details.
class BackupFiles {
  BackupFiles({
    Future<Directory> Function()? temporary,
    Future<Directory> Function()? documents,
  })  : _temporary = temporary ?? getTemporaryDirectory,
        _documents = documents ?? getApplicationDocumentsDirectory;

  static const _prefix = 'beauty_parlour_backup_';

  /// The receiving app may still be reading a file that was just shared.
  static const _keepFor = Duration(hours: 1);

  final Future<Directory> Function() _temporary;

  /// Older versions left every backup here.
  final Future<Directory> Function() _documents;

  Future<File> write(DateTime at, String json) async {
    String two(int n) => n.toString().padLeft(2, '0');
    final name = '$_prefix${at.year}${two(at.month)}${two(at.day)}'
        '_${two(at.hour)}${two(at.minute)}.json';
    final file = File(p.join((await _temporary()).path, name));
    return file.writeAsString(json, flush: true);
  }

  Future<void> deleteOld({DateTime? now}) async {
    final limit = (now ?? DateTime.now()).subtract(_keepFor);
    for (final directory in [await _temporary(), await _documents()]) {
      if (!await directory.exists()) continue;
      await for (final entry in directory.list()) {
        final name = p.basename(entry.path);
        if (entry is File &&
            name.startsWith(_prefix) &&
            name.endsWith('.json') &&
            (await entry.lastModified()).isBefore(limit)) {
          await entry.delete();
        }
      }
    }
  }
}
