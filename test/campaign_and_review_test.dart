import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/message_template.dart';
import 'package:beauty_parlour/core/models/reminder_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/features/campaigns/campaigns_screen.dart';
import 'package:beauty_parlour/features/settings/review_link_dialog.dart';
import 'package:beauty_parlour/features/visits/new_visit/review_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

const _link = 'https://g.page/r/example/review';

/// Answers the share sheet with [result] and collects the shared texts.
List<String> _mockShare(WidgetTester tester, {String result = 'com.whatsapp'}) {
  final shared = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
    shared.add((call.arguments as Map)['text'] as String);
    return result;
  });
  return shared;
}

Future<int> _sent(ReminderType type, {String? reason, int daysAgo = 0}) =>
    ReminderDao().insertReminder(Reminder(
        customerId: 1,
        reminderDate: DateTime.now().subtract(Duration(days: daysAgo)).toIso8601String(),
        status: ReminderStatus.opened,
        type: type,
        reason: reason));

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).first);
  await settleApp(tester);
}

/// The review button for Asha, once the settings have loaded.
Widget _reviewButton() => Builder(
      builder: (context) => FutureBuilder(
        future: context.read<SettingsProvider>().loadSettings(),
        builder: (_, loaded) => loaded.connectionState != ConnectionState.done
            ? const SizedBox()
            : const Scaffold(
                body: ReviewButton(
                    customer: Customer(id: 1, name: 'Asha', createdDate: billDate))),
      ),
    );

void main() {
  useTestDatabase();

  test('every message has its own setting, and fills in all it names', () {
    final keys = MessageTemplate.values.map((t) => t.settingKey).toSet();
    expect(keys, hasLength(MessageTemplate.values.length));
    for (final t in MessageTemplate.values) {
      expect(MessageTemplate.fill(t.standardText, {for (final v in t.variables) v: 'x'}),
          isNot(contains('{')),
          reason: t.title);
    }
  });

  testWidgets('a festival message is sent to one customer and marked', (tester) async {
    final shared = _mockShare(tester);
    await tester.runAsync(() async {
      await addParlourData();
      // Last year's Diwali doesn't count, nor does another festival.
      await _sent(ReminderType.campaign, reason: 'Diwali message', daysAgo: 360);
      await _sent(ReminderType.campaign, reason: 'New Year message');
    });
    await openScreen(tester, const CampaignsScreen());
    expect(find.text('Send'), findsNWidgets(2));

    await _tap(tester, 'Send');
    await _tap(tester, 'Share on WhatsApp');
    expect(shared.single, contains('Happy Diwali, Asha!'));
    expect(find.text('Send'), findsOneWidget);
    expect(find.text('Send Again'), findsOneWidget);
    // Bina, still to be sent it, now comes first.
    expect(tester.getTopLeft(find.text('Bina')).dy, lessThan(tester.getTopLeft(find.text('Asha')).dy));
  });

  testWidgets('a message the user backs out of is not marked as sent', (tester) async {
    _mockShare(tester, result: '');
    await tester.runAsync(addParlourData);
    await openScreen(tester, const CampaignsScreen());
    await _tap(tester, 'Send');
    await _tap(tester, 'Share on WhatsApp');
    expect(find.text('Send Again'), findsNothing);
  });

  testWidgets('a customer is asked for a review only once', (tester) async {
    final shared = _mockShare(tester);
    await tester.runAsync(() async {
      await addParlourData();
      await SettingsDao().setSetting('review_link', _link);
    });
    await openScreen(tester, _reviewButton());
    await _tap(tester, 'Ask for a Review');
    await _tap(tester, 'Share on WhatsApp');
    expect(shared.single, contains(_link));
    expect(find.text('Ask for a Review'), findsNothing);

    await openScreen(tester, const SizedBox());
    await openScreen(tester, _reviewButton());
    expect(find.text('Ask for a Review'), findsNothing);
  });

  testWidgets('no review is asked for without a link', (tester) async {
    await tester.runAsync(addParlourData);
    await openScreen(tester, _reviewButton());
    expect(find.text('Ask for a Review'), findsNothing);
  });

  testWidgets('the review link must be a full link', (tester) async {
    await openScreen(tester, Scaffold(body: Builder(
      builder: (context) => TextButton(
          onPressed: () => showReviewLinkDialog(context), child: const Text('Open')),
    )));
    await _tap(tester, 'Open');
    await tester.enterText(find.widgetWithText(TextFormField, 'Link'), 'my parlour');
    await _tap(tester, 'Save');
    expect(find.text('Paste the full link, starting with https://'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Link'), _link);
    await _tap(tester, 'Save');
    expect(await tester.runAsync(() => SettingsDao().getSetting('review_link')), _link);
  });
}
