import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Gives each test its own empty SQLite database in a temporary folder.
/// Call once at the top of `main()`; returns a getter for that folder.
Directory Function() useTestDatabase() {
  late Directory dir;
  setUp(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    dir = await Directory.systemTemp.createTemp('beauty_parlour_test_');
    await databaseFactory.setDatabasesPath(dir.path);
  });
  tearDown(() async {
    await AppDatabase.instance.close();
    await dir.delete(recursive: true);
  });
  return () => dir;
}
