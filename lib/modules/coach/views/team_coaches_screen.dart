import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/team_invitation_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/models/team.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/athlete_add_dialogs.dart';
import '../widgets/macrocycle_style.dart';
import '../../../shared/widgets/app_button.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Entrenadores de un equipo: el responsable, los entrenadores invitados y las
/// invitaciones pendientes. El responsable invita y quita entrenadores; un
/// entrenador invitado puede salir del equipo.
class TeamCoachesScreen extends StatefulWidget {
  final List<Team> teams;
  final Team initialTeam;
  const TeamCoachesScreen({super.key, required this.teams, required this.initialTeam});

  @override
  State<TeamCoachesScreen> createState() => _TeamCoachesScreenState();
}

class _TeamCoachesScreenState extends State<TeamCoachesScreen> {
  final _service = TeamInvitationService.instance;
  late Team _team = widget.initialTeam;
  TeamCoaches? _data;
  List<PendingTeamInvitation> _pending = const [];
  String? _error;
  final Set<String> _busy = {};

  String? get _me => context.read<SessionProvider>().session?.userId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final teamId = _team.teamId;
    final r = await _service.coaches(teamId);
    if (!mounted || teamId != _team.teamId) return;
    var pending = const <PendingTeamInvitation>[];
    if (r.data?.canManage == true) {
      final p = await _service.pending(teamId);
      if (!mounted || teamId != _team.teamId) return;
      pending = p.data?.where((x) => x.asCoach).toList() ?? const [];
    }
    setState(() {
      _data = r.data ?? _data;
      _error = r.ok ? null : r.error;
      _pending = pending;
    });
  }

  void _pickTeam(Team t) {
    if (t.teamId == _team.teamId) return;
    setState(() {
      _team = t;
      _data = null;
      _pending = const [];
      _error = null;
    });
    _load();
  }

  Future<void> _invite() async {
    final msg = await showInviteCoachDialog(context, teamId: _team.teamId, teamName: _team.nameTeam);
    if (msg == null || !mounted) return;
    showMacroSnack(context, msg, success: true);
    await _load();
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text('bn.volver'.tr)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(c).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _remove(TeamCoach c, {required bool leaving}) async {
    final ok = leaving
        ? await _confirm('teamCoaches.salirEquipo'.tr,
            'teamCoaches.dejarasVerDeportistasEntrenamien'.trParams({'a': '${_team.nameTeam}'}), 'teamCoaches.salirEquipo2'.tr)
        : await _confirm('teamCoaches.quitar'.trParams({'a': '${c.name}'}),
            'teamCoaches.dejaraSerEntrenadorYa'.trParams({'a': '${c.name}', 'b': '${_team.nameTeam}'}), 'Quitar');
    if (!ok || !mounted) return;
    setState(() => _busy.add(c.userId));
    final r = await _service.removeCoach(_team.teamId, c.userId);
    if (!mounted) return;
    setState(() => _busy.remove(c.userId));
    showMacroSnack(context, r.ok ? (r.message ?? 'Listo.') : r.error!, success: r.ok, error: !r.ok);
    if (!r.ok) return;
    if (leaving) {
      Navigator.of(context).pop(true);
    } else {
      await _load();
    }
  }

  Future<void> _resend(PendingTeamInvitation p) async {
    setState(() => _busy.add(p.invitationId));
    final r = await _service.resend(_team.teamId, p.invitationId);
    if (!mounted) return;
    setState(() => _busy.remove(p.invitationId));
    showMacroSnack(context, r.ok ? (r.message ?? 'mi.invitacionReenviada'.tr) : r.error!, success: r.ok, error: !r.ok);
    if (r.ok) _load();
  }

  Future<void> _cancel(PendingTeamInvitation p) async {
    final ok = await _confirm(
      'mi.cancelarInvitacion'.tr,
      p.hasAccount
          ? 'athleteAddDialogs.yaNoVeraInvitacion'.trParams({'a': '${p.displayName}'})
          : 'athleteAddDialogs.enlaceCorreoEnviadoDejara'.trParams({'a': '${p.email}'}),
      'mi.cancelarInvitacion'.tr,
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(p.invitationId));
    final r = await _service.cancel(_team.teamId, p.invitationId);
    if (!mounted) return;
    setState(() {
      _busy.remove(p.invitationId);
      if (r.ok) _pending = _pending.where((x) => x.invitationId != p.invitationId).toList();
    });
    showMacroSnack(context, r.ok ? (r.message ?? 'athleteAddDialogs.invitacionCancelada'.tr) : r.error!, success: r.ok, error: !r.ok);
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final me = _me;
    final canManage = d?.canManage ?? false;
    final iAmInvited = d != null && d.coaches.any((c) => c.userId == me && !c.isOwner);
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text('teamCoaches.entrenadoresEquipo'.tr,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
          children: [
            _teamCard(d),
            if (d == null && _error == null)
              const Padding(padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              Padding(
                padding: const EdgeInsets.all(AppSpace.s16),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else ...[
              _section('av.entrenadores'.tr, d.coaches.length),
              _card([for (final c in d.coaches) _coachRow(c, me: me, canManage: canManage)]),
              if (canManage && _pending.isNotEmpty) ...[
                _section('aad.invPendientes'.tr, _pending.length),
                _card([for (final p in _pending) _pendingRow(p)]),
              ],
              const SizedBox(height: AppSpace.s4),
              _info(canManage),
              if (canManage && !_team.isOrganizationTeam) ...[
                const SizedBox(height: AppSpace.s16),
                FilledButton.icon(
                  onPressed: _invite,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: Text('athleteAddDialogs.invitarEntrenador'.tr),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                ),
              ],
              if (iAmInvited) ...[
                const SizedBox(height: AppSpace.s16),
                AppButton.secondary(onPressed: _busy.contains(me)
                      ? null
                      : () => _remove(d.coaches.firstWhere((c) => c.userId == me), leaving: true),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: Text('teamCoaches.salirEquipo2'.tr),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _teamCard(TeamCoaches? d) {
    final many = widget.teams.length > 1;
    final initials = _team.nameTeam.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.primaryFill, borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Text(initials.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_team.nameTeam, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
            if (d != null)
              Text(
                '${d.coaches.length} ${d.coaches.length == 1 ? 'entrenador' : 'entrenadores'} · '
                '${d.athleteCount} ${d.athleteCount == 1 ? 'deportista' : 'deportistas'}',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
          ]),
        ),
        if (many) Icon(Icons.expand_more_rounded, color: AppColors.iconMuted),
      ]),
    );
    final card = Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: body,
    );
    if (!many) return card;
    return PopupMenuButton<Team>(
      tooltip: 'teamCoaches.cambiarEquipo'.tr,
      onSelected: _pickTeam,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        for (final t in widget.teams)
          PopupMenuItem(
            value: t,
            child: Row(children: [
              Icon(t.teamId == _team.teamId ? Icons.check_rounded : Icons.groups_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Flexible(child: Text(t.nameTeam, overflow: TextOverflow.ellipsis)),
            ]),
          ),
      ],
      child: card,
    );
  }

  Widget _section(String title, int n) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s16, AppSpace.s4, AppSpace.s8),
        child: Row(children: [
          Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body, color: AppColors.textPrimary)),
          const Spacer(),
          Text('$n', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
      );

  Widget _card(List<Widget> rows) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppColors.border),
            rows[i],
          ],
        ]),
      );

  Widget _coachRow(TeamCoach c, {required String? me, required bool canManage}) {
    final mine = c.userId == me;
    final busy = _busy.contains(c.userId);
    final subtitle = c.isOwner
        ? 'teamCoaches.responsableEquipo'.tr
        : c.since != null
            ? 'tc.desde'.trParams({'a': _date(c.since!)})
            : 'nav.entrenador'.tr;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      child: Row(children: [
        UserAvatar(image: c.image, name: c.name, radius: 20),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mine ? 'teamCoaches.tu'.trParams({'a': '${c.name}'}) : c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
            Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        if (c.isOwner)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.xl)),
            child: Text('teamCoaches.responsable'.tr,
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.primary)),
          )
        else if (busy)
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        else if (canManage)
          PopupMenuButton<String>(
            tooltip: 'mi.opciones'.tr,
            icon: Icon(Icons.more_vert_rounded, color: AppColors.iconMuted),
            onSelected: (_) => _remove(c, leaving: false),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'remove',
                child: Row(children: [
                  Icon(Icons.person_remove_outlined, size: 18, color: AppColors.error),
                  const SizedBox(width: AppSpace.s8),
                  Text('athleteProfile.quitarEquipo'.tr),
                ]),
              ),
            ],
          ),
      ]),
    );
  }

  Widget _pendingRow(PendingTeamInvitation p) {
    final busy = _busy.contains(p.invitationId);
    final status = p.hasAccount
        ? 'athleteAddDialogs.tieneCuentaSusNotificaciones'.tr
        : p.expired
            ? 'athleteAddDialogs.sinCuentaInvitacionVencio'.tr
            : 'athleteAddDialogs.sinCuentaEsperandoCree'.tr;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      child: Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: AppColors.primary10,
          child: Icon(p.hasAccount ? Icons.notifications_active_outlined : Icons.mark_email_unread_outlined,
              size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
            Text('$status · ${_date(p.sentAt)}',
                style: TextStyle(fontSize: AppType.label, color: p.expired ? AppColors.error : AppColors.textSecondary)),
          ]),
        ),
        if (busy)
          const Padding(
            padding: EdgeInsets.all(AppSpace.s12),
            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else ...[
          IconButton(
            tooltip: p.hasAccount ? 'athleteAddDialogs.recordarInvitacion'.tr : 'athleteAddDialogs.reenviarCorreo'.tr,
            onPressed: () => _resend(p),
            icon: Icon(Icons.refresh_rounded, size: 20, color: AppColors.primary),
          ),
          IconButton(
            tooltip: 'mi.cancelarInvitacion'.tr,
            onPressed: () => _cancel(p),
            icon: Icon(Icons.close_rounded, size: 20, color: AppColors.iconMuted),
          ),
        ],
      ]),
    );
  }

  Widget _info(bool canManage) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.primary10,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              _team.isOrganizationTeam
                  ? 'tc.equipoDeEntidad'.trParams({'a': _team.organizationName ?? 'tc.unaEntidad'.tr})
                  : canManage
                  ? 'teamCoaches.entrenadoresInvitadosVenGestiona'.tr
                  : 'teamCoaches.comoEntrenadorInvitadoVes'.tr,
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.35),
            ),
          ),
        ]),
      );
}
