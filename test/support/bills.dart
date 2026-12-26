import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';

const billDate = '2026-01-15T10:00:00.000';

/// Saves a one-service bill and returns its visit id. It is for a new customer
/// unless [customerId] is given.
Future<int> addBill({
  double total = 1000,
  double paid = 0,
  String? notes,
  int? customerId,
  String date = billDate,
}) async {
  customerId ??= await CustomerDao()
      .insert(const Customer(name: 'Asha', createdDate: billDate));
  final pending = total - paid;
  return VisitDao().insertVisit(
    Visit(
      customerId: customerId,
      visitDate: date,
      subtotal: total,
      discountType: DiscountType.fixed,
      discountValue: 0,
      discountAmount: 0,
      finalTotal: total,
      totalPaid: paid,
      pendingAmount: pending,
      paymentStatus: PaymentStatusX.fromAmounts(paid, pending),
      notes: notes,
      createdDate: billDate,
    ),
    [billLine(total)],
    [
      if (paid > 0)
        Payment(
            visitId: 0,
            paymentDate: billDate,
            amount: paid,
            paymentMethod: PaymentMethod.cash),
    ],
  );
}

VisitService billLine(double price) => VisitService(
      visitId: 0,
      categoryNameSnapshot: 'Hair',
      serviceNameSnapshot: 'Cut',
      price: price,
      total: price,
    );

/// Overwrites the figures stored on a bill, to imitate damage done by an older
/// version of the app.
Future<void> setStoredBalance(int id, double paid, double pending, String status) async {
  final db = await AppDatabase.instance.database;
  await db.update(
      'visits', {'total_paid': paid, 'pending_amount': pending, 'payment_status': status},
      where: 'id = ?', whereArgs: [id]);
}

/// Makes a database change fail, e.g. `failOn('UPDATE ON visits')`.
Future<void> failOn(String change) async {
  final db = await AppDatabase.instance.database;
  await db.execute("CREATE TRIGGER fail BEFORE $change "
      "BEGIN SELECT RAISE(ABORT, 'disk error'); END");
}

Future<int> addBillCustomer() =>
    CustomerDao().insert(const Customer(name: 'Asha', createdDate: billDate));

/// A service that isn't in the database, for a bill line that has no link to one.
Service billService(double price) =>
    Service(categoryId: 0, name: 'Cut', defaultPrice: price, createdDate: billDate);
