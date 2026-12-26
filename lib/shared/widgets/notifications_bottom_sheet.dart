import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/notification_message.dart';
import '../../data/providers/notification_provider.dart';
import '../../data/providers/session_provider.dart';
import 'notification_ui.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';
import 'app_filter_chip.dart';

/// Modelo UI de notificación (compatibilidad con código anterior).
class AppNotification {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final bool isRead;

  const AppNotification({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    this.isRead = false,
  });

  factory AppNotification.fromMessage(NotificationMessage m) => AppNotification(
        title: m.message ?? 'notificationUi.sinContenido'.tr,
        subtitle: m.timeAgo,
        icon: NotificationStyle.icon(m.kind),
        iconColor: NotificationStyle.color(m.kind),
        isRead: m.isRead,
      );
}

/// Vista rápida de las notificaciones desde la campana del tablero.
///
/// - Móvil (< 600 px): hoja que sube desde abajo.
/// - iPad y escritorio: panel flotante debajo de la campana ([anchor]),
///   alineado a su borde derecho, como el menú del avatar. Se cierra con
///   Esc o tocando afuera; el foco vuelve a la campana.
void showNotificationsBottomSheet(BuildContext context,
    {BuildContext? anchor}) {
  final session = context.read<SessionProvider>().session;
  if (session != null) {
    context
        .read<NotificationProvider>()
        .fetchForUser(userId: session.userId, isCoach: session.isCoach);
  }
  final size = MediaQuery.sizeOf(context);
  final anchorBox = anchor?.findRenderObject();
  if (size.width >= 600 && anchorBox is RenderBox && anchorBox.hasSize) {
    _showNotificationsPopover(context, anchorBox);
    return;
  }
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 600),
    builder: (_) => const _NotificationsBottomSheet(),
  );
}

void _showNotificationsPopover(BuildContext context, RenderBox anchor) {
  final overlay = Overlay.of(context, rootOverlay: true)
      .context
      .findRenderObject() as RenderBox;
  final rect = MatrixUtils.transformRect(
    anchor.getTransformTo(overlay),
    Offset.zero & anchor.size,
  );
  const width = 400.0;
  const gap = AppSpace.s8;
  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'notificationsBottom.cerrarNotificaciones'.tr,
    barrierColor: Colors.black.withValues(alpha: 0.08),
    transitionDuration: const Duration(milliseconds: 160),
    pageBuilder: (ctx, _, __) {
      final screen = MediaQuery.sizeOf(ctx);
      final top = rect.bottom + gap;
      // Alineado al borde derecho de la campana, sin salirse de la pantalla.
      final right = (screen.width - rect.right)
          .clamp(AppSpace.s8, screen.width - width - AppSpace.s8)
          .toDouble();
      final maxHeight = (screen.height * 0.75)
          .clamp(240.0, screen.height - top - AppSpace.s16)
          .toDouble();
      return Stack(children: [
        Positioned(
          top: top,
          right: right,
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Material(
              color: Colors.transparent,
              elevation: AppElevation.lg,
              shadowColor: Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: _NotificationsBottomSheet(
                  popover: true, maxHeight: maxHeight),
            ),
          ),
        ),
      ]);
    },
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(curved),
          alignment: Alignment.topRight,
          child: child,
        ),
      );
    },
  );
}

class _NotificationsBottomSheet extends StatefulWidget {
  /// Panel flotante (iPad/escritorio): sin asa y con todas las esquinas
  /// redondeadas.
  final bool popover;
  final double? maxHeight;
  const _NotificationsBottomSheet({this.popover = false, this.maxHeight});

  @override
  State<_NotificationsBottomSheet> createState() =>
      _NotificationsBottomSheetState();
}

class _NotificationsBottomSheetState extends State<_NotificationsBottomSheet> {
  bool _unreadOnly = false;

  void _openAll() {
    Navigator.of(context).pop();
    Navigator.of(context).pushNamed(AppRoutes.notifications);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final unread = provider.unreadCount;
    final list = provider.filtered(unreadOnly: _unreadOnly).take(20).toList();

    return Container(
      constraints: BoxConstraints(
          maxHeight:
              widget.maxHeight ?? MediaQuery.of(context).size.height * 0.82),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: widget.popover
            ? BorderRadius.circular(AppRadius.lg)
            : const BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        border: widget.popover ? Border.all(color: AppColors.border) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // ── Encabezado de la marca ───────────────────────────────────
        Container(
          padding: EdgeInsets.fromLTRB(
              AppSpace.s20,
              widget.popover ? AppSpace.s12 : AppSpace.s8,
              AppSpace.s12,
              widget.popover ? AppSpace.s12 : AppSpace.s16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.headerGradientTop,
                AppColors.headerGradientBottom
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(children: [
            if (!widget.popover)
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpace.s8),
                decoration: BoxDecoration(
                    color: AppColors.onColorMuted.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(AppRadius.xs)),
              ),
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.onColorOverlay,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(Symbols.notifications_rounded,
                    color: AppColors.white),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('perfil.notificaciones'.tr,
                          style: TextStyle(
                              color: AppColors.white,
                              fontSize: AppType.titleSm,
                              fontWeight: FontWeight.w700)),
                      Text(unread > 0 ? 'notificationsBottom.sinLeer'.trParams({'a': '$unread'}) : 'notificationsBottom.estasDia'.tr,
                          style: TextStyle(
                              color: AppColors.onColorMuted,
                              fontSize: AppType.label)),
                    ]),
              ),
              if (unread > 0)
                IconButton(
                  tooltip: 'notificationsBottom.marcarTodasComoLeidas'.tr,
                  onPressed: provider.markAllAsRead,
                  icon: const Icon(Symbols.done_all_rounded,
                      color: AppColors.white),
                ),
              IconButton(
                tooltip: 'comun.cerrar'.tr,
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Symbols.close_rounded, color: AppColors.white),
              ),
            ]),
          ]),
        ),

        // ── Todas / No leídas ────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(
              AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s4),
          child: Row(children: [
            AppFilterChip(
                label: 'ae.todas'.tr,
                selected: !_unreadOnly,
                onSelected: () => setState(() => _unreadOnly = false)),
            const SizedBox(width: AppSpace.s8),
            AppFilterChip(
              label: unread > 0 ? 'notificationUi.noLeidas'.trParams({'a': '$unread'}) : 'notificationUi.noLeidas2'.tr,
              icon: Symbols.mark_email_unread_rounded,
              selected: _unreadOnly,
              onSelected: () => setState(() => _unreadOnly = true),
            ),
          ]),
        ),

        // ── Lista ────────────────────────────────────────────────────
        Flexible(child: _content(provider, list)),

        // ── Ver todas ───────────────────────────────────────────────
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: AppButton.primary(
                  onPressed: _openAll,
                  icon: const Icon(Symbols.open_in_full_rounded, size: 18),
                  child: Text('notificationsBottom.verTodasNotificaciones'.tr)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _content(
      NotificationProvider provider, List<NotificationMessage> list) {
    if (provider.isLoading && provider.notifications.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(AppSpace.s32),
        child:
            Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }
    if (provider.hasError && provider.notifications.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Symbols.wifi_off_rounded, size: 36, color: AppColors.error),
          const SizedBox(height: AppSpace.s8),
          Text(
              provider.errorMessage ??
                  'notif.errorCargar'.tr,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        ]),
      );
    }
    if (list.isEmpty)
      return SingleChildScrollView(
          child: NotificationEmpty(filtered: _unreadOnly));
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(
          AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.s8),
      itemBuilder: (context, i) {
        final n = list[i];
        return NotificationCard(
          key: ValueKey(n.notificationMessageId),
          notification: n,
          compact: true,
          onOpen: () {
            if (!notificationHasTarget(context, n)) return;
            // Se navega desde el contexto del Navigator: el de la hoja deja
            // de ser válido al cerrarla.
            final nav = Navigator.of(context);
            final navContext = nav.context;
            nav.pop();
            openNotificationTarget(navContext, n);
          },
        );
      },
    );
  }
}
