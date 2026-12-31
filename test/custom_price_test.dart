import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/package_models.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/test_database.dart';

void main() {
  useTestDatabase();

  test('customer then lowest group then normal price is resolved', () async {
    final customer = await CustomerDao().insert(
      Customer(name: 'Asha', createdDate: '2026-01-01T10:00:00.000'),
    );
    final vip = await CustomerGroupDao().save('VIP');
    final bridal = await CustomerGroupDao().save('Bridal');
    await CustomerGroupDao().setMember(vip, customer, true);
    await CustomerGroupDao().setMember(bridal, customer, true);

    final category = await CategoryDao().insert(
      Category(name: 'Hair', createdDate: '2026-01-01T10:00:00.000'),
    );
    final service = await ServiceDao().insert(
      Service(
        categoryId: category,
        name: 'Cut',
        defaultPrice: 500,
        createdDate: '2026-01-01T10:00:00.000',
      ),
    );
    final prices = CustomPriceDao();

    expect(
      await prices.resolvePrice(
        customerId: customer,
        serviceId: service,
        normalPrice: 500,
      ),
      500,
    );

    await prices.saveGroupPrice(
      groupId: vip,
      serviceId: service,
      customPrice: 450,
    );
    await prices.saveGroupPrice(
      groupId: bridal,
      serviceId: service,
      customPrice: 425,
    );
    expect(
      await prices.resolvePrice(
        customerId: customer,
        serviceId: service,
        normalPrice: 500,
      ),
      425,
    );

    await prices.saveCustomerPrice(
      customerId: customer,
      serviceId: service,
      customPrice: 400,
    );
    expect(
      await prices.resolvePrice(
        customerId: customer,
        serviceId: service,
        normalPrice: 500,
      ),
      400,
    );

    await prices.deleteCustomerPrice(customer, service);
    expect(await prices.getCustomerPrice(customer, service), isNull);
    expect(await prices.getLowestGroupPrice(customer, service), 425);

    await prices.deleteGroupPrice(vip, service);
    await prices.deleteGroupPrice(bridal, service);
    expect(
      await prices.resolvePrice(
        customerId: customer,
        serviceId: service,
        normalPrice: 499.4,
      ),
      499,
    );
  });

  test('zero and negative customer prices are handled correctly', () async {
    final customer = await CustomerDao().insert(
      Customer(name: 'Asha', createdDate: '2026-01-01T10:00:00.000'),
    );
    final category = await CategoryDao().insert(
      Category(name: 'Hair', createdDate: '2026-01-01T10:00:00.000'),
    );
    final service = await ServiceDao().insert(
      Service(
        categoryId: category,
        name: 'Cut',
        defaultPrice: 500,
        createdDate: '2026-01-01T10:00:00.000',
      ),
    );
    final prices = CustomPriceDao();

    await prices.saveCustomerPrice(
      customerId: customer,
      serviceId: service,
      customPrice: 0,
    );
    expect(
      await prices.resolvePrice(
        customerId: customer,
        serviceId: service,
        normalPrice: 500,
      ),
      0,
    );
    await expectLater(
      prices.saveCustomerPrice(
        customerId: customer,
        serviceId: service,
        customPrice: -1,
      ),
      throwsArgumentError,
    );
  });

  test(
    'billing uses custom prices but packages keep their bundle price',
    () async {
      final customer = await CustomerDao().insert(
        Customer(name: 'Asha', createdDate: '2026-01-01T10:00:00.000'),
      );
      final category = await CategoryDao().insert(
        Category(name: 'Hair', createdDate: '2026-01-01T10:00:00.000'),
      );
      final service = await ServiceDao().insert(
        Service(
          categoryId: category,
          name: 'Cut',
          defaultPrice: 500,
          createdDate: '2026-01-01T10:00:00.000',
        ),
      );
      final serviceModel = await ServiceDao().get(service);
      await CustomPriceDao().saveCustomerPrice(
        customerId: customer,
        serviceId: service,
        customPrice: 400,
      );

      final draft = BillDraft();
      await draft.toggle(serviceModel!, customerId: customer);
      expect(draft.lines.single.price, 400);
      draft.remove(draft.lines.single);

      final package = Package(
        id: 1,
        name: 'Bridal',
        packagePrice: 300,
        startDate: '2026-01-01',
        expiryDate: '2026-12-31',
        createdDate: '2026-01-01T10:00:00.000',
        services: [
          PackageService(
            packageId: 1,
            serviceId: service,
            categoryId: category,
            categoryNameSnapshot: 'Hair',
            serviceNameSnapshot: 'Cut',
            normalPrice: 500,
            packageServiceAmount: 300,
          ),
        ],
      );
      draft.applyPackage(package);
      await draft.applyCustomPrices(customer);
      expect(draft.lines.single.price, 300);
    },
  );
}
