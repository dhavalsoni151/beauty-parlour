import '../app_database.dart';
import '../../models/customer_models.dart';
import 'bill_state.dart';
import 'customer_group_dao.dart';
import 'db_exceptions.dart';

class CustomerDao {
  /// Adds [customer] to [groups] too.
  Future<int> insert(Customer customer, {Set<int> groups = const {}}) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final id = await txn.insert('customers', customer.toMap());
      await CustomerGroupDao.setGroups(txn, id, groups);
      return id;
    });
  }

  /// Without [groups], the customer stays in the ones they are in.
  Future<void> update(Customer customer, {Set<int>? groups}) async {
    if (customer.referredBy == customer.id) throw SelfReferralException();
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.update('customers', customer.toMap(), where: 'id = ?', whereArgs: [customer.id]);
      if (groups != null) await CustomerGroupDao.setGroups(txn, customer.id!, groups);
    });
  }

  Future<List<Customer>> getAll({bool activeOnly = true}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'customers',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'name ASC',
    );
    return rows.map((r) => Customer.fromMap(r)).toList();
  }

  /// The last visit of every customer who has one, and what they still owe.
  Future<Map<int, ({DateTime lastVisit, double pending})>> getSummaries() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT customer_id, MAX(visit_date) AS last_visit, SUM(pending_amount) AS pending
      FROM visits WHERE ${notCancelled('visits')}
      GROUP BY customer_id
    ''');
    return {
      for (final r in rows)
        r['customer_id'] as int: (
          lastVisit: DateTime.parse(r['last_visit'] as String),
          pending: (r['pending'] as num).toDouble(),
        ),
    };
  }

  Future<Customer?> get(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('customers', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Customer.fromMap(rows.first);
  }

  /// The customer who already has [phone], or null. Spaces, dashes and a country
  /// code are ignored. Active customers come first when several match.
  Future<Customer?> findByPhone(String phone, {int? exceptId}) async {
    final wanted = comparablePhone(phone);
    if (wanted.isEmpty) return null;
    final db = await AppDatabase.instance.database;
    final rows = await db.query('customers',
        where: 'phone IS NOT NULL AND id != ?',
        whereArgs: [exceptId ?? -1],
        orderBy: 'is_active DESC, id ASC');
    for (final row in rows) {
      if (comparablePhone(row['phone'] as String) == wanted) {
        return Customer.fromMap(row);
      }
    }
    return null;
  }

  /// The digits that tell two numbers apart.
  static String comparablePhone(String phone) {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    return digits.length > 10 ? digits.substring(digits.length - 10) : digits;
  }

  /// How many customers [id] has referred.
  Future<int> countReferred(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
        'SELECT COUNT(*) AS count FROM customers WHERE referred_by = ?', [id]);
    return rows.single['count'] as int;
  }

  Future<List<Customer>> search(String query) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'customers',
      where: 'is_active = 1 AND (name LIKE ? OR phone LIKE ?)',
      whereArgs: ['%$query%', '%$query%'],
      orderBy: 'name ASC',
    );
    return rows.map((r) => Customer.fromMap(r)).toList();
  }
}
