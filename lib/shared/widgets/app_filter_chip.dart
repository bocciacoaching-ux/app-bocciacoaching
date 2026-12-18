import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Pastilla de filtro de la app (mismo estilo que los filtros de Comunidad):
/// elegida con el azul de relleno y texto blanco; sin elegir, superficie con
/// borde. El ícono puede llevar el color de su categoría cuando no está elegida.
class AppFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;
  final Color? iconColor;

  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.white : AppColors.textPrimary;
    return ChoiceChip(
      avatar: icon == null ? null : Icon(icon, size: 16, color: selected ? AppColors.white : (iconColor ?? AppColors.primary)),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primaryFill,
      backgroundColor: AppColors.surface,
      side: BorderSide(color: selected ? AppColors.primaryFill : AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
      labelStyle: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: fg),
      onSelected: (_) => onSelected(),
    );
  }
}
