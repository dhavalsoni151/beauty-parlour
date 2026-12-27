import 'dart:io';

import 'package:beauty_parlour/core/theme/app_theme.dart';
import 'package:beauty_parlour/core/theme/brand_colours.dart';
import 'package:beauty_parlour/features/settings/design_preview_screen.dart';
import 'package:beauty_parlour/shared/widgets/design.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('screens use the shared text styles, corners and colours', () {
    // Printed documents have their own layout, in points. Payment codes and
    // logos are on white in the dark theme too.
    const exempt = [
      'price_list.dart',
      'report_export.dart',
      'bill_receipt.dart',
      'brand_pdf.dart',
      'upi_payment_code.dart',
      'payment_settings.dart',
      'brand_logo.dart',
      'logo_image.dart',
      'logo_screen.dart',
    ];
    final rules = {
      'its own font size': RegExp(r'fontSize:'),
      'its own corner size': RegExp(r'Radius\.circular\(\d'),
      'its own colour': RegExp(r'\bColor\(0x|\bColors\.(?!transparent)\w'),
      'a shadow': RegExp('boxShadow'),
      'an icon that is not rounded': RegExp(r'\bIcons\.(?!\w+_rounded\b)\w'),
    };
    final broken = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') ||
          file.path.contains('core/theme/') ||
          exempt.any(file.path.endsWith)) {
        continue;
      }
      for (final (i, line) in file.readAsLinesSync().indexed) {
        for (final MapEntry(key: name, value: rule) in rules.entries) {
          if (rule.hasMatch(line)) broken.add('${file.path}:${i + 1} has $name');
        }
      }
    }
    expect(broken, isEmpty);
  });

  for (final brightness in Brightness.values) {
    final colors = AppColors.of(brightness);
    final backgrounds = [colors.surface, colors.background, colors.fill];
    void expectReadable(Color text, Color background) =>
        expect(BrandPalette.contrast(text, background), greaterThanOrEqualTo(4.5),
            reason: '$text on $background');

    test('text is easy to read on every ${brightness.name} background', () {
      final theme = AppTheme.of(Color(BrandColour.pink.value), brightness);
      expectReadable(theme.colorScheme.onError, colors.error);
      expectReadable(colors.surface, colors.textPrimary);
      for (final background in backgrounds) {
        for (final text in [
          colors.textPrimary,
          colors.textSecondary,
          colors.error,
          colors.warning,
          colors.success,
        ]) {
          expectReadable(text, background);
        }
      }
      for (final tone in NoticeTone.values) {
        final (text, background) = tone.of(colors);
        expectReadable(text, background);
      }
    });

    test('any brand colour ends up easy to read in ${brightness.name}', () {
      for (var hue = 0.0; hue < 360; hue += 15) {
        for (final lightness in [0.0, 0.2, 0.5, 0.8, 1.0]) {
          final chosen = HSLColor.fromAHSL(1, hue, 0.9, lightness).toColor();
          final BrandPalette(:color, :onColor, :tint) = BrandPalette.of(chosen, brightness);
          expectReadable(onColor, color);
          for (final background in [...backgrounds, tint]) {
            expectReadable(color, background);
          }
        }
      }
    });
  }

  test('ready-made colours are used as they are, and codes can be typed', () {
    for (final ready in BrandColour.values) {
      expect(BrandPalette.of(Color(ready.value)).isAdjusted, isFalse, reason: ready.label);
    }
    expect(BrandColour.parse(' #c2176f '), Color(BrandColour.pink.value));
    expect(BrandColour.parse('pink'), isNull);
    expect(BrandColour.codeOf(const Color(0xFF00796B)), '00796B');
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('every component fits a small phone with ${scale}x text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.of(const Color(0xFFE91E8C)),
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!),
        home: const DesignPreviewScreen(),
      ));
      // An overflow anywhere on the way fails the test.
      await tester.dragUntilVisible(
          find.text('Open Sheet'), find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Its content'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });
  }

  test('a dialog reads its styles from itself, not from the screen below', () {
    // The screen can be gone while its dialog is still closing.
    final opens = RegExp(r'show(AppSheet|ModalBottomSheet|Dialog)(<[^(]*>)?\(');
    final wrong = <String>[];
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      for (final open in opens.allMatches(source)) {
        var end = open.end;
        for (var depth = 1; depth > 0 && end < source.length; end++) {
          if (source[end] == '(') depth++;
          if (source[end] == ')') depth--;
        }
        final call = source.substring(open.start, end);
        final builder = RegExp(r'builder: \((\w+)\)').firstMatch(call);
        if (builder == null || builder[1] == 'context') continue;
        if (RegExp(r'(?<!\w)context\.(text|colors|brand)').hasMatch(call)) wrong.add(file.path);
      }
    }
    expect(wrong, isEmpty);
  });

  testWidgets('leaving a screen while its sheet is open', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator, home: const Text('Home')));
    navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => const DesignPreviewScreen()))
        .ignore();
    await tester.pumpAndSettle();
    final screen = tester.element(find.byType(ListView));
    showAppSheet<void>(screen, title: 'Sheet', builder: (_) => const Text('Inside')).ignore();
    await tester.pumpAndSettle();
    // Only the screen goes; its sheet stays and is built again.
    navigator.currentState!.removeRoute(ModalRoute.of(screen)!);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(900, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    expect(find.text('Inside'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a screen reader reads each row by itself', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AppCard(divided: true, children: [
      AppRow(title: 'First', onTap: () {}),
      const AppRow(title: 'Second', trailing: Text('1.0')),
    ]))));
    expect(find.semantics.byLabel('First'), findsOne);
    expect(find.semantics.byLabel('Second\n1.0'), findsOne);
    semantics.dispose();
  });

  testWidgets('initials and rows', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: AppCard(divided: true, children: [
      const InitialsAvatar('  asha   verma rao '),
      const InitialsAvatar(''),
      AppRow(title: 'Row', onTap: () => taps++),
    ]))));
    expect(find.text('AV'), findsOneWidget);
    await tester.tapAt(tester.getTopLeft(find.byType(AppRow)) + const Offset(2, 2));
    expect(taps, 1);
  });
}
