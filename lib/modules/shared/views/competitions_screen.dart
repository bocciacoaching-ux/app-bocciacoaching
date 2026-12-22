import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/app_messenger.dart';
import '../../../core/services/competition_service.dart';
import '../../../core/services/organization_service.dart';
import '../../../core/services/team_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _fecha(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Para abrir las competencias de una entidad (desde su módulo).
class CompetitionsArgs {
  final String orgId;
  final String orgName;
  const CompetitionsArgs({required this.orgId, required this.orgName});
}

/// Competencias (torneos): crear, convocar atletas (les llega notificación) y
/// registrar resultados, que alimentan el palmarés de cada atleta.
/// Sin [args] son las del entrenador; con [args], las de la entidad.
class CompetitionsScreen extends StatefulWidget {
  final CompetitionsArgs? args;
  const CompetitionsScreen({super.key, this.args});

  @override
  State<CompetitionsScreen> createState() => _CompetitionsScreenState();
}

class _CompetitionsScreenState extends State<CompetitionsScreen> {
  List<Competition>? _items;
  String? _error;

  String? get _orgId => widget.args?.orgId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await CompetitionService.instance.list(orgId: _orgId);
    if (!mounted) return;
    setState(() {
      _items = r.data;
      _error = r.ok ? null : r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fromEntity = widget.args != null;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      drawer: fromEntity ? null : const AppDrawer(activeRoute: AppDrawerRoute.competencias),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text(
          fromEntity ? 'Competencias · ${widget.args!.orgName}' : 'Competencias',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        backgroundColor: AppColors.primaryFill,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.emoji_events_outlined),
        label: const Text('Nueva competencia'),
      ),
      body: SafeArea(child: RefreshIndicator(onRefresh: _load, child: _body())),
    );
  }

  Widget _body() {
    if (_error != null) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [
        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
      ]);
    }
    final items = _items;
    if (items == null) return const Center(child: CircularProgressIndicator());
    if (items.isEmpty) {
      return ListView(padding: const EdgeInsets.all(AppSpace.s24), children: [
        const SizedBox(height: AppSpace.s32),
        Icon(Icons.emoji_events_outlined, size: 56, color: AppColors.iconMuted),
        const SizedBox(height: AppSpace.s12),
        Text(
          'Aún no hay competencias.\nCrea la primera y convoca a tus atletas: les llega la notificación.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm, height: 1.5),
        ),
      ]);
    }
    final upcoming = items.where((c) => c.status == 'scheduled').toList();
    final done = items.where((c) => c.status == 'done').toList();
    final cancelled = items.where((c) => c.status == 'cancelled').toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, 96),
      children: [
        if (upcoming.isNotEmpty) ...[_title('Programadas'), for (final c in upcoming) _card(c)],
        if (done.isNotEmpty) ...[_title('Realizadas'), for (final c in done) _card(c)],
        if (cancelled.isNotEmpty) ...[_title('Canceladas'), for (final c in cancelled) _card(c)],
      ],
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s12, bottom: AppSpace.s8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
              fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: 1.1, color: AppColors.primaryStrong),
        ),
      );

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: fg)),
      );

  Widget _card(Competition c) {
    final when = c.startDate == null
        ? ''
        : c.endDate != null && c.endDate != c.startDate
            ? '${_fecha(c.startDate!)} – ${_fecha(c.endDate!)}'
            : _fecha(c.startDate!);
    final (statusBg, statusFg) = switch (c.status) {
      'done' => (AppColors.successContainer, AppColors.success),
      'cancelled' => (AppColors.errorContainer, AppColors.error),
      _ => (AppColors.primaryContainer, AppColors.primaryStrong),
    };
    final medals = c.athletes.where((a) => a.medal != null && a.medal != 'participacion').length;
    final subtitleParts = [
      if (when.isNotEmpty) when,
      if ((c.location ?? '').isNotEmpty) c.location!,
      if (c.athletes.isNotEmpty)
        c.status == 'done'
            ? '${c.athletes.length} ${c.athletes.length == 1 ? 'atleta' : 'atletas'} · $medals ${medals == 1 ? 'medalla' : 'medallas'}'
            : '${c.athletes.length} ${c.athletes.length == 1 ? 'convocado' : 'convocados'}',
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name,
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _chip(competitionLevelLabel(c.level), AppColors.primaryContainer, AppColors.primaryStrong),
                if ((c.category ?? '').isNotEmpty) _chip(c.category!, AppColors.surfaceVariant, AppColors.textSecondary),
                _chip(competitionStatusLabel(c.status), statusBg, statusFg),
              ]),
              if (subtitleParts.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(subtitleParts.join(' · '),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ],
            ]),
          ),
          if (c.status != 'cancelled')
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert, color: AppColors.iconMuted),
              onSelected: (v) {
                if (v == 'edit') _edit(c);
                if (v == 'cancel') _cancel(c);
              },
              itemBuilder: (_) => [
                if (c.status == 'scheduled') const PopupMenuItem(value: 'edit', child: Text('Editar')),
                if (c.status == 'scheduled') const PopupMenuItem(value: 'cancel', child: Text('Cancelar competencia')),
              ],
            ),
        ]),
        if (c.status != 'cancelled') ...[
          const SizedBox(height: AppSpace.s8),
          Row(children: [
            if (c.status == 'scheduled') ...[
              Expanded(
                child: AppButton.secondary(
                  onPressed: () => _convoke(c),
                  size: AppButtonSize.sm,
                  color: AppColors.primaryStrong,
                  icon: const Icon(Icons.campaign_outlined, size: 18),
                  child: const Text('Convocar'),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
            ],
            Expanded(
              child: AppButton.secondary(
                onPressed: c.athletes.isEmpty ? null : () => _results(c),
                size: AppButtonSize.sm,
                color: AppColors.primaryStrong,
                icon: const Icon(Icons.military_tech_outlined, size: 18),
                child: Text(c.status == 'done' ? 'Corregir resultados' : 'Registrar resultados'),
              ),
            ),
          ]),
        ],
      ]),
    );
  }

  // ── Crear / editar ────────────────────────────────────────────────

  Future<void> _edit(Competition? c) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditDialog(competition: c, orgId: _orgId),
    );
    if (saved == true) _load();
  }

  Future<void> _cancel(Competition c) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar competencia'),
        content: Text('Se cancela "${c.name}" y a los convocados les llega el aviso. ¿Seguro?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sí, cancelar')),
        ],
      ),
    );
    if (sure != true) return;
    final r = await CompetitionService.instance.cancel(c.id);
    if (!mounted) return;
    AppMessenger.show(r.ok ? (r.message ?? 'Competencia cancelada.') : r.error!, isError: !r.ok);
    if (r.ok) _load();
  }

  // ── Convocatoria ──────────────────────────────────────────────────

  Future<void> _convoke(Competition c) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConvokeDialog(
        competition: c,
        orgId: _orgId,
        coachId: context.read<SessionProvider>().session?.userId,
      ),
    );
    if (changed == true) _load();
  }

  // ── Resultados ────────────────────────────────────────────────────

  Future<void> _results(Competition c) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _ResultsDialog(competition: c),
    );
    if (saved == true) _load();
  }
}

// ════════════════════════════════════════════════════════════════════
// Diálogo: crear / editar
// ════════════════════════════════════════════════════════════════════

class _EditDialog extends StatefulWidget {
  final Competition? competition;
  final String? orgId;
  const _EditDialog({this.competition, this.orgId});

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.competition?.name ?? '');
  late final _category = TextEditingController(text: widget.competition?.category ?? '');
  late final _location = TextEditingController(text: widget.competition?.location ?? '');
  late final _notes = TextEditingController(text: widget.competition?.notes ?? '');
  late String _level = widget.competition?.level ?? 'local';
  late String? _modality = widget.competition?.modality;
  late DateTime? _start = widget.competition?.startDate;
  late DateTime? _end = widget.competition?.endDate;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _location.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool end}) async {
    final base = (end ? _end ?? _start : _start) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now().subtract(const Duration(days: 365 * 3)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked == null || !mounted) return;
    setState(() => end ? _end = picked : _start = picked);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.length < 3) {
      setState(() => _error = 'Escribe el nombre de la competencia.');
      return;
    }
    if (_start == null) {
      setState(() => _error = 'Elige la fecha de la competencia.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await CompetitionService.instance.save(
      id: widget.competition?.id,
      name: name,
      level: _level,
      category: _category.text.trim().isEmpty ? null : _category.text.trim(),
      modality: _modality,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      startDate: _start!,
      endDate: _end,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      orgId: widget.orgId,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    AppMessenger.show(r.message ?? 'Competencia guardada.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.competition == null ? 'Nueva competencia' : 'Editar competencia'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: _name,
              autofocus: widget.competition == null,
              maxLength: 200,
              decoration: const InputDecoration(
                  labelText: 'Nombre', hintText: 'Campeonato Nacional de Boccia', border: OutlineInputBorder(), counterText: ''),
            ),
            const SizedBox(height: AppSpace.s12),
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _level,
                  decoration: const InputDecoration(labelText: 'Nivel', border: OutlineInputBorder()),
                  items: [
                    for (final l in competitionLevels)
                      DropdownMenuItem(value: l, child: Text(competitionLevelLabel(l))),
                  ],
                  onChanged: (v) => setState(() => _level = v ?? 'local'),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _modality,
                  decoration: const InputDecoration(labelText: 'Modalidad', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem<String?>(value: null, child: Text('—')),
                    DropdownMenuItem<String?>(value: 'individual', child: Text('Individual')),
                    DropdownMenuItem<String?>(value: 'parejas', child: Text('Parejas')),
                    DropdownMenuItem<String?>(value: 'equipos', child: Text('Equipos')),
                  ],
                  onChanged: (v) => setState(() => _modality = v),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.s12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _category,
                  maxLength: 20,
                  decoration: const InputDecoration(
                      labelText: 'Clasificación', hintText: 'BC1, BC2…', border: OutlineInputBorder(), counterText: ''),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: TextField(
                  controller: _location,
                  maxLength: 150,
                  decoration: const InputDecoration(
                      labelText: 'Sede', hintText: 'Bogotá', border: OutlineInputBorder(), counterText: ''),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.s12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(end: false),
                  icon: const Icon(Icons.event, size: 18),
                  label: Text(_start == null ? 'Fecha *' : _fecha(_start!)),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pickDate(end: true),
                  icon: const Icon(Icons.event_available, size: 18),
                  label: Text(_end == null ? 'Termina (opcional)' : _fecha(_end!)),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: _notes,
              minLines: 2,
              maxLines: 4,
              maxLength: 1000,
              decoration: const InputDecoration(
                  labelText: 'Notas (opcional)', border: OutlineInputBorder(), alignLabelWithHint: true, counterText: ''),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpace.s8),
              Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        AppButton.primary(
          onPressed: _saving ? null : _save,
          loading: _saving,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// Diálogo: convocar atletas
// ════════════════════════════════════════════════════════════════════

class _ConvokeDialog extends StatefulWidget {
  final Competition competition;
  final String? orgId;
  final String? coachId;
  const _ConvokeDialog({required this.competition, this.orgId, this.coachId});

  @override
  State<_ConvokeDialog> createState() => _ConvokeDialogState();
}

class _ConvokeDialogState extends State<_ConvokeDialog> {
  List<({String id, String name})>? _candidates;
  final Set<String> _picked = {};
  late final Set<String> _convoked = widget.competition.athletes.map((a) => a.athleteId).toSet();
  bool _sending = false;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  Future<void> _loadCandidates() async {
    try {
      final byId = <String, String>{};
      if (widget.orgId != null) {
        final r = await OrganizationService.instance.members(widget.orgId!);
        for (final m in r.data ?? const <OrgMember>[]) {
          if (m.role == 'athlete' && m.status == 'active' && (m.userId ?? '').isNotEmpty) byId[m.userId!] = m.name;
        }
      } else if (widget.coachId != null) {
        final teams = await TeamService().getTeamsForUser(coachId: widget.coachId!) ?? const [];
        for (final t in teams) {
          final members = await TeamService()
                  .getUsersForTeam(teamId: t.teamId, rolId: AppConstants.roleAthleteId) ??
              const [];
          for (final m in members) {
            byId[m.userId] = '${m.firstName} ${m.lastName}'.trim();
          }
        }
      }
      if (!mounted) return;
      final list = byId.entries.map((e) => (id: e.key, name: e.value)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() => _candidates = list);
    } catch (_) {
      if (mounted) setState(() => _candidates = const []);
    }
  }

  Future<void> _send() async {
    if (_picked.isEmpty) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final r = await CompetitionService.instance.convoke(widget.competition.id, _picked.toList());
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _sending = false;
        _error = r.error;
      });
      return;
    }
    AppMessenger.show(r.message ?? 'Convocatoria enviada.');
    Navigator.pop(context, true);
  }

  Future<void> _remove(String athleteId, String name) async {
    final r = await CompetitionService.instance.removeAthlete(widget.competition.id, athleteId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _error = r.error);
      return;
    }
    setState(() {
      _convoked.remove(athleteId);
      _changed = true;
    });
    AppMessenger.show('$name ya no está en la convocatoria.');
  }

  @override
  Widget build(BuildContext context) {
    final candidates = _candidates;
    return AlertDialog(
      title: Text('Convocar · ${widget.competition.name}'),
      content: SizedBox(
        width: 440,
        child: candidates == null
            ? const Padding(padding: EdgeInsets.all(AppSpace.s24), child: Center(child: CircularProgressIndicator()))
            : candidates.isEmpty
                ? Text('No tienes atletas para convocar todavía.',
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary))
                : SizedBox(
                    height: 380,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('Al convocar, a cada atleta le llega la notificación con la fecha y la sede.',
                          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                      const SizedBox(height: AppSpace.s8),
                      Expanded(
                        child: ListView(children: [
                          for (final a in candidates)
                            _convoked.contains(a.id)
                                ? ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(Icons.check_circle, color: AppColors.success, size: 22),
                                    title: Text(a.name, style: TextStyle(fontSize: AppType.bodySm)),
                                    subtitle: Text('Convocado', style: TextStyle(fontSize: AppType.caption)),
                                    trailing: IconButton(
                                      icon: Icon(Icons.close, size: 18, color: AppColors.iconMuted),
                                      tooltip: 'Quitar de la convocatoria',
                                      onPressed: _sending ? null : () => _remove(a.id, a.name),
                                    ),
                                  )
                                : CheckboxListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    controlAffinity: ListTileControlAffinity.leading,
                                    value: _picked.contains(a.id),
                                    title: Text(a.name, style: TextStyle(fontSize: AppType.bodySm)),
                                    onChanged: _sending
                                        ? null
                                        : (v) => setState(() => v == true ? _picked.add(a.id) : _picked.remove(a.id)),
                                  ),
                        ]),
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
        TextButton(
            onPressed: _sending ? null : () => Navigator.pop(context, _changed), child: const Text('Cerrar')),
        AppButton.primary(
          onPressed: _sending || _picked.isEmpty ? null : _send,
          loading: _sending,
          child: Text(_picked.isEmpty ? 'Convocar' : 'Convocar (${_picked.length})'),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// Diálogo: registrar resultados
// ════════════════════════════════════════════════════════════════════

class _ResultsDialog extends StatefulWidget {
  final Competition competition;
  const _ResultsDialog({required this.competition});

  @override
  State<_ResultsDialog> createState() => _ResultsDialogState();
}

class _ResultsDialogState extends State<_ResultsDialog> {
  late final Map<String, String> _medal = {
    for (final a in widget.competition.athletes) a.athleteId: a.medal ?? 'participacion',
  };
  late final Map<String, TextEditingController> _position = {
    for (final a in widget.competition.athletes)
      a.athleteId: TextEditingController(text: a.position?.toString() ?? ''),
  };
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _position.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final r = await CompetitionService.instance.saveResults(widget.competition.id, [
      for (final a in widget.competition.athletes)
        (
          athleteId: a.athleteId,
          medal: _medal[a.athleteId] ?? 'participacion',
          position: int.tryParse(_position[a.athleteId]?.text.trim() ?? ''),
        ),
    ]);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _saving = false;
        _error = r.error;
      });
      return;
    }
    AppMessenger.show(r.message ?? 'Resultados registrados en el palmarés.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Resultados · ${widget.competition.name}'),
      content: SizedBox(
        width: 460,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text('Cada resultado queda en el palmarés del atleta y se le avisa.',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s8),
          Flexible(
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final a in widget.competition.athletes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s8),
                    child: Row(children: [
                      Expanded(
                        flex: 5,
                        child: Text(a.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary)),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        flex: 5,
                        child: DropdownButtonFormField<String>(
                          initialValue: _medal[a.athleteId],
                          isDense: true,
                          decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                          items: const [
                            DropdownMenuItem(value: 'oro', child: Text('Oro')),
                            DropdownMenuItem(value: 'plata', child: Text('Plata')),
                            DropdownMenuItem(value: 'bronce', child: Text('Bronce')),
                            DropdownMenuItem(value: 'participacion', child: Text('Participación')),
                          ],
                          onChanged: (v) => setState(() => _medal[a.athleteId] = v ?? 'participacion'),
                        ),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      SizedBox(
                        width: 72,
                        child: TextField(
                          controller: _position[a.athleteId],
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                              labelText: 'Puesto', border: OutlineInputBorder(), isDense: true),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s4),
              child: Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        AppButton.primary(
          onPressed: _saving ? null : _save,
          loading: _saving,
          child: const Text('Guardar resultados'),
        ),
      ],
    );
  }
}
