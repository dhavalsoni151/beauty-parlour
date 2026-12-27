import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import 'design.dart';
import 'load_and_save.dart';

/// Lets the user choose the language of the app.
Future<void> chooseLanguage(BuildContext context) async {
  final chosen = await showAppSheet<AppLanguage>(
    context,
    title: tr('Language'),
    builder: (sheet) => AppCard(divided: true, children: [
      for (final language in AppLanguage.values)
        Semantics(
          selected: language == AppLanguage.current,
          child: ListTile(
            title: Text(language.name),
            trailing: language == AppLanguage.current
                ? Icon(Icons.check_rounded, color: sheet.brandColor)
                : null,
            onTap: () => Navigator.pop(sheet, language),
          ),
        ),
    ]),
  );
  if (chosen == null || !context.mounted) return;
  await trySave(context, () => context.read<SettingsProvider>().setLanguage(chosen));
}
