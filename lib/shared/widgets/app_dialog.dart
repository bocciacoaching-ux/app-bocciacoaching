import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';

/// Tipos de diálogo disponibles.
enum AppDialogType {
  /// Confirmación de acción (ej. "¿Deseas eliminar este registro?").
  confirm,

  /// Alerta informativa (solo botón "Aceptar").
  alert,

  /// Advertencia que requiere atención antes de continuar.
  warning,

  /// Notificación de error.
  error,

  /// Acción exitosa completada.
  success,

  /// Acción destructiva (eliminar, resetear, etc.). Estilo rojo.
  destructive,
}

/// Diálogo reutilizable que se adapta según su [AppDialogType].
///
/// Uso rápido con los métodos estáticos:
/// ```dart
/// // Confirmación
/// final ok = await AppDialog.confirm(
///   context,
///   title: '¿Eliminar atleta?',
///   message: 'Esta acción no se puede deshacer.',
/// );
///
/// // Alerta simple
/// AppDialog.alert(
///   context,
///   title: 'Sesión expirada',
///   message: 'Tu sesión ha expirado, inicia sesión de nuevo.',
/// );
///
/// // Acción destructiva
/// final deleted = await AppDialog.destructive(
///   context,
///   title: 'Eliminar evaluación',
///   message: '¿Estás seguro de que deseas eliminar esta evaluación? Esta acción es irreversible.',
///   confirmLabel: 'Eliminar',
/// );
/// ```
class AppDialog extends StatelessWidget {
  /// Tipo de diálogo.
  final AppDialogType type;

  /// Título del diálogo.
  final String title;

  /// Mensaje / cuerpo del diálogo.
  final String message;

  /// Texto del botón de confirmación. Si es `null`, usa un valor por defecto.
  final String? confirmLabel;

  /// Texto del botón de cancelar. Si es `null`, usa "Cancelar".
  final String? cancelLabel;

  /// Si es `true`, solo muestra un botón (Aceptar). Útil para alertas.
  final bool singleAction;

  /// Ícono personalizado (si es `null` se usa el del tipo).
  final IconData? icon;

  const AppDialog({
    super.key,
    required this.type,
    required this.title,
    required this.message,
    this.confirmLabel,
    this.cancelLabel,
    this.singleAction = false,
    this.icon,
  });

  // ── Métodos estáticos de conveniencia ────────────────────────────

  /// Muestra un diálogo de **confirmación** y devuelve `true` si el usuario
  /// acepta.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
    String? cancelLabel,
    IconData? icon,
  }) async {
    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => AppDialog(
        type: AppDialogType.confirm,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        icon: icon,
      ),
      transitionBuilder: _transitionBuilder,
    );
    return result ?? false;
  }

  /// Muestra una **alerta** informativa con un solo botón.
  static Future<void> alert(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
    IconData? icon,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => AppDialog(
        type: AppDialogType.alert,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        singleAction: true,
        icon: icon,
      ),
      transitionBuilder: _transitionBuilder,
    );
  }

  /// Muestra un diálogo de **advertencia** y devuelve `true` si el usuario
  /// acepta.
  static Future<bool> warning(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
    String? cancelLabel,
    IconData? icon,
  }) async {
    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => AppDialog(
        type: AppDialogType.warning,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        icon: icon,
      ),
      transitionBuilder: _transitionBuilder,
    );
    return result ?? false;
  }

  /// Muestra un diálogo de **error** con un solo botón.
  static Future<void> error(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
    IconData? icon,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => AppDialog(
        type: AppDialogType.error,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        singleAction: true,
        icon: icon,
      ),
      transitionBuilder: _transitionBuilder,
    );
  }

  /// Muestra un diálogo de **éxito** con un solo botón.
  static Future<void> success(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
    IconData? icon,
  }) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => AppDialog(
        type: AppDialogType.success,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        singleAction: true,
        icon: icon,
      ),
      transitionBuilder: _transitionBuilder,
    );
  }

  /// Muestra un diálogo de **acción destructiva** y devuelve `true` si el
  /// usuario confirma.
  static Future<bool> destructive(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmLabel,
    String? cancelLabel,
    IconData? icon,
  }) async {
    final result = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (_, __, ___) => AppDialog(
        type: AppDialogType.destructive,
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        icon: icon,
      ),
      transitionBuilder: _transitionBuilder,
    );
    return result ?? false;
  }

  /// Animación compartida para todos los diálogos.
  static Widget _transitionBuilder(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return ScaleTransition(
      scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: animation, child: child),
    );
  }

  // ── Helpers de estilo ────────────────────────────────────────────

  _DialogStyle get _style => switch (type) {
        AppDialogType.confirm => _DialogStyle(
            accent: AppColors.primary,
            background: AppColors.infoBg,
            icon: Symbols.help_rounded,
            defaultConfirmLabel: 'dlg.confirmar'.tr,
          ),
        AppDialogType.alert => _DialogStyle(
            accent: AppColors.info,
            background: AppColors.infoBg,
            icon: Symbols.info_rounded,
            defaultConfirmLabel: 'myOrganizations.aceptar'.tr,
          ),
        AppDialogType.warning => _DialogStyle(
            accent: AppColors.warning,
            background: AppColors.warningBg,
            icon: Symbols.warning_amber_rounded,
            defaultConfirmLabel: 'rc.continuar'.tr,
          ),
        AppDialogType.error => _DialogStyle(
            accent: AppColors.error,
            background: AppColors.errorBg,
            icon: Symbols.error_rounded,
            defaultConfirmLabel: 'myOrganizations.aceptar'.tr,
          ),
        AppDialogType.success => _DialogStyle(
            accent: AppColors.success,
            background: AppColors.successBg,
            icon: Symbols.check_circle_rounded,
            defaultConfirmLabel: 'myOrganizations.aceptar'.tr,
          ),
        AppDialogType.destructive => _DialogStyle(
            accent: AppColors.error,
            background: AppColors.errorBg,
            icon: Symbols.delete_outline_rounded,
            defaultConfirmLabel: 'privacySecurity.eliminar'.tr,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final style = _style;
    final effectiveIcon = icon ?? style.icon;
    final effectiveConfirmLabel = confirmLabel ?? style.defaultConfirmLabel;
    final effectiveCancelLabel = cancelLabel ?? 'comun.cancelar'.tr;
    final isSingle = singleAction ||
        type == AppDialogType.alert ||
        type == AppDialogType.error ||
        type == AppDialogType.success;

    final mq = MediaQuery.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpace.s24,
          vertical: mq.viewInsets.bottom > 0 ? AppSpace.s16 : AppSpace.s24,
        ),
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 400,
                maxHeight:
                    mq.size.height - mq.padding.top - mq.padding.bottom - 48,
              ),
              child: SingleChildScrollView(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    boxShadow: AppShadow.lg,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ── Cabecera con ícono ──────────────────────────────
                      const SizedBox(height: AppSpace.s24),
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: style.background,
                          shape: BoxShape.circle,
                        ),
                        child:
                            Icon(effectiveIcon, color: style.accent, size: 28),
                      ),
                      const SizedBox(height: AppSpace.s16),

                      // ── Título ─────────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s24),
                        child: Text(
                          title,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s8),

                      // ── Mensaje ────────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s24),
                        child: Text(
                          message,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s24),

                      // ── Separador ──────────────────────────────────────
                      Divider(height: 1, color: AppColors.border),

                      // ── Botones ────────────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.all(AppSpace.s16),
                        child: isSingle
                            ? _buildSingleButton(
                                context, effectiveConfirmLabel, style)
                            : _buildDoubleButtons(
                                context,
                                effectiveConfirmLabel,
                                effectiveCancelLabel,
                                style,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSingleButton(
    BuildContext context,
    String label,
    _DialogStyle style,
  ) {
    return SizedBox(
      width: double.infinity,
      child: AppButton.primary(onPressed: () => Navigator.of(context).pop(true), color: style.accent, expand: true, child: Text(label)),
    );
  }

  Widget _buildDoubleButtons(
    BuildContext context,
    String confirmLabel,
    String cancelLabel,
    _DialogStyle style,
  ) {
    final cancel = AppButton.secondary(onPressed: () => Navigator.of(context).pop(false), expand: true, child: Text(cancelLabel));
    final confirm = AppButton.primary(onPressed: () => Navigator.of(context).pop(true), color: style.accent, expand: true, child: Text(confirmLabel));
    return LayoutBuilder(builder: (context, c) {
      // Lado a lado solo si los dos textos entran en una línea; si no (textos
      // largos, pantalla angosta o letra grande), uno debajo del otro con la
      // acción principal arriba.
      final half = (c.maxWidth - AppSpace.s12) / 2;
      final scaler = MediaQuery.textScalerOf(context);
      double widthOf(String t) {
        final tp = TextPainter(
          text: TextSpan(text: t, style: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodyLg, fontWeight: FontWeight.w600)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout();
        return tp.width + AppSpace.s16 * 2 + AppSpace.s4;
      }
      final fits = widthOf(cancelLabel) <= half && widthOf(confirmLabel) <= half;
      if (!fits) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [confirm, const SizedBox(height: AppSpace.s8), cancel],
        );
      }
      return Row(
        children: [
          Expanded(child: cancel),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: confirm),
        ],
      );
    });
  }
}

/// Clase interna con los tokens de estilo para cada tipo de diálogo.
class _DialogStyle {
  final Color accent;
  final Color background;
  final IconData icon;
  final String defaultConfirmLabel;

  const _DialogStyle({
    required this.accent,
    required this.background,
    required this.icon,
    required this.defaultConfirmLabel,
  });
}
