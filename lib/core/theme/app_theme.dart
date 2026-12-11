import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_dimens.dart';

/// Tema centralizado de la aplicación.
///
/// Se arma con los tokens de [AppColors], que ya responden a
/// [AppColors.isDark]: el mismo tema sirve para claro y oscuro.
abstract final class AppTheme {
  static ThemeData get light => current;

  /// Esquina de todos los botones.
  static const _buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );

  static ColorScheme get _scheme => ColorScheme(
        brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
        primary: AppColors.primaryFill,
        onPrimary: AppColors.onColor,
        primaryContainer: AppColors.primaryContainer,
        onPrimaryContainer: AppColors.textStrong,
        secondary: AppColors.secondary,
        onSecondary: AppColors.textStrong,
        tertiary: AppColors.chart3,
        onTertiary: AppColors.onColor,
        error: AppColors.errorFill,
        onError: AppColors.onColor,
        errorContainer: AppColors.errorContainer,
        onErrorContainer: AppColors.error,
        surface: AppColors.surface,
        onSurface: AppColors.textPrimary,
        onSurfaceVariant: AppColors.textSecondary,
        surfaceContainerLowest: AppColors.surface,
        surfaceContainerLow: AppColors.surface,
        surfaceContainer: AppColors.surface,
        surfaceContainerHigh: AppColors.surfaceVariant,
        surfaceContainerHighest: AppColors.surfaceVariant,
        outline: AppColors.borderStrong,
        outlineVariant: AppColors.border,
        inverseSurface: AppColors.surfaceInverse,
        onInverseSurface: AppColors.isDark ? AppColors.background : AppColors.onColor,
        inversePrimary: AppColors.primaryContainer,
        shadow: AppColors.shadow,
        scrim: AppColors.shadow,
        surfaceTint: Colors.transparent,
      );

  static ThemeData get current => ThemeData(
        useMaterial3: true,
        brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
        colorScheme: _scheme,
        scaffoldBackgroundColor: AppColors.surface,
        canvasColor: AppColors.surface,
        cardColor: AppColors.surface,
        dividerColor: AppColors.border,
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textStrong,
          elevation: 0,
          centerTitle: true,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.background,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppColors.primary, width: 2),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryFill,
            foregroundColor: AppColors.onColor,
            minimumSize: const Size(double.infinity, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: AppTextStyles.buttonLarge,
          ),
        ),
        // Todos los botones con esquina de radio 12.
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryFill,
            foregroundColor: AppColors.onColor,
            shape: _buttonShape,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: _buttonShape,
            // En oscuro el azul de relleno no contrasta sobre la superficie;
            // primary es el azul de texto de cada modo.
            foregroundColor: AppColors.primary,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(shape: _buttonShape, foregroundColor: AppColors.primary),
        ),
        textTheme: const TextTheme(
          headlineLarge: AppTextStyles.headlineLarge,
          headlineMedium: AppTextStyles.headlineMedium,
          titleLarge: AppTextStyles.titleLarge,
          titleMedium: AppTextStyles.titleMedium,
          bodyLarge: AppTextStyles.bodyLarge,
          bodyMedium: AppTextStyles.bodyMedium,
          labelLarge: AppTextStyles.buttonLarge,
        ).apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textStrong),
      );
}
