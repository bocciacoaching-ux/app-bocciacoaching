import 'package:flutter/material.dart';

import '../../../core/services/session_schedule_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

enum SessionScheduleMode { copy, move }

const _weekdays = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

String scheduleDateLabel(DateTime d) => '${_weekdays[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';

/// Abre "Copiar sesión" o "Mover sesión". Devuelve true si se copió o movió.
Future<bool> showSessionScheduleSheet(BuildContext context, String sessionId, SessionScheduleMode mode) async {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  final body = _ScheduleForm(sessionId: sessionId, mode: mode);
  final changed = wide
      ? await showDialog<bool>(
          context: context,
          builder: (_) => Dialog(
            insetPadding: const EdgeInsets.all(AppSpace.s24),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: body),
          ),
        )
      : await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          builder: (_) => body,
        );
  return changed == true;
}

class _ScheduleForm extends StatefulWidget {
  final String sessionId;
  final SessionScheduleMode mode;
  const _ScheduleForm({required this.sessionId, required this.mode});

  @override
  State<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends State<_ScheduleForm> {
  final _svc = SessionScheduleService.instance;
  SessionScheduleOptions? _opt;
  String? _loadError;
  DateTime? _date;

  /// Null = la misma hora de la sesión.
  TimeOfDay? _time;
  final Set<String> _athletes = {};
  bool _saving = false;
  String? _error;

  bool get _copy => widget.mode == SessionScheduleMode.copy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _svc.options(widget.sessionId);
    if (!mounted) return;
    setState(() {
      _opt = r.data;
      _loadError = r.error;
      if (r.data != null) _athletes.add(r.data!.athleteId);
    });
  }

  static String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final o = _opt!;
    final ids = _copy ? _athletes : {o.athleteId};
    var last = o.lastDay(ids.isEmpty ? null : ids);
    if (!last.isAfter(o.today)) last = o.today.add(const Duration(days: 365));
    var initial = _date ?? (o.date.isBefore(o.today) ? o.today : o.date.add(const Duration(days: 1)));
    if (initial.isAfter(last)) initial = last;
    if (initial.isBefore(o.today)) initial = o.today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: o.today,
      lastDate: last,
      helpText: _copy ? 'Copiar al día' : 'Mover al día',
    );
    if (picked != null) setState(() => _date = DateTime(picked.year, picked.month, picked.day));
  }

  Future<void> _pickTime() async {
    final current = _opt?.scheduledTime?.split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: _time ??
          (current != null && current.length == 2
              ? TimeOfDay(hour: int.tryParse(current[0]) ?? 8, minute: int.tryParse(current[1]) ?? 0)
              : const TimeOfDay(hour: 8, minute: 0)),
      helpText: 'Hora de la sesión',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) setState(() => _time = t);
  }

  Future<void> _submit() async {
    final o = _opt!;
    final date = _date;
    if (date == null) return setState(() => _error = 'Elige el día.');
    if (_copy && _athletes.isEmpty) return setState(() => _error = 'Elige al menos un atleta.');
    setState(() {
      _saving = true;
      _error = null;
    });
    final time = _time == null ? null : _hhmm(_time!);
    if (_copy) {
      final r = await _svc.copy(o.sessionId, date: date, time: time, athleteIds: _athletes.toList());
      if (!mounted) return;
      if (!r.ok) {
        setState(() {
          _saving = false;
          _error = r.error;
        });
        return;
      }
      final skipped = r.data!.skipped;
      ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(
        [
          r.data!.created == 1 ? 'Sesión copiada al ${scheduleDateLabel(date)}.' : 'Sesión copiada a ${r.data!.created} atletas.',
          if (skipped.isNotEmpty) 'No se copió a: ${skipped.join(' ')}',
        ].join(' '),
        type: skipped.isEmpty ? NoticeType.success : NoticeType.warning,
      ));
    } else {
      final r = await _svc.move(o.sessionId, date: date, time: time);
      if (!mounted) return;
      if (!r.ok) {
        setState(() {
          _saving = false;
          _error = r.error;
        });
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('Sesión movida al ${scheduleDateLabel(date)}.', type: NoticeType.success));
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final o = _opt;
    final title = _copy ? 'Copiar sesión' : 'Mover sesión';
    Widget content;
    if (o == null) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s32),
        child: Center(
          child: _loadError == null
              ? const CircularProgressIndicator()
              : Text(_loadError!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.error)),
        ),
      );
    } else if (!_copy && !o.canMove) {
      content = Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpace.s16),
        child: Text(
          'Esta sesión ya se inició, así que no se puede mover de día. Puedes copiarla a otro día.',
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      );
    } else {
      final sameTime = o.scheduledTime == null ? 'Sin hora' : 'Misma hora (${o.scheduledTime})';
      content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(
          'Sesión del ${scheduleDateLabel(o.date)}${o.scheduledTime == null ? '' : ' a las ${o.scheduledTime}'} · ${o.athleteName}',
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s12),
        OutlinedButton.icon(
          onPressed: _saving ? null : _pickDate,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52), alignment: Alignment.centerLeft),
          icon: const Icon(Icons.event_outlined),
          label: Text(_date == null ? (_copy ? 'Elegir el día de la copia' : 'Elegir el nuevo día') : scheduleDateLabel(_date!)),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          ChoiceChip(
            label: Text(sameTime),
            selected: _time == null,
            onSelected: _saving ? null : (_) => setState(() => _time = null),
          ),
          ChoiceChip(
            avatar: const Icon(Icons.schedule_rounded, size: 18),
            label: Text(_time == null ? 'Otra hora' : 'A las ${_hhmm(_time!)}'),
            selected: _time != null,
            onSelected: _saving ? null : (_) => _pickTime(),
          ),
        ]),
        if (_copy) ...[
          const SizedBox(height: AppSpace.s16),
          const Text('Para quién', style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.s2),
          Text('La copia va a la semana planificada de cada atleta que contiene ese día.',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s6),
          for (final a in o.athletes)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
              value: _athletes.contains(a.id),
              onChanged: _saving
                  ? null
                  : (v) => setState(() => v == true ? _athletes.add(a.id) : _athletes.remove(a.id)),
              title: Text(a.id == o.athleteId ? '${a.name} (atleta de esta sesión)' : a.name),
              subtitle: Text(
                _date != null && !a.covers(_date!)
                    ? 'Sin semana planificada ese día'
                    : 'Plan hasta el ${a.to.day} ${_months[a.to.month - 1]} ${a.to.year}',
                style: TextStyle(
                    fontSize: AppType.label, color: _date != null && !a.covers(_date!) ? AppColors.error : AppColors.textSecondary),
              ),
            ),
          if (o.athletes.isEmpty)
            Text('No hay atletas con semanas planificadas desde hoy.',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ] else ...[
          const SizedBox(height: AppSpace.s12),
          Text(
            'Se puede mover mientras no se haya iniciado. El atleta recibe un aviso con la nueva fecha.',
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text(_error!, style: TextStyle(color: AppColors.error)),
        ],
      ]);
    }

    final canSubmit = o != null && (_copy || o.canMove) && !_saving;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s20, AppSpace.s20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(_copy ? Icons.copy_all_rounded : Icons.event_repeat_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Text(title, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: AppSpace.s12),
        content,
        const SizedBox(height: AppSpace.s16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(false),
              child: Text(canSubmit || _saving ? 'Cancelar' : 'Cerrar')),
          if (o != null && (_copy || o.canMove)) ...[
            const SizedBox(width: AppSpace.s8),
            AppButton.primary(onPressed: canSubmit ? _submit : null, size: AppButtonSize.sm, child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_copy ? 'Copiar' : 'Mover')),
          ],
        ]),
      ]),
    );
  }
}
