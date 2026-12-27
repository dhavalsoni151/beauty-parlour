import 'package:beauty_parlour/core/database/migration_mapping.dart';
import 'package:beauty_parlour/core/l10n/l10n.dart';
import 'package:beauty_parlour/shared/widgets/restored_records.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _open(WidgetTester tester, MigrationReport report) async {
  await tester.pumpWidget(MaterialApp(
      home: Builder(
          builder: (context) => TextButton(
              onPressed: () => showRestoredRecords(context, 'Restored', report),
              child: const Text('Open')))));
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => AppLanguage.english.use());

  testWidgets('a restore lists what came back, and nothing that is empty', (tester) async {
    await tester.runAsync(AppLanguage.hindi.use);
    await _open(
        tester,
        MigrationReport()
          ..customers = 2
          ..visits = 3
          ..sourceVisitsTotal = 2000
          ..migratedVisitsTotal = 2000);
    expect(find.text('ग्राहक'), findsOneWidget);
    expect(find.text('₹2,000'), findsOneWidget);
    expect(find.text('पेमेंट'), findsNothing);
    expect(find.textContaining('बैकअप'), findsNothing);
  });

  testWidgets('it warns when the totals changed', (tester) async {
    await _open(
        tester,
        MigrationReport()
          ..sourceVisitsTotal = 2000
          ..migratedVisitsTotal = 1500
          ..addFlag('Category "Tattoo" was kept as it is.'));
    expect(find.textContaining('not the same as before'), findsOneWidget);
    expect(find.text('Billed before'), findsOneWidget);
    expect(find.text('₹2,000'), findsOneWidget);
    expect(find.text('₹1,500'), findsOneWidget);
    expect(find.textContaining('Tattoo'), findsOneWidget);
  });
}
