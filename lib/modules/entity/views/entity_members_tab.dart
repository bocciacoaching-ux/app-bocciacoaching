import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/services/biomed_service.dart' show BiomedCatalog, specialtyLabel;
import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../shared/views/athlete_evaluation_history_screen.dart';
import 'entity_widgets.dart';
import '../../../shared/widgets/app_menu.dart';

/// Invitar a un entrenador o atleta por correo (modal centrado).
Future<void> showInviteMemberDialog(BuildContext context, OrgSummary org, {VoidCallback? onDone, String? teamId}) async {
  final teams = await OrganizationService.instance.teams(org.id);
  if (!context.mounted) return;
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _InviteDialog(org: org, teams: teams.data ?? const [], teamId: teamId),
  );
  if (sent == true) onDone?.call();
}

class _InviteDialog extends StatefulWidget {
  final OrgSummary org;
  final List<OrgTeam> teams;
  final String? teamId;
  const _InviteDialog({required this.org, required this.teams, this.teamId});

  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final _email = TextEditingController();
  String _role = 'athlete';
  String? _teamId;
  String _specialty = 'physio';

  /// Equipo biomédico: equipos que atiende (vacío = todos los atletas).
  final Set<String> _scopeTeams = {};
  bool _allAthletes = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _teamId = widget.teamId;
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!email.contains('@') || email.length < 5) {
      setState(() => _error = 'mi.correoInvalido'.tr);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final biomed = _role == 'biomed';
    if (biomed && !_allAthletes && _scopeTeams.isEmpty) {
      setState(() => _error = 'bio.inv.eligeEquipos'.tr);
      return;
    }
    final r = await OrganizationService.instance.invite(
      widget.org.id,
      email: email,
      role: _role,
      teamId: biomed ? null : _teamId,
      specialty: biomed ? _specialty : null,
      teamIds: biomed && !_allAthletes ? _scopeTeams.toList() : null,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    entitySnack(context, 'mi.invitacionEnviadaA'.trParams({'correo': email}));
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final biomed = _role == 'biomed';
    final left = switch (_role) {
      'coach' => widget.org.coachesLeft,
      'biomed' => widget.org.biomedLeft,
      _ => widget.org.athletesLeft,
    };
    final roleText = switch (_role) {
      'coach' => 'mi.rolEntrenador'.tr,
      'biomed' => 'bio.inv.rolCupo'.tr,
      _ => 'mi.rolAtleta'.tr,
    };
    return AlertDialog(
      title: Text('mi.invitarTitulo'.tr),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'athlete', label: Text('ent.rolAtletaM'.tr), icon: const Icon(Symbols.directions_run_rounded)),
                ButtonSegment(value: 'coach', label: Text('ent.rolCoachM'.tr), icon: const Icon(Symbols.sports_rounded)),
                ButtonSegment(
                    value: 'biomed', label: Text('bio.inv.biomedico'.tr), icon: const Icon(Symbols.health_and_safety_rounded)),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            const SizedBox(height: AppSpace.s8),
            Text('mi.quedan'.trParams({'n': '$left', 'cupos': left == 1 ? 'mi.cupo'.tr : 'mi.cupos'.tr, 'rol': roleText}),
                style: TextStyle(fontSize: AppType.label, color: left == 0 ? AppColors.error : AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              decoration: InputDecoration(labelText: 'mi.correo'.tr, hintText: 'nombre@correo.com', border: const OutlineInputBorder()),
            ),
            if (biomed) ...[
              const SizedBox(height: AppSpace.s12),
              Text('bio.inv.especialidad'.tr,
                  style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              const SizedBox(height: AppSpace.s6),
              Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                for (final s in BiomedCatalog.specialties)
                  ChoiceChip(
                    label: Text(specialtyLabel(s)),
                    selected: _specialty == s,
                    onSelected: (_) => setState(() => _specialty = s),
                  ),
              ]),
              const SizedBox(height: AppSpace.s12),
              Text('bio.inv.atiende'.tr,
                  style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
              const SizedBox(height: AppSpace.s6),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text('bio.inv.todos'.tr)),
                  ButtonSegment(value: false, label: Text('bio.inv.algunos'.tr), enabled: widget.teams.isNotEmpty),
                ],
                selected: {_allAthletes},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setState(() => _allAthletes = v.first),
              ),
              const SizedBox(height: AppSpace.s8),
              if (!_allAthletes)
                Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                  for (final t in widget.teams)
                    FilterChip(
                      label: Text(t.name),
                      selected: _scopeTeams.contains(t.id),
                      onSelected: (on) => setState(() => on ? _scopeTeams.add(t.id) : _scopeTeams.remove(t.id)),
                    ),
                ]),
            ],
            if (!biomed && widget.teams.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              DropdownButtonFormField<String?>(
                initialValue: _teamId,
                decoration: InputDecoration(labelText: 'mi.equipoOpcional'.tr, border: const OutlineInputBorder()),
                items: [
                  DropdownMenuItem<String?>(value: null, child: Text('mi.sinEquipoPorAhora'.tr)),
                  for (final t in widget.teams) DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
                ],
                onChanged: (v) => setState(() => _teamId = v),
              ),
            ],
            const SizedBox(height: AppSpace.s12),
            EntityNotice(
              text: biomed ? 'bio.inv.info'.tr : 'mi.invitarInfo'.tr,
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: Text('comun.cancelar'.tr)),
        AppButton.primary(
          onPressed: _sending || left == 0 ? null : _send,
          loading: _sending,
          child: Text('mi.enviarInvitacion'.tr),
        ),
      ],
    );
  }
}

/// Miembros: atletas, entrenadores e invitaciones pendientes.
class EntityMembersTab extends StatefulWidget {
  final OrgSummary org;
  final VoidCallback onChanged;
  const EntityMembersTab({super.key, required this.org, required this.onChanged});

  @override
  State<EntityMembersTab> createState() => _EntityMembersTabState();
}

class _EntityMembersTabState extends State<EntityMembersTab> {
  List<OrgMember>? _members;
  List<OrgMember> _former = const [];
  String? _error;
  String _filter = 'athlete';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = OrganizationService.instance;
    final results = await Future.wait([service.members(widget.org.id), service.formerAthletes(widget.org.id)]);
    if (!mounted) return;
    final r = results[0];
    setState(() {
      _members = r.data ?? _members;
      _former = results[1].data ?? _former;
      if (_filter == 'former' && _former.isEmpty) _filter = 'athlete';
      _error = r.error;
    });
  }

  List<OrgMember> get _visible {
    final all = _members ?? const <OrgMember>[];
    return switch (_filter) {
      'former' => _former,
      'invited' => all.where((m) => m.isPending).toList(),
      'coach' => all.where((m) => !m.isPending && m.role == 'coach').toList(),
      'biomed' => all.where((m) => !m.isPending && m.role == 'biomed').toList(),
      _ => all.where((m) => !m.isPending && m.role == 'athlete').toList(),
    };
  }

  Future<void> _remove(OrgMember m) async {
    final ok = await AppDialog.confirm(
      context,
      title: m.isPending ? 'mi.cancelarInvitacion'.tr : 'mi.retirarA'.trParams({'nombre': m.name}),
      message: m.isPending
          ? 'mi.invitacionCaduca'.trParams({'x': m.email ?? m.name})
          : '${'mi.retirarTexto'.tr}${m.role == 'athlete' ? 'mi.conservasHistorial'.tr : ''}',
      confirmLabel: m.isPending ? 'mi.cancelarInvitacion'.tr : 'mi.retirar'.tr,
      icon: Symbols.person_remove_rounded,
    );
    if (!ok || !mounted) return;
    final r = await OrganizationService.instance.removeMember(widget.org.id, m.memberId);
    if (!mounted) return;
    entitySnack(context, r.ok ? (r.message ?? 'mi.listo'.tr) : r.error!, error: !r.ok);
    if (r.ok) widget.onChanged();
  }

  void _openFormer(OrgMember m) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AthleteEvaluationHistoryScreen(athleteId: m.userId!, athleteName: m.name, visibleUntil: m.endedAt),
      ));

  Future<void> _resend(OrgMember m) async {
    final r = await OrganizationService.instance.resend(widget.org.id, m.memberId);
    if (mounted) entitySnack(context, r.ok ? 'mi.invitacionReenviada'.tr : r.error!, error: !r.ok);
  }

  @override
  Widget build(BuildContext context) {
    final all = _members;
    if (all == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    final athletes = all.where((m) => !m.isPending && m.role == 'athlete').length;
    final coaches = all.where((m) => !m.isPending && m.role == 'coach').length;
    final biomed = all.where((m) => !m.isPending && m.role == 'biomed').length;
    final pending = all.where((m) => m.isPending).length;
    final org = widget.org;
    return RefreshIndicator(
      onRefresh: _load,
      child: EntityPage(maxWidth: 760, children: [
        // Con muchas secciones se desplaza de lado en el celular.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'athlete', label: Text('${'av.atletas'.tr} $athletes')),
            ButtonSegment(value: 'coach', label: Text('${'av.entrenadores'.tr} $coaches')),
            if (biomed > 0 || org.biomedSeats > 0) ButtonSegment(value: 'biomed', label: Text('${'bio.inv.biomedico'.tr} $biomed')),
            ButtonSegment(value: 'invited', label: Text('${'mi.invitacionesSeg'.tr} $pending')),
            if (_former.isNotEmpty) ButtonSegment(value: 'former', label: Text('${'mi.retirados'.tr} ${_former.length}')),
          ],
          selected: {_filter},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        if (_filter == 'biomed')
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s12),
            child: EntityNotice(text: 'bio.inv.miembrosInfo'.tr),
          ),
        if (_filter == 'former')
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s12),
            child: EntityNotice(
              text: 'mi.retiradosInfo'.tr,
            ),
          ),
        if (_visible.isEmpty)
          EntityEmpty(
            icon: Symbols.groups_2_rounded,
            title: _filter == 'invited' ? 'mi.sinInvitaciones'.tr : 'mi.sinMiembros'.tr,
            text: 'mi.invitaCorreo'.tr,
            compact: true,
          )
        else
          EntityCard(
            child: Column(children: [
              for (final m in _visible)
                if (m.isFormer)
                  EntityListTile(
                    leading: EntityAvatar(text: m.name),
                    title: m.name,
                    subtitle: [
                      if (m.category != null && m.category!.isNotEmpty) m.category!,
                      '${m.status == 'left' ? 'mi.salio'.tr : 'mi.retirado'.tr}${m.endedAt == null ? '' : ' ${'mi.elDia'.trParams({'fecha': entityDate(m.endedAt!)})}'}',
                    ].join(' · '),
                    onTap: m.userId == null ? null : () => _openFormer(m),
                    trailing: TextButton(
                      onPressed: m.userId == null ? null : () => _openFormer(m),
                      child: Text('mi.verHistorial'.tr),
                    ),
                  )
                else
                EntityListTile(
                  leading: EntityAvatar(text: m.name),
                  title: m.name,
                  subtitle: m.isPending
                      ? '${m.role == 'biomed' ? specialtyLabel(m.specialty) : orgRoleTr(m.role)} · ${m.invitedAt == null ? 'mi.invitado'.tr : 'mi.invitadoEl'.trParams({'fecha': entityDate(m.invitedAt!)})}'
                      : m.role == 'biomed'
                          ? [
                              specialtyLabel(m.specialty),
                              m.teams.isEmpty ? 'bio.inv.todosCorto'.tr : m.teams.join(', '),
                              if (m.athletesInScope != null)
                                'bio.inv.autorizaron'.trParams({'a': '${m.athletesAuthorized ?? 0}', 'b': '${m.athletesInScope}'}),
                            ].join(' · ')
                          : [
                          if (m.category != null && m.category!.isNotEmpty) m.category!,
                          m.teams.isEmpty ? 'mi.sinEquipoMin'.tr : m.teams.join(', '),
                        ].join(' · '),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (m.isPending)
                      EntityTag(text: 'mi.pendiente'.tr)
                    else if (m.role == 'biomed')
                      EntityTag(text: specialtyLabel(m.specialty), tone: EntityTone.success)
                    else if (m.teams.isEmpty)
                      EntityTag(text: 'tablero.sinEquipo'.tr, tone: EntityTone.warning),
                    AppMenu<String>(
                      onSelected: (v) {
                        if (v == 'remove') _remove(m);
                        if (v == 'resend') _resend(m);
                        if (v == 'history' && m.userId != null) {
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => AthleteEvaluationHistoryScreen(athleteId: m.userId!, athleteName: m.name)));
                        }
                      },
                      items: [
                        if (!m.isPending && m.role == 'athlete' && m.userId != null)
                          AppMenuItem('history', 'mi.verEvaluaciones'.tr, icon: Symbols.history_rounded),
                        if (m.isPending) AppMenuItem('resend', 'mi.reenviarInvitacion'.tr, icon: Symbols.send_rounded),
                        AppMenuItem('remove', m.isPending ? 'mi.cancelarInvitacion'.tr : 'mi.retirarDeEntidad'.tr,
                            icon: m.isPending ? Symbols.cancel_rounded : Symbols.person_remove_rounded, destructive: true),
                      ],
                    ),
                  ]),
                ),
            ]),
          ),
        const SizedBox(height: AppSpace.s12),
        EntityNotice(
          text: _filter == 'biomed'
              ? 'bio.inv.quedan'.trParams({'n': '${org.biomedLeft}', 'total': '${org.biomedSeats}'})
              : 'mi.quedanPie'.trParams({
                  'a': '${org.athletesLeft}',
                  'cupos': org.athletesLeft == 1 ? 'mi.cupo'.tr : 'mi.cupos'.tr,
                  'entrenadores': '${org.coachesLeft}',
                }),
        ),
        AppButton.primary(
          onPressed: org.isCurrent ? () => showInviteMemberDialog(context, org, onDone: widget.onChanged) : null,
          icon: const Icon(Symbols.person_add_rounded),
          expand: true,
          child: Text('ent.invitarMiembro'.tr),
        ),
      ]),
    );
  }
}
