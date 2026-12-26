import 'dart:async';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/waiting_entry.dart';
import 'package:beauty_parlour/features/appointments/appointments_screen.dart';
import 'package:beauty_parlour/features/appointments/waiting_list_screen.dart';
import 'package:beauty_parlour/features/customers/customer_profile_screen.dart';
import 'package:beauty_parlour/features/services/services_screen.dart';
import 'package:beauty_parlour/shared/widgets/load_and_save.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

class _Loader extends StatefulWidget {
  const _Loader();

  @override
  State<_Loader> createState() => _LoaderState();
}

class _LoaderState extends State<_Loader> with LoadsData {
  Completer<String> next = Completer();
  String text = '';

  Future<void> load({bool keepOld = true}) {
    next = Completer();
    return loadData(() async => text = await next.future, keepOld: keepOld);
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) => whenLoaded(() => Text(text));
}

void main() {
  group('while loading', () {
    testWidgets('rows are shown first, and old content stays during a refresh', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: _Loader())));
      final state = tester.state<_LoaderState>(find.byType(_Loader));
      expect(find.byType(LoadingRows), findsOneWidget);
      state.next.complete('first');
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);

      state.load();
      await tester.pumpAndSettle();
      expect(find.text('first'), findsOneWidget);
      expect(find.byType(LoadingRows), findsNothing);
      state.next.complete('second');
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);

      state.load(keepOld: false);
      await tester.pumpAndSettle();
      expect(find.text('second'), findsNothing);
      state.next.completeError('disk error');
      await tester.pumpAndSettle();
      expect(find.text('Could Not Load'), findsOneWidget);
    });
  });

  testWidgets('a new message replaces the one before it', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    final context = tester.element(find.byType(SizedBox).first);
    showMessage(context, 'One', undo: () async => throw 'disk error');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('That could not be undone. Please try again.'), findsOneWidget);
    showMessage(context, 'Two');
    showMessage(context, 'Three');
    await tester.pumpAndSettle();
    expect(find.text('Two'), findsNothing);
    expect(find.text('Three'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 8));
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('nothing moves when the phone has animations off', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: _Loader())));
    tester.state<_LoaderState>(find.byType(_Loader)).next.complete('here');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final fade = tester.widget<FadeTransition>(
        find.ancestor(of: find.text('here'), matching: find.byType(FadeTransition)).first);
    expect(fade.opacity.value, 1);
  });

  group('Undo', () {
    useTestDatabase();

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await settleApp(tester);
    }

    testWidgets('brings back a hidden customer', (tester) async {
      final id = (await tester.runAsync(addBillCustomer))!;
      Future<bool> isActive() async =>
          (await tester.runAsync(() => CustomerDao().get(id)))!.isActive;
      await openScreen(tester, CustomerProfileScreen(customerId: id));
      await tap(tester, find.byType(PopupMenuButton<void>).first);
      await tap(tester, find.text('Deactivate Customer'));
      expect(await isActive(), isFalse);
      await tap(tester, find.text('Undo'));
      expect(await isActive(), isTrue);
    });

    testWidgets('offers a service again', (tester) async {
      await tester.runAsync(addParlourData);
      Future<bool> isActive() async => (await tester.runAsync(() => ServiceDao().getServices(activeOnly: false)))!
          .firstWhere((s) => s.name == 'Facial')
          .isActive;
      await openScreen(tester, const ServicesScreen());
      final row = find.ancestor(of: find.text('Facial'), matching: find.byType(Row)).first;
      await tap(tester,
          find.descendant(of: row, matching: find.byType(PopupMenuButton<void>)).first);
      await tap(tester, find.text('Deactivate'));
      expect(await isActive(), isFalse);
      await tap(tester, find.text('Undo'));
      expect(await isActive(), isTrue);
    });

    testWidgets('puts back an entry on the waiting list, with its services', (tester) async {
      await tester.runAsync(() async {
        await addParlourData();
        final facial = (await ServiceDao().getServices()).firstWhere((s) => s.name == 'Facial');
        await WaitingListDao().save(WaitingEntry(
          customerId: 1,
          fromDate: '2030-01-01',
          toDate: '2030-01-05',
          createdDate: billDate,
          services: {facial.id!: 'Facial'},
        ));
      });
      Future<List<WaitingEntry>> entries() async =>
          (await tester.runAsync(() => WaitingListDao().getAll()))!;
      await openScreen(tester, const WaitingListScreen());
      await tap(tester, find.byType(PopupMenuButton<VoidCallback>));
      await tap(tester, find.text('Remove'));
      expect(await entries(), isEmpty);
      await tap(tester, find.text('Undo'));
      expect((await entries()).single.services.values, ['Facial']);
      expect(find.text('Asha'), findsOneWidget);
    });

    testWidgets('makes a missed appointment pending again', (tester) async {
      await tester.runAsync(() async {
        await addParlourData();
        await AppointmentDao().insert(Appointment(
            customerId: 1,
            appointmentDate: '2030-01-01',
            serviceNameSnapshot: 'Cut',
            startTime: '10:00',
            createdDate: billDate));
      });
      Future<AppointmentStatus> status() async =>
          (await tester.runAsync(() => AppointmentDao().getAll()))!.single.status;
      await openScreen(tester, const AppointmentScreen(appointmentId: 1));
      await tap(tester, find.byType(PopupMenuButton<String>));
      await tap(tester, find.text('Mark Not Attended'));
      expect(await status(), AppointmentStatus.notAttended);
      await tap(tester, find.text('Undo'));
      expect(await status(), AppointmentStatus.pending);
    });
  });
}
