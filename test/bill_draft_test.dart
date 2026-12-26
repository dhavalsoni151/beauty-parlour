import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/package_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter_test/flutter_test.dart';

const _date = '2026-01-15T10:00:00.000';

Service _service(int id, double price) => Service(
    id: id, categoryId: 1, name: 'S$id', defaultPrice: price, categoryName: 'Hair', createdDate: _date);

Package _package({double amount = 150}) => Package(
      id: 9,
      name: 'Bridal',
      packagePrice: amount,
      startDate: '2026-01-01',
      expiryDate: '2026-12-31',
      createdDate: _date,
      services: [
        PackageService(
          packageId: 9,
          serviceId: 1,
          categoryNameSnapshot: 'Hair',
          serviceNameSnapshot: 'S1',
          normalPrice: 200,
          packageServiceAmount: amount,
        ),
      ],
    );

Visit _save(BillDraft bill, {Package? package}) {
  final visit =
      bill.toVisit(customerId: 1, visitDate: _date, createdDate: _date, validPackage: package);
  visit.services = [for (final line in bill.lines) line.toVisitService(_date)];
  return visit;
}

extension on BillDraft {
  void pay(double amount) => setPaid(payments.first, amount);
}

void main() {
  test('services are added at their price in whole rupees, and removed', () {
    final bill = BillDraft()..toggle(_service(1, 199.5));
    expect(bill.total, 200);
    bill.toggle(_service(1, 199.5));
    expect(bill.lines, isEmpty);
  });

  test('changing the kind of discount clears it', () {
    final bill = BillDraft()
      ..toggle(_service(1, 1000))
      ..setDiscount(50);
    expect([bill.discountAmount, bill.total], [50, 950]);
    bill.setDiscountType(DiscountType.percent);
    expect(bill.total, 1000);
    bill.setDiscount(12.5);
    expect(bill.total, 875);
  });

  test('a payment follows the total', () {
    final bill = BillDraft()
      ..toggle(_service(1, 1000))
      ..toggle(_service(2, 500));
    expect(bill.status, PaymentStatus.pending);
    bill.pay(600);
    expect([bill.pending, bill.status], [900, PaymentStatus.partiallyPaid]);
    bill.pay(9999);
    expect([bill.paid, bill.pending, bill.status], [1500, 0, PaymentStatus.paid]);
  });

  test('what is saved never exceeds a bill that became smaller', () {
    final bill = BillDraft()
      ..toggle(_service(1, 1000))
      ..toggle(_service(2, 500))
      ..pay(1500);
    bill.toggle(_service(1, 1000));
    expect(_save(bill).totalPaid, 500);

    final discounted = BillDraft()
      ..toggle(_service(1, 1000))
      ..toggle(_service(2, 500))
      ..setDiscount(800)
      ..toggle(_service(1, 1000));
    final visit = _save(discounted);
    expect([visit.discountValue, visit.discountAmount, visit.finalTotal], [500, 500, 0]);
  });

  test('several payments never exceed the bill, and use each method once', () {
    final bill = BillDraft()..toggle(_service(1, 1000));
    expect(bill.canSplit, isFalse);
    bill.pay(400);
    expect(bill.canSplit, isTrue);
    bill.split();
    final second = bill.payments.last;
    expect(second.method, PaymentMethod.upi);
    expect(bill.methodsFor(second), isNot(contains(PaymentMethod.cash)));
    expect(bill.methodsFor(bill.payments.first), isNot(contains(PaymentMethod.upi)));
    bill.setPaid(second, 9999);
    expect([second.amount, bill.paid, bill.status], [600, 1000, PaymentStatus.paid]);
    expect(bill.canSplit, isFalse);
    bill.pay(500);
    expect(bill.payments.first.amount, 400);
  });

  test('several payments still match a bill that became smaller', () {
    final bill = BillDraft()
      ..toggle(_service(1, 1000))
      ..toggle(_service(2, 500))
      ..pay(300)
      ..split();
    bill.setPaid(bill.payments.last, 1200);
    bill.toggle(_service(1, 1000));
    List<double> amounts() => [for (final p in bill.toPayments(_date)) p.amount];
    expect(amounts(), [300, 200]);
    expect(_save(bill).totalPaid, 500);
    bill.setDiscount(300);
    expect(amounts(), [200]);
    expect(_save(bill).totalPaid, 200);
  });

  test('another package replaces the first, and leaves other services', () {
    final bill = BillDraft()
      ..toggle(_service(2, 500))
      ..applyPackage(_package())
      ..applyPackage(_package(amount: 120));
    expect(bill.lines.map((l) => l.price), [500, 120]);
    final visit = _save(bill, package: bill.package);
    expect([visit.packageNormalTotal, visit.packagePrice, visit.packageDiscount], [200, 120, 80]);

    bill.toggle(_service(1, 200)); // came with the package
    expect(bill.lines.single.service.id, 2);
    expect(bill.package, isNull);
  });

  test('editing keeps the notes, the payment and the package as saved', () {
    final bill = BillDraft()
      ..applyPackage(_package())
      ..pay(100);
    final map = _save(bill, package: bill.package).toMap()
      ..['id'] = 5
      ..['notes'] = 'Bring photo';
    final saved = Visit.fromMap(map)..services = _save(bill).services;

    final edit = BillDraft.edit(saved);
    expect(edit.package!.normalTotal, 200);
    edit.toggle(_service(2, 500));
    final visit = _save(edit, package: edit.package);
    expect([visit.id, visit.notes, visit.finalTotal, visit.totalPaid, visit.pendingAmount],
        [5, 'Bring photo', 650, 100, 550]);
    expect([visit.packageNameSnapshot, visit.packageDiscount], ['Bridal', 50]);
  });

  test('a bill from an appointment uses whole rupees, except for its package', () {
    final bill = BillDraft.fromAppointment(
      Appointment(
        customerId: 1,
        serviceNameSnapshot: 'S1',
        appointmentDate: '2026-01-15',
        startTime: '10:00',
        createdDate: _date,
        packageId: 9,
        packageNameSnapshot: 'Bridal',
        packagePrice: 99.5,
      ),
      [
        const VisitService(
            visitId: 0, categoryNameSnapshot: '', serviceNameSnapshot: 'A', price: 49.5, total: 49.5),
        const VisitService(
            visitId: 0,
            categoryNameSnapshot: '',
            serviceNameSnapshot: 'B',
            price: 99.5,
            total: 99.5,
            isPackageItem: true,
            packageId: 9,
            normalPriceSnapshot: 120),
      ],
    );
    expect(bill.lines.map((l) => l.price), [50, 99.5]);
    expect(bill.package!.normalTotal, 120);
    expect(bill.isEditing, isFalse);
  });

  test('a service whose category no longer exists is saved without one', () {
    final bill = BillDraft.edit(Visit.fromMap(_save(BillDraft()).toMap())
      ..services = [
        const VisitService(
            visitId: 0, categoryNameSnapshot: '', serviceNameSnapshot: 'A', price: 50, total: 50)
      ]);
    expect(bill.lines.single.toVisitService(_date).categoryId, isNull);
  });
}
