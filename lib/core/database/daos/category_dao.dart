import '../../l10n/l10n.dart';
import '../app_database.dart';
import '../../models/customer_models.dart';
import 'db_exceptions.dart';

class CategoryDao {
  /// Returns all categories with aggregated active service-type and service
  /// counts, ordered for display.
  Future<List<Category>> getAll({bool activeOnly = false}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT c.*,
        (SELECT COUNT(*) FROM service_types st
           WHERE st.category_id = c.id AND st.is_active = 1) AS service_type_count,
        (SELECT COUNT(*) FROM services s
           WHERE s.category_id = c.id AND s.is_active = 1) AS service_count
      FROM categories c
      ${activeOnly ? 'WHERE c.is_active = 1' : ''}
      ORDER BY c.display_order ASC, c.name ASC
    ''');
    return rows.map((r) => Category.fromMap(r)).toList();
  }

  Future<Category?> get(int id) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query('categories', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Category.fromMap(rows.first);
  }

  /// True if another ACTIVE category already uses [name] (case-insensitive),
  /// excluding [excludeId].
  Future<bool> nameExists(String name, {int? excludeId}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'categories',
      where: 'is_active = 1 AND LOWER(name) = ?${excludeId != null ? ' AND id != ?' : ''}',
      whereArgs: [name.trim().toLowerCase(), if (excludeId != null) excludeId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<int> insert(Category category) async {
    if (await nameExists(category.name)) {
      throw DuplicateException(tr('A category named "{category}" already exists.',
          {'category': category.name}));
    }
    final db = await AppDatabase.instance.database;
    return db.insert('categories', category.toMap());
  }

  Future<int> update(Category category) async {
    if (await nameExists(category.name, excludeId: category.id)) {
      throw DuplicateException(tr('A category named "{category}" already exists.',
          {'category': category.name}));
    }
    final db = await AppDatabase.instance.database;
    return db.update(
      'categories',
      {...category.toMap(), 'updated_date': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [category.id],
    );
  }

  Future<void> updateDisplayOrder(int id, int displayOrder) async {
    final db = await AppDatabase.instance.database;
    await db.update('categories', {'display_order': displayOrder},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Deletes a category, but only if it has no service types and no services
  /// (directly or historically) referencing it. Throws [InUseException] if
  /// the category is still in use, so the UI can show a friendly message
  /// instead of failing on a foreign-key constraint.
  Future<void> delete(int id) async {
    final db = await AppDatabase.instance.database;
    if (await isLinked(db, 'category_id', id, const [
      'service_types',
      'services',
      'visit_services',
      'appointments',
      'appointment_services',
      'package_services',
    ])) {
      throw InUseException(
          tr('This category cannot be deleted because it still has service types '
          'or services, or is used in past visits, appointments or packages. '
          'Deactivate it instead, or remove/reassign its service types and '
          'services first.'));
    }
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }
}
