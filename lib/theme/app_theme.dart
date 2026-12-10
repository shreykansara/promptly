import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Application colors and dark-only Material 3 theme for Promptly.
class AppTheme {
  const AppTheme._();

  static const Color background = Color(0xFF1A1412);
  static const Color surfaceCard = Color(0xFF2A221E);
  static const Color accentOrange = Color(0xFFFF9B6A);
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xFFB8AEA8);

  /// Dark Material 3 theme configured with Plus Jakarta Sans typography.
  static ThemeData get dark {
    const colorScheme = ColorScheme.dark(
      primary: accentOrange,
      onPrimary: background,
      secondary: accentOrange,
      onSecondary: background,
      surface: surfaceCard,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
    );

    final baseTextTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
    ).textTheme;

    final jakartaTextTheme = GoogleFonts.plusJakartaSansTextTheme(
      baseTextTheme,
    ).apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: jakartaTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: jakartaTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      cardTheme: const CardThemeData(
        color: surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: accentOrange,
        foregroundColor: background,
        elevation: 4,
        shape: CircleBorder(),
      ),
    );
  }
}
