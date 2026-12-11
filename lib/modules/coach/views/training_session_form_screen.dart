import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/services/availability_service.dart';
import '../../../data/models/training_session.dart';
import '../../../data/providers/training_session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
/// Pantalla de formulario para crear o editar una sesión de entrenamiento.
///
/// Si se recibe un [TrainingSession] existente, se usa en modo edición.
/// Si no, se crea una nueva sesión con las 4 partes predeterminadas.
class TrainingSessionFormScreen extends StatefulWidget {
  /// ID del microciclo al que pertenece la sesión.
  final String microcycleId;

  /// Nombre descriptivo del microciclo (para mostrar en header).
  final String? microcycleLabel;

  /// Sesión existente para editar (null = modo creación).
  final TrainingSession? session;

  /// Día preseleccionado al crear desde la semana ("Lunes", "Martes"…).
  final String? initialDay;

  const TrainingSessionFormScreen({
    super.key,
    required this.microcycleId,
    this.microcycleLabel,
    this.session,
    this.initialDay,
  });

  @override
  State<TrainingSessionFormScreen> createState() =>
      _TrainingSessionFormScreenState();
}

class _TrainingSessionFormScreenState
    extends State<TrainingSessionFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late String _selectedDay;
  late final TextEditingController _durationCtrl;
  late final TextEditingController _throwPercentageCtrl;
  late final TextEditingController _totalThrowsBaseCtrl;

  TimeOfDay? _startTime;
  TimeOfDay? _endTime;
  bool _isSaving = false;

  /// Disponibilidad del atleta en esta semana y sesiones que ya tiene (para advertir).
  MicrocycleAvailability? _availability;

  int get _dayNumber => DayOfWeek.values.indexWhere((d) => d.label == _selectedDay) + 1;

  /// Advertencias del día y hora elegidos (vacía si todo está bien o si el atleta no la definió).
  List<String> get _warnings => _availability?.warningsFor(_dayNumber, time: _startTime) ?? const [];

  bool get _isEditing => widget.session != null;

  @override
  void initState() {
    super.initState();
    final s = widget.session;
    _selectedDay = s?.dayOfWeek ?? widget.initialDay ?? DayOfWeek.lunes.label;
    _durationCtrl = TextEditingController(
      text: s != null ? '${s.duration}' : '120',
    );
    _throwPercentageCtrl = TextEditingController(
      text: s != null ? s.throwPercentage.toStringAsFixed(0) : '100',
    );
    _totalThrowsBaseCtrl = TextEditingController(
      text: s != null ? '${s.totalThrowsBase}' : '60',
    );
    if (s?.startTime != null) {
      _startTime =
          TimeOfDay(hour: s!.startTime!.hour, minute: s.startTime!.minute);
    }
    if (s?.endTime != null) {
      _endTime =
          TimeOfDay(hour: s!.endTime!.hour, minute: s.endTime!.minute);
    }
    _loadAvailability();
  }

  Future<void> _loadAvailability() async {
    final r = await AvailabilityService.instance
        .forMicrocycle(widget.microcycleId, excludeSessionId: widget.session?.trainingSessionId);
    if (!mounted || !r.ok) return;
    setState(() => _availability = r.data);
  }

  @override
  void dispose() {
    _durationCtrl.dispose();
    _throwPercentageCtrl.dispose();
    _totalThrowsBaseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(tooltip: 'Volver',
          icon: Icon(Icons.arrow_back, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _isEditing ? 'Editar Sesión' : 'Nueva Sesión',
          style: AppTextStyles.titleLarge,
        ),
        centerTitle: true,
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.microcycleLabel != null) ...[
                _buildMicrocycleInfo(),
                const SizedBox(height: AppSpace.s20),
              ],
              _buildDaySelector(),
              _buildAvailabilityInfo(),
              const SizedBox(height: AppSpace.s20),
              _buildDurationField(),
              const SizedBox(height: AppSpace.s20),
              _buildTimeFields(),
              const SizedBox(height: AppSpace.s20),
              _buildThrowsSection(),
              const SizedBox(height: AppSpace.s20),
              _buildThrowsPreview(),
              const SizedBox(height: AppSpace.s32),
              _buildSaveButton(),
              const SizedBox(height: AppSpace.s16),
            ],
          ),
        ),
      ),
    );
  }

  // ── Info del microciclo ──────────────────────────────────────────

  Widget _buildMicrocycleInfo() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.primary20),
      ),
      child: Row(
        children: [
          Icon(Icons.grid_view_outlined,
              color: AppColors.primary, size: 20),
          const SizedBox(width: AppSpace.s8),
          Text(
            widget.microcycleLabel!,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ── Selector de día ──────────────────────────────────────────────

  Widget _buildDaySelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Día de la semana'),
        const SizedBox(height: AppSpace.s8),
        Wrap(
          spacing: AppSpace.s8,
          runSpacing: AppSpace.s8,
          children: DayOfWeek.values.map((day) {
            final isSelected = day.label == _selectedDay;
            final number = DayOfWeek.values.indexOf(day) + 1;
            final a = _availability;
            // Día que el atleta marcó como no disponible: se ve tachado (se puede elegir igual).
            final unavailable = a != null && a.availability.isSet && !a.availability.day(number).available;
            final existing = a?.sessionsOn(number) ?? 0;
            return GestureDetector(
              onTap: () => setState(() => _selectedDay = day.label),
              child: Tooltip(
                message: unavailable
                    ? '${a!.athleteName.split(' ').first} no puede entrenar este día'
                    : existing > 0
                        ? 'Ya tiene $existing ${existing == 1 ? 'sesión' : 'sesiones'} este día'
                        : day.label,
                child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s16, vertical: AppSpace.s8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryFill
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.border,
                  ),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (unavailable) ...[
                    Icon(Icons.block_rounded, size: 14, color: isSelected ? AppColors.white : AppColors.warning),
                    const SizedBox(width: AppSpace.s4),
                  ],
                  Text(
                    day.label,
                    style: TextStyle(
                      fontSize: AppType.bodySm,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected
                          ? AppColors.white
                          : (unavailable ? AppColors.iconMuted : AppColors.textPrimary),
                      decoration: unavailable && !isSelected ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (existing > 0) ...[
                    const SizedBox(width: AppSpace.s4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: 1),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.surface : AppColors.primary10,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('$existing',
                          style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primary)),
                    ),
                  ],
                ]),
              ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ── Disponibilidad del atleta ─────────────────────────────────────

  Widget _buildAvailabilityInfo() {
    final a = _availability;
    if (a == null) return const SizedBox.shrink();
    final first = a.athleteName.split(' ').first;
    if (!a.availability.isSet) {
      return Padding(
        padding: const EdgeInsets.only(top: AppSpace.s8),
        child: Text('$first aún no ha indicado sus días de entrenamiento.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
      );
    }
    final day = a.availability.day(_dayNumber);
    final existing = a.sessionsOn(_dayNumber);
    final warnings = _warnings;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Disponibilidad de $first el ${day.name.toLowerCase()}: ${day.summary}'
          '${existing > 0 ? ' · ya tiene $existing ${existing == 1 ? 'sesión' : 'sesiones'}' : ''}',
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        if ((a.availability.notes ?? '').isNotEmpty) ...[
          const SizedBox(height: AppSpace.s4),
          Text('Nota: “${a.availability.notes}”',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontStyle: FontStyle.italic)),
        ],
        if (warnings.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.warning.withValues(alpha: 0.45)),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final w in warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s2),
                      child: Text(w, style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary)),
                    ),
                ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  // ── Duración ─────────────────────────────────────────────────────

  Widget _buildDurationField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Duración (minutos)'),
        const SizedBox(height: AppSpace.s8),
        TextFormField(
          controller: _durationCtrl,
          keyboardType: TextInputType.number,
          validator: (v) {
            if (v == null || v.isEmpty) return 'Requerido';
            final n = int.tryParse(v);
            if (n == null || n <= 0) return 'Debe ser mayor a 0';
            return null;
          },
          decoration: _inputDecoration(
            hint: 'Ej. 120',
            prefixIcon: Icons.timer_outlined,
          ),
        ),
      ],
    );
  }

  // ── Horarios ─────────────────────────────────────────────────────

  Widget _buildTimeFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fieldLabel('Horario (opcional)'),
        const SizedBox(height: AppSpace.s8),
        Row(
          children: [
            Expanded(
              child: _timePicker(
                label: 'Inicio',
                value: _startTime,
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _startTime ?? const TimeOfDay(hour: 8, minute: 0),
                  );
                  if (picked != null) setState(() => _startTime = picked);
                },
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _timePicker(
                label: 'Fin',
                value: _endTime,
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _endTime ?? const TimeOfDay(hour: 10, minute: 0),
                  );
                  if (picked != null) setState(() => _endTime = picked);
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _timePicker({
    required String label,
    required TimeOfDay? value,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.borderStrong),
        ),
        child: Row(
          children: [
            Icon(
              value != null ? Icons.access_time_filled : Icons.access_time,
              size: 20,
              color: value != null ? AppColors.primary : AppColors.iconMuted,
            ),
            const SizedBox(width: AppSpace.s8),
            Text(
              value != null
                  ? '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}'
                  : label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: value != null
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Lanzamientos ─────────────────────────────────────────────────

  Widget _buildThrowsSection() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sports_baseball_outlined,
                  size: 20, color: AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              Text(
                'Lanzamientos',
                style: AppTextStyles.titleMedium.copyWith(fontSize: AppType.body),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          TextFormField(
            controller: _totalThrowsBaseCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Requerido';
              final n = int.tryParse(v);
              if (n == null || n < 0) return 'Debe ser un número válido';
              return null;
            },
            decoration: _inputDecoration(
              hint: 'Ej. 60',
              label: 'Base total de lanzamientos',
              prefixIcon: Icons.sports_baseball,
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          TextFormField(
            controller: _throwPercentageCtrl,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Requerido';
              final n = double.tryParse(v);
              if (n == null || n < 0 || n > 100) {
                return 'Debe ser entre 0 y 100';
              }
              return null;
            },
            decoration: _inputDecoration(
              hint: 'Ej. 100',
              label: 'Porcentaje de lanzamientos (%)',
              prefixIcon: Icons.percent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThrowsPreview() {
    final base = int.tryParse(_totalThrowsBaseCtrl.text) ?? 0;
    final pct = double.tryParse(_throwPercentageCtrl.text) ?? 0;
    final calculated = ((pct / 100.0) * base).round();

    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.chart2.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.chart2.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.calculate_outlined,
              color: AppColors.chart2, size: 22),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Máximo de lanzamientos calculado',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.chart2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$calculated lanzamientos',
                  style: AppTextStyles.headlineMedium.copyWith(
                    color: AppColors.chart2,
                    fontSize: AppType.title,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Botón guardar ────────────────────────────────────────────────

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isSaving ? null : _saveSession,
        icon: _isSaving
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: AppColors.white,
                  strokeWidth: 2,
                ),
              )
            : Icon(_isEditing ? Icons.save_outlined : Icons.add),
        label: Text(_isEditing ? 'Guardar Cambios' : 'Crear Sesión'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryFill,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.actionPrimaryDisabled,
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  // ── Guardar ──────────────────────────────────────────────────────

  Future<void> _saveSession() async {
    if (!_formKey.currentState!.validate()) return;

    // Día u hora fuera de la disponibilidad del atleta: se advierte y se puede seguir.
    final warnings = _warnings;
    if (warnings.isNotEmpty) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          icon: Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 32),
          title: const Text('Fuera de la disponibilidad del atleta'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final w in warnings) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s6), child: Text('• $w')),
            const SizedBox(height: AppSpace.s4),
            const Text('¿Quieres programarla de todas formas?',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cambiar día')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.warningFill),
              child: const Text('Programar igual'),
            ),
          ],
        ),
      );
      if (go != true || !mounted) return;
    }

    setState(() => _isSaving = true);

    final provider = context.read<TrainingSessionProvider>();
    final duration = int.tryParse(_durationCtrl.text) ?? 0;
    final pct = double.tryParse(_throwPercentageCtrl.text) ?? 0;
    final base = int.tryParse(_totalThrowsBaseCtrl.text) ?? 0;
    final now = DateTime.now();

    DateTime? startDt;
    if (_startTime != null) {
      startDt = DateTime(
          now.year, now.month, now.day, _startTime!.hour, _startTime!.minute);
    }
    DateTime? endDt;
    if (_endTime != null) {
      endDt = DateTime(
          now.year, now.month, now.day, _endTime!.hour, _endTime!.minute);
    }

    String? error;

    if (_isEditing) {
      final updated = widget.session!.copyWith(
        dayOfWeek: _selectedDay,
        duration: duration,
        throwPercentage: pct,
        totalThrowsBase: base,
        startTime: startDt,
        endTime: endDt,
      );
      error = await provider.updateSession(updated);
    } else {
      error = await provider.createSessionWithDefaultParts(
        microcycleId: widget.microcycleId,
        dayOfWeek: _selectedDay,
        duration: duration,
        throwPercentage: pct,
        totalThrowsBase: base,
        startTime: startDt,
        endTime: endDt,
      );
    }

    if (!mounted) return;

    setState(() => _isSaving = false);

    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(_isEditing
              ? 'Sesión actualizada exitosamente'
              : 'Sesión creada exitosamente', type: NoticeType.success),
      );
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar(error, type: NoticeType.error),
      );
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────

  Widget _fieldLabel(String text) {
    return Text(
      text,
      style: AppTextStyles.bodyMedium.copyWith(
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
    );
  }

  InputDecoration _inputDecoration({
    String? hint,
    String? label,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      labelText: label,
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, color: AppColors.primary, size: 20)
          : null,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide:
            BorderSide(color: AppColors.primary, width: 1.5),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      filled: true,
      fillColor: AppColors.surface,
    );
  }
}
