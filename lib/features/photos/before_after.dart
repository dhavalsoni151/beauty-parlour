import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/photo.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/photos.dart';

/// The photos of one visit, before on the left and after on the right.
class BeforeAfter extends StatelessWidget {
  final List<Photo> photos;
  final VoidCallback? onDeleted;

  /// Adds a button under each side.
  final ValueChanged<PhotoKind>? onAdd;
  const BeforeAfter(this.photos, {super.key, this.onDeleted, this.onAdd});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _side(context, PhotoKind.before)),
          const SizedBox(width: AppSpace.m),
          Expanded(child: _side(context, PhotoKind.after)),
        ],
      );

  Widget _side(BuildContext context, PhotoKind kind) {
    final own = [for (final p in photos) if (p.kind == kind) p];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(kind.label, style: context.text.labelStrong),
        const SizedBox(height: AppSpace.xs),
        for (final p in own) ...[
          PhotoTile(p, key: ValueKey(p.id), onDeleted: onDeleted),
          const SizedBox(height: AppSpace.s),
        ],
        if (own.isEmpty && onAdd == null) Text(tr('No photo'), style: context.text.label),
        if (onAdd case final add?)
          OutlinedButton.icon(
            onPressed: () => add(kind),
            icon: const Icon(Icons.add_a_photo_rounded, size: 18),
            label: Text(tr('Add'), maxLines: 1),
          ),
      ],
    );
  }
}
