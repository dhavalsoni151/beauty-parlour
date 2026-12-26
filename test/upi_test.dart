import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/utils/upi.dart';
import 'package:beauty_parlour/features/settings/upi_id_dialog.dart';
import 'package:beauty_parlour/features/visits/new_visit_screen.dart';
import 'package:beauty_parlour/shared/widgets/bill_dialogs.dart';
import 'package:beauty_parlour/shared/widgets/upi_payment_code.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';

void main() {
  useTestDatabase();

  test('UPI IDs are checked', () {
    for (final id in ['glow@okhdfcbank', '9876543210@ybl', 'glow.studio-1@axl', 'a_b@upi']) {
      expect(isUpiId(id), isTrue, reason: id);
    }
    for (final id in ['', 'glow', '@ybl', 'glow@', 'a b@ybl', 'g@ybl', 'glow@ybl&am=1', 'a@b@c']) {
      expect(isUpiId(id), isFalse, reason: id);
    }
  });

  test('the link holds the payee, amount and note', () {
    final link = upiLink(
        id: 'glow@ybl', payee: 'Glow & Co', amount: 1250.5, note: 'Bill of 15-Jan-2026');
    expect(link,
        'upi://pay?pa=glow@ybl&pn=Glow%20%26%20Co&am=1250.50&cu=INR&tn=Bill%20of%2015-Jan-2026');
    expect(Uri.parse(link).queryParameters['pn'], 'Glow & Co');
  });

  SettingsProvider settingsOf(WidgetTester tester, Type screen) =>
      tester.element(find.byType(screen)).read<SettingsProvider>();
  Map<String, String> shownCode(WidgetTester tester) =>
      Uri.parse(tester.widget<QrCode>(find.byType(QrCode)).data).queryParameters;

  testWidgets('billing shows a code for the amount still to pay', (tester) async {
    await tester.runAsync(addParlourData);
    await openScreen(tester, const NewVisitScreen());
    await tester.runAsync(() => settingsOf(tester, NewVisitScreen).updateSetting('upi_id', 'glow@ybl'));
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await settleApp(tester);
      await tester.tap(finder);
      await settleApp(tester);
    }

    await tap(find.text('Asha'));
    await tap(find.text('Colour').first);
    await tap(find.text('Proceed to Payment →'));
    expect(find.byType(QrCode), findsNothing, reason: 'the payment is in cash');
    await tap(find.text('UPI'));
    expect(shownCode(tester)['am'], '800.00');
    expect(shownCode(tester)['tn'], startsWith('Bill of '));
    expect(shownCode(tester).values.join(), isNot(contains('Asha')));
    await tester.enterText(find.widgetWithText(TextField, 'Amount Paid'), '300');
    await settleApp(tester);
    expect(shownCode(tester)['am'], '300.00');
    expect(find.textContaining('can\'t see whether the money arrived'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('receiving a payment shows a code, and the ID can be set', (tester) async {
    final visit = (await tester.runAsync(() async => VisitDao().get(await addBill(paid: 500))))!;
    await openScreen(
        tester,
        Builder(
            key: const Key('page'),
            builder: (context) => Column(children: [
                  TextButton(
                      onPressed: () => showReceivePaymentDialog(context, visit),
                      child: const Text('Pay')),
                  TextButton(onPressed: () => showUpiIdDialog(context), child: const Text('Set')),
                ])));
    await tester.tap(find.text('Set'));
    await settleApp(tester);
    await tester.enterText(find.byType(TextFormField), 'glow');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.text('A UPI ID looks like name@bank'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), ' glow@ybl ');
    await tester.tap(find.text('Save'));
    await settleApp(tester);
    expect(find.byType(AlertDialog), findsNothing);

    await tester.tap(find.text('Pay'));
    await settleApp(tester);
    expect(find.byType(QrCode), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<PaymentMethod>));
    await settleApp(tester);
    await tester.tap(find.text('UPI').last);
    await settleApp(tester);
    expect((shownCode(tester)['pa'], shownCode(tester)['am'], shownCode(tester)['tn']),
        ('glow@ybl', '500.00', 'Bill ${visit.id}'));
    await tester.enterText(find.byType(TextFormField), '');
    await settleApp(tester);
    expect(find.byType(QrCode), findsNothing, reason: 'there is no amount');
    await tester.enterText(find.byType(TextFormField), '200');
    await settleApp(tester);
    expect(shownCode(tester)['am'], '200.00');
    expect(tester.takeException(), isNull);
  });
}
