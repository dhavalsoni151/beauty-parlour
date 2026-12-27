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
    final Brand(:logo, logoAsset: asset) = brand;
    if (logo == null && asset == null) return Center(child: icon);
    final image = Image(
      image: logo != null ? MemoryImage(logo) : AssetImage(asset!) as ImageProvider,
      fit: BoxFit.contain,
      excludeFromSemantics: true, // the name is always beside it
      errorBuilder: (_, _, _) => icon,
    );
    if (Theme.of(context).brightness == Brightness.light) return image;
    // Most logos are made for white paper, and dark ones would disappear.
    return Container(
      padding: const EdgeInsets.all(AppSpace.xs),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: image,
    );
  }
}
