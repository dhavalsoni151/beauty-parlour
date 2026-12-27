import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';

/// The languages of the app. Each but English has a file in
/// `assets/translations/`, with the English text and its translation.
enum AppLanguage {
  english('en', 'English'),
  hindi('hi', 'हिन्दी'),
  gujarati('gu', 'ગુજરાતી');

  const AppLanguage(this.code, this.name);
  final String code;

  /// In the language itself, so that it can be found by whoever reads it.
  final String name;

  static AppLanguage fromCode(String? code) =>
      values.firstWhere((l) => l.code == code, orElse: () => english);

  /// The one in use, except inside [inEnglish].
  static AppLanguage get current => Zone.current[_forceEnglish] == true ? english : _current;

  static AppLanguage get _current => changes.value;

  /// Tells the app to draw everything again.
  static final changes = ValueNotifier(english);
  static Map<String, String> _texts = const {};

  /// Makes this the language of the app.
  Future<void> use() async {
    if (this == _current) return;
    final texts = this == english ? const <String, String>{} : await loadTexts();
    if (this != english) await initializeDateFormatting(code);
    _texts = texts;
    changes.value = this;
  }

  /// Its translations by their English text.
  Future<Map<String, String>> loadTexts() async =>
      (jsonDecode(await rootBundle.loadString('assets/translations/$code.json', cache: false))
              as Map<String, dynamic>)
          .cast();
}

const _forceEnglish = #forceEnglish;

/// Runs [make] with every text in English. For PDF and Excel files: the PDF
/// package can't draw Hindi or Gujarati letters, and accountants read both.
T inEnglish<T>(T Function() make) => runZoned(make, zoneValues: {_forceEnglish: true});

/// [text] in the language of the app, or as it is when it has no translation.
/// Each `{name}` that is in [values] is then filled in.
///
/// [text] must be a literal, or be listed in `test/translations_test.dart`, so
/// that the tests notice a missing translation.
String tr(String text, [Map<String, Object?> values = const {}]) {
  final translated =
      AppLanguage.current == AppLanguage.english ? text : AppLanguage._texts[text] ?? text;
  return values.isEmpty
      ? translated
      : translated.replaceAllMapped(
          _value, (m) => values.containsKey(m[1]) ? '${values[m[1]]}' : m[0]!);
}

final _value = RegExp(r'\{(\w+)\}');
