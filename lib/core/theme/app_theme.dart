import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The app's colours. See docs/DESIGN.md.
///
/// The brand colour isn't here because each parlour has its own: use
/// `context.brandColor`. Red, amber and green only mean a problem, a warning and a
/// completed payment, and always come with words or an icon.
class AppColors {
  static const Color success = Color(0xFF1E6B34);
  static const Color successLight = Color(0xFFE8F3EB);
  static const Color warning = Color(0xFF8A4B00);
  static const Color warningLight = Color(0xFFFDF1E1);
  static const Color error = Color(0xFFB3261E);
  static const Color errorLight = Color(0xFFFCEEED);

  static const Color background = Color(0xFFFAF9FB);
  static const Color surface = Colors.white;

  /// Behind text fields, search boxes and initials.
  static const Color fill = Color(0xFFF2F0F4);
  static const Color divider = Color(0xFFE7E4EA);
  static const Color textPrimary = Color(0xFF1D1B20);
  static const Color textSecondary = Color(0xFF5F5B66);
}

/// A parlour's colour, made easy to read. It is only for the main action, the
/// current selection and text links.
class BrandPalette {
  /// Dark enough for white text on it, and for text on [tint] and on white.
  final Color color;

  /// A pale version, behind the current selection.
  final Color tint;

  /// Whether the chosen colour had to be darkened.
  final bool isAdjusted;

  const BrandPalette._(this.color, this.tint, this.isAdjusted);

  static const minContrast = 4.5;

  factory BrandPalette.of(Color chosen) {
    var color = chosen;
    Color tint() => Color.alphaBlend(color.withValues(alpha: 0.09), Colors.white);
    while (contrast(color, tint()) < minContrast || contrast(color, AppColors.fill) < minContrast) {
      color = Color.lerp(color, Colors.black, 0.04)!;
    }
    return BrandPalette._(color, tint(), color != chosen);
  }

  static double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }
}

extension BrandColors on BuildContext {
  /// The parlour's colour. See [BrandPalette].
  Color get brandColor => Theme.of(this).colorScheme.primary;
  Color get brandTint => Theme.of(this).colorScheme.primaryContainer;
}

/// Every text style. Nothing in the app is smaller than 12.
class AppText {
  /// Named, so that buttons and chips use it on every phone too.
  static const font = 'Roboto';

  /// The one figure a screen is about.
  static const amount = TextStyle(
      fontFamily: font, fontSize: 32, fontWeight: FontWeight.w700, height: 1.2, color: AppColors.textPrimary);
  static const title = TextStyle(
      fontFamily: font, fontSize: 20, fontWeight: FontWeight.w700, height: 1.3, color: AppColors.textPrimary);
  static const heading = TextStyle(
      fontFamily: font, fontSize: 16, fontWeight: FontWeight.w700, height: 1.35, color: AppColors.textPrimary);

  /// The main text of a row.
  static const row = TextStyle(
      fontFamily: font, fontSize: 15, fontWeight: FontWeight.w500, height: 1.35, color: AppColors.textPrimary);
  static const body = TextStyle(
      fontFamily: font, fontSize: 14, height: 1.4, color: AppColors.textSecondary);
  static const label = TextStyle(
      fontFamily: font, fontSize: 12, height: 1.35, color: AppColors.textSecondary);
  static const labelStrong = TextStyle(
      fontFamily: font, fontSize: 12, fontWeight: FontWeight.w600, height: 1.35, color: AppColors.textSecondary);
}

/// Corner sizes.
class AppRadius {
  /// Chips, badges and other small parts.
  static const double small = 8;

  /// Cards, buttons and fields.
  static const double medium = 12;

  /// Sheets and dialogs.
  static const double large = 20;
}

/// Spacing. Use only these.
class AppSpace {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
}

class AppTheme {
  /// Android's own bars, light like the app.
  static const systemBars = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: AppColors.surface,
    systemNavigationBarIconBrightness: Brightness.dark,
  );

  /// The theme for a parlour's [brand] colour.
  static ThemeData light(Color brand) {
    final BrandPalette(color: primary, :tint) = BrandPalette.of(brand);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.medium));
    const buttonText = TextStyle(fontFamily: AppText.font, fontSize: 15, fontWeight: FontWeight.w600);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        borderSide: BorderSide(color: color, width: width));
    Color selected(Set<WidgetState> states, Color on, Color off) =>
        states.contains(WidgetState.selected) ? on : off;

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        onPrimary: Colors.white,
        primaryContainer: tint,
        onPrimaryContainer: primary,
        secondary: primary,
        onSecondary: Colors.white,
        secondaryContainer: tint,
        onSecondaryContainer: primary,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        surfaceTint: Colors.transparent,
        outline: AppColors.textSecondary,
        outlineVariant: AppColors.divider,
        error: AppColors.error,
      ),
      fontFamily: AppText.font,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: systemBars,
        centerTitle: false,
        titleTextStyle: AppText.title,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        shape: shape.copyWith(side: const BorderSide(color: AppColors.divider)),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.divider,
          disabledForegroundColor: AppColors.textSecondary,
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: buttonPadding,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.divider),
          minimumSize: const Size(48, 48),
          padding: buttonPadding,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primary,
          minimumSize: const Size(48, 48),
          shape: shape,
          textStyle: const TextStyle(
              fontFamily: AppText.font, fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(shape),
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.divider)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => selected(s, tint, AppColors.surface)),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => selected(s, primary, AppColors.textPrimary)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: border(AppColors.divider),
        enabledBorder: border(AppColors.divider),
        focusedBorder: border(primary, 2),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: AppText.body,
        labelStyle: AppText.body,
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
            (s) => selected(s, tint, AppColors.surface)),
        labelStyle: TextStyle(
          fontFamily: AppText.font,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
              (s) => selected(s, primary, AppColors.textPrimary)),
        ),
        side: WidgetStateBorderSide.resolveWith(
            (s) => BorderSide(color: selected(s, primary, AppColors.divider))),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.small)),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => selected(s, primary, AppColors.textSecondary)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: primary,
        dividerColor: AppColors.divider,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: AppText.body.copyWith(color: Colors.white),
        shape: shape,
        behavior: SnackBarBehavior.floating,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: Colors.white,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: shape,
        extendedTextStyle: buttonText,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        dragHandleColor: AppColors.divider,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.large))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.large)),
        titleTextStyle: AppText.title,
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: AppText.row,
        subtitleTextStyle: AppText.label,
        iconColor: AppColors.textSecondary,
      ),
    );
  }
}
