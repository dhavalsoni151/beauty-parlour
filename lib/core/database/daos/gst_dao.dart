import 'package:sqflite/sqflite.dart';

import '../../models/gst.dart';
import '../../models/visit_models.dart';
import '../app_database.dart';

/// Gives bills their invoice number and the GST rate of each line, as they are
/// saved. Bills from before GST was on, and those made while it is off, have
/// neither and stay that way.
class GstDao {
  static Future<GstSettings> _settings(DatabaseExecutor db) async => GstSettings.from({
        for (final r in await db.query('settings', where: "key LIKE 'gst_%'"))
          r['key'] as String: r['value'] as String? ?? '',
      });

  /// The invoice columns for a new [visit], and the settings for its lines.
  /// Null when GST is off.
  static Future<({GstSettings settings, Map<String, Object?> columns})?> forNew(
      DatabaseExecutor db, Visit visit) async {
    final settings = await _settings(db);
    if (!settings.isOn) return null;
    final year = financialYear(DateTime.parse(visit.visitDate));
    final last = (await db.rawQuery(
            'SELECT MAX(invoice_sequence) AS n FROM visits WHERE invoice_year = ?', [year]))
        .first['n'] as int?;
    final sequence = (last ?? 0) + 1;
    return (
      settings: settings,
      columns: {
        'gst_number': settings.number,
        'invoice_year': year,
        'invoice_sequence': sequence,
        'invoice_number': invoiceNumber(settings.prefix, year, sequence),
      },
    );
  }

  /// The settings for lines added to a saved bill. Null when it isn't an invoice.
  static Future<GstSettings?> forSaved(DatabaseExecutor db, int visitId) async {
    final rows = await db.query('visits',
        columns: ['invoice_number'], where: 'id = ?', whereArgs: [visitId]);
    return rows.firstOrNull?['invoice_number'] == null ? null : _settings(db);
  }

  /// Every invoice in the period in the order of their numbers, cancelled ones
  /// too, so that no number seems to be missing.
  Future<List<GstInvoice>> getInvoices(String startDate, String endDate) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT v.id, v.invoice_number, v.visit_date, v.final_total, v.payment_status,
        c.name, l.gst_rate, SUM(l.total) AS amount
      FROM visits v
      JOIN customers c ON c.id = v.customer_id
      JOIN (
        SELECT visit_id, gst_rate, total FROM visit_services
        UNION ALL SELECT visit_id, gst_rate, total FROM visit_products
      ) l ON l.visit_id = v.id
      WHERE v.invoice_number IS NOT NULL AND v.visit_date >= ? AND v.visit_date < ?
      GROUP BY v.id, l.gst_rate
      ORDER BY v.invoice_year, v.invoice_sequence, l.gst_rate
    ''', [startDate, endDate]);
    final bills = <int, List<Map<String, Object?>>>{};
    for (final r in rows) {
      (bills[r['id'] as int] ??= []).add(r);
    }
    return [
      for (final lines in bills.values)
        GstInvoice(
          lines.first['id'] as int,
          lines.first['invoice_number'] as String,
          lines.first['visit_date'] as String,
          lines.first['name'] as String,
          lines.first['payment_status'] == PaymentStatus.cancelled.dbValue,
          gstParts([
            for (final l in lines)
              ((l['gst_rate'] as num? ?? 0).toDouble(), (l['amount'] as num).toDouble()),
          ], (lines.first['final_total'] as num).toDouble()),
        ),
    ];
  }
}
