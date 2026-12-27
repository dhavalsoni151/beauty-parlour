import 'package:flutter/foundation.dart' hide Category;

import '../database/database.dart';
import '../models/appointment_models.dart';
import '../models/customer_models.dart';
import '../models/visit_models.dart';

/// Whether the app shows made-up records instead of the parlour's own.
///
/// It is never stored, so the app always starts with the real records.
/// `AppRoot` starts the app afresh when it changes.
final demoMode = ValueNotifier(false);

/// Fills the empty demo database with a small parlour's last two months.
///
/// The phone numbers start with 1, which no Indian mobile number does, so a
/// message or call from the demo reaches nobody.
Future<void> addDemoRecords({DateTime? now}) async {
  final db = AppDatabase.instance;
  if (!db.isDemo) throw StateError('Demo records are only for the demo');
  final today = now ?? DateTime.now();
  DateTime at(int daysAgo, int hour) =>
      DateTime(today.year, today.month, today.day - daysAgo, hour);
  String date(int daysAgo) => at(daysAgo, 0).toIso8601String().substring(0, 10);
  final start = at(70, 9).toIso8601String();

  final settings = SettingsDao();
  await settings.setSetting('parlour_name', 'Demo Parlour');
  await settings.setSetting('upi_id', 'demo@example');
  await settings.setSetting('last_backup_at', today.toIso8601String());

  final services = <Service>[];
  for (final (category, items) in const [
    ('Threading', [('Eyebrows', 50.0), ('Upper Lip', 30.0)]),
    ('Hair', [('Haircut', 300.0), ('Hair Spa', 900.0), ('Hair Colour', 1800.0)]),
    ('Facial & Skin', [('Clean-Up', 500.0), ('Gold Facial', 1200.0)]),
    ('Hands & Feet', [('Manicure', 450.0), ('Pedicure', 550.0)]),
  ]) {
    final id = await CategoryDao().insert(Category(name: category, createdDate: start));
    for (final (name, price) in items) {
      await ServiceDao().insert(Service(
        categoryId: id,
        name: name,
        defaultPrice: price,
        isFavorite: name == 'Eyebrows' || name == 'Haircut',
        createdDate: start,
      ));
    }
  }
  services.addAll(await ServiceDao().getServices());
  final categories = {for (final c in await CategoryDao().getAll()) c.id: c.name};

  final customers = <int>[];
  for (final (i, name) in const [
    'Asha Verma', 'Bina Shah', 'Charu Nair', 'Divya Rao', 'Esha Gupta', 'Farah Khan',
    'Gita Iyer', 'Heena Das',
  ].indexed) {
    customers.add(await CustomerDao().insert(Customer(
      name: name,
      phone: '100000000$i',
      birthDate: i == 2 ? '1995${date(-2).substring(4)}' : null,
      allergies: i == 0 ? 'Ammonia' : null,
      createdDate: start,
    )));
  }

  for (var i = 0; i < 32; i++) {
    final chosen = [
      services[i % services.length],
      if (i.isEven) services[(i + 4) % services.length],
    ];
    final total = chosen.fold(0.0, (sum, s) => sum + s.defaultPrice);
    // Most bills are paid, a few only partly or not at all.
    final paid = switch (i % 8) { 3 => 0.0, 6 => (total / 2).roundToDouble(), _ => total };
    // Three bills today, then one every other day.
    final when = at(i < 3 ? 0 : (i - 2) * 2, 10 + i % 7).toIso8601String();
    await VisitDao().insertVisit(
      Visit(
        customerId: customers[i % customers.length],
        visitDate: when,
        subtotal: total,
        discountType: DiscountType.fixed,
        discountValue: 0,
        discountAmount: 0,
        finalTotal: total,
        totalPaid: paid,
        pendingAmount: total - paid,
        paymentStatus: PaymentStatusX.fromAmounts(paid, total - paid),
        createdDate: when,
      ),
      [
        for (final s in chosen)
          VisitService(
            visitId: 0,
            serviceId: s.id,
            categoryId: s.categoryId,
            categoryNameSnapshot: categories[s.categoryId]!,
            serviceNameSnapshot: s.name,
            price: s.defaultPrice,
            total: s.defaultPrice,
          ),
      ],
      [
        if (paid > 0)
          Payment(
            visitId: 0,
            paymentDate: when,
            amount: paid,
            paymentMethod: i.isEven ? PaymentMethod.cash : PaymentMethod.upi,
          ),
      ],
    );
  }

  for (final (customer, time, name) in const [
    (4, '11:30', 'Hair Spa'),
    (5, '15:00', 'Gold Facial'),
    (6, '17:30', 'Haircut'),
  ]) {
    final service = services.firstWhere((s) => s.name == name);
    await AppointmentDao().insert(Appointment(
      customerId: customers[customer],
      serviceId: service.id,
      serviceNameSnapshot: name,
      appointmentDate: date(0),
      startTime: time,
      createdDate: at(1, 12).toIso8601String(),
    ));
  }

  final supplies = await ExpenseDao().insertCategory(const ExpenseCategory(name: 'Supplies'));
  for (final (daysAgo, name, amount) in const [
    (0, 'Tea and snacks', 150.0),
    (5, 'Hair colour stock', 2200.0),
    (12, 'Towels', 800.0),
  ]) {
    final when = at(daysAgo, 12).toIso8601String();
    await ExpenseDao().insert(Expense(
      expenseCategoryId: supplies,
      expenseDate: when,
      description: name,
      amount: amount,
      paymentMethod: PaymentMethod.cash,
      createdDate: when,
    ));
  }
}
