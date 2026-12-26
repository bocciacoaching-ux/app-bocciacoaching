import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../core/services/team_macrocycle_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/team_macrocycle.dart';
import '../../../data/models/team_member.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../services/team_macrocycle_excel_export.dart';
import '../widgets/macrocycle_style.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../shared/widgets/date_range_pick.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

// ════════════════════════════════════════════════════════════════════
// LISTA
// ════════════════════════════════════════════════════════════════════

/// Macrociclos generales del equipo seleccionado.
class TeamMacrocycleListScreen extends StatefulWidget {
  const TeamMacrocycleListScreen({super.key});

  @override
  State<TeamMacrocycleListScreen> createState() => _TeamMacrocycleListScreenState();
}

class _TeamMacrocycleListScreenState extends State<TeamMacrocycleListScreen> {
  final _service = TeamMacrocycleService.instance;
  List<TeamMacrocycleSummary> _items = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final team = context.read<TeamProvider>().selectedTeam;
    if (team == null) {
      setState(() {
        _loading = false;
        _error = 'teamMacrocycle.seleccionaEquipo'.tr;
      });
      return;
    }
    setState(() => _loading = true);
    final r = await _service.list(team.teamId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = r.error;
      _items = r.data ?? const [];
    });
  }

  Future<void> _open({String? id}) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TeamMacrocycleEditorScreen(id: id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final team = context.watch<TeamProvider>().selectedTeam;
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('teamMacrocycle.macrocicloGeneral'.tr, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      floatingActionButton: team == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _open(),
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.white,
              icon: const Icon(Symbols.add_rounded),
              label: Text('teamMacrocycle.nuevo'.tr),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 96),
          children: [
            ResponsiveUtils.constrainedContainer(
              maxWidth: 900,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                MacroHeader(
                  title: team?.nameTeam ?? 'teamMacrocycle.equipo'.tr,
                  subtitle: 'teamMacrocycle.calendarioTemporadaConAtletas'.tr,
                  icon: Symbols.calendar_view_month_rounded,
                ),
                const SizedBox(height: AppSpace.s16),
                if (_loading)
                  const Padding(padding: EdgeInsets.all(AppSpace.s40), child: Center(child: CircularProgressIndicator()))
                else if (_error != null)
                  Text(_error!, style: TextStyle(color: AppColors.error))
                else if (_items.isEmpty)
                  MacroCard(
                    child: Column(children: [
                      Icon(Symbols.event_note_rounded, size: 48, color: AppColors.iconMuted),
                      const SizedBox(height: AppSpace.s8),
                      Text('teamMacrocycle.aunNoHayMacrociclo'.tr,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                      const SizedBox(height: AppSpace.s4),
                      Text(
                        'teamMacrocycle.creaCalendarioEquipoCon'.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      AppButton.primary(onPressed: () => _open(), icon: const Icon(Symbols.add_rounded), child: Text('teamMacrocycle.crear'.tr)),
                    ]),
                  )
                else
                  for (final m in _items)
                    MacroCard(
                      margin: const EdgeInsets.only(bottom: AppSpace.s8),
                      onTap: () => _open(id: m.id),
                      child: Row(children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
                          child: Icon(Symbols.calendar_view_month_rounded, color: AppColors.primary),
                        ),
                        const SizedBox(width: AppSpace.s12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(m.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
                            Text(MacroStyle.range(m.startDate, m.endDate),
                                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                            const SizedBox(height: AppSpace.s6),
                            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
                              MacroTag(label: 'teamMacrocycle.atletas'.trParams({'a': '${m.athleteCount}'}), color: AppColors.primary, icon: Symbols.groups_rounded),
                              MacroTag(label: 'teamMacrocycle.eventos'.trParams({'a': '${m.eventCount}'}), color: AppColors.chart2, icon: Symbols.event_rounded),
                              MacroTag(
                                label: m.generatedCount == 0 ? 'teamMacrocycle.sinGenerar'.tr : 'teamMacrocycle.generados'.trParams({'a': '${m.generatedCount}'}),
                                color: m.generatedCount == 0 ? AppColors.warning : AppColors.success,
                                icon: Symbols.account_tree_rounded,
                              ),
                            ]),
                          ]),
                        ),
                        Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
                      ]),
                    ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
// EDITOR
// ════════════════════════════════════════════════════════════════════

class TeamMacrocycleEditorScreen extends StatefulWidget {
  /// null = nuevo.
  final String? id;
  const TeamMacrocycleEditorScreen({super.key, this.id});

  @override
  State<TeamMacrocycleEditorScreen> createState() => _TeamMacrocycleEditorScreenState();
}

class _TeamMacrocycleEditorScreenState extends State<TeamMacrocycleEditorScreen> {
  final _service = TeamMacrocycleService.instance;
  final _nameCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _id;
  DateTime _start = _monday(DateTime.now());
  DateTime _end = _monday(DateTime.now()).add(const Duration(days: 7 * 40 - 1));
  final Set<String> _athletes = {};
  List<TeamMacroEvent> _events = [];
  Map<String, TeamMacroAthlete> _generated = const {};
  DateTime? _generatedAt;

  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  int _tab = 0;
  EventLevel? _levelFilter;
  String? _athleteFilter;

  static DateTime _monday(DateTime d) => DateTime(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));

  @override
  void initState() {
    super.initState();
    _id = widget.id;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  List<TeamMember> get _members => context.read<TeamProvider>().members;

  String _nameOf(String id) {
    for (final m in _members) {
      if (m.userId == id) return m.fullName.trim();
    }
    return _generated[id]?.name ?? 'bc.atleta'.tr;
  }

  Future<void> _load() async {
    final teams = context.read<TeamProvider>();
    if (teams.members.isEmpty && teams.selectedTeam != null) {
      await teams.fetchMembers(teams.selectedTeam!.teamId);
    }
    if (_id == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _nameCtrl.text = 'tm.temporada'.trParams({'a': '${DateTime.now().year}'});
        _athletes.addAll(teams.members.map((m) => m.userId));
        _dirty = true;
      });
      return;
    }
    final r = await _service.get(_id!);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.data != null) _apply(r.data!);
    });
    if (r.error != null && mounted) showMacroSnack(context, r.error!, error: true);
  }

  void _apply(TeamMacrocycle m) {
    _id = m.id;
    _nameCtrl.text = m.name;
    _notesCtrl.text = m.notes ?? '';
    _start = m.startDate;
    _end = m.endDate;
    _athletes
      ..clear()
      ..addAll(m.athletes.map((a) => a.athleteId));
    _events = List.of(m.events);
    _generated = {for (final a in m.athletes) a.athleteId: a};
    _generatedAt = m.generatedAt;
    _dirty = false;
  }

  void _changed(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  TeamMacrocycle _current() => TeamMacrocycle(
        id: _id,
        teamId: context.read<TeamProvider>().selectedTeam?.teamId ?? '',
        name: _nameCtrl.text.trim(),
        startDate: _start,
        endDate: _end,
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
        events: _events,
      );

  Future<bool> _save({bool quiet = false}) async {
    if (_nameCtrl.text.trim().isEmpty) {
      showMacroSnack(context, 'teamMacrocycle.escribeNombreMacrocicloGeneral'.tr, error: true);
      return false;
    }
    if (_athletes.isEmpty) {
      showMacroSnack(context, 'teamMacrocycle.seleccionaMenosAtleta'.tr, error: true);
      return false;
    }
    setState(() => _saving = true);
    final r = await _service.save(_current(), _athletes.toList());
    if (!mounted) return false;
    setState(() {
      _saving = false;
      if (r.data != null) _apply(r.data!);
    });
    if (r.error != null || !quiet) showMacroSnack(context, r.error ?? r.message ?? 'tm.guardado'.tr, error: r.error != null);
    return r.error == null;
  }

  Future<void> _generate() async {
    if (_dirty || _id == null) {
      if (!await _save(quiet: true)) return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('teamMacrocycle.generarMacrociclosIndividuales'.tr),
        content: Text(
          'teamMacrocycle.crearaMacrocicloCadaUno'.trParams({'a': '${_athletes.length}'}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text('teamMacrocycle.generar'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    final r = await _service.generate(_id!);
    if (!mounted) return;
    setState(() => _saving = false);
    if (r.data == null) {
      showMacroSnack(context, r.error ?? 'teamMacrocycle.noPudoGenerar'.tr, error: true);
      return;
    }
    await _showResult(r.data!, r.message);
    final fresh = await _service.get(_id!);
    if (mounted && fresh.data != null) setState(() => _apply(fresh.data!));
  }

  Future<void> _showResult(TeamMacroGenerateResult result, String? message) {
    Color colorOf(String a) => switch (a) {
          'creado' => AppColors.success,
          'actualizado' => AppColors.primary,
          'omitido' => AppColors.error,
          _ => AppColors.iconMuted,
        };
    String labelOf(String a) => switch (a) {
          'creado' => 'tm.creado'.tr,
          'actualizado' => 'tm.actualizado'.tr,
          'omitido' => 'tm.omitido'.tr,
          _ => 'teamMacrocycle.sinCambios'.tr,
        };
    return showAppModal<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20),
            children: [
              Text('teamMacrocycle.macrociclosGenerados'.tr, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
              if (message != null) Text(message, style: TextStyle(color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s12),
              for (final i in result.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: UserAvatar(image: null, name: i.athleteName, radius: 18),
                  title: Text(i.athleteName),
                  subtitle: Text(i.message),
                  trailing: MacroTag(label: labelOf(i.action), color: colorOf(i.action)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmLeave() async {
    if (!_dirty || _id == null && _events.isEmpty) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('communityProfileEdit.cambiosSinGuardar'.tr),
        content: Text('teamMacrocycle.salirSinGuardarMacrociclo'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('communityProfileEdit.seguirEditando'.tr)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('changePassword.salir'.tr)),
        ],
      ),
    );
    return leave == true;
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) Navigator.of(context).pop();
      },
      child: AppScaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: AppElevation.none,
          title: Text(_id == null ? 'teamMacrocycle.nuevoMacrocicloGeneral'.tr : 'teamMacrocycle.macrocicloGeneral'.tr,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
          actions: [
            IconButton(
              tooltip: 'teamMacrocycle.exportarExcel'.tr,
              icon: Icon(Symbols.table_view_rounded, color: AppColors.primary),
              onPressed: _loading || _saving ? null : _exportExcel,
            ),
            if (_id != null)
              IconButton(
                tooltip: 'privacySecurity.eliminar'.tr,
                icon: Icon(Symbols.delete_outline_rounded, color: AppColors.error),
                onPressed: _delete,
              ),
          ],
        ),
        bottomNavigationBar: _loading ? null : _bottomBar(),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppSpace.s16),
                children: [
                  ResponsiveUtils.constrainedContainer(
                    maxWidth: 1100,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _headerCard(),
                      const SizedBox(height: AppSpace.s12),
                      _athletesCard(),
                      const SizedBox(height: AppSpace.s12),
                      _levelSummary(),
                      const SizedBox(height: AppSpace.s12),
                      SegmentedButton<int>(
                        segments: [
                          ButtonSegment(value: 0, icon: Icon(Symbols.calendar_month_rounded), label: Text('teamMacrocycle.calendario'.tr)),
                          ButtonSegment(value: 1, icon: Icon(Symbols.grid_on_rounded), label: Text('teamMacrocycle.atletasPorEvento'.tr)),
                        ],
                        selected: {_tab},
                        showSelectedIcon: false,
                        onSelectionChanged: (v) => setState(() => _tab = v.first),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      if (_tab == 0) _calendar() else _matrix(),
                      const SizedBox(height: AppSpace.s24),
                    ]),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _bottomBar() {
    final pending = _generated.values.where((a) => !a.generated).length;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              _dirty
                  ? 'communityProfileEdit.cambiosSinGuardar'.tr
                  : _generatedAt == null
                      ? 'teamMacrocycle.aunNoGeneranMacrociclos'.tr
                      : pending > 0
                          ? 'teamMacrocycle.atletasSinMacrocicloGenerado'.trParams({'a': '$pending'})
                          : 'teamMacrocycle.generado'.trParams({'a': '${MacroStyle.dateYear(_generatedAt!.toLocal())}'}),
              style: TextStyle(fontSize: AppType.label, color: _dirty ? AppColors.warning : AppColors.textSecondary),
            ),
          ),
          AppButton.secondary(onPressed: _saving || !_dirty ? null : () => _save(), child: Text('comun.guardar'.tr)),
          const SizedBox(width: AppSpace.s8),
          AppButton.primary(onPressed: _saving ? null : _generate, icon: _saving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Symbols.account_tree_rounded, size: 18), child: Text('teamMacrocycle.generar'.tr)),
        ]),
      ),
    );
  }

  /// Exporta el macrociclo general (tal como está en pantalla) a Excel.
  Future<void> _exportExcel() async {
    if (_events.isEmpty) {
      showMacroSnack(context, 'teamMacrocycle.agregaMenosEventoPara'.tr, error: true);
      return;
    }
    final teamName = context.read<TeamProvider>().selectedTeam?.nameTeam;
    final coachName = context.read<SessionProvider>().session?.fullName;
    final macro = _current();
    final athletes = [for (final id in _athletes) TeamMacroExportAthlete(id, _nameOf(id))];

    setState(() => _saving = true);
    TeamMacroExportResult result;
    try {
      result = await TeamMacrocycleExcelExport.export(macro, athletes: athletes, teamName: teamName, coachName: coachName);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMacroSnack(context, 'teamMacrocycle.noPudoGenerarExcel'.trParams({'a': '$e'}), error: true);
      }
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    if (result.downloadedInBrowser) {
      showMacroSnack(context, 'mea.descargando'.trParams({'a': result.fileName}), success: true);
      return;
    }
    final path = result.filePath!;
    await showAppModal<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Symbols.table_view_rounded, color: AppColors.primary, size: 32),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('teamMacrocycle.excelListo'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
                  Text(result.fileName, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpace.s16),
            Row(children: [
              Expanded(
                child: AppButton.secondary(onPressed: () async {
                    Navigator.pop(ctx);
                    final opened = await openReportFile(path);
                    if (!opened && mounted) {
                      showMacroSnack(context, 'teamMacrocycle.noHayAplicacionPara'.tr);
                    }
                  }, icon: const Icon(Symbols.open_in_new_rounded, size: 18), child: Text('hx.abrir'.tr)),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: AppButton.primary(onPressed: () async {
                    Navigator.pop(ctx);
                    await shareReportFile(
                      path,
                      mimeType: TeamMacrocycleExcelExport.xlsxMimeType,
                      subject: 'tm.asunto'.trParams({'a': macro.name}),
                      text: 'teamMacrocycle.calendarioGeneral'.trParams({'a': '${MacroStyle.range(macro.startDate, macro.endDate)}'}),
                    );
                  }, icon: const Icon(Symbols.share_rounded, size: 18), child: Text('hx.compartir'.tr)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('teamMacrocycle.eliminarMacrocicloGeneral'.tr),
        content: Text('teamMacrocycle.macrociclosIndividualesAtletasCo'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('privacySecurity.eliminar'.tr, style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await _service.delete(_id!);
    if (!mounted) return;
    showMacroSnack(context, r.error ?? r.message ?? 'tm.eliminado'.tr, error: r.error != null);
    if (r.error == null) {
      _dirty = false;
      Navigator.of(context).pop();
    }
  }

  // ── Datos generales ───────────────────────────────────────────────

  Widget _headerCard() {
    // Inicio y fin en un solo calendario de rango (lo abren ambos botones).
    Future<void> pick(bool start) async {
      final range = await pickDateRange(
        context,
        start: _start,
        end: _end,
        firstDate: DateTime(DateTime.now().year - 2),
        lastDate: DateTime(DateTime.now().year + 3, 12, 31),
        helpText: 'teamMacrocycle.inicioFinMacrociclo'.tr,
      );
      if (range == null) return;
      _changed(() {
        _start = _monday(range.start);
        _end = range.end.isAfter(_start) ? range.end : _start.add(const Duration(days: 6));
      });
    }

    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: _nameCtrl,
          onChanged: (_) => setState(() => _dirty = true),
          style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold),
          decoration: InputDecoration(labelText: 'comp.nombre'.tr, hintText: 'teamMacrocycle.ejTemporada2027'.tr),
        ),
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Expanded(child: _dateTile('tm.inicioLunes'.tr, _start, () => pick(true))),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: _dateTile('tmx.fin'.tr, _end, () => pick(false))),
        ]),
        const SizedBox(height: AppSpace.s8),
        TextField(
          controller: _notesCtrl,
          onChanged: (_) => setState(() => _dirty = true),
          maxLines: 2,
          decoration: InputDecoration(labelText: 'comp.notas'.tr),
        ),
      ]),
    );
  }

  Widget _dateTile(String label, DateTime d, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(children: [
            Icon(Symbols.event_rounded, size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                Text(MacroStyle.dateYear(d), style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
        ),
      );

  // ── Atletas ───────────────────────────────────────────────────────

  Widget _athletesCard() {
    final members = context.watch<TeamProvider>().members;
    final all = members.isNotEmpty && members.every((m) => _athletes.contains(m.userId));
    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MacroSectionTitle(
          title: 'teamMacrocycle.atletas2'.trParams({'a': '${_athletes.length}'}),
          icon: Symbols.groups_rounded,
          trailing: TextButton(
            onPressed: () => _changed(() {
              if (all) {
                _athletes.clear();
              } else {
                _athletes.addAll(members.map((m) => m.userId));
              }
            }),
            child: Text(all ? 'teamMacrocycle.ninguno'.tr : 'tk.filTodos'.tr),
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        if (members.isEmpty)
          Text('teamMacrocycle.equipoNoTieneAtletas'.tr, style: TextStyle(color: AppColors.textSecondary))
        else
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (final m in members)
              FilterChip(
                avatar: UserAvatar(name: m.fullName, image: m.image, radius: 11),
                label: Text(m.fullName.trim()),
                selected: _athletes.contains(m.userId),
                onSelected: (sel) => _changed(() => sel ? _athletes.add(m.userId) : _athletes.remove(m.userId)),
                tooltip: _generated[m.userId]?.generated == true ? 'teamMacrocycle.macrocicloGenerado'.tr : null,
              ),
          ]),
      ]),
    );
  }

  // ── Resumen por alcance ───────────────────────────────────────────

  Widget _levelSummary() {
    int count(EventLevel? l) => _events.where((e) => e.level == l).length;
    return Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
      ChoiceChip(
        label: Text('teamMacrocycle.todos'.trParams({'a': '${_events.length}'})),
        selected: _levelFilter == null,
        onSelected: (_) => setState(() => _levelFilter = null),
      ),
      for (final l in EventLevel.values)
        ChoiceChip(
          avatar: Icon(MacroStyle.levelIcon(l), size: 16, color: _levelFilter == l ? AppColors.white : MacroStyle.level(l)),
          label: Text('${l.label} (${count(l)})'),
          selected: _levelFilter == l,
          showCheckmark: false,
          selectedColor: MacroStyle.level(l),
          labelStyle: TextStyle(color: _levelFilter == l ? AppColors.white : MacroStyle.level(l), fontWeight: FontWeight.w600),
          onSelected: (sel) => setState(() => _levelFilter = sel ? l : null),
        ),
      if (_athletes.isNotEmpty)
        DropdownButton<String?>(
          value: _athleteFilter != null && _athletes.contains(_athleteFilter) ? _athleteFilter : null,
          hint: Text('sa.todosAtletas'.tr),
          underline: const SizedBox.shrink(),
          items: [
            DropdownMenuItem<String?>(value: null, child: Text('sa.todosAtletas'.tr)),
            for (final id in _athletes) DropdownMenuItem<String?>(value: id, child: Text(_nameOf(id))),
          ],
          onChanged: (v) => setState(() => _athleteFilter = v),
        ),
    ]);
  }

  List<TeamMacroEvent> get _visibleEvents => _events
      .where((e) => _levelFilter == null || e.level == _levelFilter)
      .where((e) => _athleteFilter == null || e.includes(_athleteFilter!))
      .toList();

  // ── Calendario por meses ──────────────────────────────────────────

  Widget _calendar() {
    final events = _visibleEvents;
    final months = <DateTime>[];
    var m = DateTime(_start.year, _start.month);
    while (!m.isAfter(DateTime(_end.year, _end.month))) {
      months.add(m);
      m = DateTime(m.year, m.month + 1);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Vista anual: un punto por evento en su mes, con el color de su alcance.
      MacroCard(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final month in months)
              Container(
                width: 64,
                margin: const EdgeInsets.only(right: AppSpace.s4),
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Column(children: [
                  Text(_monthShort(month),
                      style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s4),
                  Wrap(spacing: AppSpace.s2, runSpacing: AppSpace.s2, alignment: WrapAlignment.center, children: [
                    for (final e in events.where((e) => _inMonth(e, month)))
                      Tooltip(
                        message: e.name,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: e.level == null ? MacroStyle.event(e.type) : MacroStyle.level(e.level!),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ]),
                ]),
              ),
          ]),
        ),
      ),
      const SizedBox(height: AppSpace.s12),
      Row(children: [
        Expanded(
          child: Text('teamMacrocycle.eventos'.trParams({'a': '${events.length}'}),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
        ),
        AppButton.secondary(
          onPressed: () => _eventDialog(),
          size: AppButtonSize.sm,
          icon: const Icon(Symbols.add_rounded),
          child: Text('ic.tipoEvento'.tr),
        ),
      ]),
      const SizedBox(height: AppSpace.s8),
      if (events.isEmpty)
        Padding(
          padding: EdgeInsets.all(AppSpace.s24),
          child: Text('teamMacrocycle.sinEventosAgregaCompetencias'.tr,
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
        ),
      for (final month in months)
        if (events.any((e) => _inMonth(e, month) && e.startDate.month == month.month && e.startDate.year == month.year)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s12, AppSpace.s4, AppSpace.s6),
            child: Text(_monthLong(month),
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
          ),
          for (final e in events.where((e) => e.startDate.month == month.month && e.startDate.year == month.year))
            _eventCard(e),
        ],
    ]);
  }

  bool _inMonth(TeamMacroEvent e, DateTime month) {
    final first = month;
    final last = DateTime(month.year, month.month + 1, 0);
    return !e.endDate.isBefore(first) && !e.startDate.isAfter(last);
  }

  Widget _eventCard(TeamMacroEvent e) {
    final color = e.level == null ? MacroStyle.event(e.type) : MacroStyle.level(e.level!);
    final ids = e.allAthletes ? _athletes.toList() : e.athleteIds.where(_athletes.contains).toList();
    return MacroCard(
      accent: color,
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s8, AppSpace.s12),
      onTap: () => _eventDialog(event: e),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Column(children: [
            Text('${e.startDate.day}', style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900, color: color)),
            Text(_monthShort(e.startDate), style: TextStyle(fontSize: AppType.caption, color: color, fontWeight: FontWeight.w600)),
          ]),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
              MacroTag(label: e.type.label, color: MacroStyle.event(e.type), icon: MacroStyle.eventIcon(e.type)),
              EventLevelTag(e.level),
            ]),
            const SizedBox(height: AppSpace.s4),
            Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
            Text(
              [
                MacroStyle.range(e.startDate, e.endDate),
                '${e.durationDays} ${e.durationDays == 1 ? 'día' : 'días'}',
                if ((e.location ?? '').isNotEmpty) e.location!,
              ].join(' · '),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              Icon(Symbols.groups_rounded, size: 16, color: AppColors.iconMuted),
              const SizedBox(width: AppSpace.s6),
              Text(e.allAthletes ? 'teamMacrocycle.todos'.trParams({'a': '${ids.length}'}) : 'teamMacrocycle.atletas'.trParams({'a': '${ids.length}'}),
                  style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: AppSpace.s6),
            Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
              for (final id in ids.take(12))
                Chip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  avatar: UserAvatar(image: null, name: _nameOf(id), radius: 10),
                  label: Text(_nameOf(id).split(' ').first, style: const TextStyle(fontSize: AppType.caption)),
                ),
              if (ids.length > 12) Chip(label: Text('+${ids.length - 12}')),
            ]),
          ]),
        ),
        Icon(Symbols.edit_rounded, size: 18, color: AppColors.iconMuted),
      ]),
    );
  }

  // ── Matriz atletas × eventos ──────────────────────────────────────

  Widget _matrix() {
    final events = _visibleEvents;
    final athletes = _athletes.toList()..sort((a, b) => _nameOf(a).compareTo(_nameOf(b)));
    if (events.isEmpty || athletes.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(AppSpace.s24),
        child: Text('teamMacrocycle.agregaAtletasEventosPara'.tr,
            textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
      );
    }

    void toggle(TeamMacroEvent e, String athleteId) {
      final current = e.allAthletes ? _athletes.toList() : e.athleteIds.where(_athletes.contains).toList();
      final next = current.contains(athleteId)
          ? (current..remove(athleteId))
          : (current..add(athleteId));
      // Si quedan todos, se guarda como "todos" (vacío).
      final value = next.length == _athletes.length ? <String>[] : next;
      _changed(() => _events = [for (final x in _events) identical(x, e) ? x.copyWith(athleteIds: value) : x]);
    }

    const nameWidth = 150.0;
    const cellWidth = 64.0;
    return MacroCard(
      padding: const EdgeInsets.all(AppSpace.s8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            const SizedBox(width: nameWidth),
            for (final e in events)
              SizedBox(
                width: cellWidth,
                child: Tooltip(
                  message: '${e.name}\n${MacroStyle.range(e.startDate, e.endDate)}',
                  child: Column(children: [
                    Container(
                      height: 4,
                      margin: const EdgeInsets.symmetric(horizontal: AppSpace.s6),
                      color: e.level == null ? MacroStyle.event(e.type) : MacroStyle.level(e.level!),
                    ),
                    const SizedBox(height: AppSpace.s4),
                    Text(e.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700)),
                    Text(MacroStyle.date(e.startDate),
                        style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ]),
                ),
              ),
          ]),
          const Divider(height: 12),
          for (final a in athletes)
            Row(children: [
              SizedBox(
                width: nameWidth,
                child: Row(children: [
                  UserAvatar(image: null, name: _nameOf(a), radius: 13),
                  const SizedBox(width: AppSpace.s6),
                  Expanded(
                    child: Text(_nameOf(a), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.label)),
                  ),
                ]),
              ),
              for (final e in events)
                SizedBox(
                  width: cellWidth,
                  child: Checkbox(
                    value: e.includes(a),
                    activeColor: e.level == null ? MacroStyle.event(e.type) : MacroStyle.level(e.level!),
                    onChanged: (_) => toggle(e, a),
                  ),
                ),
            ]),
          const Divider(height: 12),
          Row(children: [
            SizedBox(width: nameWidth, child: Text('st.total'.tr, style: TextStyle(fontWeight: FontWeight.bold))),
            for (final e in events)
              SizedBox(
                width: cellWidth,
                child: Text(
                  '${athletes.where(e.includes).length}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  // ── Diálogo de evento ─────────────────────────────────────────────

  void _eventDialog({TeamMacroEvent? event}) {
    final nameCtrl = TextEditingController(text: event?.name ?? '');
    final locationCtrl = TextEditingController(text: event?.location ?? '');
    // Ciudad del catálogo (DIVIPOLA / ISO 3166).
    String? placeCode = event?.placeCode;
    String? placeName;
    final notesCtrl = TextEditingController(text: event?.notes ?? '');
    var type = event?.type ?? EventType.competencia;
    EventLevel? level = event?.level;
    DateTime? start = event?.startDate;
    DateTime? end = event?.endDate;
    var all = event?.allAthletes ?? true;
    final selected = <String>{...?event?.athleteIds.where(_athletes.contains)};
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          // Inicio y fin del evento en un solo calendario de rango (dentro del macrociclo).
          Future<void> pickEventRange() async {
            final range = await pickDateRange(
              ctx,
              start: start != null ? _clamp(start!) : null,
              end: end != null ? _clamp(end!) : null,
              firstDate: _start,
              lastDate: _end,
              helpText: 'teamMacrocycle.fechasEvento'.tr,
            );
            if (range == null) return;
            setD(() {
              start = range.start;
              end = range.end;
            });
          }

          return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          title: Text(event == null ? 'teamMacrocycle.nuevoEvento'.tr : 'teamMacrocycle.editarEvento'.tr),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                  for (final t in EventType.values)
                    ChoiceChip(
                      avatar: Icon(MacroStyle.eventIcon(t), size: 16, color: t == type ? AppColors.white : MacroStyle.event(t)),
                      label: Text(t.label),
                      selected: t == type,
                      showCheckmark: false,
                      selectedColor: MacroStyle.event(t),
                      labelStyle: TextStyle(
                          fontSize: AppType.label, fontWeight: FontWeight.w600, color: t == type ? AppColors.white : MacroStyle.event(t)),
                      onSelected: (_) => setD(() => type = t),
                    ),
                ]),
                const SizedBox(height: AppSpace.s12),
                EventLevelPicker(value: level, onChanged: (v) => setD(() => level = v)),
                const SizedBox(height: AppSpace.s12),
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(labelText: 'teamMacrocycle.nombreEvento'.tr, hintText: 'teamMacrocycle.ejCampeonatoNacional'.tr),
                ),
                const SizedBox(height: AppSpace.s8),
                PlaceSearchField(
                  initialCode: placeCode,
                  label: 'teamMacrocycle.ciudadOpcional'.tr,
                  decoration: (label, icon, {hint}) => InputDecoration(labelText: label, hintText: hint, prefixIcon: Icon(icon)),
                  onChanged: (p) {
                    placeCode = p?.placeCode;
                    placeName = p?.display;
                  },
                ),
                const SizedBox(height: AppSpace.s8),
                TextField(
                  controller: locationCtrl,
                  decoration: InputDecoration(labelText: 'teamMacrocycle.sedeEscenarioOpcional'.tr, hintText: 'teamMacrocycle.ejColiseoSalitre'.tr),
                ),
                const SizedBox(height: AppSpace.s8),
                TextField(controller: notesCtrl, maxLines: 2, decoration: InputDecoration(labelText: 'comp.notas'.tr)),
                const SizedBox(height: AppSpace.s12),
                Row(children: [
                  Expanded(
                    child: _dateTile('tmx.inicio'.tr, start ?? _start, pickEventRange),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: _dateTile('tmx.fin'.tr, end ?? start ?? _start, pickEventRange),
                  ),
                ]),
                const SizedBox(height: AppSpace.s12),
                Row(children: [
                  Expanded(
                    child: Text('teamMacrocycle.atletasVan'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Text('tk.filTodos'.tr, style: TextStyle(fontSize: AppType.label)),
                  Switch(value: all, onChanged: (v) => setD(() => all = v)),
                ]),
                if (!all)
                  Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                    for (final id in _athletes)
                      FilterChip(
                        avatar: UserAvatar(image: null, name: _nameOf(id), radius: 11),
                        label: Text(_nameOf(id)),
                        selected: selected.contains(id),
                        onSelected: (s) => setD(() => s ? selected.add(id) : selected.remove(id)),
                      ),
                  ]),
                if (error != null) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text(error!, style: TextStyle(color: AppColors.error, fontSize: AppType.label)),
                ],
              ]),
            ),
          ),
          actions: [
            if (event != null)
              TextButton(
                onPressed: () {
                  _changed(() => _events = _events.where((x) => !identical(x, event)).toList());
                  Navigator.pop(ctx);
                },
                child: Text('privacySecurity.eliminar'.tr, style: TextStyle(color: AppColors.error)),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () {
                if (nameCtrl.text.trim().isEmpty || start == null || end == null) {
                  setD(() => error = 'teamMacrocycle.completaNombreFechas'.tr);
                  return;
                }
                if (!all && selected.isEmpty) {
                  setD(() => error = 'teamMacrocycle.eligeMenosAtletaMarca'.tr);
                  return;
                }
                final updated = TeamMacroEvent(
                  id: event?.id,
                  name: nameCtrl.text.trim(),
                  type: type,
                  level: level,
                  startDate: start!,
                  endDate: end!,
                  location: locationCtrl.text.trim().isEmpty ? placeName : locationCtrl.text.trim(),
                  placeCode: placeCode,
                  notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
                  athleteIds: all || selected.length == _athletes.length ? const [] : selected.toList(),
                );
                _changed(() {
                  final list = [for (final x in _events) identical(x, event) ? updated : x];
                  if (event == null) list.add(updated);
                  list.sort((a, b) => a.startDate.compareTo(b.startDate));
                  _events = list;
                });
                Navigator.pop(ctx);
              }, child: Text(event == null ? 'eq.agregar'.tr : 'sl.aplicar'.tr)),
          ],
        );
        },
      ),
    );
  }

  DateTime _clamp(DateTime d) => d.isBefore(_start) ? _start : (d.isAfter(_end) ? _end : d);

  static const _months = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
  ];
  static String _monthShort(DateTime d) => '${_months[d.month - 1].substring(0, 3)} ${d.year % 100}';
  static String _monthLong(DateTime d) =>
      '${_months[d.month - 1][0].toUpperCase()}${_months[d.month - 1].substring(1)} ${d.year}';
}
