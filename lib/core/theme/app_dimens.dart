/// Escalas del sistema de diseño: tamaños de texto y espaciado.
///
/// Toda medida de texto y de espacio de la app sale de acá, para que las
/// pantallas se vean parejas. Si hace falta un valor nuevo, se agrega a la
/// escala en lugar de escribir el número suelto.
library;

/// Escala de tamaños de texto (px lógicos). 11 es el mínimo legible.
abstract final class AppType {
  /// Fuente de la app (incluida en assets/fonts/inter). Los textos que se
  /// dibujan a mano (gráficos, canchas) la piden explícitamente porque no
  /// heredan el tema.
  static const fontFamily = 'Inter';

  /// Notas al pie, ejes de gráficos, insignias.
  static const double caption = 11;

  /// Etiquetas, chips, metadatos.
  static const double label = 12;

  /// Texto secundario en tarjetas y listas densas.
  static const double bodySm = 13;

  /// Texto de cuerpo.
  static const double body = 14;

  /// Cuerpo destacado, botones, campos.
  static const double bodyLg = 16;

  /// Título de tarjeta o sección.
  static const double titleSm = 18;

  /// Título de pantalla.
  static const double title = 20;

  /// Encabezado.
  static const double headline = 24;

  /// Encabezado grande.
  static const double headlineLg = 28;

  /// Números y cifras destacadas.
  static const double display = 32;
}

/// Escala de espaciado (px lógicos), en pasos de 4 con 2 y 6 para ajustes finos.
abstract final class AppSpace {
  static const double s2 = 2;
  static const double s4 = 4;
  static const double s6 = 6;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;
  static const double s48 = 48;
  static const double s64 = 64;
}

/// Escala de radios de esquina (px lógicos).
abstract final class AppRadius {
  /// Barras, indicadores y detalles finos.
  static const double xs = 4;

  /// Íconos en caja, insignias y miniaturas.
  static const double sm = 8;

  /// Botones, campos, chips cuadrados y tarjetas chicas.
  static const double md = 12;

  /// Tarjetas y paneles.
  static const double lg = 16;

  /// Hojas, encabezados grandes y diálogos.
  static const double xl = 24;

  /// Pastillas y círculos (se recorta a la mitad del alto).
  static const double full = 999;
}

/// Niveles de elevación de Material (para `elevation:`).
abstract final class AppElevation {
  static const double none = 0;

  /// Barras y elementos apenas levantados.
  static const double sm = 1;

  /// Menús, tarjetas flotantes y botones flotantes.
  static const double md = 3;

  /// Paneles flotantes, hojas y diálogos.
  static const double lg = 8;
}
