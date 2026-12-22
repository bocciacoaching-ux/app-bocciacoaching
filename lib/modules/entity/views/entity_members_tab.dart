import 'package:flutter/material.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../shared/views/athlete_evaluation_history_screen.dart';
import 'entity_widgets.dart';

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
      setState(() => _error = 'Escribe un correo válido.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await OrganizationService.instance.invite(widget.org.id, email: email, role: _role, teamId: _teamId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    entitySnack(context, 'Invitación enviada a $email.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final left = _role == 'coach' ? widget.org.coachesLeft : widget.org.athletesLeft;
    return AlertDialog(
      title: const Text('Invitar a la entidad'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'athlete', label: Text('Atleta'), icon: Icon(Icons.directions_run_rounded)),
                ButtonSegment(value: 'coach', label: Text('Entrenador'), icon: Icon(Icons.sports_outlined)),
              ],
              selected: {_role},
              onSelectionChanged: (s) => setState(() => _role = s.first),
            ),
            const SizedBox(height: AppSpace.s8),
            Text('Te quedan $left ${left == 1 ? 'cupo' : 'cupos'} de ${_role == 'coach' ? 'entrenador' : 'atleta'}.',
                style: TextStyle(fontSize: AppType.label, color: left == 0 ? AppColors.error : AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Correo', hintText: 'nombre@correo.com', border: OutlineInputBorder()),
            ),
            if (widget.teams.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              DropdownButtonFormField<String?>(
                initialValue: _teamId,
                decoration: const InputDecoration(labelText: 'Equipo (opcional)', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Sin equipo por ahora')),
                  for (final t in widget.teams) DropdownMenuItem<String?>(value: t.id, child: Text(t.name)),
                ],
                onChanged: (v) => setState(() => _teamId = v),
              ),
            ],
            const SizedBox(height: AppSpace.s12),
            const EntityNotice(
              text: 'Le llega un correo y una notificación. Al aceptar ocupa un cupo, usa el plan de la entidad y autoriza '
                  'que la entidad vea su rendimiento. Puede salir cuando quiera. Si no tiene cuenta, el correo le explica cómo crearla.',
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        AppButton.primary(
          onPressed: _sending || left == 0 ? null : _send,
          loading: _sending,
          child: const Text('Enviar invitación'),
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
      _ => all.where((m) => !m.isPending && m.role == 'athlete').toList(),
    };
  }

  Future<void> _remove(OrgMember m) async {
    final ok = await AppDialog.confirm(
      context,
      title: m.isPending ? 'Cancelar invitación' : 'Retirar a ${m.name}',
      message: m.isPending
          ? 'La invitación a ${m.email ?? m.name} dejará de ser válida y su cupo quedará libre.'
          : 'Sale de la entidad y de sus equipos, y su cupo queda libre. Sus entrenamientos, evaluaciones y demás datos '
              'siguen siendo suyos.${m.role == 'athlete' ? ' Tú conservas su historial de evaluaciones hasta hoy.' : ''}',
      confirmLabel: m.isPending ? 'Cancelar invitación' : 'Retirar',
      icon: Icons.person_remove_outlined,
    );
    if (!ok || !mounted) return;
    final r = await OrganizationService.instance.removeMember(widget.org.id, m.memberId);
    if (!mounted) return;
    entitySnack(context, r.ok ? (r.message ?? 'Listo.') : r.error!, error: !r.ok);
    if (r.ok) widget.onChanged();
  }

  void _openFormer(OrgMember m) => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AthleteEvaluationHistoryScreen(athleteId: m.userId!, athleteName: m.name, visibleUntil: m.endedAt),
      ));

  Future<void> _resend(OrgMember m) async {
    final r = await OrganizationService.instance.resend(widget.org.id, m.memberId);
    if (mounted) entitySnack(context, r.ok ? 'Invitación reenviada.' : r.error!, error: !r.ok);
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
    final pending = all.where((m) => m.isPending).length;
    final org = widget.org;
    return RefreshIndicator(
      onRefresh: _load,
      child: EntityPage(maxWidth: 760, children: [
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'athlete', label: Text('Atletas $athletes')),
            ButtonSegment(value: 'coach', label: Text('Entrenadores $coaches')),
            ButtonSegment(value: 'invited', label: Text('Invitaciones $pending')),
            if (_former.isNotEmpty) ButtonSegment(value: 'former', label: Text('Retirados ${_former.length}')),
          ],
          selected: {_filter},
          showSelectedIcon: false,
          onSelectionChanged: (s) => setState(() => _filter = s.first),
        ),
        const SizedBox(height: AppSpace.s12),
        if (_filter == 'former')
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpace.s12),
            child: EntityNotice(
              text: 'Atletas que ya no son parte de la entidad. Ves su historial de evaluaciones hasta el día en que '
                  'salieron; sus entrenamientos y lo que registren después son solo suyos.',
            ),
          ),
        if (_visible.isEmpty)
          EntityEmpty(
            icon: Icons.groups_2_outlined,
            title: _filter == 'invited' ? 'Sin invitaciones pendientes' : 'Aún no hay miembros aquí',
            text: 'Invita por correo a tus entrenadores y atletas.',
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
                      '${m.status == 'left' ? 'Salió' : 'Retirado'}${m.endedAt == null ? '' : ' el ${entityDate(m.endedAt!)}'}',
                    ].join(' · '),
                    onTap: m.userId == null ? null : () => _openFormer(m),
                    trailing: TextButton(
                      onPressed: m.userId == null ? null : () => _openFormer(m),
                      child: const Text('Ver historial'),
                    ),
                  )
                else
                EntityListTile(
                  leading: EntityAvatar(text: m.name),
                  title: m.name,
                  subtitle: m.isPending
                      ? '${orgRoleLabel(m.role)} · invitado${m.invitedAt == null ? '' : ' el ${entityDate(m.invitedAt!)}'}'
                      : [
                          if (m.category != null && m.category!.isNotEmpty) m.category!,
                          m.teams.isEmpty ? 'sin equipo' : m.teams.join(', '),
                        ].join(' · '),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (m.isPending)
                      const EntityTag(text: 'Pendiente')
                    else if (m.teams.isEmpty)
                      const EntityTag(text: 'Sin equipo', tone: EntityTone.warning),
                    PopupMenuButton<String>(
                      tooltip: 'Opciones',
                      onSelected: (v) {
                        if (v == 'remove') _remove(m);
                        if (v == 'resend') _resend(m);
                        if (v == 'history' && m.userId != null) {
                          Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => AthleteEvaluationHistoryScreen(athleteId: m.userId!, athleteName: m.name)));
                        }
                      },
                      itemBuilder: (_) => [
                        if (!m.isPending && m.role == 'athlete' && m.userId != null)
                          const PopupMenuItem(value: 'history', child: Text('Ver evaluaciones')),
                        if (m.isPending) const PopupMenuItem(value: 'resend', child: Text('Reenviar invitación')),
                        PopupMenuItem(value: 'remove', child: Text(m.isPending ? 'Cancelar invitación' : 'Retirar de la entidad')),
                      ],
                    ),
                  ]),
                ),
            ]),
          ),
        const SizedBox(height: AppSpace.s12),
        EntityNotice(
          text: 'Te quedan ${org.athletesLeft} ${org.athletesLeft == 1 ? 'cupo' : 'cupos'} de atleta y '
              '${org.coachesLeft} de entrenador. Al salir alguien, su cupo se libera.',
        ),
        AppButton.primary(
          onPressed: org.isCurrent ? () => showInviteMemberDialog(context, org, onDone: widget.onChanged) : null,
          icon: const Icon(Icons.person_add_alt_1_outlined),
          expand: true,
          child: const Text('Invitar miembro'),
        ),
      ]),
    );
  }
}
