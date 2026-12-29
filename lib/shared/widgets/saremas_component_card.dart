import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/saremas_plan.dart';

/// Componente técnico que se está evaluando: lo más visible de la pantalla.
class SaremasComponentCard extends StatelessWidget {
  final String component;

  /// Lanzamiento [number] de [total] de este componente.
  final int number;
  final int total;

  const SaremasComponentCard({super.key, required this.component, required this.number, required this.total});

  @override
  Widget build(BuildContext context) {
    final info = saremasComponent(component);
    final soft = AppColors.white.withValues(alpha: 0.85);
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 560;
      final icon = wide ? 72.0 : 56.0;
      final title = Row(children: [
        Container(
          width: icon,
          height: icon,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Icon(info.icon, size: icon * 0.6, color: AppColors.primaryStrong),
        ),
        SizedBox(width: wide ? AppSpace.s20 : AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('sx.componente'.tr,
                style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600, color: soft)),
            Semantics(
              header: true,
              child: Text(component,
                  style: TextStyle(
                      fontSize: wide ? 40 : AppType.headlineLg,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.white)),
            ),
            Text(info.hint, style: TextStyle(fontSize: AppType.bodySm, color: soft)),
          ]),
        ),
      ]);
      final progress = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('sx.componenteLanzamiento'.trParams({'a': '$number', 'b': '$total'}),
            style: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700, color: AppColors.white)),
        const SizedBox(height: AppSpace.s8),
        // Una marca por lanzamiento; si son muchos, una barra continua.
        if (total <= 12)
          Row(children: [
            for (var i = 1; i <= total; i++) ...[
              if (i > 1) const SizedBox(width: AppSpace.s4),
              Expanded(
                child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: i <= number ? 1 : 0.3),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                ),
              ),
            ],
          ])
        else
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: LinearProgressIndicator(
              value: number / total,
              minHeight: 8,
              color: AppColors.white,
              backgroundColor: AppColors.white.withValues(alpha: 0.3),
            ),
          ),
      ]);
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(wide ? AppSpace.s20 : AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.headerGradientTop,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: wide
            ? Row(children: [
                Expanded(child: title),
                const SizedBox(width: AppSpace.s20),
                SizedBox(width: 200, child: progress),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                title,
                const SizedBox(height: AppSpace.s12),
                progress,
              ]),
      );
    });
  }
}
