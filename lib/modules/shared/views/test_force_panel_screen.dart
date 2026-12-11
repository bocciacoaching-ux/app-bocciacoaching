import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/providers/force_test_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/force_target_widget.dart';
import '../../../shared/widgets/statistics_panel.dart';
import '../../../shared/widgets/evaluation_workspace.dart';
import '../../../shared/widgets/evaluation_hand_widgets.dart';
import '../../../data/models/evaluation_hands.dart';
import '../../../data/models/athlete.dart';
import '../../../data/models/team_member.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/user_avatar.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
class TestForcePanelScreen extends StatefulWidget {
  const TestForcePanelScreen({super.key});

  @override
  State<TestForcePanelScreen> createState() => _TestForcePanelScreenState();
}

class _TestForcePanelScreenState extends State<TestForcePanelScreen> {
  final TextEditingController _athleteSearchController = TextEditingController();
  final TextEditingController _evalNameController =
      TextEditingController(text: 'Evaluación de Prueba');
  final GlobalKey<ForceTargetWidgetState> _targetKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return Consumer<ForceTestProvider>(
      builder: (context, provider, child) {
        if (provider.assessStrengthId == null) {
          return _buildSetupScreen(context, provider);
        }
        return _buildEvaluationScreen(context, provider);
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  SETUP SCREEN – Select athletes & start
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildSetupScreen(BuildContext context, ForceTestProvider provider) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(
          'Test de Fuerza - Inicio',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        top: false,
        bottom: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s24, AppSpace.s24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Configurar Nueva Evaluación',
              style: TextStyle(
                fontSize: AppType.title,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.s24),
            TextField(
              controller: _evalNameController,
              decoration: InputDecoration(
                labelText: 'Nombre de la Evaluación',
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                prefixIcon: const Icon(Icons.edit_note),
              ),
            ),
            const SizedBox(height: AppSpace.s24),
            Text(
              'Seleccionar Atletas',
              style: TextStyle(
                fontSize: AppType.bodyLg,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: AppSpace.s12),
            _buildAthleteSearch(provider),
            const SizedBox(height: AppSpace.s16),
            if (provider.selectedAthletes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                child: Text(
                  'Agrega al menos un atleta para comenzar',
                  style: TextStyle(
                    color: AppColors.warning,
                    fontSize: AppType.bodySm,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: provider.selectedAthletes
                  .map<Widget>(
                    (athlete) => InputChip(
                      label: Text(athlete.name),
                      onDeleted: () => provider.removeAthlete(athlete.id),
                      backgroundColor: AppColors.infoBg,
                      labelStyle: TextStyle(color: AppColors.primary),
                      deleteIconColor: AppColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: AppSpace.s24),
            EvaluationHandSelector(
              value: provider.hands,
              zones: provider.zoneCount == 0 ? 36 : provider.zoneCount,
              onChanged: provider.setHands,
            ),
            const SizedBox(height: AppSpace.s32),
            ElevatedButton(
              onPressed: provider.selectedAthletes.isEmpty ||
                      _evalNameController.text.isEmpty ||
                      provider.isLoading
                  ? null
                  : () => _startNewEvaluation(context, provider),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryFill,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.all(AppSpace.s20),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
              ),
              child: provider.isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: AppColors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text(
                      'INICIAR EVALUACIÓN',
                      style: TextStyle(
                        fontSize: AppType.bodyLg,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.1,
                      ),
                    ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  ACTIVE EVALUATION CHECK – Validate before creating
  // ═══════════════════════════════════════════════════════════════════

  Future<void> _startNewEvaluation(
    BuildContext context,
    ForceTestProvider provider,
  ) async {
    final sessionProvider = context.read<SessionProvider>();
    final teamProvider = context.read<TeamProvider>();

    final coachId = sessionProvider.session?.userId ?? '';
    final teamId = teamProvider.selectedTeam?.teamId ?? '';

    // ── 1) Si ya hay una evaluación de fuerza pendiente, ofrecer continuarla
    //       (el servidor no permite crear otra mientras exista una activa).
    if (await _offerResumeIfActive(provider, teamId, coachId)) return;
    if (!mounted || !context.mounted) return;

    // ── 2) No hay pendiente → crear la nueva evaluación ──────────────
    try {
      await provider.startNewEvaluation(
        _evalNameController.text,
        teamId,
        coachId,
      );
    } on EvaluationStartException catch (e) {
      if (!mounted || !context.mounted) return;
      // Pudo crearse una activa entre tanto (otro dispositivo/entrenador).
      if (await _offerResumeIfActive(provider, teamId, coachId)) return;
      if (!mounted || !context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(e.message, type: NoticeType.error),
      );
    }
  }

  /// Si el equipo tiene una evaluación de fuerza activa, pregunta si se
  /// desea continuarla. Devuelve `true` si existía (se haya reanudado o no).
  Future<bool> _offerResumeIfActive(
    ForceTestProvider provider,
    String teamId,
    String coachId,
  ) async {
    final activeEval = await provider.checkForActiveEvaluation(teamId, coachId);
    if (activeEval == null || !mounted || !context.mounted) return false;

    final createdBy = activeEval.createdByCoachId == coachId
        ? ''
        : ' (creada por ${activeEval.createdByCoachName})';
    final shouldResume = await AppDialog.warning(
      context,
      title: 'Evaluación pendiente',
      message:
          'Ya existe una evaluación de fuerza pendiente para este equipo$createdBy '
          'con ${activeEval.completedThrowsCount} lanzamientos registrados. '
          '¿Deseas continuarla? No es posible crear una nueva mientras exista una pendiente; '
          'si deseas iniciar otra, primero descarta la activa desde la pantalla de evaluaciones.',
      confirmLabel: 'Continuar pendiente',
      cancelLabel: 'Cancelar',
      icon: Icons.assignment_late_outlined,
    );
    if (shouldResume && mounted) {
      await provider.resumeEvaluation(activeEval);
    }
    return true;
  }

  Widget _buildAthleteSearch(ForceTestProvider provider) {
    final members = context.watch<TeamProvider>().members;

    // Si no hay miembros cargados, mostrar aviso en lugar del buscador
    if (members.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.warningBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.warning.withAlpha(80)),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: AppColors.warning, size: 20),
            SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                'No hay atletas registrados en el equipo. Agrega atletas al equipo antes de crear una evaluación.',
                style: TextStyle(fontSize: AppType.bodySm, color: AppColors.warning, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

    // Solo mostrar atletas que aún no fueron seleccionados
    final available = members
        .where((m) => !provider.selectedAthletes.any((a) => a.id == m.userId))
        .toList();

    return Autocomplete<TeamMember>(
      displayStringForOption: (m) => m.fullName,
      optionsBuilder: (textValue) {
        if (textValue.text.isEmpty) return available;
        return available.where((m) =>
            m.fullName.toLowerCase().contains(textValue.text.toLowerCase()));
      },
      onSelected: (TeamMember selected) {
        provider.addAthlete(
          Athlete(id: selected.userId, name: selected.fullName),
        );
        // Limpiar el campo después de seleccionar
        _athleteSearchController.clear();
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
        // Sincronizar con el controller local para poder limpiarlo
        _athleteSearchController
          ..text = controller.text
          ..selection = controller.selection;
        controller.addListener(() {
          _athleteSearchController.text = controller.text;
        });
        return TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            hintText: 'Buscar atleta del equipo…',
            prefixIcon: const Icon(Icons.person_search_outlined),
            filled: true,
            fillColor: AppColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            color: AppColors.surface,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                shrinkWrap: true,
                itemCount: options.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 16, endIndent: 16),
                itemBuilder: (context, index) {
                  final member = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    leading: UserAvatar(
                      image: member.image,
                      name: member.fullName,
                      radius: 16,
                      fontSize: AppType.label,
                      backgroundColor: AppColors.infoBg,
                      foregroundColor: AppColors.primary,
                    ),
                    title: Text(member.fullName,
                        style: const TextStyle(fontSize: AppType.body)),
                    subtitle: member.category != null
                        ? Text(member.category!,
                            style: TextStyle(
                                fontSize: AppType.label, color: AppColors.textSecondary))
                        : null,
                    onTap: () => onSelected(member),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  EVALUATION SCREEN – Target + controls
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildEvaluationScreen(
    BuildContext context,
    ForceTestProvider provider,
  ) {
    final config = provider.currentShotConfig;
    if (config == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final progressPct =
        provider.currentShotNumber / provider.totalShots;

    final athleteName = provider.currentAthleteName;
    final evalTitle = athleteName.isNotEmpty
        ? 'Evaluación de Fuerza de $athleteName'
        : 'Evaluación de Fuerza';

    return AppScaffold(
      // Sin ancho máximo: la evaluación reparte el espacio (ver EvaluationWorkspace).
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              evalTitle,
              style: TextStyle(
                fontSize: AppType.bodyLg,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Tiro ${provider.currentShotNumber} de ${provider.totalShots}',
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          // Progress percentage
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
            child: Center(
              child: Text(
                '${(progressPct * 100).toStringAsFixed(0)}%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  fontSize: AppType.body,
                ),
              ),
            ),
          ),
          // Stats drawer toggle
          if (!EvaluationWorkspace.showsStatsPanel(context))
          Builder(
            builder: (ctx) => IconButton(
              icon: Container(
                padding: const EdgeInsets.all(AppSpace.s6),
                decoration: BoxDecoration(
                  color: AppColors.primaryFill,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: AppColors.white,
                  size: 20,
                ),
              ),
              tooltip: 'Estadísticas',
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
        ],
        backgroundColor: AppColors.surface,
        elevation: 0.5,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Celular: una columna · Tablet: diana | calificación · Computador: + estadísticas fijas.
        child: EvaluationWorkspace(
          progress: progressPct,
          banner: CurrentHandBanner(
            setup: provider.hands,
            hand: provider.currentHand,
            zone: provider.currentZoneNumber,
            zones: provider.zoneCount,
          ),
          lead: (width) {
            final targetSize = (width * 0.95).clamp(200.0, 560.0);
            return Column(
                                  children: [
                                    ForceTargetWidget(
                                      key: _targetKey,
                                      size: targetSize,
                                      selection: provider.currentSelection,
                                      onTargetTap: provider.setSelection,
                                    ),
                                    const SizedBox(height: AppSpace.s8),
                                    Container(
                                      width: targetSize,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: AppSpace.s6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.textPrimary,
                                        borderRadius:
                                            BorderRadius.circular(4),
                                      ),
                                      child: const Center(
                                        child: Text(
                                          'VISTA DEL ATLETA',
                                          style: TextStyle(
                                            color: AppColors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: AppType.bodySm,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
          },
          controls: [
                            // ── Shot info card ──
                            _buildShotInfoCard(provider, config),

                            const SizedBox(height: AppSpace.s20),

                            // ── Causa y observaciones ──
                            Row(
                              children: [
                                const Text(
                                  'Causa y observaciones',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: AppType.bodyLg,
                                  ),
                                ),
                                Text(
                                  '*',
                                  style: TextStyle(
                                    fontSize: AppType.bodyLg,
                                    color: AppColors.error,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.s12),

                            // ── Cause chips ──
                            _buildCauseChips(provider),

                            const SizedBox(height: AppSpace.s16),

                            // ── Observations text field ──
                            TextField(
                              controller: provider.observationsController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Agrega tus comentarios...',
                                filled: true,
                                fillColor: AppColors.surface,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                              ),
                              onChanged: (_) => setState(() {}),
                            ),

                            const SizedBox(height: AppSpace.s24),

                            // ── Navigation buttons ──
                            _buildNavigationButtons(provider, config),

                            const SizedBox(height: AppSpace.s24),
          ],
          stats: Container(color: AppColors.surface, child: StatisticsPanel(stats: provider.stats, kind: LiveEvaluationKind.force, totalThrows: provider.totalShots, handComparison: _handComparison(provider))),
        ),
      ),
      endDrawer: EvaluationWorkspace.showsStatsPanel(context)
          ? null
          : Drawer(
              width: 400,
              child: StatisticsPanel(stats: provider.stats, kind: LiveEvaluationKind.force, totalThrows: provider.totalShots, handComparison: _handComparison(provider)),
            ),
    );
  }


  /// Comparación derecha vs. izquierda (solo en la evaluación con ambas manos).
  Widget? _handComparison(ForceTestProvider provider) {
    if (!provider.hands.isBoth) return null;
    return HandComparisonCard(
      rows: handRowsFromStats(
        provider.statsForHand(EvaluationHandSetup.right),
        provider.statsForHand(EvaluationHandSetup.left),
      ),
      rightThrows: provider.throwsForHand(EvaluationHandSetup.right),
      leftThrows: provider.throwsForHand(EvaluationHandSetup.left),
    );
  }

  // ── Shot information card ──────────────────────────────────────────

  Widget _buildShotInfoCard(ForceTestProvider provider, config) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      child: Row(
        children: [
          // Zona chip
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Zona ${config.boxNumber}',
                style: TextStyle(
                  fontSize: AppType.body,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          // Distance chip
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.straighten, size: 15, color: AppColors.textSecondary),
                  const SizedBox(width: AppSpace.s4),
                  Flexible(
                    child: Text(
                      '${config.targetDistance.toStringAsFixed(1)} m.',
                      style: TextStyle(
                        fontSize: AppType.body,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          // Puntuación label + circle
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Puntuación:',
                style: TextStyle(
                  fontSize: AppType.bodySm,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: provider.currentScore != null
                      ? _scoreColor(provider.currentScore!)
                      : AppColors.iconMuted,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    provider.currentScore != null
                        ? '${provider.currentScore}'
                        : '-',
                    style: const TextStyle(
                      fontSize: AppType.bodyLg,
                      fontWeight: FontWeight.bold,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Cause chips ─────────────────────────────────────────────────

  Widget _buildCauseChips(ForceTestProvider provider) {
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        _buildSingleCauseChip(
          label: 'Dirección',
          isSelected: provider.causeDirection,
          onTap: provider.toggleCauseDirection,
        ),
        _buildSingleCauseChip(
          label: 'Fuerza',
          isSelected: provider.causeForce,
          onTap: provider.toggleCauseForce,
        ),
        _buildSingleCauseChip(
          label: 'Trayectoria',
          isSelected: provider.causeTrajectory,
          onTap: provider.toggleCauseTrajectory,
        ),
        _buildSingleCauseChip(
          label: 'Cadencia',
          isSelected: provider.causeCadence,
          onTap: provider.toggleCauseCadence,
        ),
      ],
    );
  }

  Widget _buildSingleCauseChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryFill : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected)
              const Padding(
                padding: EdgeInsets.only(right: AppSpace.s6),
                child: Icon(
                  Icons.check,
                  size: 16,
                  color: AppColors.white,
                ),
              ),
            Text(
              label,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.w600,
                color: isSelected ? AppColors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Navigation buttons ─────────────────────────────────────────────

  Widget _buildNavigationButtons(ForceTestProvider provider, config) {
    return Row(
      children: [
        // Previous
        Expanded(
          child: OutlinedButton(
            onPressed: provider.currentShotNumber > 1
                ? () => provider.previousShot()
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 58),
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: BorderSide(color: AppColors.border),
              foregroundColor: AppColors.textSecondary,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Anterior',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: AppType.body,
                  ),
                ),
                if (provider.previousBoxNumber != null)
                  Text(
                    'Zona n° ${provider.previousBoxNumber}',
                    style: const TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s16),
        // Next / Finish
        Expanded(
          child: ElevatedButton(
            onPressed:
                provider.canGoNext && !provider.isLoading
                    ? () {
                        _targetKey.currentState?.reset();
                        provider.nextShot();
                      }
                    : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.white,
              minimumSize: const Size(double.infinity, 58),
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: provider.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        provider.currentShotNumber == provider.totalShots
                            ? 'Finalizar'
                            : 'Siguiente',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: AppType.body,
                        ),
                      ),
                      if (provider.currentShotNumber != provider.totalShots &&
                          provider.nextBoxNumber != null)
                        Text(
                          'Zona n° ${provider.nextBoxNumber}',
                          style: const TextStyle(
                            fontSize: AppType.caption,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  // ── Helper methods ─────────────────────────────────────────────────

  Color _scoreColor(int score) {
    switch (score) {
      case 0:
        return AppColors.scaleLow;
      case 1:
        return AppColors.scaleLow;
      case 2:
        return AppColors.scaleMid;
      case 3:
        return AppColors.scaleMid;
      case 4:
        return AppColors.scaleHigh;
      case 5:
        return AppColors.scaleHigh;
      default:
        return AppColors.iconMuted;
    }
  }
}
