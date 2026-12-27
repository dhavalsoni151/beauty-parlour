import '../../models/customer_models.dart';
import '../../models/visit_models.dart';
import '../app_database.dart';

typedef SearchResults = ({List<Customer> customers, List<Visit> bills, List<Service> services});

class SearchDao {
  /// The most results shown for each kind.
  static const limit = 20;

  /// Finds [text] in customers' names and phone numbers, in bills by customer,
  /// service or bill number, and in service names. Each list has one more than
  /// [limit] when there are more. A cancelled bill or inactive record is found
  /// too, as someone may be looking for it.
  Future<SearchResults> search(String text) async {
    final query = text.trim();
    if (query.isEmpty) return (customers: <Customer>[], bills: <Visit>[], services: <Service>[]);
    // % and _ are typed as text, not as wildcards.
    final like = '%${query.replaceAllMapped(RegExp(r'[\\%_]'), (m) => '\\${m[0]}')}%';
    // Phone numbers are stored as typed, so spaces and dashes are ignored.
    final isNumber = RegExp(r'^[+#\d\s()-]+$').hasMatch(query);
    final digits = query.replaceAll(RegExp(r'\D'), '');
    final phone = isNumber && digits.length >= 3 ? '%$digits%' : '';
    final billNumber = isNumber ? int.tryParse(query.replaceFirst('#', '')) ?? -1 : -1;

    const matchesCustomer = '''
      (c.name LIKE ?1 ESCAPE '\\'
        OR (?2 <> '' AND REPLACE(REPLACE(c.phone, ' ', ''), '-', '') LIKE ?2))
    ''';
    final db = await AppDatabase.instance.database;
    final customers = await db.rawQuery('''
      SELECT c.* FROM customers c
      WHERE $matchesCustomer
      ORDER BY c.is_active DESC, c.name COLLATE NOCASE LIMIT ${limit + 1}
    ''', [like, phone]);
    // Read from the latest bill backwards, so common words stop early.
    final bills = await db.rawQuery('''
      SELECT v.*, c.name AS customer_name
      FROM visits v JOIN customers c ON c.id = v.customer_id
      WHERE v.id = ?3 OR $matchesCustomer
        OR EXISTS (SELECT 1 FROM visit_services vs
          WHERE vs.visit_id = v.id AND vs.service_name_snapshot LIKE ?1 ESCAPE '\\')
        OR EXISTS (SELECT 1 FROM visit_products vp
          WHERE vp.visit_id = v.id AND vp.product_name_snapshot LIKE ?1 ESCAPE '\\')
      ORDER BY v.id = ?3 DESC, v.visit_date DESC, v.id DESC LIMIT ${limit + 1}
    ''', [like, phone, billNumber]);
    final services = await db.rawQuery('''
      SELECT s.*, c.name AS category_name, st.name AS service_type_name
      FROM services s
      JOIN categories c ON c.id = s.category_id
      LEFT JOIN service_types st ON st.id = s.service_type_id
      WHERE s.name LIKE ?1 ESCAPE '\\' OR st.name LIKE ?1 ESCAPE '\\' OR c.name LIKE ?1 ESCAPE '\\'
      ORDER BY s.is_active DESC, s.name LIKE ?1 ESCAPE '\\' DESC, s.name COLLATE NOCASE
      LIMIT ${limit + 1}
    ''', [like]);
    return (
      customers: customers.map(Customer.fromMap).toList(),
      bills: bills.map(Visit.fromMap).toList(),
      services: services.map(Service.fromMap).toList(),
    );
  }
}
