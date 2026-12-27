import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/visit_models.dart';
import '../../utils/bill_math.dart';
import '../../utils/formatters.dart';
import '../app_database.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';

/// The loyalty reward: a share of every bill, taken off a later one.
///
/// Nothing but the bills is stored, so cancelling one takes back what it earned
/// and returns what it used. A bill earns once it is fully paid. A reward is a
/// discount, never money that was received.
class RewardDao {
  /// The setting with the percentage. The reward is off without it.
  static const setting = 'loyalty_percent';

  /// What [customerId] can use. Less than zero when a bill was cancelled after
  /// its reward was used; later bills make up for it.
  Future<double> getBalance(int customerId) async =>
      _balance(await AppDatabase.instance.database, customerId);

  static Future<double> _balance(DatabaseExecutor db, int customerId, {int? except}) async {
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(CASE WHEN payment_status = 'PAID' THEN reward_earned ELSE 0 END), 0)
        - COALESCE(SUM(reward_used), 0) AS balance
      FROM visits WHERE customer_id = ? AND id != ? AND ${notCancelled('visits')}
    ''', [customerId, except ?? -1]);
    return (rows.first['balance'] as num).toDouble();
  }

  /// Checks the reward used on [visit] as the bill is saved, inside the same
  /// transaction, and returns what the bill earns. A saved bill keeps its own
  /// percentage, and one from before the reward was on earns nothing.
  static Future<Map<String, Object?>> settle(DatabaseExecutor db, Visit visit) async {
    final saved = visit.id == null
        ? null
        : (await db.query('visits', where: 'id = ?', whereArgs: [visit.id])).firstOrNull;
    final kept = saved != null && saved['customer_id'] == visit.customerId
        ? (saved['reward_used'] as num).toDouble()
        : 0.0;
    if (visit.rewardUsed > kept + BillState.tolerance) {
      final balance = await _balance(db, visit.customerId, except: visit.id);
      if (visit.rewardUsed > balance + BillState.tolerance) {
        throw BillException(tr('This customer has a reward of '
            '{amount}, so '
            '{rewardUsed} cannot be used.', {'amount': AppFormatters.formatCurrency(balance < 0 ? 0 : balance), 'rewardUsed': AppFormatters.formatCurrency(visit.rewardUsed)}));
      }
    }
    final percent = saved != null
        ? (saved['reward_percent'] as num?)?.toDouble()
        : percentFrom((await db.query('settings', where: 'key = ?', whereArgs: [setting]))
            .firstOrNull?['value'] as String?);
    return {
      'reward_percent': percent,
      'reward_earned': rewardFor(visit.finalTotal, percent),
    };
  }

  /// The percentage in a setting's [value], or null when the reward is off.
  static double? percentFrom(String? value) {
    final percent = double.tryParse(value ?? '') ?? 0;
    return percent > 0 && percent <= 100 ? percent : null;
  }
}
