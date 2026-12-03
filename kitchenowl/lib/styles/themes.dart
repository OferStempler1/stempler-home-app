import 'package:material_ui/material_ui.dart';

import 'colors.dart';

abstract class AppThemes {
  static ColorScheme lightScheme = ColorScheme.fromSeed(
    seedColor: AppColors.green,
    primary: AppColors.green,
    secondary: AppColors.green,
    tertiary: AppColors.green,
    surface: Colors.grey[50],
    // ignore: deprecated_member_use
    background: Colors.grey[50],
    brightness: Brightness.light,
  );

  static ColorScheme darkScheme = ColorScheme.fromSeed(
    seedColor: AppColors.green,
    primary: AppColors.green,
    secondary: AppColors.green,
    tertiary: AppColors.green,
    onPrimary: Colors.white,
    onSecondary: Colors.white,
    onTertiary: Colors.white,
    surface: Colors.grey[850],
    // ignore: deprecated_member_use
    background: Colors.grey[850],
    brightness: Brightness.dark,
  );

  /// The app font, chosen for Hebrew; Roboto stays the fallback.
  static const fontFamily = 'Assistant';

  static ThemeData _withFont(ThemeData theme) => theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: fontFamily),
        primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: fontFamily),
      );

  // Chip fills are pale tints of the surface, so text and tick take the
  // surface's text colour; fromDefaults would tint them to near white.
  static ChipThemeData _chips(ColorScheme scheme, Color secondary) {
    final base = ChipThemeData.fromDefaults(
      primaryColor: scheme.primary,
      secondaryColor: secondary,
      labelStyle: const TextStyle(),
    );

    return base.copyWith(
      labelStyle: base.labelStyle!.copyWith(color: scheme.onSurface),
      secondaryLabelStyle:
          base.secondaryLabelStyle!.copyWith(color: scheme.onSurface),
      checkmarkColor: scheme.onSurface,
      side: BorderSide.none,
    );
  }

  static ThemeData light([ColorScheme? colorScheme]) {
    colorScheme ??= lightScheme;

    return _withFont(ThemeData.from(
      colorScheme: colorScheme,
      useMaterial3: true,
    ).copyWith(
      visualDensity: VisualDensity.adaptivePlatformDensity,
      chipTheme: _chips(
        colorScheme,
        ElevationOverlay.applySurfaceTint(
            colorScheme.surface, colorScheme.surfaceTint, 1),
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        surfaceTintColor: colorScheme.surface,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surface,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        height: 70,
      ),
      cardTheme: CardThemeData(
        clipBehavior: Clip.antiAlias,
        color: colorScheme.surface,
        surfaceTintColor: colorScheme.surfaceTint,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          // Use PredictiveBackPageTransitionsBuilder to get the predictive back route transition!
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        year2023: false,
      ),
    ));
  }

  static ThemeData dark([ColorScheme? colorScheme]) {
    colorScheme ??= darkScheme;

    return _withFont(ThemeData.from(
      colorScheme: colorScheme,
      useMaterial3: true,
    ).copyWith(
      cardTheme: CardThemeData(
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        color: colorScheme.surfaceBright,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colorScheme.surface,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surface,
        height: 70,
      ),
      appBarTheme: AppBarTheme(
        color: colorScheme.surface,
        surfaceTintColor: colorScheme.surface,
      ),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: colorScheme.onSurfaceVariant,
          backgroundColor: colorScheme.surfaceBright,
          elevation: 0,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: colorScheme.onPrimary,
        elevation: 0,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: colorScheme.onSurface,
      ),
      chipTheme: _chips(colorScheme, colorScheme.onPrimary),
      visualDensity: VisualDensity.adaptivePlatformDensity,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          // Use PredictiveBackPageTransitionsBuilder to get the predictive back route transition!
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
        },
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        year2023: false,
      ),
    ));
  }
}
