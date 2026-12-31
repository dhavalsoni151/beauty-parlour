import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/settings/parlour_details_screen.dart';
import 'package:beauty_parlour/features/settings/settings_screen.dart';
import 'package:beauty_parlour/shared/utils/whatsapp_share.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/new_visit.dart';
import 'support/test_database.dart';

Brand _brand(String footer) => Brand.fromSettings({
  'parlour_name': 'Glow',
  'phone': '98765',
  'instagram': '@glow',
  'website': 'glow.in',
  'message_footer': footer,
});

void main() {
  useTestDatabase();

  test('the chosen details end a message, without repeating any', () {
    expect(_brand('').withFooter('Hi'), 'Hi');
    expect(_brand('website,phone').withFooter('Hi\n'), 'Hi\n\n📞 98765\n🌐 glow.in');
    // The address was chosen but never filled in.
    expect(_brand('address').withFooter('Hi'), 'Hi');
    expect(_brand('phone,instagram').withFooter('Call 98765'), 'Call 98765\n\n📷 @glow');
  });

  test('an Instagram name is taken from what people paste', () {
    for (final text in [
      'glow.studio',
      ' @glow.studio ',
      'https://www.instagram.com/glow.studio/?igsh=abc',
      'instagram.com/glow.studio',
    ]) {
      expect(Brand.instagramName(text), '@glow.studio', reason: text);
    }
    expect(Brand.instagramName('glow studio'), isNull);
    expect(Brand.instagramName('https://facebook.com/glow'), isNull);
    expect(Brand.instagramName(''), isNull);
  });

  testWidgets('details are saved in settings, then end a shared message', (tester) async {
    String? shared;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      shared = (call.arguments as Map)['text'] as String;
      return 'com.whatsapp';
    });
    await openScreen(tester, const SettingsScreen());
    final settingsContext = tester.element(find.byType(SettingsScreen));
    Navigator.push(settingsContext,
        MaterialPageRoute<void>(builder: (_) => const ParlourDetailsScreen())).ignore();
    await settleApp(tester);
    Finder field(String label) => find.widgetWithText(TextFormField, label);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await settleApp(tester);
      await tester.tap(finder);
      await settleApp(tester);
    }

    await tester.enterText(field('Instagram (Optional)'), 'glow studio');
    await tester.enterText(field('Google Profile Link (Optional)'), 'maps');
    await tap(find.text('Save Details'));
    expect(find.textContaining('Enter the name only'), findsOneWidget);
    expect(find.textContaining('Paste the full link'), findsOneWidget);

    await tester.enterText(field('Instagram (Optional)'), 'glow');
    await tester.enterText(field('Google Profile Link (Optional)'), '');
    await tap(find.text('Save Details'));
    await tap(find.text('Message Footer'));
    await tap(find.widgetWithText(CheckboxListTile, 'Instagram'));
    expect(find.text('📷 @glow'), findsOneWidget);
    final website = find.widgetWithText(CheckboxListTile, 'Website');
    expect(tester.widget<CheckboxListTile>(website).onChanged, isNull);
    await tap(find.text('Save'));

    final context = tester.element(find.byType(SettingsScreen));
    expect(context.read<SettingsProvider>().brand.footer, {ContactDetail.instagram});
    WhatsAppShare.previewAndSend(context, title: 'Test', message: 'Hello').ignore();
    await settleApp(tester);
    await tester.tap(find.text('Share on WhatsApp'));
    await settleApp(tester);
    expect(shared, 'Hello\n\n📷 @glow');
  });
}
