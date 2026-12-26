import '../app_database.dart';
import 'bill_state.dart';
import 'settings_dao.dart';
import '../../models/lost_customer.dart';
import '../../models/reminder_models.dart';
import '../../models/visit_models.dart';
import '../../utils/formatters.dart';

/// Read/marketing queries behind the Customer Reminders screen.
///
/// The core query is set-based (a single SQL statement) — it finds each
/// customer's *latest* completed visit and filters on that visit's date and
/// final bill total. Nothing is loaded into Dart to compute "latest visit"
/// per customer, so it stays fast with thousands of customers / large history.
///
/// `visits` is the source of truth for a "real" visit: a row only exists once
/// a bill is actually saved on the New Visit screen (there are no draft/soft-
/// deleted visit rows), and appointments only link back to a visit after they
/// are completed. So "latest visit" here means the customer's latest actual
/// completed visit — a cancelled/uncompleted appointment never counts.
class ReminderDao {
  /// Stands for no category filter in a query. Real ids start at 1.
  static const _anyCategory = 0;

  /// Each service with a return time that a customer has had, and when they last
  /// had it. Services no longer offered don't count.
  static final _timedServices = '''
    SELECT v.customer_id, s.name, st.name AS type_name, s.category_id,
           MAX(date(v.visit_date)) AS last_date,
           date(MAX(date(v.visit_date)), '+' || s.return_after_days || ' days') AS due_date
    FROM visit_services vs
    JOIN visits v ON v.id = vs.visit_id
    JOIN services s ON s.id = vs.service_id
    LEFT JOIN service_types st ON st.id = s.service_type_id
    WHERE s.return_after_days > 0 AND s.is_active = 1 AND ${notCancelled('v')}
    GROUP BY v.customer_id, s.id
  ''';

  /// Finds customers eligible for a reminder.
  ///
  /// A customer who has had a service with a return time is due once that time
  /// has passed since they last had it, whatever they visited for since then.
  /// The days and amount below apply only to everyone else.
  ///
  /// When [includeNeverVisited] is false (default) this returns customers whose
  /// latest visit is strictly older than `today - minDaysSinceVisit` and whose
  /// latest visit final total is >= [minAmount]. When [includeNeverVisited] is
  /// true it returns customers with NO visits at all (the other filters are
  /// then ignored).
  ///
  /// [categoryId] further restricts to customers with a due service in that
  /// category, or under the general rule whose latest visit included one.
  /// [packageUsed] (true/false) restricts to latest visits that did / did not
  /// use a package.
  ///
  /// [suppressContactedWithinDays] hides customers who already have a reminder
  /// recorded within that many days (null/<=0 disables suppression).
  ///
  /// Results are ordered in Dart by [sort] (the heavy lifting — the latest-
  /// visit-per-customer resolution and all filtering — is done in SQL).
  Future<List<ReminderCandidate>> findCandidates({
    required int minDaysSinceVisit,
    double minAmount = 0,
    bool includeNeverVisited = false,
    int? categoryId,
    bool? packageUsed,
    int? suppressContactedWithinDays,
    ReminderSort sort = ReminderSort.daysDesc,
  }) async {
    final db = await AppDatabase.instance.database;

    final args = <dynamic>[];
    String select;
    if (includeNeverVisited) {
      // Customers with no completed visit at all.
      select = '''
        SELECT c.id AS customer_id, c.name AS customer_name, c.phone AS customer_phone,
               NULL AS last_visit_id, NULL AS last_visit_date, NULL AS final_total,
               NULL AS package_id, NULL AS package_name_snapshot,
               NULL AS package_normal_total, NULL AS package_price, NULL AS package_discount,
               NULL AS total_paid, NULL AS pending_amount
        FROM customers c
        WHERE c.is_active = 1
          AND NOT EXISTS (SELECT 1 FROM visits v
            WHERE v.customer_id = c.id AND ${notCancelled('v')})
      ''';
    } else {
      // Latest visit per customer, resolved in SQL via a correlated subquery.
      // The minimum-amount filter applies to the LATEST visit's final total —
      // it filters results but never decides whether a visit "counts".
      select = '''
        WITH timed AS ($_timedServices)
        SELECT c.id AS customer_id, c.name AS customer_name, c.phone AS customer_phone,
               lv.id AS last_visit_id, lv.visit_date AS last_visit_date, lv.final_total AS final_total,
               lv.package_id AS package_id, lv.package_name_snapshot AS package_name_snapshot,
               lv.package_normal_total AS package_normal_total, lv.package_price AS package_price,
               lv.package_discount AS package_discount,
               lv.total_paid AS total_paid, lv.pending_amount AS pending_amount
        FROM customers c
        JOIN visits lv ON lv.id = (
          SELECT v2.id FROM visits v2
          WHERE v2.customer_id = c.id AND ${notCancelled('v2')}
          ORDER BY date(v2.visit_date) DESC, v2.id DESC
          LIMIT 1
        )
        WHERE c.is_active = 1
          AND (
            c.id IN (SELECT customer_id FROM timed
              WHERE due_date <= date('now', 'localtime') AND (?1 = 0 OR category_id = ?1))
            OR (
              c.id NOT IN (SELECT customer_id FROM timed)
              AND date(lv.visit_date) < date('now', 'localtime', ?2)
              AND lv.final_total >= ?3
              AND (?1 = 0 OR EXISTS (SELECT 1 FROM visit_services vs
                WHERE vs.visit_id = lv.id AND vs.category_id = ?1))
            )
          )
      ''';
      args.addAll([categoryId ?? _anyCategory, '-${minDaysSinceVisit.clamp(0, 100000)} days', minAmount]);

      if (packageUsed != null) {
        select += packageUsed ? ' AND lv.package_id IS NOT NULL' : ' AND lv.package_id IS NULL';
      }
    }

    // Suppression: hide customers contacted within the configured window.
    if (suppressContactedWithinDays != null && suppressContactedWithinDays > 0) {
      select += '''
        AND NOT EXISTS (
          SELECT 1 FROM reminders r
          WHERE r.customer_id = c.id
            AND date(r.reminder_date) >= date('now', 'localtime', ?)
        )
      ''';
      args.add('-$suppressContactedWithinDays days');
    }

    final rows = await db.rawQuery(select, args);
    final due = includeNeverVisited ? const <int, List<DueService>>{} : await _dueServices(categoryId);

    // Compute days-since in Dart (per returned row only — already filtered).
    final today = _today();
    var candidates = rows.map((r) {
      final lastVisitDateStr = r['last_visit_date'] as String?;
      DateTime? lastVisitDate;
      int? daysSince;
      if (lastVisitDateStr != null) {
        lastVisitDate = DateTime.tryParse(lastVisitDateStr);
        if (lastVisitDate != null) {
          daysSince = today
              .difference(DateTime(lastVisitDate.year, lastVisitDate.month, lastVisitDate.day))
              .inDays;
        }
      }
      return ReminderCandidate(
        customer: CustomerInfo(
          id: r['customer_id'] as int,
          name: r['customer_name'] as String,
          phone: r['customer_phone'] as String?,
        ),
        lastVisitId: r['last_visit_id'] as int?,
        lastVisitDate: lastVisitDate,
        lastVisitAmount: (r['final_total'] as num?)?.toDouble(),
        daysSinceVisit: daysSince,
        dueServices: due[r['customer_id']] ?? const [],
        packageId: r['package_id'] as int?,
        packageName: r['package_name_snapshot'] as String?,
        packageNormalTotal: (r['package_normal_total'] as num?)?.toDouble(),
        packagePrice: (r['package_price'] as num?)?.toDouble(),
        packageDiscount: (r['package_discount'] as num?)?.toDouble(),
        visitTotalPaid: (r['total_paid'] as num?)?.toDouble(),
        visitPendingAmount: (r['pending_amount'] as num?)?.toDouble(),
      );
    }).toList();

    _sort(candidates, sort);
    return candidates;
  }

  Future<Map<int, List<DueService>>> _dueServices(int? categoryId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT * FROM ($_timedServices)
      WHERE due_date <= date('now', 'localtime') AND (?1 = 0 OR category_id = ?1)
      ORDER BY due_date, name
    ''', [categoryId ?? _anyCategory]);
    final due = <int, List<DueService>>{};
    for (final r in rows) {
      // "Full Arms" alone means little, so it becomes "Rica Wax Full Arms".
      final name = r['name'] as String;
      final type = r['type_name'] as String? ?? '';
      due.putIfAbsent(r['customer_id'] as int, () => []).add(DueService(
          name.contains(type) ? name : '$type $name', DateTime.parse(r['last_date'] as String)));
    }
    return due;
  }

  /// The filters the Reminders screen starts with.
  static const defaultDays = 25;
  static const defaultAmount = 300.0;

  /// For how many days a customer who was contacted is left out.
  Future<int> suppressWithinDays() async =>
      int.tryParse(await SettingsDao().getSetting('reminder_suppress_days') ?? '') ?? 15;

  /// The customers the Reminders screen lists before any filter is changed.
  Future<List<ReminderCandidate>> findDueNow() async => findCandidates(
        minDaysSinceVisit: defaultDays,
        minAmount: defaultAmount,
        suppressContactedWithinDays: await suppressWithinDays(),
      );

  /// Finds customers whose latest completed visit was exactly one calendar
  /// month before today (e.g. visited on the 15th last month, today is the
  /// 15th) — used for the Home page "monthly anniversary" reminder so a
  /// customer who visits monthly gets flagged on the same date each time.
  Future<List<ReminderCandidate>> findMonthlyAnniversaryCandidates({
    ReminderSort sort = ReminderSort.nameAsc,
  }) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT c.id AS customer_id, c.name AS customer_name, c.phone AS customer_phone,
             lv.id AS last_visit_id, lv.visit_date AS last_visit_date, lv.final_total AS final_total,
             lv.package_id AS package_id, lv.package_name_snapshot AS package_name_snapshot,
             lv.package_normal_total AS package_normal_total, lv.package_price AS package_price,
             lv.package_discount AS package_discount,
             lv.total_paid AS total_paid, lv.pending_amount AS pending_amount
      FROM customers c
      JOIN visits lv ON lv.id = (
        SELECT v2.id FROM visits v2
        WHERE v2.customer_id = c.id AND ${notCancelled('v2')}
        ORDER BY date(v2.visit_date) DESC, v2.id DESC
        LIMIT 1
      )
      WHERE c.is_active = 1
        AND date(lv.visit_date) = date('now', 'localtime', '-1 month')
    ''');

    final today = _today();
    var candidates = rows.map((r) {
      final lastVisitDateStr = r['last_visit_date'] as String?;
      DateTime? lastVisitDate;
      int? daysSince;
      if (lastVisitDateStr != null) {
        lastVisitDate = DateTime.tryParse(lastVisitDateStr);
        if (lastVisitDate != null) {
          daysSince = today
              .difference(DateTime(lastVisitDate.year, lastVisitDate.month, lastVisitDate.day))
              .inDays;
        }
      }
      return ReminderCandidate(
        customer: CustomerInfo(
          id: r['customer_id'] as int,
          name: r['customer_name'] as String,
          phone: r['customer_phone'] as String?,
        ),
        lastVisitId: r['last_visit_id'] as int?,
        lastVisitDate: lastVisitDate,
        lastVisitAmount: (r['final_total'] as num?)?.toDouble(),
        daysSinceVisit: daysSince,
        packageId: r['package_id'] as int?,
        packageName: r['package_name_snapshot'] as String?,
        packageNormalTotal: (r['package_normal_total'] as num?)?.toDouble(),
        packagePrice: (r['package_price'] as num?)?.toDouble(),
        packageDiscount: (r['package_discount'] as num?)?.toDouble(),
        visitTotalPaid: (r['total_paid'] as num?)?.toDouble(),
        visitPendingAmount: (r['pending_amount'] as num?)?.toDouble(),
      );
    }).toList();

    _sort(candidates, sort);
    return candidates;
  }

  /// Active customers with a regular visiting pattern who have stopped coming
  /// and have nothing booked, most recent visit first. See [LostCustomer].
  Future<List<LostCustomer>> findLostRegulars() async {
    final db = await AppDatabase.instance.database;
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final rows = await db.rawQuery('''
      SELECT c.id, c.name, c.phone, GROUP_CONCAT(DISTINCT date(v.visit_date)) AS days
      FROM customers c
      JOIN visits v ON v.customer_id = c.id
      WHERE c.is_active = 1 AND ${notCancelled('v')}
        AND NOT EXISTS (SELECT 1 FROM appointments a
          WHERE a.customer_id = c.id AND a.status = 'PENDING' AND a.appointment_date >= ?)
      GROUP BY c.id
      HAVING COUNT(DISTINCT date(v.visit_date)) >= ${LostCustomer.minVisitDays}
        AND MAX(date(v.visit_date)) < ?
    ''', [
      isoDate(now),
      isoDate(DateTime(now.year, now.month, now.day - LostCustomer.minDaysAway)),
    ]);
    final lost = <LostCustomer>[];
    for (final row in rows) {
      final days = [for (final d in (row['days'] as String).split(',')) DateTime.parse(d)]..sort();
      final last = days.last;
      final usualGap = LostCustomer.usualGapOf(days);
      final away = today.difference(DateTime.utc(last.year, last.month, last.day)).inDays;
      if (usualGap == null || !LostCustomer.isLost(usualGap, away)) continue;
      lost.add(LostCustomer(
        id: row['id'] as int,
        name: row['name'] as String,
        phone: row['phone'] as String?,
        lastVisit: last,
        visitDays: days.length,
        usualGap: usualGap,
      ));
    }
    return lost..sort((a, b) => b.lastVisit.compareTo(a.lastVisit));
  }

  /// Dashboard counts using the exact same business rule as [findCandidates]
  /// (latest visit older than the given bucket, no amount filter), returned in
  /// one grouped query so the dashboard does not re-implement the logic.
  Future<Map<int, int>> getDueCounts(List<int> dayBuckets) async {
    if (dayBuckets.isEmpty) return {};
    final db = await AppDatabase.instance.database;
    final result = <int, int>{};
    for (final days in dayBuckets) {
      final rows = await db.rawQuery('''
        SELECT COUNT(*) AS cnt
        FROM customers c
        JOIN visits lv ON lv.id = (
          SELECT v2.id FROM visits v2
          WHERE v2.customer_id = c.id AND ${notCancelled('v2')}
          ORDER BY date(v2.visit_date) DESC, v2.id DESC
          LIMIT 1
        )
        WHERE c.is_active = 1
          AND date(lv.visit_date) < date('now', 'localtime', ?)
      ''', ['-${days.clamp(0, 100000)} days']);
      result[days] = (rows.first['cnt'] as num?)?.toInt() ?? 0;
    }
    return result;
  }

  /// Attaches the latest visit's service lines to each candidate (batch —
  /// one query for all visits, not one per customer).
  Future<List<ReminderCandidate>> attachServices(List<ReminderCandidate> candidates) async {
    final visitIds = candidates
        .where((c) => c.lastVisitId != null)
        .map((c) => c.lastVisitId!)
        .toSet()
        .toList();
    if (visitIds.isEmpty) return candidates;

    final db = await AppDatabase.instance.database;
    final placeholders = List.filled(visitIds.length, '?').join(',');
    final rows = await db.rawQuery(
      'SELECT * FROM visit_services WHERE visit_id IN ($placeholders) ORDER BY id ASC',
      visitIds,
    );
    final byVisit = <int, List<VisitService>>{};
    for (final row in rows) {
      final vs = VisitService.fromMap(row);
      byVisit.putIfAbsent(vs.visitId, () => []).add(vs);
    }
    return candidates
        .map((c) => c.copyWithServices(byVisit[c.lastVisitId] ?? const []))
        .toList();
  }

  /// Records a reminder action (suggested/previewed/opened/dismissed).
  Future<int> insertReminder(Reminder reminder) async {
    final db = await AppDatabase.instance.database;
    return db.insert('reminders', reminder.toMap());
  }

  Future<void> updateStatus(int id, ReminderStatus status) async {
    final db = await AppDatabase.instance.database;
    await db.update('reminders', {'status': status.dbValue},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Reminder activity for a customer (newest first) — used by the profile.
  Future<List<Reminder>> getForCustomer(int customerId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT r.*, c.name AS customer_name
      FROM reminders r
      JOIN customers c ON c.id = r.customer_id
      WHERE r.customer_id = ?
      ORDER BY r.reminder_date DESC, r.id DESC
    ''', [customerId]);
    return rows.map((r) => Reminder.fromMap(r)).toList();
  }

  /// When each customer was last sent a message of this [type], by customer id.
  /// With [reason], only messages recorded with it count.
  Future<Map<int, DateTime>> lastSent(ReminderType type, {String? reason}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT customer_id, MAX(reminder_date) AS sent
      FROM reminders
      WHERE reminder_type = ? AND status = ? ${reason == null ? '' : 'AND reason = ?'}
      GROUP BY customer_id
    ''', [type.dbValue, ReminderStatus.opened.dbValue, ?reason]);
    return {
      for (final r in rows) r['customer_id'] as int: DateTime.parse(r['sent'] as String),
    };
  }

  /// Simple funnel statistics (see ReminderStats note — never "delivered").
  Future<Map<String, int>> getStats() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT
        COUNT(*) AS total,
        SUM(CASE WHEN status = 'PREVIEWED' THEN 1 ELSE 0 END) AS previewed,
        SUM(CASE WHEN status = 'WHATSAPP_OPENED' THEN 1 ELSE 0 END) AS opened,
        SUM(CASE WHEN status = 'DISMISSED' THEN 1 ELSE 0 END) AS dismissed,
        COUNT(DISTINCT customer_id) AS customers
      FROM reminders
    ''');
    final r = rows.first;
    return {
      'total': (r['total'] as num?)?.toInt() ?? 0,
      'previewed': (r['previewed'] as num?)?.toInt() ?? 0,
      'opened': (r['opened'] as num?)?.toInt() ?? 0,
      'dismissed': (r['dismissed'] as num?)?.toInt() ?? 0,
      'customers': (r['customers'] as num?)?.toInt() ?? 0,
    };
  }

  DateTime _today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void _sort(List<ReminderCandidate> list, ReminderSort sort) {
    int byName(ReminderCandidate a, ReminderCandidate b) =>
        a.customer.name.toLowerCase().compareTo(b.customer.name.toLowerCase());
    switch (sort) {
      case ReminderSort.daysDesc:
        list.sort((a, b) {
          final c = (b.daysSinceVisit ?? -1).compareTo(a.daysSinceVisit ?? -1);
          return c != 0 ? c : byName(a, b);
        });
        break;
      case ReminderSort.dateAsc:
        list.sort((a, b) {
          final ad = a.lastVisitDate;
          final bd = b.lastVisitDate;
          if (ad == null && bd == null) return byName(a, b);
          if (ad == null) return 1;
          if (bd == null) return -1;
          final c = ad.compareTo(bd);
          return c != 0 ? c : byName(a, b);
        });
        break;
      case ReminderSort.amountDesc:
        list.sort((a, b) {
          final c = (b.lastVisitAmount ?? -1).compareTo(a.lastVisitAmount ?? -1);
          return c != 0 ? c : byName(a, b);
        });
        break;
      case ReminderSort.nameAsc:
        list.sort(byName);
        break;
    }
  }
}

enum ReminderSort { daysDesc, dateAsc, amountDesc, nameAsc }
