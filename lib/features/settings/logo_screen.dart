import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/fit_image.dart';
import '../../core/utils/logo_image.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// Lets the user cut a chosen picture to the logo in it, and says what could
/// make it look bad. Returns the logo to use, or null when they went back.
class LogoScreen extends StatefulWidget {
  final Uint8List picture;

  /// Decoded from [picture]. This screen disposes it.
  final ui.Image image;
  final Set<LogoProblem> problems;
  const LogoScreen(
      {super.key, required this.picture, required this.image, required this.problems});

  /// Throws a [NotAnImageException] for a file that isn't an image.
  static Future<Uint8List?> open(BuildContext context, Uint8List picture) async {
    final image = await decodeImage(picture, maxSide: 2048);
    final problems = await logoProblems(image);
    if (!context.mounted) {
      image.dispose();
      return null;
    }
    return Navigator.of(context).push<Uint8List>(MaterialPageRoute(
        builder: (_) => LogoScreen(picture: picture, image: image, problems: problems)));
  }

  @override
  State<LogoScreen> createState() => _LogoScreenState();
}

class _LogoScreenState extends State<LogoScreen> {
  static const _maxZoom = 4.0;
  double _zoom = 1;
  Offset _offset = Offset.zero;
  double _zoomBefore = 1;
  bool _isSaving = false;

  late final _size = Size(widget.image.width / 1, widget.image.height / 1);

  @override
  void dispose() {
    widget.image.dispose();
    super.dispose();
  }

  /// Keeps what is in the middle of the frame there. [by] moves the picture,
  /// as a share of the frame.
  void _move(double zoom, [Offset by = Offset.zero]) {
    final to = zoom.clamp(1.0, _maxZoom);
    final offset = _offset * (to / _zoom) + by;
    // Without this, dragging past the edge would have to be undone first.
    final where = logoInFrame(_size, 1, to, offset);
    setState(() {
      _zoom = to;
      _offset = where.center - const Offset(0.5, 0.5);
    });
  }

  Future<void> _use() async {
    setState(() => _isSaving = true);
    Uint8List? logo;
    await trySave(context, () async {
      // All of it keeps its own shape, without white around it.
      logo = _zoom == 1
          ? await fitImage(widget.picture, maxSide: 512)
          : await cropLogo(widget.image, _zoom, _offset);
    }, failure: tr('The logo could not be opened. Please try again.'));
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (logo != null) Navigator.pop(context, logo);
  }

  /// The pixels the picture has for the part in the frame.
  int get _pixels => (_size.longestSide / _zoom).round();

  @override
  Widget build(BuildContext context) {
    final warnings = [
      if (_pixels < 300)
        tr('This part is only {pixels} pixels wide, so it may look blurry. '
            'Use a larger picture if you have one.', {'pixels': _pixels}),
      for (final problem in widget.problems)
        switch (problem) {
          LogoProblem.faint => tr('This logo is very light, and can hardly be seen on white. '
              'Use one with darker colours.'),
          LogoProblem.blurry =>
            tr('This picture looks blurry. Use the original file if you have it.'),
          LogoProblem.wide => tr('This picture is long and thin, so the logo will look small. '
              'Zoom in on its symbol, or use a square one.'),
        },
    ];
    return Scaffold(
      appBar: AppBar(title: Text(tr('Fit Your Logo'))),
      bottomNavigationBar: BottomActionBar(
        button: ElevatedButton(
          onPressed: _isSaving ? null : _use,
          child: Text(tr('Use This Logo')),
        ),
      ),
      body: LayoutBuilder(builder: (context, box) {
        final side = min(min(box.maxWidth - AppSpace.l * 2, box.maxHeight * 0.5), 360.0);
        return Column(
          children: [
            const SizedBox(height: AppSpace.l),
            // Not in the list, which would take a drag up or down for itself.
            Semantics(
              image: true,
              label: tr('Your Logo'),
              child: GestureDetector(
                onScaleStart: (_) => _zoomBefore = _zoom,
                onScaleUpdate: (d) => _move(_zoomBefore * d.scale, d.focalPointDelta / side),
                child: Container(
                  width: side,
                  height: side,
                  foregroundDecoration: BoxDecoration(
                    border: Border.all(color: context.brandColor, width: 2),
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.small),
                  ),
                  child: CustomPaint(painter: _LogoPainter(widget.image, _zoom, _offset)),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.l),
                children: [
                  Row(
                    children: [
                      Icon(Icons.zoom_out_rounded, color: context.colors.textSecondary),
                      Expanded(
                        child: Slider(
                          value: _zoom,
                          min: 1,
                          max: _maxZoom,
                          semanticFormatterCallback: (zoom) => '${(zoom * 100).round()}%',
                          onChanged: _move,
                        ),
                      ),
                      Icon(Icons.zoom_in_rounded, color: context.colors.textSecondary),
                    ],
                  ),
                  Text(
                    tr('The whole picture is used unless you zoom in. '
                        'Then drag it until your logo fills the square.'),
                    textAlign: TextAlign.center,
                    style: context.text.label,
                  ),
                  for (final warning in warnings) ...[
                    const SizedBox(height: AppSpace.m),
                    Notice(warning, tone: NoticeTone.warning),
                  ],
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _LogoPainter extends CustomPainter {
  final ui.Image image;
  final double zoom;
  final Offset offset;
  const _LogoPainter(this.image, this.zoom, this.offset);

  @override
  void paint(Canvas canvas, Size size) => paintLogo(canvas, image,
      logoInFrame(Size(image.width / 1, image.height / 1), size.width, zoom, offset));

  @override
  bool shouldRepaint(_LogoPainter old) => old.zoom != zoom || old.offset != offset;
}
