import 'package:material_ui/material_ui.dart';

/// KASIRIN brand colors — warm yellow & coffee brown.
class K {
  // Primary / strong
  static const Color brown = Color(0xFF5D4037);
  static const Color brownDark = Color(0xFF4E342E);
  // Highlights / buttons / badges
  static const Color yellow = Color(0xFFFBC02D);
  static const Color yellowDeep = Color(0xFFF9A825);
  // Backgrounds
  static const Color cream = Color(0xFFFFFDF7);
  static const Color grayBg = Color(0xFFFAFAFA);
  // Cards / badges
  static const Color softYellow = Color(0xFFFFF8E1);
  // Semantic
  static const Color danger = Color(0xFFC62828);
  static const Color success = Color(0xFF2E7D32);
  static const Color info = Color(0xFF1565C0);

  // Dark mode palette
  static const Color dBg = Color(0xFF1A1210);
  static const Color dSurface = Color(0xFF2A1F1B);
  static const Color dCard = Color(0xFF332622);
  static const Color dText = Color(0xFFF5EFE6);
  static const Color dSub = Color(0xFFB9A79E);
}

class AppTheme {
  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: K.cream,
      colorScheme: const ColorScheme.light(
        primary: K.brown,
        secondary: K.yellowDeep,
        surface: K.softYellow,
        onPrimary: Colors.white,
        onSecondary: K.brownDark,
        onSurface: K.brownDark,
        error: K.danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: K.brown,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        color: Colors.white,
        elevation: 1.5,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: K.yellow,
          foregroundColor: K.brownDark,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: K.brown,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0D5C8)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0D5C8)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: K.brown, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: K.softYellow,
        selectedColor: K.yellow,
        labelStyle: const TextStyle(color: K.brownDark),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: K.cream,
        indicatorColor: K.softYellow,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: K.brown,
        foregroundColor: K.yellow,
      ),
      dividerColor: const Color(0xFFEAE0D3),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      listTileTheme: const ListTileThemeData(iconColor: K.brown),
      tabBarTheme: const TabBarThemeData(
        labelColor: K.brown,
        unselectedLabelColor: K.brownDark,
        indicatorColor: K.brown,
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: K.dBg,
      colorScheme: const ColorScheme.dark(
        primary: K.yellow,
        secondary: K.yellowDeep,
        surface: K.dCard,
        onPrimary: K.brownDark,
        onSecondary: K.brownDark,
        onSurface: K.dText,
        error: Color(0xFFEF5350),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: K.dSurface,
        foregroundColor: K.dText,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        color: K.dCard,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: K.yellow,
          foregroundColor: K.brownDark,
          minimumSize: const Size(0, 48),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: K.yellow,
          foregroundColor: K.brownDark,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: K.dCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF4A3830)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF4A3830)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: K.yellow, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: K.dCard,
        selectedColor: K.yellow,
        labelStyle: const TextStyle(color: K.dText),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: K.dSurface,
        indicatorColor: K.dCard,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: K.yellow,
        foregroundColor: K.brownDark,
      ),
      dividerColor: const Color(0xFF3E312B),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      listTileTheme: const ListTileThemeData(iconColor: K.yellow),
      tabBarTheme: const TabBarThemeData(
        labelColor: K.yellow,
        unselectedLabelColor: K.dSub,
        indicatorColor: K.yellow,
      ),
      textTheme: base.textTheme.apply(bodyColor: K.dText, displayColor: K.dText),
    );
  }
}
