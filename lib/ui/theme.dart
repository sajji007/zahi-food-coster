import 'package:material_ui/material_ui.dart';

/// Zahi Food Coster design: deep navy surfaces, warm orange accent,
/// rounded cards. Same palette on every screen.
class ZColors {
  static const navy = Color(0xFF0A1428);
  static const navy2 = Color(0xFF111E38);
  static const navyCard = Color(0xFF16264A);
  static const navyLine = Color(0xFF26385F);
  static const orange = Color(0xFFF7811E);
  static const orangeDeep = Color(0xFFE0620A);
  static const green = Color(0xFF22B573);
  static const red = Color(0xFFE5484D);
  static const blue = Color(0xFF3B82F6);
  static const purple = Color(0xFF8B5CF6);
  static const amber = Color(0xFFF5B83D);
  static const textDim = Color(0xFFA9B6D3);

  static const lightBg = Color(0xFFF3F5FA);
  static const lightCard = Colors.white;
  static const lightLine = Color(0xFFE1E6F0);

  static const chart = [blue, orange, green, purple, red, Color(0xFF14B8A6), amber, Color(0xFF94A3B8)];
}

class ZTheme {
  static ThemeData dark() {
    final scheme = const ColorScheme.dark(
      primary: ZColors.orange,
      onPrimary: Colors.white,
      secondary: ZColors.orange,
      surface: ZColors.navy2,
      onSurface: Colors.white,
      error: ZColors.red,
      outline: ZColors.navyLine,
    );
    return _base(scheme, ZColors.navy, ZColors.navyCard, ZColors.navyLine, Colors.white, ZColors.textDim);
  }

  static ThemeData light() {
    final scheme = const ColorScheme.light(
      primary: ZColors.orangeDeep,
      onPrimary: Colors.white,
      secondary: ZColors.orange,
      surface: Colors.white,
      onSurface: ZColors.navy,
      error: ZColors.red,
      outline: ZColors.lightLine,
    );
    return _base(scheme, ZColors.lightBg, ZColors.lightCard, ZColors.lightLine, ZColors.navy, const Color(0xFF5B6785));
  }

  static ThemeData _base(ColorScheme scheme, Color bg, Color card, Color line, Color text, Color dim) {
    final radius = BorderRadius.circular(16);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      cardColor: card,
      dividerColor: line,
      appBarTheme: AppBarTheme(backgroundColor: bg, foregroundColor: text, elevation: 0, scrolledUnderElevation: 0, centerTitle: true),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: TextStyle(color: dim),
        hintStyle: TextStyle(color: dim.withValues(alpha: 0.7)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ZColors.orange, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ZColors.orange,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          minimumSize: const Size(0, 46),
          side: BorderSide(color: line),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: card,
        selectedColor: ZColors.orange,
        side: BorderSide(color: line),
        labelStyle: TextStyle(color: text, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        indicatorColor: ZColors.orange.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? ZColors.orange : dim,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? ZColors.orange : dim)),
      ),
      drawerTheme: DrawerThemeData(backgroundColor: bg),
      dialogTheme: DialogThemeData(
        backgroundColor: card,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: card),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      tabBarTheme: TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: dim,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(color: ZColors.orange, borderRadius: BorderRadius.circular(12)),
      ),
      textTheme: TextTheme(
        bodyMedium: TextStyle(color: text),
        bodySmall: TextStyle(color: dim),
      ),
    );
  }
}

extension ZCtx on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get dim => isDark ? ZColors.textDim : const Color(0xFF5B6785);
  Color get line => Theme.of(this).dividerColor;
  Color get card => Theme.of(this).cardColor;
  Color get fg => Theme.of(this).colorScheme.onSurface;
}
