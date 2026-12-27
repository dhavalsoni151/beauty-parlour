import 'dart:convert';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../database/database.dart';
import '../models/app_feature.dart';
import '../models/brand.dart';
import '../models/message_template.dart';
import '../models/visit_models.dart';
import '../theme/brand_colours.dart';
import '../utils/fit_image.dart';
import '../utils/upi.dart';
import 'record_import.dart';

class SetupFileException implements UserMessageException {
  @override
  final String message;
  const SetupFileException(this.message);
}

/// A parlour's branding, services and settings, prepared on another phone and
/// loaded during the set-up.
///
/// It only holds what is listed here, and a file with anything else is
/// refused. So it can't carry customers, records, a PIN or a licence key.
class SetupFile {
  final Map<String, String> settings;
  final Uint8List? logo;
  final List<ServiceRow> services;
  const SetupFile._(this.settings, this.logo, this.services);

  static const _kind = 'beauty_parlour_setup';
  static const _version = 1;
  static const _maxBytes = 4 * 1024 * 1024;
  static const _maxServices = 1000;

  String get parlourName => settings['parlour_name']!;
  String? get upiId => settings['upi_id'];

  /// The settings a file may hold: what each is called, and whether a value is
  /// allowed.
  static final Map<String, (String, bool Function(String))> _allowed = {
    'parlour_name': ('parlour name', _upTo(80)),
    'brand_tagline': ('tagline', (v) => v.length <= 60),
    'brand_primary': ('colour', (v) => BrandColour.parse(v) != null),
    'owner_name': ('owner name', _upTo(80)),
    'phone': (
      'phone number',
      (v) => RegExp(r'^\d{7,15}$').hasMatch(v.replaceAll(RegExp(r'[\s()+-]'), '')),
    ),
    'address': ('address', _upTo(300)),
    'instagram': ('Instagram name', (v) => Brand.instagramName(v) != null),
    'website': ('website', (v) => RegExp(r'^\S+\.\S{2,}$').hasMatch(v)),
    'map_link': ('map link', _isLink),
    'review_link': ('Google review link', _isLink),
    'upi_id': ('UPI ID', isUpiId),
    'default_payment_method': (
      'payment method',
      (v) => PaymentMethodX.all.any((m) => m.dbValue == v),
    ),
    RewardDao.setting: ('loyalty reward', (v) => RewardDao.percentFrom(v) != null),
    Brand.footerKey: ('message footer', _namesFrom(ContactDetail.values)),
    'hidden_features': ('hidden features', _namesFrom(AppFeature.values)),
    for (final t in MessageTemplate.values) t.settingKey: (t.title.toLowerCase(), _upTo(3000)),
  };

  static bool Function(String) _upTo(int length) =>
      (v) => v.trim().isNotEmpty && v.length <= length;

  static bool _isLink(String v) => RegExp(r'^https?://\S+$').hasMatch(v);

  static bool Function(String) _namesFrom(List<Enum> values) =>
      (v) => v.split(',').every((name) => values.any((e) => e.name == name));

  /// This parlour's own set-up, as the text of a file.
  static Future<String> create() async {
    final saved = await SettingsDao().getSettings();
    if ((saved['parlour_name'] ?? '').trim().isEmpty) {
      throw const SetupFileException('Enter the parlour\'s name first, in Parlour Details.');
    }
    final logo = (await ImageDao().getAll())[ImageDao.logo];
    final categories = {
      for (final c in await CategoryDao().getAll(activeOnly: true)) c.id!: c.name,
    };
    final hiddenTypes = await inactiveServiceTypes();
    return const JsonEncoder.withIndent('  ').convert({
      'kind': _kind,
      'version': _version,
      'settings': {
        // An old value that would be refused is left out.
        for (final MapEntry(:key, value: (_, isValid)) in _allowed.entries)
          if (saved[key] case final value?
              when (value.isNotEmpty || key == 'brand_tagline') && isValid(value))
            key: value,
      },
      if (logo != null) 'logo': base64Encode(logo),
      'services': [
        for (final s in await ServiceDao().getServices(activeOnly: true))
          if (categories[s.categoryId] case final category?
              when !hiddenTypes.contains(serviceTypeKey(category, s.serviceTypeName)))
            {
              'category': category,
              if (s.serviceTypeName != null) 'type': s.serviceTypeName,
              'name': s.name,
              'price': s.defaultPrice,
              if (s.durationMinutes != null) 'minutes': s.durationMinutes,
              if (s.returnAfterDays != null) 'return_after_days': s.returnAfterDays,
            },
      ],
    });
  }

  /// Checks all of [bytes]. Throws a [SetupFileException] that says what is
  /// wrong; nothing is saved here.
  static Future<SetupFile> read(List<int> bytes) async {
    const notOne = SetupFileException('This is not a setup file.');
    if (bytes.length > _maxBytes) throw notOne;
    final Object? data;
    try {
      data = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw notOne;
    }
    if (data is! Map<String, dynamic>) throw notOne;
    if (data['kind'] != _kind) {
      throw data.containsKey('customers')
          ? const SetupFileException(
              'This is a backup, not a setup file. Go back and tap I Have a Backup.')
          : notOne;
    }
    final version = data['version'];
    if (version is! int || version < 1) throw notOne;
    if (version > _version) {
      throw const SetupFileException(
          'This file was made by a newer version of the app. Update the app, then try again.');
    }
    _onlyKeys(data, const {'kind', 'version', 'settings', 'logo', 'services'});

    final settings = data['settings'];
    if (settings is! Map<String, dynamic>) throw notOne;
    _onlyKeys(settings, _allowed.keys.toSet());
    for (final MapEntry(:key, :value) in settings.entries) {
      final (name, isValid) = _allowed[key]!;
      if (value is! String || !isValid(value)) {
        throw SetupFileException('The $name in this file is not valid.');
      }
    }
    if (!settings.containsKey('parlour_name')) {
      throw const SetupFileException('This file has no parlour name.');
    }

    return SetupFile._(settings.cast(), await _readLogo(data['logo']), _readServices(data['services']));
  }

  static void _onlyKeys(Map<String, dynamic> map, Set<String> allowed) {
    for (final key in map.keys) {
      if (!allowed.contains(key)) {
        throw const SetupFileException(
            'This file holds something a setup file must not have, so it was not used.');
      }
    }
  }

  static Future<Uint8List?> _readLogo(Object? value) async {
    if (value == null) return null;
    try {
      return await fitImage(base64Decode(value as String), maxSide: 512);
    } catch (_) {
      throw const SetupFileException('The logo in this file is not an image the app can read.');
    }
  }

  static List<ServiceRow> _readServices(Object? value) {
    if (value == null) return const [];
    if (value is! List || value.length > _maxServices) {
      throw const SetupFileException('The services in this file are not valid.');
    }
    final seen = <(String, String, String)>{};
    final services = <ServiceRow>[];
    for (final (i, item) in value.indexed) {
      Never fail(String what) =>
          throw SetupFileException('Service ${i + 1} in this file has $what.');
      if (item is! Map<String, dynamic>) fail('no details');
      _onlyKeys(
          item, const {'category', 'type', 'name', 'price', 'minutes', 'return_after_days'});
      String text(String key) => switch (item[key]) {
            final String t when t.trim().isNotEmpty && t.length <= 100 => t.trim(),
            _ => fail('no valid $key'),
          };
      int? number(String key, int max) => switch (item[key]) {
            null => null,
            final int n when n > 0 && n <= max => n,
            _ => fail('a time that is not valid'),
          };
      final price = item['price'];
      if (price is! num || !price.isFinite || price < 0 || price > 10000000) {
        fail('no valid price');
      }
      final row = ServiceRow(
        text('category'),
        item['type'] == null ? null : text('type'),
        text('name'),
        price.toDouble(),
        number('minutes', 24 * 60),
        number('return_after_days', 3650),
      );
      if (!seen.add(serviceKey(row.category, row.type, row.name))) {
        fail('the same name as one before it');
      }
      services.add(row);
    }
    return services;
  }

  /// Saves everything, or nothing if anything goes wrong. Services the parlour
  /// already has are left as they are.
  Future<void> save() async {
    final saved = await savedServices();
    final added = ImportPreview(
      ImportKind.services,
      services: [
        for (final s in services)
          if (!saved.containsKey(serviceKey(s.category, s.type, s.name))) s,
      ],
      duplicates: const [],
      errors: const [],
    );
    final db = await AppDatabase.instance.database;
    await db.transaction((txn) async {
      for (final MapEntry(:key, :value) in settings.entries) {
        await txn.insert('settings', {'key': key, 'value': value},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (logo case final logo?) {
        await txn.insert('images', {'name': ImageDao.logo, 'data': base64Encode(logo)},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await added.saveIn(txn);
    });
  }
}
