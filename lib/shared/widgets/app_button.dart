import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Jerarquía del botón.
enum AppButtonVariant {
  /// Acción principal de la pantalla: relleno de color.
  primary,

  /// Acción secundaria: borde y texto de color.
  secondary,

  /// Acción de bajo peso: solo texto.
  tertiary,

  /// Acción destructiva (borrar, cancelar algo importante): relleno rojo.
  danger,

  /// Sobre un fondo de color (encabezados azules, tarjeta de sesión): relleno
  /// de superficie y texto de color.
  inverse,
}

/// Tamaño del botón. `md` es el de siempre; `sm` para filas densas y tarjetas.
enum AppButtonSize { md, sm }

/// Botón único de la app.
///
/// Todos los botones comparten radio 12, altura (48 en `md`, 40 en `sm`),
/// tipografía (14 seminegrita; 16 en los de ancho completo) y colores por jerarquía. Para un color de
/// acento distinto al azul (p. ej. verde de «Realizada») se pasa [color]: es
/// el relleno en `primary`/`danger` y el borde y texto en `secondary`/`tertiary`.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.color,
    this.expand = false,
    this.loading = false,
  });

  const AppButton.primary({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.size = AppButtonSize.md,
    this.color,
    this.expand = false,
    this.loading = false,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.size = AppButtonSize.md,
    this.color,
    this.expand = false,
    this.loading = false,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.tertiary({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.size = AppButtonSize.md,
    this.color,
    this.expand = false,
    this.loading = false,
  }) : variant = AppButtonVariant.tertiary;

  const AppButton.danger({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.size = AppButtonSize.md,
    this.color,
    this.expand = false,
    this.loading = false,
  }) : variant = AppButtonVariant.danger;

  const AppButton.inverse({
    super.key,
    required this.onPressed,
    required this.child,
    this.icon,
    this.size = AppButtonSize.md,
    this.color,
    this.expand = false,
    this.loading = false,
  }) : variant = AppButtonVariant.inverse;

  final VoidCallback? onPressed;

  /// Contenido; normalmente un `Text`.
  final Widget child;

  /// Ícono a la izquierda del texto.
  final Widget? icon;
  final AppButtonVariant variant;
  final AppButtonSize size;

  /// Color de acento en lugar del de la variante.
  final Color? color;

  /// Ocupa todo el ancho disponible.
  final bool expand;

  /// Muestra un indicador de carga y desactiva el botón.
  final bool loading;

  static double heightOf(AppButtonSize s) => s == AppButtonSize.md ? 48 : 40;

  /// Estilo compartido; lo usa también el tema para los botones sueltos.
  static ButtonStyle styleFor(AppButtonVariant v, {AppButtonSize size = AppButtonSize.md, Color? color, bool expand = false}) {
    final md = size == AppButtonSize.md;
    final base = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(expand ? double.infinity : 64, heightOf(size))),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: md ? AppSpace.s16 : AppSpace.s12)),
      // 16 solo en los botones a todo el ancho; en filas y tarjetas, 14 para que el texto entre.
      textStyle: WidgetStatePropertyAll(TextStyle(fontFamily: AppType.fontFamily, fontSize: md && expand ? AppType.bodyLg : AppType.body, fontWeight: FontWeight.w600)),
      shape: const WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)))),
      iconSize: WidgetStatePropertyAll(md ? 20 : 18),
      elevation: const WidgetStatePropertyAll(0),
    );
    switch (v) {
      case AppButtonVariant.primary:
      case AppButtonVariant.danger:
        // Con texto blanco encima: siempre la versión de relleno del color, que
        // en oscuro no se aclara (p. ej. el rojo de «Eliminar» o «Cerrar sesión»).
        final fill = color != null
            ? AppColors.fillOf(color)
            : (v == AppButtonVariant.danger ? AppColors.errorFill : AppColors.primaryFill);
        return base.merge(FilledButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: AppColors.onColor,
          disabledBackgroundColor: AppColors.surfaceVariant,
          disabledForegroundColor: AppColors.textSecondary,
        ));
      case AppButtonVariant.secondary:
        final c = color ?? AppColors.primary;
        return base.merge(OutlinedButton.styleFrom(
          foregroundColor: c,
          side: BorderSide(color: c, width: 1.5),
          disabledForegroundColor: AppColors.textSecondary,
        ));
      case AppButtonVariant.tertiary:
        return base.merge(TextButton.styleFrom(
          foregroundColor: color ?? AppColors.primary,
          disabledForegroundColor: AppColors.textSecondary,
        ));
      case AppButtonVariant.inverse:
        return base.merge(FilledButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: color ?? AppColors.primary,
          disabledBackgroundColor: AppColors.surfaceVariant,
          disabledForegroundColor: AppColors.textSecondary,
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = styleFor(variant, size: size, color: color, expand: expand);
    final onTap = loading ? null : onPressed;
    final Widget label = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: variant == AppButtonVariant.primary || variant == AppButtonVariant.danger
                  ? AppColors.onColor
                  : (color ?? AppColors.primary),
            ),
          )
        : child;
    final ic = loading ? null : icon;
    switch (variant) {
      case AppButtonVariant.primary:
      case AppButtonVariant.danger:
      case AppButtonVariant.inverse:
        return ic == null
            ? FilledButton(onPressed: onTap, style: style, child: label)
            : FilledButton.icon(onPressed: onTap, style: style, icon: ic, label: label);
      case AppButtonVariant.secondary:
        return ic == null
            ? OutlinedButton(onPressed: onTap, style: style, child: label)
            : OutlinedButton.icon(onPressed: onTap, style: style, icon: ic, label: label);
      case AppButtonVariant.tertiary:
        return ic == null
            ? TextButton(onPressed: onTap, style: style, child: label)
            : TextButton.icon(onPressed: onTap, style: style, icon: ic, label: label);
    }
  }
}
