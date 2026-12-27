import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';

/// Explains with drawn examples which logos look good.
Future<void> showLogoGuide(BuildContext context) => showAppSheet<void>(
      context,
      title: tr('What Makes a Good Logo'),
      builder: (context) {
        final icon = Icon(Icons.spa_rounded, size: 40, color: context.brandColor);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Example(
              good: true,
              title: tr('Square and Clear'),
              text: tr('At least 512 × 512 pixels, on a white or see-through background. '
                  'A PNG file is best.'),
              child: icon,
            ),
            _Example(
              title: tr('Small or Blurry'),
              text: tr('A screenshot or a picture sent many times loses its sharp edges. '
                  'Ask your designer for the original file.'),
              child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 4, sigmaY: 4), child: icon),
            ),
            _Example(
              title: tr('Very Wide'),
              text: tr('A long banner becomes tiny in a square. Use only its symbol.'),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.spa_rounded, size: 14, color: context.brandColor),
                  const SizedBox(width: AppSpace.xs),
                  _bar(context, 32),
                ],
              ),
            ),
            _Example(
              title: tr('Small Text'),
              text: tr('An address or phone number in the logo can\'t be read. '
                  'The app shows your details beside it.'),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.spa_rounded, size: 20, color: context.brandColor),
                  for (final width in [44.0, 36.0, 40.0]) ...[
                    const SizedBox(height: AppSpace.xs),
                    _bar(context, width),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );

Widget _bar(BuildContext context, double width) =>
    Container(width: width, height: 3, color: context.colors.textSecondary);

class _Example extends StatelessWidget {
  final bool good;
  final String title;
  final String text;
  final Widget child;
  const _Example({this.good = false, required this.title, required this.text, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.l),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 64,
                height: 64,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  border: Border.all(color: context.colors.divider),
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
                child: Center(child: child),
              ),
            ),
            const SizedBox(width: AppSpace.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        good ? Icons.check_circle_rounded : Icons.cancel_rounded,
                        size: 18,
                        color: good ? context.colors.success : context.colors.error,
                        semanticLabel: good ? tr('Good') : tr('Not Good'),
                      ),
                      const SizedBox(width: AppSpace.xs),
                      Expanded(child: Text(title, style: context.text.labelStrong)),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(text, style: context.text.label),
                ],
              ),
            ),
          ],
        ),
      );
}
