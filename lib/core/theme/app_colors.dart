import 'package:flutter/material.dart';

/// Paleta de colores centralizada de Boccia Coaching App, con modo claro y
/// oscuro.
///
/// Los colores son tokens: cada nombre tiene un valor para el modo claro y
/// otro para el oscuro (ver la propuesta de tokens revisada con diseño). El
/// modo se elige al iniciar la app con [AppColors.isDark]; al cambiarlo hay
/// que reconstruir la app completa.
///
/// Los dibujos (cancha, bochas, blancos de tiro, animaciones) usan colores
/// propios y no dependen del modo.
abstract final class AppColors {
  /// Modo oscuro activo. Se fija antes de `runApp`.
  static bool isDark = false;

  static Color _t(int light, int dark) => Color(isDark ? dark : light);

  /// Mismo color con otra opacidad (0x00–0xFF).
  static Color _a(Color c, int alpha) => c.withAlpha(alpha);

  // ──────────────────────────────────────────────────────────────────
  // Superficies
  // ──────────────────────────────────────────────────────────────────

  /// Fondo de pantalla.
  static Color get background => _t(0xFFF4F6F9, 0xFF0E1620);

  /// Tarjetas, hojas y barras.
  static Color get surface => _t(0xFFFFFFFF, 0xFF16212C);

  /// Chips, campos y filas alternas.
  static Color get surfaceVariant => _t(0xFFEBEEF2, 0xFF1F2C38);

  /// Avisos (snackbar).
  static Color get surfaceInverse => _t(0xFF2C3A4B, 0xFFE6EBF0);

  /// Fondo del splash.
  static Color get splashBackground => surface;

  // ──────────────────────────────────────────────────────────────────
  // Bordes
  // ──────────────────────────────────────────────────────────────────

  /// Bordes de tarjetas y divisores.
  static Color get border => _t(0xFFDADEE3, 0xFF2E3D4B);

  /// Bordes de campos y controles (3:1 sobre la superficie).
  static Color get borderStrong => _t(0xFF858C94, 0xFF6E7D8B);

  /// Borde de inputs.
  static Color get inputBorder => surfaceVariant;

  // ──────────────────────────────────────────────────────────────────
  // Texto
  // ──────────────────────────────────────────────────────────────────

  /// Títulos.
  static Color get textStrong => _t(0xFF09101D, 0xFFF4F7FA);

  /// Texto principal.
  static Color get textPrimary => _t(0xFF2C3A4B, 0xFFE1E7ED);

  /// Texto secundario y ayudas.
  static Color get textSecondary => _t(0xFF545D69, 0xFFA9B4BF);

  /// Texto deshabilitado.
  static Color get textDisabled => _t(0xFFA5ABB3, 0xFF5D6B78);

  /// Texto e íconos sobre rellenos de color (botones, encabezados): blanco
  /// en ambos modos.
  static const Color onColor = Color(0xFFFFFFFF);

  // ──────────────────────────────────────────────────────────────────
  // Marca
  // ──────────────────────────────────────────────────────────────────

  /// Azul de marca para texto, íconos, bordes y selección.
  static Color get primary => _t(0xFF3F6F8D, 0xFF7DB2D3);

  /// Azul de marca para rellenos con texto blanco encima (botones, chips
  /// llenos): 4,5:1 con blanco en ambos modos.
  static Color get primaryFill => _t(0xFF3F6F8D, 0xFF3F6F8D);

  /// Botón presionado.
  /// Azul profundo de la marca para texto, íconos y bordes sobre superficies
  /// (en claro es el tono del encabezado; en oscuro se aclara para leerse).
  static Color get primaryStrong => _t(0xFF2F536A, 0xFFA6CCE2);
  static Color get primaryPressed => _t(0xFF2F536A, 0xFFA6CCE2);

  /// Fondos suaves de marca.
  static Color get primaryContainer => _t(0xFFEDF2F5, 0xFF1B3445);

  /// Texto sobre fondo suave de marca.
  static Color get onPrimaryContainer => _t(0xFF2F536A, 0xFFBFDCEC);

  static Color get primary90 => _a(primary, 0xE5);
  static Color get primary80 => _a(primary, 0xCC);
  static Color get primary70 => _a(primary, 0xB2);
  static Color get primary60 => _a(primary, 0x99);
  static Color get primary50 => _a(primary, 0x80);
  static Color get primary40 => _a(primary, 0x66);
  static Color get primary30 => _a(primary, 0x4D);
  static Color get primary20 => _a(primary, 0x33);
  static Color get primary10 => _a(primary, 0x1A);

  /// Acento turquesa.
  static Color get secondary => _t(0xFFA9D9DB, 0xFF5FA9AC);
  static Color get secondary90 => _a(secondary, 0xE5);
  static Color get secondary80 => _a(secondary, 0xCC);
  static Color get secondary70 => _a(secondary, 0xB2);
  static Color get secondary60 => _a(secondary, 0x99);
  static Color get secondary50 => _a(secondary, 0x80);
  static Color get secondary40 => _a(secondary, 0x66);
  static Color get secondary30 => _a(secondary, 0x4D);
  static Color get secondary20 => _a(secondary, 0x33);
  static Color get secondary10 => _a(secondary, 0x1A);

  /// Cabeceras y parte superior del degradado.
  static Color get headerGradientTop => _t(0xFF2F536A, 0xFF132634);

  /// Parte inferior del degradado.
  static Color get headerGradientBottom => _t(0xFF477D9E, 0xFF24465C);

  // ──────────────────────────────────────────────────────────────────
  // Neutros (escala de Figma; en oscuro se invierte)
  // ──────────────────────────────────────────────────────────────────
  static Color get black => textStrong;
  static Color get neutral1 => textPrimary;
  static Color get neutral2 => _t(0xFF394452, 0xFFCBD3DB);
  static Color get neutral3 => textSecondary;
  static Color get neutral4 => _t(0xFF6D7580, 0xFF95A1AD);
  static Color get neutral5 => borderStrong;
  static Color get neutral6 => textDisabled;
  static Color get neutral7 => border;
  static Color get neutral8 => surfaceVariant;
  static Color get neutral9 => background;

  /// Blanco en ambos modos (texto sobre color). Para fondos usar [surface].
  static const Color white = Color(0xFFFFFFFF);

  /// Sombras y velos (siempre negro, con transparencia).
  static const Color shadow = Color(0xFF000000);

  // ──────────────────────────────────────────────────────────────────
  // Estados
  // ──────────────────────────────────────────────────────────────────

  /// Éxito (texto e íconos).
  static Color get success => _t(0xFF1A7F33, 0xFF5CCB78);
  static Color get successFill => _t(0xFF1A7F33, 0xFF1A7F33);
  static Color get successContainer => _t(0xFFE8F4EB, 0xFF123321);
  static Color get successBg => _a(success, 0x1A);

  /// Precaución (texto e íconos).
  static Color get warning => _t(0xFFA65F0E, 0xFFF2A957);
  static Color get warningFill => _t(0xFFA65F0E, 0xFFA65F0E);
  static Color get warningContainer => _t(0xFFFBF3E8, 0xFF3A2810);
  static Color get warningBg => _a(warning, 0x1A);

  /// Error (texto e íconos).
  static Color get error => _t(0xFFC8191C, 0xFFFF7A75);
  static Color get errorFill => _t(0xFFC8191C, 0xFFC8191C);
  static Color get errorContainer => _t(0xFFFDE8E8, 0xFF3D1517);
  static Color get errorBg => _a(error, 0x1A);

  /// Información.
  static Color get info => primary;
  static Color get infoContainer => primaryContainer;
  static Color get infoBg => _a(info, 0x1A);

  // ──────────────────────────────────────────────────────────────────
  // Semáforo de disponibilidad
  // ──────────────────────────────────────────────────────────────────
  static Color get readinessGreen => _t(0xFF1B9337, 0xFF4CC46A);
  static Color get readinessAmber => _t(0xFFDA821E, 0xFFF2A957);
  static Color get readinessRed => _t(0xFFC8191C, 0xFFCC4A43);
  static const Color readinessOnRed = Color(0xFFFFFFFF);

  // ──────────────────────────────────────────────────────────────────
  // Gráficos
  // ──────────────────────────────────────────────────────────────────
  static Color get chart1 => primary;
  static Color get chart2 => _t(0xFF14B8A6, 0xFF2DD4BF);
  static Color get chart3 => _t(0xFF6366F1, 0xFF9497FF);
  static Color get chart4 => _t(0xFFA855F7, 0xFFC38BFA);
  static Color get chart5 => _t(0xFFEAB308, 0xFFF5CC4A);

  // ──────────────────────────────────────────────────────────────────
  // Medallas
  // ──────────────────────────────────────────────────────────────────
  static Color get medalGold => _t(0xFFD4A017, 0xFFE5B53A);
  static Color get medalSilver => _t(0xFF9AA5B1, 0xFFB8C2CC);
  static Color get medalBronze => _t(0xFFCD7F32, 0xFFD9955A);

  // ──────────────────────────────────────────────────────────────────
  // Acentos de Figma (se mantienen los nombres)
  // ──────────────────────────────────────────────────────────────────
  static Color get accent1 => _t(0xFFF2F7ED, 0xFFF2F7ED); // texto sobre encabezados de color: igual en ambos temas
  static Color get accent1x28 => _a(accent1, 0x47);
  static Color get accent2 => chart5;
  static Color get accent2x10 => _a(accent2, 0x1A);
  static Color get accent3 => _t(0xFF0EA5E9, 0xFF38BDF8);
  static Color get accent3x23 => _a(accent3, 0x1A);
  static Color get accent4 => chart4;
  static Color get accent4x10 => _a(accent4, 0x1A);
  static Color get accent5 => chart2;
  static Color get accent5x25 => _a(accent5, 0x1A);
  static Color get accent6 => chart3;
  static Color get accent6x15 => _a(accent6, 0x1A);

  // ──────────────────────────────────────────────────────────────────
  // Acciones (botones)
  // ──────────────────────────────────────────────────────────────────
  static Color get actionPrimaryDefault => primaryFill;
  static Color get actionPrimaryHover => _t(0xFF365F79, 0xFF4A7FA1);
  static Color get actionPrimaryActive => _t(0xFF2F536A, 0xFF2F536A);
  static Color get actionPrimaryDisabled => _t(0xFFE6E6E6, 0xFF2A3743);
  static Color get actionPrimaryHover10 => _a(actionPrimaryHover, 0x1A);
  static Color get actionPrimaryActive20 => _a(actionPrimaryHover, 0x33);
  static const Color actionPrimaryInverted = Color(0xFFFFFFFF);
  static Color get actionPrimaryVisited => _t(0xFF123145, 0xFFA6CCE2);

  static Color get actionSecondaryDefault => secondary;
  static Color get actionSecondaryHover => _t(0xFF97C3C5, 0xFF6FB6B9);
  static Color get actionSecondaryActive => _t(0xFF83ADAF, 0xFF82C3C6);
  static Color get actionSecondaryDisabled => actionPrimaryDisabled;
  static Color get actionSecondaryHover10 => _a(actionSecondaryHover, 0x1A);
  static Color get actionSecondaryActive20 => _a(actionSecondaryHover, 0x33);
  static Color get actionSecondaryInverted => _t(0xFF1D3557, 0xFF0B1824);
  static Color get actionSecondaryVisited => actionPrimaryVisited;

  static Color get actionNeutralDefault => _t(0xFF9098A1, 0xFF6E7D8B);
  static Color get actionNeutralHover => borderStrong;
  static Color get actionNeutralActive => _t(0xFF798087, 0xFF8593A0);
  static Color get actionNeutralDisabled => _a(actionNeutralDefault, 0xB2);
  static Color get actionNeutralHover10 => _a(neutral4, 0x1A);
  static Color get actionNeutralActive20 => _a(neutral4, 0x33);
  static const Color actionNeutralInverted = Color(0xFFFFFFFF);
  static Color get actionNeutralVisited => actionPrimaryVisited;

  // ──────────────────────────────────────────────────────────────────
  // Distancias (corta / media / larga) en estadísticas
  // ──────────────────────────────────────────────────────────────────
  static Color get distanceShort => chart1;
  static Color get distanceShortBg => primary10;
  static Color get distanceMedium => chart2;
  static Color get distanceMediumBg => accent5x25;
  static Color get distanceLong => chart3;
  static Color get distanceLongBg => accent6x15;
}
