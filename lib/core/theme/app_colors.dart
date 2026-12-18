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

  // ──────────────────────────────────────────────────────────────────
  // Bordes
  // ──────────────────────────────────────────────────────────────────

  /// Bordes de tarjetas y divisores.
  static Color get border => _t(0xFFDADEE3, 0xFF2E3D4B);

  /// Bordes de campos y controles (3:1 sobre la superficie).
  static Color get borderStrong => _t(0xFF818890, 0xFF6E7D8B);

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

  /// Azul profundo de la marca para texto, íconos y bordes sobre superficies
  /// (en claro es el tono del encabezado; en oscuro se aclara para leerse).
  static Color get primaryStrong => _t(0xFF2F536A, 0xFFA6CCE2);

  /// Fondos suaves de marca.
  static Color get primaryContainer => _t(0xFFEDF2F5, 0xFF1B3445);

  /// Texto sobre fondo suave de marca.
  static Color get onPrimaryContainer => _t(0xFF2F536A, 0xFFBFDCEC);

  static Color get primary80 => _a(primary, 0xCC);
  static Color get primary70 => _a(primary, 0xB2);
  static Color get primary60 => _a(primary, 0x99);
  static Color get primary40 => _a(primary, 0x66);
  static Color get primary30 => _a(primary, 0x4D);
  static Color get primary20 => _a(primary, 0x33);
  static Color get primary10 => _a(primary, 0x1A);

  /// Acento turquesa.
  static Color get secondary => _t(0xFFA9D9DB, 0xFF5FA9AC);
  static Color get secondary40 => _a(secondary, 0x66);
  static Color get secondary30 => _a(secondary, 0x4D);
  static Color get secondary20 => _a(secondary, 0x33);
  static Color get secondary10 => _a(secondary, 0x1A);

  /// Cabeceras y parte superior del degradado.
  static Color get headerGradientTop => _t(0xFF2F536A, 0xFF132634);

  /// Parte inferior del degradado.
  static Color get headerGradientBottom => _t(0xFF427493, 0xFF24465C);

  // ───────────────────────────────────────────────
  // Íconos
  // ───────────────────────────────────────────────

  /// Íconos y marcas secundarias (chevrons, leyendas, «inactivo»): 3:1.
  static Color get iconMuted => _t(0xFF818890, 0xFF6E7D8B);

  /// Blanco en ambos modos (texto sobre color). Para fondos usar [surface].
  static const Color white = Color(0xFFFFFFFF);

  /// Sombras y velos (siempre negro, con transparencia).
  static const Color shadow = Color(0xFF000000);

  /// Fondo teñido de un color (pastillas, etiquetas de estado).
  static Color tint(Color c) => c.withValues(alpha: isDark ? 0.20 : 0.14);

  /// Texto de un color sobre su propio fondo teñido ([tint]): en claro se
  /// oscurece y en oscuro se aclara, para que se lea en los dos modos.
  static Color onTint(Color c, [double amount = 0.35]) =>
      Color.lerp(c, isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000), amount)!;

  /// Sombra según el nivel: en oscuro va más fuerte, porque el negro casi
  /// no se nota sobre el azul oscuro.
  static Color shadowOf(double lightAlpha, double darkAlpha) =>
      shadow.withValues(alpha: isDark ? darkAlpha : lightAlpha);

  // ──────────────────────────────────────────────────────────────────
  // Estados
  // ──────────────────────────────────────────────────────────────────

  /// Éxito (texto e íconos).
  static Color get success => _t(0xFF197B31, 0xFF5CCB78);
  static Color get successFill => _t(0xFF1A7F33, 0xFF1A7F33);
  static Color get successContainer => _t(0xFFE8F4EB, 0xFF123321);
  static Color get successBg => _a(success, 0x1A);

  /// Precaución (texto e íconos).
  static Color get warning => _t(0xFF9F5B0D, 0xFFF2A957);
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


  // ───────────────────────────────────────────────
  // Semáforo de disponibilidad y bienestar
  // ───────────────────────────────────────────────
  static Color get readinessGreen => _t(0xFF1B9337, 0xFF4CC46A);
  static Color get readinessAmber => _t(0xFFC4751B, 0xFFF2A957);
  static Color get readinessRed => _t(0xFFC8191C, 0xFFCC4A43);

  // ───────────────────────────────────────────────
  // Tendencias de rendimiento del atleta.
  // La baja no es un error: va en ámbar, nunca en rojo.
  // ───────────────────────────────────────────────
  static Color get trendUp => _t(0xFF197B31, 0xFF5CCB78);
  static Color get trendDown => _t(0xFFA45709, 0xFFF5B266);

  // ───────────────────────────────────────────────
  // Escala de intensidad y puntaje (bajo → alto)
  // ───────────────────────────────────────────────
  static Color get scaleLow => _t(0xFF377191, 0xFF5E93B5);
  static Color get scaleMid => _t(0xFF2F6E96, 0xFF7DB2D3);
  static Color get scaleHigh => _t(0xFF1D3F57, 0xFFC2DEEE);

  // ───────────────────────────────────────────────
  // Estado de actividad: en curso / en vivo
  // ───────────────────────────────────────────────
  static Color get inProgress => _t(0xFF097396, 0xFF4CC3EE);
  static Color get inProgressBg => _a(inProgress, 0x1A);

  // ───────────────────────────────────────────────
  // Boccia: colores de equipo y bolas
  // ───────────────────────────────────────────────
  static Color get teamRed => _t(0xFFC62D3A, 0xFFFF6B72);
  static Color get teamRedBg => _a(teamRed, 0x1A);
  static Color get teamBlue => _t(0xFF1E5BB8, 0xFF6FA3F2);
  static Color get teamBlueBg => _a(teamBlue, 0x1A);

  // ───────────────────────────────────────────────
  // Planificación: tipos de bloque y evento
  // ───────────────────────────────────────────────
  static Color get planCompetition => _t(0xFF9333EA, 0xFFC38BFA);
  static Color get planRecovery => _t(0xFF0D786E, 0xFF2DD4BF);

  // ───────────────────────────────────────────────
  // Gráficos (series y categorías)
  // ───────────────────────────────────────────────
  static Color get chart1 => primary;
  static Color get chart2 => _t(0xFF109788, 0xFF2DD4BF);
  static Color get chart3 => _t(0xFF5154EF, 0xFF9497FF);
  static Color get chart4 => _t(0xFF932DF5, 0xFFC38BFA);
  static Color get chart5 => _t(0xFFA88006, 0xFFF5CC4A);
  static Color get chart6 => _t(0xFF0C90CB, 0xFF38BDF8);
  /// Escala de puntaje 0..5 (rojo → verde) de las evaluaciones: igual en
  /// claro y oscuro porque se usa como relleno con texto blanco o como marca.
  static const List<Color> _scoreScale = [
    Color(0xFFD32F2F),
    Color(0xFFF4511E),
    Color(0xFFFB8C00),
    Color(0xFFF9A825),
    Color(0xFF7CB342),
    Color(0xFF2E7D32),
  ];
  static Color score(int s) => _scoreScale[s.clamp(0, 5)];
  static List<Color> get scoreScale => _scoreScale;
  static Color get chart2Bg => _a(chart2, 0x1A);
  static Color get chart3Bg => _a(chart3, 0x1A);
  static Color get chart4Bg => _a(chart4, 0x1A);
  static Color get chart5Bg => _a(chart5, 0x1A);
  static Color get chart6Bg => _a(chart6, 0x1A);

  // ───────────────────────────────────────────────
  // Logros y motivación
  // ───────────────────────────────────────────────
  static Color get medalGold => _t(0xFFA98012, 0xFFE5B53A);
  static Color get medalSilver => _t(0xFF7B8999, 0xFFB8C2CC);
  static Color get medalBronze => _t(0xFFBE762E, 0xFFD9955A);
  static Color get streakFlame => _t(0xFFBD3F0D, 0xFFFF8A4C);
  static Color get rating => _t(0xFF926019, 0xFFF5C451);

  // ───────────────────────────────────────────────
  // Sobre encabezados de color (iguales en ambos temas)
  // ───────────────────────────────────────────────

  /// Texto secundario sobre encabezados de color.
  static const Color onColorMuted = Color(0xFFF2F7ED);

  /// Velo blanco para chips y botones sobre encabezados de color.
  // Velo oscuro (no blanco) para chips e íconos sobre el encabezado: con velo
  // blanco el texto blanco bajaba a 3,7:1 en la parte clara del degradado.
  static const Color onColorOverlay = Color(0x24000000);

  // ───────────────────────────────────────────────
  // Acciones (botones)
  // ───────────────────────────────────────────────
  static Color get actionPrimaryActive => _t(0xFF2F536A, 0xFF2F536A);
  static Color get actionPrimaryDisabled => _t(0xFFE6E6E6, 0xFF2A3743);
  static Color get actionSecondaryActive => _t(0xFF83ADAF, 0xFF82C3C6);

  /// Texto sobre el turquesa [secondary].
  static Color get onSecondary => _t(0xFF1D3557, 0xFF0B1824);

  // ───────────────────────────────────────────────
  // Distancias (corta / media / larga) en estadísticas
  // ───────────────────────────────────────────────
  static Color get distanceShort => chart1;
  static Color get distanceShortBg => primary10;
  static Color get distanceMedium => chart2;
  static Color get distanceMediumBg => chart2Bg;
  static Color get distanceLong => chart3;
  static Color get distanceLongBg => chart3Bg;

  // ── Rellenos con texto blanco encima ───────────────────────────────
  // Mismo valor en claro y oscuro: en oscuro los tokens de arriba se aclaran
  // para leerse sobre fondos oscuros, y el blanco ya no contrasta sobre ellos.
  // Usar estos cuando el color es el FONDO de un texto o ícono blanco (≥4,5:1).
  static const Color readinessGreenFill = Color(0xFF198632);
  static const Color readinessAmberFill = Color(0xFFA96517);
  static const Color readinessRedFill = Color(0xFFC8191C);
  static const Color streakFlameFill = Color(0xFFBD3F0D);
  static const Color inProgressFill = Color(0xFF097396);
  static const Color teamRedFill = Color(0xFFC62D3A);
  static const Color teamBlueFill = Color(0xFF1E5BB8);
  static const Color planCompetitionFill = Color(0xFF9333EA);
  static const Color planRecoveryFill = Color(0xFF0D786E);
  static const Color chart2Fill = Color(0xFF0E8275);
  static const Color chart3Fill = Color(0xFF5154EF);
  static const Color chart4Fill = Color(0xFF932DF5);
  static const Color chart5Fill = Color(0xFF927005);
  static const Color chart6Fill = Color(0xFF0B7CAF);
  static const Color ratingFill = Color(0xFF926019);
  static const Color medalGoldFill = Color(0xFF946F10);
  static const Color medalSilverFill = Color(0xFF677686);
  static const Color medalBronzeFill = Color(0xFFA36528);

  // ── Colores de gráfico como TEXTO (pastillas e indicadores) ──────────
  // Los chart2–6 son para barras, líneas y puntos; para letras usar estos (≥4,5:1).
  static Color get chart2Text => _t(0xFF0C7569, 0xFF2DD4BF);
  static Color get chart3Text => _t(0xFF484BEE, 0xFF9497FF);
  static Color get chart4Text => _t(0xFF8B1DF4, 0xFFC38BFA);
  static Color get chart5Text => _t(0xFF826305, 0xFFF5CC4A);
  static Color get chart6Text => _t(0xFF096E9B, 0xFF38BDF8);

  /// Versión de relleno (para poner texto blanco encima) de un color de estado
  /// o de acento que llega como valor, p. ej. desde un modelo.
  static Color fillOf(Color c) {
    if (c == primary || c == info) return primaryFill;
    if (c == success) return successFill;
    if (c == warning) return warningFill;
    if (c == error) return errorFill;
    if (c == inProgress) return inProgressFill;
    if (c == readinessGreen) return readinessGreenFill;
    if (c == readinessAmber) return readinessAmberFill;
    if (c == readinessRed) return readinessRedFill;
    if (c == streakFlame) return streakFlameFill;
    if (c == teamRed) return teamRedFill;
    if (c == chart2) return chart2Fill;
    if (c == chart3) return chart3Fill;
    if (c == chart4) return chart4Fill;
    if (c == chart5) return chart5Fill;
    if (c == chart6) return chart6Fill;
    if (c == teamBlue) return teamBlueFill;
    if (c == medalGold) return medalGoldFill;
    if (c == medalSilver) return medalSilverFill;
    if (c == medalBronze) return medalBronzeFill;
    if (c == planCompetition) return planCompetitionFill;
    if (c == planRecovery) return planRecoveryFill;
    return c;
  }
}

/// Escala de sombras. Las tarjetas no llevan sombra (se separan con
/// [AppColors.border]); la sombra es para lo que flota sobre el contenido.
abstract final class AppShadow {
  /// Sin sombra.
  static const List<BoxShadow> none = [];

  /// Apenas levantado: tarjetas destacadas, elementos al pasar el mouse.
  static List<BoxShadow> get sm => [
        BoxShadow(color: AppColors.shadowOf(0.06, 0.30), offset: const Offset(0, 1), blurRadius: 3),
      ];

  /// Flota sobre el contenido: menús, selectores, paneles anclados.
  static List<BoxShadow> get md => [
        BoxShadow(color: AppColors.shadowOf(0.10, 0.40), offset: const Offset(0, 4), blurRadius: 12),
      ];

  /// Brillo de color bajo los encabezados con degradado de la marca.
  static List<BoxShadow> glow(Color color) => [
        BoxShadow(color: color.withValues(alpha: 0.25), offset: const Offset(0, 6), blurRadius: 14),
      ];

  /// Encima de todo: diálogos, hojas y elementos que se arrastran.
  static List<BoxShadow> get lg => [
        BoxShadow(color: AppColors.shadowOf(0.16, 0.50), offset: const Offset(0, 12), blurRadius: 32),
      ];
}
