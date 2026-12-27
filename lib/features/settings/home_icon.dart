import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/parlour_icon.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/load_and_save.dart';

/// Offers to put the logo of the saved [brand] on the home screen, when it
/// isn't there yet and this phone can do it.
Future<void> offerHomeIcon(BuildContext context, Brand brand) async {
  if (!brand.hasLogo || await ParlourIcon.instance.state() != HomeIconState.possible) return;
  if (!context.mounted) return;
  final wanted = await ConfirmDialog.show(
    context,
    title: tr('Put Your Logo on the Home Screen?'),
    message: tr('You can then open the app with your own logo and name. '
        'The app\'s usual icon stays in the list of apps.'),
    cancelLabel: tr('Not Now'),
    confirmLabel: tr('Add'),
  );
  if (wanted && context.mounted) await _add(context, brand);
}

Future<void> _add(BuildContext context, Brand brand) async {
  final failure = tr('This phone could not add the icon.');
  var added = false;
  final worked =
      await trySave(context, () async => added = await ParlourIcon.instance.add(brand), failure: failure);
  if (worked && !added && context.mounted) showMessage(context, failure);
}

/// Adds the saved logo to the home screen, or says that it is there. Nothing
/// is shown without a saved logo, or on a phone that can't do it.
class HomeIconRow extends StatefulWidget {
  const HomeIconRow({super.key});

  @override
  State<HomeIconRow> createState() => _HomeIconRowState();
}

class _HomeIconRowState extends State<HomeIconRow> with WidgetsBindingObserver {
  var _state = HomeIconState.unsupported;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Android asks in a window of its own, and doesn't tell the answer.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final state = await ParlourIcon.instance.state();
    if (mounted) setState(() => _state = state);
  }

  @override
  Widget build(BuildContext context) {
    final brand = context.watch<SettingsProvider>().brand;
    if (!brand.hasLogo || _state == HomeIconState.unsupported) return const SizedBox.shrink();
    final isAdded = _state == HomeIconState.added;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Home Screen'), style: context.text.heading),
          const SizedBox(height: AppSpace.s),
          Text(
            isAdded
                ? tr('Your logo is on the home screen. It changes when you save a new one.')
                : tr('Open the app with your own logo and name. '
                    'The app\'s usual icon stays in the list of apps.'),
            style: context.text.label,
          ),
          if (!isAdded) ...[
            const SizedBox(height: AppSpace.s),
            OutlinedButton.icon(
              onPressed: () async {
                await _add(context, brand);
                await _check();
              },
              icon: const Icon(Icons.add_to_home_screen_rounded, size: 18),
              label: Text(tr('Add Saved Logo')),
            ),
          ],
        ],
      ),
    );
  }
}
