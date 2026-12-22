import 'package:flutter/material.dart';

import '../../../core/services/organization_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_dialog.dart';
import 'entity_widgets.dart';

const _categories = ['BC1', 'BC2', 'BC3', 'BC4'];

/// Equipos de la entidad: crear, asignar el entrenador a cargo y agregar o quitar atletas.
/// En pantallas anchas la lista y el equipo elegido van lado a lado.
class EntityTeamsTab extends StatefulWidget {
  final OrgSummary org;
  final VoidCallback onChanged;
  const EntityTeamsTab({super.key, required this.org, required this.onChanged});

  @override
  State<EntityTeamsTab> createState() => _EntityTeamsTabState();
}

class _EntityTeamsTabState extends State<EntityTeamsTab> {
  List<OrgTeam>? _teams;
  List<OrgMember> _members = const [];
  String? _error;
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final service = OrganizationService.instance;
    final r = await service.teams(widget.org.id);
    final m = await service.members(widget.org.id);
    if (!mounted) return;
    setState(() {
      _teams = r.data ?? _teams;
      _members = m.data ?? _members;
      _error = r.error;
      if (_selectedId != null && !(_teams ?? const []).any((t) => t.id == _selectedId)) _selectedId = null;
    });
  }

  List<OrgMember> get _coaches => _members.where((m) => !m.isPending && m.role == 'coach' && m.userId != null).toList();
  List<OrgMember> get _athletes => _members.where((m) => !m.isPending && m.role == 'athlete' && m.userId != null).toList();

  void _updated(OrgTeam team) {
    setState(() {
      final list = [...(_teams ?? const <OrgTeam>[])];
      final i = list.indexWhere((t) => t.id == team.id);
      if (i >= 0) {
        list[i] = team;
      } else {
        list.add(team);
      }
      _teams = list;
      _selectedId = team.id;
    });
    _load();
  }

  Future<void> _create(bool wide) async {
    final created = await showDialog<OrgTeam>(
      context: context,
      builder: (_) => _TeamFormDialog(orgId: widget.org.id, coaches: _coaches),
    );
    if (created == null || !mounted) return;
    _updated(created);
    if (!wide) _openPage(created);
  }

  void _openPage(OrgTeam team) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: Text(team.name), backgroundColor: AppColors.surface),
        body: _TeamEditor(
          orgId: widget.org.id,
          team: team,
          coaches: _coaches,
          athletes: _athletes,
          onUpdated: _updated,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final teams = _teams;
    if (teams == null) {
      return Center(
        child: _error == null ? CircularProgressIndicator(color: AppColors.primary) : EntityError(message: _error!, onRetry: _load),
      );
    }
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 760;
      final selected = teams.where((t) => t.id == _selectedId).firstOrNull;
      final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (teams.isEmpty)
          const EntityEmpty(
            icon: Icons.flag_outlined,
            title: 'Aún no hay equipos',
            text: 'Crea un equipo, asígnale un entrenador de la entidad y agrega atletas.',
            compact: true,
          )
        else
          EntityCard(
            child: Column(children: [
              for (final t in teams)
                Container(
                  decoration: BoxDecoration(
                    color: wide && t.id == _selectedId ? AppColors.primaryContainer : null,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: EntityListTile(
                    leading: EntityAvatar(text: t.name),
                    title: t.name,
                    subtitle: '${t.coachName ?? 'Sin entrenador'} · ${t.athletes.length} '
                        '${t.athletes.length == 1 ? 'atleta' : 'atletas'}'
                        '${t.categories.isEmpty ? '' : ' · ${t.categories.join(', ')}'}',
                    trailing: t.coachName == null
                        ? const EntityTag(text: 'Sin entrenador', tone: EntityTone.warning)
                        : Icon(Icons.chevron_right_rounded, color: AppColors.iconMuted),
                    onTap: () => wide ? setState(() => _selectedId = t.id) : _openPage(t),
                  ),
                ),
            ]),
          ),
        const SizedBox(height: AppSpace.s12),
        AppButton.secondary(
          onPressed: () => _create(wide),
          icon: const Icon(Icons.add_rounded),
          expand: true,
          child: const Text('Crear equipo'),
        ),
      ]);

      if (!wide) {
        return RefreshIndicator(onRefresh: _load, child: EntityPage(maxWidth: 760, children: [list]));
      }
      return Padding(
        padding: const EdgeInsets.all(AppSpace.s16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 340, child: SingleChildScrollView(child: list)),
          const SizedBox(width: AppSpace.s16),
          Expanded(
            child: selected == null
                ? const EntityCard(
                    child: EntityEmpty(
                      icon: Icons.touch_app_outlined,
                      title: 'Elige un equipo',
                      text: 'Asigna su entrenador y agrega o quita atletas.',
                      compact: true,
                    ),
                  )
                : EntityCard(
                    padding: EdgeInsets.zero,
                    child: _TeamEditor(
                      key: ValueKey(selected.id),
                      orgId: widget.org.id,
                      team: selected,
                      coaches: _coaches,
                      athletes: _athletes,
                      onUpdated: _updated,
                    ),
                  ),
          ),
        ]),
      );
    });
  }
}

/// Datos del equipo (nombre, categorías, entrenador) y sus atletas.
class _TeamEditor extends StatefulWidget {
  final String orgId;
  final OrgTeam team;
  final List<OrgMember> coaches;
  final List<OrgMember> athletes;
  final ValueChanged<OrgTeam> onUpdated;

  const _TeamEditor({
    super.key,
    required this.orgId,
    required this.team,
    required this.coaches,
    required this.athletes,
    required this.onUpdated,
  });

  @override
  State<_TeamEditor> createState() => _TeamEditorState();
}

class _TeamEditorState extends State<_TeamEditor> {
  late OrgTeam _team = widget.team;
  bool _busy = false;

  Future<void> _edit() async {
    final updated = await showDialog<OrgTeam>(
      context: context,
      builder: (_) => _TeamFormDialog(orgId: widget.orgId, coaches: widget.coaches, team: _team),
    );
    if (updated == null || !mounted) return;
    setState(() => _team = updated);
    widget.onUpdated(updated);
  }

  Future<void> _addAthletes() async {
    final inTeam = _team.athletes.map((a) => a.userId).toSet();
    final options = widget.athletes.where((a) => !inTeam.contains(a.userId)).toList();
    if (options.isEmpty) {
      entitySnack(context, 'Todos los atletas de la entidad ya están en este equipo, o aún no hay atletas activos.');
      return;
    }
    final chosen = await showDialog<List<String>>(
      context: context,
      builder: (_) => _PickAthletesDialog(options: options),
    );
    if (chosen == null || chosen.isEmpty || !mounted) return;
    setState(() => _busy = true);
    final r = await OrganizationService.instance.addAthletes(widget.orgId, _team.id, chosen);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.data != null) {
      setState(() => _team = r.data!);
      widget.onUpdated(r.data!);
    } else {
      entitySnack(context, r.error ?? 'No se pudieron agregar.', error: true);
    }
  }

  Future<void> _removeAthlete(OrgTeamAthlete a) async {
    final ok = await AppDialog.confirm(
      context,
      title: 'Quitar a ${a.name}',
      message: 'Sale de ${_team.name}, pero sigue en la entidad. Sus datos no se borran.',
      confirmLabel: 'Quitar',
      icon: Icons.person_remove_outlined,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await OrganizationService.instance.removeAthlete(widget.orgId, _team.id, a.userId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r.data != null) {
      setState(() => _team = r.data!);
      widget.onUpdated(r.data!);
    } else {
      entitySnack(context, r.error ?? 'No se pudo quitar.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _team;
    return ListView(padding: const EdgeInsets.all(AppSpace.s16), children: [
      Row(children: [
        Expanded(child: Text(t.name, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800))),
        TextButton.icon(onPressed: _busy ? null : _edit, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Editar')),
      ]),
      if (t.categories.isNotEmpty)
        Wrap(spacing: AppSpace.s6, children: [for (final c in t.categories) EntityTag(text: c)]),
      const EntitySectionTitle('Entrenador a cargo'),
      EntityListTile(
        leading: Icon(Icons.sports_outlined, color: t.coachName == null ? AppColors.warning : AppColors.primary),
        title: t.coachName ?? 'Sin entrenador',
        subtitle: t.coachName == null
            ? (widget.coaches.isEmpty ? 'Invita primero a un entrenador a la entidad.' : 'Asígnalo desde Editar.')
            : 'Planifica, evalúa y dirige las sesiones del equipo.',
        onTap: _busy ? null : _edit,
      ),
      EntitySectionTitle('Atletas (${t.athletes.length})'),
      if (t.athletes.isEmpty)
        Text('Aún no tiene atletas.', style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
      for (final a in t.athletes)
        EntityListTile(
          leading: EntityAvatar(text: a.name),
          title: a.name,
          subtitle: a.category,
          trailing: TextButton(
            onPressed: _busy ? null : () => _removeAthlete(a),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Quitar'),
          ),
        ),
      const SizedBox(height: AppSpace.s12),
      AppButton.secondary(
        onPressed: _busy ? null : _addAthletes,
        icon: const Icon(Icons.person_add_alt_1_outlined),
        expand: true,
        child: const Text('Agregar atletas de la entidad'),
      ),
    ]);
  }
}

class _TeamFormDialog extends StatefulWidget {
  final String orgId;
  final List<OrgMember> coaches;
  final OrgTeam? team;
  const _TeamFormDialog({required this.orgId, required this.coaches, this.team});

  @override
  State<_TeamFormDialog> createState() => _TeamFormDialogState();
}

class _TeamFormDialogState extends State<_TeamFormDialog> {
  late final _name = TextEditingController(text: widget.team?.name ?? '');
  late final Set<String> _cats = {...(widget.team?.categories ?? const <String>[])};
  late String? _coach = widget.team?.coachUserId;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 3) {
      setState(() => _error = 'El nombre debe tener al menos 3 letras.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await OrganizationService.instance.saveTeam(widget.orgId,
        teamId: widget.team?.id, name: _name.text.trim(), categories: _cats.toList(), coachUserId: _coach);
    if (!mounted) return;
    if (r.data == null) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    Navigator.pop(context, r.data);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.team == null ? 'Crear equipo' : 'Editar equipo'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: _name,
                maxLength: 100,
                autofocus: widget.team == null,
                decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej.: Selección BC3', border: OutlineInputBorder()),
              ),
              Text('Categorías', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s4),
              Wrap(spacing: AppSpace.s8, children: [
                for (final c in _categories)
                  FilterChip(
                    label: Text(c),
                    selected: _cats.contains(c),
                    onSelected: (v) => setState(() => v ? _cats.add(c) : _cats.remove(c)),
                  ),
              ]),
              const SizedBox(height: AppSpace.s12),
              DropdownButtonFormField<String?>(
                initialValue: widget.coaches.any((c) => c.userId == _coach) ? _coach : null,
                decoration: const InputDecoration(labelText: 'Entrenador a cargo', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Sin entrenador por ahora')),
                  for (final c in widget.coaches) DropdownMenuItem<String?>(value: c.userId, child: Text(c.name)),
                ],
                onChanged: (v) => setState(() => _coach = v),
              ),
              if (widget.coaches.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s6),
                  child: Text('Aún no hay entrenadores activos en la entidad.',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s8),
                  child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
                ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
          AppButton.primary(onPressed: _saving ? null : _save, loading: _saving, child: const Text('Guardar')),
        ],
      );
}

class _PickAthletesDialog extends StatefulWidget {
  final List<OrgMember> options;
  const _PickAthletesDialog({required this.options});

  @override
  State<_PickAthletesDialog> createState() => _PickAthletesDialogState();
}

class _PickAthletesDialogState extends State<_PickAthletesDialog> {
  final Set<String> _picked = {};

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Agregar atletas'),
        content: SizedBox(
          width: 420,
          height: 360,
          child: ListView(children: [
            for (final a in widget.options)
              CheckboxListTile(
                value: _picked.contains(a.userId),
                onChanged: (v) => setState(() => v == true ? _picked.add(a.userId!) : _picked.remove(a.userId)),
                title: Text(a.name),
                subtitle: Text([
                  if (a.category != null && a.category!.isNotEmpty) a.category!,
                  a.teams.isEmpty ? 'sin equipo' : a.teams.join(', '),
                ].join(' · ')),
                controlAffinity: ListTileControlAffinity.leading,
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          AppButton.primary(
            onPressed: _picked.isEmpty ? null : () => Navigator.pop(context, _picked.toList()),
            child: Text(_picked.isEmpty ? 'Agregar' : 'Agregar ${_picked.length}'),
          ),
        ],
      );
}
