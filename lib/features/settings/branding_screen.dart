import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/providers/settings_provider.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'colour_picker.dart';

/// Chooses the parlour's colour, with a preview before it is saved.
class BrandingScreen extends StatefulWidget {
  const BrandingScreen({super.key});

  @override
  State<BrandingScreen> createState() => _BrandingScreenState();
}

class _BrandingScreenState extends State<BrandingScreen> {
  late final _settings = context.read<SettingsProvider>();
  late var _color = Color(_settings.brand.primary);

  Future<void> _save() async {
    final saved = await trySave(context, () => _settings.setBrandColour(_color),
        failure: 'The colour could not be saved. Please try again.');
    if (saved && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Branding')),
        bottomNavigationBar: BottomActionBar(
          button: ElevatedButton(onPressed: _save, child: const Text('Save Branding')),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ColourPreview(color: _color, parlourName: _settings.parlourName),
            const SizedBox(height: 24),
            ColourPicker(value: _color, onChanged: (color) => setState(() => _color = color)),
          ],
        ),
      );
}
