import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/photo.dart';
import '../../core/theme/app_theme.dart';
import 'app_widgets.dart';
import 'design.dart';
import 'load_and_save.dart';

/// Opens the phone's camera or its pictures. The app gets only the chosen one.
class PhotoPicker {
  const PhotoPicker();

  /// Replaced in tests.
  static PhotoPicker instance = const PhotoPicker();

  /// Small enough that hundreds fit in a backup, and large enough to compare.
  Future<File?> pick({required bool camera}) async {
    final picked = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    return picked == null ? null : File(picked.path);
  }

  /// The setting with the visit and kind of a photo being taken.
  static const waitingFor = 'photo_waiting_for';

  /// Android may close the app while the camera is open, when memory is short.
  /// Called at the start, this keeps the photo that was taken then.
  static Future<void> recover() async {
    final waiting = await SettingsDao().getSetting(waitingFor);
    if (waiting == null) return;
    await SettingsDao().deleteSetting(waitingFor);
    final path = (await ImagePicker().retrieveLostData()).file?.path;
    final [visit, kind] = waiting.split(':');
    if (path == null) return;
    await PhotoDao().addToVisit(int.parse(visit), PhotoKind.values.byName(kind), File(path));
    await File(path).delete();
  }
}

/// Lets the user take a photo or choose one, and hands it to [keep]. Returns
/// whether it was kept.
Future<bool> addPhoto(
  BuildContext context, {
  required String title,
  required Future<void> Function(File picture) keep,
}) async {
  final camera = await showAppSheet<bool>(
    context,
    title: title,
    builder: (sheet) => AppCard(divided: true, children: [
      AppRow(
        leading: Icon(Icons.photo_camera_rounded, color: sheet.colors.textSecondary),
        title: tr('Take a Photo'),
        onTap: () => Navigator.pop(sheet, true),
      ),
      AppRow(
        leading: Icon(Icons.photo_library_rounded, color: sheet.colors.textSecondary),
        title: tr('Choose From This Phone'),
        onTap: () => Navigator.pop(sheet, false),
      ),
    ]),
  );
  if (camera == null || !context.mounted) return false;
  var kept = false;
  await trySave(context, () async {
    final picture = await PhotoPicker.instance.pick(camera: camera);
    if (picture == null) return;
    try {
      await keep(picture);
      kept = true;
    } finally {
      // What the picker made is only a copy, and shouldn't be left behind.
      await picture.delete().catchError((Object _) => picture);
    }
  }, failure: tr('The photo could not be added. Please try again.'));
  return kept;
}

/// A small [photo] that opens when tapped.
class PhotoTile extends StatelessWidget {
  final Photo photo;
  final VoidCallback? onDeleted;
  const PhotoTile(this.photo, {super.key, this.onDeleted});

  Future<void> _open(BuildContext context) async {
    final deleted = await Navigator.of(context, rootNavigator: true).push<bool>(
      MaterialPageRoute(builder: (_) => PhotoScreen(photo, canDelete: onDeleted != null)),
    );
    if (deleted == true) onDeleted?.call();
  }

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          button: true,
          image: true,
          label: tr('{kind} photo', {'kind': photo.kind.label}),
          child: InkWell(
            onTap: () => _open(context),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.small),
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: Image.file(photo.file,
                    fit: BoxFit.cover,
                    cacheWidth: 500,
                    excludeFromSemantics: true,
                    errorBuilder: _missing),
              ),
            ),
          ),
        ),
      );
}

/// Shown when a backup without photos was restored.
Widget _missing(BuildContext context, Object error, StackTrace? stack) => ColoredBox(
      color: context.colors.divider,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s),
          child: Text(tr('Photo not on this phone'),
              textAlign: TextAlign.center, style: context.text.label),
        ),
      ),
    );

/// One photo over the whole screen. Returns true once it was deleted.
class PhotoScreen extends StatelessWidget {
  final Photo photo;
  final bool canDelete;
  const PhotoScreen(this.photo, {super.key, required this.canDelete});

  Future<void> _delete(BuildContext context) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete This Photo?'),
      message: tr('It is deleted for good. Backups made earlier still have it.'),
      confirmLabel: tr('Delete'),
      confirmColor: context.colors.error,
    );
    if (!confirmed || !context.mounted) return;
    if (await trySave(context, () => PhotoDao().delete(photo)) && context.mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(tr('{kind} Photo', {'kind': photo.kind.label})),
          actions: [
            if (canDelete)
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                tooltip: tr('Delete photo'),
                onPressed: () => _delete(context),
              ),
          ],
        ),
        body: SizedBox.expand(
          child: InteractiveViewer(
            maxScale: 5,
            child: Image.file(photo.file,
                fit: BoxFit.contain,
                semanticLabel: tr('{kind} photo', {'kind': photo.kind.label}),
                errorBuilder: _missing),
          ),
        ),
      );
}
