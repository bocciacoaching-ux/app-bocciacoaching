import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/micro_plan.dart';
import 'macrocycle_style.dart';

/// Color e ícono de cada nivel de alerta.
(Color, IconData) alertStyle(AlertSeverity s) => switch (s) {
      AlertSeverity.critical => (AppColors.error, Icons.report_rounded),
      AlertSeverity.warning => (AppColors.warning, Icons.warning_amber_rounded),
      AlertSeverity.focus => (AppColors.accent6, Icons.center_focus_strong_rounded),
      AlertSeverity.info => (AppColors.primary, Icons.info_outline_rounded),
    };

String componentLabel(String key) => switch (key) {
      'propulsion' => 'Propulsión',
      'saremas' => 'SAREMAS+',
      '2x1' => '2x1',
      'escenarios' => 'Escenarios de juego',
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
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Alertas para planificar a $first',
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.headerGradientTop)),
              Text(
                list.isEmpty
                    ? 'Sin alertas: bienestar y evaluaciones en orden.'
                    : [
                        if (critical > 0) '$critical ${critical == 1 ? 'crítica' : 'críticas'}',
                        if (warnings > 0) '$warnings ${warnings == 1 ? 'aviso' : 'avisos'}',
                        if (focus > 0) '$focus ${focus == 1 ? 'aspecto a mejorar' : 'aspectos a mejorar'}',
                      ].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ]),
          ),
          if (a.readiness != null) _ReadinessBadge(readiness: a.readiness!),
        ]),
        if (list.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final x in visible) _AlertRow(alert: x),
          if (list.length > 3)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
                label: Text(_expanded ? 'Ver menos' : 'Ver las ${list.length} alertas'),
              ),
            ),
        ],
        if (a.suggestedLoadFactor < 1 || a.focusComponents.isNotEmpty) ...[
          const Divider(height: 20, color: AppColors.neutral8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (a.suggestedLoadFactor < 1)
              _ActionButton(
                icon: Icons.trending_down_rounded,
                color: AppColors.warning,
                label: widget.onApplyLoad == null
                    ? 'Volumen ajustado al ${(a.suggestedLoadFactor * 100).round()} %'
                    : 'Bajar volumen al ${(a.suggestedLoadFactor * 100).round()} %',
                onPressed: widget.onApplyLoad,
              ),
            if (a.focusComponents.isNotEmpty)
              _ActionButton(
                icon: Icons.center_focus_strong_rounded,
                color: AppColors.accent6,
                label: widget.onApplyFocus == null
                    ? 'Se reforzó ${a.focusComponents.map(componentLabel).join(' y ')}'
                    : 'Reforzar ${a.focusComponents.map(componentLabel).join(' y ')}',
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
      'red' => (AppColors.error, 'Rojo'),
      'yellow' => (AppColors.warning, 'Amarillo'),
      'green' => (AppColors.success, 'Verde'),
      _ => (AppColors.neutral5, '—'),
    };
    final when = readiness.daysAgo == 0
        ? 'hoy'
        : readiness.daysAgo == 1
            ? 'ayer'
            : 'hace ${readiness.daysAgo} d';
    return Tooltip(
      message: 'Bienestar (McLean) $when: ${readiness.totalScore}/25',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.favorite_rounded, size: 14, color: color),
          const SizedBox(width: 5),
          Text('$label · ${readiness.totalScore}/25',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(alert.title,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              ),
              if (alert.componentKey != null)
                MacroTag(label: componentLabel(alert.componentKey!), color: color),
            ]),
            const SizedBox(height: 2),
            Text(alert.message, style: const TextStyle(fontSize: 12.5, color: AppColors.neutral2, height: 1.3)),
            if ((alert.suggestion ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lightbulb_outline_rounded, size: 14, color: color),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(alert.suggestion!,
                      style: TextStyle(fontSize: 12, color: Color.lerp(color, Colors.black, 0.25), height: 1.3)),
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
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(onPressed == null ? Icons.check_rounded : icon, size: 17),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          disabledForegroundColor: AppColors.success,
          side: BorderSide(color: (onPressed == null ? AppColors.success : color).withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      );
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
          const Icon(Icons.calendar_month_rounded, color: AppColors.primary, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Cargas planificadas en el macrociclo',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ),
          MacroTag(
            label: load.matches ? 'Coincide con el macro' : 'Reparto del macro',
            color: load.matches ? AppColors.success : AppColors.warning,
            icon: load.matches ? Icons.check_circle_outline_rounded : Icons.timer_outlined,
          ),
        ]),
        const SizedBox(height: 4),
        Text(
          'Sesión al 100 %: ${load.sessionMinutes} min'
          '${load.throws == null ? '' : ' · ${load.throws} lanzamientos'}'
          '${load.secondsPerBall == null ? '' : ' (${load.secondsPerBall!.toStringAsFixed(1)} s por bola)'}',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < load.items.length; i++)
          _itemRow(load.items[i], MacroStyle.distribution[i.clamp(0, MacroStyle.distribution.length - 1)].$2,
              d == null || !load.items[i].isThrows ? null : dayThrows(load.items[i]), pct),
        if (load.note != null) ...[
          const SizedBox(height: 6),
          Text(load.note!, style: const TextStyle(fontSize: 11.5, color: AppColors.warning)),
        ],
      ]),
    );
  }

  Widget _itemRow(MicroPlanMacroItem item, Color color, int? planned, double? dayPercent) {
    final macroValue = item.isThrows && item.throws != null
        ? '${item.throws} lanz.'
        : item.minutes != null
            ? '${item.minutes} min'
            : '—';
    // Lo esperado para el día = sesión al 100 % × % del día.
    final expected = item.throws == null || dayPercent == null ? null : (item.throws! * dayPercent).round();
    final ok = expected == null || planned == null || (planned - expected).abs() <= (expected * 0.05).ceil() + 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: item.label, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (item.components.isNotEmpty)
                TextSpan(
                  text: ' → ${item.components.map(componentLabel).join(' + ')}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                ),
            ]),
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
        SizedBox(
          width: 42,
          child: Text('${(item.percent * 100).round()}%',
              textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        SizedBox(
          width: 74,
          child: Text(macroValue,
              textAlign: TextAlign.right, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
        ),
        if (planned != null)
          SizedBox(
            width: 96,
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                  size: 14, color: ok ? AppColors.success : AppColors.warning),
              const SizedBox(width: 3),
              Text('Día: $planned',
                  style: TextStyle(fontSize: 12, color: ok ? AppColors.success : AppColors.warning, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]),
    );
  }
}
