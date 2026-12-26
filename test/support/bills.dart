import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';

const billDate = '2026-01-15T10:00:00.000';

/// Saves a one-service bill for a new customer and returns its visit id.
Future<int> addBill({double total = 1000, double paid = 0, String? notes}) async {
  final customerId = await CustomerDao()
      .insert(const Customer(name: 'Asha', createdDate: billDate));
  final pending = total - paid;
  return VisitDao().insertVisit(
    Visit(
      customerId: customerId,
      visitDate: billDate,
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
