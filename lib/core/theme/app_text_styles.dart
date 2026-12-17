import 'package:flutter/material.dart';
import 'package:boccia_coaching_app/core/theme/app_dimens.dart';

/// Estilos de texto centralizados de la aplicación.
abstract final class AppTextStyles {
  static const String _fontFamily = AppType.fontFamily;

  // ── Headlines ────────────────────────────────────────────────────
  static const TextStyle headlineLarge = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.headlineLg,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.headline,
    fontWeight: FontWeight.w700,
    height: 1.3,
  );

  // ── Titles ───────────────────────────────────────────────────────
  static const TextStyle titleLarge = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.title,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.titleSm,
    fontWeight: FontWeight.w600,
    height: 1.4,
  );

  // ── Body ─────────────────────────────────────────────────────────
  static const TextStyle bodyLarge = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.bodyLg,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.body,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.label,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  // ── Buttons ──────────────────────────────────────────────────────
  static const TextStyle buttonLarge = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.bodyLg,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );

  static const TextStyle buttonSmall = TextStyle(
    fontFamily: _fontFamily,
    fontSize: AppType.body,
    fontWeight: FontWeight.w600,
    height: 1.5,
  );
}
