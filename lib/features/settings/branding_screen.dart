import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'colour_picker.dart';
import 'home_icon.dart';
import 'logo_guide.dart';
import 'logo_screen.dart';

/// The parlour's name, tagline, logo and colour, with a preview before they
/// are saved.
class BrandingScreen extends StatefulWidget {
  /// Replaced in tests.
  final Future<Uint8List?> Function() pickImage;
  const BrandingScreen({super.key, this.pickImage = pickImageFile});

  @override
  State<BrandingScreen> createState() => _BrandingScreenState();
}

/// The image chosen in the phone's file picker, or null when none was.
Future<Uint8List?> pickImageFile() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  return file?.readAsBytes();
}

class _BrandingScreenState extends State<BrandingScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _settings = context.read<SettingsProvider>();
  late final _name = TextEditingController(text: _settings.parlourName);
  late final _tagline = TextEditingController(text: _settings.brand.tagline);
  late Brand _brand = _settings.brand;
  bool _isSaving = false;

  @override
  void dispose() {
    _name.dispose();
    _tagline.dispose();
    super.dispose();
  }

  void _retype(String _) =>
      setState(() => _brand = _brand.copyWith(name: _name.text.trim(), tagline: _tagline.text.trim()));

  Future<void> _reset() async {
    final confirmed = await ConfirmDialog.show(context,
        title: tr('Reset the Look?'),
        message: tr('The logo is removed, and the tagline and colour go back to the app\'s own. '
            'The parlour\'s name stays. Nothing changes until you save.'),
        confirmLabel: tr('Reset'));
    if (!confirmed || !mounted) return;
    setState(() {
      _tagline.text = Brand.defaultTagline;
      _brand = _brand.copyWith(
        tagline: Brand.defaultTagline,
        logo: () => null,
        primary: Brand.defaultPrimary,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    final hasNewLogo = _brand.logo != null && _brand.logo != _settings.brand.logo;
    final saved = await trySave(context, () => _settings.saveBranding(_brand),
        failure: tr('The branding could not be saved. Please try again.'));
    if (saved && hasNewLogo && mounted) await offerHomeIcon(context, _settings.brand);
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (saved) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Branding')),
        actions: [TextButton(onPressed: _reset, child: Text(tr('Reset')))],
      ),
      bottomNavigationBar: BottomActionBar(
        button: ElevatedButton(
          onPressed: _isSaving ? null : _save,
          child: Text(tr('Save Branding')),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            BrandPreview(brand: _brand),
            const SizedBox(height: 24),
            Text(tr('Name and logo'), style: context.text.heading),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              onChanged: _retype,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr('Parlour Name')),
              validator: (v) => v!.trim().isEmpty ? tr('Enter your parlour\'s name') : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _tagline,
              onChanged: _retype,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr('Tagline (Optional)'),
                helperText: tr('Shown under the name when the app opens'),
              ),
            ),
            const SizedBox(height: 12),
            LogoButtons(
              brand: _brand,
              pickImage: widget.pickImage,
              onChanged: (logo) => setState(() => _brand = _brand.copyWith(logo: () => logo)),
            ),
            const SizedBox(height: 24),
            Text(tr('Colour'), style: context.text.heading),
            const SizedBox(height: 12),
            ColourPicker(
              value: Color(_brand.primary),
              onChanged: (color) =>
                  setState(() => _brand = _brand.copyWith(primary: color.toARGB32())),
            ),
            const HomeIconRow(),
          ],
        ),
      ),
    );
  }
}

/// Adds, replaces or removes the logo of [brand], with advice on a good one.
class LogoButtons extends StatelessWidget {
  final Brand brand;
  final Future<Uint8List?> Function() pickImage;
  final ValueChanged<Uint8List?> onChanged;
  const LogoButtons(
      {super.key, required this.brand, required this.onChanged, this.pickImage = pickImageFile});

  Future<void> _choose(BuildContext context) => trySave(context, () async {
        final bytes = await pickImage();
        if (bytes == null) return;
        if (!context.mounted) return;
        final logo = await LogoScreen.open(context, bytes);
        if (logo != null && context.mounted) onChanged(logo);
      }, failure: tr('The logo could not be opened. Please try again.'));

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buttons(context),
          const SizedBox(height: AppSpace.s),
          Text(
            tr('Best is a square picture of at least 512 × 512 pixels, '
                'with your logo on a plain background.'),
            style: context.text.label,
          ),
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => showLogoGuide(context),
            child: Text(tr('See Examples')),
          ),
        ],
      );

  Widget _buttons(BuildContext context) => Wrap(
        spacing: AppSpace.s,
        children: [
          OutlinedButton.icon(
            onPressed: () => _choose(context),
            icon: const Icon(Icons.image_rounded, size: 18),
            label: Text(brand.hasLogo ? tr('Replace Logo') : tr('Add Logo')),
          ),
          if (brand.hasLogo)
            TextButton(onPressed: () => onChanged(null), child: Text(tr('Remove Logo'))),
        ],
      );
}

/// How the app looks with [brand], before it is saved.
class BrandPreview extends StatelessWidget {
  final Brand brand;
  const BrandPreview({super.key, required this.brand});

  @override
  Widget build(BuildContext context) => Theme(
        data: AppTheme.of(Color(brand.primary), Theme.of(context).brightness),
        child: ExcludeFocus(
          child: IgnorePointer(
            child: AppCard(children: [
              Text(tr('Preview'), style: context.text.labelStrong),
              const SizedBox(height: 8),
              Row(
                children: [
                  SizedBox(width: 48, height: 48, child: BrandLogo(brand: brand, iconSize: 32)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(brand.name, style: context.text.title),
                        if (brand.tagline.isNotEmpty) Text(brand.tagline, style: context.text.label),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: Text(tr('Cash')), selected: true, onSelected: (_) {}),
                ChoiceChip(label: const Text('UPI'), selected: false, onSelected: (_) {}),
                TextButton(onPressed: () {}, child: Text(tr('Change'))),
              ]),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: () {}, child: Text(tr('Save Bill'))),
            ]),
          ),
        ),
      );
}
