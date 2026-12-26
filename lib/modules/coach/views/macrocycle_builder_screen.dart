import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import '../../../data/models/microcycle_type_dto.dart';
import '../../../core/services/mesocycle_distribution_service.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../data/providers/microcycle_type_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../widgets/macro_plan_chart.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../shared/widgets/date_range_pick.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';
import '../../../core/services/competition_service.dart';
/// Pantalla para construir un macrociclo nuevo.
///
/// Flujo:
/// 1. Seleccionar atleta
/// 2. Definir nombre del macrociclo
/// 3. Seleccionar fecha inicio y fecha fin del año
/// 4. Agregar eventos (competencias, concentraciones, etc.)
/// 5. Calcular y visualizar el macrociclo
class MacrocycleBuilderScreen extends StatefulWidget {
  const MacrocycleBuilderScreen({super.key});

  @override
  State<MacrocycleBuilderScreen> createState() =>
      _MacrocycleBuilderScreenState();
}

class _MacrocycleBuilderScreenState extends State<MacrocycleBuilderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _notesController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  String? _selectedAthleteId;
  String _selectedAthleteName = '';
  final List<MacrocycleEvent> _events = [];

  /// Convocatorias del atleta: se traen al pasar al paso de eventos y entran
  /// como competencias (su id empieza por [_convocationPrefix]).
  static const _convocationPrefix = 'comp-';
  String? _convocationKey;
  int _convocationsAdded = 0;
  List<Competition> _convocationsOutside = const [];

  int _currentStep = 0;
  bool _isCalculating = false;
  bool _saving = false;
  Macrocycle? _previewMacrocycle;

  /// Porcentajes por tipo de mesociclo definidos por el entrenador.
  Map<MesocycleType, TrainingDistribution> _mesoDistributions = const {};

  /// Modelo de planificación: por bloques (ATR) o clásico (Matveiev).
  String _planningModel = Macrocycle.blockModel;

  /// Mapa de número de microciclo → tipo de microciclo seleccionado del backend.
  final Map<int, MicrocycleTypeDto> _microcycleTypeAssignments = {};

  /// Semanas cuyas cargas editó el entrenador en el plan (se guardan tal cual).
  final Set<int> _customLoads = {};

  /// Semana abierta en el editor de cargas (se resalta en el plan).
  int? _editingWeek;

  @override
  void initState() {
    super.initState();
    // Cargar tipos de microciclo desde la API al abrir el builder
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MicrocycleTypeProvider>().loadAll();
      MesocycleDistributionService.instance.customMap().then((map) {
        if (!mounted) return;
        setState(() => _mesoDistributions = map);
        _invalidatePreview();
      });
      // Atletas del equipo para elegir a quién es el macrociclo.
      final teams = context.read<TeamProvider>();
      if (teams.selectedTeam != null && teams.members.isEmpty && !teams.isMembersLoading) {
        teams.fetchMembers(teams.selectedTeam!.teamId);
      }
    });
    _nameController.addListener(_invalidatePreview);
  }

  /// Cualquier cambio en los datos invalida la vista previa calculada.
  void _invalidatePreview() {
    if (_previewMacrocycle != null) {
      setState(() {
        _previewMacrocycle = null;
        _microcycleTypeAssignments.clear();
        _customLoads.clear();
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: Icon(Symbols.arrow_back_ios_new_rounded, size: 18, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'macrocycleBuilder.nuevoMacrociclo'.tr,
          style: AppTextStyles.titleLarge,
        ),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: AppColors.primary,
                  secondary: AppColors.secondary,
                ),
            canvasColor: AppColors.background,
          ),
          child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, 0),
              child: MacroHeader(
                title: 'macrocycleBuilder.nuevoMacrociclo'.tr,
                subtitle: 'bld.paso'.trParams({
                  'a': '${_currentStep + 1}',
                  'b': ['bld.datos'.tr, 'macrocycleDetail.fechas'.tr, 'macrocycleDetail.eventos'.tr, 'bld.vistaPrevia'.tr][_currentStep],
                }),
                icon: Symbols.edit_calendar_rounded,
                bottom: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: LinearProgressIndicator(
                    value: (_currentStep + 1) / 4,
                    minHeight: 6,
                    backgroundColor: AppColors.onColorOverlay,
                    valueColor: AlwaysStoppedAnimation(AppColors.secondary),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Stepper(
          currentStep: _currentStep,
          onStepContinue: _onStepContinue,
          onStepCancel: _onStepCancel,
          onStepTapped: (step) {
            if (step < _currentStep) {
              setState(() => _currentStep = step);
            }
          },
          type: StepperType.vertical,
          controlsBuilder: (context, details) {
            return Padding(
              padding: const EdgeInsets.only(top: AppSpace.s16),
              child: Row(
                children: [
                  AppButton.primary(onPressed: details.onStepContinue, size: AppButtonSize.sm, child: Text(
                      _currentStep == 2
                          ? 'macrocycleBuilder.calcular'.tr
                          : _currentStep == 3
                              ? 'macrocycleBuilder.recalcular'.tr
                              : 'ag.siguiente'.tr,
                    )),
                  const SizedBox(width: AppSpace.s12),
                  if (_currentStep > 0)
                    TextButton(
                      onPressed: details.onStepCancel,
                      child: Text('ag.anterior'.tr),
                    ),
                ],
              ),
            );
          },
          steps: [
            // ── Paso 1: Datos básicos ──────────────────────────────
            Step(
              title: Text('macrocycleDetail.datosMacrociclo'.tr,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _nameController.text.isNotEmpty
                  ? Text(_nameController.text)
                  : null,
              isActive: _currentStep >= 0,
              state: _currentStep > 0
                  ? StepState.complete
                  : StepState.indexed,
              content: _buildStep1BasicData(),
            ),

            // ── Paso 2: Fechas ─────────────────────────────────────
            Step(
              title: Text('macrocycleBuilder.periodoMacrociclo'.tr,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _startDate != null && _endDate != null
                  ? Text(
                      '${_formatDate(_startDate!)} — ${_formatDate(_endDate!)}')
                  : null,
              isActive: _currentStep >= 1,
              state: _currentStep > 1
                  ? StepState.complete
                  : StepState.indexed,
              content: _buildStep2Dates(),
            ),

            // ── Paso 3: Eventos ────────────────────────────────────
            Step(
              title: Text('macrocycleBuilder.eventosAno'.tr,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _events.isNotEmpty
                  ? Text('macrocycleDetail.eventos2'.trParams({'a': '${_events.length}'}))
                  : null,
              isActive: _currentStep >= 2,
              state: _currentStep > 2
                  ? StepState.complete
                  : StepState.indexed,
              content: _buildStep3Events(),
            ),

            // ── Paso 4: Vista previa y guardar ─────────────────────
            Step(
              title: Text('macrocycleBuilder.vistaPreviaGuardar'.tr,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              isActive: _currentStep >= 3,
              state: _currentStep > 3
                  ? StepState.complete
                  : StepState.indexed,
              content: _buildStep4Preview(),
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

  // ══════════════════════════════════════════════════════════════════════
  // PASO 1: Datos básicos
  // ══════════════════════════════════════════════════════════════════════

  Widget _buildStep1BasicData() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Nombre del macrociclo
        TextFormField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: 'macrocycleBuilder.nombreMacrociclo'.tr,
            hintText: 'macrocycleBuilder.ejMacrociclo2026Temporada'.tr,
            prefixIcon: Icon(Symbols.edit_note_rounded),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'macrocycleBuilder.nombreEsRequerido'.tr;
            }
            return null;
          },
        ),
        const SizedBox(height: AppSpace.s16),

        // Selección de atleta
        _buildAthleteSelector(),
        const SizedBox(height: AppSpace.s16),

        // Notas
        TextFormField(
          controller: _notesController,
          decoration: InputDecoration(
            labelText: 'comp.notas'.tr,
            hintText: 'macrocycleBuilder.observacionesGenerales'.tr,
            prefixIcon: Icon(Symbols.notes_rounded),
          ),
          maxLines: 3,
        ),
      ],
    );
  }

  Widget _buildAthleteSelector() {
    final teamProvider = context.watch<TeamProvider>();
    final members = teamProvider.members;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'bc.atleta'.tr,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        if (members.isEmpty && teamProvider.isMembersLoading)
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.s12),
            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
          )
        else if (members.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpace.s16),
            decoration: BoxDecoration(
              color: AppColors.warningBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Symbols.info_rounded,
                    color: AppColors.warning, size: 20),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'macrocycleBuilder.esteEquipoAunNo'.tr,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: AppSpace.s8),
        if (members.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            // La key se deriva del valor: si cambia por codigo (p. ej. al
            // cambiar de equipo) el campo se reconstruye con el nuevo valor.
            key: ValueKey(
                'athlete-${members.any((m) => m.userId == _selectedAthleteId) ? _selectedAthleteId : null}'),
            initialValue: members.any((m) => m.userId == _selectedAthleteId)
                ? _selectedAthleteId
                : null,
            decoration: InputDecoration(
              hintText: 'sx.seleccionarAtleta'.tr,
              prefixIcon: Icon(Symbols.person_outline_rounded),
            ),
            items: members
                .map((m) => DropdownMenuItem(
                      value: m.userId,
                      child: Text(m.fullName),
                    ))
                .toList(),
            onChanged: (value) {
              _invalidatePreview();
              setState(() {
                _selectedAthleteId = value;
                _selectedAthleteName = members
                    .firstWhere((m) => m.userId == value)
                    .fullName;
              });
            },
            validator: (value) {
              if (value == null) return 'macrocycleBuilder.seleccionaAtleta'.tr;
              return null;
            },
          ),
        ],
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════════
  // PASO 2: Fechas
  // ══════════════════════════════════════════════════════════════════════

  Widget _buildStep2Dates() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'macrocycleBuilder.seleccionaDosFechasAno'.tr,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpace.s16),

        // Fecha de inicio
        _buildDateSelector(
          label: 'macrocycleBuilder.fechaInicio'.tr,
          icon: Symbols.play_arrow_rounded,
          date: _startDate,
          onTap: () => _selectDate(isStart: true),
        ),
        const SizedBox(height: AppSpace.s12),

        // Fecha de fin
        _buildDateSelector(
          label: 'macrocycleBuilder.fechaFin'.tr,
          icon: Symbols.stop_rounded,
          date: _endDate,
          onTap: () => _selectDate(isStart: false),
        ),

        if (_startDate != null && _endDate != null) ...[
          const SizedBox(height: AppSpace.s16),
          _buildDateSummary(),
        ],
        const SizedBox(height: AppSpace.s20),
        _buildPlanningModelSelector(),
      ],
    );
  }

  Widget _buildPlanningModelSelector() {
    final isBlock = _planningModel == Macrocycle.blockModel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('macrocycleBuilder.modeloPlanificacion'.tr, style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpace.s8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: [
              ButtonSegment(
                value: Macrocycle.blockModel,
                icon: Icon(Symbols.view_week_rounded),
                label: Text('macrocycleBuilder.porBloquesAtr'.tr),
              ),
              ButtonSegment(
                value: Macrocycle.classicModel,
                icon: Icon(Symbols.timeline_rounded),
                label: Text('macrocycleBuilder.clasico'.tr),
              ),
            ],
            selected: {_planningModel},
            showSelectedIcon: false,
            onSelectionChanged: (value) {
              setState(() => _planningModel = value.first);
              _invalidatePreview();
            },
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(isBlock ? Symbols.lightbulb_outline_rounded : Symbols.info_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  isBlock
                      ? 'macrocycleBuilder.sinEtapasTemporadaOrganiza'.tr
                      : 'macrocycleBuilder.periodizacionTradicionalPreparat'.tr,
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDateSelector({
    required String label,
    required IconData icon,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: date != null ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(icon,
                color: date != null
                    ? AppColors.primary
                    : AppColors.iconMuted,
                size: 22),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    date != null
                        ? _formatDateFull(date)
                        : 'macrocycleBuilder.seleccionarFecha'.tr,
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: date != null
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: date != null
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Symbols.calendar_today_rounded,
                color: AppColors.iconMuted, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildDateSummary() {
    final days = _endDate!.difference(_startDate!).inDays + 1;
    final weeks = (days / 7).ceil();

    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.infoBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Symbols.info_rounded,
              color: AppColors.primary, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'macrocycleBuilder.duracionDiasSemanasAprox'.trParams({'a': '$days', 'b': '$weeks'}),
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Inicio y fin de la temporada en un solo calendario de rango (lo abren ambos botones).
  Future<void> _selectDate({required bool isStart}) async {
    final now = DateTime.now();
    final range = await pickDateRange(
      context,
      start: _startDate,
      end: _endDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: 'macrocycleBuilder.inicioFinTemporada'.tr,
    );
    if (range == null) return;
    _invalidatePreview();
    setState(() {
      _startDate = range.start;
      _endDate = range.end;
    });
  }

  // ══════════════════════════════════════════════════════════════════════
  // PASO 3: Eventos
  // ══════════════════════════════════════════════════════════════════════

  Widget _buildStep3Events() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _planningModel == Macrocycle.blockModel
              ? 'macrocycleBuilder.agregaEventosTemporadaCada'.tr
              : 'macrocycleBuilder.agregaEventosTemporadaCompetenci'.tr,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        if (_convocationsAdded > 0 || _convocationsOutside.isNotEmpty) ...[
          _buildConvocationsNotice(),
          const SizedBox(height: AppSpace.s12),
        ],

        // Botón agregar evento
        AppButton.secondary(onPressed: _showAddEventDialog, icon: const Icon(Symbols.add_rounded), size: AppButtonSize.sm, expand: true, child: Text('macrocycleDetail.agregarEvento'.tr)),
        const SizedBox(height: AppSpace.s12),

        // Lista de eventos
        if (_events.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpace.s20),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Symbols.event_rounded,
                      color: AppColors.iconMuted, size: 40),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    'macrocycleBuilder.sinEventosAgregados'.tr,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ...List.generate(_events.length, (index) {
            final event = _events[index];
            return _buildEventCard(event, index);
          }),
      ],
    );
  }

  Widget _buildConvocationsNotice() {
    final n = _convocationsAdded + _convocationsOutside.length;
    final who = _selectedAthleteName.trim().isEmpty ? 'bc.atleta'.tr : _selectedAthleteName.trim();
    final outside = _convocationsOutside
        .map((c) => '${c.name} (${_formatDate(c.startDate!)})')
        .join(', ');
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Symbols.emoji_events_rounded, color: AppColors.warning, size: 20),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              n == 1
                  ? 'macrocycleBuilder.convocadoA1'.trParams({'a': who})
                  : 'macrocycleBuilder.convocadoA'.trParams({'a': who, 'n': '$n'}),
              style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700, color: AppColors.textStrong),
            ),
            if (_convocationsAdded > 0) ...[
              const SizedBox(height: AppSpace.s2),
              Text('macrocycleBuilder.convocatoriasAgregadas'.tr,
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textPrimary)),
            ],
            if (outside.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s2),
              Text('macrocycleBuilder.convocatoriasFuera'.trParams({'a': outside}),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _buildEventCard(MacrocycleEvent event, int index) {
    final color = _colorForEventType(event.type);
    return GestureDetector(
      onTap: () => _showAddEventDialog(editIndex: index),
      child: Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(AppRadius.xs),
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: AppSpace.s4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s8, vertical: AppSpace.s2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        event.type.label,
                        style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ),
                    if (event.level != null) ...[
                      const SizedBox(width: AppSpace.s6),
                      EventLevelTag(event.level),
                    ],
                    if (event.id.startsWith(_convocationPrefix)) ...[
                      const SizedBox(width: AppSpace.s6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
                        decoration: BoxDecoration(
                          color: AppColors.warningBg,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Text(
                          'macrocycleBuilder.convocatoria'.tr,
                          style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: AppColors.warning),
                        ),
                      ),
                    ],
                    if (event.location != null &&
                        event.location!.isNotEmpty) ...[
                      const SizedBox(width: AppSpace.s8),
                      Icon(Symbols.location_on_rounded,
                          size: 12, color: AppColors.iconMuted),
                      const SizedBox(width: AppSpace.s2),
                      Text(
                        event.location!,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.s4),
                Text(
                  event.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: AppType.body,
                  ),
                ),
                const SizedBox(height: AppSpace.s2),
                Text(
                  'macrocycleBuilder.dias'.trParams({'a': '${_formatDate(event.startDate)}', 'b': '${_formatDate(event.endDate)}', 'c': '${event.durationDays}'}),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              _invalidatePreview();
              setState(() => _events.removeAt(index));
            },
            icon: Icon(Symbols.close_rounded,
                color: AppColors.iconMuted, size: 18),
            tooltip: 'privacySecurity.eliminar'.tr,
          ),
        ],
      ),
      ),
    );
  }

  Color _colorForEventType(EventType type) => MacroStyle.event(type);

  /// Texto de ubicación del evento: la sede si se escribió; si no, la ciudad
  /// elegida del catálogo.
  static String? _eventLocationText(String venue, String? placeName) {
    final v = venue.trim();
    if (v.isNotEmpty) return v;
    return placeName;
  }

  void _showAddEventDialog({int? editIndex}) {
    final editing = editIndex == null ? null : _events[editIndex];
    final nameCtrl = TextEditingController(text: editing?.name ?? '');
    final locationCtrl = TextEditingController(text: editing?.location ?? '');
    // Ciudad del catálogo (DIVIPOLA / ISO 3166) y su nombre para mostrar.
    String? placeCode = editing?.placeCode;
    String? placeName;
    DateTime? eventStart = editing?.startDate;
    DateTime? eventEnd = editing?.endDate;
    EventType selectedType = editing?.type ?? EventType.competencia;
    EventLevel? selectedLevel = editing?.level;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          // Inicio y fin del evento en un solo calendario de rango (dentro de la temporada).
          Future<void> pickEventRange() async {
            final range = await pickDateRange(
              ctx,
              start: eventStart,
              end: eventEnd,
              firstDate: _startDate ?? DateTime(DateTime.now().year - 1),
              lastDate: _endDate ?? DateTime(DateTime.now().year + 2, 12, 31),
              helpText: 'teamMacrocycle.fechasEvento'.tr,
            );
            if (range == null) return;
            setDialogState(() {
              eventStart = range.start;
              eventEnd = range.end;
            });
          }

          return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          title: Text(editing == null ? 'macrocycleDetail.agregarEvento'.tr : 'teamMacrocycle.editarEvento'.tr),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tipo de evento
                DropdownButtonFormField<EventType>(
                  initialValue: selectedType,
                  decoration: InputDecoration(
                    labelText: 'macrocycleBuilder.tipoEvento'.tr,
                    prefixIcon: Icon(Symbols.category_rounded),
                  ),
                  items: EventType.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Row(children: [
                              Icon(MacroStyle.eventIcon(t), size: 18, color: MacroStyle.event(t)),
                              const SizedBox(width: AppSpace.s8),
                              Text(t.label),
                            ]),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedType = value);
                    }
                  },
                ),
                const SizedBox(height: AppSpace.s12),

                // Alcance
                EventLevelPicker(
                  value: selectedLevel,
                  onChanged: (v) => setDialogState(() => selectedLevel = v),
                ),
                const SizedBox(height: AppSpace.s12),

                // Nombre
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'teamMacrocycle.nombreEvento'.tr,
                    hintText: 'macrocycleBuilder.ejPanamericano2026'.tr,
                    prefixIcon: Icon(Symbols.edit_rounded),
                  ),
                ),
                const SizedBox(height: AppSpace.s12),

                // Ciudad (catálogo) + sede
                PlaceSearchField(
                  initialCode: placeCode,
                  label: 'teamMacrocycle.ciudadOpcional'.tr,
                  decoration: (label, icon, {hint}) => InputDecoration(
                    labelText: label,
                    hintText: hint,
                    prefixIcon: Icon(icon),
                  ),
                  onChanged: (p) {
                    placeCode = p?.placeCode;
                    placeName = p?.display;
                  },
                ),
                const SizedBox(height: AppSpace.s12),
                TextField(
                  controller: locationCtrl,
                  decoration: InputDecoration(
                    labelText: 'teamMacrocycle.sedeEscenarioOpcional'.tr,
                    hintText: 'macrocycleBuilder.ejColiseoHappyLora'.tr,
                    prefixIcon: Icon(Symbols.stadium_rounded),
                  ),
                ),
                const SizedBox(height: AppSpace.s16),

                // Fechas del evento
                Row(
                  children: [
                    Expanded(
                      child: _dialogDateButton(
                        label: 'tmx.inicio'.tr,
                        date: eventStart,
                        onTap: () => pickEventRange(),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: _dialogDateButton(
                        label: 'tmx.fin'.tr,
                        date: eventEnd,
                        onTap: () => pickEventRange(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text('comun.cancelar'.tr),
            ),
            AppButton.primary(onPressed: () {
                if (nameCtrl.text.trim().isEmpty ||
                    eventStart == null ||
                    eventEnd == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    AppNotice.snackBar('macrocycleBuilder.completaNombreFechasEvento'.tr, type: NoticeType.warning),
                  );
                  return;
                }

                if (eventEnd!.isBefore(eventStart!)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    AppNotice.snackBar('macrocycleBuilder.eventoNoPuedeTerminar'.tr),
                  );
                  return;
                }

                final event = MacrocycleEvent(
                  id: editing?.id ??
                      DateTime.now().microsecondsSinceEpoch.toString(),
                  name: nameCtrl.text.trim(),
                  type: selectedType,
                  level: selectedLevel,
                  startDate: eventStart!,
                  endDate: eventEnd!,
                  location: _eventLocationText(locationCtrl.text, placeName),
                  placeCode: placeCode,
                );

                _invalidatePreview();
                setState(() {
                  if (editIndex != null) {
                    _events[editIndex] = event;
                  } else {
                    _events.add(event);
                  }
                  _events.sort((a, b) => a.startDate.compareTo(b.startDate));
                });
                Navigator.of(ctx).pop();
              }, expand: true, child: Text(editing == null ? 'eq.agregar'.tr : 'comun.guardar'.tr)),
          ],
        );
        },
      ),
    );
  }

  Widget _dialogDateButton({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppSpace.s2),
            Text(
              date != null ? _formatDate(date) : 'macrocycleDetail.seleccionar'.tr,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight:
                    date != null ? FontWeight.w600 : FontWeight.w400,
                color: date != null
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════
  // PASO 4: Vista previa
  // ══════════════════════════════════════════════════════════════════════

  Widget _buildStep4Preview() {
    if (_isCalculating) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpace.s32),
          child: Column(
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: AppSpace.s16),
              Text('macrocycleBuilder.calculandoMacrociclo'.tr),
            ],
          ),
        ),
      );
    }

    if (_previewMacrocycle == null) {
      return Container(
        padding: const EdgeInsets.all(AppSpace.s20),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Center(
          child: Text(
            _planningModel == Macrocycle.blockModel
                ? 'macrocycleBuilder.presionaCalcularParaVer'.tr
                : 'macrocycleBuilder.presionaCalcularParaVer2'.tr,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final macro = _previewMacrocycle!;
    final typeProvider = context.watch<MicrocycleTypeProvider>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Resumen
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(macro.name, style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpace.s4),
              Text(
                'macrocycleBuilder.atleta'.trParams({'a': '${macro.athleteName}'}),
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Divider(height: 20),
              _previewRow(
                  'macrocycleBuilder.duracion'.tr, 'macrocycleBuilder.semanasDias'.trParams({'a': '${macro.totalWeeks}', 'b': '${macro.totalDays}'})),
              _previewRow('bld.modelo'.tr,
                  macro.isBlockModel ? 'macrocycleBuilder.porBloquesAtr'.tr : 'macrocycleBuilder.clasico'.tr),
              // El modelo por bloques (ATR) no tiene etapas.
              if (!macro.isBlockModel) _previewRow('macrocycleDetail.etapas'.tr, '${macro.periods.length}'),
              _previewRow('macrocycleDetail.mesociclos'.tr, '${macro.mesocycles.length}'),
              _previewRow('bld.microciclos'.tr, '${macro.microcycles.length}'),
              _previewRow('macrocycleDetail.eventos'.tr, '${macro.events.length}'),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s16),

        if (_mesoDistributions.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(children: [
              Icon(Symbols.tune_rounded, color: AppColors.info, size: 18),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'macrocycleBuilder.semanasUsanTuDistribucion'.trParams({'a': '${_mesoDistributions.length}', 'b': '${MesocycleType.values.length}'}),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.info, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpace.s12),
        ],

        // ── Plan anual (como el Excel), interactivo ──────────────────
        _previewSectionTitle('bld.planAnual'.tr),
        Text(
          'macrocycleBuilder.tocaSemanaParaEditar'.tr,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        if (typeProvider.usingDefaults && !typeProvider.isLoading)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s8),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              Icon(Symbols.info_rounded, color: AppColors.primary, size: 16),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'macrocycleBuilder.usandoTiposMicrocicloPor'.tr,
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary),
                ),
              ),
              TextButton(
                onPressed: () => typeProvider.loadAll(force: true),
                child: Text('ticketDetail.actualizar'.tr),
              ),
            ]),
          ),
        MacroPlanChart(
          macrocycle: macro,
          highlightedWeek: _editingWeek,
          customWeeks: _customLoads,
          onWeekTap: (week, index) => _editWeek(week, index, typeProvider.types),
        ),
        if (_customLoads.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          Text(
            '${_customLoads.length} ${_customLoads.length == 1 ? 'semana con cargas editadas' : 'semanas con cargas editadas'}. '
            'bld.seGuardan'.tr,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
        ],

        const SizedBox(height: AppSpace.s20),

        // Botón guardar
        SizedBox(
          width: double.infinity,
          child: AppButton.primary(onPressed: _saving ? null : _saveMacrocycle, icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                  )
                : const Icon(Symbols.save_rounded), expand: true, child: Text(_saving ? 'availability.guardando'.tr : 'macrocycleBuilder.guardarMacrociclo'.tr)),
        ),
      ],
    );
  }

  Widget _previewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: AppTextStyles.bodyMedium
                  .copyWith(color: AppColors.textSecondary)),
          Text(value,
              style: AppTextStyles.bodyMedium
                  .copyWith(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _previewSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Text(
        title,
        style: AppTextStyles.titleMedium.copyWith(fontSize: AppType.body),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════
  // NAVEGACIÓN DE STEPS
  // ══════════════════════════════════════════════════════════════════════

  void _onStepContinue() {
    switch (_currentStep) {
      case 0:
        if (_nameController.text.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('macrocycleBuilder.ingresaNombreParaMacrociclo'.tr, type: NoticeType.warning),
          );
          return;
        }
        if (_selectedAthleteId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('macrocycleBuilder.seleccionaAtletaMacrociclo'.tr, type: NoticeType.warning),
          );
          return;
        }
        setState(() => _currentStep = 1);
        break;

      case 1:
        if (_startDate == null || _endDate == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('macrocycleBuilder.seleccionaAmbasFechas'.tr, type: NoticeType.warning),
          );
          return;
        }
        if (!_endDate!.isAfter(_startDate!)) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('macrocycleBuilder.fechaFinDebeSer'.tr, type: NoticeType.error),
          );
          return;
        }
        setState(() => _currentStep = 2);
        _loadConvocations();
        break;

      case 2:
        setState(() => _currentStep = 3);
        _calculateMacrocycle();
        break;

      case 3:
        _calculateMacrocycle();
        break;
    }
  }

  /// Trae las competencias a las que está convocado el atleta y agrega como
  /// eventos las que caen dentro de las fechas del macro. Si cambian el atleta
  /// o las fechas, se vuelven a traer (las que se quitaron a mano no regresan
  /// mientras no cambien).
  Future<void> _loadConvocations() async {
    final athleteId = _selectedAthleteId;
    final start = _startDate;
    final end = _endDate;
    if (athleteId == null || start == null || end == null) return;
    final key = '$athleteId|${start.toIso8601String()}|${end.toIso8601String()}';
    if (key == _convocationKey) return;
    _convocationKey = key;
    final r = await CompetitionService.instance.convocations(athleteId, from: start, to: end);
    if (!mounted || key != _convocationKey) return;
    final list = r.data ?? const <Competition>[];
    final first = DateUtils.dateOnly(start);
    final last = DateUtils.dateOnly(end);
    final inside = <Competition>[];
    final outside = <Competition>[];
    for (final c in list) {
      final s = c.startDate;
      if (s == null) continue;
      final e = c.endDate ?? s;
      (!DateUtils.dateOnly(s).isBefore(first) && !DateUtils.dateOnly(e).isAfter(last) ? inside : outside).add(c);
    }
    _invalidatePreview();
    setState(() {
      // Las de una carga anterior (otro atleta u otras fechas) se reemplazan.
      _events.removeWhere((e) => e.id.startsWith(_convocationPrefix));
      for (final c in inside) {
        final s = DateUtils.dateOnly(c.startDate!);
        final duplicate = _events.any((e) =>
            DateUtils.isSameDay(e.startDate, s) && e.name.trim().toLowerCase() == c.name.trim().toLowerCase());
        if (duplicate) continue;
        _events.add(MacrocycleEvent(
          id: '$_convocationPrefix${c.id}',
          name: c.name,
          type: EventType.competencia,
          level: EventLevel.parse(c.level),
          startDate: s,
          endDate: DateUtils.dateOnly(c.endDate ?? c.startDate!),
          location: c.location,
          placeCode: c.placeCode,
        ));
      }
      _events.sort((a, b) => a.startDate.compareTo(b.startDate));
      _convocationsAdded = inside.length;
      _convocationsOutside = outside;
    });
  }

  void _onStepCancel() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  void _calculateMacrocycle() {
    setState(() => _isCalculating = true);

    // Obtener coachId y teamId de la sesión / equipo actual
    final session = context.read<SessionProvider>().session;
    final team = context.read<TeamProvider>().selectedTeam;
    final coachId = session?.userId ?? team?.coachId;

    // Simular un pequeño delay para UX
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      final macro = MacrocycleProvider.buildMacrocycle(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        athleteId: _selectedAthleteId!,
        athleteName: _selectedAthleteName,
        name: _nameController.text.trim(),
        startDate: _startDate!,
        endDate: _endDate!,
        events: _events,
        coachId: coachId,
        teamId: team?.teamId,
        notes: _notesController.text.trim().isNotEmpty
            ? _notesController.text.trim()
            : null,
        mesoDistributions: _mesoDistributions,
        planningModel: _planningModel,
      );

      setState(() {
        _previewMacrocycle = macro;
        _isCalculating = false;
        // Un cálculo nuevo descarta las cargas editadas del anterior.
        _customLoads.clear();
        _microcycleTypeAssignments.clear();
      });
    });
  }

  /// Abre el editor de cargas de una semana del plan y aplica el cambio a la vista previa.
  Future<void> _editWeek(Microcycle week, int index, List<MicrocycleTypeDto> types) async {
    setState(() => _editingWeek = week.number);
    final edited = await showWeekLoadsDialog(context, week);
    if (!mounted) return;
    setState(() => _editingWeek = null);
    if (edited == null || _previewMacrocycle == null) return;
    final micros = [..._previewMacrocycle!.microcycles];
    if (index < 0 || index >= micros.length) return;
    micros[index] = edited;
    setState(() {
      _previewMacrocycle = _previewMacrocycle!.copyWith(microcycles: micros);
      _customLoads.add(edited.number);
      // Tipo del catálogo del entrenador para esa semana (días e intensidad de cada día).
      final dto = types.where((t) => MicrocycleType.parse(t.name) == edited.type).firstOrNull;
      if (dto != null) {
        _microcycleTypeAssignments[edited.number] = dto;
      } else {
        _microcycleTypeAssignments.remove(edited.number);
      }
    });
  }

  Future<void> _saveMacrocycle() async {
    if (_previewMacrocycle == null || _saving) return;
    setState(() => _saving = true);

    // Aplicar los tipos de microciclo seleccionados al macrociclo preview
    final enrichedMicrocycles =
        _previewMacrocycle!.microcycles.map((micro) {
      final selected = _microcycleTypeAssignments[micro.number];
      if (selected == null) return micro;
      // El tipo elegido del catálogo define el tipo y la distribución de la semana.
      final type = MicrocycleType.parse(selected.name);
      final mesoType = _previewMacrocycle!.mesocycles
          .where((m) => m.name == micro.mesocycleName)
          .firstOrNull
          ?.type;
      return micro.copyWith(
        type: type,
        // Cargas editadas en el plan: se guardan tal cual. Si no, manda la distribución
        // del tipo de mesociclo (si el entrenador la definió) o la del tipo de semana.
        trainingDistribution: _customLoads.contains(micro.number)
            ? micro.trainingDistribution
            : (mesoType == null ? null : _mesoDistributions[mesoType]) ??
                TrainingDistribution.forMicrocycleType(type),
        microcycleTypeId: selected.microcycleTypeId,
        days: selected.days
            .map((d) => {
                  'dayOfWeek': d.dayOfWeek,
                  'throwPercentage': d.throwPercentage,
                  'isCustom': d.isCustom,
                })
            .toList(),
      );
    }).toList();

    final macrocycleToSave =
        _previewMacrocycle!.copyWith(microcycles: enrichedMicrocycles);

    final error = await context
        .read<MacrocycleProvider>()
        .addMacrocycle(macrocycleToSave);

    if (!mounted) return;
    setState(() => _saving = false);

    if (error != null) {
      showMacroSnack(context, error, error: true);
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar('macrocycleBuilder.macrocicloGuardadoExitosamente'.trParams({'a': '${macrocycleToSave.name}'}), type: NoticeType.success),
    );

    Navigator.of(context).pop();
  }

  // ══════════════════════════════════════════════════════════════════════
  // HELPERS
  // ══════════════════════════════════════════════════════════════════════

  String _formatDate(DateTime date) => fechaCorta(date, year: false);

  String _formatDateFull(DateTime date) => fechaLargaConAnio(date);
}
