import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/brand.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/demo_mode.dart';
import '../../core/services/fingerprint.dart';
import '../../core/services/setup_file.dart';
import '../../core/utils/bill_math.dart';
import '../../core/utils/formatters.dart';
import '../security/pin_pad.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/demo_bar.dart';
import '../../shared/widgets/language_choice.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/powered_by.dart';
import 'loyalty_dialog.dart';
import 'message_footer_dialog.dart';
import 'payment_settings.dart';
import 'review_link_dialog.dart';
import '../../shared/widgets/design.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Settings'))),
        body: Consumer<SettingsProvider>(
          builder: (context, settings, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              ..._group(tr('Your Parlour'), [
                _row(Icons.store_rounded, tr('Parlour Details'),
                    [settings.parlourName, settings.phone].where((t) => t.isNotEmpty).join(', '),
                    () => context.push('/parlour-details')),
                _row(Icons.palette_rounded, tr('Branding'), tr('Your name, logo and colour'),
                    () => context.push('/branding')),
                _row(Icons.dark_mode_rounded, tr('Light or Dark'), _themeNames[settings.themeMode]!,
                    () => _choose(tr('Light or Dark'), _themeNames, settings.themeMode,
                        settings.setThemeMode)),
                _row(Icons.translate_rounded, tr('Language'), AppLanguage.current.name,
                    () => chooseLanguage(context)),
              ]),
              const SizedBox(height: AppSpace.l),
              Text(tr('Payments'), style: context.text.heading),
              const SizedBox(height: AppSpace.s),
              const PaymentSettings(),
              const SizedBox(height: AppSpace.s),
              ..._group(tr('Tax'), [
                _row(
                    Icons.receipt_long_rounded,
                    tr('GST Invoices'),
                    settings.gst.isOn ? settings.gst.number : tr('Off'),
                    () => context.push('/gst')),
              ]),
              ..._group(tr('Loyalty'), [
                _switch(
                    tr('Loyalty Reward'),
                    tr('Every paid bill earns the customer something to take off a later one'),
                    settings.loyaltyPercent != null,
                    (on) => trySave(context, () => settings.setLoyaltyPercent(on ? 2 : null))),
                if (settings.loyaltyPercent case final percent?)
                  _row(Icons.redeem_rounded, tr('Reward Size'),
                      tr('{percent}% of each bill, so '
                      '{rewardFor} on a bill of '
                      '{amount}', {'percent': plainNumber(percent), 'rewardFor': AppFormatters.formatCurrency(rewardFor(1000, percent)), 'amount': AppFormatters.formatCurrency(1000)}),
                      () => showLoyaltyDialog(context)),
              ]),
              ..._group(tr('Messages'), [
                _row(
                    Icons.chat_rounded,
                    tr('WhatsApp to Use'),
                    _whatsAppNames[settings.usesWhatsAppBusiness]!,
                    () => _choose(tr('WhatsApp to Use'), _whatsAppNames,
                        settings.usesWhatsAppBusiness, settings.setUsesWhatsAppBusiness,
                        note: tr('Bills and messages open the customer\'s chat here. If it isn\'t on '
                            'this phone, the other one is used.'))),
                _row(Icons.short_text_rounded, tr('Message Footer'), _footerText(settings.brand),
                    () => showMessageFooterDialog(context)),
                _row(
                    Icons.star_rounded,
                    tr('Google Review Link'),
                    settings.reviewLink.isEmpty
                        ? tr('Set it to ask customers for a review after a visit')
                        : settings.reviewLink,
                    () => showReviewLinkDialog(context)),
              ]),
              ..._group(tr('Your Data'), [
                _row(
                    Icons.cloud_upload_rounded,
                    tr('Backup & Restore'),
                    settings.lastBackupAt == null
                        ? tr('No backup made yet')
                        : tr('Last backup: {lastBackupAt}',
                            {'lastBackupAt': AppFormatters.formatDate(settings.lastBackupAt!)}),
                    () => context.push('/backup-restore')),
                _row(Icons.upload_file_rounded, tr('Import From a File'),
                    tr('Add customers or services from Excel'), () => context.push('/import')),
              ]),
              ..._group(tr('Security'), [
                _switch(tr('PIN Lock'), tr('Require a PIN every time the app is opened'),
                    settings.isPinEnabled, (enable) => _onPinToggle(context, settings, enable)),
                if (settings.isPinEnabled)
                  _switch(
                      tr('Unlock With Fingerprint'),
                      tr('Any fingerprint saved on this phone opens the app. The PIN still works'),
                      settings.usesFingerprint,
                      (use) => _onFingerprintToggle(settings, use)),
                if (settings.isPinEnabled)
                  _row(Icons.password_rounded, tr('Change PIN'), tr('Set a new app-unlock PIN'),
                      () => context.push('/pin-setup')),
                _switch(
                    tr('Names on the Home Screen Widget'),
                    tr("Show customers' names with today's appointments, where anyone can see them"),
                    settings.widgetShowsNames,
                    (show) => trySave(context, () => settings.setWidgetShowsNames(show))),
              ]),
              ..._group(tr('Features'), [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Text(
                    tr('Hide what you don\'t use from the menus, home screen, billing and reports. '
                    'Nothing is deleted, and you can show it again at any time.'),
                    style: context.text.label,
                  ),
                ),
                for (final feature in AppFeature.values)
                  _switch(feature.label, feature.description, settings.shows(feature),
                      (shown) => trySave(context, () => settings.setFeatureShown(feature, shown))),
              ]),
              ..._group(tr('About'), [
                if (!demoMode.value)
                  _row(Icons.file_present_rounded, tr('Make a Setup File'),
                      tr('Set up another phone like this one, without your customers.'),
                      _shareSetupFile),
                if (!demoMode.value)
                  _row(Icons.visibility_rounded, tr('See a Demo'),
                      tr('Show the app with made-up records. Yours stay as they are.'),
                      () => showDemo(GoRouter.of(context), true)),
                AppRow(title: tr('App Version'), trailing: Text('1.0.0', style: context.text.body)),
                AppRow(
                    title: tr('Where Your Data Is'),
                    subtitle: tr('Only on this phone. The app works without the internet.')),
                if (kDebugMode)
                  _row(Icons.palette_rounded, tr('Design Preview'),
                      tr('Every component. Only in debug builds'), () => context.push('/design-preview')),
              ]),
              const SizedBox(height: AppSpace.m),
              const PoweredBy(),
            ],
          ),
        ),
      );

  List<Widget> _group(String title, List<Widget> rows) => [
        const SizedBox(height: AppSpace.l),
        Text(title, style: context.text.heading),
        const SizedBox(height: AppSpace.s),
        AppCard(divided: true, children: rows),
        const SizedBox(height: AppSpace.s),
      ];

  Widget _row(IconData icon, String title, String subtitle, VoidCallback onTap) => AppRow(
        leading: Icon(icon, color: context.colors.textSecondary),
        title: title,
        subtitle: subtitle.isEmpty ? null : subtitle,
        onTap: onTap,
      );

  Widget _switch(String title, String subtitle, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        value: value,
        activeThumbColor: context.brandColor,
        contentPadding: context.hasLargeText
            ? const EdgeInsets.symmetric(horizontal: AppSpace.s)
            : null,
        title: Text(title, style: context.text.row),
        subtitle: Text(subtitle, style: context.text.label),
        onChanged: onChanged,
      );

  String _footerText(Brand brand) {
    final shown = [
      for (final d in brand.footer)
        if (brand.contact(d).isNotEmpty) d.label,
    ];
    return shown.isEmpty ? tr('Add your contact details to everything you share') : shown.join(', ');
  }

  static Map<ThemeMode, String> get _themeNames => {
    ThemeMode.light: tr('Light'),
    ThemeMode.dark: tr('Dark'),
    ThemeMode.system: tr('Same as the phone'),
  };

  /// By whether it is WhatsApp Business. Both are names, so not translated.
  static const _whatsAppNames = {false: 'WhatsApp', true: 'WhatsApp Business'};

  /// Asks for one of [names], with [current] ticked, and saves it.
  Future<void> _choose<T extends Object>(
      String title, Map<T, String> names, T current, Future<void> Function(T) save,
      {String? note}) async {
    final chosen = await showAppSheet<T>(
      context,
      title: title,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note != null) ...[
            Text(note, style: sheet.text.body),
            const SizedBox(height: AppSpace.m),
          ],
          AppCard(divided: true, children: [
            for (final MapEntry(key: value, value: name) in names.entries)
              Semantics(
                selected: value == current,
                child: ListTile(
                  title: Text(name),
                  trailing: value == current
                      ? Icon(Icons.check_rounded, color: sheet.brandColor)
                      : null,
                  onTap: () => Navigator.pop(sheet, value),
                ),
              ),
          ]),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    await trySave(context, () => save(chosen));
  }

  Future<void> _shareSetupFile() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Make a Setup File?'),
      message: tr('It holds this parlour\'s name, contact details, logo, colour, UPI ID, messages, '
          'features and services with prices. Customers, bills and the PIN are left out.\n\n'
          'On the other phone, choose I Have a Setup File when the app first opens.'),
      confirmLabel: tr('Share'),
    );
    if (!confirmed || !mounted) return;
    await trySave(context, () async {
      final text = await SetupFile.create();
      final folder = await getTemporaryDirectory();
      final file = await File(p.join(folder.path, 'parlour_setup.json')).writeAsString(text, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    }, failure: tr('The setup file could not be made. Please try again.'));
  }

  Future<void> _onPinToggle(BuildContext context, SettingsProvider settings, bool enable) async {
    if (enable) {
      final created = await context.push<bool>('/pin-setup');
      if (created == true && context.mounted) {
        showMessage(context, tr('PIN lock is on'));
      }
      return;
    }

    // Require the current PIN before disabling the lock.
    final confirmedPin = await _promptCurrentPin(context, settings);
    if (confirmedPin != true || !context.mounted) return;
    final saved = await trySave(context, settings.disablePin,
        failure: tr('The PIN lock could not be turned off. Please try again.'));
    if (saved && context.mounted) {
      showMessage(context, tr('PIN lock is off'));
    }
  }

  /// Turned on only after a fingerprint was read, so that it surely works.
  Future<void> _onFingerprintToggle(SettingsProvider settings, bool use) async {
    if (use) {
      if (!await Fingerprint.instance.isReady()) {
        if (mounted) {
          showMessage(context, tr('Add a fingerprint in the phone\'s own settings first.'));
        }
        return;
      }
      if (!await Fingerprint.instance.check(reason: tr('Use your fingerprint'), cancel: tr('Back'))) return;
    }
    if (!mounted) return;
    await trySave(context, () => settings.setUsesFingerprint(use));
  }

  Future<bool?> _promptCurrentPin(BuildContext context, SettingsProvider settings) async {
    String value = '';
    String? error;
    var isChecking = false;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(tr('Enter Current PIN')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(error!, style: ctx.text.label.copyWith(color: ctx.colors.error)),
                ),
              PinPad(
                value: value,
                onChanged: (v) async {
                  if (isChecking) return;
                  setDialogState(() {
                    value = v;
                    error = null;
                  });
                  if (v.length == kPinLength) {
                    isChecking = true;
                    String? message;
                    try {
                      message = await settings.checkPin(v);
                    } catch (_) {
                      message = tr('The PIN could not be checked. Please try again.');
                    }
                    isChecking = false;
                    if (!ctx.mounted) return;
                    if (message == null) {
                      Navigator.pop(ctx, true);
                    } else {
                      setDialogState(() {
                        error = message;
                        value = '';
                      });
                    }
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          ],
        ),
      ),
    );
  }
}
