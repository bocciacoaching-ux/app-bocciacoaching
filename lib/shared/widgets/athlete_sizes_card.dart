import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/athlete_sizes.dart';
import '../../core/theme/app_dimens.dart';

/// Tallas y medidas del deportista (implementación deportiva): estatura,
/// peso, camiseta, chaqueta, pantalón, calzado y observaciones.
class AthleteSizesCard extends StatelessWidget {
  final AthleteSizes sizes;

  /// Texto cuando no hay datos (p. ej. invita a completarlos).
  final String? _emptyText;
  String get emptyText => _emptyText ?? 'asc.sinTallas'.tr;

  /// Acción opcional (p. ej. "Completar" en el propio perfil).
  final VoidCallback? onEdit;

  /// Sin marco propio (dentro de otra tarjeta).
  final bool flat;

  const AthleteSizesCard({
    super.key,
    required this.sizes,
    String? emptyText,
    this.onEdit,
    this.flat = false,
  }) : _emptyText = emptyText;

  @override
  Widget build(BuildContext context) {
    final s = sizes;
    final items = <(IconData, String, String)>[
      (Symbols.checkroom_rounded, 'Camiseta', s.shirtSize ?? '—'),
      (Symbols.dry_cleaning_rounded, 'Chaqueta', s.jacketSize ?? '—'),
      (Symbols.straighten_rounded, 'editProfile.pantalon'.tr, s.pantsSize ?? '—'),
      (Symbols.directions_walk_rounded, 'Calzado', s.shoeSize ?? '—'),
      (Symbols.height_rounded, 'Estatura', AthleteSizes.fmt(s.heightCm, 'cm')),
      (Symbols.monitor_weight_rounded, 'Peso', AthleteSizes.fmt(s.weightKg, 'kg')),
    ];
    return Container(
      padding: flat ? EdgeInsets.zero : const EdgeInsets.all(AppSpace.s16),
      decoration: flat
          ? null
          : BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.border),
            ),
      child: s.isEmpty
          ? Row(children: [
              Icon(Symbols.checkroom_rounded, color: AppColors.iconMuted),
              const SizedBox(width: AppSpace.s8),
              Expanded(child: Text(emptyText, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm))),
              if (onEdit != null) TextButton(onPressed: onEdit, child: Text('athleteSizes.completar'.tr)),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              LayoutBuilder(builder: (context, c) {
                final cols = c.maxWidth >= 600 ? 3 : 2;
                const gap = 10.0;
                final w = (c.maxWidth - gap * (cols - 1)) / cols;
                return Wrap(spacing: gap, runSpacing: gap, children: [
                  for (final it in items) SizedBox(width: w, child: _tile(it.$1, it.$2, it.$3)),
                ]);
              }),
              if (s.bmi != null) ...[
                const SizedBox(height: AppSpace.s8),
                Text('athleteSizes.imc'.trParams({'a': '${s.bmi!.toStringAsFixed(1)}'}),
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              ],
              if ((s.notes ?? '').isNotEmpty) ...[
                const SizedBox(height: AppSpace.s8),
                Container(
                  padding: const EdgeInsets.all(AppSpace.s8),
                  decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Symbols.notes_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                        child: Text(s.notes!, style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary))),
                  ]),
                ),
              ],
              if (onEdit != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Symbols.edit_rounded, size: 16),
                    label: Text('ticketDetail.actualizar'.tr),
                  ),
                ),
            ]),
    );
  }

  Widget _tile(IconData icon, String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.w800,
                      color: value == '—' ? AppColors.textSecondary : AppColors.primaryStrong)),
            ]),
          ),
        ]),
      );
}
