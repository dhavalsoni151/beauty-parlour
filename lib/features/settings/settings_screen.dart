import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:file_picker/file_picker.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/brand.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/settings_provider.dart';
import '../security/pin_pad.dart';
import '../../shared/widgets/load_and_save.dart';
import 'message_footer_dialog.dart';
import 'review_link_dialog.dart';
import 'upi_id_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _parlourNameCtrl;
  late TextEditingController _ownerNameCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _instagramCtrl;
  late TextEditingController _websiteCtrl;
  late TextEditingController _mapLinkCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>();
    _parlourNameCtrl = TextEditingController(text: s.parlourName);
    _ownerNameCtrl = TextEditingController(text: s.ownerName);
    _phoneCtrl = TextEditingController(text: s.phone);
    _addressCtrl = TextEditingController(text: s.address);
    _instagramCtrl = TextEditingController(text: s.brand.instagram);
    _websiteCtrl = TextEditingController(text: s.brand.website);
    _mapLinkCtrl = TextEditingController(text: s.brand.mapLink);
  }

  @override
  void dispose() {
    _parlourNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _instagramCtrl.dispose();
    _websiteCtrl.dispose();
    _mapLinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Settings')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Parlour Info
            _buildSectionTitle('Parlour Information'),
            const SizedBox(height: 12),
            _buildCard([
              _buildField(_parlourNameCtrl, 'Parlour Name', Icons.store_rounded),
              const SizedBox(height: 12),
              _buildField(_ownerNameCtrl, 'Owner Name', Icons.person_rounded),
              const SizedBox(height: 12),
              _buildField(_phoneCtrl, 'Phone Number', Icons.phone_rounded,
                keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              _buildField(_addressCtrl, 'Address', Icons.location_on_rounded, maxLines: 3),
              const SizedBox(height: 12),
              _buildField(_instagramCtrl, 'Instagram (Optional)', Icons.camera_alt_rounded,
                hint: '@yourparlour',
                validator: (v) => v.isEmpty || Brand.instagramName(v) != null
                    ? null : 'Enter the name only, such as @yourparlour'),
              const SizedBox(height: 12),
              _buildField(_websiteCtrl, 'Website (Optional)', Icons.language_rounded,
                keyboardType: TextInputType.url,
                hint: 'www.yourparlour.in',
                validator: (v) => v.isEmpty || RegExp(r'^\S+\.\S{2,}$').hasMatch(v)
                    ? null : 'Enter an address such as www.yourparlour.in'),
              const SizedBox(height: 12),
              _buildField(_mapLinkCtrl, 'Map Link (Optional)', Icons.map_rounded,
                keyboardType: TextInputType.url,
                hint: 'Share your place in Google Maps and copy the link',
                validator: (v) => v.isEmpty || RegExp(r'^https?://\S+$').hasMatch(v)
                    ? null : 'Paste the full link, starting with https://'),
            ]),
            const SizedBox(height: 16),

            // Save button
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Save Settings'),
              ),
            ),
            const SizedBox(height: 24),

            _buildSectionTitle('Appearance'),
            const SizedBox(height: 12),
            _buildCard([
              _buildMenuTile(
                Icons.palette_rounded, 'Branding',
                'The colour of buttons, links and printed documents',
                AppColors.textSecondary, () => context.push('/branding')),
            ]),
            const SizedBox(height: 16),

            // Messages
            _buildSectionTitle('Messages'),
            const SizedBox(height: 12),
            Consumer<SettingsProvider>(
              builder: (context, settings, _) {
                final brand = settings.brand;
                final shown = [
                  for (final d in brand.footer) if (brand.contact(d).isNotEmpty) d.label,
                ];
                return _buildCard([
                  _buildMenuTile(
                    Icons.short_text_rounded, 'Message Footer',
                    shown.isEmpty
                        ? 'Add your contact details to everything you share'
                        : shown.join(', '),
                    AppColors.textSecondary, () => showMessageFooterDialog(context)),
                ]);
              },
            ),
            const SizedBox(height: 16),

            // Payments
            _buildSectionTitle('Payments'),
            const SizedBox(height: 12),
            Consumer<SettingsProvider>(
              builder: (context, settings, _) => _buildCard([
                InputDecorator(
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
              ]),
            ),
            const SizedBox(height: 16),

            // Payment Scanner
            _buildSectionTitle('Payment Scanner (QR Code)'),
            const SizedBox(height: 12),
            Consumer<SettingsProvider>(
              builder: (context, settings, _) => _buildCard([
                _buildMenuTile(
                  Icons.qr_code_2_rounded, 'UPI ID',
                  settings.upiId.isEmpty
                      ? 'Set it to show customers a code with the amount filled in'
                      : settings.upiId,
                  context.brandColor, () => showUpiIdDialog(context)),
                const Divider(height: 20),
                Text(
                  settings.upiId.isEmpty
                      ? 'Or upload the image of your own QR code. Customers scan it and type '
                          'the amount themselves.'
                      : 'The uploaded image is used only when no UPI ID is set.',
                  style: AppText.label,
                ),
                const SizedBox(height: 12),
                if (settings.scannerImagePath != null &&
                    File(settings.scannerImagePath!).existsSync())
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                    child: Image.file(
                      File(settings.scannerImagePath!),
                      height: 180,
                      fit: BoxFit.contain,
                    ),
                  ),
                if (settings.scannerImagePath != null &&
                    File(settings.scannerImagePath!).existsSync())
                  const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _uploadScannerImage(settings),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                        label: Text(settings.scannerImagePath == null
                            ? 'Upload Scanner Image'
                            : 'Replace Image'),
                      ),
                    ),
                    if (settings.scannerImagePath != null) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () => settings.clearScannerImage(),
                        icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                        tooltip: 'Remove',
                      ),
                    ],
                  ],
                ),
              ]),
            ),
            const SizedBox(height: 16),

            // Reviews
            _buildSectionTitle('Reviews'),
            const SizedBox(height: 12),
            Consumer<SettingsProvider>(
              builder: (context, settings, _) => _buildCard([
                _buildMenuTile(
                  Icons.star_rounded, 'Google Review Link',
                  settings.reviewLink.isEmpty
                      ? 'Set it to ask customers for a review after a visit'
                      : settings.reviewLink,
                  AppColors.warning, () => showReviewLinkDialog(context)),
              ]),
            ),
            const SizedBox(height: 16),

            // Features
            _buildSectionTitle('Features'),
            const SizedBox(height: 12),
            Consumer<SettingsProvider>(
              builder: (context, settings, _) => _buildCard([
                const Text(
                  'Hide what you don\'t use from the menus, home screen, billing and reports. '
                  'Nothing is deleted, and you can show it again at any time.',
                  style: AppText.label,
                ),
                for (final feature in AppFeature.values)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: settings.shows(feature),
                    activeThumbColor: context.brandColor,
                    title: Text(feature.label,
                        style: AppText.row),
                    subtitle: Text(feature.description,
                        style: AppText.label),
                    onChanged: (shown) =>
                        trySave(context, () => settings.setFeatureShown(feature, shown)),
                  ),
              ]),
            ),
            const SizedBox(height: 16),

            // Data Management
            _buildSectionTitle('Data Management'),
            const SizedBox(height: 12),
            _buildCard([
              _buildMenuTile(
                Icons.cloud_upload_rounded, 'Backup & Restore',
                'Backup or restore your data',
                AppColors.textSecondary, () => context.push('/backup-restore')),
              const Divider(height: 20),
              _buildMenuTile(
                Icons.upload_file_rounded, 'Import From a File',
                'Add customers or services from Excel',
                AppColors.textSecondary, () => context.push('/import')),
              if (kDebugMode) ...[
                const Divider(height: 20),
                _buildMenuTile(
                  Icons.palette_outlined, 'Design Preview',
                  'Every component. Only in debug builds',
                  AppColors.textSecondary, () => context.push('/design-preview')),
              ],
            ]),
            const SizedBox(height: 16),

            // Security
            _buildSectionTitle('Security'),
            const SizedBox(height: 12),
            Consumer<SettingsProvider>(
              builder: (context, settings, _) => _buildCard([
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.isPinEnabled,
                  activeThumbColor: context.brandColor,
                  title: const Text('App PIN Lock',
                      style: AppText.row),
                  subtitle: const Text('Require a PIN every time the app is opened',
                      style: AppText.label),
                  onChanged: (enable) => _onPinToggle(context, settings, enable),
                ),
                if (settings.isPinEnabled) ...[
                  const Divider(height: 20),
                  _buildMenuTile(
                    Icons.password_rounded, 'Change PIN',
                    'Set a new app-unlock PIN',
                    context.brandColor, () => context.push('/pin-setup')),
                ],
                const Divider(height: 20),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: settings.widgetShowsNames,
                  activeThumbColor: context.brandColor,
                  title: const Text('Names on the Home Screen Widget',
                      style: AppText.row),
                  subtitle: const Text("Show customers' names with today's appointments, where anyone can see them",
                      style: AppText.label),
                  onChanged: (show) => trySave(context, () => settings.setWidgetShowsNames(show)),
                ),
              ]),
            ),
            const SizedBox(height: 16),

            // About
            _buildSectionTitle('About'),
            const SizedBox(height: 12),
            _buildCard([
              _buildInfoTile('App Version', '1.0.0'),
              _buildInfoTile('Currency', '₹ Indian Rupee'),
              _buildInfoTile('Database', 'Local SQLite (Offline)'),
            ]),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title,
      style: AppText.row.copyWith(color: AppColors.textSecondary));
  }

  Widget _buildCard(List<Widget> children) {
    // A Material, so the tap effect of a switch inside it can be seen.
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        side: const BorderSide(color: AppColors.divider),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildField(TextEditingController ctrl, String label, IconData icon,
      {TextInputType? keyboardType, int maxLines = 1, String? hint,
      String? Function(String)? validator}) {
    return TextFormField(
      controller: ctrl,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, size: 20),
      ),
      validator: validator == null ? null : (v) => validator((v ?? '').trim()),
    );
  }

  Widget _buildMenuTile(IconData icon, String title, String subtitle, Color color, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque, // the empty part of the row too
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.medium)),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppText.row),
              Text(subtitle, style: AppText.label),
            ],
          )),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
        ],
      ),
    );
  }

  Widget _buildInfoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppText.body)),
          Text(value, style: AppText.row),
        ],
      ),
    );
  }

  Future<void> _uploadScannerImage(SettingsProvider settings) async {
    try {
      final result = await FilePicker.pickFile(type: FileType.image);
      if (result == null || result.path == null) return;

      final sourceFile = File(result.path!);
      final dir = await getApplicationDocumentsDirectory();
      final ext = result.name.contains('.') ? result.name.split('.').last : 'png';
      final destPath = '${dir.path}/payment_scanner.$ext';

      final previousPath = settings.scannerImagePath;
      await sourceFile.copy(destPath);
      await settings.setScannerImage(destPath);

      // Remove the old image, which may have a different extension, only now
      // that the new one is in place.
      if (previousPath != null && previousPath != destPath) {
        final previousFile = File(previousPath);
        if (await previousFile.exists()) await previousFile.delete();
      }

      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Scanner image uploaded')));
      }
    } catch (e) {
      debugPrint('Uploading the scanner image failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('The image could not be uploaded. Please try again.')));
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _instagramCtrl.text = Brand.instagramName(_instagramCtrl.text) ?? '';
    setState(() => _isSaving = true);
    try {
      final settings = context.read<SettingsProvider>();
      final saved = await trySave(context, () => settings.updateAll(
        parlourName: _parlourNameCtrl.text.trim(),
        ownerName: _ownerNameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        instagram: _instagramCtrl.text,
        website: _websiteCtrl.text.trim(),
        mapLink: _mapLinkCtrl.text.trim(),
      ), failure: 'The settings could not be saved. Please try again.');
      if (saved && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved successfully!')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
