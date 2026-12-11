import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/notification_message.dart';
import '../../../data/providers/notification_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/notification_ui.dart';
import 'notification_settings_screen.dart';
import '../../../core/theme/app_dimens.dart';

/// Centro de notificaciones: encabezado de la marca, filtros por tipo,
/// agrupadas por fecha (Hoy, Ayer, Esta semana, Anteriores), deslizar para
/// marcar como leída y actualizar tirando hacia abajo.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationKind? _kind;
  bool _unreadOnly = false;

  static const _groups = ['Hoy', 'Ayer', 'Esta semana', 'Anteriores'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final session = context.read<SessionProvider>().session;
    if (session == null) return;
    await context.read<NotificationProvider>().fetchForUser(userId: session.userId, isCoach: session.isCoach);
  }

  Future<void> _markAll() async {
    final p = context.read<NotificationProvider>();
    final count = p.unreadCount;
    await p.markAllAsRead();
    if (mounted) AppNotice.success(context, '$count ${count == 1 ? 'notificación marcada' : 'notificaciones marcadas'} como leídas.');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final unread = provider.unreadCount;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      body: Column(children: [
        _header(context, unread, provider.notifications.length),
        const SizedBox(height: AppSpace.s12),
        if (provider.notifications.isNotEmpty)
          NotificationFilters(
            kind: _kind,
            unreadOnly: _unreadOnly,
            kinds: provider.kinds,
            unread: unread,
            onChanged: (k, u) => setState(() {
              _kind = k;
              _unreadOnly = u;
            }),
          ),
        Expanded(child: _body(provider)),
      ]),
    );
  }

  Widget _header(BuildContext context, int unread, int total) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s8, top + AppSpace.s6, AppSpace.s8, AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconButton(tooltip: 'Volver',
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Spacer(),
          if (unread > 0)
            TextButton.icon(
              onPressed: _markAll,
              style: TextButton.styleFrom(foregroundColor: AppColors.white),
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: const Text('Marcar todas', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          IconButton(
            tooltip: 'Preferencias',
            icon: const Icon(Icons.tune_rounded, color: AppColors.white),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const NotificationSettingsScreen())),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s2, AppSpace.s12, 0),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.onColorOverlay,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(unread > 0 ? Icons.notifications_active_rounded : Icons.notifications_rounded,
                  color: AppColors.white, size: 26),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Notificaciones',
                    style: TextStyle(color: AppColors.white, fontSize: AppType.title, fontWeight: FontWeight.w900)),
                const SizedBox(height: AppSpace.s2),
                Text(
                  unread > 0
                      ? 'Tienes $unread sin leer de $total'
                      : total == 0
                          ? 'Sin notificaciones por ahora'
                          : 'Todo leído · $total en total',
                  style: TextStyle(color: AppColors.white.withValues(alpha: 0.85), fontSize: AppType.bodySm),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _body(NotificationProvider provider) {
    if (provider.isLoading && provider.notifications.isEmpty) {
      return Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    if (provider.hasError && provider.notifications.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(color: AppColors.errorBg, shape: BoxShape.circle),
              child: Icon(Icons.wifi_off_rounded, size: 36, color: AppColors.error),
            ),
            const SizedBox(height: AppSpace.s12),
            Text(provider.errorMessage ?? 'No se pudieron cargar las notificaciones.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s16),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ]),
        ),
      );
    }

    final list = provider.filtered(kind: _kind, unreadOnly: _unreadOnly);
    final bottom = MediaQuery.of(context).padding.bottom;
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [NotificationEmpty(filtered: provider.notifications.isNotEmpty)],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s4, AppSpace.s16, AppSpace.s24 + bottom),
              children: [
                for (final g in _groups) ..._group(g, list.where((n) => n.dayGroup == g).toList()),
                if (list.any((n) => !n.isRead && n.kind != NotificationKind.invitation))
                  Padding(
                    padding: EdgeInsets.only(top: AppSpace.s12),
                    child: Text('Desliza a la izquierda para marcar como leída y a la derecha para borrar.',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ),
              ],
            ),
    );
  }

  List<Widget> _group(String label, List<NotificationMessage> items) {
    if (items.isEmpty) return const [];
    return [
      NotificationGroupHeader(label: label, count: items.length),
      for (final n in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s8),
          child: NotificationCard(
            key: ValueKey(n.notificationMessageId),
            notification: n,
            onOpen: () => openNotificationTarget(context, n),
          ),
        ),
    ];
  }
}
