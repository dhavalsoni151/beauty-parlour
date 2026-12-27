import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/app_lock_provider.dart';
import '../../core/services/fingerprint.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/powered_by.dart';
import 'pin_pad.dart';

/// Full-screen PIN gate shown on cold start (and whenever the app resumes
/// from the background) while a PIN is configured. Blocks access to the rest
/// of the app until the correct PIN is entered, or a fingerprint matches when
/// that is turned on.
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> with WidgetsBindingObserver {
  String _value = '';
  String? _error;
  bool _isChecking = false;

  /// Whether the fingerprint was asked for since the app came to the front.
  /// Android's own question also takes the focus and gives it back, which must
  /// not start it again.
  bool _wasAsked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The lock appears as the app leaves the screen, which is too early to ask.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = WidgetsBinding.instance.lifecycleState;
      if (state == null || state == AppLifecycleState.resumed) _askOnce();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _wasAsked = false;
    if (state == AppLifecycleState.resumed) _askOnce();
  }

  void _askOnce() {
    if (!mounted || _wasAsked || !context.read<SettingsProvider>().usesFingerprint) return;
    _askFingerprint();
  }

  Future<void> _askFingerprint() async {
    _wasAsked = true;
    final appLock = context.read<AppLockProvider>();
    if (await Fingerprint.instance.check(reason: tr('Open the app'), cancel: tr('Use PIN'))) {
      appLock.unlock();
    }
  }

  Future<void> _onChanged(String v) async {
    if (_isChecking) return;
    setState(() {
      _value = v;
      _error = null;
    });
    if (v.length != kPinLength) return;

    final settings = context.read<SettingsProvider>();
    final appLock = context.read<AppLockProvider>();
    setState(() => _isChecking = true);
    String? error;
    try {
      error = await settings.checkPin(v);
    } catch (_) {
      error = tr('The PIN could not be checked. Please try again.');
    }
    if (error == null) appLock.unlock();
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _error = error;
      _value = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        child: PinLayout(
          header: [
                Consumer<SettingsProvider>(
                  builder: (context, s, _) => s.brand.hasLogo
                      ? SizedBox.square(
                          dimension: 64, child: BrandLogo(brand: s.brand, iconSize: 56))
                      : Icon(Icons.lock_rounded, size: 56, color: context.brandColor),
                ),
                const SizedBox(height: 16),
                Text(tr('Enter PIN'),
                    style: context.text.title),
                const SizedBox(height: 8),
                Consumer<SettingsProvider>(
                  builder: (context, s, _) => Text(
                    s.parlourName,
                    style: context.text.body,
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                const PoweredBy(),
                if (context.watch<SettingsProvider>().usesFingerprint)
                  TextButton.icon(
                    onPressed: _askFingerprint,
                    icon: const Icon(Icons.fingerprint_rounded, size: 20),
                    label: Text(tr('Use Fingerprint')),
                  ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: context.text.label.copyWith(color: context.colors.error)),
                ],
          ],
          pad: PinPad(value: _value, onChanged: _onChanged),
        ),
      ),
    );
  }
}
