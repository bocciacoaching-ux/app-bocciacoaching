import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Tipo de aviso: define el color, el ícono y el título.
enum NoticeType {
  success(Symbols.check_circle_rounded, 'throwTime.listo'),
  error(Symbols.error_rounded, 'an.mal'),
  warning(Symbols.warning_amber_rounded, 'an.atencion'),
  info(Symbols.info_rounded, 'an.aviso');

  final IconData icon;
  final String _titleKey;
  String get title => _titleKey.tr;
  const NoticeType(this.icon, this._titleKey);

  Color get color => switch (this) {
        NoticeType.success => AppColors.success,
        NoticeType.error => AppColors.error,
        NoticeType.warning => AppColors.warning,
        NoticeType.info => AppColors.primary,
      };

  /// Tipo según el color que usaban los SnackBar antiguos.
  static NoticeType fromColor(Color? c) {
    if (c == null) return NoticeType.info;
    if (c == AppColors.success || c == AppColors.successFill) return NoticeType.success;
    if (c == AppColors.error || c == AppColors.errorFill) return NoticeType.error;
    if (c == AppColors.warning || c == AppColors.warningFill) return NoticeType.warning;
    return NoticeType.info;
  }
}

/// Avisos flotantes con la marca de Boccia Coaching: tarjeta blanca, franja
/// e ícono del color del tipo, título corto y el mensaje.
///
/// ```dart
/// AppNotice.show(context, 'Sesión guardada', type: NoticeType.success);
/// ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar('Sin conexión', type: NoticeType.error));
/// ```
abstract final class AppNotice {
  static void show(
    BuildContext context,
    String message, {
    NoticeType type = NoticeType.info,
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(snackBar(
        message,
        type: type,
        title: title,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
      ));
  }

  static void success(BuildContext context, String message, {String? title}) =>
      show(context, message, type: NoticeType.success, title: title);
  static void error(BuildContext context, String message, {String? title}) =>
      show(context, message, type: NoticeType.error, title: title);
  static void warning(BuildContext context, String message, {String? title}) =>
      show(context, message, type: NoticeType.warning, title: title);
  static void info(BuildContext context, String message, {String? title}) =>
      show(context, message, type: NoticeType.info, title: title);

  /// SnackBar con el diseño de la marca (para `ScaffoldMessenger.showSnackBar`).
  static SnackBar snackBar(
    String message, {
    NoticeType type = NoticeType.info,
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
    SnackBarAction? action,
  }) {
    final label = actionLabel ?? action?.label;
    final handler = onAction ?? action?.onPressed;
    return SnackBar(
      backgroundColor: Colors.transparent,
      elevation: AppElevation.none,
      padding: EdgeInsets.zero,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
      duration: duration ?? Duration(milliseconds: type == NoticeType.error ? 5000 : 3500),
      dismissDirection: DismissDirection.horizontal,
      content: _NoticeCard(
        message: message,
        type: type,
        title: title,
        actionLabel: label,
        onAction: handler,
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  final String message;
  final NoticeType type;
  final String? title;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _NoticeCard({required this.message, required this.type, this.title, this.actionLabel, this.onAction});

  @override
  Widget build(BuildContext context) {
    final c = type.color;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.92, end: 1),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutBack,
          builder: (_, v, child) => Transform.scale(scale: v, child: child),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: c.withValues(alpha: 0.25)),
              boxShadow: AppShadow.lg,
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(width: 5, color: c),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, 0, AppSpace.s12),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: c.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: Icon(type.icon, color: c, size: 21),
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title ?? type.title,
                            style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
                        const SizedBox(height: AppSpace.s2),
                        Text(message,
                            style: TextStyle(color: AppColors.textPrimary, fontSize: AppType.bodySm, height: 1.3)),
                      ],
                    ),
                  ),
                ),
                if (actionLabel != null && onAction != null)
                  Center(
                    child: TextButton(
                      onPressed: () {
                        ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
                        onAction!();
                      },
                      style: TextButton.styleFrom(foregroundColor: c, textStyle: const TextStyle(fontFamily: AppType.fontFamily, fontWeight: FontWeight.w800)),
                      child: Text(actionLabel!),
                    ),
                  ),
                IconButton(
                  tooltip: 'Cerrar',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Symbols.close_rounded, size: 18, color: AppColors.iconMuted),
                  onPressed: () => ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar(),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
