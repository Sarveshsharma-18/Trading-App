import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

/// Semantic colours for financial data.
///
/// The UI never reaches for a raw `Colors.whiteNN`: an opacity that reads as
/// "secondary text" on a near-black background is invisible on a white one.
/// Screens ask for the *role* instead, and each theme supplies a value that
/// actually meets contrast in that brightness.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.up,
    required this.down,
    required this.strong,
    required this.muted,
    required this.subtle,
    required this.faint,
    required this.border,
    required this.flashAlpha,
  });

  /// A gain.
  final Color up;

  /// A loss.
  final Color down;

  /// Primary text.
  final Color strong;

  /// Secondary text: labels next to a value the user is reading.
  final Color muted;

  /// Tertiary text: column headings, hints.
  final Color subtle;

  /// Decoration: drag handles, empty-state icons, disabled fills.
  final Color faint;

  /// Peak opacity of the tick flash behind a price.
  ///
  /// A tint that reads as a gentle pulse on near-black turns muddy over
  /// white, so each palette sets its own strength.
  final double flashAlpha;

  /// Hairline around a raised surface.
  ///
  /// Dark mode gets its depth by making a surface *lighter* than the page. In
  /// light mode the page is already near-white and a card cannot go lighter,
  /// so the edge is what separates the two — without it every card dissolves
  /// into the background.
  final Color border;

  static const AppColors dark = AppColors(
    up: Color(0xFF00C853),
    down: Color(0xFFFF5252),
    strong: Colors.white,
    muted: Color(0xB3FFFFFF),
    subtle: Color(0x8AFFFFFF),
    faint: Color(0x3DFFFFFF),
    border: Color(0x1FFFFFFF),
    flashAlpha: 0.22,
  );

  /// The gain/loss pair is darkened for light mode: the neon green that reads
  /// well on near-black fails contrast on white.
  static const AppColors light = AppColors(
    up: Color(0xFF00873D),
    down: Color(0xFFC62828),
    strong: Color(0xFF0B0D12),
    muted: Color(0xC9000000),
    subtle: Color(0xA6000000),
    faint: Color(0x61000000),
    border: Color(0xFFDFE5EE),
    flashAlpha: 0.13,
  );

  /// Falls back to the palette matching the ambient brightness when the
  /// extension is not registered, so a widget dropped into a plain
  /// `MaterialApp` renders sensibly instead of throwing.
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ?? (theme.brightness == Brightness.dark ? dark : light);
  }

  /// Green for a gain, red for a loss, neutral for flat. Every signed number
  /// in the app goes through this, so a colour never changes meaning between
  /// screens.
  Color forSign(int sign) => switch (sign) {
    > 0 => up,
    < 0 => down,
    _ => muted,
  };

  /// Readable text on top of a [up]/[down] filled button.
  Color onFill(Color fill) =>
      ThemeData.estimateBrightnessForColor(fill) == Brightness.dark ? Colors.white : Colors.black;

  @override
  AppColors copyWith({
    Color? up,
    Color? down,
    Color? strong,
    Color? muted,
    Color? subtle,
    Color? faint,
    Color? border,
    double? flashAlpha,
  }) => AppColors(
    up: up ?? this.up,
    down: down ?? this.down,
    strong: strong ?? this.strong,
    muted: muted ?? this.muted,
    subtle: subtle ?? this.subtle,
    faint: faint ?? this.faint,
    border: border ?? this.border,
    flashAlpha: flashAlpha ?? this.flashAlpha,
  );

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      up: Color.lerp(up, other.up, t)!,
      down: Color.lerp(down, other.down, t)!,
      strong: Color.lerp(strong, other.strong, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      subtle: Color.lerp(subtle, other.subtle, t)!,
      faint: Color.lerp(faint, other.faint, t)!,
      border: Color.lerp(border, other.border, t)!,
      flashAlpha: lerpDouble(flashAlpha, other.flashAlpha, t)!,
    );
  }
}

/// Themes and text styles for dense financial data.
class AppTheme {
  const AppTheme._();

  static const Color accent = Color(0xFF4C8DFF);
  static const Color _accentLight = Color(0xFF1B62D6);

  static ThemeData dark() => _build(
    brightness: Brightness.dark,
    colors: AppColors.dark,
    accentColor: accent,
    surface: const Color(0xFF14161C),
    background: const Color(0xFF0C0E13),
    divider: const Color(0x14FFFFFF),
  );

  static ThemeData light() => _build(
    brightness: Brightness.light,
    colors: AppColors.light,
    accentColor: _accentLight,
    surface: Colors.white,
    // Deeper than the old near-white so that a white card reads as raised
    // rather than as a slightly different shade of the same page.
    background: const Color(0xFFEFF2F7),
    divider: const Color(0xFFE7ECF3),
  );

  static ThemeData _build({
    required Brightness brightness,
    required AppColors colors,
    required Color accentColor,
    required Color surface,
    required Color background,
    required Color divider,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: accentColor,
        brightness: brightness,
      ).copyWith(primary: accentColor, surface: surface, onSurface: colors.strong),
      scaffoldBackgroundColor: background,
    );
    return base.copyWith(
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: colors.strong,
        elevation: 0,
        centerTitle: false,
      ),
      dividerTheme: DividerThemeData(color: divider, space: 1, thickness: 1),
      cardTheme: base.cardTheme.copyWith(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.border),
        ),
      ),
      // The whole type ramp is nudged up: the default Material sizes are set
      // for prose, and this app is read at a glance while numbers move.
      textTheme: _grownBy(base.textTheme.apply(fontFamily: 'Roboto'), 2),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: accentColor.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 13)),
      ),
    );
  }

  /// Returns [theme] with every sized style grown by [delta].
  ///
  /// `TextTheme.apply(fontSizeDelta:)` cannot be used here: it asserts when
  /// any style in the ramp has a null `fontSize`, which the Material defaults
  /// do.
  static TextTheme _grownBy(TextTheme theme, double delta) {
    TextStyle? grow(TextStyle? style) => style == null || style.fontSize == null
        ? style
        : style.copyWith(fontSize: style.fontSize! + delta);
    return TextTheme(
      displayLarge: grow(theme.displayLarge),
      displayMedium: grow(theme.displayMedium),
      displaySmall: grow(theme.displaySmall),
      headlineLarge: grow(theme.headlineLarge),
      headlineMedium: grow(theme.headlineMedium),
      headlineSmall: grow(theme.headlineSmall),
      titleLarge: grow(theme.titleLarge),
      titleMedium: grow(theme.titleMedium),
      titleSmall: grow(theme.titleSmall),
      bodyLarge: grow(theme.bodyLarge),
      bodyMedium: grow(theme.bodyMedium),
      bodySmall: grow(theme.bodySmall),
      labelLarge: grow(theme.labelLarge),
      labelMedium: grow(theme.labelMedium),
      labelSmall: grow(theme.labelSmall),
    );
  }

  /// Monospaced digits.
  ///
  /// Prices change several times a second; with proportional figures every
  /// tick would shift the column by a pixel or two and the whole table would
  /// shimmer. Tabular figures pin the digits to a fixed width.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];
}

/// A number that updates live. Always tabular, so it cannot jitter.
class TickerText extends StatelessWidget {
  const TickerText(
    this.text, {
    super.key,
    this.color,
    this.fontSize = 16,
    this.fontWeight = FontWeight.w500,
  });

  final String text;
  final Color? color;
  final double fontSize;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      color: color ?? AppColors.of(context).strong,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontFeatures: AppTheme.tabular,
      height: 1.2,
    ),
  );
}
