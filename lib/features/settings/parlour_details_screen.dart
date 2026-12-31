import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// The parlour's name, address and contacts, for bills and messages.
class ParlourDetailsScreen extends StatefulWidget {
  const ParlourDetailsScreen({super.key});

  @override
  State<ParlourDetailsScreen> createState() => _ParlourDetailsScreenState();
}

class _ParlourDetailsScreenState extends State<ParlourDetailsScreen> {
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Parlour Details'))),
        bottomNavigationBar: BottomActionBar(
          button: ElevatedButton(
            onPressed: _isSaving ? null : _save,
            child: Text(tr('Save Details')),
          ),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.l),
            children: [
              Text(tr('Used on bills, price lists and messages.'), style: context.text.body),
              const SizedBox(height: AppSpace.m),
              AppCard(children: [
              _buildField(_parlourNameCtrl, tr('Parlour Name'), Icons.store_rounded),
              const SizedBox(height: 12),
              _buildField(_ownerNameCtrl, tr('Owner Name'), Icons.person_rounded),
              const SizedBox(height: 12),
              _buildField(_phoneCtrl, tr('Phone Number'), Icons.phone_rounded,
                keyboardType: TextInputType.phone),
              const SizedBox(height: 12),
              _buildField(_addressCtrl, tr('Address'), Icons.location_on_rounded, maxLines: 3),
              const SizedBox(height: 12),
              _buildField(_instagramCtrl, tr('Instagram (Optional)'), Icons.camera_alt_rounded,
                hint: '@yourparlour',
                validator: (v) => v.isEmpty || Brand.instagramName(v) != null
                    ? null : tr('Enter the name only, such as @yourparlour')),
              const SizedBox(height: 12),
              _buildField(_websiteCtrl, tr('Website (Optional)'), Icons.language_rounded,
                keyboardType: TextInputType.url,
                hint: 'www.yourparlour.in',
                validator: (v) => v.isEmpty || RegExp(r'^\S+\.\S{2,}$').hasMatch(v)
                    ? null : tr('Enter an address such as www.yourparlour.in')),
              const SizedBox(height: 12),
              _buildField(_mapLinkCtrl, tr('Google Profile Link (Optional)'), Icons.map_rounded,
                keyboardType: TextInputType.url,
                hint: tr('Share your place in Google Maps and copy the link'),
                validator: (v) => v.isEmpty || RegExp(r'^https?://\S+$').hasMatch(v)
                    ? null : tr('Paste the full link, starting with https://')),
              ]),
            ],
          ),
        ),
      );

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
      ), failure: tr('The settings could not be saved. Please try again.'));
      if (saved && mounted) {
        showMessage(context, tr('Parlour details saved'));
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
