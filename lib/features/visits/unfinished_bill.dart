import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/database/daos/settings_dao.dart';
import '../../core/utils/formatters.dart';
import 'bill_draft.dart';

/// A new bill that was not saved yet. It is stored on this phone after every
/// change, so that it can be continued if the app closes. Saving a bill clears
/// it, in the same transaction.
class UnfinishedBill {
  final int customerId;
  final String customerName;

  /// The step of the New Visit screen that was open.
  final int step;
  final DateTime visitDate;
  final int? appointmentId;
  final BillDraft bill;

  const UnfinishedBill({
    required this.customerId,
    required this.customerName,
    required this.step,
    required this.visitDate,
    required this.appointmentId,
    required this.bill,
  });

  /// The stored bill, for the home screen. See [load].
  static final ValueNotifier<UnfinishedBill?> current = ValueNotifier(null);

  /// Such as `Asha, 2 services, ₹500`.
  String get summary =>
      '$customerName, ${bill.servicesLabel}, ${AppFormatters.formatCurrency(bill.total)}';

  /// Reads the stored bill into [current]. One that can't be read is dropped.
  static Future<UnfinishedBill?> load() async {
    final text = await SettingsDao().getSetting(SettingsDao.unfinishedBill);
    UnfinishedBill? found;
    if (text != null) {
      try {
        final map = jsonDecode(text) as Map<String, dynamic>;
        found = UnfinishedBill(
          customerId: map['customer_id'] as int,
          customerName: map['customer_name'] as String,
          step: map['step'] as int,
          visitDate: DateTime.parse(map['visit_date'] as String),
          appointmentId: map['appointment_id'] as int?,
          bill: BillDraft.fromJson(map['bill'] as Map<String, dynamic>),
        );
      } catch (e) {
        debugPrint('The unfinished bill could not be read: $e');
        await clear();
      }
    }
    return current.value = found;
  }

  Future<void> store() async {
    current.value = this;
    await SettingsDao().setSetting(
      SettingsDao.unfinishedBill,
      jsonEncode({
        'customer_id': customerId,
        'customer_name': customerName,
        'step': step,
        'visit_date': visitDate.toIso8601String(),
        'appointment_id': appointmentId,
        'bill': bill.toJson(),
      }),
    );
  }

  static Future<void> clear() async {
    current.value = null;
    await SettingsDao().deleteSetting(SettingsDao.unfinishedBill);
  }
}
