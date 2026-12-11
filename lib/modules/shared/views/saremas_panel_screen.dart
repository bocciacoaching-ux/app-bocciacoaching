import 'dart:math' as math;

import 'package:flutter/material.dart';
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
  final TextEditingController _evalNameController =
      TextEditingController(text: 'Evaluación SAREMAS+');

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
          'SAREMAS+ - Inicio',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.surface,
        elevation: 0,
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
                'Configurar Nueva Evaluación',
                style: TextStyle(
                  fontSize: AppType.title,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'SAREMAS+ — ${provider.templateName}: ${provider.planLength} lanzamientos',
                style: TextStyle(
                  fontSize: AppType.body,
                  color: AppColors.textSecondary,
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
                'Seleccionar atleta',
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
                    'Selecciona el atleta que vas a evaluar',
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
                          borderRadius: BorderRadius.circular(8),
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
                'Prueba a aplicar',
                style: TextStyle(
                  fontSize: AppType.bodyLg,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _openDesigner,
              icon: const Icon(Icons.design_services_outlined, size: 18),
              label: const Text('Diseñar pruebas'),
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
                  t.isBuiltIn ? Icons.verified_outlined : Icons.tune_rounded,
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
        const SizedBox(height: AppSpace.s8),
        SaremasPlanStrip(plan: provider.plan),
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
                ? 'Buscar atleta del equipo…'
                : 'Cambiar atleta…',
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
        _evalNameController.text,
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
    final who = activeEval.athleteName.isEmpty ? '' : ' de ${activeEval.athleteName}';
    final shouldResume = await AppDialog.warning(
      context,
      title: 'Evaluación pendiente',
      message:
          'Ya existe una evaluación SAREMAS+ pendiente$who '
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
        : AppColors.teamBlue;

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
              'Lanzamiento ${provider.currentThrowNumber} de ${provider.totalShotsCount}',
              style: TextStyle(
                fontSize: AppType.bodySm,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.surface,
        elevation: 0.5,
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
              tooltip: 'Estadísticas',
              onPressed: () => Scaffold.of(ctx).openEndDrawer(),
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
                  'Diagonal $diagonal',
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
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Bloque ${provider.currentBlock} de ${provider.blockCount}',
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
              banner: Column(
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
                    'Componente Técnico',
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
                          '¿Qué hizo el atleta?',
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
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Puntaje ${provider.currentScore}',
                            style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.label),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    'Toca la jugada que más se parece. Mantén presionada una para verla en grande.',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  SaremasLevelPicker(
                    component: provider.selectedComponent ?? '',
                    diagonal: provider.currentDiagonal,
                    rubric: provider.currentRubric,
                    selected: provider.currentScore,
                    onSelected: provider.setScore,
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
                        'Causa del fallo',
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
                        'Observación',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: AppType.bodyLg,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (provider.currentScore != null &&
                          provider.currentScore! <= 2)
                        Text(
                          ' * (obligatoria)',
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
                      hintText: 'Agrega tus comentarios...',
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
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

  // ── Etiqueta fija de componente técnico ───────────────────────────

  Widget _buildComponentBadge(SaremasProvider provider) {
    final component = provider.selectedComponent ?? '—';
    final info = saremasComponent(component);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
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
        ElevatedButton.icon(
          onPressed: () => _openBocciaCourt(context, provider, teamColor),
          icon: Icon(
            hasData ? Icons.edit_location_alt : Icons.place,
            size: 20,
          ),
          label: Text(
            hasData
                ? 'Editar posición en cancha'
                : 'Marcar posición en cancha',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: hasData
                ? AppColors.success.withValues(alpha: 0.1)
                : AppColors.infoBg,
            foregroundColor: hasData ? AppColors.success : AppColors.primary,
            elevation: 0,
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: hasData
                    ? AppColors.success.withValues(alpha: 0.3)
                    : AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
          ),
        ),
        if (hasData) ...[
          const SizedBox(height: AppSpace.s8),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.straighten,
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
                        'Distancia estimada',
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
                  icon: const Icon(Icons.close, size: 18),
                  color: AppColors.iconMuted,
                  tooltip: 'Borrar posiciones',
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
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
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.my_location_rounded, color: AppColors.white),
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Posición de la salida',
                              style: TextStyle(color: AppColors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: AppSpace.s4),
                            Wrap(
                              spacing: AppSpace.s6,
                              runSpacing: AppSpace.s4,
                              children: [
                                _headerChip(Icons.circle, 'Diagonal ${provider.currentDiagonal}', dot: teamColor),
                                _headerChip(Icons.grid_view_rounded, 'Box $launchBox'),
                                _headerChip(Icons.tag_rounded,
                                    'Lanzamiento ${provider.zoneThrowNumber} de ${provider.planLength}'),
                              ],
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close_rounded, color: AppColors.white),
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
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.textSecondary,
                            side: BorderSide(color: AppColors.border),
                            padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('Cancelar'),
                        ),
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () => confirm(dialogContext),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryFill,
                            foregroundColor: AppColors.white,
                            padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Confirmar posiciones', style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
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
        borderRadius: BorderRadius.circular(20),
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
          label: 'Fuerza',
          isSelected: provider.tagFuerza,
          onTap: provider.toggleTagFuerza,
        ),
        _buildSingleCauseChip(
          label: 'Cadencia',
          isSelected: provider.tagCadencia,
          onTap: provider.toggleTagCadencia,
        ),
        _buildSingleCauseChip(
          label: 'Dirección',
          isSelected: provider.tagDireccion,
          onTap: provider.toggleTagDireccion,
        ),
        _buildSingleCauseChip(
          label: 'Trayectoria',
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

  // ── Botones de navegación ─────────────────────────────────────────

  Widget _buildNavigationButtons(SaremasProvider provider) {
    final isLast =
        provider.currentThrowNumber == provider.totalShotsCount;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: provider.currentThrowNumber > 1
                ? () => provider.previousShot()
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              side: BorderSide(color: AppColors.border),
              foregroundColor: AppColors.textSecondary,
            ),
            child: const Text('Anterior'),
          ),
        ),
        const SizedBox(width: AppSpace.s16),
        Expanded(
          child: ElevatedButton(
            onPressed:
                provider.canGoNext && !provider.isLoading ? () => provider.nextShot() : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.white,
              minimumSize: const Size(double.infinity, 50),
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
                : Text(
                    isLast ? 'Finalizar' : 'Siguiente',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
          ),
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
          'SAREMAS+ — Resultados',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: AppColors.surface,
        elevation: 0,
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
                  Icons.check_rounded,
                  color: AppColors.success,
                  size: 48,
                ),
              ),
              const SizedBox(height: AppSpace.s20),
              Text(
                '¡Evaluación Completada!',
                style: TextStyle(
                  fontSize: AppType.headline,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'Se completaron los ${provider.totalShotsCount} lanzamientos · ${provider.templateName}',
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
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.shadow.withValues(alpha: 0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _statRow('Puntaje Total', '$total / $maxPossible'),
                    const Divider(height: 24),
                    _statRow('Promedio por tiro', avg.toStringAsFixed(2)),
                    const Divider(height: 24),
                    _statRow('Lanzamientos', '${stats['throwsCompleted']}'),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.s24),

              // ── Detalle por diagonal ────────────────────────────
              if (provider.hands.isBoth) ...[
                HandComparisonCard(
                  rows: [
                    HandComparisonRow(
                      'Efectividad',
                      provider.effectivenessForHand(EvaluationHandSetup.right),
                      provider.effectivenessForHand(EvaluationHandSetup.left),
                    ),
                    HandComparisonRow(
                      'Precisión',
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
                child: ElevatedButton(
                  onPressed: () async {
                    await provider.resetForNewEvaluation();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryFill,
                    foregroundColor: AppColors.white,
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'VOLVER A EVALUACIONES',
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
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
          ? 'Diagonal Roja'
          : blues == items.length
              ? 'Diagonal Azul'
              : 'Mixto';
      diagonals.add({
        'name': '$label (Bloque ${b + 1})',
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
          'Resumen por Diagonal',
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
              borderRadius: BorderRadius.circular(12),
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
                    borderRadius: BorderRadius.circular(4),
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
      handComparison: provider.hands.isBoth
          ? HandComparisonCard(
              rows: [
                HandComparisonRow(
                  'Efectividad',
                  provider.effectivenessForHand(EvaluationHandSetup.right),
                  provider.effectivenessForHand(EvaluationHandSetup.left),
                ),
                HandComparisonRow(
                  'Precisión',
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
