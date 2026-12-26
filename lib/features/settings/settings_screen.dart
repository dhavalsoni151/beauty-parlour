import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/brand.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../security/pin_pad.dart';
import '../../shared/widgets/load_and_save.dart';
import 'branding_screen.dart';
import 'message_footer_dialog.dart';
import 'review_link_dialog.dart';
import 'upi_id_dialog.dart';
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
              ]),
              ..._group('Payments', [
                Padding(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Default Payment Method',
                      helperText: 'Already chosen when you make a bill or receive money',
                      helperMaxLines: 2,
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<PaymentMethod>(
                        value: settings.defaultPaymentMethod,
                        isExpanded: true,
                        isDense: true,
                        items: PaymentMethodX.all
                            .map((m) => DropdownMenuItem(value: m, child: Text(m.label)))
                            .toList(),
                        onChanged: (m) => trySave(
                            context, () => settings.setDefaultPaymentMethod(m!),
                            failure: 'The payment method could not be saved. Please try again.'),
                      ),
                    ),
                  ),
                ),
                _row(
                    Icons.qr_code_2_rounded,
                    'UPI ID',
                    settings.upiId.isEmpty
                        ? 'Set it to show customers a code with the amount filled in'
                        : settings.upiId,
                    () => showUpiIdDialog(context)),
                _paymentCodeImage(settings),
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
                _switch('App PIN Lock', 'Require a PIN every time the app is opened',
                    settings.isPinEnabled, (enable) => _onPinToggle(context, settings, enable)),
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
                const Padding(
                  padding: EdgeInsets.all(AppSpace.l),
                  child: Text(
                    'Hide what you don\'t use from the menus, home screen, billing and reports. '
                    'Nothing is deleted, and you can show it again at any time.',
                    style: AppText.label,
                  ),
                ),
                for (final feature in AppFeature.values)
                  _switch(feature.label, feature.description, settings.shows(feature),
                      (shown) => trySave(context, () => settings.setFeatureShown(feature, shown))),
              ]),
              ..._group('About', [
                const AppRow(title: 'App Version', trailing: Text('1.0.0', style: AppText.body)),
                const AppRow(
                    title: 'Where Your Data Is',
                    subtitle: 'Only on this phone. The app works without the internet.'),
                if (kDebugMode)
                  _row(Icons.palette_outlined, 'Design Preview',
                      'Every component. Only in debug builds', () => context.push('/design-preview')),
              ]),
            ],
          ),
        ),
      );

  List<Widget> _group(String title, List<Widget> rows) => [
        const SizedBox(height: AppSpace.l),
        Text(title, style: AppText.heading),
        const SizedBox(height: AppSpace.s),
        AppCard(divided: true, children: rows),
        const SizedBox(height: AppSpace.s),
      ];

  Widget _row(IconData icon, String title, String subtitle, VoidCallback onTap) => AppRow(
        leading: Icon(icon, color: AppColors.textSecondary),
        title: title,
        subtitle: subtitle.isEmpty ? null : subtitle,
        onTap: onTap,
      );

  Widget _switch(String title, String subtitle, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        value: value,
        activeThumbColor: context.brandColor,
        title: Text(title, style: AppText.row),
        subtitle: Text(subtitle, style: AppText.label),
        onChanged: onChanged,
      );

  String _footerText(Brand brand) {
    final shown = [
      for (final d in brand.footer)
        if (brand.contact(d).isNotEmpty) d.label,
    ];
    return shown.isEmpty ? 'Add your contact details to everything you share' : shown.join(', ');
  }

  /// The parlour's own QR code, used when there is no UPI ID.
  Widget _paymentCodeImage(SettingsProvider settings) {
    final image = settings.paymentCodeImage;
    return Padding(
      padding: const EdgeInsets.all(AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            settings.upiId.isEmpty
                ? 'Or upload the image of your own QR code. Customers scan it and type '
                    'the amount themselves.'
                : 'The uploaded image is used only when no UPI ID is set.',
            style: AppText.label,
          ),
          const SizedBox(height: AppSpace.m),
          if (image != null) ...[
            Image.memory(image, semanticLabel: 'Payment QR code', height: 180, fit: BoxFit.contain),
            const SizedBox(height: AppSpace.m),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _uploadScannerImage(settings),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: Text(image == null ? 'Upload Scanner Image' : 'Replace Image'),
                ),
              ),
              if (image != null) ...[
                const SizedBox(width: AppSpace.s),
                IconButton(
                  onPressed: () => trySave(context, settings.clearPaymentCodeImage,
                      failure: 'The image could not be removed. Please try again.'),
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Remove',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _uploadScannerImage(SettingsProvider settings) async {
    var uploaded = false;
    await trySave(context, () async {
      final bytes = await pickImageFile();
      if (bytes == null) return;
      await settings.setPaymentCodeImage(bytes);
      uploaded = true;
    }, failure: 'The image could not be uploaded. Please try again.');
    if (uploaded && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Scanner image uploaded')));
    }
  }

  Future<void> _onPinToggle(BuildContext context, SettingsProvider settings, bool enable) async {
    if (enable) {
      final created = await context.push<bool>('/pin-setup');
      if (created == true && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('App PIN lock enabled')));
      }
      return;
    }

    // Require the current PIN before disabling the lock.
    final confirmedPin = await _promptCurrentPin(context, settings);
    if (confirmedPin != true || !context.mounted) return;
    final saved = await trySave(context, settings.disablePin,
        failure: 'The PIN lock could not be turned off. Please try again.');
    if (saved && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('App PIN lock disabled')));
    }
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
                  child: Text(error!, style: AppText.label.copyWith(color: AppColors.error)),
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
