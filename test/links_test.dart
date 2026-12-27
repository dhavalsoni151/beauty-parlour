import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every link in the code must match a route in app.dart. A wrong one compiles,
/// and shows an error page only when someone taps it.
void main() {
  test('every link leads to a screen', () {
    final routes = [
      for (final m in RegExp(r"path: '([^']+)'").allMatches(File('lib/app.dart').readAsStringSync()))
        // An id stands for a number, so it never matches a word such as "new".
        RegExp('^${m[1]!.replaceAll(RegExp(r':\w+'), r'\d+')}\$'),
    ];
    final link = RegExp(r"'(/[a-z][^']*)'");
    final opened = RegExp(r'push|\.go\(|_openAndRefresh\(|context\.colors\.');
    final value = RegExp(r'\$\{[^}]*\}|\$\w+');
    final broken = <String>[];
    var checked = 0;
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final line in file.readAsLinesSync()) {
        if (!opened.hasMatch(line)) continue;
        for (final m in link.allMatches(line.replaceAll(value, '1'))) {
          final path = m[1]!.split('?').first;
          checked++;
          if (!routes.any((r) => r.hasMatch(path))) broken.add('${file.path}: ${m[1]}');
        }
      }
    }
    expect(broken, isEmpty);
    expect(checked, greaterThan(40));
  });
}
