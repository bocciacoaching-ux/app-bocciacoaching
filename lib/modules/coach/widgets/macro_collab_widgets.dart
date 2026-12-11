import 'package:flutter/material.dart';

import '../../../core/services/macro_collab_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/macro_collab.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/microcycle.dart';
import '../../../shared/widgets/verified_badge.dart';
import 'macro_plan_chart.dart' show showWeekLoadsDialog;
import 'macrocycle_style.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';

/// Etiqueta del nivel del equipo (club, liga, regional, federación).
class TeamLevelChip extends StatelessWidget {
  final String? level;
  const TeamLevelChip(this.level, {super.key});

  static (Color, Color) colors(String? level) => switch (level) {
        'liga' => (const Color(0xFFE6F4F1), const Color(0xFF1D5B53)),
        'regional' => (const Color(0xFFFDF1E7), const Color(0xFF9A4E12)),
        'federacion' => (const Color(0xFFEDE9F6), const Color(0xFF4B3C77)),
        _ => (const Color(0xFFEEF1F4), const Color(0xFF44525E)),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(teamLevelLabel(level), style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: fg)),
    );
  }
}

/// Entrenador con su equipo y nivel.
class MacroCoachTile extends StatelessWidget {
  final MacroCoach coach;
  final Widget? trailing;
  const MacroCoachTile(this.coach, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Row(children: [
        CircleAvatar(
          radius: 17,
          backgroundColor: AppColors.primary10,
          child: Text(
            coach.name.trim().isEmpty ? '?' : coach.name.trim()[0].toUpperCase(),
            style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primary),
          ),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            VerifiedName(coach.name,
                verified: coach.verified,
                maxLines: 1,
                sealSize: 14,
                style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.s2),
            Wrap(spacing: AppSpace.s6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              TeamLevelChip(coach.teamLevel),
              if (coach.teamName != null)
                Text(coach.teamName!, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
          ]),
        ),
        if (trailing != null) trailing!,
      ]);
}

/// Tarjeta del macro compartido (arriba del detalle): quién lo edita, aviso de
/// solo lectura y accesos al chat y a las solicitudes de cambio.
class MacroCollabCard extends StatelessWidget {
  final MacroCollab collab;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenRequests;
  final VoidCallback? onPropose;

  const MacroCollabCard({
    super.key,
    required this.collab,
    required this.onOpenChat,
    required this.onOpenRequests,
    this.onPropose,
  });

  @override
  Widget build(BuildContext context) {
    final editor = collab.editor;
    final others = collab.coaches.where((c) => !c.isEditor).length;
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: collab.canEdit ? AppColors.primaryContainer : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: collab.canEdit ? const Color(0xFFC9DCE8) : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (collab.archived)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpace.s8),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(8)),
            child: Text('Macro archivado: forma parte del historial del atleta.',
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
          ),
        if (editor != null)
          MacroCoachTile(
            editor,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
              decoration: BoxDecoration(color: AppColors.primaryFill, borderRadius: BorderRadius.circular(8)),
              child: Text(collab.canEdit ? 'Tú editas' : 'Lo edita',
                  style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
          ),
        const SizedBox(height: AppSpace.s8),
        Text(
          collab.canEdit
              ? (others == 0
                  ? 'Eres el único entrenador de ${collab.athleteName} por ahora.'
                  : 'Lo ven $others ${others == 1 ? 'entrenador más' : 'entrenadores más'} de ${collab.athleteName}. '
                      'Ellos no pueden editarlo: te envían solicitudes de cambio y comentan en el chat.')
              : 'Puedes verlo porque entrenas a ${collab.athleteName}. No puedes editarlo: propón cambios o comenta '
                  'y ${editor?.name.split(' ').first ?? 'quien lo edita'} decide. Toca una semana del mapa para proponer cómo debería quedar.',
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.4),
        ),
        const SizedBox(height: AppSpace.s12),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          if (!collab.canEdit && !collab.archived && onPropose != null)
            FilledButton.icon(
              onPressed: onPropose,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: const Text('Proponer cambio'),
            ),
          OutlinedButton.icon(
            onPressed: onOpenChat,
            icon: const Icon(Icons.forum_outlined, size: 18),
            label: Text('Chat${collab.comments > 0 ? ' (${collab.comments})' : ''}'),
          ),
          OutlinedButton.icon(
            onPressed: onOpenRequests,
            style: collab.canEdit && collab.pendingRequests > 0
                ? OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1D6FC2), side: const BorderSide(color: Color(0xFF1D6FC2)))
                : null,
            icon: const Icon(Icons.rule_rounded, size: 18),
            label: Text('Solicitudes${collab.pendingRequests > 0 ? ' (${collab.pendingRequests})' : ''}'),
          ),
        ]),
        if (collab.transferOfferedToMe)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text('Te ofrecieron editar este macro: respóndelo en Solicitudes.',
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.warning)),
          ),
      ]),
    );
  }
}

String _weekLabel(Microcycle m) =>
    'Semana ${m.weekNumber} · ${MacroStyle.date(m.startDate)} – ${MacroStyle.date(m.endDate)}';

String _weekValue(Microcycle m) {
  final d = m.trainingDistribution;
  String p(double v) => '${(v * 100).round()}';
  return '${m.type.label}${m.hasPeakPerformance ? ' · pico' : ''} · FG ${p(d.fisicaGeneral)} FE ${p(d.fisicaEspecial)} '
      'Téc ${p(d.tecnica)} Tác ${p(d.tactica)} Teo ${p(d.teorica)} Psi ${p(d.psicologica)} %';
}

/// Pide el motivo y envía la solicitud. Devuelve true si se envió.
Future<bool> _askReasonAndSend(
  BuildContext context, {
  required String macroId,
  required String title,
  required String? current,
  required String proposed,
  required Map<String, dynamic> body,
  String? editorName,
}) async {
  final reason = TextEditingController();
  var sending = false;
  final ok = await showAppModal<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Proponer cambio', style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
            Text('Se envía a ${editorName ?? 'quien edita el macro'}',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            Text(title, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpace.s6),
            if (current != null)
              Container(
                padding: const EdgeInsets.all(AppSpace.s8),
                decoration: BoxDecoration(color: const Color(0xFFFDECEA), borderRadius: BorderRadius.circular(8)),
                child: Text(current,
                    style: const TextStyle(
                        fontSize: AppType.label, color: Color(0xFF8A2A20), decoration: TextDecoration.lineThrough)),
              ),
            const SizedBox(height: AppSpace.s6),
            Container(
              padding: const EdgeInsets.all(AppSpace.s8),
              decoration: BoxDecoration(color: const Color(0xFFEAF5EE), borderRadius: BorderRadius.circular(8)),
              child: Text(proposed,
                  style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: Color(0xFF1E4D2E))),
            ),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: reason,
              autofocus: true,
              maxLines: 3,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Motivo',
                hintText: 'Ej.: compite esa semana con el club y necesita llegar descansado.',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            Text(
              'Los entrenadores del atleta verán la solicitud y podrán comentarla. Si la aceptan, el cambio se aplica solo.',
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
              const SizedBox(width: AppSpace.s8),
              FilledButton(
                onPressed: sending
                    ? null
                    : () async {
                        if (reason.text.trim().length < 3) return;
                        set(() => sending = true);
                        final r = await MacroCollabService.instance
                            .createRequest(macroId, {...body, 'reason': reason.text.trim()});
                        if (!ctx.mounted) return;
                        set(() => sending = false);
                        if (!r.ok) {
                          ScaffoldMessenger.of(ctx)
                              .showSnackBar(SnackBar(content: Text(r.error!), backgroundColor: AppColors.errorFill));
                          return;
                        }
                        Navigator.pop(ctx, true);
                      },
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
                child: sending
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Enviar solicitud'),
              ),
            ]),
          ]),
        ),
      ),
    ),
  );
  return ok == true;
}

/// Propone cómo debería quedar una semana (tipo, pico y distribución), con el
/// mismo editor de cargas del macro.
Future<bool> proposeWeekChange(BuildContext context, Macrocycle macro, Microcycle week, {String? editorName}) async {
  final edited = await showWeekLoadsDialog(context, week);
  if (edited == null || !context.mounted) return false;
  final before = _weekValue(week);
  final after = _weekValue(edited);
  if (before == after) return false;
  return _askReasonAndSend(
    context,
    macroId: macro.macrocycleId ?? macro.id,
    title: _weekLabel(week),
    current: before,
    proposed: after,
    editorName: editorName,
    body: {
      'targetKind': 'week',
      'targetId': week.microcycleId,
      'targetLabel': _weekLabel(week),
      'field': 'week',
      'currentValue': before,
      'proposedValue': after,
      'week': {
        'type': edited.type.name,
        'hasPeakPerformance': edited.hasPeakPerformance,
        'trainingDistribution': edited.trainingDistribution.toJson(),
      },
    },
  );
}

/// Propuesta general: agregar un evento o describir otro cambio.
Future<bool> proposeGeneralChange(BuildContext context, Macrocycle macro, {String? editorName}) async {
  final kind = await showAppModal<String>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
      const ListTile(title: Text('¿Qué quieres proponer?', style: TextStyle(fontWeight: FontWeight.w800))),
      ListTile(
        leading: const Icon(Icons.grid_view_rounded),
        title: const Text('Cambiar una semana'),
        subtitle: const Text('Toca la semana en el mapa de la temporada'),
        onTap: () => Navigator.pop(ctx, 'week'),
      ),
      ListTile(
        leading: const Icon(Icons.event_outlined),
        title: const Text('Agregar un evento'),
        subtitle: const Text('Competencia, concentración, evaluación…'),
        onTap: () => Navigator.pop(ctx, 'event'),
      ),
      ListTile(
        leading: const Icon(Icons.edit_note_rounded),
        title: const Text('Otro cambio'),
        subtitle: const Text('Descríbelo con tus palabras'),
        onTap: () => Navigator.pop(ctx, 'other'),
      ),
      const SizedBox(height: AppSpace.s8),
    ]),
  );
  if (kind == null || !context.mounted) return false;
  final macroId = macro.macrocycleId ?? macro.id;

  if (kind == 'week') {
    final weeks = macro.microcycles;
    if (weeks.isEmpty) return false;
    final today = DateTime.now();
    final pick = await showDialog<Microcycle>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Elige la semana'),
        children: [
          SizedBox(
            width: 360,
            height: 420,
            child: ListView(children: [
              for (final w in weeks)
                ListTile(
                  dense: true,
                  selected: !today.isBefore(w.startDate) && !today.isAfter(w.endDate),
                  title: Text(_weekLabel(w)),
                  subtitle: Text(w.type.label),
                  onTap: () => Navigator.pop(ctx, w),
                ),
            ]),
          ),
        ],
      ),
    );
    if (pick == null || !context.mounted) return false;
    return proposeWeekChange(context, macro, pick, editorName: editorName);
  }

  if (kind == 'event') {
    final name = TextEditingController();
    var type = EventType.competencia;
    DateTimeRange? range;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Evento propuesto'),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej.: Copa Medellín'),
              ),
              const SizedBox(height: AppSpace.s8),
              DropdownButtonFormField<EventType>(
                initialValue: type,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: [for (final t in EventType.values) DropdownMenuItem(value: t, child: Text(t.label))],
                onChanged: (v) => set(() => type = v ?? type),
              ),
              const SizedBox(height: AppSpace.s8),
              OutlinedButton.icon(
                onPressed: () async {
                  final r = await showDateRangePicker(
                    context: ctx,
                    firstDate: macro.startDate,
                    lastDate: macro.endDate,
                    helpText: 'Fechas del evento',
                  );
                  if (r != null) set(() => range = r);
                },
                icon: const Icon(Icons.date_range_outlined, size: 18),
                label: Text(range == null
                    ? 'Elegir fechas'
                    : '${MacroStyle.date(range!.start)} – ${MacroStyle.date(range!.end)}'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty || range == null) return;
                Navigator.pop(ctx, true);
              },
              child: const Text('Continuar'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || range == null || !context.mounted) return false;
    final label = '${type.label}: ${name.text.trim()} · ${MacroStyle.date(range!.start)} – ${MacroStyle.date(range!.end)}';
    return _askReasonAndSend(
      context,
      macroId: macroId,
      title: 'Agregar evento',
      current: null,
      proposed: label,
      editorName: editorName,
      body: {
        'targetKind': 'event',
        'targetLabel': 'Nuevo evento',
        'field': 'event_add',
        'proposedValue': label,
        'event': {
          'macrocycleId': macroId,
          'name': name.text.trim(),
          'type': type.name,
          'startDate': range!.start.toIso8601String(),
          'endDate': range!.end.toIso8601String(),
        },
      },
    );
  }

  // Otro cambio: texto libre.
  final what = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Otro cambio'),
      content: SizedBox(
        width: 400,
        child: TextField(
          controller: what,
          autofocus: true,
          maxLines: 3,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: '¿Qué cambiarías?',
            hintText: 'Ej.: más técnica en el mesociclo 3',
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            if (what.text.trim().isNotEmpty) Navigator.pop(ctx, true);
          },
          child: const Text('Continuar'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  return _askReasonAndSend(
    context,
    macroId: macroId,
    title: 'Cambio general',
    current: null,
    proposed: what.text.trim(),
    editorName: editorName,
    body: {
      'targetKind': 'general',
      'targetLabel': 'General',
      'field': 'other',
      'proposedValue': what.text.trim(),
    },
  );
}
