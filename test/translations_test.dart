import 'dart:convert';
import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/l10n/l10n.dart';
import 'package:beauty_parlour/core/models/app_feature.dart';
import 'package:beauty_parlour/core/models/brand.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/message_template.dart';
import 'package:beauty_parlour/core/models/photo.dart';
import 'package:beauty_parlour/core/models/prepaid.dart';
import 'package:beauty_parlour/core/models/product.dart';
import 'package:beauty_parlour/core/models/recurring_expense.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/services/record_import.dart';
import 'package:beauty_parlour/core/theme/brand_colours.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/features/reports/report_export.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bills.dart';
import 'support/new_visit.dart';
import 'support/test_database.dart';
import 'support/whole_app.dart';

/// Texts that are given to `tr` as a variable.
final _lookedUp = {
  for (final e in AppFeature.values) ...[e.label, e.description],
  for (final e in PhotoKind.values) e.label,
  for (final e in ExpenseRepeat.values) e.label,
  for (final e in BrandColour.values) e.label,
  for (final e in ContactDetail.values) e.label,
  for (final e in PrepaidKind.values) e.label,
  for (final e in PrepaidEntryType.values) e.label,
  for (final e in ProductUnit.values) e.label,
  for (final e in StockChangeType.values) e.label,
  for (final e in ImportKind.values) e.label,
  for (final e in ReportKind.values) e.label,
  for (final e in MessageTemplate.values) ...[e.title, e.standardText],
  ...Customer.skinTypes,
  // Why a customer was contacted, as it is recorded.
  'No visit yet', 'Google review request',
  // The periods of a report, and the tabs of the app.
  'Today', 'Yesterday', 'This Week', 'This Month', 'Last Month', 'This Year', 'Custom',
  'Home', 'Customers', 'Bookings', 'Reports',
};

/// Where `tr` is given a variable. Its texts must be in [_lookedUp].
const _lookups = {
  '_label', '_description', 'recordedAs', '_standardText', 'type', 'label', //
  '_customer!.skinType!', 'r.reason!',
};

final _call = RegExp(r'(?<![\w.])tr\(');

/// The texts in the first argument of each `tr(…)` in [source], and the
/// arguments that have none.
(Set<String>, Set<String>) _textsIn(String source) {
  final texts = <String>{}, others = <String>{};
  for (final call in _call.allMatches(source)) {
    var i = call.end, depth = 0;
    final found = <String>[];
    String? text;
    for (; depth > 0 || !',)'.contains(source[i]); i++) {
      final c = source[i];
      if ('([{'.contains(c)) depth++;
      if (')]}'.contains(c)) depth--;
      if (c == "'" || c == '"') {
        final quote = source.startsWith(c * 3, i) ? c * 3 : c;
        final part = StringBuffer();
        for (i += quote.length; !source.startsWith(quote, i); i++) {
          if (source[i] == r'\') i++;
          part.write(source[i - 1] == r'\' && source[i] == 'n' ? '\n' : source[i]);
        }
        i += quote.length - 1;
        text = '${text ?? ''}$part';
      } else if (c.trim().isNotEmpty && text != null) {
        found.add(text);
        text = null;
      }
    }
    if (text != null) found.add(text);
    found.isEmpty ? others.add(source.substring(call.end, i).trim()) : texts.addAll(found);
  }
  return (texts, others);
}

List<String?> _values(String text) =>
    [for (final m in RegExp(r'\{\w+\}').allMatches(text)) m[0]]..sort();

void main() {
  useTestDatabase();
  tearDown(() => AppLanguage.english.use());

  final texts = {..._lookedUp}, lookups = <String>{};
  for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart') || file.path.endsWith('l10n.dart')) continue;
    final (found, others) = _textsIn(file.readAsStringSync());
    texts.addAll(found);
    lookups.addAll(others);
  }

  test('the texts of the app are found', () {
    final (found, others) = _textsIn(
      r'''tr('One\'s' "\n{a}", {'a': f(')')}) tr(x ? 'Two' : 'Three') str('No') tr(y)'''
      "tr('''It's''')",
    );
    expect(found, {"One's\n{a}", 'Two', 'Three', "It's"});
    expect(others, {'y'});
    expect(texts.length, greaterThan(1500));
    expect(lookups, _lookups, reason: 'list the texts of a new one in _lookedUp');
  });

  for (final language in AppLanguage.values.skip(1)) {
    test('everything is translated to ${language.name}', () async {
      final translations =
          (jsonDecode(File('assets/translations/${language.code}.json').readAsStringSync()) as Map)
              .cast<String, String>();
      expect(texts.difference(translations.keys.toSet()), isEmpty, reason: 'not translated');
      expect(translations.keys.toSet().difference(texts), isEmpty, reason: 'no longer used');
      final other = language == AppLanguage.hindi ? RegExp('[઀-૿]') : RegExp('[ऀ-ॣ०-ॿ]');
      translations.forEach((text, translation) {
        expect(_values(translation), _values(text), reason: text);
        expect(translation.endsWith(' *'), text.endsWith(' *'), reason: text);
        expect('\n'.allMatches(translation).length, '\n'.allMatches(text).length, reason: text);
        expect(translation.trim(), isNotEmpty, reason: text);
        expect(translation, isNot(contains(other)), reason: text);
      });
    });
  }

  test('a text without a translation is shown in English', () async {
    await AppLanguage.hindi.use();
    expect(tr('Save'), 'सेव करें');
    expect(tr('Hello {name}, {other}', {'name': 'Asha'}), 'Hello Asha, {other}');
    expect(inEnglish(() => tr('Save')), 'Save');
    expect(
      await inEnglish(() async {
        await Future<void>.delayed(Duration.zero);
        return tr('Save');
      }),
      'Save',
    );
    expect(AppLanguage.fromCode('xx'), AppLanguage.english);
  });

  test('dates and messages are in the language, and what is stored is not', () async {
    await AppLanguage.gujarati.use();
    expect(AppFormatters.format('MMMM', DateTime(2026, 7)), 'જુલાઈ');
    expect(MessageTemplate.birthday.standardText, contains('જન્મદિવસની શુભેચ્છા'));
    expect(MessageTemplate.birthday.recordedAs, 'Birthday message');
    expect(isoDate(DateTime(2026, 7, 9)), '2026-07-09');
    final preview = await previewImport(
      ImportKind.customers,
      utf8.encode('Customer Name,Mobile,Skin Type\nBina,9000000001,oily'),
    );
    expect(preview.customers.single.skinType, 'Oily');
  });

  testWidgets('the language is changed at once, and kept', (tester) async {
    await tester.runAsync(() => addBill(total: 700));
    final settings = SettingsProvider();
    await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow'));
    await tester.runAsync(settings.loadSettings);
    await openWholeApp(tester, settings);
    expect(find.text('Home'), findsOneWidget);
    await tester.runAsync(() => settings.setLanguage(AppLanguage.hindi));
    await settleApp(tester);
    expect(find.text('Home'), findsNothing);
    expect(find.text('होम'), findsOneWidget);
    expect(await tester.runAsync(() => SettingsDao().getSetting('language')), 'hi');

    await tester.runAsync(AppLanguage.english.use);
    await tester.runAsync(SettingsProvider().loadSettings);
    expect(AppLanguage.current, AppLanguage.hindi);
    await tester.runAsync(AppLanguage.english.use);
    await settleApp(tester);
  });

  test('restoring a backup keeps the language of the phone', () async {
    await SettingsDao().setSetting('language', 'gu');
    await addBill(total: 700);
    final backup = await BackupService().exportAllData();
    await SettingsDao().setSetting('language', 'hi');
    await BackupService().importData(backup);
    expect(await SettingsDao().getSetting('language'), 'hi');
  });
}
