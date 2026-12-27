import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'fit_image.dart';

/// Something that makes a logo look worse than it could.
enum LogoProblem { faint, blurry, wide }

/// What is wrong with [logo], shown on white as on a bill.
Future<Set<LogoProblem>> logoProblems(ui.Image logo) async {
  // Measured at the size it is stored at: a blur that is gone then is no problem.
  final scale = min(1.0, 512 / max(logo.width, logo.height));
  final width = max(1, (logo.width * scale).round());
  final height = max(1, (logo.height * scale).round());
  final pixels = await _pixels(await _draw(width, height, (canvas) {
    canvas.drawColor(const Color(0xFFFFFFFF), BlendMode.src);
    paintLogo(canvas, logo, Offset.zero & Size(width / 1, height / 1));
  }));
  int light(int x, int y) {
    final i = (y * width + x) * 4;
    return (pixels[i] * 299 + pixels[i + 1] * 587 + pixels[i + 2] * 114) ~/ 1000;
  }

  var darkest = 255, lightest = 0, strongest = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final here = light(x, y);
      darkest = min(darkest, here);
      lightest = max(lightest, here);
      if (x > 0) strongest = max(strongest, (here - light(x - 1, y)).abs());
      if (y > 0) strongest = max(strongest, (here - light(x, y - 1)).abs());
    }
  }
  final contrast = lightest - darkest;
  return {
    if (contrast < 40)
      LogoProblem.faint
    // Between neighbouring pixels, a sharp edge changes by most of the contrast.
    else if (strongest < contrast * 0.12)
      LogoProblem.blurry,
    if (max(logo.width, logo.height) > min(logo.width, logo.height) * 2) LogoProblem.wide,
  };
}

/// Where a logo of [size] is in a square frame with sides of [side]. At a
/// [zoom] of 1 all of it is in the frame. [offset] moves it, as a share of the
/// side, but never so far that the frame has more empty space than needed.
Rect logoInFrame(Size size, double side, double zoom, Offset offset) {
  final shown = size * (side / size.longestSide * zoom);
  double clamp(double by, double length) {
    final room = max(0.0, (length - side) / 2);
    return (by * side).clamp(-room, room);
  }

  return Rect.fromCenter(
    center: Offset(
        side / 2 + clamp(offset.dx, shown.width), side / 2 + clamp(offset.dy, shown.height)),
    width: shown.width,
    height: shown.height,
  );
}

void paintLogo(Canvas canvas, ui.Image logo, Rect where) => canvas.drawImageRect(
    logo,
    Offset.zero & Size(logo.width / 1, logo.height / 1),
    where,
    Paint()..filterQuality = FilterQuality.medium);

/// The part of [logo] that is in the frame, at most 512 pixels each way.
Future<Uint8List> cropLogo(ui.Image logo, double zoom, Offset offset) async {
  final size = Size(logo.width / 1, logo.height / 1);
  // No larger than the picture has pixels for.
  final side = (size.longestSide / zoom).clamp(1, 512).round();
  return _png(await _draw(side, side,
      (canvas) => paintLogo(canvas, logo, logoInFrame(size, side / 1, zoom, offset))));
}

/// The picture for an icon on the home screen. The phone cuts it to its own
/// shape, and may leave only a circle of 61% of the width.
Future<Uint8List> homeIcon(Uint8List bytes) async {
  const side = 432;
  final logo = await decodeImage(bytes, maxSide: side);
  final background = await _cornerColour(logo);
  // With its own colour all around it, its corners can be cut off unseen.
  final box = side * (background == null ? 0.48 : 0.62);
  final size = Size(logo.width / 1, logo.height / 1);
  final icon = await _draw(side, side, (canvas) {
    canvas.drawColor(background ?? const Color(0xFFFFFFFF), BlendMode.src);
    canvas.translate((side - box) / 2, (side - box) / 2);
    paintLogo(canvas, logo, logoInFrame(size, box, 1, Offset.zero));
  });
  logo.dispose();
  return _png(icon);
}

/// The colour that [logo] has in all four corners, or null.
Future<Color?> _cornerColour(ui.Image logo) async {
  final data = (await logo.toByteData())!.buffer.asUint8List();
  final last = (logo.height - 1) * logo.width;
  final corners = [
    for (final p in [0, logo.width - 1, last, last + logo.width - 1]) data.sublist(p * 4, p * 4 + 4),
  ];
  final first = corners.first;
  for (final corner in corners) {
    if (corner[3] < 250) return null;
    for (var i = 0; i < 3; i++) {
      if ((corner[i] - first[i]).abs() > 12) return null;
    }
  }
  return Color.fromARGB(255, first[0], first[1], first[2]);
}

Future<ui.Image> _draw(int width, int height, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

Future<Uint8List> _pixels(ui.Image image) async {
  final data = await image.toByteData();
  image.dispose();
  return data!.buffer.asUint8List();
}

Future<Uint8List> _png(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
