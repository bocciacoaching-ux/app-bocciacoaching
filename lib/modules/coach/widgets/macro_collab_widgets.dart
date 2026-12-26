import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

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
import '../../../shared/widgets/app_button.dart';

/// Etiqueta del nivel del equipo (club, liga, regional, federación).
class TeamLevelChip extends StatelessWidget {
  final String? level;
  const TeamLevelChip(this.level, {super.key});

  static (Color, Color) colors(String? level) => switch (level) {
        'liga' => (AppColors.chart2Bg, AppColors.chart2Text),
        'regional' => (AppColors.warningContainer, AppColors.warning),
        'federacion' => (AppColors.chart3Bg, AppColors.chart3Text),
        _ => (AppColors.surfaceVariant, AppColors.textSecondary),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = colors(level);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.xl)),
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

/// Franja del macro compartido (arriba del detalle): quién lo edita, con
/// cuántos entrenadores se comparte y accesos al chat y a las solicitudes.
/// La explicación completa queda en el ícono de información.
class MacroCollabCard extends StatelessWidget {
  final MacroCollab collab;
  final VoidCallback onOpenChat;
  final VoidCallback onOpenRequests;
  final VoidCallback? onPropose;

  /// `false` cuando Chat y Solicitudes ya están en la barra de arriba.
  final bool showActions;

  const MacroCollabCard({
    super.key,
    required this.collab,
    required this.onOpenChat,
    required this.onOpenRequests,
    this.onPropose,
    this.showActions = true,
  });

  String _explain(MacroCoach? editor, int others) => collab.canEdit
      ? (others == 0
          ? 'macroCollab.eresUnicoEntrenadorPor'.trParams({'a': collab.athleteName})
          : (others == 1 ? 'mcw.loVe1' : 'mcw.loVenN').trParams({'a': '$others', 'b': collab.athleteName}))
      : 'mcw.puedesVerlo'.trParams({'a': collab.athleteName, 'b': editor?.name.split(' ').first ?? 'mcw.quienLoEdita'.tr});

  @override
  Widget build(BuildContext context) {
    final editor = collab.editor;
    final others = collab.coaches.where((c) => !c.isEditor).length;
    final firstName = editor?.name.trim().split(' ').first ?? 'mcw.quienLoEdita'.tr;

    final subtitle = collab.canEdit
        ? (others == 0
            ? null
            : (others == 1 ? 'mcw.compartido1' : 'mcw.compartidoN').trParams({'a': '$others'}))
        : 'mcw.soloLectura'.trParams({'a': firstName});

    // Una sola línea: quién edita (toca para ver cómo funciona) y accesos.
    final who = Tooltip(
      message: _explain(editor, others),
      triggerMode: TooltipTriggerMode.tap,
      showDuration: const Duration(seconds: 6),
      child: Semantics(
        button: true,
        hint: 'mcw.comoFunciona'.tr,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
              text: collab.canEdit ? 'macroCollab.tuEditas'.tr : '${'macroCollab.loEdita'.tr} $firstName',
              style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.textStrong),
            ),
            if (subtitle != null)
              TextSpan(text: ' · $subtitle', style: TextStyle(color: AppColors.textSecondary)),
          ]),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: AppType.label, height: 1.3),
        ),
      ),
    );

    Widget action(IconData icon, String label, int count, VoidCallback onTap, {required bool compact, bool alert = false}) {
      final badge = count > 0 ? '$count' : null;
      final btn = compact
          ? IconButton(
              tooltip: label,
              onPressed: onTap,
              icon: Icon(icon, size: 20, color: AppColors.primary),
            )
          : AppButton.tertiary(onPressed: onTap, size: AppButtonSize.sm, icon: Icon(icon, size: 16), child: Text(label));
      return Badge(
        isLabelVisible: badge != null,
        label: Text(badge ?? ''),
        offset: compact ? const Offset(-4, 4) : null,
        backgroundColor: alert ? AppColors.errorFill : AppColors.primaryFill,
        child: btn,
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s16),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (collab.archived)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s8),
            child: MacroTag(icon: Symbols.inventory_2_rounded, label: 'macroCollab.macroArchivadoFormaParte'.tr, color: AppColors.textSecondary),
          ),
        LayoutBuilder(builder: (context, c) {
          // Angosto: Chat y Solicitudes como íconos con su contador.
          final compact = c.maxWidth < 520;
          return Row(children: [
            _Avatars(editor: editor, others: others, size: 28),
            const SizedBox(width: AppSpace.s8),
            Expanded(child: who),
            const SizedBox(width: AppSpace.s4),
            if (!collab.canEdit && !collab.archived && onPropose != null) ...[
              AppButton.primary(
                  onPressed: onPropose,
                  size: AppButtonSize.sm,
                  icon: const Icon(Symbols.edit_note_rounded, size: 16),
                  child: Text(compact ? 'mcw.proponer'.tr : 'macroCollab.proponerCambio'.tr)),
              const SizedBox(width: AppSpace.s4),
            ],
            if (showActions) ...[
            action(Symbols.forum_rounded, 'macroCollab.chat'.tr, collab.comments, onOpenChat, compact: compact),
            action(Symbols.rule_rounded, 'macroCollab.solicitudes2'.tr, collab.pendingRequests, onOpenRequests,
                compact: compact, alert: collab.canEdit && collab.pendingRequests > 0),
            ],
          ]);
        }),
        if (collab.transferOfferedToMe)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.s8),
            child: Text('macroCollab.teOfrecieronEditarEste'.tr,
                style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.warning)),
          ),
      ]),
    );
  }
}

/// Inicial de quien edita y, encimado, «+N» por los demás entrenadores.
class _Avatars extends StatelessWidget {
  final MacroCoach? editor;
  final int others;
  final double size;
  const _Avatars({required this.editor, required this.others, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final name = editor?.name.trim() ?? '';
    final main = CircleAvatar(
      radius: size / 2,
      backgroundColor: AppColors.primaryFill,
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
          style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w800, color: Colors.white)),
    );
    if (others == 0) return main;
    return SizedBox(
      width: size * 1.7,
      height: size,
      child: Stack(children: [
        main,
        Positioned(
          left: size * 0.7,
          child: Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surface, width: 2),
            ),
            child: Text('+$others',
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
          ),
        ),
      ]),
    );
  }
}

String _weekLabel(Microcycle m) =>
    '${'microPlanner.semana'.trParams({'a': '${m.weekNumber}'})} · ${MacroStyle.date(m.startDate)} – ${MacroStyle.date(m.endDate)}';

String _weekValue(Microcycle m) {
  final d = m.trainingDistribution;
  String p(double v) => '${(v * 100).round()}';
  return '${m.type.label}${m.hasPeakPerformance ? ' · ${'mcw.pico'.tr}' : ''} · ${'det.fg'.tr} ${p(d.fisicaGeneral)} ${'det.fe'.tr} ${p(d.fisicaEspecial)} '
      '${'det.tec'.tr} ${p(d.tecnica)} ${'det.tac'.tr} ${p(d.tactica)} ${'det.teo'.tr} ${p(d.teorica)} ${'det.psi'.tr} ${p(d.psicologica)} %';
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
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s16 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('macroCollab.proponerCambio'.tr, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
            Text('mcw.seEnvia'.trParams({'a': editorName ?? 'det.quienEdita'.tr}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            const SizedBox(height: AppSpace.s12),
            Text(title, style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpace.s6),
            if (current != null)
              Container(
                padding: const EdgeInsets.all(AppSpace.s8),
                decoration: BoxDecoration(color: AppColors.errorContainer, borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Text(current,
                    style: TextStyle(
                        fontSize: AppType.label, color: AppColors.error, decoration: TextDecoration.lineThrough)),
              ),
            const SizedBox(height: AppSpace.s6),
            Container(
              padding: const EdgeInsets.all(AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.successContainer, borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Text(proposed,
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.success)),
            ),
            const SizedBox(height: AppSpace.s12),
            TextField(
              controller: reason,
              autofocus: true,
              maxLines: 3,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'macroCollab.motivo'.tr,
                hintText: 'macroCollab.ejCompiteEsaSemana'.tr,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
            Text(
              'macroCollab.entrenadoresAtletaVeranSolicitud'.tr,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s12),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
              const SizedBox(width: AppSpace.s8),
              AppButton.primary(onPressed: sending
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
                      }, child: sending
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text('microPlanner.enviarSolicitud'.tr)),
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
      ListTile(title: Text('macroCollab.quieresProponer'.tr, style: TextStyle(fontWeight: FontWeight.w800))),
      ListTile(
        leading: const Icon(Symbols.grid_view_rounded),
        title: Text('macroCollab.cambiarSemana'.tr),
        subtitle: Text('macroCollab.tocaSemanaMapaTemporada'.tr),
        onTap: () => Navigator.pop(ctx, 'week'),
      ),
      ListTile(
        leading: const Icon(Symbols.event_rounded),
        title: Text('macroCollab.agregarEvento'.tr),
        subtitle: Text('macroCollab.competenciaConcentracionEvaluaci'.tr),
        onTap: () => Navigator.pop(ctx, 'event'),
      ),
      ListTile(
        leading: const Icon(Symbols.edit_note_rounded),
        title: Text('macroCollab.otroCambio'.tr),
        subtitle: Text('macroCollab.describeloConTusPalabras'.tr),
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
        title: Text('macroCollab.eligeSemana'.tr),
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
          title: Text('macroCollab.eventoPropuesto'.tr),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: name,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: 'comp.nombre'.tr, hintText: 'macroCollab.ejCopaMedellin'.tr),
              ),
              const SizedBox(height: AppSpace.s8),
              DropdownButtonFormField<EventType>(
                initialValue: type,
                decoration: InputDecoration(labelText: 'tmx.tipo'.tr),
                items: [for (final t in EventType.values) DropdownMenuItem(value: t, child: Text(t.label))],
                onChanged: (v) => set(() => type = v ?? type),
              ),
              const SizedBox(height: AppSpace.s8),
              AppButton.secondary(onPressed: () async {
                  final r = await showDateRangePicker(
                    context: ctx,
                    firstDate: macro.startDate,
                    lastDate: macro.endDate,
                    helpText: 'teamMacrocycle.fechasEvento'.tr,
                  );
                  if (r != null) set(() => range = r);
                }, icon: const Icon(Symbols.date_range_rounded, size: 18), child: Text(range == null
                    ? 'macroCollab.elegirFechas'.tr
                    : '${MacroStyle.date(range!.start)} – ${MacroStyle.date(range!.end)}')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
            AppButton.primary(onPressed: () {
                if (name.text.trim().isEmpty || range == null) return;
                Navigator.pop(ctx, true);
              }, child: Text('rc.continuar'.tr)),
          ],
        ),
      ),
    );
    if (ok != true || range == null || !context.mounted) return false;
    final label = '${type.label}: ${name.text.trim()} · ${MacroStyle.date(range!.start)} – ${MacroStyle.date(range!.end)}';
    return _askReasonAndSend(
      context,
      macroId: macroId,
      title: 'macrocycleDetail.agregarEvento'.tr,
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
      title: Text('macroCollab.otroCambio'.tr),
      content: SizedBox(
        width: 400,
        child: TextField(
          controller: what,
          autofocus: true,
          maxLines: 3,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'macroCollab.cambiarias'.tr,
            hintText: 'macroCollab.ejMasTecnicaMesociclo'.tr,
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comun.cancelar'.tr)),
        AppButton.primary(onPressed: () {
            if (what.text.trim().isNotEmpty) Navigator.pop(ctx, true);
          }, child: Text('rc.continuar'.tr)),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  return _askReasonAndSend(
    context,
    macroId: macroId,
    title: 'macroCollab.cambioGeneral'.tr,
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
