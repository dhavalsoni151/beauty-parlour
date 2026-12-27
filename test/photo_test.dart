import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/photo.dart';
import 'package:beauty_parlour/core/services/backup_files.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:beauty_parlour/features/visits/visit_detail_screen.dart';
import 'package:beauty_parlour/shared/widgets/photos.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

final _dao = PhotoDao();

class _FakePicker extends PhotoPicker {
  final Directory folder;
  _FakePicker(this.folder);

  @override
  Future<File?> pick({required bool camera}) async => _picture(folder);
}

File _picture(Directory folder) =>
    File('assets/images/logo.png').copySync('${folder.path}/picked.jpg');

void main() {
  final folder = useTestDatabase();

  /// A visit of a customer who agreed, with a photo before and one after.
  Future<int> addPhotos() async {
    final visit = await addBill();
    await _dao.giveConsent(1);
    await _dao.addToVisit(visit, PhotoKind.before, _picture(folder()));
    await _dao.addToVisit(visit, PhotoKind.after, _picture(folder()));
    return visit;
  }

  Future<List<String>> stored() async {
    final directory = await PhotoDao.folder();
    return directory.existsSync()
        ? [for (final f in directory.listSync()) f.uri.pathSegments.last]
        : [];
  }

  Future<File> backup() async => BackupFiles(temporary: () async => folder()).write(
      DateTime(2026, 1, 2, 3, 4), jsonEncode(await BackupService().exportAllData()),
      photos: await _dao.getFiles());

  Future<void> restore(File file) async {
    final data = jsonDecode(await BackupFiles.readData(file)) as Map<String, dynamic>;
    await BackupFiles.restorePhotos(file);
    await BackupService().importData(data);
  }

  test('nothing is kept until the customer agrees', () async {
    final visit = await addBill();
    await expectLater(_dao.addToVisit(visit, PhotoKind.before, _picture(folder())),
        throwsA(isA<BillException>()));
    expect(await stored(), isEmpty);
    await _dao.giveConsent(1);
    await _dao.addToVisit(visit, PhotoKind.before, _picture(folder()));
    final photo = (await _dao.getForCustomer(1)).single;
    expect((photo.kind, photo.visitId, photo.file.existsSync()), (PhotoKind.before, visit, true));
    expect(PhotoDao.isValidName(photo.fileName), isTrue);
  });

  test('deleting removes the picture too, and withdrawing removes all', () async {
    final visit = await addPhotos();
    await _dao.delete((await _dao.getForVisit(visit)).first);
    expect(await stored(), hasLength(1));
    await _dao.withdrawConsent(1);
    expect(await stored(), isEmpty);
    expect(await _dao.getForVisit(visit), isEmpty);
    expect(await _dao.getConsent(1), isNull);
  });

  test('a backup with photos brings them back on another phone', () async {
    final visit = await addPhotos();
    final file = await backup();
    expect(file.path, endsWith('.zip'));
    final directory = await PhotoDao.folder();
    directory.deleteSync(recursive: true);
    final db = await AppDatabase.instance.database;
    await db.delete('photos');

    await restore(file);
    final photos = await _dao.getForVisit(visit);
    expect([for (final p in photos) p.kind], [PhotoKind.before, PhotoKind.after]);
    expect(photos.first.file.readAsBytesSync(),
        File('assets/images/logo.png').readAsBytesSync());
    expect(await _dao.getConsent(1), isNotNull);
  });

  test('without photos a backup is still JSON', () async {
    await addBill();
    final file = await backup();
    expect(file.path, endsWith('.json'));
    await restore(file);
    expect(await VisitDao().get(1), isNotNull);
  });

  test('a file that is no backup, or a damaged one, is refused', () async {
    await addPhotos();
    final file = await backup();
    final half = File('${folder().path}/half.zip')
      ..writeAsBytesSync(file.readAsBytesSync().take(5000).toList());
    await expectLater(BackupFiles.readData(half), throwsA(anything));
    final other = File('${folder().path}/other.zip');
    final bytes = utf8.encode('x');
    final zip = ZipFileEncoder()..create(other.path);
    zip.addArchiveFile(ArchiveFile('photos/../../beauty_parlour.db', bytes.length, bytes));
    await zip.close();
    await expectLater(BackupFiles.readData(other), throwsFormatException);
    final before = await stored();
    await BackupFiles.restorePhotos(other);
    expect(await stored(), before, reason: 'only pictures the app could have made');
  });

  test('pictures nothing uses are removed, except those an undo needs', () async {
    await addPhotos();
    final names = await stored();
    final copy = File('${folder().path}/copy.json')
      ..writeAsStringSync(jsonEncode(await BackupService().exportAllData()));
    final db = await AppDatabase.instance.database;
    await db.delete('photos');
    await _dao.deleteUnused(() async => [copy]);
    expect(await stored(), unorderedEquals(names));
    await _dao.deleteUnused(() async => []);
    expect(await stored(), isEmpty);
  });

  test('version 29 gets photos', () async {
    await addBill();
    final db = await AppDatabase.instance.database;
    await db.execute('DROP TABLE photos');
    await db.execute('ALTER TABLE customers DROP COLUMN photo_consent_date');
    await db.execute('PRAGMA user_version = 29');
    await AppDatabase.instance.close();
    await _dao.giveConsent(1);
    await _dao.addToVisit(1, PhotoKind.after, _picture(folder()));
    expect(await _dao.getForVisit(1), hasLength(1));
  });

  testWidgets('adding a photo asks the customer once', (tester) async {
    PhotoPicker.instance = _FakePicker(folder());
    addTearDown(() => PhotoPicker.instance = const PhotoPicker());
    await tester.runAsync(addBill);
    await openScreen(tester, const VisitDetailScreen(visitId: 1));
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await settleApp(tester);
    }

    await tap(find.text('Add').first);
    await tap(find.text('No'));
    expect(find.text('Take a Photo'), findsNothing);
    await tap(find.text('Add').first);
    await tap(find.text('They Agree'));
    await tap(find.text('Take a Photo'));
    expect(find.byType(PhotoTile), findsOneWidget);
    await tap(find.text('Add').last);
    await tap(find.text('Choose From This Phone'));
    expect(find.byType(PhotoTile), findsNWidgets(2));
    await tester.runAsync(() async {
      expect([for (final p in await _dao.getForVisit(1)) p.kind],
          [PhotoKind.before, PhotoKind.after]);
      expect(File('${folder().path}/picked.jpg').existsSync(), isFalse);
      expect(await SettingsDao().getSetting(PhotoPicker.waitingFor), isNull);
    });

    await tap(find.byType(PhotoTile).first);
    await tap(find.byTooltip('Delete photo'));
    await tap(find.text('Delete'));
    expect(find.byType(PhotoTile), findsOneWidget);
  });

  testWidgets('the profile compares them, and can delete them all', (tester) async {
    await tester.runAsync(addPhotos);
    await openScreen(tester, const CustomerProfileScreen(customerId: 1));
    await tester.scrollUntilVisible(find.text('Delete All Photos'), 300);
    await tester.pumpAndSettle();
    expect(find.byType(PhotoTile), findsNWidgets(2));
    await tester.tap(find.text('Delete All Photos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete All'));
    await settleApp(tester);
    expect(find.byType(PhotoTile), findsNothing);
    await tester.runAsync(() async => expect(await stored(), isEmpty));
  });
}
