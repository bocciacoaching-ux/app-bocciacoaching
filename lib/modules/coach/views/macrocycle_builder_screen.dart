import 'package:flutter/material.dart';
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
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(tooltip: 'Volver',
          icon: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text(
          'Nuevo macrociclo',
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
                title: 'Nuevo macrociclo',
                subtitle: 'Paso ${_currentStep + 1} de 4 · ${const ['Datos', 'Fechas', 'Eventos', 'Vista previa'][_currentStep]}',
                icon: Icons.edit_calendar_outlined,
                bottom: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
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
                  ElevatedButton(
                    onPressed: details.onStepContinue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryFill,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(120, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _currentStep == 2
                          ? 'Calcular'
                          : _currentStep == 3
                              ? 'Recalcular'
                              : 'Siguiente',
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  if (_currentStep > 0)
                    TextButton(
                      onPressed: details.onStepCancel,
                      child: const Text('Anterior'),
                    ),
                ],
              ),
            );
          },
          steps: [
            // ── Paso 1: Datos básicos ──────────────────────────────
            Step(
              title: const Text('Datos del macrociclo',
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
              title: const Text('Período del macrociclo',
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
              title: const Text('Eventos del año',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: _events.isNotEmpty
                  ? Text('${_events.length} eventos')
                  : null,
              isActive: _currentStep >= 2,
              state: _currentStep > 2
                  ? StepState.complete
                  : StepState.indexed,
              content: _buildStep3Events(),
            ),

            // ── Paso 4: Vista previa y guardar ─────────────────────
            Step(
              title: const Text('Vista previa y guardar',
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
          decoration: const InputDecoration(
            labelText: 'Nombre del macrociclo',
            hintText: 'Ej: Macrociclo 2026 – Temporada Principal',
            prefixIcon: Icon(Icons.edit_note),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'El nombre es requerido';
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
          decoration: const InputDecoration(
            labelText: 'Notas (opcional)',
            hintText: 'Observaciones generales...',
            prefixIcon: Icon(Icons.notes_outlined),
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
          'Atleta',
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
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline,
                    color: AppColors.warning, size: 20),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'Este equipo aún no tiene atletas. Agrégalos desde "Atletas" para poder crearles un macrociclo.',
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
            decoration: const InputDecoration(
              hintText: 'Seleccionar atleta',
              prefixIcon: Icon(Icons.person_outline),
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
              if (value == null) return 'Selecciona un atleta';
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
          'Selecciona las dos fechas del año que definen el macrociclo.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpace.s16),

        // Fecha de inicio
        _buildDateSelector(
          label: 'Fecha de inicio',
          icon: Icons.play_arrow_outlined,
          date: _startDate,
          onTap: () => _selectDate(isStart: true),
        ),
        const SizedBox(height: AppSpace.s12),

        // Fecha de fin
        _buildDateSelector(
          label: 'Fecha de fin',
          icon: Icons.stop_outlined,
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
        Text('Modelo de planificación', style: AppTextStyles.titleMedium),
        const SizedBox(height: AppSpace.s8),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: Macrocycle.blockModel,
                icon: Icon(Icons.view_week_rounded),
                label: Text('Por bloques (ATR)'),
              ),
              ButtonSegment(
                value: Macrocycle.classicModel,
                icon: Icon(Icons.timeline_rounded),
                label: Text('Clásico'),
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
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(isBlock ? Icons.lightbulb_outline_rounded : Icons.info_outline_rounded,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  isBlock
                      ? 'Sin etapas: la temporada se organiza en ciclos de 6 a 10 semanas con tres bloques concentrados: '
                          'Acumulación (volumen y técnica de base), Transformación (intensidad, '
                          'precisión y táctica) y Realización (descarga y pico para la competencia). '
                          'Tras cada competencia se programa una semana de recuperación.'
                      : 'Periodización tradicional: preparatorio general, preparatorio especial, '
                          'competitivo y transición, con varias capacidades trabajadas a la vez.',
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
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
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
                        : 'Seleccionar fecha',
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
            Icon(Icons.calendar_today,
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
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline,
              color: AppColors.primary, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'Duración: $days días ($weeks semanas aprox.)',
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
      helpText: 'Inicio y fin de la temporada',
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
              ? 'Agrega los eventos de la temporada. Cada competencia cierra un ciclo de bloques (Acumulación, Transformación y Realización) y después viene una semana de recuperación.'
              : 'Agrega los eventos de la temporada. Las competencias definen las etapas: 2 semanas antes empieza el Preparatorio Especial y después de la última viene la Transición.',
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpace.s16),

        // Botón agregar evento
        OutlinedButton.icon(
          onPressed: _showAddEventDialog,
          icon: const Icon(Icons.add),
          label: const Text('Agregar evento'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: BorderSide(color: AppColors.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            minimumSize: const Size(double.infinity, 44),
          ),
        ),
        const SizedBox(height: AppSpace.s12),

        // Lista de eventos
        if (_events.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpace.s20),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.event_outlined,
                      color: AppColors.iconMuted, size: 40),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    'Sin eventos agregados',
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

  Widget _buildEventCard(MacrocycleEvent event, int index) {
    final color = _colorForEventType(event.type);
    return GestureDetector(
      onTap: () => _showAddEventDialog(editIndex: index),
      child: Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s8, vertical: AppSpace.s2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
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
                    if (event.location != null &&
                        event.location!.isNotEmpty) ...[
                      const SizedBox(width: AppSpace.s8),
                      Icon(Icons.location_on_outlined,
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
                  '${_formatDate(event.startDate)} – ${_formatDate(event.endDate)} (${event.durationDays} días)',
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
            icon: Icon(Icons.close,
                color: AppColors.iconMuted, size: 18),
            tooltip: 'Eliminar',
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
              helpText: 'Fechas del evento',
            );
            if (range == null) return;
            setDialogState(() {
              eventStart = range.start;
              eventEnd = range.end;
            });
          }

          return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(editing == null ? 'Agregar evento' : 'Editar evento'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Tipo de evento
                DropdownButtonFormField<EventType>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(
                    labelText: 'Tipo de evento',
                    prefixIcon: Icon(Icons.category_outlined),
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
                  decoration: const InputDecoration(
                    labelText: 'Nombre del evento',
                    hintText: 'Ej: Panamericano 2026',
                    prefixIcon: Icon(Icons.edit),
                  ),
                ),
                const SizedBox(height: AppSpace.s12),

                // Ciudad (catálogo) + sede
                PlaceSearchField(
                  initialCode: placeCode,
                  label: 'Ciudad (opcional)',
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
                  decoration: const InputDecoration(
                    labelText: 'Sede o escenario (opcional)',
                    hintText: 'Ej: Coliseo Happy Lora',
                    prefixIcon: Icon(Icons.stadium_outlined),
                  ),
                ),
                const SizedBox(height: AppSpace.s16),

                // Fechas del evento
                Row(
                  children: [
                    Expanded(
                      child: _dialogDateButton(
                        label: 'Inicio',
                        date: eventStart,
                        onTap: () => pickEventRange(),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: _dialogDateButton(
                        label: 'Fin',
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
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameCtrl.text.trim().isEmpty ||
                    eventStart == null ||
                    eventEnd == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    AppNotice.snackBar('Completa nombre y fechas del evento', type: NoticeType.warning),
                  );
                  return;
                }

                if (eventEnd!.isBefore(eventStart!)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    AppNotice.snackBar('El evento no puede terminar antes de empezar'),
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
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryFill,
                foregroundColor: AppColors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(editing == null ? 'Agregar' : 'Guardar'),
            ),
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
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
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
              date != null ? _formatDate(date) : 'Seleccionar',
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
              Text('Calculando macrociclo...'),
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
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: Text(
            _planningModel == Macrocycle.blockModel
                ? 'Presiona "Calcular" para ver los bloques (mesociclos) y semanas antes de guardar.'
                : 'Presiona "Calcular" para ver etapas, mesociclos y semanas antes de guardar.',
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
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.primary20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(macro.name, style: AppTextStyles.titleMedium),
              const SizedBox(height: AppSpace.s4),
              Text(
                'Atleta: ${macro.athleteName}',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Divider(height: 20),
              _previewRow(
                  'Duración', '${macro.totalWeeks} semanas (${macro.totalDays} días)'),
              _previewRow('Modelo',
                  macro.isBlockModel ? 'Por bloques (ATR)' : 'Clásico'),
              // El modelo por bloques (ATR) no tiene etapas.
              if (!macro.isBlockModel) _previewRow('Etapas', '${macro.periods.length}'),
              _previewRow('Mesociclos', '${macro.mesocycles.length}'),
              _previewRow('Microciclos', '${macro.microcycles.length}'),
              _previewRow('Eventos', '${macro.events.length}'),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s16),

        if (_mesoDistributions.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.infoBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(children: [
              Icon(Icons.tune_rounded, color: AppColors.info, size: 18),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'Las semanas usan tu distribución por mesociclo (${_mesoDistributions.length} de ${MesocycleType.values.length} tipos definidos).',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.info, fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpace.s12),
        ],

        // ── Plan anual (como el Excel), interactivo ──────────────────
        _previewSectionTitle('Plan anual'),
        Text(
          'Toca una semana para editar sus cargas: tipo de microciclo, pico de rendimiento y distribución del entrenamiento.',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        if (typeProvider.usingDefaults && !typeProvider.isLoading)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s8),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            ),
            child: Row(children: [
              Icon(Icons.info_outline, color: AppColors.primary, size: 16),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'Usando tipos de microciclo por defecto.',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.primary),
                ),
              ),
              TextButton(
                onPressed: () => typeProvider.loadAll(force: true),
                child: const Text('Actualizar'),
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
            'Se guardan con el macrociclo.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
        ],

        const SizedBox(height: AppSpace.s20),

        // Botón guardar
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _saveMacrocycle,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(_saving ? 'Guardando…' : 'Guardar macrociclo'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              foregroundColor: AppColors.white,
              minimumSize: const Size(double.infinity, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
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
            AppNotice.snackBar('Ingresa un nombre para el macrociclo', type: NoticeType.warning),
          );
          return;
        }
        if (_selectedAthleteId == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('Selecciona el atleta del macrociclo', type: NoticeType.warning),
          );
          return;
        }
        setState(() => _currentStep = 1);
        break;

      case 1:
        if (_startDate == null || _endDate == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('Selecciona ambas fechas', type: NoticeType.warning),
          );
          return;
        }
        if (!_endDate!.isAfter(_startDate!)) {
          ScaffoldMessenger.of(context).showSnackBar(
            AppNotice.snackBar('La fecha de fin debe ser posterior a la de inicio', type: NoticeType.error),
          );
          return;
        }
        setState(() => _currentStep = 2);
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
      AppNotice.snackBar('Macrociclo "${macrocycleToSave.name}" guardado exitosamente', type: NoticeType.success),
    );

    Navigator.of(context).pop();
  }

  // ══════════════════════════════════════════════════════════════════════
  // HELPERS
  // ══════════════════════════════════════════════════════════════════════

  String _formatDate(DateTime date) {
    final months = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'
    ];
    return '${date.day} ${months[date.month - 1]}';
  }

  String _formatDateFull(DateTime date) {
    final months = [
      'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
      'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'
    ];
    return '${date.day} de ${months[date.month - 1]} de ${date.year}';
  }
}
