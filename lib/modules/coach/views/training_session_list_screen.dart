import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/training_session.dart';
import '../../../data/providers/training_session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/session_schedule_sheet.dart';
import 'micro_planner_screen.dart';
import 'training_session_detail_screen.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// Semana de entrenamiento (microciclo) del entrenador: cada día con sus
/// sesiones, su estado y accesos directos para verlas, editarlas, duplicarlas
/// al planificador o crear una nueva en ese día.
class TrainingSessionListScreen extends StatefulWidget {
  final Microcycle microcycle;

  const TrainingSessionListScreen({super.key, required this.microcycle});

  @override
  State<TrainingSessionListScreen> createState() => _TrainingSessionListScreenState();
}

class _TrainingSessionListScreenState extends State<TrainingSessionListScreen> {
  static const _days = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
  static const _short = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];

  String? get _microId => widget.microcycle.microcycleId;

  /// Lista + detalle en pantallas grandes: la sesión se abre a la derecha.
  final _md = MasterDetailController();

  @override
  void initState() {
    super.initState();
    _md.selected.addListener(_onSelected);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _onSelected() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _md.selected.removeListener(_onSelected);
    _md.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final id = _microId;
    if (id == null || !mounted) return;
    await context.read<TrainingSessionProvider>().loadSessionsForMicrocycle(id);
  }

  // ── Utilidades ───────────────────────────────────────────────────

  static String _fold(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u');

  static int? _dayIndex(String? day) {
    if (day == null) return null;
    final f = _fold(day);
    for (var i = 0; i < _days.length; i++) {
      if (_fold(_days[i]) == f) return i;
    }
    return null;
  }


  static String _statusKey(String? s) => _fold(s ?? '').replaceAll(' ', '_').replaceAll('enproceso', 'en_proceso');

  static (String, Color, IconData) _status(String? s) => switch (_statusKey(s)) {
        'en_proceso' => ('En curso', AppColors.inProgress, Icons.timelapse_rounded),
        'terminada' || 'finalizada' => ('Realizada', AppColors.success, Icons.check_circle_rounded),
        'cancelada' => ('Cancelada', AppColors.error, Icons.cancel_outlined),
        _ => ('Programada', AppColors.primary, Icons.event_available_rounded),
      };

  DateTime _dateOf(int i) {
    final s = widget.microcycle.startDate;
    return DateTime(s.year, s.month, s.day).add(Duration(days: i));
  }

  bool _isToday(DateTime d) {
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  // ── Build ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final micro = widget.microcycle;
    return AppScaffold(
      // Sin límite aquí (ResponsiveContent usa un LayoutBuilder y el panel de
      // detalle no puede ir dentro de uno); la lista se limita sola.
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: Text('Sesiones · Semana ${micro.number}',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: [
          if (_microId != null)
            IconButton(
              tooltip: 'Planificar la semana',
              icon: Icon(Icons.auto_awesome_outlined, color: AppColors.primary),
              onPressed: _openPlanner,
            ),
          IconButton(
            tooltip: 'Actualizar',
            icon: Icon(Icons.refresh_rounded, color: AppColors.iconMuted),
            onPressed: _reload,
          ),
        ],
      ),
      floatingActionButton: _microId == null
          ? null
          : ValueListenableBuilder<int>(
              valueListenable: MasterDetail.openDetails,
              builder: (_, open, __) => open > 0
                  ? const SizedBox.shrink()
                  : FloatingActionButton.extended(
                      onPressed: () => _create(),
                      backgroundColor: AppColors.primaryFill,
                      foregroundColor: AppColors.white,
                      icon: const Icon(Icons.add),
                      label: const Text('Nueva sesión'),
                    ),
            ),
      body: MasterDetailLayout(
        controller: _md,
        masterWidth: 400,
        master: Consumer<TrainingSessionProvider>(
          builder: (context, provider, _) {
            final sessions = provider.sessionSummaries;
            if (sessions.isEmpty && provider.isLoading) {
              return Center(child: CircularProgressIndicator(color: AppColors.primary));
            }
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppContentWidth.medium),
                child: RefreshIndicator(onRefresh: _reload, child: _content(sessions)),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _content(List<TrainingSessionSummary> sessions) {
    final micro = widget.microcycle;
    final byDay = <int, List<TrainingSessionSummary>>{};
    final noDay = <TrainingSessionSummary>[];
    for (final s in sessions) {
      final i = _dayIndex(s.dayOfWeek);
      if (i == null) {
        noDay.add(s);
      } else {
        (byDay[i] ??= []).add(s);
      }
    }
    final done = sessions.where((s) => _status(s.status).$1 == 'Realizada').length;
    final throws = sessions.fold<int>(0, (a, s) => a + s.maxThrows);
    final minutes = sessions.fold<int>(0, (a, s) => a + s.duration);
    final progress = sessions.isEmpty ? 0.0 : done / sessions.length;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 96),
      children: [
        MacroHeader(
          title: '${micro.type.label} · Semana ${micro.number}',
          subtitle: [
            MacroStyle.range(micro.startDate, micro.endDate),
            if ((micro.mesocycleName ?? '').isNotEmpty) micro.mesocycleName!,
          ].join(' · '),
          icon: Icons.view_week_rounded,
          chips: [
            MacroHeaderChip(icon: Icons.event_note_rounded, label: '${sessions.length} sesiones'),
            MacroHeaderChip(icon: Icons.sports_baseball_outlined, label: '$throws lanzamientos'),
            if (minutes > 0) MacroHeaderChip(icon: Icons.timer_outlined, label: '$minutes min'),
          ],
          bottom: sessions.isEmpty
              ? null
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: AppSpace.s8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text('$done de ${sessions.length} sesiones realizadas',
                      style: const TextStyle(color: Colors.white, fontSize: AppType.label, fontWeight: FontWeight.w600)),
                ]),
        ),
        const SizedBox(height: AppSpace.s16),
        if (sessions.isEmpty) _emptyHint(),
        for (var i = 0; i < 7; i++) _dayRow(i, byDay[i] ?? const []),
        if (noDay.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          const MacroSectionTitle(title: 'Sin día asignado', icon: Icons.help_outline),
          const SizedBox(height: AppSpace.s8),
          for (final s in noDay) _sessionCard(s, null),
        ],
      ],
    );
  }

  Widget _emptyHint() => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s16),
        child: MacroCard(
          accent: AppColors.primary,
          child: Row(children: [
            Icon(Icons.auto_awesome_outlined, color: AppColors.primary),
            const SizedBox(width: AppSpace.s12),
            const Expanded(
              child: Text(
                'Esta semana no tiene sesiones. Genera la semana con el planificador o crea una sesión en un día.',
                style: TextStyle(fontSize: AppType.bodySm),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            FilledButton(onPressed: _openPlanner, child: const Text('Planificar')),
          ]),
        ),
      );

  Widget _dayRow(int i, List<TrainingSessionSummary> list) {
    final date = _dateOf(i);
    final today = _isToday(date);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Columna de fecha.
        SizedBox(
          width: 52,
          child: Column(children: [
            Text(_short[i],
                style: TextStyle(
                  fontSize: AppType.caption,
                  fontWeight: FontWeight.w800,
                  color: today ? AppColors.primary : AppColors.textSecondary,
                )),
            const SizedBox(height: AppSpace.s4),
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: today ? AppColors.primaryFill : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Text('${date.day}',
                  style: TextStyle(
                    fontSize: AppType.titleSm,
                    fontWeight: FontWeight.w800,
                    color: today ? AppColors.white : AppColors.textPrimary,
                  )),
            ),
          ]),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: list.isEmpty
              ? _restTile(i)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (k, s) in list.indexed) _sessionCard(s, i, index: k + 1, count: list.length),
                  // Un atleta puede tener varias sesiones el mismo día.
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _create(day: i),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Otra sesión este día'),
                    ),
                  ),
                ]),
        ),
      ]),
    );
  }

  Widget _restTile(int i) => InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _create(day: i),
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
            color: AppColors.background,
          ),
          child: Row(children: [
            Icon(Icons.self_improvement_rounded, size: 18, color: AppColors.iconMuted),
            SizedBox(width: AppSpace.s8),
            Expanded(child: Text('Descanso', style: TextStyle(color: AppColors.textSecondary))),
            Icon(Icons.add_rounded, size: 18, color: AppColors.primary),
            SizedBox(width: AppSpace.s4),
            Text('Agregar sesión',
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: AppType.label)),
          ]),
        ),
      );

  Widget _sessionCard(TrainingSessionSummary s, int? day, {int index = 1, int count = 1}) {
    final (label, color, icon) = _status(s.status);
    final cancelled = label == 'Cancelada';
    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      accent: color,
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s6, AppSpace.s12),
      onTap: () => _openDetail(s.trainingSessionId),
      selected: _md.isSelected(s.trainingSessionId),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(
                  [
                    day == null
                        ? (s.dayOfWeek ?? 'Sesión')
                        : count > 1
                            ? 'Sesión $index del ${_days[day].toLowerCase()}'
                            : 'Sesión del ${_days[day].toLowerCase()}',
                    if ((s.scheduledTime ?? '').isNotEmpty) s.scheduledTime!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: AppType.body,
                    decoration: cancelled ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              MacroTag(label: label, color: color, icon: icon),
            ]),
            const SizedBox(height: AppSpace.s8),
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
              _stat(Icons.sports_baseball_outlined, '${s.maxThrows} lanz.'),
              if (s.duration > 0) _stat(Icons.timer_outlined, '${s.duration} min'),
              _stat(Icons.view_agenda_outlined, '${s.totalParts} bloques'),
              _stat(Icons.checklist_rounded, '${s.totalSections} tandas'),
            ]),
          ]),
        ),
        PopupMenuButton<String>(
          tooltip: 'Opciones',
          icon: Icon(Icons.more_vert_rounded, color: AppColors.iconMuted),
          onSelected: (v) {
            switch (v) {
              case 'open':
                _openDetail(s.trainingSessionId);
              case 'edit':
                _editData(s.trainingSessionId);
              case 'copy':
                _schedule(s.trainingSessionId, SessionScheduleMode.copy);
              case 'move':
                _schedule(s.trainingSessionId, SessionScheduleMode.move);
              case 'delete':
                _delete(s);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
                value: 'open',
                child: ListTile(
                    dense: true, leading: Icon(Icons.edit_note_rounded), title: Text('Ver y editar tandas'))),
            const PopupMenuItem(
                value: 'edit',
                child: ListTile(dense: true, leading: Icon(Icons.tune_rounded), title: Text('Cambiar día y duración'))),
            const PopupMenuItem(
                value: 'copy',
                child: ListTile(dense: true, leading: Icon(Icons.copy_all_rounded), title: Text('Copiar a otro día'))),
            if ((s.status ?? 'programada').toLowerCase() == 'programada')
              const PopupMenuItem(
                  value: 'move',
                  child: ListTile(
                      dense: true, leading: Icon(Icons.event_repeat_rounded), title: Text('Mover a otra fecha'))),
            const PopupMenuItem(
                value: 'delete',
                child: ListTile(
                    dense: true,
                    leading: Icon(Icons.delete_outline_rounded, color: AppColors.error),
                    title: Text('Eliminar', style: TextStyle(color: AppColors.error)))),
          ],
        ),
      ]),
    );
  }

  Widget _stat(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
        ]),
      );

  // ── Acciones ─────────────────────────────────────────────────────

  void _openPlanner() {
    final id = _microId;
    if (id == null) return;
    Navigator.of(context)
        .push<bool>(MaterialPageRoute(
            builder: (_) => MicroPlannerScreen(microcycleId: id, title: 'Semana ${widget.microcycle.number}')))
        .then((created) {
      if (created == true) _reload();
    });
  }

  /// Claves de día del planificador.
  static const _planDays = ['lunes', 'martes', 'miercoles', 'jueves', 'viernes', 'sabado', 'domingo'];

  /// Nueva sesión: el mismo planificador de la semana, solo para el día
  /// elegido (cargas del macrociclo, alertas del atleta y ejercicios).
  Future<void> _create({int? day}) async {
    final id = _microId;
    if (id == null) return;
    final chosen = day ?? await _pickDay();
    if (chosen == null || chosen < 0 || chosen >= _planDays.length || !mounted) return;
    final created = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => MicroPlannerScreen(
        microcycleId: id,
        initialDay: _planDays[chosen],
        title: 'Nueva sesión · ${_days[chosen]}',
      ),
    ));
    if (created == true) _reload();
  }

  /// Elige el día de la nueva sesión.
  Future<int?> _pickDay() => showAppModal<int>(
        context: context,
        showDragHandle: true,
        backgroundColor: AppColors.surface,
        builder: (ctx) => SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s4),
                child: Text('¿Qué día es la sesión?', style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.bold)),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s8),
                child: Text('Se planifica con las cargas del macrociclo y las alertas del atleta.',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ),
              for (var i = 0; i < 7; i++)
                ListTile(
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: _isToday(_dateOf(i)) ? AppColors.primary : AppColors.primary10,
                    child: Text(_short[i].substring(0, 2),
                        style: TextStyle(
                            fontSize: AppType.caption,
                            fontWeight: FontWeight.w800,
                            color: _isToday(_dateOf(i)) ? AppColors.white : AppColors.primary)),
                  ),
                  title: Text('${_days[i]} ${_dateOf(i).day}/${_dateOf(i).month}'),
                  subtitle: _isToday(_dateOf(i)) ? const Text('Hoy') : null,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pop(ctx, i),
                ),
            ]),
          ),
        ),
      );

  void _openDetail(String sessionId) {
    _md
        .open(context, (_) => TrainingSessionDetailScreen(sessionId: sessionId), key: sessionId)
        .then((_) => _reload());
  }

  Future<void> _schedule(String sessionId, SessionScheduleMode mode) async {
    final changed = await showSessionScheduleSheet(context, sessionId, mode);
    if (changed && mounted) _reload();
  }

  Future<void> _editData(String sessionId) async {
    final provider = context.read<TrainingSessionProvider>();
    final session = await provider.loadFullSession(sessionId);
    if (!mounted || session == null) return;
    await Navigator.of(context).pushNamed(
      AppRoutes.trainingSessionForm,
      arguments: {'session': session, 'microcycleId': session.microcycleId},
    );
    _reload();
  }

  Future<void> _delete(TrainingSessionSummary s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar sesión'),
        content: Text('Se eliminará la sesión del ${s.dayOfWeek ?? 'día'} con sus ${s.totalSections} tandas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.errorFill),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final deleted = await context.read<TrainingSessionProvider>().deleteSession(s.trainingSessionId);
    if (!mounted) return;
    showMacroSnack(context, deleted ? 'Sesión eliminada' : 'No se pudo eliminar la sesión', error: !deleted, success: deleted);
    _reload();
  }
}
