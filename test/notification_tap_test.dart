import 'package:beauty_parlour/app.dart';
import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/app_lock_provider.dart';
import 'package:beauty_parlour/core/providers/appointment_provider.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/customer_provider.dart';
import 'package:beauty_parlour/core/providers/dashboard_provider.dart';
import 'package:beauty_parlour/core/providers/expense_provider.dart';
import 'package:beauty_parlour/core/providers/package_provider.dart';
import 'package:beauty_parlour/core/providers/reminder_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/providers/visit_provider.dart';
import 'package:beauty_parlour/core/services/notification_service.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:beauty_parlour/features/security/pin_lock_screen.dart';
import 'package:beauty_parlour/features/splash/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/test_database.dart';

void main() {
  useTestDatabase();

  group('the notification service', () {
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    setUp(AndroidFlutterLocalNotificationsPlugin.registerWith);
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    /// Imitates the phone, where [payload] is that of the notification that
    /// started the app, if any.
    void phone({String? payload}) =>
        messenger.setMockMethodCallHandler(channel, (call) async => switch (call.method) {
              'getNotificationAppLaunchDetails' => {
                  'notificationLaunchedApp': payload != null,
                  'notificationResponse': {
                    'notificationId': 7,
                    'payload': payload,
                    'notificationResponseType': 0,
                  },
                },
              'initialize' => true,
              // Fails, so the service has to set itself up again next time.
              'createNotificationChannel' => throw PlatformException(code: 'denied'),
              _ => null,
            });

    test('reports the notification that started the app, once', () async {
      phone(payload: 'appointment:7');
      final service = NotificationService.forTest();
      await service.initialize();
      expect(service.tappedAppointment.value, 7);

      service.tappedAppointment.value = null;
      await service.initialize();
      expect(service.tappedAppointment.value, isNull);
    });

    test('asks for nothing until a reminder is wanted', () async {
      final asked = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method.startsWith('request')) asked.add(call.method);
        return call.method == 'initialize' ? true : null;
      });
      final service = NotificationService.forTest();
      await service.initialize();
      expect(asked, isEmpty);
      await service.askToNotify();
      expect(asked, ['requestNotificationsPermission']);
    });

    test('reports nothing after a normal start', () async {
      phone();
      final service = NotificationService.forTest();
      await service.initialize();
      expect(service.tappedAppointment.value, isNull);
    });

    test('reports a tap while the app is running', () async {
      phone();
      final service = NotificationService.forTest();
      await service.initialize();
      for (final (payload, expected) in [('something else', null), ('appointment:8', 8)]) {
        await messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(MethodCall('didReceiveNotificationResponse', {
            'notificationId': 8,
            'payload': payload,
            'notificationResponseType': 0,
          })),
          (_) {},
        );
        expect(service.tappedAppointment.value, expected);
      }
    });
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 2)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  final tapped = NotificationService.instance.tappedAppointment;
  tearDown(() => tapped.value = null);

  late AppLockProvider lock;
  Future<int> addAppointment(WidgetTester tester) async => (await tester.runAsync(() async {
        final customer = await CustomerDao()
            .insert(const Customer(name: 'Asha', createdDate: billDate));
        return AppointmentDao().insert(Appointment(
          customerId: customer,
          serviceNameSnapshot: 'Cut',
          appointmentDate: '2026-01-20',
          startTime: '10:30',
          createdDate: billDate,
        ));
      }))!;

  Future<void> startApp(WidgetTester tester, {bool pin = false}) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final settings = SettingsProvider();
    lock = AppLockProvider();
    await tester.runAsync(() async {
      if (pin) await settings.setPin('1234');
      await settings.loadSettings();
    });
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: lock),
        ChangeNotifierProvider(create: (_) => CustomerProvider()),
        ChangeNotifierProvider(create: (_) => CategoryProvider()),
        ChangeNotifierProvider(create: (_) => ServiceProvider()),
        ChangeNotifierProvider(create: (_) => VisitProvider()),
        ChangeNotifierProvider(create: (_) => AppointmentProvider()),
        ChangeNotifierProvider(create: (_) => ExpenseProvider()),
        ChangeNotifierProvider(create: (_) => PackageProvider()),
        ChangeNotifierProvider(create: (_) => ReminderProvider()),
        ChangeNotifierProvider(create: (_) => DashboardProvider()),
      ],
      child: BeautyParlourApp(key: UniqueKey()),
    ));
  }

  final screen = find.byType(AppointmentScreen);

  // The app's router outlives a test, so everything that depends on where the
  // app is happens in one test, in the order a user would do it.
  testWidgets('a tapped appointment opens after the splash screen and the PIN', (tester) async {
    final id = await addAppointment(tester);
    tapped.value = id;
    await startApp(tester, pin: true);
    await settle(tester);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(screen, findsNothing);

    expect(find.byType(PinLockScreen), findsOneWidget);

    lock.unlock();
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(tapped.value, id, reason: 'the splash screen would replace it');

    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(find.byType(SplashScreen), findsNothing);
    expect(screen, findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    expect(tapped.value, isNull);

    // Tapping again with the appointment already open changes nothing.
    tapped.value = id;
    await settle(tester);
    expect(screen, findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(screen, findsNothing);

    // Locked again in the background.
    lock.lock();
    tapped.value = id;
    await settle(tester);
    expect(screen, findsNothing);
    lock.unlock();
    await settle(tester);
    expect(screen, findsOneWidget);

    // It follows changes, and says so when the appointment is gone.
    final provider = tester.element(screen).read<AppointmentProvider>();
    await tester.runAsync(() => AppointmentDao().updateStatus(id, AppointmentStatus.cancelled));
    provider.loadUpcomingAppointments();
    await settle(tester);
    expect(find.byIcon(Icons.more_vert_rounded), findsNothing);
    tapped.value = 99;
    await settle(tester);
    expect(find.text('Appointment Not Found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
