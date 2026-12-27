import 'dart:ui';

import '../l10n/l10n.dart';

/// Ready-made colours for a parlour. Each is readable as it is, without being
/// darkened.
enum BrandColour {
  pink('Pink', 0xFFC2176F),
  plum('Plum', 0xFF7B2D8E),
  berry('Berry', 0xFFA3214B),
  terracotta('Terracotta', 0xFFA8431F),
  gold('Gold', 0xFF80600B),
  olive('Olive', 0xFF55691E),
  teal('Teal', 0xFF0F6E66),
  navy('Navy', 0xFF2A4B8D);

  const BrandColour(this._label, this.value);
  final String _label;
  String get label => tr(_label);

  /// 0xAARRGGBB.
  final int value;

  /// `C2176F`, as it is stored and shown.
  static String codeOf(Color color) =>
      (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  /// The colour for a code typed with or without `#`, or null.
  static Color? parse(String text) {
    final match = RegExp(r'^#?([0-9A-Fa-f]{6})$').firstMatch(text.trim());
    return match == null ? null : Color(0xFF000000 | int.parse(match[1]!, radix: 16));
  }
}
