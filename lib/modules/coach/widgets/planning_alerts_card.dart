import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/micro_plan.dart';
import 'macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Color e ícono de cada nivel de alerta.
(Color, IconData) alertStyle(AlertSeverity s) => switch (s) {
      AlertSeverity.critical => (AppColors.error, Symbols.report_rounded),
      AlertSeverity.warning => (AppColors.warning, Symbols.warning_amber_rounded),
      AlertSeverity.focus => (AppColors.chart3, Symbols.center_focus_strong_rounded),
      AlertSeverity.info => (AppColors.primary, Symbols.info_rounded),
    };

String componentLabel(String key) => switch (key) {
      'propulsion' => 'bankExerciseForm.propulsion'.tr,
      'saremas' => 'SAREMAS+',
      '2x1' => '2x1',
      'escenarios' => 'trainingSessionDetail.escenariosJuego'.tr,
      _ => key,
    };

/// Alertas al planificar: salud del atleta (bienestar) y lo que salió bajo
/// en sus evaluaciones, con acciones para aplicar lo sugerido.
class PlanningAlertsCard extends StatefulWidget {
  final PlanningAlerts alerts;
  final String athleteName;

  /// Baja el volumen con el factor sugerido (null si ya se aplicó).
  final VoidCallback? onApplyLoad;

  /// Da más peso a los componentes a reforzar (null si ya se aplicó).
  final VoidCallback? onApplyFocus;

  const PlanningAlertsCard({
    super.key,
    required this.alerts,
    required this.athleteName,
    this.onApplyLoad,
    this.onApplyFocus,
  });

  @override
  State<PlanningAlertsCard> createState() => _PlanningAlertsCardState();
}

class _PlanningAlertsCardState extends State<PlanningAlertsCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final a = widget.alerts;
    final list = a.alerts;
    final critical = list.where((x) => x.severity == AlertSeverity.critical).length;
    final warnings = list.where((x) => x.severity == AlertSeverity.warning).length;
    final focus = list.where((x) => x.severity == AlertSeverity.focus).length;
    final top = list.isEmpty ? AlertSeverity.info : list.first.severity;
    final (color, icon) = alertStyle(top);
    final visible = _expanded ? list : list.take(3).toList();
    final first = widget.athleteName.split(' ').first;

    return MacroCard(
      accent: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('planningAlerts.alertasParaPlanificar'.trParams({'a': '$first'}),
                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w800, color: AppColors.primaryStrong)),
              Text(
                list.isEmpty
                    ? 'planningAlerts.sinAlertasBienestarEvaluaciones'.tr
                    : [
                        if (critical > 0) '$critical ${critical == 1 ? 'crítica' : 'críticas'}',
                        if (warnings > 0) '$warnings ${warnings == 1 ? 'aviso' : 'avisos'}',
                        if (focus > 0) '$focus ${focus == 1 ? 'aspecto a mejorar' : 'aspectos a mejorar'}',
                      ].join(' · '),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
          if (a.readiness != null) _ReadinessBadge(readiness: a.readiness!),
        ]),
        if (list.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s12),
          for (final x in visible) _AlertRow(alert: x),
          if (list.length > 3)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Symbols.expand_less_rounded : Symbols.expand_more_rounded, size: 18),
                label: Text(_expanded ? 'athleteReadiness.verMenos'.tr : 'planningAlerts.verAlertas'.trParams({'a': '${list.length}'})),
              ),
            ),
        ],
        if (a.suggestedLoadFactor < 1 || a.focusComponents.isNotEmpty) ...[
          Divider(height: 20, color: AppColors.border),
          Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
            if (a.suggestedLoadFactor < 1)
              _ActionButton(
                icon: Symbols.trending_down_rounded,
                color: AppColors.warning,
                label: widget.onApplyLoad == null
                    ? 'planningAlerts.volumenAjustado'.trParams({'a': '${(a.suggestedLoadFactor * 100).round()}'})
                    : 'planningAlerts.bajarVolumen'.trParams({'a': '${(a.suggestedLoadFactor * 100).round()}'}),
                onPressed: widget.onApplyLoad,
              ),
            if (a.focusComponents.isNotEmpty)
              _ActionButton(
                icon: Symbols.center_focus_strong_rounded,
                color: AppColors.chart3,
                label: widget.onApplyFocus == null
                    ? 'pac.seReforzo'.trParams({'a': a.focusComponents.map(componentLabel).join(' ${'tw.y'.tr} ')})
                    : 'pac.reforzar'.trParams({'a': a.focusComponents.map(componentLabel).join(' ${'tw.y'.tr} ')}),
                onPressed: widget.onApplyFocus,
              ),
          ]),
        ],
      ]),
    );
  }
}

class _ReadinessBadge extends StatelessWidget {
  final PlanningReadiness readiness;
  const _ReadinessBadge({required this.readiness});

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch ((readiness.level ?? '').toLowerCase()) {
      'red' => (AppColors.readinessRed, 'rs.rojo'.tr),
      'yellow' => (AppColors.readinessAmber, 'rs.amarillo'.tr),
      'green' => (AppColors.readinessGreen, 'rs.verde'.tr),
      _ => (AppColors.iconMuted, '—'),
    };
    final when = readiness.daysAgo == 0
        ? 'hoy'
        : readiness.daysAgo == 1
            ? 'ayer'
            : 'pac.haceD'.trParams({'a': '${readiness.daysAgo}'});
    return Tooltip(
      message: 'planningAlerts.bienestarMclean25'.trParams({'a': '$when', 'b': '${readiness.totalScore}'}),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Symbols.favorite_rounded, fill: 1, size: 14, color: color),
          const SizedBox(width: AppSpace.s4),
          Text('$label · ${readiness.totalScore}/25',
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: color)),
        ]),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  final PlanningAlert alert;
  const _AlertRow({required this.alert});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = alertStyle(alert.severity);
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      padding: const EdgeInsets.all(AppSpace.s8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(alert.title,
                    style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              ),
              if (alert.componentKey != null)
                MacroTag(label: componentLabel(alert.componentKey!), color: color),
            ]),
            const SizedBox(height: AppSpace.s2),
            Text(alert.message, style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary, height: 1.3)),
            if ((alert.suggestion ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.s4),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Symbols.lightbulb_outline_rounded, size: 14, color: color),
                const SizedBox(width: AppSpace.s4),
                Expanded(
                  child: Text(alert.suggestion!,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.onTint(color, 0.25), height: 1.3)),
                ),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback? onPressed;
  const _ActionButton({required this.icon, required this.color, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) => AppButton.secondary(onPressed: onPressed, icon: Icon(onPressed == null ? Symbols.check_rounded : icon, size: 17), size: AppButtonSize.sm, color: color, child: Text(label));
}

/// Cargas del macrociclo para la semana y cómo queda el día planificado
/// frente a ellas.
class MacroLoadCard extends StatelessWidget {
  final MicroPlanMacroLoad load;

  /// Día que se está planificando (para comparar con el macro).
  final MicroPlanDay? day;

  const MacroLoadCard({super.key, required this.load, this.day});

  @override
  Widget build(BuildContext context) {
    final d = day;
    int dayThrows(MicroPlanMacroItem item) => d == null
        ? 0
        : d.components.where((c) => item.components.contains(c.key)).fold<int>(0, (a, c) => a + c.throws);
    final pct = d == null ? null : d.percent;

    return MacroCard(
      accent: AppColors.primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Symbols.calendar_month_rounded, color: AppColors.primary, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text('planningAlerts.cargasPlanificadasMacrociclo'.tr,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
          ),
          MacroTag(
            label: load.matches ? 'planningAlerts.coincideConMacro'.tr : 'planningAlerts.repartoMacro'.tr,
            color: load.matches ? AppColors.success : AppColors.warning,
            icon: load.matches ? Symbols.check_circle_rounded : Symbols.timer_rounded,
          ),
        ]),
        const SizedBox(height: AppSpace.s4),
        Text(
          'pac.sesion100'.trParams({'a': '${load.sessionMinutes}'}) +
              (load.throws == null ? '' : ' · ${'microPlanner.lanzamientos'.trParams({'a': '${load.throws}'})}') +
              (load.secondsPerBall == null ? '' : ' (${'pac.sPorBola'.trParams({'a': load.secondsPerBall!.toStringAsFixed(1)})})'),
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        for (var i = 0; i < load.items.length; i++)
          _itemRow(load.items[i], MacroStyle.distribution[i.clamp(0, MacroStyle.distribution.length - 1)].$2,
              d == null || !load.items[i].isThrows ? null : dayThrows(load.items[i]), pct),
        if (load.note != null) ...[
          const SizedBox(height: AppSpace.s6),
          Text(load.note!, style: TextStyle(fontSize: AppType.caption, color: AppColors.warning)),
        ],
      ]),
    );
  }

  Widget _itemRow(MicroPlanMacroItem item, Color color, int? planned, double? dayPercent) {
    final macroValue = item.isThrows && item.throws != null
        ? 'sty.lanz'.trParams({'a': '${item.throws}'})
        : item.minutes != null
            ? '${item.minutes} min'
            : '—';
    // Lo esperado para el día = sesión al 100 % × % del día.
    final expected = item.throws == null || dayPercent == null ? null : (item.throws! * dayPercent).round();
    final ok = expected == null || planned == null || (planned - expected).abs() <= (expected * 0.05).ceil() + 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          flex: 3,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: item.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (item.components.isNotEmpty)
                TextSpan(
                  text: ' → ${item.components.map(componentLabel).join(' + ')}',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.caption),
                ),
            ]),
            style: const TextStyle(fontSize: AppType.label),
          ),
        ),
        SizedBox(
          width: 42,
          child: Text('${(item.percent * 100).round()}%',
              textAlign: TextAlign.right, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ),
        SizedBox(
          width: 74,
          child: Text(macroValue,
              textAlign: TextAlign.right, style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700)),
        ),
        if (planned != null)
          SizedBox(
            width: 96,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Icon(ok ? Symbols.check_circle_rounded : Symbols.error_rounded,
                  size: 14, color: ok ? AppColors.success : AppColors.warning),
              const SizedBox(width: AppSpace.s2),
              Text('planningAlerts.dia'.trParams({'a': '$planned'}),
                  style: TextStyle(fontSize: AppType.label, color: ok ? AppColors.success : AppColors.warning, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
    );
  }
}
