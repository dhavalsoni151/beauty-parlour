import '../app_database.dart';
import '../../models/customer_models.dart';
import 'db_exceptions.dart';

class CustomerDao {
  Future<int> insert(Customer customer) async {
    final db = await AppDatabase.instance.database;
    return db.insert('customers', customer.toMap());
  }

  Future<int> update(Customer customer) async {
    if (customer.referredBy == customer.id) throw SelfReferralException();
    final db = await AppDatabase.instance.database;
    return db.update('customers', customer.toMap(),
        where: 'id = ?', whereArgs: [customer.id]);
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
