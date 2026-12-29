import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/features/plan_sales.dart';
import '../../core/routes/app_routes.dart';
import '../../core/utils/menu_navigation.dart';
import '../../data/models/user_session.dart';
import '../../modules/athlete/views/achievements_screen.dart';
import '../../modules/athlete/views/quiz_take_screen.dart';
import '../../modules/coach/views/quiz_results_screen.dart';
import '../../modules/coach/views/live_training_screen.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/notification_message.dart';
import '../../data/providers/notification_provider.dart';
import '../../data/providers/session_provider.dart';
import '../../data/providers/team_provider.dart';
import 'app_notice.dart';
import 'verified_badge.dart';
import '../../modules/shared/views/profile_verification_screen.dart';
import '../../modules/shared/views/plan_payment_screen.dart';
import '../../modules/shared/views/my_organizations_screen.dart';
import '../../modules/coach/views/verification_endorsements_screen.dart';
import '../../modules/coach/views/macro_collab_screen.dart';
import '../../modules/coach/views/double_load_screen.dart';
import '../../modules/coach/views/micro_planner_screen.dart';
import '../../modules/community/views/post_detail_screen.dart';
import '../../modules/community/views/public_profile_screen.dart';
import '../../modules/coach/views/shared_with_me_screen.dart';
import '../../modules/shared/views/my_shared_info_screen.dart';
import '../../core/theme/app_dimens.dart';
import '../../modules/coach/widgets/athlete_availability_dialog.dart';
import 'app_button.dart';
import 'app_filter_chip.dart';
import 'notifications_bottom_sheet.dart';
import '../../modules/shared/views/my_biomed_consents_screen.dart';
import '../../modules/coach/widgets/athlete_health_restrictions.dart';

// ════════════════════════════════════════════════════════════════════
// ESTILO POR TIPO
// ════════════════════════════════════════════════════════════════════

/// Ícono y color de marca para cada tipo de notificación.
abstract final class NotificationStyle {
  static IconData icon(NotificationKind k) => switch (k) {
        NotificationKind.invitation => Symbols.group_add_rounded,
        NotificationKind.training => Symbols.sports_handball_rounded,
        NotificationKind.feedback => Symbols.rate_review_rounded,
        NotificationKind.planning => Symbols.calendar_month_rounded,
        NotificationKind.team => Symbols.groups_rounded,
        NotificationKind.evaluation => Symbols.assignment_turned_in_rounded,
        NotificationKind.performance => Symbols.insights_rounded,
        NotificationKind.alert => Symbols.warning_amber_rounded,
        NotificationKind.support => Symbols.support_agent_rounded,
        NotificationKind.general => Symbols.notifications_rounded,
      };

  static Color color(NotificationKind k) => switch (k) {
        NotificationKind.invitation => AppColors.chart3,
        NotificationKind.training => AppColors.primary,
        NotificationKind.feedback => AppColors.chart2,
        NotificationKind.planning => AppColors.chart6,
        NotificationKind.team => AppColors.chart3,
        NotificationKind.evaluation => AppColors.chart4,
        NotificationKind.performance => AppColors.chart4,
        NotificationKind.alert => AppColors.warning,
        NotificationKind.support => AppColors.chart2,
        NotificationKind.general => AppColors.primary,
      };

  /// Fondo plano del recuadro del ícono (token *Bg del mismo color).
  static Color bg(NotificationKind k) => bgOf(color(k));

  /// Token de fondo suave para un color de la paleta.
  static Color bgOf(Color c) {
    if (c == AppColors.primary) return AppColors.primary10;
    if (c == AppColors.chart2) return AppColors.chart2Bg;
    if (c == AppColors.chart3) return AppColors.chart3Bg;
    if (c == AppColors.chart4) return AppColors.chart4Bg;
    if (c == AppColors.chart5) return AppColors.chart5Bg;
    if (c == AppColors.chart6) return AppColors.chart6Bg;
    if (c == AppColors.warning) return AppColors.warningBg;
    if (c == AppColors.success) return AppColors.successBg;
    if (c == AppColors.error) return AppColors.errorBg;
    return c.withAlpha(0x1A);
  }
}

/// Recuadro con el ícono de un tipo o canal de notificación (el único lugar
/// con el color del tipo, junto con el punto de «nueva»).
class NotificationIconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const NotificationIconTile({super.key, required this.icon, required this.color, this.size = 40});

  NotificationIconTile.kind(NotificationKind k, {Key? key, double size = 40})
      : this(key: key, icon: NotificationStyle.icon(k), color: NotificationStyle.color(k), size: size);

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: NotificationStyle.bgOf(color), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Icon(icon, color: color, size: size * 0.5),
        ),
      );
}

// ════════════════════════════════════════════════════════════════════
// CAMPANA CON CONTADOR
// ════════════════════════════════════════════════════════════════════

/// Campana de los tableros: carga las notificaciones al aparecer, las refresca
/// cada minuto y muestra el número real de no leídas.
class NotificationBell extends StatefulWidget {
  /// Si es `null`, abre la vista rápida de notificaciones anclada a la
  /// campana (panel flotante en iPad/escritorio, hoja desde abajo en móvil).
  final VoidCallback? onPressed;
  final Color color;
  NotificationBell({super.key, this.onPressed, Color? color}) : color = color ?? AppColors.textSecondary;

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionProvider>().session;
      if (session != null) {
        context.read<NotificationProvider>().ensureLoaded(userId: session.userId, isCoach: session.isCoach);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = context.watch<NotificationProvider>().unreadCount;
    final tip = count > 0 ? 'notificationUi.notificacionesSinLeer'.trParams({'a': '$count'}) : 'perfil.notificaciones'.tr;
    return Tooltip(
      message: tip,
      // El nombre lo lleva el botón; el globo solo se ve, no se lee dos veces.
      excludeFromSemantics: true,
      child: Stack(clipBehavior: Clip.none, children: [
        IconButton(
          onPressed: widget.onPressed ?? () => showNotificationsBottomSheet(context, anchor: context),
          icon: AnimatedSwitcher(
            duration: Duration(milliseconds: 250),
            transitionBuilder: (child, a) => RotationTransition(
              turns: Tween(begin: -0.06, end: 0.0).animate(a),
              child: child,
            ),
            child: Icon(
              count > 0 ? Symbols.notifications_active_rounded : Symbols.notifications_rounded,
              key: ValueKey(count > 0),
              color: count > 0 ? AppColors.primary : widget.color,
              semanticLabel: tip,
            ),
          ),
        ),
        if (count > 0)
          Positioned(
            right: 6,
            top: 6,
            child: ExcludeSemantics(child: TweenAnimationBuilder<double>(
              key: ValueKey(count),
              tween: Tween(begin: 0.4, end: 1),
              duration: Duration(milliseconds: 380),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                constraints: BoxConstraints(minWidth: 18, minHeight: 18),
                padding: EdgeInsets.symmetric(horizontal: AppSpace.s4),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.errorFill,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: Text(
                  count > 9 ? '9+' : '$count',
                  style: TextStyle(color: AppColors.white, fontSize: AppType.caption, fontWeight: FontWeight.w700, height: 1.1),
                ),
              ),
            )),
          ),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// TARJETA
// ════════════════════════════════════════════════════════════════════

/// Notificación con la marca: ícono del tipo, mensaje, hora y, si es una
/// invitación a un equipo, los botones Aceptar / Rechazar. Se desliza para
/// marcarla como leída.
class NotificationCard extends StatefulWidget {
  final NotificationMessage notification;
  final bool compact;

  /// Al tocarla (además de marcarla como leída).
  final VoidCallback? onOpen;
  const NotificationCard({super.key, required this.notification, this.compact = false, this.onOpen});

  @override
  State<NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends State<NotificationCard> {
  /// null = pendiente, true = aceptada, false = rechazada.
  bool? _invitation;
  bool _busy = false;

  NotificationMessage get n => widget.notification;
  bool get _isInvitation => n.kind == NotificationKind.invitation;

  Future<void> _accept() async {
    setState(() => _busy = true);
    final session = context.read<SessionProvider>().session;
    final ok = await context.read<NotificationProvider>().acceptInvitation(
          n,
          teamProvider: context.read<TeamProvider>(),
          userId: session?.userId ?? '',
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      _invitation = ok ? true : null;
    });
    ok
        ? AppNotice.success(context, 'notificationUi.yaEresParteEquipo'.tr, title: 'notificationUi.invitacionAceptada'.tr)
        : AppNotice.error(context, 'notificationUi.noPudoAceptarInvitacion'.tr);
  }

  Future<void> _decline() async {
    setState(() => _busy = true);
    final ok = await context.read<NotificationProvider>().declineInvitation(n);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _invitation = ok ? false : null;
    });
    if (!ok) AppNotice.error(context, 'notificationUi.noPudoRechazarInvitacion'.tr);
  }

  void _open() {
    context.read<NotificationProvider>().markAsRead(n);
    widget.onOpen?.call();
  }

  @override
  Widget build(BuildContext context) {
    final kind = n.kind;
    final color = NotificationStyle.color(kind);
    final unread = !n.isRead;

    final card = AnimatedContainer(
      duration: Duration(milliseconds: 250),
      decoration: BoxDecoration(
        // Mismo fondo y borde para todas: el color del tipo va solo en el
        // ícono y en el punto de «nueva».
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: _isInvitation ? null : _open,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(widget.compact ? AppSpace.s12 : AppSpace.s12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      NotificationIconTile.kind(kind, size: widget.compact ? 40 : 44),
                      SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Text(kind.label.toUpperCase(),
                                style: TextStyle(
                                    fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.textSecondary, letterSpacing: 0.6)),
                            const Spacer(),
                            Text(n.timeAgo, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                            if (unread) ...[
                              SizedBox(width: AppSpace.s6),
                              Semantics(
                                label: 'notificationUi.nueva'.tr,
                                child: Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                                ),
                              ),
                            ],
                          ]),
                          SizedBox(height: AppSpace.s4),
                          if ((n.title ?? '').isNotEmpty) ...[
                            Text(
                              n.title!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                                fontSize: AppType.body,
                                color: AppColors.textPrimary,
                                height: 1.25,
                              ),
                            ),
                            SizedBox(height: AppSpace.s2),
                          ],
                          Text(
                            n.message ?? 'notificationUi.sinContenido'.tr,
                            maxLines: widget.compact ? 3 : 6,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: (n.title ?? '').isNotEmpty
                                  ? FontWeight.w400
                                  : (unread ? FontWeight.w600 : FontWeight.w400),
                              fontSize: AppType.bodySm,
                              color: (n.title ?? '').isNotEmpty ? AppColors.textSecondary : AppColors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                          if ((n.senderName ?? '').isNotEmpty) ...[
                            SizedBox(height: AppSpace.s6),
                            Row(children: [
                              Icon(Symbols.person_outline_rounded, size: 13, color: AppColors.textSecondary),
                              SizedBox(width: AppSpace.s4),
                              Flexible(
                                child: VerifiedName(n.senderName!,
                                    verified: n.senderVerified,
                                    maxLines: 1,
                                    sealSize: 13,
                                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                              ),
                            ]),
                            // Invitación de alguien sin verificar: se avisa antes de aceptar.
                            if (_isInvitation && !n.senderVerified) ...[
                              SizedBox(height: AppSpace.s6),
                              Row(children: [
                                Icon(Symbols.info_rounded, size: 13, color: AppColors.warning),
                                SizedBox(width: AppSpace.s4),
                                Flexible(
                                  child: Text('notificationUi.perfilSinVerificarAcepta'.tr,
                                      style: TextStyle(fontSize: AppType.caption, color: AppColors.warning, fontWeight: FontWeight.w600)),
                                ),
                              ]),
                            ],
                          ],
                        ]),
                      ),
                    ]),
                    if (_isInvitation) ...[
                      SizedBox(height: AppSpace.s12),
                      _invitationActions(color),
                    ],
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );

    // Una invitación pendiente se responde con sus botones, no se desliza.
    if (_isInvitation && _pending) return card;
    // Izquierda = marcar como leída · derecha = borrar.
    return Dismissible(
      key: ValueKey('notif-${n.notificationMessageId}'),
      direction: unread ? DismissDirection.horizontal : DismissDirection.startToEnd,
      confirmDismiss: (dir) async {
        final provider = context.read<NotificationProvider>();
        if (dir == DismissDirection.endToStart) {
          provider.markAsRead(n);
          return false;
        }
        final ok = await provider.delete(n);
        if (!ok && context.mounted) AppNotice.error(context, 'notificationUi.noPudoBorrarNotificacion'.tr);
        return false; // el provider ya la quitó de la lista
      },
      background: _swipeBg(
        Alignment.centerLeft,
        AppColors.errorBg,
        AppColors.error,
        Symbols.delete_outline_rounded,
        'signatureEditor.borrar'.tr,
      ),
      secondaryBackground: _swipeBg(
        Alignment.centerRight,
        AppColors.successBg,
        AppColors.success,
        Symbols.done_all_rounded,
        'notificationUi.marcarLeida'.tr,
      ),
      child: card,
    );
  }

  /// Invitación sin responder (la API lo indica con canRespond).
  bool get _pending => _invitation == null && (n.canRespond || (!n.isRead && n.apiKind == null));

  Widget _swipeBg(Alignment align, Color bg, Color fg, IconData icon, String text) => Container(
        alignment: align,
        padding: EdgeInsets.symmetric(horizontal: AppSpace.s20),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.lg)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: fg),
          SizedBox(width: AppSpace.s6),
          Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _invitationActions(Color color) {
    if (_invitation != null) {
      final ok = _invitation!;
      final c = ok ? AppColors.success : AppColors.textSecondary;
      return Container(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
        decoration: BoxDecoration(color: ok ? AppColors.successBg : AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(ok ? Symbols.check_circle_rounded : Symbols.cancel_rounded, size: 16, color: c),
          SizedBox(width: AppSpace.s6),
          Text(ok ? 'notificationUi.invitacionAceptada2'.tr : 'notificationUi.invitacionRechazada'.tr,
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: c)),
        ]),
      );
    }
    if (!_pending) {
      return Text('notificationUi.invitacionRespondida'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontStyle: FontStyle.italic));
    }
    if (_busy) {
      return Center(
        child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary)),
      );
    }
    return Row(children: [
      Expanded(
        child: AppButton.secondary(onPressed: _decline, icon: Icon(Symbols.close_rounded, size: 16), size: AppButtonSize.sm, color: AppColors.textSecondary, child: Text('myOrganizations.rechazar'.tr)),
      ),
      SizedBox(width: AppSpace.s8),
      Expanded(
        child: AppButton.primary(onPressed: _accept, icon: Icon(Symbols.check_rounded, size: 16), size: AppButtonSize.sm, child: Text('myOrganizations.aceptar'.tr)),
      ),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════
// PIEZAS COMUNES
// ════════════════════════════════════════════════════════════════════

typedef _NotificationGo = void Function(BuildContext context);

/// ¿La notificación lleva a alguna pantalla?
bool notificationHasTarget(BuildContext context, NotificationMessage n) =>
    _notificationRoute(n, context.read<SessionProvider>().session) != null;

/// Abre la pantalla que corresponde a la notificación (si tiene una).
/// Devuelve `true` si navegó.
bool openNotificationTarget(BuildContext context, NotificationMessage n) {
  final go = _notificationRoute(n, context.read<SessionProvider>().session);
  if (go == null) return false;
  go(context);
  return true;
}

/// Abre la pantalla de una notificación push tocada (datos de FCM:
/// `notificationId`, `kind`, `referenceId`, `target`). Devuelve `true` si
/// navegó; si no, quien llama decide (p. ej. abrir la campana).
bool openNotificationFromPush(BuildContext context, Map<String, dynamic> data, {String? title}) {
  String? clean(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }

  final n = NotificationMessage(
    notificationMessageId: clean(data['notificationId']) ?? '',
    senderId: '',
    receiverId: '',
    notificationTypeId: '',
    isRead: false,
    referenceId: clean(data['referenceId']),
    apiKind: clean(data['kind']),
    target: clean(data['target']),
    title: title,
  );
  if (n.notificationMessageId.isNotEmpty) {
    try {
      unawaited(context.read<NotificationProvider>().markAsRead(n));
    } catch (_) {}
  }
  return openNotificationTarget(context, n);
}

void _push(BuildContext c, String route, {Object? arguments}) =>
    unawaited(Navigator.of(c).pushNamed(route, arguments: arguments));

void _pushPage(BuildContext c, Widget page) =>
    unawaited(Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => page)));

void _openAthleteCalendar(BuildContext c) =>
    MenuNavigation.go(c, AppRoutes.athleteDashboard, arguments: DashboardTab.secondary);

/// Selecciona el equipo de la notificación (si el entrenador lo tiene) y
/// abre sus deportistas.
Future<void> _openTeam(BuildContext c, String teamId) async {
  final nav = Navigator.of(c);
  try {
    final tp = c.read<TeamProvider>();
    for (final t in tp.teams) {
      if (t.teamId == teamId) {
        await tp.selectTeam(t);
        break;
      }
    }
  } catch (_) {}
  unawaited(nav.pushNamed(AppRoutes.athletes));
}

/// Resuelve el destino: primero el `target` que envía la API y, para las
/// notificaciones antiguas, la categoría (`kind`) y la referencia.
_NotificationGo? _notificationRoute(NotificationMessage n, UserSession? s) {
  final athlete = s?.isAthlete == true;
  final coach = s != null && !athlete;

  final t = n.target ?? '';
  final i = t.indexOf(':');
  final key = (i < 0 ? t : t.substring(0, i)).trim().toLowerCase();
  final id = i < 0 ? '' : t.substring(i + 1).trim();

  switch (key) {
    case 'athlete-training':
      return (c) => _push(c, AppRoutes.athleteTraining);
    case 'athlete-calendar':
      return _openAthleteCalendar;
    case 'my-evaluations':
      return (c) => _push(c, athlete ? AppRoutes.myEvaluations : AppRoutes.evaluations);
    case 'live-training':
      if (id.isNotEmpty && coach) return (c) => _pushPage(c, LiveTrainingScreen(sessionId: id));
    case 'training-session':
      if (id.isNotEmpty) return (c) => _push(c, AppRoutes.trainingSessionDetail, arguments: id);
    case 'achievements':
      if (id.isNotEmpty) {
        return (c) => _pushPage(c, AchievementsScreen(args: AchievementsArgs(athleteId: id)));
      }
    case 'quiz-part':
      if (id.isNotEmpty && athlete) return (c) => _pushPage(c, QuizTakeScreen(partId: id));
      if (athlete) return (c) => _push(c, AppRoutes.athleteTraining);
    case 'quiz-attempt':
      if (id.isNotEmpty && coach) return (c) => _pushPage(c, AttemptReviewScreen(attemptId: id));
    case 'quiz-results':
      if (id.isNotEmpty && coach) {
        final title = (n.title ?? '').trim().isEmpty ? 'quizEditor.resultados'.tr : n.title!.trim();
        return (c) => _pushPage(c, QuizResultsScreen(quizId: id, title: title));
      }
    case 'athlete-availability':
      if (id.isNotEmpty && coach) {
        return (c) => unawaited(showAthleteAvailabilityDialog(c, athleteId: id, athleteName: n.senderName));
      }
    case 'team':
      if (id.isNotEmpty && coach) return (c) => unawaited(_openTeam(c, id));
    case 'competitions':
      if (athlete) return (c) => _push(c, AppRoutes.myCompetitions);
      if (coach) return (c) => _push(c, AppRoutes.competitions);
    case 'ranking':
      if (athlete || coach) return (c) => _push(c, AppRoutes.ranking);
    case 'wellness':
      if (athlete) return (c) => _push(c, AppRoutes.wellnessGate);
    case 'verification':
      return (c) => _pushPage(c, const ProfileVerificationScreen());
    case 'org-invitation':
      return (c) => _pushPage(c, const MyOrganizationsScreen());
    case 'biomed-consent':
      return (c) => _pushPage(c, const MyBiomedConsentsScreen());
    case 'biomed':
      if (s?.isBiomedical ?? false) return (c) => _push(c, AppRoutes.biomedHome);
      return (c) => _pushPage(c, const MyOrganizationsScreen());
    case 'athlete-health':
      final athleteId = (n.referenceId ?? '').trim();
      if (coach && athleteId.isNotEmpty) {
        return (c) => unawaited(showAthleteRestrictionsDialog(c, athleteId: athleteId, athleteName: n.title));
      }
    case 'organization':
      if (s?.isEntity ?? false) return (c) => _push(c, AppRoutes.entityHome);
      return (c) => _pushPage(c, const MyOrganizationsScreen());
    case 'plan-payment':
      // En las apps instaladas no hay compra: se ve el plan en el perfil.
      return (c) => planSalesEnabled ? _pushPage(c, const PlanPaymentScreen()) : _push(c, AppRoutes.profile);
    case 'feed-post':
      if (id.isNotEmpty) return (c) => _pushPage(c, PostDetailScreen(postId: id));
    case 'feed-profile':
      if (id.isNotEmpty) return (c) => _pushPage(c, PublicProfileScreen(userId: id));
    case 'macro-collab':
      if (id.isNotEmpty && coach) {
        final title = (n.title ?? '').toLowerCase();
        final tab = title.contains('solicitud') || title.contains('edit') ? 1 : 0;
        return (c) => _pushPage(c, MacroCollabScreen(macroId: id, initialTab: tab));
      }
    case 'double-load':
      if (coach) return (c) => _pushPage(c, const DoubleLoadScreen());
    case 'micro-plan':
      if (id.isNotEmpty && coach) return (c) => _pushPage(c, MicroPlannerScreen(microcycleId: id));
    case 'data-share':
      // Atleta: aprobar o quitar. Entrenador: lo que le compartieron o lo que envió.
      if (athlete) return (c) => _pushPage(c, const MySharedInfoScreen());
      if (coach) {
        final title = (n.title ?? '').toLowerCase();
        final sent = title.contains('solicitud');
        return (c) => _pushPage(c, sent ? const MySharedInfoScreen() : const SharedWithMeScreen());
      }
    case 'verification-endorsements':
      if (coach) return (c) => _pushPage(c, const VerificationEndorsementsScreen());
  }

  // Sin destino explícito (notificaciones anteriores): por categoría.
  final ref = (n.referenceId ?? '').trim();
  switch (n.kind) {
    case NotificationKind.invitation:
      return null; // Se responde en la misma tarjeta.
    case NotificationKind.evaluation:
      return (c) => _push(c, athlete ? AppRoutes.myEvaluations : AppRoutes.evaluations);
    case NotificationKind.training:
      if (athlete) return (c) => _push(c, AppRoutes.athleteTraining);
      if (ref.isNotEmpty) return (c) => _push(c, AppRoutes.trainingSessionDetail, arguments: ref);
      return null;
    case NotificationKind.feedback:
      if (ref.isNotEmpty) return (c) => _push(c, AppRoutes.trainingSessionDetail, arguments: ref);
      return athlete ? (c) => _push(c, AppRoutes.athleteTraining) : null;
    case NotificationKind.planning:
      if (athlete) return _openAthleteCalendar;
      return coach ? (c) => _push(c, AppRoutes.macrocycles) : null;
    case NotificationKind.team:
      if (!coach) return null;
      // Avisos de días de entrenamiento anteriores al destino propio: el
      // atleta es quien la envía (y la referencia).
      final athleteRef = ref.isNotEmpty ? ref : n.senderId;
      if ((n.title ?? '').contains('días de entrenamiento') && athleteRef.isNotEmpty) {
        return (c) => unawaited(showAthleteAvailabilityDialog(c, athleteId: athleteRef, athleteName: n.senderName));
      }
      return (c) => _push(c, AppRoutes.athletes);
    case NotificationKind.performance:
      final uid = s?.userId ?? '';
      if (athlete && uid.isNotEmpty) {
        return (c) => _pushPage(c, AchievementsScreen(args: AchievementsArgs(athleteId: uid)));
      }
      return null;
    default:
      return null;
  }
}

/// Encabezado de grupo ("Hoy", "Ayer"…).
class NotificationGroupHeader extends StatelessWidget {
  final String label;
  final int count;
  const NotificationGroupHeader({super.key, required this.label, required this.count});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s12, AppSpace.s4, AppSpace.s8),
        child: Row(children: [
          Text(label.toUpperCase(),
              style: TextStyle(
                  fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.textSecondary, letterSpacing: 0.8)),
          SizedBox(width: AppSpace.s8),
          Container(
            padding: EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: 1),
            decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Text('$count',
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
          ),
          SizedBox(width: AppSpace.s8),
          Expanded(child: Divider(color: AppColors.border, height: 1)),
        ]),
      );
}

/// Estado vacío con la marca.
class NotificationEmpty extends StatelessWidget {
  final bool filtered;
  const NotificationEmpty({super.key, this.filtered = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpace.s32, vertical: AppSpace.s32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary10),
            child: Icon(Symbols.notifications_paused_rounded, size: 44, color: AppColors.primary),
          ),
          SizedBox(height: AppSpace.s16),
          Text(filtered ? 'notificationUi.nadaPorAqui'.tr : 'notificationUi.estasDia'.tr,
              style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
          SizedBox(height: AppSpace.s6),
          Text(
            filtered
                ? 'notificationUi.noHayNotificacionesCon'.tr
                : 'notificationUi.aquiVerasInvitacionesSesiones'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
          ),
        ]),
      );
}

/// Filtros: Todas · No leídas · por tipo.
class NotificationFilters extends StatelessWidget {
  final NotificationKind? kind;
  final bool unreadOnly;
  final List<NotificationKind> kinds;
  final int unread;
  final void Function(NotificationKind? kind, bool unreadOnly) onChanged;
  const NotificationFilters({
    super.key,
    required this.kind,
    required this.unreadOnly,
    required this.kinds,
    required this.unread,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, bool selected, VoidCallback onTap, {IconData? icon, Color? color}) => Padding(
          padding: const EdgeInsets.only(right: AppSpace.s8),
          child: AppFilterChip(label: label, selected: selected, onSelected: onTap, icon: icon, iconColor: color),
        );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: AppSpace.s16),
      child: Row(children: [
        chip('ae.todas'.tr, kind == null && !unreadOnly, () => onChanged(null, false)),
        chip(unread > 0 ? 'notificationUi.noLeidas'.trParams({'a': '$unread'}) : 'notificationUi.noLeidas2'.tr, unreadOnly, () => onChanged(kind, !unreadOnly),
            icon: Symbols.mark_email_unread_rounded),
        for (final k in kinds)
          chip(k.label, kind == k, () => onChanged(kind == k ? null : k, unreadOnly),
              icon: NotificationStyle.icon(k), color: NotificationStyle.color(k)),
      ]),
    );
  }
}

/// Encabezado azul de las pantallas de notificaciones (lista y preferencias).
class NotificationsHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> actions;
  const NotificationsHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s8, top + AppSpace.s6, AppSpace.s8, AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppRadius.xl)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          IconButton(
            tooltip: 'bn.volver'.tr,
            icon: const Icon(Symbols.arrow_back_ios_new_rounded, size: 18, color: AppColors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Spacer(),
          ...actions,
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s2, AppSpace.s12, 0),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: AppColors.onColorOverlay, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Icon(icon, color: AppColors.white, size: 24),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: const TextStyle(color: AppColors.white, fontSize: AppType.title, fontWeight: FontWeight.w700)),
                const SizedBox(height: AppSpace.s2),
                Text(subtitle, style: const TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
