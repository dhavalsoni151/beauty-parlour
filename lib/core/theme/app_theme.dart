import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The app's colours, one set for light and one for dark. Screens use
/// `context.colors`. See docs/DESIGN.md.
///
/// The brand colour isn't here because each parlour has its own: use
/// `context.brandColor`. Red, amber and green only mean a problem, a warning and a
/// completed payment, and always come with words or an icon.
class AppColors {
  final Color success;
  final Color successTint;
  final Color warning;
  final Color warningTint;
  final Color error;
  final Color errorTint;

  final Color background;
  final Color surface;

  /// Behind text fields, search boxes and initials.
  final Color fill;
  final Color divider;
  final Color textPrimary;
  final Color textSecondary;

  const AppColors._({
    required this.success,
    required this.successTint,
    required this.warning,
    required this.warningTint,
    required this.error,
    required this.errorTint,
    required this.background,
    required this.surface,
    required this.fill,
    required this.divider,
    required this.textPrimary,
    required this.textSecondary,
  });

  static const light = AppColors._(
    success: Color(0xFF1E6B34),
    successTint: Color(0xFFE8F3EB),
    warning: Color(0xFF8A4B00),
    warningTint: Color(0xFFFDF1E1),
    error: Color(0xFFB3261E),
    errorTint: Color(0xFFFCEEED),
    background: Color(0xFFFAF9FB),
    surface: Colors.white,
    fill: Color(0xFFF2F0F4),
    divider: Color(0xFFE7E4EA),
    textPrimary: Color(0xFF1D1B20),
    textSecondary: Color(0xFF5F5B66),
  );

  static const dark = AppColors._(
    success: Color(0xFF7BC792),
    successTint: Color(0xFF1B3323),
    warning: Color(0xFFF0B264),
    warningTint: Color(0xFF3A2A12),
    error: Color(0xFFF2938C),
    errorTint: Color(0xFF42201E),
    background: Color(0xFF131216),
    surface: Color(0xFF1D1B21),
    fill: Color(0xFF2A2830),
    divider: Color(0xFF3A3741),
    textPrimary: Color(0xFFECE9F0),
    textSecondary: Color(0xFFB5B0BD),
  );

  static AppColors of(Brightness brightness) => brightness == Brightness.dark ? dark : light;
}

/// A parlour's colour, made easy to read. It is only for the main action, the
/// current selection and text links.
class BrandPalette {
  /// Easy to read as text on [tint] and on every background.
  final Color color;

  /// For text and icons on [color].
  final Color onColor;

  /// A faint version, behind the current selection.
  final Color tint;

  /// Whether the chosen colour had to be made darker, or lighter on dark.
  final bool isAdjusted;

  const BrandPalette._(this.color, this.onColor, this.tint, this.isAdjusted);

  static const minContrast = 4.5;

  factory BrandPalette.of(Color chosen, [Brightness brightness = Brightness.light]) {
    final isDark = brightness == Brightness.dark;
    final colors = AppColors.of(brightness);
    var color = chosen;
    Color tint() =>
        Color.alphaBlend(color.withValues(alpha: isDark ? 0.16 : 0.09), colors.surface);
    while (contrast(color, tint()) < minContrast || contrast(color, colors.fill) < minContrast) {
      color = Color.lerp(color, isDark ? Colors.white : Colors.black, 0.04)!;
    }
    return BrandPalette._(color, isDark ? colors.background : Colors.white, tint(), color != chosen);
  }

  static double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }
}

extension AppStyle on BuildContext {
  AppColors get colors => AppColors.of(Theme.of(this).brightness);
  AppText get text => AppText.of(Theme.of(this).brightness);

  /// The parlour's colour. See [BrandPalette].
  Color get brandColor => Theme.of(this).colorScheme.primary;
  Color get onBrandColor => Theme.of(this).colorScheme.onPrimary;
  Color get brandTint => Theme.of(this).colorScheme.primaryContainer;
}

/// Every text style. Screens use `context.text`. Nothing in the app is smaller
/// than 12.
class AppText {
  /// Named, so that buttons and chips use it on every phone too.
  static const font = 'Roboto';

  /// The one figure a screen is about.
  final TextStyle amount;
  final TextStyle title;
  final TextStyle heading;

  /// The main text of a row.
  final TextStyle row;
  final TextStyle body;
  final TextStyle label;
  final TextStyle labelStrong;

  AppText._(AppColors colors)
      : amount = _style(32, 1.2, colors.textPrimary, FontWeight.w700),
        title = _style(20, 1.3, colors.textPrimary, FontWeight.w700),
        heading = _style(16, 1.35, colors.textPrimary, FontWeight.w700),
        row = _style(15, 1.35, colors.textPrimary, FontWeight.w500),
        body = _style(14, 1.4, colors.textSecondary),
        label = _style(12, 1.35, colors.textSecondary),
        labelStrong = _style(12, 1.35, colors.textSecondary, FontWeight.w600);

  static TextStyle _style(double size, double height, Color color, [FontWeight? weight]) =>
      TextStyle(fontFamily: font, fontSize: size, height: height, color: color, fontWeight: weight);

  static final light = AppText._(AppColors.light);
  static final dark = AppText._(AppColors.dark);

  static AppText of(Brightness brightness) => brightness == Brightness.dark ? dark : light;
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
  /// Android's own bars, light or dark like the app.
  static SystemUiOverlayStyle systemBars(Brightness brightness) {
    final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      statusBarBrightness: brightness,
      systemNavigationBarColor: AppColors.of(brightness).surface,
      systemNavigationBarIconBrightness: icons,
    );
  }

  /// The theme for a parlour's [brand] colour.
  static ThemeData of(Color brand, [Brightness brightness = Brightness.light]) {
    final colors = AppColors.of(brightness);
    final text = AppText.of(brightness);
    final BrandPalette(color: primary, onColor: onPrimary, :tint) =
        BrandPalette.of(brand, brightness);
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
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: brightness,
        primary: primary,
        onPrimary: onPrimary,
        primaryContainer: tint,
        onPrimaryContainer: primary,
        secondary: primary,
        onSecondary: onPrimary,
        secondaryContainer: tint,
        onSecondaryContainer: primary,
        surface: colors.surface,
        onSurface: colors.textPrimary,
        onSurfaceVariant: colors.textSecondary,
        surfaceTint: Colors.transparent,
        outline: colors.textSecondary,
        outlineVariant: colors.divider,
        error: colors.error,
        onError: brightness == Brightness.dark ? colors.background : Colors.white,
      ),
      fontFamily: AppText.font,
      scaffoldBackgroundColor: colors.background,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: systemBars(brightness),
        centerTitle: false,
        titleTextStyle: text.title,
        iconTheme: IconThemeData(color: colors.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        shape: shape.copyWith(side: BorderSide(color: colors.divider)),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          disabledBackgroundColor: colors.divider,
          disabledForegroundColor: colors.textSecondary,
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: buttonPadding,
          shape: shape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.surface,
          foregroundColor: colors.textPrimary,
          side: BorderSide(color: colors.divider),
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
          side: WidgetStatePropertyAll(BorderSide(color: colors.divider)),
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => selected(s, tint, colors.surface)),
          foregroundColor: WidgetStateProperty.resolveWith(
              (s) => selected(s, primary, colors.textPrimary)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        border: border(colors.divider),
        enabledBorder: border(colors.divider),
        focusedBorder: border(primary, 2),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: text.body,
        labelStyle: text.body,
        prefixIconColor: colors.textSecondary,
        suffixIconColor: colors.textSecondary,
      ),
      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith(
            (s) => selected(s, tint, colors.surface)),
        labelStyle: TextStyle(
          fontFamily: AppText.font,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: WidgetStateColor.resolveWith(
              (s) => selected(s, primary, colors.textPrimary)),
        ),
        side: WidgetStateBorderSide.resolveWith(
            (s) => BorderSide(color: selected(s, primary, colors.divider))),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.small)),
      ),
      switchTheme: SwitchThemeData(
        trackOutlineColor: WidgetStateProperty.resolveWith(
            (s) => selected(s, primary, colors.textSecondary)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: primary,
        dividerColor: colors.divider,
      ),
      dividerTheme: DividerThemeData(color: colors.divider, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.textPrimary,
        contentTextStyle: text.body.copyWith(color: colors.surface),
        actionTextColor: colors.surface,
        shape: shape,
        behavior: SnackBarBehavior.floating,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: shape,
        extendedTextStyle: buttonText,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        dragHandleColor: colors.divider,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.large))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.large)),
        titleTextStyle: text.title,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: text.row,
        subtitleTextStyle: text.label,
        iconColor: colors.textSecondary,
      ),
    );
  }
}
