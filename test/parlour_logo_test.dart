import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/setup_step.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/parlour_icon.dart';
import 'package:beauty_parlour/core/utils/fit_image.dart';
import 'package:beauty_parlour/core/utils/logo_image.dart';
import 'package:beauty_parlour/features/settings/branding_screen.dart';
import 'package:beauty_parlour/features/setup/setup_screen.dart';
import 'package:beauty_parlour/shared/widgets/powered_by.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';

const _black = Color(0xFF000000);
const _white = Color(0xFFFFFFFF);
const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

/// A red left half and a blue right half, on [background] with some room.
Future<ui.Image> _logo(int width, int height,
    {Color? background = _white, Color left = _red, Color right = _blue, double blur = 0}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  if (background != null) canvas.drawColor(background, BlendMode.src);
  final w = width / 1, h = height / 1;
  for (final (color, x) in [(left, w * 0.2), (right, w * 0.5)]) {
    canvas.drawRect(
        Rect.fromLTWH(x, h * 0.2, w * 0.3, h * 0.6),
        Paint()
          ..color = color
          ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null);
  }
  return recorder.endRecording().toImage(width, height);
}

Future<Uint8List> _png(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

Future<Color> _pixel(Uint8List png, double x, double y) async {
  final image = await decodeImage(png, maxSide: 4096);
  final data = (await image.toByteData())!.buffer.asUint8List();
  final i = ((y * image.height).floor() * image.width + (x * image.width).floor()) * 4;
  return Color.fromARGB(data[i + 3], data[i], data[i + 1], data[i + 2]);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final folder = useTestDatabase();
  late List<MethodCall> calls;
  late String state;

  setUp(() {
    calls = [];
    state = 'possible';
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => folder().path);
    messenger.setMockMethodCallHandler(const MethodChannel('beauty_parlour/phone'), (call) async {
      calls.add(call);
      if (call.method == 'addShortcut') state = 'added';
      return call.method == 'shortcutState' ? state : true;
    });
  });

  test('the app says what could make a logo look bad', () async {
    expect(await logoProblems(await _logo(600, 600)), isEmpty);
    expect(await logoProblems(await _logo(600, 600, background: null)), isEmpty);
    expect(await logoProblems(await _logo(600, 600, blur: 25)), {LogoProblem.blurry});
    expect(await logoProblems(await _logo(900, 300, left: _black)), {LogoProblem.wide});
    // White on see-through looks fine in an image viewer, but not on a bill.
    expect(
        await logoProblems(await _logo(600, 600, background: null, left: _white, right: _white)),
        {LogoProblem.faint});
  });

  test('a logo is cut to the part in the frame, which never has needless space', () async {
    final image = await _logo(1000, 1000);
    final right = await cropLogo(image, 4, const Offset(-1, 0));
    expect(await _pixel(right, 0.05, 0.5), _blue);
    expect(await _pixel(right, 0.95, 0.5), _white);
    expect((await decodeImage(right, maxSide: 4096)).width, 250);

    // However far it is dragged, the picture reaches the edge of the frame.
    expect(logoInFrame(const Size(100, 100), 10, 2, const Offset(9, 9)),
        const Rect.fromLTWH(0, 0, 20, 20));
    // A side that is shorter than the frame stays in the middle.
    expect(logoInFrame(const Size(100, 50), 10, 1, const Offset(3, 3)),
        const Rect.fromLTWH(0, 2.5, 10, 5));
  });

  test('the home screen icon goes on with the colour around the logo', () async {
    final dark = await homeIcon(await _png(await _logo(500, 500, background: _black)));
    expect(await _pixel(dark, 0.01, 0.01), _black);
    expect(await _pixel(dark, 0.45, 0.5), _red);
    final clear = await homeIcon(await _png(await _logo(500, 500, background: null)));
    expect(await _pixel(clear, 0.01, 0.01), _white);
    expect((await decodeImage(clear, maxSide: 4096)).width, 432);
  });

  test('the logo outside the app follows the saved one', () async {
    final settings = SettingsProvider();
    await settings.loadSettings();
    final file = File((await ParlourIcon.instance.logoPath())!);
    // Waits for the changes before it, and changes nothing itself.
    Future<void> done() => ParlourIcon.instance.update(settings.brand);

    final logo = await _png(await _logo(100, 100));
    await settings.saveBranding(settings.brand.copyWith(name: 'Glow', logo: () => logo));
    await done();
    expect(await file.readAsBytes(), logo);
    // There is no icon to change until the user adds it.
    expect(calls.map((c) => c.method), everyElement('shortcutState'));

    state = 'added';
    await settings.updateAll(
        parlourName: 'Glow Two', ownerName: '', phone: '', address: '', instagram: '',
        website: '', mapLink: '');
    await done();
    expect(calls.last.method, 'updateShortcut');
    expect(calls.last.arguments['name'], 'Glow Two');
    expect(calls.last.arguments['icon'], isNotNull);

    await settings.saveBranding(settings.brand.copyWith(logo: () => null));
    await done();
    expect(file.existsSync(), isFalse);
    expect(calls.last.arguments['icon'], isNull);

    // A restored backup or a new start brings it back.
    await ImageDao().save(ImageDao.logo, logo);
    await settings.loadSettings();
    await done();
    expect(await file.readAsBytes(), logo);
  });

  Future<SettingsProvider> open(WidgetTester tester, Widget screen, {Uint8List? logo}) async {
    final settings = SettingsProvider();
    await tester.runAsync(() async {
      await settings.loadSettings();
      if (logo != null) await settings.saveBranding(settings.brand.copyWith(logo: () => logo));
    });
    await openScreen(tester,
        ChangeNotifierProvider.value(value: settings, child: MaterialApp(home: screen)));
    await settleApp(tester);
    return settings;
  }

  testWidgets('a chosen picture is fitted, saved and offered for the home screen', (tester) async {
    final picture = (await tester.runAsync(() async => _png(await _logo(800, 400))))!;
    final settings = await open(tester, BrandingScreen(pickImage: () async => picture));
    expect(find.text('Home Screen'), findsNothing);
    await tester.tap(find.text('Add Logo'));
    await settleApp(tester);
    expect(find.text('Fit Your Logo'), findsOneWidget);
    expect(find.textContaining('pixels wide'), findsNothing);

    await tester.drag(find.byType(Slider), const Offset(600, 0));
    await tester.pump();
    expect(find.textContaining('only 200 pixels wide'), findsOneWidget);
    await tester.drag(find.bySemanticsLabel('Your Logo'), const Offset(-150, 0));
    await tester.pump();
    await tester.tap(find.text('Use This Logo'));
    await settleApp(tester);
    await tester.tap(find.text('Save Branding'));
    await settleApp(tester);
    final saved = settings.brand.logo!;
    expect(await tester.runAsync(() => _pixel(saved, 0.5, 0.5)), _blue);

    expect(find.text('Put Your Logo on the Home Screen?'), findsOneWidget);
    await tester.tap(find.text('Add'));
    await settleApp(tester);
    expect(calls.map((c) => c.method), contains('addShortcut'));
  });

  testWidgets('going back from the fitting changes nothing', (tester) async {
    final picture = (await tester.runAsync(() async => _png(await _logo(300, 300))))!;
    await open(tester, BrandingScreen(pickImage: () async => picture));
    await tester.tap(find.text('Add Logo'));
    await settleApp(tester);
    await tester.pageBack();
    await settleApp(tester);
    expect(find.text('Add Logo'), findsOneWidget);
    await tester.tap(find.text('See Examples'));
    await settleApp(tester);
    expect(find.text('What Makes a Good Logo'), findsOneWidget);
  });

  testWidgets('Branding can add the saved logo later, and says when it is there', (tester) async {
    final logo = (await tester.runAsync(() async => _png(await _logo(300, 300))))!;
    await open(tester, const BrandingScreen(), logo: logo);
    await tester.scrollUntilVisible(find.text('Add Saved Logo'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Add Saved Logo'));
    await settleApp(tester);
    expect(find.textContaining('Your logo is on the home screen'), findsOneWidget);
  });

  testWidgets('the set-up offers the icon after the logo, and goes on without it', (tester) async {
    final logo = (await tester.runAsync(() async => _png(await _logo(300, 300))))!;
    await tester.runAsync(() => SettingsDao().setSetting('setup_step', SetupStep.look.name));
    final settings = await open(tester, const SetupScreen(), logo: logo);
    expect(find.byType(PoweredBy), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Skip'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Skip'));
    await settleApp(tester);
    await tester.tap(find.text('Not Now'));
    await settleApp(tester);
    expect(settings.savedSetupStep, SetupStep.payments);
    expect(calls.map((c) => c.method), isNot(contains('addShortcut')));
  });

  test('who made the app is only on its own screens, never on what customers get', () {
    final files = {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart')) f.path: f.readAsStringSync(),
    };
    Set<String> having(String text) =>
        {for (final MapEntry(:key, :value) in files.entries) if (value.contains(text)) key};
    expect(having('Elite Code'), {'lib/shared/widgets/powered_by.dart'});
    expect(having('powered_by.dart'), {
      'lib/features/splash/splash_screen.dart',
      'lib/features/setup/setup_screen.dart',
      'lib/features/security/pin_lock_screen.dart',
      'lib/features/settings/settings_screen.dart',
    });
  });
}
