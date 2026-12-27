import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/photo.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/photos.dart';

/// The photos of an expense's bill, on the expense form.
class BillPhotos extends StatelessWidget {
  final List<Photo> photos;
  final VoidCallback? onAdd;
  final ValueChanged<Photo> onDeleted;
  const BillPhotos(this.photos, {super.key, required this.onAdd, required this.onDeleted});

  @override
  Widget build(BuildContext context) => AppCard(children: [
        Text(tr('Bill Photos'), style: context.text.heading),
        const SizedBox(height: AppSpace.s),
        if (photos.isNotEmpty) ...[
          Wrap(spacing: AppSpace.s, runSpacing: AppSpace.s, children: [
            for (final photo in photos)
              SizedBox(
                key: ValueKey(photo.file.path),
                width: 96,
                child: PhotoTile(photo, onDeleted: () => onDeleted(photo)),
              ),
          ]),
          const SizedBox(height: AppSpace.m),
        ],
        OutlinedButton.icon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_a_photo_rounded, size: 18),
          label: Text(tr('Add Photo')),
        ),
      ]);
}
