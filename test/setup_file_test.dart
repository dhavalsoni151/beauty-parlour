import 'dart:convert';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/providers/category_provider.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/setup_file.dart';
import 'package:beauty_parlour/features/setup/setup_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

/// A 1 by 1 pixel image.
const _pixel =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

Map<String, dynamic> _file() => {
      'kind': 'beauty_parlour_setup',
      'version': 1,
      'settings': <String, Object?>{
        'parlour_name': 'Glow Studio',
        'brand_primary': '0F6E66',
        'phone': '+91 98765 43210',
        'upi_id': 'glow@okbank',
        'hidden_features': 'coupons,expenses',
      },
      'logo': _pixel,
      'services': [
        {'category': 'Waxing', 'type': 'Rica Wax', 'name': 'Full Arms', 'price': 450, 'minutes': 30},
        <String, Object?>{'category': 'Hair', 'name': 'Haircut', 'price': 300.5, 'return_after_days': 45},
      ],
    };

List<int> _bytes(Object? json) => utf8.encode(jsonEncode(json));

Future<void> _emptyDatabase() async {
  final db = await AppDatabase.instance.database;
  for (final table in ['services', 'service_types', 'categories', 'settings', 'images']) {
    await db.delete(table);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTestDatabase();

  test('a file from one phone sets up another in the same way', () async {
    await (await SetupFile.read(_bytes(_file()))).save();
    final made = await SetupFile.create();
    await _emptyDatabase();

    final file = await SetupFile.read(utf8.encode(made));
    await file.save();
    final settings = SettingsProvider();
    await settings.loadSettings();
    expect(settings.parlourName, 'Glow Studio');
    expect(settings.brand.primary, 0xFF0F6E66);
    expect(settings.brand.logo, isNotNull);
    expect(settings.upiId, 'glow@okbank');
    expect([for (final f in settings.hiddenFeatures) f.name], ['coupons', 'expenses']);
    expect({
      for (final s in await ServiceDao().getServices())
        (s.serviceTypeName, s.name, s.defaultPrice, s.durationMinutes, s.returnAfterDays),
    }, {
      ('Rica Wax', 'Full Arms', 450.0, 30, null),
      (null, 'Haircut', 300.5, null, 45),
    });

    // Loading it again adds nothing twice.
    await file.save();
    expect(await ServiceDao().getServices(), hasLength(2));
  });

  test('customers, records, the PIN and hidden services are never written', () async {
    final settings = SettingsProvider();
    await settings.updateSetting('parlour_name', 'Glow');
    await settings.setPin('1234');
    await settings.updateSetting('unfinished_bill', '{"customer_name":"Private Person"}');
    await settings.updateSetting('licence_key', 'ABC-123');
    await addParlourData();
    await CustomerDao().insert(const Customer(
        name: 'Private Person', phone: '9123456789', createdDate: billDate));
    await addBill();
    final cut = (await ServiceDao().getServices()).firstWhere((s) => s.name == 'Cut');
    await (await AppDatabase.instance.database)
        .update('services', {'is_active': 0}, where: 'id = ?', whereArgs: [cut.id]);

    final made = await SetupFile.create();
    for (final private in ['Private', '9123456789', 'Asha', 'pin', 'licence', 'ABC-123', 'Cut']) {
      expect(made, isNot(contains(private)));
    }
    expect(jsonDecode(made)['settings'], {'parlour_name': 'Glow'});
    expect([for (final s in jsonDecode(made)['services'] as List) s['name']],
        unorderedEquals(['Colour', 'Facial']));
  });

  test('a file that is not right is refused, and says why', () async {
    Future<void> refuses(Object? json, String why) => expectLater(
        SetupFile.read(json is List<int> ? json : _bytes(json)),
        throwsA(isA<SetupFileException>().having((e) => e.message, 'message', contains(why))),
        reason: why);
    Map<String, dynamic> withSetting(String key, Object? value) =>
        _file()..['settings'][key] = value;
    Map<String, dynamic> withService(Map<String, Object?> change) =>
        _file()..['services'][1].addAll(change);

    await refuses([0xFF, 0x00], 'not a setup file');
    await refuses(utf8.encode('{"kind":'), 'not a setup file');
    await refuses([1], 'not a setup file');
    await refuses({'customers': <Object>[]}, 'This is a backup');
    await refuses(_file()..['version'] = 2, 'newer version');
    await refuses(_file()..['customers'] = [], 'must not have');
    for (final key in ['pin_hash', 'pin_enabled', 'licence_key', 'setup_step']) {
      await refuses(withSetting(key, 'x'), 'must not have');
    }
    await refuses(_file()..['settings'].remove('parlour_name'), 'no parlour name');
    await refuses(withSetting('parlour_name', '  '), 'parlour name');
    await refuses(withSetting('upi_id', 'not an id'), 'UPI ID');
    await refuses(withSetting('brand_primary', 'pink'), 'colour');
    await refuses(withSetting('hidden_features', 'coupons,everything'), 'hidden features');
    await refuses(withSetting('review_link', 'javascript:x'), 'review link');
    await refuses(withSetting('phone', 5), 'phone number');
    await refuses(_file()..['logo'] = 'bm90IGFuIGltYWdl', 'logo');
    await refuses(withService({'price': -1}), 'Service 2 in this file has no valid price');
    await refuses(withService({'price': '300'}), 'no valid price');
    await refuses(withService({'name': ''}), 'no valid name');
    await refuses(withService({'minutes': 0}), 'time');
    await refuses(withService({'notes': 'x'}), 'must not have');
    await refuses(withService({'category': 'waxing', 'type': 'rica wax', 'name': 'FULL ARMS'}),
        'same name');
  });

  test('when saving fails, nothing is kept', () async {
    final file = await SetupFile.read(_bytes(_file()));
    await failOn('INSERT ON services');
    await expectLater(file.save(), throwsA(anything));
    expect(await SettingsDao().getSetting('parlour_name'), isNull);
    expect(await ImageDao().getAll(), isEmpty);
    expect(await CategoryDao().getAll(), isEmpty);
  });

  testWidgets('the set-up shows what is in the file before using it', (tester) async {
    Object? picked = {'kind': 'something else'};
    await openScreen(tester, SetupScreen(pickSetupFile: () async => _bytes(picked)));
    Future<void> tap(String text) async {
      await tester.scrollUntilVisible(find.text(text), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.text(text));
      await settleApp(tester);
    }

    await tap('I Have a Setup File');
    expect(find.text('This is not a setup file.'), findsOneWidget);
    expect(find.text('Welcome'), findsOneWidget);

    picked = _file();
    await tap('I Have a Setup File');
    expect(find.textContaining('UPI ID: glow@okbank'), findsOneWidget);
    expect(find.textContaining('2 services'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await settleApp(tester);
    expect(await tester.runAsync(() => SettingsDao().getSetting('parlour_name')), isNull);

    await tap('I Have a Setup File');
    await tester.tap(find.text('Use It'));
    await settleApp(tester);
    expect(find.text('Step 1 of 5'), findsOneWidget);
    expect(find.text('Glow Studio'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    final screen = tester.element(find.byType(SetupScreen));
    expect(screen.read<ServiceProvider>().allServices, hasLength(2));
    for (final next in ['Next', 'Skip', 'Next', 'Skip']) {
      await tap(next);
    }
    expect(find.textContaining('You have 2 services'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
