import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/powered_by.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    final settings = context.read<SettingsProvider>();
    _timer = Timer(const Duration(seconds: 2), () async {
      var isNew = false;
      try {
        isNew = await settings.pendingSetup() != null;
      } catch (e) {
        debugPrint('Checking for a new install failed: $e');
      }
      if (mounted) context.go(isNew ? '/setup' : '/');
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final brand = context.watch<SettingsProvider>().brand;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: BrandLogo(brand: brand, iconSize: 72),
                ),
                const SizedBox(height: 24),
                Text(brand.name, textAlign: TextAlign.center, style: context.text.amount),
                if (brand.tagline.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(brand.tagline, textAlign: TextAlign.center, style: context.text.body),
                ],
                const SizedBox(height: AppSpace.m),
                const PoweredBy(),
                const SizedBox(height: 40),
                const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
