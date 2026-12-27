import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Who made the app. Only for the app's own screens: the owner decided that
/// bills, and anything else a customer receives, must not have it. A company's
/// name is the same in every language.
class PoweredBy extends StatelessWidget {
  const PoweredBy({super.key});

  @override
  Widget build(BuildContext context) => Text('Powered By Elite Code Technologies',
      textAlign: TextAlign.center, style: context.text.label);
}
