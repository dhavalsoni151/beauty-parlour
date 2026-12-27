import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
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
import '../../shared/widgets/load_and_save.dart';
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
        appBar: AppBar(title: const Text('Settings')),
        body: Consumer<SettingsProvider>(
          builder: (context, settings, _) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              ..._group('Your Parlour', [
                _row(Icons.store_rounded, 'Parlour Details',
                    [settings.parlourName, settings.phone].where((t) => t.isNotEmpty).join(', '),
                    () => context.push('/parlour-details')),
                _row(Icons.palette_rounded, 'Branding', 'Your name, logo and colour',
                    () => context.push('/branding')),
                _row(Icons.dark_mode_rounded, 'Light or Dark', _themeNames[settings.themeMode]!,
                    _chooseTheme),
              ]),
              const SizedBox(height: AppSpace.l),
              Text('Payments', style: context.text.heading),
              const SizedBox(height: AppSpace.s),
              const PaymentSettings(),
              const SizedBox(height: AppSpace.s),
              ..._group('Tax', [
                _row(
                    Icons.receipt_long_rounded,
                    'GST Invoices',
                    settings.gst.isOn ? settings.gst.number : 'Off',
                    () => context.push('/gst')),
              ]),
              ..._group('Loyalty', [
                _switch(
                    'Loyalty Reward',
                    'Every paid bill earns the customer something to take off a later one',
                    settings.loyaltyPercent != null,
                    (on) => trySave(context, () => settings.setLoyaltyPercent(on ? 2 : null))),
                if (settings.loyaltyPercent case final percent?)
                  _row(Icons.redeem_rounded, 'Reward Size',
                      '${plainNumber(percent)}% of each bill, so '
                      '${AppFormatters.formatCurrency(rewardFor(1000, percent))} on a bill of '
                      '${AppFormatters.formatCurrency(1000)}',
                      () => showLoyaltyDialog(context)),
              ]),
              ..._group('Messages', [
                _row(Icons.short_text_rounded, 'Message Footer', _footerText(settings.brand),
                    () => showMessageFooterDialog(context)),
                _row(
                    Icons.star_rounded,
                    'Google Review Link',
                    settings.reviewLink.isEmpty
                        ? 'Set it to ask customers for a review after a visit'
                        : settings.reviewLink,
                    () => showReviewLinkDialog(context)),
              ]),
              ..._group('Your Data', [
                _row(
                    Icons.cloud_upload_rounded,
                    'Backup & Restore',
                    settings.lastBackupAt == null
                        ? 'No backup made yet'
                        : 'Last backup: ${AppFormatters.formatDate(settings.lastBackupAt!)}',
                    () => context.push('/backup-restore')),
                _row(Icons.upload_file_rounded, 'Import From a File',
                    'Add customers or services from Excel', () => context.push('/import')),
              ]),
              ..._group('Security', [
                _switch('PIN Lock', 'Require a PIN every time the app is opened',
                    settings.isPinEnabled, (enable) => _onPinToggle(context, settings, enable)),
                if (settings.isPinEnabled)
                  _switch(
                      'Unlock With Fingerprint',
                      'Any fingerprint saved on this phone opens the app. The PIN still works',
                      settings.usesFingerprint,
                      (use) => _onFingerprintToggle(settings, use)),
                if (settings.isPinEnabled)
                  _row(Icons.password_rounded, 'Change PIN', 'Set a new app-unlock PIN',
                      () => context.push('/pin-setup')),
                _switch(
                    'Names on the Home Screen Widget',
                    "Show customers' names with today's appointments, where anyone can see them",
                    settings.widgetShowsNames,
                    (show) => trySave(context, () => settings.setWidgetShowsNames(show))),
              ]),
              ..._group('Features', [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: Text(
                    'Hide what you don\'t use from the menus, home screen, billing and reports. '
                    'Nothing is deleted, and you can show it again at any time.',
                    style: context.text.label,
                  ),
                ),
                for (final feature in AppFeature.values)
                  _switch(feature.label, feature.description, settings.shows(feature),
                      (shown) => trySave(context, () => settings.setFeatureShown(feature, shown))),
              ]),
              ..._group('About', [
                if (!demoMode.value)
                  _row(Icons.file_present_rounded, 'Make a Setup File',
                      'Set up another phone like this one, without your customers.',
                      _shareSetupFile),
                if (!demoMode.value)
                  _row(Icons.visibility_rounded, 'See a Demo',
                      'Show the app with made-up records. Yours stay as they are.',
                      () => showDemo(GoRouter.of(context), true)),
                AppRow(title: 'App Version', trailing: Text('1.0.0', style: context.text.body)),
                const AppRow(
                    title: 'Where Your Data Is',
                    subtitle: 'Only on this phone. The app works without the internet.'),
                if (kDebugMode)
                  _row(Icons.palette_rounded, 'Design Preview',
                      'Every component. Only in debug builds', () => context.push('/design-preview')),
              ]),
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
    return shown.isEmpty ? 'Add your contact details to everything you share' : shown.join(', ');
  }

  static const _themeNames = {
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
    ThemeMode.system: 'Same as the phone',
  };

  Future<void> _chooseTheme() async {
    final settings = context.read<SettingsProvider>();
    final chosen = await showAppSheet<ThemeMode>(
      context,
      title: 'Light or Dark',
      builder: (sheet) => AppCard(divided: true, children: [
        for (final MapEntry(key: mode, value: name) in _themeNames.entries)
          Semantics(
            selected: mode == settings.themeMode,
            child: ListTile(
              title: Text(name),
              trailing: mode == settings.themeMode
                  ? Icon(Icons.check_rounded, color: sheet.brandColor)
                  : null,
              onTap: () => Navigator.pop(sheet, mode),
            ),
          ),
      ]),
    );
    if (chosen == null || !mounted) return;
    await trySave(context, () => settings.setThemeMode(chosen));
  }

  Future<void> _shareSetupFile() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Make a Setup File?',
      message: 'It holds this parlour\'s name, contact details, logo, colour, UPI ID, messages, '
          'features and services with prices. Customers, bills and the PIN are left out.\n\n'
          'On the other phone, choose I Have a Setup File when the app first opens.',
      confirmLabel: 'Share',
    );
    if (!confirmed || !mounted) return;
    await trySave(context, () async {
      final text = await SetupFile.create();
      final folder = await getTemporaryDirectory();
      final file = await File(p.join(folder.path, 'parlour_setup.json')).writeAsString(text, flush: true);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    }, failure: 'The setup file could not be made. Please try again.');
  }

  Future<void> _onPinToggle(BuildContext context, SettingsProvider settings, bool enable) async {
    if (enable) {
      final created = await context.push<bool>('/pin-setup');
      if (created == true && context.mounted) {
        showMessage(context, 'PIN lock is on');
      }
      return;
    }

    // Require the current PIN before disabling the lock.
    final confirmedPin = await _promptCurrentPin(context, settings);
    if (confirmedPin != true || !context.mounted) return;
    final saved = await trySave(context, settings.disablePin,
        failure: 'The PIN lock could not be turned off. Please try again.');
    if (saved && context.mounted) {
      showMessage(context, 'PIN lock is off');
    }
  }

  /// Turned on only after a fingerprint was read, so that it surely works.
  Future<void> _onFingerprintToggle(SettingsProvider settings, bool use) async {
    if (use) {
      if (!await Fingerprint.instance.isReady()) {
        if (mounted) {
          showMessage(context, 'Add a fingerprint in the phone\'s own settings first.');
        }
        return;
      }
      if (!await Fingerprint.instance.check(reason: 'Use your fingerprint', cancel: 'Back')) return;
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
          title: const Text('Enter Current PIN'),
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
                      message = 'The PIN could not be checked. Please try again.';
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
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ],
        ),
      ),
    );
  }
}
