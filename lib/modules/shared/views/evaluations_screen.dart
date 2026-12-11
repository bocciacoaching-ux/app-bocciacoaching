import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/features/feature_keys.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/active_direction_evaluation.dart';
import '../../../data/models/active_evaluation.dart';
import '../../../data/models/active_saremas_evaluation.dart';
import '../../../data/models/athlete.dart' as model;
import '../../../data/providers/direction_test_provider.dart';
import '../../../data/providers/force_test_provider.dart';
import '../../../data/providers/saremas_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../athlete/views/athlete_evaluations_screen.dart';
import '../../coach/views/strength_import_screen.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../../../shared/widgets/info_card.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
/// Tipos de evaluacion disponibles.
enum _EvalKind { fuerza, direccion, saremas }

/// Datos visuales y de negocio de cada tipo de evaluacion.
class _EvalInfo {
  final _EvalKind kind;
  final String tag;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final int totalThrows;
  final List<String> highlights;
  final String featureKey;
  final String route;

  const _EvalInfo({
    required this.kind,
    required this.tag,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.totalThrows,
    required this.highlights,
    required this.featureKey,
    required this.route,
  });
}

List<_EvalInfo> get _evaluations => <_EvalInfo>[
  _EvalInfo(
    kind: _EvalKind.fuerza,
    tag: 'FUERZA',
    title: 'Control de fuerza',
    description:
        'Mide la capacidad del atleta para dosificar la fuerza del lanzamiento '
        'en distancias corta, media y larga.',
    icon: Icons.fitness_center_rounded,
    color: AppColors.distanceShort,
    bgColor: AppColors.distanceShortBg,
    totalThrows: 36,
    highlights: ['36 lanzamientos', '3 distancias', 'Efectividad y precisión'],
    featureKey: FeatureKeys.coachEvalStrength,
    route: '/force-test-module',
  ),
  _EvalInfo(
    kind: _EvalKind.direccion,
    tag: 'DIRECCIÓN',
    title: 'Control de dirección',
    description:
        'Evalúa la precisión lateral del lanzamiento y la tendencia a desviar '
        'la bola hacia la izquierda o la derecha.',
    icon: Icons.explore_rounded,
    color: AppColors.distanceMedium,
    bgColor: AppColors.distanceMediumBg,
    totalThrows: 36,
    highlights: ['36 lanzamientos', '3 distancias', 'Desviación izq./der.'],
    featureKey: FeatureKeys.coachEvalDirection,
    route: '/direction-test-module',
  ),
  _EvalInfo(
    kind: _EvalKind.saremas,
    tag: 'SAREMAS+',
    title: 'Evaluación SAREMAS+',
    description:
        'Valora la técnica del lanzamiento en cuatro diagonales, puntuando '
        'cada componente técnico.',
    icon: Icons.track_changes_rounded,
    color: AppColors.distanceLong,
    bgColor: AppColors.distanceLongBg,
    totalThrows: 28,
    highlights: ['28 lanzamientos', '4 diagonales', 'Puntaje sobre 140'],
    featureKey: FeatureKeys.coachEvalSaremas,
    route: '/saremas-test-module',
  ),
];

/// Resumen comun de una evaluacion pendiente, sea del tipo que sea.
class _Pending {
  final String id;
  final String name;
  final String createdBy;
  final List<String> athletes;
  final int throwsDone;
  final int totalThrows;
  final DateTime? date;
  final Object source;

  const _Pending({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.athletes,
    required this.throwsDone,
    required this.totalThrows,
    required this.date,
    required this.source,
  });

  double get progress =>
      totalThrows <= 0 ? 0 : (throwsDone / totalThrows).clamp(0.0, 1.0);

  factory _Pending.force(ActiveEvaluation e) => _Pending(
        id: e.assessStrengthId,
        name: e.description,
        createdBy: e.createdByCoachName,
        athletes: e.athletes.map((a) => a.athleteName).toList(),
        throwsDone: e.completedThrowsCount,
        totalThrows: e.handSetup.totalSteps(36),
        date: DateTime.tryParse(e.evaluationDate),
        source: e,
      );

  factory _Pending.direction(ActiveDirectionEvaluation e) => _Pending(
        id: e.assessDirectionId,
        name: e.description,
        createdBy: e.createdByCoachName,
        athletes: e.athletes.map((a) => a.athleteName).toList(),
        throwsDone: e.completedThrowsCount,
        totalThrows: e.handSetup.totalSteps(36),
        date: DateTime.tryParse(e.evaluationDate),
        source: e,
      );

  factory _Pending.saremas(ActiveSaremasEvaluation e) => _Pending(
        id: e.saremasEvalId,
        name: e.description ?? '',
        createdBy: '',
        athletes:
            e.athletes.map((a) => a.name ?? 'Atleta').toList(),
        throwsDone: e.athletes.fold<int>(0, (s, a) => s + a.throws_.length),
        totalThrows: e.handSetup.totalSteps(28),
        date: e.evaluationDate,
        source: e,
      );
}

/// Contenido de la seccion de evaluaciones (sin Scaffold), para embeberse
/// dentro del DashboardScreen.
///
/// Al entrar consulta si hay evaluaciones pendientes del equipo y las marca
/// en cada tarjeta. Al elegir una evaluacion con una prueba pendiente se
/// pregunta si se continua o se cancela; si no hay, se confirma el inicio.
class EvaluationsBody extends StatefulWidget {
  /// Atleta que se agrega automáticamente al iniciar una evaluación nueva
  /// (cuando se abre desde el perfil del atleta).
  final EvaluationAthlete? athlete;

  /// `true` = solo las tarjetas, sin encabezado ni scroll propio, para
  /// insertarlas dentro de otra pantalla.
  final bool embedded;

  const EvaluationsBody({super.key, this.athlete, this.embedded = false});

  @override
  State<EvaluationsBody> createState() => _EvaluationsBodyState();
}

class _EvaluationsBodyState extends State<EvaluationsBody> {
  final Map<_EvalKind, _Pending?> _pending = {};
  final Set<_EvalKind> _checking = {};
  String? _checkedTeamId;
  bool _initialCheckDone = false;

  String get _coachId =>
      context.read<SessionProvider>().session?.userId ?? '';

  String get _teamId =>
      context.read<TeamProvider>().selectedTeam?.teamId ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAll());
  }

  // ─────────────────────────────────────────────────────────────────
  //  Consulta de evaluaciones pendientes
  // ─────────────────────────────────────────────────────────────────

  Future<void> _refreshAll() async {
    if (!mounted) return;
    final teamId = _teamId;
    _checkedTeamId = teamId;
    if (teamId.isEmpty) {
      setState(() {
        _pending.clear();
        _initialCheckDone = true;
      });
      return;
    }
    await Future.wait(_EvalKind.values.map(_check));
    if (mounted) setState(() => _initialCheckDone = true);
  }

  Future<_Pending?> _check(_EvalKind kind) async {
    setState(() => _checking.add(kind));
    final teamId = _teamId;
    final coachId = _coachId;
    _Pending? result;
    try {
      switch (kind) {
        case _EvalKind.fuerza:
          final e = await context
              .read<ForceTestProvider>()
              .checkForActiveEvaluation(teamId, coachId);
          result = e == null ? null : _Pending.force(e);
        case _EvalKind.direccion:
          final e = await context
              .read<DirectionTestProvider>()
              .checkForActiveEvaluation(teamId, coachId);
          result = e == null ? null : _Pending.direction(e);
        case _EvalKind.saremas:
          final e = await context
              .read<SaremasProvider>()
              .checkForActiveEvaluation(teamId, coachId);
          result = e == null ? null : _Pending.saremas(e);
      }
    } catch (e) {
      debugPrint('[Evaluaciones] Error consultando ${kind.name}: $e');
    }
    if (mounted) {
      setState(() {
        _checking.remove(kind);
        _pending[kind] = result;
      });
    }
    return result;
  }

  // ─────────────────────────────────────────────────────────────────
  //  Acciones
  // ─────────────────────────────────────────────────────────────────

  Future<void> _onSelect(_EvalInfo info) async {
    if (_checking.contains(info.kind)) return;
    if (_teamId.isEmpty) {
      _snack('Selecciona un equipo antes de iniciar una evaluación.');
      return;
    }

    // Siempre se vuelve a consultar: otro entrenador pudo crearla o
    // terminarla mientras tanto.
    final pending = await _check(info.kind);
    if (!mounted) return;

    if (pending != null) {
      final action = await _askPendingAction(info, pending);
      if (!mounted || action == null) return;
      if (action == _PendingAction.continuar) {
        await _continue(info, pending);
      } else {
        await _cancel(info, pending);
      }
      return;
    }

    final athlete = widget.athlete;
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Nueva evaluación',
      message: '¿Deseas iniciar una nueva evaluación de '
          '${info.title.toLowerCase().replaceFirst('evaluación ', '')}'
          '${athlete == null ? '' : ' para ${athlete.name}'}? '
          '${athlete == null ? 'Asegúrate de tener a los atletas listos.' : 'Podrás agregar más atletas antes de empezar.'}',
      confirmLabel: 'Iniciar',
      icon: info.icon,
    );
    if (!confirmed || !mounted) return;

    switch (info.kind) {
      case _EvalKind.fuerza:
        await context.read<ForceTestProvider>().resetForNewEvaluation();
      case _EvalKind.direccion:
        await context.read<DirectionTestProvider>().resetForNewEvaluation();
      case _EvalKind.saremas:
        await context.read<SaremasProvider>().resetForNewEvaluation();
    }
    if (!mounted) return;
    if (athlete != null) {
      final selected =
          model.Athlete(id: athlete.id, name: athlete.name, teamId: _teamId);
      switch (info.kind) {
        case _EvalKind.fuerza:
          context.read<ForceTestProvider>().addAthlete(selected);
        case _EvalKind.direccion:
          context.read<DirectionTestProvider>().addAthlete(selected);
        case _EvalKind.saremas:
          context.read<SaremasProvider>().addAthlete(selected);
      }
    }
    await Navigator.of(context).pushNamed(info.route);
    if (mounted) _refreshAll();
  }

  Future<void> _continue(_EvalInfo info, _Pending p) async {
    switch (info.kind) {
      case _EvalKind.fuerza:
        await context
            .read<ForceTestProvider>()
            .resumeEvaluation(p.source as ActiveEvaluation);
      case _EvalKind.direccion:
        await context
            .read<DirectionTestProvider>()
            .resumeEvaluation(p.source as ActiveDirectionEvaluation);
      case _EvalKind.saremas:
        await context
            .read<SaremasProvider>()
            .resumeEvaluation(p.source as ActiveSaremasEvaluation);
    }
    if (!mounted) return;
    await Navigator.of(context).pushNamed(info.route);
    if (mounted) _refreshAll();
  }

  Future<void> _cancel(_EvalInfo info, _Pending p) async {
    final confirmed = await AppDialog.destructive(
      context,
      title: 'Cancelar evaluación',
      message: 'Se cancelará la evaluación pendiente'
          '${p.name.isNotEmpty ? ' "${p.name}"' : ''} y se perderán los '
          '${p.throwsDone} lanzamientos registrados. Esta acción no se puede '
          'deshacer.',
      confirmLabel: 'Cancelar evaluación',
    );
    if (!confirmed || !mounted) return;

    const reason = 'Cancelada por el entrenador desde la pantalla de evaluaciones';
    final coachId = _coachId;
    var ok = true;
    try {
      switch (info.kind) {
        case _EvalKind.fuerza:
          ok = await context.read<ForceTestProvider>().cancelEvaluation(
              assessStrengthId: p.id, coachId: coachId, reason: reason);
        case _EvalKind.direccion:
          ok = await context.read<DirectionTestProvider>().cancelEvaluation(
              assessDirectionId: p.id, coachId: coachId, reason: reason);
        case _EvalKind.saremas:
          final provider = context.read<SaremasProvider>();
          await provider.resumeEvaluation(p.source as ActiveSaremasEvaluation);
          await provider.cancelEvaluation(coachId, reason: reason);
          await provider.resetForNewEvaluation();
      }
    } catch (e) {
      debugPrint('[Evaluaciones] Error cancelando ${info.kind.name}: $e');
      ok = false;
    }
    if (!mounted) return;
    await _check(info.kind);
    if (!mounted) return;
    final stillPending = _pending[info.kind] != null;
    _snack(ok && !stillPending
        ? 'Evaluación cancelada. Ya puedes iniciar una nueva.'
        : 'No se pudo cancelar la evaluación. Intenta de nuevo.');
  }

  Future<_PendingAction?> _askPendingAction(_EvalInfo info, _Pending p) {
    return showDialog<_PendingAction>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s24, vertical: AppSpace.s24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s12, AppSpace.s16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.headerGradientTop,
                      AppColors.headerGradientBottom,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.onColorOverlay,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.pending_actions_rounded,
                          color: AppColors.white),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Evaluación pendiente',
                              style: TextStyle(
                                  color: AppColors.white,
                                  fontSize: AppType.bodyLg,
                                  fontWeight: FontWeight.bold)),
                          const SizedBox(height: AppSpace.s2),
                          Text(info.title,
                              style: TextStyle(
                                  color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close, color: AppColors.white),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Este equipo ya tiene una evaluación sin terminar. '
                      '¿Quieres continuarla o cancelarla para empezar una nueva?',
                      style: TextStyle(
                          fontSize: AppType.body,
                          height: 1.45,
                          color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: AppSpace.s16),
                    _PendingSummary(pending: p, color: info.color),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s20, AppSpace.s20),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            Navigator.pop(ctx, _PendingAction.cancelar),
                        icon: const Icon(Icons.block_rounded, size: 18),
                        label: const Text('Cancelarla'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            Navigator.pop(ctx, _PendingAction.continuar),
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text('Continuar',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryFill,
                          foregroundColor: AppColors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppNotice.snackBar(message));
  }

  // ─────────────────────────────────────────────────────────────────
  //  UI
  // ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final team = context.watch<TeamProvider>().selectedTeam;

    // Si cambia el equipo, se vuelven a consultar las pendientes.
    if (_initialCheckDone && (team?.teamId ?? '') != (_checkedTeamId ?? '')) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refreshAll());
    }

    final pendingCount = _pending.values.where((p) => p != null).length;

    if (widget.embedded) return _cards();

    return SafeArea(
      top: false,
      bottom: false,
      child: ResponsiveUtils.constrainedContainer(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refreshAll,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
            children: [
              _Header(
                teamName: team?.nameTeam,
                pendingCount: pendingCount,
                checking: !_initialCheckDone,
              ),
              const SizedBox(height: AppSpace.s20),
              Padding(
                padding: EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s8),
                child: Text(
                  'Elige una evaluación',
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textStrong,
                  ),
                ),
              ),
              _cards(),
              const SizedBox(height: 14),
              FeatureLocked(
                featureKey: FeatureKeys.coachEvalStrength,
                child: _ImportCard(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const StrengthImportScreen())),
                ),
              ),
              const SizedBox(height: 18),
              const InfoCard.info(
                title: 'Sobre las evaluaciones',
                message:
                    'Cada equipo puede tener una sola evaluación en curso por '
                    'tipo. Si dejas una a medias, podrás continuarla después '
                    'desde aquí o cancelarla para empezar otra.',
                margin: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cards() {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      final cards = [
        for (final info in _evaluations)
          FeatureLocked(
            featureKey: info.featureKey,
            child: _EvaluationCard(
              info: info,
              pending: _pending[info.kind],
              checking: _checking.contains(info.kind),
              onTap: () => _onSelect(info),
              onContinue: _pending[info.kind] == null
                  ? null
                  : () => _continue(info, _pending[info.kind]!),
              onCancel: _pending[info.kind] == null
                  ? null
                  : () => _cancel(info, _pending[info.kind]!),
            ),
          ),
      ];
      if (!wide) {
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpace.s12),
              cards[i],
            ],
          ],
        );
      }
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.s12),
              Expanded(child: cards[i]),
            ],
          ],
        ),
      );
    });
  }
}

enum _PendingAction { continuar, cancelar }

/// Atleta preseleccionado al iniciar una evaluación desde su perfil.
class EvaluationAthlete {
  final String id;
  final String name;
  const EvaluationAthlete({required this.id, required this.name});
}

/// Tarjetas de evaluación (fuerza, dirección y SAREMAS+) con el mismo
/// diseño y comportamiento que la sección Evaluaciones del menú: detectan
/// evaluaciones pendientes del equipo y permiten continuarlas o cancelarlas.
/// Si se pasa [athlete], queda agregado al iniciar una evaluación nueva.
class EvaluationPicker extends StatelessWidget {
  final EvaluationAthlete? athlete;
  const EvaluationPicker({super.key, this.athlete});

  @override
  Widget build(BuildContext context) =>
      EvaluationsBody(athlete: athlete, embedded: true);
}

// ════════════════════════════════════════════════════════════════════
// WIDGETS
// ════════════════════════════════════════════════════════════════════

class _Header extends StatelessWidget {
  final String? teamName;
  final int pendingCount;
  final bool checking;

  const _Header({
    required this.teamName,
    required this.pendingCount,
    required this.checking,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.headerGradientTop.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Evaluaciones',
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: AppType.title,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpace.s4),
                Text(
                  teamName == null
                      ? 'Selecciona un equipo para empezar'
                      : 'Mide el rendimiento de $teamName',
                  style: TextStyle(
                      color: AppColors.onColorMuted, fontSize: AppType.bodySm, height: 1.3),
                ),
                const SizedBox(height: AppSpace.s12),
                Wrap(
                  spacing: AppSpace.s8,
                  runSpacing: AppSpace.s8,
                  children: [
                    _HeaderChip(
                      icon: Icons.assignment_outlined,
                      label: '${_evaluations.length} pruebas disponibles',
                    ),
                    if (checking)
                      const _HeaderChip(
                        icon: Icons.sync_rounded,
                        label: 'Revisando pendientes…',
                      )
                    else
                      _HeaderChip(
                        icon: pendingCount > 0
                            ? Icons.pending_actions_rounded
                            : Icons.check_circle_outline_rounded,
                        label: pendingCount == 0
                            ? 'Sin pendientes'
                            : pendingCount == 1
                                ? '1 evaluación pendiente'
                                : '$pendingCount evaluaciones pendientes',
                        highlight: pendingCount > 0,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.onColorOverlay,
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(Icons.analytics_outlined,
                color: AppColors.white, size: 32),
          ),
        ],
      ),
    );
  }
}

/// Acceso a la importación de evaluaciones de fuerza hechas a mano (Excel).
class _ImportCard extends StatelessWidget {
  final VoidCallback onTap;
  const _ImportCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.neutral8),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.upload_file_rounded, color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Importar evaluaciones de fuerza',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.black)),
                    SizedBox(height: 3),
                    Text('Sube los Excel de las pruebas hechas a mano para sumarlas al histórico del atleta.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.3)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.neutral5),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const _HeaderChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.secondary
            : AppColors.onColorOverlay,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon,
              size: 15,
              color: highlight ? AppColors.primaryStrong : AppColors.white),
          const SizedBox(width: AppSpace.s6),
          Text(
            label,
            style: TextStyle(
              fontSize: AppType.label,
              fontWeight: FontWeight.w600,
              color: highlight ? AppColors.primaryStrong : AppColors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _EvaluationCard extends StatelessWidget {
  final _EvalInfo info;
  final _Pending? pending;
  final bool checking;
  final VoidCallback onTap;
  final VoidCallback? onContinue;
  final VoidCallback? onCancel;

  const _EvaluationCard({
    required this.info,
    required this.pending,
    required this.checking,
    required this.onTap,
    this.onContinue,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final p = pending;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: checking ? null : onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: p != null ? info.color.withValues(alpha: 0.45) : AppColors.surfaceVariant,
              width: p != null ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.shadow.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(height: 4, color: info.color),
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: info.bgColor,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(info.icon, color: info.color, size: 26),
                        ),
                        const SizedBox(width: AppSpace.s12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  _Tag(label: info.tag, color: info.color),
                                  if (p != null) ...[
                                    const SizedBox(width: AppSpace.s6),
                                    _Tag(
                                      label: 'PENDIENTE',
                                      color: AppColors.warning,
                                      icon: Icons.schedule_rounded,
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: AppSpace.s8),
                              Text(
                                info.title,
                                style: TextStyle(
                                  fontSize: AppType.bodyLg,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textStrong,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpace.s8),
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: checking
                              ? CircularProgressIndicator(
                                  strokeWidth: 2, color: info.color)
                              : Icon(Icons.chevron_right_rounded,
                                  color: AppColors.iconMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.s12),
                    Text(
                      checking
                          ? 'Verificando evaluaciones pendientes…'
                          : info.description,
                      style: TextStyle(
                        fontSize: AppType.bodySm,
                        height: 1.45,
                        color: checking ? info.color : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s12),
                    Wrap(
                      spacing: AppSpace.s6,
                      runSpacing: AppSpace.s6,
                      children: [
                        for (final h in info.highlights)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.s8, vertical: AppSpace.s4),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              h,
                              style: TextStyle(
                                fontSize: AppType.caption,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (p != null) ...[
                      const SizedBox(height: AppSpace.s12),
                      _PendingSummary(pending: p, color: info.color),
                      const SizedBox(height: AppSpace.s12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: onCancel,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.error,
                                side:
                                    BorderSide(color: AppColors.border),
                                padding:
                                    const EdgeInsets.symmetric(vertical: AppSpace.s12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: AppSpace.s8),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: onContinue,
                              icon: const Icon(Icons.play_arrow_rounded,
                                  size: 20),
                              label: const Text('Continuar',
                                  style:
                                      TextStyle(fontWeight: FontWeight.bold)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryFill,
                                foregroundColor: AppColors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: AppSpace.s12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const _Tag({required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: AppSpace.s4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: AppType.caption,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Resumen de la evaluacion pendiente: nombre, quien la creo, atletas y
/// progreso de lanzamientos.
class _PendingSummary extends StatelessWidget {
  final _Pending pending;
  final Color color;

  const _PendingSummary({required this.pending, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = pending;
    String two(int n) => n.toString().padLeft(2, '0');
    final date = p.date == null
        ? null
        : '${two(p.date!.toLocal().day)}/${two(p.date!.toLocal().month)}/'
            '${p.date!.toLocal().year}';
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (p.name.trim().isNotEmpty)
            _row(Icons.edit_note_rounded, p.name.trim()),
          if (date != null) _row(Icons.event_outlined, 'Iniciada el $date'),
          if (p.createdBy.trim().isNotEmpty)
            _row(Icons.person_pin_outlined, 'Creada por ${p.createdBy}'),
          if (p.athletes.isNotEmpty)
            _row(Icons.groups_outlined, p.athletes.join(', ')),
          const SizedBox(height: AppSpace.s6),
          Row(
            children: [
              Text('Progreso',
                  style: TextStyle(
                      fontSize: AppType.label,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary)),
              const Spacer(),
              Text('${p.throwsDone} / ${p.totalThrows} lanzamientos',
                  style: TextStyle(
                      fontSize: AppType.label,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
          const SizedBox(height: AppSpace.s6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: p.progress,
              minHeight: 7,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: AppType.bodySm, color: AppColors.textPrimary)),
            ),
          ],
        ),
      );
}

// ──────────────────────────────────────────────────────────────────────────────
// Pantalla standalone (se mantiene para rutas directas si se necesitara)
// ──────────────────────────────────────────────────────────────────────────────
class EvaluationsScreen extends StatefulWidget {
  const EvaluationsScreen({super.key});

  @override
  State<EvaluationsScreen> createState() => _EvaluationsScreenState();
}

class _EvaluationsScreenState extends State<EvaluationsScreen> {
  @override
  Widget build(BuildContext context) {
    // El atleta no crea evaluaciones: ve sus resultados.
    final isAthlete = context.watch<SessionProvider>().session?.isAthlete ?? false;
    if (isAthlete) return const AthleteEvaluationsScreen();
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Evaluaciones'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textStrong,
        elevation: 0,
      ),
      body: const EvaluationsBody(),
    );
  }
}
