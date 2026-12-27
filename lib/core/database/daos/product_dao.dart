import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';
import '../../models/gst.dart';
import '../../models/product.dart';
import '../../models/visit_models.dart';
import '../app_database.dart';
import 'bill_state.dart';
import 'db_exceptions.dart';

/// Products and their stock. What is left is never stored: it is the sum of
/// every change, so it always agrees with the history.
class ProductDao {
  static const _stock = '''
    (SELECT COALESCE(SUM(s.quantity), 0) FROM stock_changes s WHERE s.product_id = p.id)''';
  static const _select = 'SELECT p.*, $_stock AS stock FROM products p';

  /// Those in use come first, by name.
  Future<List<Product>> getAll({bool activeOnly = false}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      $_select ${activeOnly ? 'WHERE p.is_active = 1' : ''}
      ORDER BY p.is_active DESC, p.name COLLATE NOCASE
    ''');
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> get(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('$_select WHERE p.id = ?', [id]);
    return rows.isEmpty ? null : Product.fromMap(rows.first);
  }

  /// How many products are in use, and how many of those are running low.
  Future<({int all, int low})> getCounts() async {
    final db = await AppDatabase.instance.database;
    final row = (await db.rawQuery('''
      SELECT COUNT(*) AS n, COALESCE(SUM($_stock <= p.low_stock), 0) AS low
      FROM products p WHERE p.is_active = 1
    ''')).first;
    return (all: row['n'] as int, low: (row['low'] as num).toInt());
  }

  /// Adds [product] with [openingStock], or changes its details. Its stock only
  /// changes through [changeStock] and [countStock].
  Future<int> save(Product product, {int openingStock = 0}) async {
    final db = await AppDatabase.instance.database;
    return db.transaction((txn) async {
      final same = await txn.query('products',
          columns: ['id'],
          where: 'name = ? COLLATE NOCASE AND id != ?',
          whereArgs: [product.name, product.id ?? 0]);
      if (same.isNotEmpty) {
        throw DuplicateException(tr('There is already a product called {product}.',
            {'product': product.name}));
      }
      if (product.id != null) {
        await txn.update('products', product.toMap(), where: 'id = ?', whereArgs: [product.id]);
        return product.id!;
      }
      final id = await txn.insert('products', product.toMap());
      if (openingStock > 0) await _add(txn, id, StockChangeType.opening, openingStock);
      return id;
    });
  }

  /// Records [quantity] packs coming in, or going out when it is below zero.
  /// No more can go out than there are.
  Future<void> changeStock(int productId, StockChangeType type, int quantity,
      {String? note}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      final left = await _left(txn, productId);
      if (quantity < 0 && left + quantity < 0) {
        throw InUseException(tr('Only {value} left. If that is wrong, use Count Again.',
            {'value': left < 0 ? 0 : left}));
      }
      await _add(txn, productId, type, quantity, note: note);
    });
  }

  /// Makes the stock [counted], and records the difference.
  Future<void> countStock(int productId, int counted, {String? note}) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await _add(txn, productId, StockChangeType.counted,
          counted - await _left(txn, productId), note: note);
    });
  }

  /// Every change, latest first, with what was left after it.
  Future<List<StockChange>> getHistory(int productId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT * FROM stock_changes WHERE product_id = ? ORDER BY id
    ''', [productId]);
    var left = 0;
    final changes = [
      for (final r in rows)
        StockChange.fromMap({...r, 'stock_left': left += r['quantity'] as int}),
    ];
    return changes.reversed.toList();
  }

  /// The products [serviceId] uses, and how much of each.
  Future<List<({Product product, double amount})>> getUsedBy(int serviceId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT p.*, $_stock AS stock, u.amount
      FROM service_products u JOIN products p ON p.id = u.product_id
      WHERE u.service_id = ? ORDER BY p.name COLLATE NOCASE
    ''', [serviceId]);
    return [
      for (final r in rows)
        (product: Product.fromMap(r), amount: (r['amount'] as num).toDouble()),
    ];
  }

  /// Sets how much of a product a service uses. With zero it uses none.
  Future<void> setUse(int serviceId, int productId, double amount) async {
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      await txn.delete('service_products',
          where: 'service_id = ? AND product_id = ?', whereArgs: [serviceId, productId]);
      if (amount > 0) {
        await txn.insert('service_products',
            {'service_id': serviceId, 'product_id': productId, 'amount': amount});
      }
    });
  }

  /// What the products for one [serviceId] cost today.
  static Future<double> costOfService(DatabaseExecutor db, int? serviceId) async {
    if (serviceId == null) return 0;
    final rows = await db.rawQuery('''
      SELECT COALESCE(SUM(p.cost * u.amount / COALESCE(p.pack_size, 1)), 0) AS cost
      FROM service_products u JOIN products p ON p.id = u.product_id
      WHERE u.service_id = ?
    ''', [serviceId]);
    return (rows.first['cost'] as num).toDouble();
  }

  static Future<List<VisitProduct>> getOnBill(DatabaseExecutor db, int visitId) async {
    final rows = await db.query('visit_products',
        where: 'visit_id = ?', whereArgs: [visitId], orderBy: 'id');
    return rows.map(VisitProduct.fromMap).toList();
  }

  /// Puts [products] on a bill in place of those it had, as part of saving it.
  /// More can be sold than the app thinks there is, because the pack is on the
  /// counter and the count may be wrong.
  static Future<void> saveOnBill(
      DatabaseExecutor db, int visitId, List<VisitProduct> products, GstSettings? gst) async {
    await db.delete('visit_products', where: 'visit_id = ?', whereArgs: [visitId]);
    for (final p in products) {
      await db.insert('visit_products', {
        'visit_id': visitId,
        ...p.toMap(),
        'gst_rate': gst == null ? null : p.gstRate ?? await _gstRate(db, p.productId, gst),
      });
    }
    await matchStock(db, visitId);
  }

  static Future<double> _gstRate(DatabaseExecutor db, int productId, GstSettings gst) async {
    final rows = await db.query('products',
        columns: ['gst_rate'], where: 'id = ?', whereArgs: [productId]);
    return (rows.firstOrNull?['gst_rate'] as num?)?.toDouble() ?? gst.productRate;
  }

  /// Takes out what the bill sells now, less what was already taken out for it.
  /// A cancelled bill sells nothing, so everything goes back.
  static Future<void> matchStock(DatabaseExecutor db, int visitId) async {
    final rows = await db.rawQuery('''
      SELECT product_id, SUM(quantity) AS change FROM (
        SELECT vp.product_id, -vp.quantity AS quantity
        FROM visit_products vp JOIN visits v ON v.id = vp.visit_id
        WHERE v.id = ?1 AND ${notCancelled('v')}
        UNION ALL
        SELECT product_id, -quantity FROM stock_changes WHERE visit_id = ?1
      ) GROUP BY product_id
    ''', [visitId]);
    for (final row in rows) {
      final change = (row['change'] as num).toInt();
      if (change == 0) continue;
      await _add(db, row['product_id'] as int,
          change < 0 ? StockChangeType.sold : StockChangeType.returned, change,
          visitId: visitId);
    }
  }

  static Future<int> _left(DatabaseExecutor db, int productId) async =>
      ((await db.rawQuery(
              'SELECT COALESCE(SUM(quantity), 0) AS n FROM stock_changes WHERE product_id = ?',
              [productId]))
          .first['n'] as num)
          .toInt();

  static Future<void> _add(DatabaseExecutor db, int productId, StockChangeType type, int quantity,
          {String? note, int? visitId}) =>
      db.insert('stock_changes', {
        'product_id': productId,
        'type': type.name,
        'quantity': quantity,
        'note': (note ?? '').isEmpty ? null : note,
        'change_date': DateTime.now().toIso8601String(),
        'visit_id': visitId,
      });
}
