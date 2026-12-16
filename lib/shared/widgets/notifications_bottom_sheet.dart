import 'package:flutter/material.dart';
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
        title: m.message ?? '(Sin contenido)',
        subtitle: m.timeAgo,
        icon: NotificationStyle.icon(m.kind),
        iconColor: NotificationStyle.color(m.kind),
        isRead: m.isRead,
      );
}

/// Vista rápida de las notificaciones desde la campana del tablero.
void showNotificationsBottomSheet(BuildContext context) {
  final session = context.read<SessionProvider>().session;
  if (session != null) {
    context.read<NotificationProvider>().fetchForUser(userId: session.userId, isCoach: session.isCoach);
  }
  // Sube desde abajo (no es un modal centrado): en tablet y escritorio queda
  // abajo al centro con un ancho máximo.
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 600),
    builder: (_) => const _NotificationsBottomSheet(),
  );
}

class _NotificationsBottomSheet extends StatefulWidget {
  const _NotificationsBottomSheet();

  @override
  State<_NotificationsBottomSheet> createState() => _NotificationsBottomSheetState();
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
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.82),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // ── Encabezado de la marca ───────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s12, AppSpace.s16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.onColorMuted.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(2)),
            ),
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.onColorOverlay,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: const Icon(Icons.notifications_rounded, color: AppColors.white),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Notificaciones',
                      style: TextStyle(color: AppColors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.w700)),
                  Text(unread > 0 ? '$unread sin leer' : 'Estás al día',
                      style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.label)),
                ]),
              ),
              if (unread > 0)
                IconButton(
                  tooltip: 'Marcar todas como leídas',
                  onPressed: provider.markAllAsRead,
                  icon: const Icon(Icons.done_all_rounded, color: AppColors.white),
                ),
              IconButton(
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: AppColors.white),
              ),
            ]),
          ]),
        ),

        // ── Todas / No leídas ────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s4),
          child: Row(children: [
            AppFilterChip(label: 'Todas', selected: !_unreadOnly, onSelected: () => setState(() => _unreadOnly = false)),
            const SizedBox(width: AppSpace.s8),
            AppFilterChip(
              label: unread > 0 ? 'No leídas ($unread)' : 'No leídas',
              icon: Icons.mark_email_unread_outlined,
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
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: AppButton.primary(onPressed: _openAll, icon: const Icon(Icons.open_in_full_rounded, size: 18), child: const Text('Ver todas las notificaciones')),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _content(NotificationProvider provider, List<NotificationMessage> list) {
    if (provider.isLoading && provider.notifications.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(AppSpace.s32),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }
    if (provider.hasError && provider.notifications.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.wifi_off_rounded, size: 36, color: AppColors.error),
          const SizedBox(height: AppSpace.s8),
          Text(provider.errorMessage ?? 'No se pudieron cargar las notificaciones.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
        ]),
      );
    }
    if (list.isEmpty) return SingleChildScrollView(child: NotificationEmpty(filtered: _unreadOnly));
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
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
