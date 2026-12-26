import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/app_lock_provider.dart';
import '../../shared/widgets/brand_logo.dart';
import 'pin_pad.dart';

/// Full-screen PIN gate shown on cold start (and whenever the app resumes
/// from the background) while a PIN is configured. Blocks access to the rest
/// of the app until the correct PIN is entered.
class PinLockScreen extends StatefulWidget {
  const PinLockScreen({super.key});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  String _value = '';
  String? _error;
  bool _isChecking = false;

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
      error = 'The PIN could not be checked. Please try again.';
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
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Consumer<SettingsProvider>(
                  builder: (context, s, _) => s.brand.hasLogo
                      ? SizedBox.square(
                          dimension: 64, child: BrandLogo(brand: s.brand, iconSize: 56))
                      : Icon(Icons.lock_rounded, size: 56, color: context.brandColor),
                ),
                const SizedBox(height: 16),
                const Text('Enter PIN',
                    style: AppText.title),
                const SizedBox(height: 8),
                Consumer<SettingsProvider>(
                  builder: (context, s, _) => Text(
                    s.parlourName,
                    style: AppText.body,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: AppText.label.copyWith(color: AppColors.error)),
                ],
                const SizedBox(height: 24),
                PinPad(value: _value, onChanged: _onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
