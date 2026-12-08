import 'package:flutter/material.dart';

/// KASIRIN "Kuning Coklat" palette.
/// Light: warm cream background + coffee brown + golden yellow accents.
/// Dark: deep coffee background keeping the same brown/yellow identity.
class KP {
  final Color bg;
  final Color bgAlt;
  final Color card;
  final Color cardYellow;
  final Color primary;
  final Color primaryDeep;
  final Color accent;
  final Color accentDeep;
  final Color text;
  final Color subtext;
  final Color border;
  final Color success;
  final Color danger;
  final Color info;
  final Color shadow;

  const KP({
    required this.bg,
    required this.bgAlt,
    required this.card,
    required this.cardYellow,
    required this.primary,
    required this.primaryDeep,
    required this.accent,
    required this.accentDeep,
    required this.text,
    required this.subtext,
    required this.border,
    required this.success,
    required this.danger,
    required this.info,
    required this.shadow,
  });

  static const KP light = KP(
    bg: Color(0xFFFFFDF7),
    bgAlt: Color(0xFFFAFAFA),
    card: Color(0xFFFFFFFF),
    cardYellow: Color(0xFFFFF8E1),
    primary: Color(0xFF5D4037),
    primaryDeep: Color(0xFF4E342E),
    accent: Color(0xFFFBC02D),
    accentDeep: Color(0xFFF9A825),
    text: Color(0xFF3E2723),
    subtext: Color(0xFF8D6E63),
    border: Color(0xFFE8DDC8),
    success: Color(0xFF2E7D32),
    danger: Color(0xFFC62828),
    info: Color(0xFF0277BD),
    shadow: Color(0x335D4037),
  );

  static const KP dark = KP(
    bg: Color(0xFF17100D),
    bgAlt: Color(0xFF1E1612),
    card: Color(0xFF2A1F18),
    cardYellow: Color(0xFF3A2C1F),
    primary: Color(0xFFFBC02D),
    primaryDeep: Color(0xFFF9A825),
    accent: Color(0xFFFBC02D),
    accentDeep: Color(0xFFF9A825),
    text: Color(0xFFF5EFE6),
    subtext: Color(0xFFBCAAA4),
    border: Color(0xFF45342A),
    success: Color(0xFF81C784),
    danger: Color(0xFFEF9A9A),
    info: Color(0xFF81D4FA),
    shadow: Color(0x66000000),
  );

  static KP of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? KP.dark : KP.light;
}

class AppTheme {
  static ThemeData light() => _build(Brightness.light, KP.light);
  static ThemeData dark() => _build(Brightness.dark, KP.dark);

  static ThemeData _build(Brightness brightness, KP c) {
    final ColorScheme scheme = ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: brightness == Brightness.light ? Colors.white : const Color(0xFF3E2723),
      primaryContainer: brightness == Brightness.light
          ? const Color(0xFFD7CCC8)
          : const Color(0xFF4E342E),
      onPrimaryContainer:
          brightness == Brightness.light ? const Color(0xFF3E2723) : const Color(0xFFFFF8E1),
      secondary: c.accentDeep,
      onSecondary: const Color(0xFF3E2723),
      secondaryContainer: c.cardYellow,
      onSecondaryContainer: const Color(0xFF4E342E),
      tertiary: c.accent,
      onTertiary: const Color(0xFF3E2723),
      error: c.danger,
      onError: Colors.white,
      surface: c.card,
      onSurface: c.text,
      surfaceContainerHighest: c.cardYellow,
      onSurfaceVariant: c.subtext,
      outline: c.border,
      outlineVariant: c.border,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.bg,
      appBarTheme: AppBarTheme(
        backgroundColor: brightness == Brightness.light ? c.primary : c.card,
        foregroundColor: brightness == Brightness.light ? Colors.white : c.text,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: brightness == Brightness.light ? Colors.white : c.text,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(
          color: brightness == Brightness.light ? Colors.white : c.text,
        ),
      ),
      cardTheme: CardTheme(
        color: c.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.border, width: 1),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: c.bg, width: 300),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.card,
        indicatorColor: c.cardYellow,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected) ? c.primaryDeep : c.subtext,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: states.contains(WidgetState.selected) ? c.primaryDeep : c.subtext,
            )),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.card,
        indicatorColor: c.cardYellow,
        selectedIconTheme: IconThemeData(color: c.primaryDeep),
        selectedLabelTextStyle: TextStyle(color: c.primaryDeep, fontWeight: FontWeight.w700),
        unselectedIconTheme: IconThemeData(color: c.subtext),
        unselectedLabelTextStyle: TextStyle(color: c.subtext),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.accent,
          foregroundColor: const Color(0xFF3E2723),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor:
              brightness == Brightness.light ? Colors.white : const Color(0xFF3E2723),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.primary,
          side: BorderSide(color: c.border, width: 1.2),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.primaryDeep,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brightness == Brightness.light ? c.card : c.bgAlt,
        hintStyle: TextStyle(color: c.subtext, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.accentDeep, width: 1.6),
        ),
        prefixIconColor: c.subtext,
        suffixIconColor: c.subtext,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.cardYellow,
        labelStyle: TextStyle(color: c.primaryDeep, fontSize: 12, fontWeight: FontWeight.w600),
        side: BorderSide(color: c.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.accent,
        foregroundColor: const Color(0xFF3E2723),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.light ? c.primaryDeep : c.cardYellow,
        contentTextStyle: TextStyle(
          color: brightness == Brightness.light ? Colors.white : const Color(0xFF3E2723),
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(color: c.border, thickness: 1),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.bg,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogTheme(
        backgroundColor: c.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      tabBarTheme: TabBarTheme(
        labelColor: c.primaryDeep,
        unselectedLabelColor: c.subtext,
        indicatorColor: c.accentDeep,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accentDeep),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.primaryDeep : c.subtext),
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.accent : c.border),
      ),
    );
  }
}
