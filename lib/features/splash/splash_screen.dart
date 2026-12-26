import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/brand_logo.dart';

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
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: AppColors.primary,
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Your logo
                Container(
                  width: 120,
                  height: 120,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.large),
                  ),
                  child: BrandLogo(brand: brand, iconSize: 56),
                ),

                const SizedBox(height: 24),

                Text(
                  brand.name,
                  textAlign: TextAlign.center,
                  style: AppText.amount.copyWith(color: Colors.white),
                ),

                const SizedBox(height: 8),

                Text(
                  brand.tagline,
                  style: AppText.body.copyWith(color: Colors.white.withValues(alpha: 0.85)),
                ),

                const SizedBox(height: 40),

                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}