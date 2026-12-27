import 'package:material_ui/material_ui.dart';

class AppPalette extends ThemeExtension<AppPalette> {
  final Color canvas;
  final Color sidebar;
  final Color surface;
  final Color surfaceSubtle;
  final Color borderSubtle;
  final Color borderStrong;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkTertiary;
  final Color accent;
  final Color accentSoft;
  final Color onAccent;
  final Color high;
  final Color highSoft;
  final Color medium;
  final Color mediumSoft;
  final Color low;
  final Color lowSoft;
  final Color star;
  final Color danger;
  final Color freeze;
  final Color heat0;
  final Color heat1;
  final Color heat2;
  final Color heat3;
  final Color heat4;

  const AppPalette({
    required this.canvas,
    required this.sidebar,
    required this.surface,
    required this.surfaceSubtle,
    required this.borderSubtle,
    required this.borderStrong,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkTertiary,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.high,
    required this.highSoft,
    required this.medium,
    required this.mediumSoft,
    required this.low,
    required this.lowSoft,
    required this.star,
    required this.danger,
    required this.freeze,
    required this.heat0,
    required this.heat1,
    required this.heat2,
    required this.heat3,
    required this.heat4,
  });

  static const light = AppPalette(
    canvas: Color(0xFFF5F2EC),
    sidebar: Color(0xFFEFECE5),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFFAF8F4),
    borderSubtle: Color(0xFFE5E0D7),
    borderStrong: Color(0xFFD4CEC3),
    inkPrimary: Color(0xFF1C1B19),
    inkSecondary: Color(0xFF5F5A52),
    inkTertiary: Color(0xFF8A847A),
    accent: Color(0xFFC84B31),
    accentSoft: Color(0x1CC84B31),
    onAccent: Color(0xFFFFFDF9),
    high: Color(0xFFC84B31),
    highSoft: Color(0x1CC84B31),
    medium: Color(0xFFB7791F),
    mediumSoft: Color(0x1FB7791F),
    low: Color(0xFF3A7D5C),
    lowSoft: Color(0x1C3A7D5C),
    star: Color(0xFFC48A1A),
    danger: Color(0xFFB43728),
    freeze: Color(0xFF3B6E8C),
    heat0: Color(0xFFEBE6DD),
    heat1: Color(0xFFCDE0D5),
    heat2: Color(0xFF91C2A6),
    heat3: Color(0xFF519972),
    heat4: Color(0xFF2B6748),
  );

  static const dark = AppPalette(
    canvas: Color(0xFF161513),
    sidebar: Color(0xFF1B1A17),
    surface: Color(0xFF22201D),
    surfaceSubtle: Color(0xFF1E1C19),
    borderSubtle: Color(0xFF2F2C27),
    borderStrong: Color(0xFF3E3A33),
    inkPrimary: Color(0xFFF2EEE7),
    inkSecondary: Color(0xFFABA499),
    inkTertiary: Color(0xFF7A746A),
    accent: Color(0xFFE06D53),
    accentSoft: Color(0x28E06D53),
    onAccent: Color(0xFF181715),
    high: Color(0xFFE06D53),
    highSoft: Color(0x26E06D53),
    medium: Color(0xFFDFAD4B),
    mediumSoft: Color(0x26DFAD4B),
    low: Color(0xFF64B48B),
    lowSoft: Color(0x2664B48B),
    star: Color(0xFFE6B44C),
    danger: Color(0xFFEC7464),
    freeze: Color(0xFF6CA5C5),
    heat0: Color(0xFF2B2824),
    heat1: Color(0xFF264234),
    heat2: Color(0xFF2F6349),
    heat3: Color(0xFF428B66),
    heat4: Color(0xFF64B48B),
  );

  static const sage = AppPalette(
    canvas: Color(0xFFEFF3EE),
    sidebar: Color(0xFFE5ECE4),
    surface: Color(0xFFFBFCFA),
    surfaceSubtle: Color(0xFFF5F8F4),
    borderSubtle: Color(0xFFD5E0D3),
    borderStrong: Color(0xFFBFCEBC),
    inkPrimary: Color(0xFF18241C),
    inkSecondary: Color(0xFF4D6053),
    inkTertiary: Color(0xFF74887A),
    accent: Color(0xFF2E6F4E),
    accentSoft: Color(0x1C2E6F4E),
    onAccent: Color(0xFFFAFCF9),
    high: Color(0xFFC04E35),
    highSoft: Color(0x1CC04E35),
    medium: Color(0xFFA9741A),
    mediumSoft: Color(0x1FA9741A),
    low: Color(0xFF2E6F4E),
    lowSoft: Color(0x1C2E6F4E),
    star: Color(0xFFB98417),
    danger: Color(0xFFB43728),
    freeze: Color(0xFF2E6A85),
    heat0: Color(0xFFE2E9E0),
    heat1: Color(0xFFC1DBCB),
    heat2: Color(0xFF83B99B),
    heat3: Color(0xFF448B66),
    heat4: Color(0xFF215B3E),
  );

  @override
  AppPalette copyWith({Color? accent}) => this;

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSubtle: Color.lerp(surfaceSubtle, other.surfaceSubtle, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkTertiary: Color.lerp(inkTertiary, other.inkTertiary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      high: Color.lerp(high, other.high, t)!,
      highSoft: Color.lerp(highSoft, other.highSoft, t)!,
      medium: Color.lerp(medium, other.medium, t)!,
      mediumSoft: Color.lerp(mediumSoft, other.mediumSoft, t)!,
      low: Color.lerp(low, other.low, t)!,
      lowSoft: Color.lerp(lowSoft, other.lowSoft, t)!,
      star: Color.lerp(star, other.star, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      freeze: Color.lerp(freeze, other.freeze, t)!,
      heat0: Color.lerp(heat0, other.heat0, t)!,
      heat1: Color.lerp(heat1, other.heat1, t)!,
      heat2: Color.lerp(heat2, other.heat2, t)!,
      heat3: Color.lerp(heat3, other.heat3, t)!,
      heat4: Color.lerp(heat4, other.heat4, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.light;
}

class AppTheme {
  static ThemeData build(String themeKey) {
    final bool isDark = themeKey == 'dark';
    final AppPalette p = switch (themeKey) {
      'dark' => AppPalette.dark,
      'sage' => AppPalette.sage,
      _ => AppPalette.light,
    };

    final colorScheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.low,
      onSecondary: p.onAccent,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.inkPrimary,
      outline: p.borderSubtle,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.canvas,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.borderSubtle),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF2D2A26) : p.inkPrimary,
        contentTextStyle: const TextStyle(color: Color(0xFFFDFBF7)),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accentSoft,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? p.accent : p.inkSecondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: active ? p.accent : p.inkSecondary,
          );
        }),
      ),
    );
  }
}

Color parseHexColor(String hex, [Color fallback = const Color(0xFFC84B31)]) {
  final cleaned = hex.replaceAll('#', '');
  if (cleaned.length == 6) {
    final val = int.tryParse('FF$cleaned', radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}
