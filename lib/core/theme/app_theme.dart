import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';
import 'app_dimens.dart';
import '../../shared/widgets/app_button.dart';
import '../../shared/widgets/app_menu.dart';

/// Tema centralizado de la aplicación.
///
/// Se arma con los tokens de [AppColors], que ya responden a
/// [AppColors.isDark]: el mismo tema sirve para claro y oscuro.
abstract final class AppTheme {
  static ThemeData get light => current;

  /// Esquina de todos los botones.

  static ColorScheme get _scheme => ColorScheme(
        brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
        primary: AppColors.primaryFill,
        onPrimary: AppColors.onColor,
        primaryContainer: AppColors.primaryContainer,
        onPrimaryContainer: AppColors.textStrong,
        secondary: AppColors.secondary,
        onSecondary: AppColors.textStrong,
        // Segmentos y filtros seleccionados: fondo suave con texto legible en claro y oscuro.
        secondaryContainer: AppColors.primaryContainer,
        onSecondaryContainer: AppColors.onPrimaryContainer,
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

  /// Fuente de la app, incluida en assets/fonts/inter (igual en iOS,
  /// Android y web).
  static const fontFamily = AppType.fontFamily;

  static bool _fontLicenseAdded = false;

  /// Agrega la licencia de Inter (SIL OFL) a la lista de licencias de la app,
  /// como pide la licencia de la fuente.
  static void registerFontLicense() {
    if (_fontLicenseAdded) return;
    _fontLicenseAdded = true;
    LicenseRegistry.addLicense(() async* {
      final text = await rootBundle.loadString('assets/fonts/inter/LICENSE.txt');
      yield LicenseEntryWithLineBreaks(const ['Inter'], text);
    });
  }

  static ThemeData get current => ThemeData(
        useMaterial3: true,
        fontFamily: fontFamily,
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
          // Títulos de barra: un solo tamaño en toda la app (18, negrita), para
          // que entren junto a las acciones en móvil.
          titleTextStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: AppType.titleSm,
            fontWeight: FontWeight.w700,
            color: AppColors.textStrong,
          ),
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
        // Todos los botones salen del mismo estilo que AppButton (radio 12,
        // altura 48, texto 14 seminegrita; 16 a todo el ancho); los de texto, chicos.
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: AppButton.styleFor(AppButtonVariant.primary, expand: true),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: AppButton.styleFor(AppButtonVariant.primary),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: AppButton.styleFor(AppButtonVariant.secondary),
        ),
        textButtonTheme: TextButtonThemeData(
          style: AppButton.styleFor(AppButtonVariant.tertiary, size: AppButtonSize.sm),
        ),
        // Menús desplegables: el mismo estilo que AppMenu, por si alguno se
        // arma directo con PopupMenuButton.
        popupMenuTheme: PopupMenuThemeData(
          color: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: AppElevation.md,
          shadowColor: AppColors.shadow.withValues(alpha: 0.12),
          shape: AppMenu.shape,
          menuPadding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: AppType.body,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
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
