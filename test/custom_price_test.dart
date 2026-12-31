import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/booking.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/package_models.dart';
import 'package:beauty_parlour/features/appointments/appointment_form_screen.dart';
import 'package:beauty_parlour/features/customers/custom_prices_screen.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/shared/widgets/service_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

/// What a bill charges [customer] for a service that normally costs [normal].
Future<double> priceFor(int customer, int service, double normal) async =>
    (BillDraft()..useCustomPrices(await CustomPriceDao().getPricesFor(customer))).priceOf(
      Service(id: service, categoryId: 1, name: '', defaultPrice: normal, createdDate: billDate),
    );

void main() {
  useTestDatabase();

  test('customer then lowest group then normal price is resolved', () async {
    final customer = await CustomerDao().insert(
      Customer(name: 'Asha', createdDate: '2026-01-01T10:00:00.000'),
    );
    final vip = await CustomerGroupDao().save('VIP');
    final bridal = await CustomerGroupDao().save('Bridal');
    await CustomerGroupDao().setMember(vip, customer, true);
    await CustomerGroupDao().setMember(bridal, customer, true);

    final category = await CategoryDao().insert(
      Category(name: 'Hair', createdDate: '2026-01-01T10:00:00.000'),
    );
    final service = await ServiceDao().insert(
      Service(
        categoryId: category,
        name: 'Cut',
        defaultPrice: 500,
        createdDate: '2026-01-01T10:00:00.000',
      ),
    );
    final prices = CustomPriceDao();

    expect(
      await priceFor(customer, service, 500),
      500,
    );

    await prices.saveGroupPrice(
      groupId: vip,
      serviceId: service,
      customPrice: 450,
    );
    await prices.saveGroupPrice(
      groupId: bridal,
      serviceId: service,
      customPrice: 425,
    );
    expect(
      await priceFor(customer, service, 500),
      425,
    );

    await prices.saveCustomerPrice(
      customerId: customer,
      serviceId: service,
      customPrice: 400,
    );
    expect(
      await priceFor(customer, service, 500),
      400,
    );

    await prices.deleteCustomerPrice(customer, service);
    expect(await prices.getCustomerPrices(customer), isEmpty);
    expect(await prices.getPricesFor(customer), {service: 425});

    await prices.deleteGroupPrice(vip, service);
    await prices.deleteGroupPrice(bridal, service);
    expect(
      await priceFor(customer, service, 499.4),
      499,
    );
  });

  test('zero and negative customer prices are handled correctly', () async {
    final customer = await CustomerDao().insert(
      Customer(name: 'Asha', createdDate: '2026-01-01T10:00:00.000'),
    );
    final category = await CategoryDao().insert(
      Category(name: 'Hair', createdDate: '2026-01-01T10:00:00.000'),
    );
    final service = await ServiceDao().insert(
      Service(
        categoryId: category,
        name: 'Cut',
        defaultPrice: 500,
        createdDate: '2026-01-01T10:00:00.000',
      ),
    );
    final prices = CustomPriceDao();

    await prices.saveCustomerPrice(
      customerId: customer,
      serviceId: service,
      customPrice: 0,
    );
    expect(
      await priceFor(customer, service, 500),
      0,
    );
    await expectLater(
      prices.saveCustomerPrice(
        customerId: customer,
        serviceId: service,
        customPrice: -1,
      ),
      throwsArgumentError,
    );
  });

  test(
    'billing uses custom prices but packages keep their bundle price',
    () async {
      final customer = await CustomerDao().insert(
        Customer(name: 'Asha', createdDate: '2026-01-01T10:00:00.000'),
      );
      final category = await CategoryDao().insert(
        Category(name: 'Hair', createdDate: '2026-01-01T10:00:00.000'),
      );
      final service = await ServiceDao().insert(
        Service(
          categoryId: category,
          name: 'Cut',
          defaultPrice: 500,
          createdDate: '2026-01-01T10:00:00.000',
        ),
      );
      final serviceModel = await ServiceDao().get(service);
      await CustomPriceDao().saveCustomerPrice(
        customerId: customer,
        serviceId: service,
        customPrice: 400,
      );

      final custom = await CustomPriceDao().getPricesFor(customer);
      final draft = BillDraft()..useCustomPrices(custom);
      draft.toggle(serviceModel!);
      expect(draft.lines.single.price, 400);
      draft.remove(draft.lines.single);

      final package = Package(
        id: 1,
        name: 'Bridal',
        packagePrice: 300,
        startDate: '2026-01-01',
        expiryDate: '2026-12-31',
        createdDate: '2026-01-01T10:00:00.000',
        services: [
          PackageService(
            packageId: 1,
            serviceId: service,
            categoryId: category,
            categoryNameSnapshot: 'Hair',
            serviceNameSnapshot: 'Cut',
            normalPrice: 500,
            packageServiceAmount: 300,
          ),
        ],
      );
      draft.applyPackage(package);
      draft.useCustomPrices(custom);
      expect(draft.lines.single.price, 300);
    },
  );

  group('prices', () {
    /// Books Cut, which normally costs 200, for Asha at [price]. With [event]
    /// it is part of a bridal booking, whose price was agreed.
    Future<int> book(double price, {required bool event}) async {
      await addParlourData();
      final booking = event
          ? await BookingDao().save(
              const Booking(customerId: 1, name: 'Wedding', createdDate: billDate),
            )
          : null;
      return AppointmentDao().insert(
        Appointment(
          customerId: 1,
          serviceId: 1,
          categoryId: 1,
          serviceNameSnapshot: 'Cut',
          appointmentDate: '2026-01-15',
          startTime: '10:00',
          bookingId: booking,
          eventName: event ? 'Trial' : null,
          createdDate: billDate,
        ),
        services: [
          AppointmentService(
            appointmentId: 0,
            serviceId: 1,
            categoryId: 1,
            categoryNameSnapshot: 'Hair',
            serviceNameSnapshot: 'Cut',
            price: price,
            total: price,
          ),
        ],
      );
    }

    Set<double> billed(WidgetTester tester) => {
      for (final row in tester.widgetList<ServiceSelectRow>(find.byType(ServiceSelectRow)))
        if (row.service.name == 'Cut') ?row.amount,
    };

    for (final (event, booked, special, expected) in [
      (true, 150.0, null, 150.0),
      (true, 150.0, 120, 150.0), // agreed, so the special price doesn't apply
      (false, 150.0, null, 150.0), // the price has gone up since
      (false, 200.0, 120, 120.0), // the special price was saved since
    ]) {
      testWidgets('booked at $booked, event: $event, special: $special', (tester) async {
        late int id;
        await tester.runAsync(() async {
          id = await book(booked, event: event);
          if (special != null) {
            await CustomPriceDao()
                .saveCustomerPrice(customerId: 1, serviceId: 1, customPrice: special);
          }
        });
        await openScreen(tester, NewVisitScreen(fromAppointmentId: id));
        expect(billed(tester), {expected});
      });
    }

    testWidgets('closing the price window keeps the price, Remove removes it', (tester) async {
      Future<Map<int, int>?> saved() =>
          tester.runAsync(() => CustomPriceDao().getCustomerPrices(1));
      await tester.runAsync(() async {
        await addParlourData();
        await CustomPriceDao().saveCustomerPrice(customerId: 1, serviceId: 1, customPrice: 120);
      });
      await openScreen(tester, const CustomPricesScreen.customer(1));
      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '99.5');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a whole rupee amount of 0 or more.'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await settleApp(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(await saved(), {1: 120});

      await tester.tap(find.text('Cut'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove'));
      await settleApp(tester);
      expect(await saved(), isEmpty);
    });

    test('a typed price stays, the others follow the customer', () async {
      await addParlourData();
      final cut = (await ServiceDao().get(1))!;
      final colour = (await ServiceDao().get(2))!;
      final bill = BillDraft()
        ..useCustomPrices({1: 120, 2: 700})
        ..toggle(cut)
        ..toggle(colour);
      bill.lines.first.price = 170;
      bill.useCustomPrices({1: 120, 2: 700});
      expect([for (final l in bill.lines) l.price], [170, 700]);
      bill.useCustomPrices(const {});
      expect([for (final l in bill.lines) l.price], [170, 800]);
    });

    testWidgets('a service chosen for an appointment is ticked at once', (tester) async {
      await tester.runAsync(() async {
        await addParlourData();
        await CustomPriceDao().saveCustomerPrice(customerId: 1, serviceId: 1, customPrice: 120);
      });
      await openScreen(tester, const AppointmentFormScreen(preselectedCustomerId: 1));
      await tester.tap(find.text('Add Service'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cut').last);
      await tester.pump();
      expect(billed(tester), {120});
    });

    for (final keep in [true, false]) {
      testWidgets('a typed price is kept for the customer: $keep', (tester) async {
        await openNewVisit(tester);
        await tester.tap(find.text('Asha'));
        await settleApp(tester);
        await chooseService(tester, 'Cut');
        await continueToPayment(tester);
        expect(find.text('Save for the next bills of Asha'), findsNothing);
        await tester.pageBack();
        await settleApp(tester);
        await tester.enterText(find.widgetWithText(TextField, '200').first, '170');
        await continueToPayment(tester);
        expect(find.text('Cut ₹170'), findsOneWidget);
        if (keep) await tester.tap(find.text('Save for the next bills of Asha'));
        await tester.pump();
        await tester.tap(find.text('Save Bill'));
        await settleApp(tester);
        expect(find.text('Bill Saved'), findsOneWidget);
        expect(await tester.runAsync(() => CustomPriceDao().getPricesFor(1)),
            keep ? {1: 170} : isEmpty);
      });
    }

    test('agreed prices and saved bills are not offered to be kept', () async {
      await addParlourData();
      final cut = (await ServiceDao().get(1))!;
      final bill = BillDraft()..toggle(cut);
      bill.lines.single.price = 170;
      expect(bill.typedPrices, hasLength(1));
      expect(BillDraft.fromJson((bill..keepPrices = true).toJson()).keepPrices, isTrue);
      bill.arePricesAgreed = true;
      expect(bill.typedPrices, isEmpty);
    });
  });
}
