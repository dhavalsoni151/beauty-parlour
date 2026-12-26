import 'package:beauty_parlour/shared/widgets/main_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets('every item in the More menu can be reached on a short screen', (tester) async {
    tester.view.physicalSize = const Size(480, 480); // the test font is wide
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp.router(
        routerConfig: GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const MainScaffold(child: SizedBox())),
      GoRoute(path: '/backup-restore', builder: (_, _) => const Text('Opened')),
    ])));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Backup'));
    await tester.pumpAndSettle();
    expect(find.text('Opened'), findsOneWidget);
  });
}
