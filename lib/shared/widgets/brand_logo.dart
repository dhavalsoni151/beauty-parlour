import 'package:flutter/material.dart';

import '../../core/models/brand.dart';
import '../../core/theme/app_theme.dart';

/// The parlour's logo, or a neutral icon when it has none.
class BrandLogo extends StatelessWidget {
  final Brand brand;
  final double iconSize;
  const BrandLogo({super.key, required this.brand, required this.iconSize});

  @override
  Widget build(BuildContext context) {
    final icon = Icon(Icons.spa_rounded, size: iconSize, color: context.brandColor);
    final asset = brand.logoAsset;
    if (asset == null) return Center(child: icon);
    return Image.asset(asset, fit: BoxFit.contain, errorBuilder: (_, _, _) => icon);
  }
}
