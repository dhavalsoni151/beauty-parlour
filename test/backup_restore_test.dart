import 'dart:convert';
import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/services/notification_service.dart';
import 'package:beauty_parlour/core/services/safety_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_database.dart';

const _created = '2026-01-01T10:00:00.000';

Future<int> _addCustomer(String name) =>
    CustomerDao().insert(Customer(name: name, createdDate: _created));

Future<List<String>> _customerNames() async =>
    (await CustomerDao().getAll(activeOnly: false)).map((c) => c.name).toList();

/// Export through JSON, exactly as a file on disk would be read back.
Future<Map<String, dynamic>> _exportAsFile() async =>
    jsonDecode(jsonEncode(await BackupService().exportAllData()))
        as Map<String, dynamic>;

/// The format written by the first version of the app (schema version 1).
Map<String, dynamic> _version1Backup() => {
      'version': 1,
      'exported_at': _created,
      'settings': [
        {'key': 'parlour_name', 'value': 'Old Parlour'}
      ],
      'customers': [
        {'id': 1, 'name': 'Old Customer', 'created_date': _created, 'is_active': 1}
      ],
      'categories': [
        {'id': 1, 'name': 'Rica Wax', 'is_active': 1, 'display_order': 0, 'created_date': _created}
      ],
      'services': [
        {'id': 1, 'category_id': 1, 'name': 'Full Arms', 'default_price': 300.0, 'is_active': 1, 'created_date': _created}
      ],
      'visits': [
        {'id': 1, 'customer_id': 1, 'visit_date': _created, 'subtotal': 300.0, 'final_total': 300.0, 'total_paid': 300.0, 'payment_status': 'PAID', 'created_date': _created}
      ],
      'visit_services': [
        {'id': 1, 'visit_id': 1, 'service_id': 1, 'category_name_snapshot': 'Rica Wax', 'service_name_snapshot': 'Full Arms', 'price': 300.0, 'quantity': 1, 'total': 300.0}
      ],
      'payments': [
        {'id': 1, 'visit_id': 1, 'payment_date': _created, 'amount': 300.0, 'payment_method': 'CASH'}
      ],
      'write_offs': [],
      'expense_categories': [],
      'expenses': [],
    };

class _FakeNotifications extends Fake implements NotificationService {
  final log = <String>[];

  @override
  Future<void> cancelAll() async => log.add('cancelAll');

  @override
  Future<void> scheduleAppointmentReminder(Appointment appointment) async =>
      log.add('schedule ${appointment.id}');
}

void main() {
  final tempDir = useTestDatabase();

  test('a new database saves and returns a customer', () async {
    await _addCustomer('Asha');
    expect(await _customerNames(), ['Asha']);
  });

  group('invalid files leave existing data unchanged', () {
    Future<void> expectRejected(Map<String, dynamic> file, String message) async {
      await _addCustomer('Asha');
      await expectLater(
        BackupService().importData(file),
        throwsA(isA<BackupException>()
            .having((e) => e.message, 'message', contains(message))),
      );
      expect(await _customerNames(), ['Asha']);
    }

    test('unrelated JSON', () => expectRejected({'hello': 'world'}, 'not a Beauty Parlour backup'));
    test('empty object', () => expectRejected({}, 'not a Beauty Parlour backup'));
    test('missing section', () async {
      await expectRejected(_version1Backup()..remove('payments'), 'Missing: payments');
    });
    test('damaged section', () async {
      await expectRejected(_version1Backup()..['visits'] = 'oops', '"visits" section');
    });
    test('no records', () async {
      await expectRejected(await _exportAsFile(), 'empty');
    });
    test('newer schema version', () async {
      await expectRejected(
          _version1Backup()..['schemaVersion'] = AppDatabase.schemaVersion + 1, 'newer version');
    });
    test('old online format', () async {
      await expectRejected(_version1Backup()..['format'] = 'firestore-v1', 'online version');
    });

    test('a row that fails halfway through is rolled back', () async {
      await _addCustomer('Asha');
      final file = await _exportAsFile();
      (file['customers'] as List).add({'id': 2, 'no_such_column': 1});
      await expectLater(BackupService().importData(file), throwsA(anything));
      expect(await _customerNames(), ['Asha']);
    });
  });

  test('JSON that is not an object is rejected', () {
    expect(() => BackupService.validate([1, 2]), throwsA(isA<BackupException>()));
  });

  test('a current backup restores all of its data', () async {
    await _addCustomer('Asha');
    await SettingsDao().setSetting('parlour_name', 'My Parlour');
    final file = await _exportAsFile();
    await _addCustomer('Added Later');

    await BackupService().importData(file);

    expect(await _customerNames(), ['Asha']);
    expect(await SettingsDao().getSetting('parlour_name'), 'My Parlour');
    expect(await SettingsDao().getSetting('last_backup_at'), file['exported_at']);
  });

  test('a version 1 backup is converted and restored', () async {
    final report = await BackupService().importData(_version1Backup());

    expect(await _customerNames(), ['Old Customer']);
    expect(report.financialMatches, isTrue);
    final service = (await ServiceDao().getServices()).single;
    expect(service.categoryName, 'Wax');
    expect(service.serviceTypeName, 'Rica Wax');
  });

  group('safety copy', () {
    SafetyBackupService service() =>
        SafetyBackupService(baseDirectory: () async => tempDir());

    test('undoing a restore brings back the previous data', () async {
      await _addCustomer('Asha');
      await SettingsDao().setSetting('last_backup_at', _created);
      await service().save();
      await BackupService().importData(_version1Backup()..['exported_at'] = '2025-05-05T00:00:00.000');
      expect(await _customerNames(), ['Old Customer']);

      final copy = await service().latest();
      await BackupService().importData(
          jsonDecode(await copy!.readAsString()) as Map<String, dynamic>,
          fromSafetyCopy: true);

      expect(await _customerNames(), ['Asha']);
      expect(await SettingsDao().getSetting('last_backup_at'), _created);
    });

    test('nothing is saved when there is no data', () async {
      expect(await service().save(), isNull);
      expect(await service().latest(), isNull);
    });

    test('only the newest copies are kept', () async {
      await _addCustomer('Asha');
      File? last;
      for (var i = 0; i < SafetyBackupService.keep + 2; i++) {
        last = await service().save();
      }
      expect(last!.parent.listSync(), hasLength(SafetyBackupService.keep));
      expect((await service().latest())!.path, last.path);
    });

    test('a copy that cannot be written throws', () async {
      await _addCustomer('Asha');
      final notAFolder = File('${tempDir().path}/file')..writeAsStringSync('x');
      final broken = SafetyBackupService(baseDirectory: () async => Directory(notAFolder.path));
      await expectLater(broken.save(), throwsA(isA<FileSystemException>()));
    });
  });

  test('reminders are rescheduled only for upcoming pending appointments', () async {
    final customerId = await _addCustomer('Asha');
    Future<int> book(DateTime day, AppointmentStatus status) => AppointmentDao().insert(
          Appointment(
            customerId: customerId,
            serviceNameSnapshot: 'Facial',
            appointmentDate: day.toIso8601String().substring(0, 10),
            startTime: '10:00',
            status: status,
            reminderMinutesBefore: 30,
            createdDate: _created,
          ),
        );
    final now = DateTime.now();
    await book(now.subtract(const Duration(days: 2)), AppointmentStatus.pending);
    await book(now.add(const Duration(days: 2)), AppointmentStatus.cancelled);
    final upcoming = await book(now.add(const Duration(days: 2)), AppointmentStatus.pending);

    final notifications = _FakeNotifications();
    await AppointmentProvider(notifications: notifications).rescheduleAllReminders();

    expect(notifications.log, ['cancelAll', 'schedule $upcoming']);

    // At every start only those still to come are set again, so a reminder
    // that is showing stays.
    notifications.log.clear();
    await AppointmentProvider(notifications: notifications)
        .restoreReminders(now: DateTime(now.year, now.month, now.day + 2, 9, 45));
    expect(notifications.log, isEmpty);
    await AppointmentProvider(notifications: notifications).restoreReminders();
    expect(notifications.log, ['schedule $upcoming']);
  });
}
