import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/session_schedule_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

enum SessionScheduleMode { copy, move }



String scheduleDateLabel(DateTime d) => '${diaEnFrase(d.weekday)} ${fechaCorta(d)}';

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
      helpText: _copy ? 'sessionSchedule.copiarDia'.tr : 'sessionSchedule.moverDia'.tr,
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
      helpText: 'microPlanner.horaSesion'.tr,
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
    if (date == null) return setState(() => _error = 'sessionSchedule.eligeDia'.tr);
    if (_copy && _athletes.isEmpty) return setState(() => _error = 'sessionSchedule.eligeMenosAtleta'.tr);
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
          r.data!.created == 1 ? 'sessionSchedule.sesionCopiada'.trParams({'a': '${scheduleDateLabel(date)}'}) : 'sessionSchedule.sesionCopiadaAtletas'.trParams({'a': '${r.data!.created}'}),
          if (skipped.isNotEmpty) 'ssh.noCopio'.trParams({'a': skipped.join(' ')}),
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
          AppNotice.snackBar('sessionSchedule.sesionMovida'.trParams({'a': '${scheduleDateLabel(date)}'}), type: NoticeType.success));
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final o = _opt;
    final title = _copy ? 'sessionSchedule.copiarSesion'.tr : 'sessionSchedule.moverSesion'.tr;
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
          'sessionSchedule.estaSesionYaInicio'.tr,
          style: TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      );
    } else {
      final sameTime = o.scheduledTime == null ? 'ag.sinHora'.tr : 'ssh.mismaHora'.trParams({'a': o.scheduledTime!});
      content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(
          '${'tp.sesionDel'.trParams({'a': scheduleDateLabel(o.date)})}${o.scheduledTime == null ? '' : ' · ${o.scheduledTime}'} · ${o.athleteName}',
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s12),
        OutlinedButton.icon(
          onPressed: _saving ? null : _pickDate,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52), alignment: Alignment.centerLeft),
          icon: const Icon(Symbols.event_rounded),
          label: Text(_date == null ? (_copy ? 'sessionSchedule.elegirDiaCopia'.tr : 'sessionSchedule.elegirNuevoDia'.tr) : scheduleDateLabel(_date!)),
        ),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          ChoiceChip(
            label: Text(sameTime),
            selected: _time == null,
            onSelected: _saving ? null : (_) => setState(() => _time = null),
          ),
          ChoiceChip(
            avatar: const Icon(Symbols.schedule_rounded, size: 18),
            label: Text(_time == null ? 'sessionSchedule.otraHora'.tr : 'sessionSchedule.aLas'.trParams({'a': '${_hhmm(_time!)}'})),
            selected: _time != null,
            onSelected: _saving ? null : (_) => _pickTime(),
          ),
        ]),
        if (_copy) ...[
          const SizedBox(height: AppSpace.s16),
          Text('bankExerciseForm.paraQuien'.tr, style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.s2),
          Text('sessionSchedule.copiaVaSemanaPlanificada'.tr,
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
              title: Text(a.id == o.athleteId ? 'sessionSchedule.atletaEstaSesion'.trParams({'a': '${a.name}'}) : a.name),
              subtitle: Text(
                _date != null && !a.covers(_date!)
                    ? 'sessionSchedule.sinSemanaPlanificadaEse'.tr
                    : 'ssh.planHasta'.trParams({'a': fechaCorta(a.to)}),
                style: TextStyle(
                    fontSize: AppType.label, color: _date != null && !a.covers(_date!) ? AppColors.error : AppColors.textSecondary),
              ),
            ),
          if (o.athletes.isEmpty)
            Text('sessionSchedule.noHayAtletasCon'.tr,
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ] else ...[
          const SizedBox(height: AppSpace.s12),
          Text(
            'sessionSchedule.puedeMoverMientrasNo'.tr,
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
          Icon(_copy ? Symbols.copy_all_rounded : Symbols.event_repeat_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Text(title, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: AppSpace.s12),
        content,
        const SizedBox(height: AppSpace.s16),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(false),
              child: Text(canSubmit || _saving ? 'comun.cancelar'.tr : 'comun.cerrar'.tr)),
          if (o != null && (_copy || o.canMove)) ...[
            const SizedBox(width: AppSpace.s8),
            AppButton.primary(onPressed: canSubmit ? _submit : null, size: AppButtonSize.sm, child: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(_copy ? 'planPayment.copiar'.tr : 'playEditor.mover'.tr)),
          ],
        ]),
      ]),
    );
  }
}
