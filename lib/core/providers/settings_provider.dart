import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../database/database.dart';
import '../l10n/l10n.dart';
import '../models/app_feature.dart';
import '../models/brand.dart';
import '../models/gst.dart';
import '../models/message_template.dart';
import '../models/setup_step.dart';
import '../models/visit_models.dart';
import '../services/parlour_icon.dart';
import '../theme/brand_colours.dart';
import '../utils/fit_image.dart';
import '../utils/pin_hash.dart';

class SettingsProvider extends ChangeNotifier {
  final _settingsDao = SettingsDao();
  final _imageDao = ImageDao();
  Map<String, Uint8List> _images = {};
  Map<String, String> _settings = {};
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  Brand get brand => Brand.fromSettings(_settings, logo: _images[ImageDao.logo]);
  String get parlourName => brand.name;
  String get ownerName => _settings['owner_name'] ?? '';
  String get phone => _settings['phone'] ?? '';
  String get address => _settings['address'] ?? '';
  String get currency => _settings['currency'] ?? '₹';

  /// Chosen beforehand when billing or receiving a payment.
  PaymentMethod get defaultPaymentMethod =>
      PaymentMethodX.fromString(_settings['default_payment_method'] ?? '');

  Future<void> setDefaultPaymentMethod(PaymentMethod method) =>
      updateSetting('default_payment_method', method.dbValue);

  /// Light until the user chooses another.
  ThemeMode get themeMode =>
      ThemeMode.values.asNameMap()[_settings['theme_mode']] ?? ThemeMode.light;

  Future<void> setThemeMode(ThemeMode mode) => updateSetting('theme_mode', mode.name);

  /// Whether customers' chats open in WhatsApp Business. The other WhatsApp is
  /// used when the chosen one isn't installed.
  bool get usesWhatsAppBusiness => _settings['whatsapp_app'] == 'business';

  Future<void> setUsesWhatsAppBusiness(bool use) =>
      updateSetting('whatsapp_app', use ? 'business' : 'standard');

  /// The links last ticked for a bill, by name, or null before a first choice.
  /// See `BillLink`.
  Set<String>? get billLinks => _settings['bill_links']?.split(',').toSet();

  Future<void> setBillLinks(Iterable<String> names) =>
      updateSetting('bill_links', names.join(','));

  /// Whether a message goes with the PDF of a bill.
  bool get sendsBillMessage => _settings['bill_message'] != 'off';

  Future<void> setSendsBillMessage(bool on) =>
      updateSetting('bill_message', on ? 'on' : 'off');

  /// The home screen widget reads this setting from the database.
  static const _languageKey = 'language';

  Future<void> setLanguage(AppLanguage language) async {
    await _settingsDao.setSetting(_languageKey, language.code);
    _settings[_languageKey] = language.code;
    await language.use();
    notifyListeners();
  }

  /// English until the user chooses another. The demo has no setting of its
  /// own, and goes on in the language that was used before it.
  Future<void> _useLanguage() async {
    final code = _settings[_languageKey];
    if (code == null && AppDatabase.instance.isDemo) return;
    try {
      await AppLanguage.fromCode(code).use();
    } catch (e) {
      debugPrint('Loading the translations failed: $e');
    }
  }

  /// Net sales to reach each month, or null when not set.
  double? get monthlyTarget {
    final target = double.tryParse(_settings['monthly_sales_target'] ?? '') ?? 0;
    return target > 0 ? target : null;
  }

  GstSettings get gst => GstSettings.from(_settings);

  Future<void> saveGst(Map<String, String> values) async {
    for (final MapEntry(:key, :value) in values.entries) {
      await _save(key, value);
    }
    notifyListeners();
  }

  /// The share of every bill the customer can use later, or null when off.
  double? get loyaltyPercent => RewardDao.percentFrom(_settings[RewardDao.setting]);

  Future<void> setLoyaltyPercent(double? percent) =>
      updateSetting(RewardDao.setting, percent == null ? '' : '$percent');

  /// Whether the home screen widget shows customers' names. Anyone near the
  /// phone can read them. The widget reads this setting from the database.
  bool get widgetShowsNames => _settings['widget_show_names'] == 'true';

  Future<void> setWidgetShowsNames(bool show) =>
      updateSetting('widget_show_names', '$show');

  // ── Set-up of a new install ──────────────────────────────────────────────

  static const _setupKey = 'setup_step';

  SetupStep get savedSetupStep =>
      SetupStep.values.asNameMap()[_settings[_setupKey]] ?? SetupStep.welcome;

  /// Null saves that the set-up is finished.
  Future<void> saveSetupStep(SetupStep? step) =>
      updateSetting(_setupKey, step?.name ?? SetupStep.done);

  /// The step to start or go on with, or null when there is nothing to set up:
  /// it was finished, or the app was in use before, here or in a backup.
  Future<SetupStep?> pendingSetup() async {
    final saved = _settings[_setupKey];
    if (saved == SetupStep.done) return null;
    final hasName = (_settings['parlour_name'] ?? '').isNotEmpty;
    if (saved == null && hasName) return null;
    return await BackupService().hasRecords() ? null : savedSetupStep;
  }

  /// Whether the user was told that reminders can be late, which is done once.
  bool get wasAskedForAlarms => _settings['alarms_asked'] == 'true';

  Future<void> setAskedForAlarms() => updateSetting('alarms_asked', 'true');

  // ── Getting started ──────────────────────────────────────────────────────

  /// Whether the home screen shows the first things to do. Only after the
  /// set-up, so a parlour that already used the app never sees them.
  bool get showsFirstSteps =>
      _settings[_setupKey] == SetupStep.done && _settings['first_steps_hidden'] != 'true';

  Future<void> hideFirstSteps() => updateSetting('first_steps_hidden', 'true');

  // ── Features ─────────────────────────────────────────────────────────────

  /// Everything is shown until the user hides it.
  Set<AppFeature> get hiddenFeatures {
    final names = (_settings['hidden_features'] ?? '').split(',');
    return {for (final f in AppFeature.values) if (names.contains(f.name)) f};
  }

  bool shows(AppFeature feature) => !hiddenFeatures.contains(feature);

  Future<void> setFeatureShown(AppFeature feature, bool shown) {
    final hidden = hiddenFeatures;
    shown ? hidden.remove(feature) : hidden.add(feature);
    return updateSetting('hidden_features', [for (final f in hidden) f.name].join(','));
  }

  // ── Messages ─────────────────────────────────────────────────────────────

  String messageTemplate(MessageTemplate template) =>
      _settings[template.settingKey] ?? template.standardText;

  /// An empty [text], or the standard one, goes back to the standard message.
  Future<void> setMessageTemplate(MessageTemplate template, String text) async {
    final value = text.trim();
    if (value.isEmpty || value == template.standardText) {
      await _remove(template.settingKey);
    } else {
      await _save(template.settingKey, value);
    }
    notifyListeners();
  }

  /// Added to birthday messages; empty when there is no offer.
  String get birthdayOffer => _settings['birthday_offer'] ?? '';

  /// Days after the birthday the offer can still be used, or null for no limit.
  int? get birthdayOfferDays => int.tryParse(_settings['birthday_offer_days'] ?? '');

  Future<void> setBirthdayOffer(String offer, int? days) async {
    await _save('birthday_offer', offer.trim());
    await _save('birthday_offer_days', days?.toString() ?? '');
    notifyListeners();
  }

  /// Where customers are asked to leave a review; empty when not set.
  String get reviewLink => _settings['review_link'] ?? '';

  /// Where UPI payments go, or empty to show the uploaded image instead.
  String get upiId => _settings['upi_id'] ?? '';

  // ── Payment scanner (QR code) image ──────────────────────────────────────

  /// The uploaded image of the parlour's own QR code, shown to customers when
  /// no UPI ID is set.
  Uint8List? get paymentCodeImage => _images[ImageDao.paymentCode];

  Future<void> setPaymentCodeImage(Uint8List bytes) async {
    final image = await fitImage(bytes, maxSide: 800);
    await _imageDao.save(ImageDao.paymentCode, image);
    _images[ImageDao.paymentCode] = image;
    await _remove(_oldPaymentCodeKey);
    notifyListeners();
  }

  Future<void> clearPaymentCodeImage() async {
    await _imageDao.delete(ImageDao.paymentCode);
    _images.remove(ImageDao.paymentCode);
    await _remove(_oldPaymentCodeKey);
    notifyListeners();
  }

  /// Before schema version 21 the image was a file that backups left out. This
  /// copies it into the database. The file stays, for restoring a backup that
  /// was made earlier on this phone.
  static const _oldPaymentCodeKey = 'scanner_image_path';

  Future<void> _adoptPaymentCodeFile() async {
    final path = _settings[_oldPaymentCodeKey] ?? '';
    if (path.isEmpty || paymentCodeImage != null) return;
    try {
      final file = File(path);
      if (await file.exists()) await setPaymentCodeImage(await file.readAsBytes());
    } catch (e) {
      debugPrint('Copying the payment QR image failed: $e'); // tried again next time
    }
  }

  // ── Backup reminder ──────────────────────────────────────────────────────

  static const Duration backupReminderAfter = Duration(days: 7);
  static const Duration _backupSnooze = Duration(days: 1);

  /// When the data was last shared as a backup, or null if never.
  DateTime? get lastBackupAt =>
      DateTime.tryParse(_settings['last_backup_at'] ?? '');

  Future<void> recordBackup(DateTime exportedAt) =>
      updateSetting('last_backup_at', exportedAt.toIso8601String());

  /// Hides the reminder until tomorrow.
  Future<void> snoozeBackupReminder({DateTime? now}) => updateSetting(
      'backup_reminder_snoozed_until',
      (now ?? DateTime.now()).add(_backupSnooze).toIso8601String());

  /// True when the last backup is more than [backupReminderAfter] old, or was
  /// never made. Callers should first check that there is data worth saving.
  bool isBackupDue({DateTime? now}) {
    final at = now ?? DateTime.now();
    final snoozedUntil =
        DateTime.tryParse(_settings['backup_reminder_snoozed_until'] ?? '');
    if (snoozedUntil != null && at.isBefore(snoozedUntil)) return false;
    final last = lastBackupAt;
    return last == null || at.difference(last) > backupReminderAfter;
  }

  // ── App PIN lock ─────────────────────────────────────────────────────────

  bool get isPinEnabled => _settings['pin_enabled'] == 'true' && hasPin;
  bool get hasPin => (_settings['pin_hash'] ?? '').isNotEmpty;

  /// Whether a fingerprint opens the app too. The PIN always works, and without
  /// one there is nothing to open.
  bool get usesFingerprint => isPinEnabled && _settings['fingerprint_unlock'] == 'true';

  Future<void> setUsesFingerprint(bool use) => updateSetting('fingerprint_unlock', '$use');

  /// Wrong PINs allowed before each further attempt has to wait.
  static const int freeAttempts = 5;
  static const Duration _longestWait = Duration(minutes: 15);

  /// Sets (or changes) the app-unlock PIN and enables the lock.
  Future<void> setPin(String pin) async {
    await _save('pin_hash', await hashPin(pin));
    await _save('pin_enabled', 'true');
    await _clearFailedAttempts();
    notifyListeners();
  }

  /// Disables the PIN lock (forgets the stored PIN entirely).
  Future<void> disablePin() async {
    await _save('pin_enabled', 'false');
    await _remove('pin_hash');
    await _remove('fingerprint_unlock');
    await _clearFailedAttempts();
    notifyListeners();
  }

  /// Returns null if [pin] is correct, otherwise a message to show.
  ///
  /// After [freeAttempts] wrong PINs, each further one doubles the wait, from
  /// 30 seconds up to 15 minutes. This is stored, so closing the app doesn't
  /// reset it.
  Future<String?> checkPin(String pin, {DateTime? now}) async {
    final at = now ?? DateTime.now();
    final stored = _settings['pin_hash'] ?? '';
    if (stored.isEmpty) return tr('No PIN is set.');

    final until = DateTime.tryParse(_settings['pin_locked_until'] ?? '');
    if (until != null && at.isBefore(until)) {
      final left = until.difference(at);
      // A longer wait than we ever set means the phone's clock was moved back.
      if (left <= _longestWait) return _waitMessage(left);
    }

    // Counted before checking, so closing the app mid-check is no way round it.
    final attempts = (int.tryParse(_settings['pin_failed_attempts'] ?? '') ?? 0) + 1;
    await _save('pin_failed_attempts', '$attempts');
    if (await pinMatches(pin, stored)) {
      if (isOldPinHash(stored)) await _save('pin_hash', await hashPin(pin));
      await _clearFailedAttempts();
      return null;
    }
    if (attempts < freeAttempts) return tr('Incorrect PIN. Try again.');

    final doublings = (attempts - freeAttempts).clamp(0, 5);
    final wait = Duration(seconds: 30 * (1 << doublings));
    final limited = wait > _longestWait ? _longestWait : wait;
    await _save('pin_locked_until', at.add(limited).toIso8601String());
    return _waitMessage(limited);
  }

  String _waitMessage(Duration wait) {
    final time = wait.inSeconds <= 60
        ? tr('{count} seconds',
            {'count': wait.inSeconds + (wait.inMilliseconds % 1000 > 0 ? 1 : 0)})
        : tr('{count} minutes', {'count': (wait.inSeconds / 60).ceil()});
    return tr('Too many wrong PINs. Try again in {time}.', {'time': time});
  }

  Future<void> _clearFailedAttempts() async {
    await _remove('pin_failed_attempts');
    await _remove('pin_locked_until');
  }

  Future<void> _save(String key, String value) async {
    await _settingsDao.setSetting(key, value);
    _settings[key] = value;
  }

  Future<void> _remove(String key) async {
    await _settingsDao.deleteSetting(key);
    _settings.remove(key);
  }

  /// Saves the name, tagline, logo and colour of [brand].
  Future<void> saveBranding(Brand brand) async {
    final logo = brand.logo;
    if (logo != null) {
      await _imageDao.save(ImageDao.logo, logo);
      _images[ImageDao.logo] = logo;
    } else {
      await _imageDao.delete(ImageDao.logo);
      _images.remove(ImageDao.logo);
    }
    if (brand.logoAsset == null) await _remove('brand_logo');
    await _save('parlour_name', brand.name);
    await _save('brand_tagline', brand.tagline);
    await _save('brand_primary', BrandColour.codeOf(Color(brand.primary)));
    notifyListeners();
    _updateIcon();
  }

  Future<void> loadSettings() async {
    _settings = await _settingsDao.getSettings();
    _images = await _imageDao.getAll();
    await _useLanguage();
    _isLoaded = true;
    notifyListeners();
    _updateIcon();
    await _adoptPaymentCodeFile();
  }

  /// The demo has no icon: the one on the phone is the parlour's own.
  void _updateIcon() {
    if (!AppDatabase.instance.isDemo) ParlourIcon.instance.update(brand);
  }

  Future<void> updateSetting(String key, String value) async {
    await _settingsDao.setSetting(key, value);
    _settings[key] = value;
    notifyListeners();
  }

  Future<void> updateAll({
    required String parlourName,
    required String ownerName,
    required String phone,
    required String address,
    required String instagram,
    required String website,
    required String mapLink,
  }) async {
    await _save('parlour_name', parlourName);
    await _save('owner_name', ownerName);
    await _save('phone', phone);
    await _save('address', address);
    await _save('instagram', instagram);
    await _save('website', website);
    await _save('map_link', mapLink);
    notifyListeners();
    _updateIcon();
  }
}

extension ShownFeatures on BuildContext {
  /// Whether [feature] is shown. For build methods: they run again when the
  /// user changes it.
  bool shows(AppFeature feature) =>
      select<SettingsProvider, bool>((settings) => settings.shows(feature));
}
