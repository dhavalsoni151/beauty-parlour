import '../app_database.dart';

class CustomPriceDao {
  Future<Map<int, int>> getCustomerPrices(int customerId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'customer_service_prices',
      columns: ['service_id', 'custom_price'],
      where: 'customer_id = ?',
      whereArgs: [customerId],
    );
    return {
      for (final row in rows)
        (row['service_id'] as num).toInt(): (row['custom_price'] as num)
            .toInt(),
    };
  }

  Future<Map<int, int>> getGroupPrices(int groupId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'group_service_prices',
      columns: ['service_id', 'custom_price'],
      where: 'group_id = ?',
      whereArgs: [groupId],
    );
    return {
      for (final row in rows)
        (row['service_id'] as num).toInt(): (row['custom_price'] as num)
            .toInt(),
    };
  }

  Future<int?> getCustomerPrice(int customerId, int serviceId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'customer_service_prices',
      columns: ['custom_price'],
      where: 'customer_id = ? AND service_id = ?',
      whereArgs: [customerId, serviceId],
      limit: 1,
    );
    return rows.isEmpty ? null : (rows.single['custom_price'] as num).toInt();
  }

  Future<int?> getLowestGroupPrice(int customerId, int serviceId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
      '''
      SELECT MIN(gsp.custom_price) AS custom_price
      FROM group_service_prices gsp
      JOIN customer_group_members m ON m.group_id = gsp.group_id
      WHERE m.customer_id = ? AND gsp.service_id = ?
      ''',
      [customerId, serviceId],
    );
    final price = rows.single['custom_price'];
    return price == null ? null : (price as num).toInt();
  }

  Future<double> resolvePrice({
    required int customerId,
    required int serviceId,
    required double normalPrice,
  }) async {
    final customerPrice = await getCustomerPrice(customerId, serviceId);
    if (customerPrice != null) return customerPrice.toDouble();

    final groupPrice = await getLowestGroupPrice(customerId, serviceId);
    if (groupPrice != null) return groupPrice.toDouble();

    return normalPrice.roundToDouble();
  }

  Future<void> saveCustomerPrice({
    required int customerId,
    required int serviceId,
    required int customPrice,
  }) => _save(
    table: 'customer_service_prices',
    ownerColumn: 'customer_id',
    ownerId: customerId,
    serviceId: serviceId,
    customPrice: customPrice,
  );

  Future<void> saveGroupPrice({
    required int groupId,
    required int serviceId,
    required int customPrice,
  }) => _save(
    table: 'group_service_prices',
    ownerColumn: 'group_id',
    ownerId: groupId,
    serviceId: serviceId,
    customPrice: customPrice,
  );

  Future<void> deleteCustomerPrice(int customerId, int serviceId) =>
      _delete('customer_service_prices', 'customer_id', customerId, serviceId);

  Future<void> deleteGroupPrice(int groupId, int serviceId) =>
      _delete('group_service_prices', 'group_id', groupId, serviceId);

  Future<void> _save({
    required String table,
    required String ownerColumn,
    required int ownerId,
    required int serviceId,
    required int customPrice,
  }) async {
    if (customPrice < 0) {
      throw ArgumentError.value(
        customPrice,
        'customPrice',
        'Must be zero or more',
      );
    }
    final db = await AppDatabase.instance.database;
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      table,
      columns: ['id'],
      where: '$ownerColumn = ? AND service_id = ?',
      whereArgs: [ownerId, serviceId],
      limit: 1,
    );
    if (existing.isEmpty) {
      await db.insert(table, {
        ownerColumn: ownerId,
        'service_id': serviceId,
        'custom_price': customPrice,
        'created_date': now,
        'updated_date': now,
      });
    } else {
      await db.update(
        table,
        {'custom_price': customPrice, 'updated_date': now},
        where: '$ownerColumn = ? AND service_id = ?',
        whereArgs: [ownerId, serviceId],
      );
    }
  }

  Future<void> _delete(
    String table,
    String ownerColumn,
    int ownerId,
    int serviceId,
  ) async {
    final db = await AppDatabase.instance.database;
    await db.delete(
      table,
      where: '$ownerColumn = ? AND service_id = ?',
      whereArgs: [ownerId, serviceId],
    );
  }
}
