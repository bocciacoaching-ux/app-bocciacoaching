import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/notification_message.dart';
import '../../data/providers/notification_provider.dart';
import '../../data/providers/session_provider.dart';
import 'notification_ui.dart';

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
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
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
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // ── Encabezado de la marca ───────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 12, 16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppColors.white.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.notifications_rounded, color: AppColors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Notificaciones',
                      style: TextStyle(color: AppColors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                  Text(unread > 0 ? '$unread sin leer' : 'Estás al día',
                      style: TextStyle(color: AppColors.white.withValues(alpha: 0.85), fontSize: 12.5)),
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
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SegmentedButton<bool>(
            segments: [
              const ButtonSegment(value: false, label: Text('Todas')),
              ButtonSegment(value: true, label: Text(unread > 0 ? 'No leídas ($unread)' : 'No leídas')),
            ],
            selected: {_unreadOnly},
            showSelectedIcon: false,
            onSelectionChanged: (v) => setState(() => _unreadOnly = v.first),
          ),
        ),

        // ── Lista ────────────────────────────────────────────────────
        Flexible(child: _content(provider, list)),

        // ── Ver todas ───────────────────────────────────────────────
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton.icon(
                onPressed: _openAll,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800),
                ),
                icon: const Icon(Icons.open_in_full_rounded, size: 18),
                label: const Text('Ver todas las notificaciones'),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _content(NotificationProvider provider, List<NotificationMessage> list) {
    if (provider.isLoading && provider.notifications.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(36),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
      );
    }
    if (provider.hasError && provider.notifications.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.wifi_off_rounded, size: 36, color: AppColors.error),
          const SizedBox(height: 8),
          Text(provider.errorMessage ?? 'No se pudieron cargar las notificaciones.',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        ]),
      );
    }
    if (list.isEmpty) return SingleChildScrollView(child: NotificationEmpty(filtered: _unreadOnly));
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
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
