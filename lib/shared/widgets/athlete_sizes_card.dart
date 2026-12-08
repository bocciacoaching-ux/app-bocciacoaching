import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/athlete_sizes.dart';

/// Tallas y medidas del deportista (implementación deportiva): estatura,
/// peso, camiseta, chaqueta, pantalón, calzado y observaciones.
class AthleteSizesCard extends StatelessWidget {
  final AthleteSizes sizes;

  /// Texto cuando no hay datos (p. ej. invita a completarlos).
  final String emptyText;

  /// Acción opcional (p. ej. "Completar" en el propio perfil).
  final VoidCallback? onEdit;

  /// Sin marco propio (dentro de otra tarjeta).
  final bool flat;

  const AthleteSizesCard({
    super.key,
    required this.sizes,
    this.emptyText = 'Aún no registra tallas ni medidas.',
    this.onEdit,
    this.flat = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = sizes;
    final items = <(IconData, String, String)>[
      (Icons.checkroom_outlined, 'Camiseta', s.shirtSize ?? '—'),
      (Icons.dry_cleaning_outlined, 'Chaqueta', s.jacketSize ?? '—'),
      (Icons.straighten_rounded, 'Pantalón', s.pantsSize ?? '—'),
      (Icons.directions_walk_rounded, 'Calzado', s.shoeSize ?? '—'),
      (Icons.height_rounded, 'Estatura', AthleteSizes.fmt(s.heightCm, 'cm')),
      (Icons.monitor_weight_outlined, 'Peso', AthleteSizes.fmt(s.weightKg, 'kg')),
    ];
    return Container(
      padding: flat ? EdgeInsets.zero : const EdgeInsets.all(16),
      decoration: flat
          ? null
          : BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.neutral8),
            ),
      child: s.isEmpty
          ? Row(children: [
              const Icon(Icons.checkroom_outlined, color: AppColors.neutral5),
              const SizedBox(width: 10),
              Expanded(child: Text(emptyText, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
              if (onEdit != null) TextButton(onPressed: onEdit, child: const Text('Completar')),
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
                const SizedBox(height: 10),
                Text('IMC ${s.bmi!.toStringAsFixed(1)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
              if ((s.notes ?? '').isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(10)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.notes_rounded, size: 16, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(s.notes!, style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary))),
                  ]),
                ),
              ],
              if (onEdit != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Actualizar'),
                  ),
                ),
            ]),
    );
  }

  Widget _tile(IconData icon, String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 18, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              Text(value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: value == '—' ? AppColors.neutral5 : AppColors.headerGradientTop)),
            ]),
          ),
        ]),
      );
}
