import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import '../../../data/providers/saremas_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/athlete.dart';
import '../../../data/models/team_member.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../widgets/boccia_court_painter.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/evaluation_hand_widgets.dart';
import '../../../data/models/evaluation_hands.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/saremas_level_animation.dart';
import '../../../shared/widgets/saremas_live_stats.dart';
import '../../../shared/widgets/evaluation_workspace.dart';
import '../../../data/models/saremas_plan.dart';
import '../../../core/services/saremas_template_service.dart';
import '../../coach/views/saremas_templates_screen.dart';
import '../../../core/features/feature_keys.dart';
import '../../../shared/widgets/feature_lock.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';
import '../../../data/providers/feature_provider.dart';
/// Pantalla completa de evaluación SAREMAS+.
///
/// Muestra primero la pantalla de setup (nombre + atletas) y, una vez iniciada
/// la evaluación, presenta la pantalla de punteo lanzamiento a lanzamiento.
class SaremasPanelScreen extends StatefulWidget {
  const SaremasPanelScreen({super.key});

  @override
  State<SaremasPanelScreen> createState() => _SaremasPanelScreenState();
}

class _SaremasPanelScreenState extends State<SaremasPanelScreen> {
  final TextEditingController _athleteSearchController =
      TextEditingController();

  // Pruebas diseñadas por el entrenador (la estándar siempre va primero).
  List<SaremasTemplate> _templates = [SaremasTemplate.standard()];
  bool _loadingTemplates = true;

  @override
  void initState() {
    super.initState();
    _loadTemplates();
  }

  Future<void> _loadTemplates() async {
    final r = await SaremasTemplateService.instance.list();
    if (!mounted) return;
    setState(() {
      _loadingTemplates = false;
      _templates = r.data ?? [SaremasTemplate.standard()];
    });
    // Mantener la elegida si sigue existiendo (con su versión actualizada).
    final provider = context.read<SaremasProvider>();
    if (provider.saremasEvalId != null) return;
    final current = provider.template;
    final match = _templates.where((t) => t.id == current.id).toList();
    provider.setTemplate(match.isNotEmpty ? match.first : _templates.first);
  }

  Future<void> _openDesigner() async {
    if (!FeatureGate.check(context, FeatureKeys.coachSaremasDesign)) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SaremasTemplatesScreen()));
    if (mounted) _loadTemplates();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SaremasProvider>(
      builder: (context, provider, _) {
        if (provider.saremasEvalId == null) {
          return _buildSetupScreen(context, provider);
        }
        if (provider.isEvaluationComplete) {
          return _buildCompletedScreen(context, provider);
        }
        return _buildEvaluationScreen(context, provider);
      },
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  SETUP SCREEN
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildSetupScreen(BuildContext context, SaremasProvider provider) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(
          'sx.tituloInicio'.tr,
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
              const SizedBox(height: AppSpace.s8),
              Text(
                'sx.plantillaLanz'.trParams({'t': provider.templateName, 'n': '${provider.planLength}'}),
                style: TextStyle(
                  fontSize: AppType.body,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpace.s24),
              Text(
                'sx.seleccionarAtleta'.tr,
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
                  padding: EdgeInsets.symmetric(vertical: AppSpace.s8),
                  child: Text(
                    'sx.seleccionaEvaluar'.tr,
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
                        labelStyle:
                            TextStyle(color: AppColors.primary),
                        deleteIconColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: AppSpace.s24),
              _buildTemplatePicker(provider),
              const SizedBox(height: AppSpace.s24),
              EvaluationHandSelector(
                value: provider.hands,
                zones: provider.planLength,
                choosePerThrow: true,
                onChanged: provider.setHands,
              ),
              const SizedBox(height: AppSpace.s32),
              AppButton.primary(onPressed: provider.selectedAthletes.isEmpty ||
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

  /// Prueba a aplicar: la estándar o una diseñada por el entrenador.
  Widget _buildTemplatePicker(SaremasProvider provider) {
    final selected = provider.template;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'sx.pruebaAplicar'.tr,
                style: TextStyle(
                  fontSize: AppType.bodyLg,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (!context.watch<FeatureProvider>().isHidden(FeatureKeys.coachSaremasDesign))
            TextButton.icon(
              onPressed: _openDesigner,
              icon: const Icon(Symbols.design_services_rounded, size: 18),
              label: Text('sx.disenarPruebas'.tr),
            ),
          ],
        ),
        if (_loadingTemplates)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpace.s8),
            child: LinearProgressIndicator(minHeight: 2),
          ),
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: [
            for (final t in _templates)
              ChoiceChip(
                avatar: Icon(
                  t.isBuiltIn ? Symbols.verified_rounded : Symbols.tune_rounded, fill: t.isBuiltIn ? 1 : 0,
                  size: 16,
                  color: t.id == selected.id ? AppColors.white : AppColors.primary,
                ),
                label: Text('${t.name} · ${t.plan.length}'),
                selected: t.id == selected.id,
                selectedColor: AppColors.primaryFill,
                labelStyle: TextStyle(
                  color: t.id == selected.id ? AppColors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                showCheckmark: false,
                onSelected: (_) => provider.setTemplate(t),
              ),
          ],
        ),
      ],
    );
  }

  /// Buscador de atletas del equipo (igual que en fuerza y dirección).
  Widget _buildAthleteSearch(SaremasProvider provider) {
    final members = context.watch<TeamProvider>().members;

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
            Icon(Symbols.info_rounded, color: AppColors.warning, size: 20),
            SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                'dx.sinAtletasEquipo'.tr,
                style: TextStyle(fontSize: AppType.bodySm, color: AppColors.warning, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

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
        provider.addAthlete(Athlete(id: selected.userId, name: selected.fullName));
        _athleteSearchController.clear();
        FocusScope.of(context).unfocus();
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
            hintText: provider.selectedAthletes.isEmpty
                ? 'dx.buscarAtleta'.tr
                : 'sx.cambiarAtleta'.tr,
            prefixIcon: const Icon(Symbols.person_search_rounded),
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
                    title: Text(member.fullName, style: const TextStyle(fontSize: AppType.body)),
                    subtitle: member.category != null
                        ? Text(member.category!,
                            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))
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

  Future<void> _startNewEvaluation(
    BuildContext context,
    SaremasProvider provider,
  ) async {
    final sessionProvider = context.read<SessionProvider>();
    final teamProvider = context.read<TeamProvider>();

    final coachId = sessionProvider.session?.userId ?? '';
    final teamId = teamProvider.selectedTeam?.teamId ?? '';

    // 1) Si ya hay una evaluación SAREMAS+ pendiente, ofrecer continuarla
    //    (el servidor no permite crear otra mientras exista una activa).
    if (await _offerResumeIfActive(provider, teamId, coachId)) return;
    if (!mounted || !context.mounted) return;

    // 2) Crear la nueva evaluación.
    try {
      await provider.startNewEvaluation(
        nombreEvaluacion('saremas', DateTime.now()),
        teamId,
        coachId,
      );
    } on SaremasStartException catch (e) {
      if (!mounted || !context.mounted) return;
      if (await _offerResumeIfActive(provider, teamId, coachId)) return;
      if (!mounted || !context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(e.message, type: NoticeType.error),
      );
    }
  }

  /// Si hay una evaluación SAREMAS+ activa, pregunta si se desea continuarla.
  /// Devuelve `true` si existía (se haya reanudado o no).
  Future<bool> _offerResumeIfActive(
    SaremasProvider provider,
    String teamId,
    String coachId,
  ) async {
    final activeEval = await provider.checkForActiveEvaluation(teamId, coachId);
    if (activeEval == null || activeEval.saremasEvalId.isEmpty || !mounted || !context.mounted) {
      return false;
    }
    final who = activeEval.athleteName.isEmpty ? '' : 'sx.deNombre'.trParams({'n': activeEval.athleteName});
    final shouldResume = await AppDialog.warning(
      context,
      title: 'ev.pendienteTitulo'.tr,
      message: 'sx.pendienteMsj'.trParams({'quien': who, 'n': '${activeEval.completedThrowsCount}'}),
      confirmLabel: 'dx.continuarPendiente'.tr,
      cancelLabel: 'comun.cancelar'.tr,
      icon: Symbols.assignment_late_rounded,
    );
    if (shouldResume && mounted) {
      await provider.resumeEvaluation(activeEval);
    }
    return true;
  }

  // ═══════════════════════════════════════════════════════════════════
  //  EVALUATION SCREEN — Punteo de cada lanzamiento
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildEvaluationScreen(
    BuildContext context,
    SaremasProvider provider,
  ) {
    final diagonal = provider.currentDiagonal;
    final isDiagonalRoja = diagonal == 'Roja';
    final diagonalColor =
        isDiagonalRoja ? AppColors.teamRed : AppColors.teamBlue;
    final diagonalBgColor = isDiagonalRoja
        ? AppColors.teamRedBg
        : AppColors.teamBlueBg;

    final athleteName = provider.currentAthleteName;
    final evalTitle = athleteName.isNotEmpty
        ? 'SAREMAS+ — $athleteName'
        : 'SAREMAS+';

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
              'sx.lanzamientoDe'.trParams({'a': '${provider.currentThrowNumber}', 'b': '${provider.totalShotsCount}'}),
              style: TextStyle(
                fontSize: AppType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.surface,
        elevation: AppElevation.sm,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
            child: Center(
              child: Text(
                '${(provider.progress * 100).toStringAsFixed(0)}%',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                  fontSize: AppType.body,
                ),
              ),
            ),
          ),
          // Stats drawer toggle (si las estadísticas no están fijas al lado)
          if (!EvaluationWorkspace.showsStatsPanel(context))
          Builder(
            builder: (ctx) => IconButton(
              tooltip: 'dx.estadisticas'.tr,
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
              icon: Container(
                padding: const EdgeInsets.all(AppSpace.s6),
                decoration: BoxDecoration(
                  color: AppColors.primaryFill,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  Symbols.bar_chart_rounded,
                  color: AppColors.white,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.s4),
        ],
      ),
      endDrawer: EvaluationWorkspace.showsStatsPanel(context)
          ? null
          : Drawer(
              width: 400,
              child: _buildSaremasStatsDrawer(provider),
            ),
      body: Column(
        children: [
          // ── Barra de progreso ────────────────────────────────────
          LinearProgressIndicator(
            value: provider.progress,
            backgroundColor: AppColors.surfaceVariant,
            valueColor: AlwaysStoppedAnimation<Color>(diagonalColor),
            minHeight: 5,
          ),

          // ── Franja informativa de diagonal ─────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20, vertical: AppSpace.s12),
            decoration: BoxDecoration(
              color: diagonalBgColor,
              border: Border(
                bottom: BorderSide(
                  color: diagonalColor.withValues(alpha: 0.3),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: diagonalColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Text(
                  'sx.diagonal'.trParams({'d': diagonal}),
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.bold,
                    color: diagonalColor,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                  decoration: BoxDecoration(
                    color: diagonalColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Text(
                    'sx.bloqueDe'.trParams({'a': '${provider.currentBlock}', 'b': '${provider.blockCount}'}),
                    style: TextStyle(
                      fontSize: AppType.label,
                      fontWeight: FontWeight.w600,
                      color: diagonalColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Contenido: una columna en celular; animaciones | calificación en
          //    tablet; y estadísticas fijas a la derecha en computador.
          Expanded(
            child: EvaluationWorkspace(
          step: provider.currentThrowNumber,
              banner: provider.hands.choosesHand
                  ? _buildChooseHandBanner(provider)
                  : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Mano con la que se lanza ahora ──────────────────
                  CurrentHandBanner(
                    setup: provider.hands,
                    hand: provider.currentHand,
                    zone: provider.zoneThrowNumber,
                    zones: provider.planLength,
                  ),
                  const SizedBox(height: AppSpace.s16),
                  // ── Componente técnico (etiqueta fija) ──────────────
                  Text(
                    'sx.componente'.tr,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: AppType.bodyLg,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  _buildComponentBadge(provider),

                  // ── Botón de cancha para componente "Salida" ────
                  if (provider.isSalidaComponent) ...[
                    const SizedBox(height: AppSpace.s12),
                    _buildCourtButton(provider),
                  ],

                  const SizedBox(height: AppSpace.s24),

                ],
              ),
              lead: (width) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Puntaje (0 – 5): representación animada ────
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'sx.queHizo'.tr,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: AppType.bodyLg,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (provider.currentScore != null)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                          decoration: BoxDecoration(
                            color: saremasLevelColor(provider.currentScore!),
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Text(
                            'sx.puntajeN'.trParams({'n': '${provider.currentScore}'}),
                            style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.label),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    provider.needsHand ? 'sx.primeroMano'.tr : 'sx.tocaJugada'.tr,
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  // Con ambas manos no se califica hasta elegir la mano.
                  AbsorbPointer(
                    absorbing: provider.needsHand,
                    child: ExcludeFocus(
                      excluding: provider.needsHand,
                      child: Opacity(
                        opacity: provider.needsHand ? 0.45 : 1,
                        child: SaremasLevelPicker(
                          component: provider.selectedComponent ?? '',
                          diagonal: provider.currentDiagonal,
                          rubric: provider.currentRubric,
                          selected: provider.currentScore,
                          onSelected: provider.setScore,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpace.s24),

                ],
              ),
              leadFlex: 13,
              controlsFlex: 8,
              controls: [
                  // ── Tags de fallo ───────────────────────────────
                  Row(
                    children: [
                      Text(
                        'sx.causaFallo'.tr,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: AppType.bodyLg,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (provider.currentScore != null &&
                          provider.currentScore! <= 2)
                        Text(
                          ' *',
                          style: TextStyle(
                            fontSize: AppType.bodyLg,
                            color: AppColors.error,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s8),
                  _buildCauseChips(provider),

                  const SizedBox(height: AppSpace.s24),

                  // ── Observación ─────────────────────────────────
                  Row(
                    children: [
                      Text(
                        'sx.observacion'.tr,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: AppType.bodyLg,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (provider.currentScore != null &&
                          provider.currentScore! <= 2)
                        Text(
                          ' * ${'sx.obligatoria'.tr}',
                          style: TextStyle(
                            fontSize: AppType.bodySm,
                            color: AppColors.error,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s8),
                  TextField(
                    controller: provider.observationsController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'dx.comentarios'.tr,
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        borderSide:
                            BorderSide(color: AppColors.primary, width: 1.5),
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),

                  const SizedBox(height: AppSpace.s32),

                  // ── Botones de navegación ───────────────────────
                  _buildNavigationButtons(provider),

                  const SizedBox(height: AppSpace.s24),
              ],
              stats: _buildSaremasStatsDrawer(provider),
            ),
          ),
        ],
      ),
    );
  }

  /// Componente técnico y pregunta de la mano: uno al lado del otro en tablet y
  /// computador, uno debajo del otro en celular.
  Widget _buildChooseHandBanner(SaremasProvider provider) {
    final component = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'sx.componente'.tr,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        _buildComponentBadge(provider),
        if (provider.isSalidaComponent) ...[
          const SizedBox(height: AppSpace.s12),
          _buildCourtButton(provider),
        ],
      ],
    );
    final hand = ThrowHandPicker(
      value: provider.currentHand,
      onChanged: provider.setThrowHand,
      rightThrows: provider.throwsForHand(EvaluationHandSetup.right).length,
      leftThrows: provider.throwsForHand(EvaluationHandSetup.left).length,
    );
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 660) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [component, const SizedBox(height: AppSpace.s16), hand],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: component),
          const SizedBox(width: AppSpace.s16),
          Expanded(child: hand),
        ],
      );
    });
  }

  /// Guarda el lanzamiento; si no se pudo, lo dice y no avanza.
  Future<void> _saveThrow(SaremasProvider provider) async {
    final error = await provider.nextShot();
    if (error == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar(error, type: NoticeType.error),
    );
  }

  // ── Etiqueta fija de componente técnico ───────────────────────────

  Widget _buildComponentBadge(SaremasProvider provider) {
    final component = provider.selectedComponent ?? '—';
    final info = saremasComponent(component);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Icon(
            info.icon,
            color: AppColors.primary,
            size: 22,
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  component,
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  info.hint,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Text(
            '${provider.zoneThrowNumber}/${provider.planLength}',
            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  // ── Botón y resultado de cancha de boccia (Salida) ────────────────

  Widget _buildCourtButton(SaremasProvider provider) {
    final hasData = provider.estimatedDistance != null;
    final isDiagonalRoja = provider.currentDiagonal == 'Roja';
    final teamColor =
        isDiagonalRoja ? AppColors.teamRed : AppColors.teamBlue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton.secondary(
          onPressed: () => _openBocciaCourt(context, provider, teamColor),
          expand: true,
          color: hasData ? AppColors.success : null,
          icon: Icon(
            hasData ? Symbols.edit_location_alt_rounded : Symbols.place_rounded,
            size: 20,
          ),
          child: Text(
            hasData
                ? 'sx.editarPosicion'.tr
                : 'sx.marcarPosicion'.tr,
          ),
        ),
        if (hasData) ...[
          const SizedBox(height: AppSpace.s8),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(
                    Symbols.straighten_rounded,
                    color: AppColors.success,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'sx.distanciaEstimada'.tr,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s2),
                      Text(
                        '${provider.estimatedDistance!.toStringAsFixed(2)} m (${(provider.estimatedDistance! * 100).toStringAsFixed(1)} cm)',
                        style: TextStyle(
                          fontSize: AppType.bodyLg,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    provider.clearBallPositions();
                  },
                  icon: const Icon(Symbols.close_rounded, size: 18),
                  color: AppColors.iconMuted,
                  tooltip: 'sx.borrarPosiciones'.tr,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _openBocciaCourt(
    BuildContext context,
    SaremasProvider provider,
    Color teamColor,
  ) async {
    // Preparar posiciones iniciales si ya existen
    Offset? initialWhite;
    Offset? initialColor;
    Offset? initialLaunch;
    if (provider.whiteBallX != null && provider.whiteBallY != null) {
      initialWhite = Offset(provider.whiteBallX!, provider.whiteBallY!);
    }
    if (provider.colorBallX != null && provider.colorBallY != null) {
      initialColor = Offset(provider.colorBallX!, provider.colorBallY!);
    }
    if (provider.launchPointX != null && provider.launchPointY != null) {
      initialLaunch = Offset(provider.launchPointX!, provider.launchPointY!);
    }

    // Determinar box de lanzamiento: Roja → Box 3, Azul → Box 4
    final launchBox = provider.currentDiagonal == 'Roja' ? 3 : 4;

    BocciaCourtResult? result;

    void confirm(BuildContext dialogContext) {
      if (result != null) {
        provider.setBallPositions(
          whiteBallX: result!.whiteBallPosition.dx,
          whiteBallY: result!.whiteBallPosition.dy,
          colorBallX: result!.colorBallPosition.dx,
          colorBallY: result!.colorBallPosition.dy,
          estimatedDistance: result!.edgeToEdgeDistance,
          launchPointX: result!.launchPoint.dx,
          launchPointY: result!.launchPoint.dy,
          distanceToLaunchPoint: result!.launchToJackDistance,
        );
      }
      Navigator.of(dialogContext).pop();
    }

    Widget court({bool wide = false}) => BocciaCourtWidget(
          initialWhiteBall: initialWhite,
          initialColorBall: initialColor,
          initialLaunchPoint: initialLaunch,
          teamBallColor: teamColor,
          launchBox: launchBox,
          wideLayout: wide,
          onResult: (r) => result = r,
        );

    // Ventana centrada con la marca de la app (no sale desde abajo).
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final screen = MediaQuery.of(dialogContext).size;
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s24),
          backgroundColor: AppColors.background,
          surfaceTintColor: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 1200, maxHeight: screen.height * 0.94),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Encabezado con el degradado de la marca ─────────
                Container(
                  padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s8, AppSpace.s16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.onColorOverlay,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: const Icon(Symbols.my_location_rounded, color: AppColors.white),
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'sx.posicionSalida'.tr,
                              style: const TextStyle(color: AppColors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: AppSpace.s4),
                            Wrap(
                              spacing: AppSpace.s6,
                              runSpacing: AppSpace.s4,
                              children: [
                                _headerChip(Symbols.circle_rounded, provider.currentDiagonal == 'Roja' ? 'sx.diagonalRoja'.tr : 'sx.diagonalAzul'.tr, dot: teamColor),
                                _headerChip(Symbols.grid_view_rounded, 'sx.boxN'.trParams({'a': '$launchBox'})),
                                _headerChip(Symbols.tag_rounded,
                                    'sx.lanzamientoDe'.trParams({'a': '${provider.zoneThrowNumber}', 'b': '${provider.planLength}'})),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'comun.cerrar'.tr,
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Symbols.close_rounded, color: AppColors.white),
                      ),
                    ],
                  ),
                ),

                // ── Cancha: al lado del panel en pantallas anchas ────
                Flexible(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      final wide = c.maxWidth >= 640 && c.maxHeight.isFinite && c.maxHeight >= 380;
                      if (wide) {
                        // La cancha acostada ocupa todo el espacio disponible.
                        return SizedBox(
                          height: c.maxHeight,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s12),
                            child: court(wide: true),
                          ),
                        );
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(AppSpace.s16),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: court(),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // ── Acciones ────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: AppButton.secondary(onPressed: () => Navigator.of(dialogContext).pop(), color: AppColors.textSecondary, child: Text('comun.cancelar'.tr)),
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        flex: 2,
                        child: AppButton.primary(onPressed: () => confirm(dialogContext), icon: const Icon(Symbols.check_rounded), child: Text('sx.confirmarPosiciones'.tr, style: const TextStyle(fontWeight: FontWeight.w800))),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Chip translúcido del encabezado del diálogo de la cancha.
  Widget _headerChip(IconData icon, String label, {Color? dot}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: AppColors.onColorOverlay,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null)
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: dot,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.white, width: 1.2),
              ),
            )
          else
            Icon(icon, size: 13, color: AppColors.white),
          const SizedBox(width: AppSpace.s4),
          Text(label, style: const TextStyle(color: AppColors.white, fontSize: AppType.caption, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  // ── Chips de causa de fallo ────────────────────────────────────────

  Widget _buildCauseChips(SaremasProvider provider) {
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        _buildSingleCauseChip(
          label: 'dx.fuerzaLabel'.tr,
          isSelected: provider.tagFuerza,
          onTap: provider.toggleTagFuerza,
        ),
        _buildSingleCauseChip(
          label: 'dx.cadencia'.tr,
          isSelected: provider.tagCadencia,
          onTap: provider.toggleTagCadencia,
        ),
        _buildSingleCauseChip(
          label: 'dx.dirLabel'.tr,
          isSelected: provider.tagDireccion,
          onTap: provider.toggleTagDireccion,
        ),
        _buildSingleCauseChip(
          label: 'dx.trayectoria'.tr,
          isSelected: provider.tagTrayectoria,
          onTap: provider.toggleTagTrayectoria,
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
                  Symbols.check_rounded,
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

  // ── Botones de navegación ─────────────────────────────────────────

  Widget _buildNavigationButtons(SaremasProvider provider) {
    final isLast =
        provider.currentThrowNumber == provider.totalShotsCount;
    return Row(
      children: [
        Expanded(
          child: AppButton.secondary(onPressed: provider.currentThrowNumber > 1
                ? () => provider.previousShot()
                : null, expand: true, child: Text('dx.anterior'.tr)),
        ),
        const SizedBox(width: AppSpace.s16),
        Expanded(
          child: AppButton.primary(onPressed: provider.canGoNext && !provider.isLoading ? () => _saveThrow(provider) : null, expand: true, child: provider.isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                : Text(
                    isLast ? 'dx.finalizar'.tr : 'dx.siguiente'.tr,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  )),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════
  //  COMPLETED SCREEN
  // ═══════════════════════════════════════════════════════════════════

  Widget _buildCompletedScreen(
    BuildContext context,
    SaremasProvider provider,
  ) {
    final stats = provider.summaryStats;
    final total = stats['totalScore'] ?? 0;
    final maxPossible = stats['maxPossible'] ?? 140;
    final avg = stats['averageScore'] ?? 0.0;

    return AppScaffold(
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'sx.resultadosTitulo'.tr,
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(
            children: [
              // ── Icono de éxito ──────────────────────────────────
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Symbols.check_rounded,
                  color: AppColors.success,
                  size: 48,
                ),
              ),
              const SizedBox(height: AppSpace.s20),
              Text(
                'sx.completada'.tr,
                style: TextStyle(
                  fontSize: AppType.headline,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'sx.completadaSub'.trParams({'n': '${provider.totalShotsCount}', 't': provider.templateName}),
                style: TextStyle(
                  fontSize: AppType.body,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpace.s32),

              // ── Resumen estadístico ─────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpace.s20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.border),
                  boxShadow: AppShadow.sm,
                ),
                child: Column(
                  children: [
                    _statRow('sx.puntajeTotal'.tr, '$total / $maxPossible'),
                    const Divider(height: 24),
                    _statRow('sx.promedioTiro'.tr, avg.toStringAsFixed(2)),
                    const Divider(height: 24),
                    _statRow('sx.lanzamientos'.tr, '${stats['throwsCompleted']}'),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.s24),

              // ── Detalle por diagonal ────────────────────────────
              if (provider.hands.usesBothHands) ...[
                HandComparisonCard(
                  rows: [
                    HandComparisonRow(
                      'sx.efectividad'.tr,
                      provider.effectivenessForHand(EvaluationHandSetup.right),
                      provider.effectivenessForHand(EvaluationHandSetup.left),
                    ),
                    HandComparisonRow(
                      'sx.precision'.tr,
                      provider.precisionForHand(EvaluationHandSetup.right),
                      provider.precisionForHand(EvaluationHandSetup.left),
                    ),
                  ],
                  rightThrows: provider.throwsForHand(EvaluationHandSetup.right).length,
                  leftThrows: provider.throwsForHand(EvaluationHandSetup.left).length,
                ),
                const SizedBox(height: AppSpace.s24),
              ],
              _buildDiagonalSummary(provider),

              const SizedBox(height: AppSpace.s32),

              SizedBox(
                width: double.infinity,
                child: AppButton.primary(onPressed: () async {
                    await provider.resetForNewEvaluation();
                    if (context.mounted) Navigator.of(context).pop();
                  }, expand: true, child: Text('sx.volverEvaluaciones'.tr)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppType.body,
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: AppType.bodyLg,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Widget _buildDiagonalSummary(SaremasProvider provider) {
    final throws = provider.completedThrows;
    // Bloques de 7 lanzamientos de la prueba; el color es la diagonal predominante.
    final plan = provider.plan;
    final diagonals = <Map<String, Object>>[];
    for (var b = 0; b < provider.blockCount; b++) {
      final from = b * SaremasProvider.throwsPerBlock + 1;
      final to = math.min((b + 1) * SaremasProvider.throwsPerBlock, plan.length);
      final items = plan.items.sublist(from - 1, to);
      final reds = items.where((i) => i.isRed).length;
      final blues = items.length - reds;
      final label = reds == items.length
          ? 'sx.diagonalRoja'.tr
          : blues == items.length
              ? 'sx.diagonalAzul'.tr
              : 'sx.mixto'.tr;
      diagonals.add({
        'name': 'sx.bloqueN'.trParams({'l': label, 'n': '${b + 1}'}),
        'from': from,
        'to': to,
        'count': items.length,
        'color': reds >= blues ? AppColors.teamRed : AppColors.teamBlue,
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'sx.resumenDiagonal'.tr,
          style: TextStyle(
            fontSize: AppType.bodyLg,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        ...diagonals.map((d) {
          final blockThrows = throws
              .where(
                  (t) => t.throwNumber >= (d['from'] as int) && t.throwNumber <= (d['to'] as int))
              .toList();
          final blockTotal =
              blockThrows.fold<int>(0, (s, t) => s + t.scoreObtained);
          final blockMax = (d['count'] as int) * 5 * provider.hands.totalSteps(1);
          return Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s8),
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: (d['color'] as Color).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 40,
                  decoration: BoxDecoration(
                    color: d['color'] as Color,
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text(
                    d['name'] as String,
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '$blockTotal / $blockMax',
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: FontWeight.bold,
                    color: d['color'] as Color,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  // ── Statistics drawer ──────────────────────────────────────────────

  Widget _buildSaremasStatsDrawer(SaremasProvider provider) {
    return SaremasLiveStats(
      throws: provider.completedThrows,
      plan: provider.plan,
      templateName: provider.templateName,
      totalShots: provider.totalShotsCount,
      blockSize: SaremasProvider.throwsPerBlock,
      handComparison: provider.hands.usesBothHands
          ? HandComparisonCard(
              rows: [
                HandComparisonRow(
                  'ep.efectividad'.tr,
                  provider.effectivenessForHand(EvaluationHandSetup.right),
                  provider.effectivenessForHand(EvaluationHandSetup.left),
                ),
                HandComparisonRow(
                  'ep.precision'.tr,
                  provider.precisionForHand(EvaluationHandSetup.right),
                  provider.precisionForHand(EvaluationHandSetup.left),
                ),
              ],
              rightThrows: provider.throwsForHand(EvaluationHandSetup.right).length,
              leftThrows: provider.throwsForHand(EvaluationHandSetup.left).length,
            )
          : null,
    );
  }

}
