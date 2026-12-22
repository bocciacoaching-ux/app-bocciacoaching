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
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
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
        ? await _confirm('¿Salir del equipo?',
            'Dejarás de ver a los deportistas, entrenamientos y evaluaciones de ${_team.nameTeam}.', 'Salir del equipo')
        : await _confirm('¿Quitar a ${c.name}?',
            '${c.name} dejará de ser entrenador de ${_team.nameTeam} y ya no verá su información.', 'Quitar');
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
    showMacroSnack(context, r.ok ? (r.message ?? 'Invitación reenviada.') : r.error!, success: r.ok, error: !r.ok);
    if (r.ok) _load();
  }

  Future<void> _cancel(PendingTeamInvitation p) async {
    final ok = await _confirm(
      'Cancelar invitación',
      p.hasAccount
          ? '${p.displayName} ya no verá la invitación en sus notificaciones.'
          : 'El enlace del correo enviado a ${p.email} dejará de funcionar.',
      'Cancelar invitación',
    );
    if (!ok || !mounted) return;
    setState(() => _busy.add(p.invitationId));
    final r = await _service.cancel(_team.teamId, p.invitationId);
    if (!mounted) return;
    setState(() {
      _busy.remove(p.invitationId);
      if (r.ok) _pending = _pending.where((x) => x.invitationId != p.invitationId).toList();
    });
    showMacroSnack(context, r.ok ? (r.message ?? 'Invitación cancelada.') : r.error!, success: r.ok, error: !r.ok);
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
        title: Text('Entrenadores del equipo',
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
              _section('Entrenadores', d.coaches.length),
              _card([for (final c in d.coaches) _coachRow(c, me: me, canManage: canManage)]),
              if (canManage && _pending.isNotEmpty) ...[
                _section('Invitaciones pendientes', _pending.length),
                _card([for (final p in _pending) _pendingRow(p)]),
              ],
              const SizedBox(height: AppSpace.s4),
              _info(canManage),
              if (canManage && !_team.isOrganizationTeam) ...[
                const SizedBox(height: AppSpace.s16),
                FilledButton.icon(
                  onPressed: _invite,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                  label: const Text('Invitar entrenador'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                ),
              ],
              if (iAmInvited) ...[
                const SizedBox(height: AppSpace.s16),
                OutlinedButton.icon(
                  onPressed: _busy.contains(me)
                      ? null
                      : () => _remove(d.coaches.firstWhere((c) => c.userId == me), leaving: true),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Salir del equipo'),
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
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppRadius.sm)),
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
      tooltip: 'Cambiar de equipo',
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
        ? 'Responsable del equipo'
        : c.since != null
            ? 'Entrenador · desde ${_date(c.since!)}'
            : 'Entrenador';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      child: Row(children: [
        UserAvatar(image: c.image, name: c.name, radius: 20),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(mine ? '${c.name} (tú)' : c.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
            Text(subtitle, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        if (c.isOwner)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.xl)),
            child: Text('Responsable',
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.primary)),
          )
        else if (busy)
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        else if (canManage)
          PopupMenuButton<String>(
            tooltip: 'Opciones',
            icon: Icon(Icons.more_vert_rounded, color: AppColors.iconMuted),
            onSelected: (_) => _remove(c, leaving: false),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'remove',
                child: Row(children: [
                  Icon(Icons.person_remove_outlined, size: 18, color: AppColors.error),
                  const SizedBox(width: AppSpace.s8),
                  const Text('Quitar del equipo'),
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
        ? 'Tiene cuenta · en sus notificaciones'
        : p.expired
            ? 'Sin cuenta · la invitación venció'
            : 'Sin cuenta · esperando que la cree';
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
            tooltip: p.hasAccount ? 'Recordar invitación' : 'Reenviar correo',
            onPressed: () => _resend(p),
            icon: Icon(Icons.refresh_rounded, size: 20, color: AppColors.primary),
          ),
          IconButton(
            tooltip: 'Cancelar invitación',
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
                  ? 'Este equipo es de ${_team.organizationName ?? 'una entidad'}. Los atletas y entrenadores solo los agrega la entidad.'
                  : canManage
                  ? 'Los entrenadores invitados ven y gestionan a los deportistas, entrenamientos y evaluaciones de este equipo. Solo tú (el responsable) puedes invitar o quitar entrenadores.'
                  : 'Como entrenador invitado ves y gestionas a los deportistas, entrenamientos y evaluaciones de este equipo. Solo el responsable invita o quita entrenadores.',
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.35),
            ),
          ),
        ]),
      );
}
