import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../database/daos/db_exceptions.dart';
import '../l10n/l10n.dart';

class NotAnImageException implements UserMessageException {
  const NotAnImageException();

  @override
  String get message => tr('This file is not an image the app can read.');
}

/// Android can't read a database row over 2 MB, and storing an image as text
/// makes it a third larger.
const _maxBytes = 1000000;

/// Makes an image small enough to store: at most [maxSide] pixels each way.
/// Throws a [NotAnImageException] for a file that isn't an image.
Future<Uint8List> fitImage(Uint8List bytes, {required int maxSide}) async {
  for (var side = maxSide; ; side ~/= 2) {
    final image = await decodeImage(bytes, maxSide: side);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png!.lengthInBytes <= _maxBytes) return png.buffer.asUint8List();
  }
}

/// The picture in [bytes], made smaller when a side is over [maxSide] pixels.
/// Throws a [NotAnImageException] for a file that isn't an image.
Future<ui.Image> decodeImage(Uint8List bytes, {required int maxSide}) async {
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (width, height) {
        final scale = min(1.0, maxSide / max(width, height));
        return ui.TargetImageSize(
          width: max(1, (width * scale).round()),
          height: max(1, (height * scale).round()),
        );
      },
    );
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    return image;
  } catch (_) {
    throw const NotAnImageException();
  }
}
