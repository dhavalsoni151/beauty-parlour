import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/models/brand.dart';
import '../../core/models/setup_step.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/setup_file.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/demo_bar.dart';
import '../../shared/widgets/load_and_save.dart';
import '../settings/branding_screen.dart';
import '../settings/colour_picker.dart';
import '../settings/payment_settings.dart';

/// Sets up a new, empty install, or restores a backup. The splash screen opens
/// it when `SettingsProvider.pendingSetup` says so.
class SetupScreen extends StatefulWidget {
  /// Lets tests supply a setup file.
  final Future<List<int>?> Function() pickSetupFile;
  const SetupScreen({super.key, this.pickSetupFile = _pickSetupFile});

  static Future<List<int>?> _pickSetupFile() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
    return file?.readAsBytes();
  }


  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final _settings = context.read<SettingsProvider>();
  late SetupStep _step = _settings.savedSetupStep;
  bool _isSaving = false;

  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(
      text: _settings.brand.name == Brand.defaultName ? '' : _settings.brand.name);
  late final _owner = TextEditingController(text: _settings.ownerName);
  late final _phone = TextEditingController(text: _settings.phone);
  late final _address = TextEditingController(text: _settings.address);

  /// The logo and colour chosen here but not saved yet.
  Brand? _look;

  @override
  void dispose() {
    for (final c in [_name, _owner, _phone, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Runs [save], then goes to [step], or to the home screen after the last.
  Future<void> _goTo(SetupStep? step, {Future<void> Function()? save}) async {
    if (_isSaving) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    final saved = await trySave(context, () async {
      await save?.call();
      await _settings.saveSetupStep(step);
    });
    if (!mounted) return;
    setState(() {
      _isSaving = false;
      if (saved && step != null) _step = step;
    });
    if (saved && step == null) context.go('/');
  }

  Future<void> _saveDetails() async {
    if (!_formKey.currentState!.validate()) return;
    final brand = _settings.brand;
    await _goTo(
      _step.next,
      save: () => _settings.updateAll(
        parlourName: _name.text.trim(),
        ownerName: _owner.text.trim(),
        phone: _phone.text.trim(),
        address: _address.text.trim(),
        instagram: brand.instagram,
        website: brand.website,
        mapLink: brand.mapLink,
      ),
    );
  }

  /// Opens the usual restore screen. Once it has brought records back, there
  /// is nothing left to set up.
  Future<void> _restore() async {
    await context.push('/backup-restore');
    if (!mounted) return;
    var restored = false;
    await trySave(context, () async => restored = await _settings.pendingSetup() == null,
        failure: 'Something went wrong. Please try again.');
    if (restored && mounted) context.go('/');
  }

  /// Loads what was prepared on another phone, once the user has seen what it
  /// is. The next steps then show it, ready to be changed.
  Future<void> _useSetupFile() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    var isLoaded = false;
    await trySave(context, () async {
      final bytes = await widget.pickSetupFile();
      if (bytes == null) return;
      final file = await SetupFile.read(bytes);
      if (!mounted || !await _confirmSetupFile(file) || !mounted) return;
      final categories = context.read<CategoryProvider>();
      final services = context.read<ServiceProvider>();
      await file.save();
      isLoaded = true;
      await _settings.loadSettings();
      await Future.wait([categories.loadCategories(), services.loadServices()]);
    }, failure: 'The setup file could not be used. Nothing was changed.');
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!isLoaded) return;
    _look = null;
    _name.text = _settings.brand.name;
    _owner.text = _settings.ownerName;
    _phone.text = _settings.phone;
    _address.text = _settings.address;
    await _goTo(SetupStep.details);
  }

  Future<bool> _confirmSetupFile(SetupFile file) => ConfirmDialog.show(
        context,
        title: 'Use This Setup?',
        message: [
          file.parlourName,
          switch (file.services.length) {
            0 => 'No services',
            1 => '1 service',
            final n => '$n services',
          },
          if (file.logo != null) 'A logo',
          if (file.upiId case final id?)
            'UPI ID: $id\nCustomers will pay to this ID, so check that it is yours.',
        ].join('\n\n'),
        confirmLabel: 'Use It',
      );

  @override
  Widget build(BuildContext context) {
    final previous = _step.previous;
    return PopScope(
      // Back goes to the step before, and leaves the app from the first one.
      canPop: previous == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && previous != null) _goTo(previous);
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: previous == null
            ? null
            : AppBar(
                leading: BackButton(onPressed: () => _goTo(previous)),
                title: Text('Step ${_step.index} of ${SetupStep.values.length - 1}'),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(4),
                  child: LinearProgressIndicator(
                    value: _step.index / (SetupStep.values.length - 1),
                    color: context.brandColor,
                    backgroundColor: context.brandTint,
                  ),
                ),
              ),
        body: SafeArea(
          child: ListView(
            key: ValueKey(_step), // each step starts at the top
            padding: const EdgeInsets.all(24),
            children: switch (_step) {
              SetupStep.welcome => _welcome(),
              SetupStep.details => _details(),
              SetupStep.look => _lookStep(),
              SetupStep.payments => _payments(),
              SetupStep.safety => _safety(),
              SetupStep.services => _services(),
            },
          ),
        ),
      ),
    );
  }

  List<Widget> _heading(String title, String text) => [
        Text(title,
            style: context.text.title),
        const SizedBox(height: 8),
        Text(text, style: context.text.body),
        const SizedBox(height: 24),
      ];

  List<Widget> _welcome() => [
        const SizedBox(height: 48),
        Icon(Icons.spa_rounded, size: 72, color: context.brandColor),
        const SizedBox(height: 24),
        ..._heading('Welcome', 'Keep your customers, appointments and bills in one place. '
            'It works without the internet.'),
        _Choice(
          icon: Icons.store_rounded,
          title: 'Set Up a New Parlour',
          text: 'It takes about two minutes.',
          onTap: () => _goTo(_step.next),
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.cloud_download_rounded,
          title: 'I Have a Backup',
          text: 'Bring back your records from another phone.',
          onTap: _restore,
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.file_open_rounded,
          title: 'I Have a Setup File',
          text: 'Use the logo, services and settings prepared for you.',
          onTap: _useSetupFile,
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.visibility_rounded,
          title: 'See a Demo',
          text: 'Try the app with made-up records first.',
          onTap: () => showDemo(GoRouter.of(context), true),
        ),
      ];

  List<Widget> _details() => [
        ..._heading('Your Parlour', 'These appear on bills and messages. '
            'You can change them later in Settings.'),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Parlour Name *'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the name of your parlour' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _owner,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Owner Name'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return null;
                  final digits = text.replaceAll(RegExp(r'[\s()+-]'), '');
                  return RegExp(r'^\d{7,15}$').hasMatch(digits)
                      ? null
                      : 'Enter a full phone number, or leave it empty';
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                textCapitalization: TextCapitalization.words,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(onPressed: _isSaving ? null : _saveDetails, child: const Text('Next')),
      ];

  List<Widget> _lookStep() {
    // The name may have been changed on the step before.
    final saved = _settings.brand;
    final look = switch (_look) {
      null => saved,
      final chosen => saved.copyWith(logo: () => chosen.logo, primary: chosen.primary),
    };
    return [
      ..._heading('Logo and Colour', 'They appear in the app and on your bills. '
          'You can change them later in Settings, under Branding.'),
      BrandPreview(brand: look),
      const SizedBox(height: AppSpace.l),
      LogoButtons(
        brand: look,
        onChanged: (logo) => setState(() => _look = look.copyWith(logo: () => logo)),
      ),
      const SizedBox(height: AppSpace.xl),
      Text('Colour', style: context.text.heading),
      const SizedBox(height: AppSpace.m),
      ColourPicker(
        value: Color(look.primary),
        onChanged: (color) =>
            setState(() => _look = look.copyWith(primary: color.toARGB32())),
      ),
      const SizedBox(height: AppSpace.xl),
      ElevatedButton(
        onPressed: _isSaving
            ? null
            : () => _goTo(
                  _step.next,
                  save: _look == null ? null : () => _settings.saveBranding(look),
                ),
        child: Text(_look == null ? 'Skip' : 'Next'),
      ),
    ];
  }

  List<Widget> _payments() => [
        ..._heading('Taking Payments', 'Choose how customers usually pay. With a UPI ID, the app '
            'shows them a code to scan. You can also do this later in Settings.'),
        const PaymentSettings(),
        const SizedBox(height: AppSpace.xl),
        ElevatedButton(
          onPressed: _isSaving ? null : () => _goTo(_step.next),
          child: const Text('Next'),
        ),
      ];

  List<Widget> _safety() {
    final hasPin = context.select<SettingsProvider, bool>((s) => s.isPinEnabled);
    return [
      ..._heading('Keep Your Records Safe', 'Two things to know before you start.'),
      const _Note(
        icon: Icons.cloud_upload_rounded,
        title: 'Your records are only on this phone',
        text: 'If the phone is lost or broken, they are gone. Make a backup often, from More and '
            'then Backup. The home screen reminds you every week.',
      ),
      const SizedBox(height: 12),
      const _Note(
        icon: Icons.lock_rounded,
        title: 'A PIN keeps others out',
        text: 'The app then asks for it each time it is opened. Write it down somewhere safe: '
            'a forgotten PIN cannot be recovered.',
      ),
      const SizedBox(height: 24),
      if (hasPin)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, color: context.colors.success),
            const SizedBox(width: 8),
            const Text('PIN is set'),
          ],
        )
      else
        OutlinedButton(
          onPressed: _isSaving ? null : () => context.push('/pin-setup'),
          child: const Text('Set a PIN'),
        ),
      const SizedBox(height: 12),
      ElevatedButton(
        onPressed: _isSaving ? null : () => _goTo(_step.next),
        child: Text(hasPin ? 'Next' : 'Skip'),
      ),
    ];
  }

  Future<void> _chooseServices() async {
    // The list returns true once services were added.
    if (await context.push('/starter-services') == true && mounted) await _goTo(_step.next);
  }

  List<Widget> _services() {
    final count = context.watch<ServiceProvider>().allServices.length;
    return [
        ..._heading(
            'Your Services',
            count > 0
                ? 'You have ${count == 1 ? '1 service' : '$count services'}. You can add more from '
                    'a list of common ones, now or later from More and then Services.'
                : 'Choose from a list of common services and enter your own '
                    'prices. You can change them or add others at any time, from More and then '
                    'Services.'),
        OutlinedButton(
          onPressed: _isSaving ? null : _chooseServices,
          child: const Text('Choose Services'),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _isSaving ? null : () => _goTo(_step.next),
          child: Text(count > 0 ? 'Start' : 'Skip and Start'),
        ),
      ];
  }
}

class _Choice extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  const _Choice(
      {required this.icon, required this.title, required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          leading: Icon(icon, size: 32, color: context.brandColor),
          title: Text(title, style: context.text.row),
          subtitle: Text(text),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: onTap,
        ),
      );
}

class _Note extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  const _Note({required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: context.brandColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: context.text.heading),
                const SizedBox(height: 4),
                Text(text, style: context.text.body),
              ],
            ),
          ),
        ],
      );
}
