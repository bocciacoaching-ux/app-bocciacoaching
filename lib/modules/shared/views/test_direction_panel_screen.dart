import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../shared/widgets/charts/live_stats_widgets.dart';
import 'package:provider/provider.dart';
import '../../../data/providers/direction_test_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/direction_target_widget.dart';
import '../../../shared/widgets/statistics_panel.dart';
import '../../../shared/widgets/evaluation_workspace.dart';
import '../../../shared/widgets/evaluation_hand_widgets.dart';
import '../../../data/models/evaluation_hands.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../data/models/athlete.dart';
import '../../../data/models/team_member.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
class TestDirectionPanelScreen extends StatefulWidget {
  const TestDirectionPanelScreen({super.key});

  @override
  State<TestDirectionPanelScreen> createState() =>
      _TestDirectionPanelScreenState();
}

class _TestDirectionPanelScreenState extends State<TestDirectionPanelScreen> {
  final TextEditingController _athleteSearchController =
      TextEditingController();
  final TextEditingController _evalNameController =
      TextEditingController(text: 'dx.nombreDefecto'.tr);
  final GlobalKey<DirectionTargetWidgetState> _targetKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return Consumer<DirectionTestProvider>(
      builder: (context, provider, child) {
        if (provider.assessDirectionId == null) {
          return _buildSetupScreen(context, provider);
        }
        return _buildEvaluationScreen(context, provider);
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  SETUP SCREEN – Select athletes & start
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildSetupScreen(
      BuildContext context, DirectionTestProvider provider) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(
          'dx.tituloInicio'.tr,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpace.s24,
            AppSpace.s24,
            AppSpace.s24,
            AppSpace.s24 + MediaQuery.of(context).padding.bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'dx.configurar'.tr,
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
                  labelText: 'dx.nombreEval'.tr,
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: const Icon(Icons.edit_note),
                ),
              ),
              const SizedBox(height: AppSpace.s24),
              Text(
                'dx.seleccionarAtletas'.tr,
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
                    'dx.agregaUno'.tr,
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
                          borderRadius: BorderRadius.circular(AppRadius.sm),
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
              AppButton.primary(onPressed: provider.selectedAthletes.isEmpty ||
                        _evalNameController.text.isEmpty ||
                        provider.isLoading
                    ? null
                    : () => _startNewEvaluation(context, provider), expand: true, child: provider.isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: AppColors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text('dx.iniciarEval'.tr)),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  START NEW EVALUATION
  // ═══════════════════════════════════════════════════════════════════

  Future<void> _startNewEvaluation(
    BuildContext context,
    DirectionTestProvider provider,
  ) async {
    final sessionProvider = context.read<SessionProvider>();
    final teamProvider = context.read<TeamProvider>();

    final coachId = sessionProvider.session?.userId ?? '';
    final teamId = teamProvider.selectedTeam?.teamId ?? '';

    // ── 1) Validar si ya existe una evaluación de dirección pendiente ──
    final activeEval = await provider.checkForActiveEvaluation(teamId, coachId);
    if (!mounted || !context.mounted) return;

    if (activeEval != null) {
      final shouldResume = await AppDialog.warning(
        context,
        title: 'ev.pendienteTitulo'.tr,
        message: 'dx.pendienteMsj'.tr,
        confirmLabel: 'dx.continuarPendiente'.tr,
        cancelLabel: 'comun.cancelar'.tr,
        icon: Icons.assignment_late_outlined,
      );
      if (!mounted || !context.mounted) return;

      if (shouldResume) {
        await provider.resumeEvaluation(activeEval);
      }
      // Si el usuario cancela, no hacemos nada (no se crea nueva).
      return;
    }

    // ── 2) No hay pendiente → crear la nueva evaluación ──────────────
    try {
      await provider.startNewEvaluation(
        _evalNameController.text,
        teamId,
        coachId,
      );
    } catch (_) {
      if (mounted && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('dx.modoLocal'.tr),
        );
      }
    }
  }

  Widget _buildAthleteSearch(DirectionTestProvider provider) {
    final members = context.watch<TeamProvider>().members;

    // Si no hay miembros cargados, mostrar aviso en lugar del buscador
    if (members.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.warningBg,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.warning.withAlpha(80)),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: AppColors.warning, size: 20),
            SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                'dx.sinAtletasEquipo'.tr,
                style: TextStyle(
                    fontSize: AppType.bodySm, color: AppColors.warning, height: 1.4),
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
        _athleteSearchController.clear();
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) {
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
            hintText: 'dx.buscarAtleta'.tr,
            prefixIcon: const Icon(Icons.person_search_outlined),
            filled: true,
            fillColor: AppColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              borderSide: BorderSide.none,
            ),
          ),
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: AppElevation.md,
            borderRadius: BorderRadius.circular(AppRadius.md),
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
  //  EVALUATION SCREEN – Court + controls
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildEvaluationScreen(
    BuildContext context,
    DirectionTestProvider provider,
  ) {
    final config = provider.currentShotConfig;
    if (config == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final progressPct = provider.currentShotNumber / provider.totalShots;

    return AppScaffold(
      // Sin ancho máximo: la evaluación reparte el espacio (ver EvaluationWorkspace).
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'dx.evalDireccion'.tr,
              style: TextStyle(
                fontSize: AppType.bodyLg,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'dx.tiroDe'.trParams({'a': '${provider.currentShotNumber}', 'b': '${provider.totalShots}'}),
              style: TextStyle(
                fontSize: AppType.bodySm,
                color: AppColors.textSecondary,
              ),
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
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: AppColors.white,
                  size: 20,
                ),
              ),
              tooltip: 'dx.estadisticas'.tr,
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
            ),
          ),
        ],
        backgroundColor: AppColors.surface,
        elevation: AppElevation.sm,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Celular: una columna · Tablet: diana | calificación · Computador: + estadísticas fijas.
        child: EvaluationWorkspace(
          step: provider.currentShotNumber,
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
                                      DirectionTargetWidget(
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
                                              BorderRadius.circular(AppRadius.xs),
                                        ),
                                        child: Center(
                                          child: Text(
                                            'dx.vistaAtleta'.tr,
                                            style: const TextStyle(
                                              color: AppColors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: AppType.bodySm,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: AppSpace.s12),
                                      SizedBox(
                                        width: targetSize,
                                        child: _DeviationIndicator(
                                          hasSelection:
                                              provider.currentScore != null,
                                          deviation: provider.currentDeviation,
                                          onChanged: provider.setDeviation,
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
                                  Text(
                                    'dx.causaObs'.tr,
                                    style: const TextStyle(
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

                              // ── Cause chips (Dirección / Fuerza / Trayectoria / Cadencia) ──
                              _buildCauseChips(provider),

                              const SizedBox(height: AppSpace.s16),

                              // ── Observations text field ──
                              TextField(
                                controller: provider.observationsController,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  hintText: 'dx.comentarios'.tr,
                                  filled: true,
                                  fillColor: AppColors.surface,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.md),
                                    borderSide: BorderSide(
                                      color: AppColors.border,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(AppRadius.md),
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

                              // ── Current box label ──
                              Padding(
                                padding: const EdgeInsets.only(top: AppSpace.s8),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'dx.cajonN'.trParams({'n': '${config.boxNumber}'}),
                                    style: TextStyle(
                                      fontSize: AppType.label,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: AppSpace.s24),
          ],
          stats: Container(color: AppColors.surface, child: StatisticsPanel(stats: provider.stats, kind: LiveEvaluationKind.direction, totalThrows: provider.totalShots, handComparison: _handComparison(provider))),
        ),
      ),
      endDrawer: EvaluationWorkspace.showsStatsPanel(context)
          ? null
          : Drawer(
              width: 400,
              child: StatisticsPanel(stats: provider.stats, kind: LiveEvaluationKind.direction, totalThrows: provider.totalShots, handComparison: _handComparison(provider)),
            ),
    );
  }

  // ── Shot information card ──────────────────────────────────────────


  /// Comparación derecha vs. izquierda (solo en la evaluación con ambas manos).
  Widget? _handComparison(DirectionTestProvider provider) {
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

  Widget _buildShotInfoCard(DirectionTestProvider provider, config) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.sm,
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
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                'dx.zonaN'.trParams({'n': '${config.boxNumber}'}),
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
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.straighten,
                      size: 15, color: AppColors.textSecondary),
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
                'dx.puntuacion'.tr,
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
                      ? _zoneColor(provider.currentScore!)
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

  // ── Cause chips (igual que la prueba de fuerza) ────────────────────

  Widget _buildCauseChips(DirectionTestProvider provider) {
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        _buildSingleCauseChip(
          label: 'dx.dirLabel'.tr,
          isSelected: provider.causeDirection,
          onTap: provider.toggleCauseDirection,
        ),
        _buildSingleCauseChip(
          label: 'dx.fuerzaLabel'.tr,
          isSelected: provider.causeForce,
          onTap: provider.toggleCauseForce,
        ),
        _buildSingleCauseChip(
          label: 'dx.trayectoria'.tr,
          isSelected: provider.causeTrajectory,
          onTap: provider.toggleCauseTrajectory,
        ),
        _buildSingleCauseChip(
          label: 'dx.cadencia'.tr,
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
          borderRadius: BorderRadius.circular(AppRadius.xl),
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

  Widget _buildNavigationButtons(DirectionTestProvider provider, config) {
    return Row(
      children: [
        // Previous
        Expanded(
          child: Column(
            children: [
              if (config.prevBox != null)
                Text(
                  'dx.cajonN'.trParams({'n': '${config.prevBox}'}),
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.textSecondary,
                  ),
                ),
              const SizedBox(height: AppSpace.s4),
              AppButton.secondary(onPressed: provider.currentShotNumber > 1
                    ? () => provider.previousShot()
                    : null, expand: true, child: Text('dx.anterior'.tr)),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.s16),
        // Next / Finish
        Expanded(
          child: Column(
            children: [
              if (config.nextBox != null)
                Text(
                  'dx.cajonN'.trParams({'n': '${config.nextBox}'}),
                  style: TextStyle(
                    fontSize: AppType.label,
                    color: AppColors.textSecondary,
                  ),
                ),
              if (config.nextBox == null) const SizedBox(height: AppSpace.s12),
              const SizedBox(height: AppSpace.s4),
              AppButton.primary(onPressed: provider.canGoNext && !provider.isLoading
                    ? () {
                        _targetKey.currentState?.reset();
                        provider.nextShot();
                      }
                    : null, expand: true, child: provider.isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.white,
                        ),
                      )
                    : Text(
                        provider.currentShotNumber == provider.totalShots
                            ? 'dx.finalizar'.tr
                            : 'dx.siguiente'.tr,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      )),
            ],
          ),
        ),
      ],
    );
  }

  // ── Helper methods ─────────────────────────────────────────────────

  /// Mismos colores de puntaje (0 rojo → 5 verde) que en el resto de la app.
  Color _zoneColor(int score) => scoreColor(score);
}

/// Muestra hacia que lado se desvio la bola (detectado automaticamente segun
/// donde se marco el lanzamiento) y permite corregirlo con un toque.
class _DeviationIndicator extends StatelessWidget {
  final bool hasSelection;
  final DirectionDeviation deviation;
  final ValueChanged<DirectionDeviation> onChanged;

  const _DeviationIndicator({
    required this.hasSelection,
    required this.deviation,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final message = !hasSelection
        ? 'dx.marcaDonde'.tr
        : switch (deviation) {
            DirectionDeviation.left =>
              'dx.desvioIzq'.tr,
            DirectionDeviation.right =>
              'dx.desvioDer'.tr,
            DirectionDeviation.none => 'dx.centrado'.tr,
          };

    Widget option(DirectionDeviation value, IconData icon, String label) {
      final selected = hasSelection && deviation == value;
      final color = value == DirectionDeviation.none
          ? AppColors.success
          : AppColors.warning;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: hasSelection ? () => onChanged(value) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.14) : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: selected ? color : AppColors.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon,
                    size: 18,
                    color: selected ? color : AppColors.iconMuted),
                const SizedBox(width: AppSpace.s6),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                      color: selected ? color : AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.swap_horiz_rounded,
                size: 18, color: AppColors.primary),
            const SizedBox(width: AppSpace.s6),
            Text(
              'dx.desviacion'.tr,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body),
            ),
            const SizedBox(width: AppSpace.s6),
            if (hasSelection)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  'dx.automatica'.tr,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.primary),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        Row(
          children: [
            option(DirectionDeviation.left, Icons.west_rounded, 'Izquierda'),
            const SizedBox(width: AppSpace.s8),
            option(DirectionDeviation.none, Icons.adjust_rounded, 'Centro'),
            const SizedBox(width: AppSpace.s8),
            option(DirectionDeviation.right, Icons.east_rounded, 'Derecha'),
          ],
        ),
        const SizedBox(height: AppSpace.s6),
        Text(
          message,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
