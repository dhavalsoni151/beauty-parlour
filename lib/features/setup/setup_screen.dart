import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/models/setup_step.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/setup_file.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/demo_bar.dart';
import '../../shared/widgets/language_choice.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/powered_by.dart';
import '../settings/branding_screen.dart';
import '../settings/colour_picker.dart';
import '../settings/home_icon.dart';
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
        failure: tr('Something went wrong. Please try again.'));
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
    }, failure: tr('The setup file could not be used. Nothing was changed.'));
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
        title: tr('Use This Setup?'),
        message: [
          file.parlourName,
          switch (file.services.length) {
            0 => tr('No services'),
            1 => tr('1 service'),
            final n => tr('{n} services', {'n': n}),
          },
          if (file.logo != null) tr('A logo'),
          if (file.upiId case final id?)
            tr('UPI ID: {id}\nCustomers will pay to this ID, so check that it is yours.',
                {'id': id}),
        ].join('\n\n'),
        confirmLabel: tr('Use It'),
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
                title: Text(tr('Step {index} of {values}',
                    {'index': _step.index, 'values': SetupStep.values.length - 1})),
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
        const SizedBox(height: AppSpace.m),
        const PoweredBy(),
        const SizedBox(height: 24),
        ..._heading(tr('Welcome'), tr('Keep your customers, appointments and bills in one place. '
            'It works without the internet.')),
        _Choice(
          icon: Icons.store_rounded,
          title: tr('Set Up a New Parlour'),
          text: tr('It takes about two minutes.'),
          onTap: () => _goTo(_step.next),
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.cloud_download_rounded,
          title: tr('I Have a Backup'),
          text: tr('Bring back your records from another phone.'),
          onTap: _restore,
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.file_open_rounded,
          title: tr('I Have a Setup File'),
          text: tr('Use the logo, services and settings prepared for you.'),
          onTap: _useSetupFile,
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.visibility_rounded,
          title: tr('See a Demo'),
          text: tr('Try the app with made-up records first.'),
          onTap: () => showDemo(GoRouter.of(context), true),
        ),
        const SizedBox(height: 12),
        _Choice(
          icon: Icons.translate_rounded,
          title: tr('Language'),
          text: AppLanguage.values.map((l) => l.name).join(', '),
          onTap: () => chooseLanguage(context),
        ),
      ];

  List<Widget> _details() => [
        ..._heading(tr('Your Parlour'), tr('These appear on bills and messages. '
            'You can change them later in Settings.')),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: tr('Parlour Name *')),
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter the name of your parlour') : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _owner,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: tr('Owner Name')),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(labelText: tr('Phone Number')),
                validator: (v) {
                  final text = (v ?? '').trim();
                  if (text.isEmpty) return null;
                  final digits = text.replaceAll(RegExp(r'[\s()+-]'), '');
                  return RegExp(r'^\d{7,15}$').hasMatch(digits)
                      ? null
                      : tr('Enter a full phone number, or leave it empty');
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                textCapitalization: TextCapitalization.words,
                maxLines: 2,
                decoration: InputDecoration(labelText: tr('Address')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(onPressed: _isSaving ? null : _saveDetails, child: Text(tr('Next'))),
      ];

  Future<void> _saveLook(Brand look) async {
    await _goTo(
      _step.next,
      save: _look == null ? null : () => _settings.saveBranding(look),
    );
    if (mounted && _step != SetupStep.look) await offerHomeIcon(context, _settings.brand);
  }

  List<Widget> _lookStep() {
    // The name may have been changed on the step before.
    final saved = _settings.brand;
    final look = switch (_look) {
      null => saved,
      final chosen => saved.copyWith(logo: () => chosen.logo, primary: chosen.primary),
    };
    return [
      ..._heading(tr('Logo and Colour'), tr('They appear in the app and on your bills. '
          'You can change them later in Settings, under Branding.')),
      BrandPreview(brand: look),
      const SizedBox(height: AppSpace.s),
      const PoweredBy(),
      const SizedBox(height: AppSpace.l),
      LogoButtons(
        brand: look,
        onChanged: (logo) => setState(() => _look = look.copyWith(logo: () => logo)),
      ),
      const SizedBox(height: AppSpace.xl),
      Text(tr('Colour'), style: context.text.heading),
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
            : () => _saveLook(look),
        child: Text(_look == null ? tr('Skip') : tr('Next')),
      ),
    ];
  }

  List<Widget> _payments() => [
        ..._heading(tr('Taking Payments'), tr('Choose how customers usually pay. With a UPI ID, the app '
            'shows them a code to scan. You can also do this later in Settings.')),
        const PaymentSettings(),
        const SizedBox(height: AppSpace.xl),
        ElevatedButton(
          onPressed: _isSaving ? null : () => _goTo(_step.next),
          child: Text(tr('Next')),
        ),
      ];

  List<Widget> _safety() {
    final hasPin = context.select<SettingsProvider, bool>((s) => s.isPinEnabled);
    return [
      ..._heading(tr('Keep Your Records Safe'), tr('Two things to know before you start.')),
      _Note(
        icon: Icons.cloud_upload_rounded,
        title: tr('Your records are only on this phone'),
        text: tr('If the phone is lost or broken, they are gone. Make a backup often, from More and '
            'then Backup. The home screen reminds you every week.'),
      ),
      const SizedBox(height: 12),
      _Note(
        icon: Icons.lock_rounded,
        title: tr('A PIN keeps others out'),
        text: tr('The app then asks for it each time it is opened. Write it down somewhere safe: '
            'a forgotten PIN cannot be recovered.'),
      ),
      const SizedBox(height: 24),
      if (hasPin)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, color: context.colors.success),
            const SizedBox(width: 8),
            Text(tr('PIN is set')),
          ],
        )
      else
        OutlinedButton(
          onPressed: _isSaving ? null : () => context.push('/pin-setup'),
          child: Text(tr('Set a PIN')),
        ),
      const SizedBox(height: 12),
      ElevatedButton(
        onPressed: _isSaving ? null : () => _goTo(_step.next),
        child: Text(hasPin ? tr('Next') : tr('Skip')),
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
            tr('Your Services'),
            count > 0
                ? count == 1
                    ? tr('You have 1 service. You can add more from a list of common ones, now or '
                        'later from More and then Services.')
                    : tr(
                        'You have {count} services. You can add more from a list of common ones, '
                        'now or later from More and then Services.',
                        {'count': count})
                : tr('Choose from a list of common services and enter your own '
                    'prices. You can change them or add others at any time, from More and then '
                    'Services.')),
        OutlinedButton(
          onPressed: _isSaving ? null : _chooseServices,
          child: Text(tr('Choose Services')),
        ),
        const SizedBox(height: 12),
        ElevatedButton(
          onPressed: _isSaving ? null : () => _goTo(_step.next),
          child: Text(count > 0 ? tr('Start') : tr('Skip and Start')),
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
