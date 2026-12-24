import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_controller.dart';
import '../../core/theme/app_dimens.dart';

/// Selector de tema: Automático (sigue al sistema), Claro u Oscuro.
///
/// Tres botones del mismo ancho con ícono y nombre; el elegido queda
/// resaltado. Se usa en el menú lateral y en Perfil → Preferencias.
class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ThemeController.instance,
      builder: (context, _) {
        final current = ThemeController.instance.mode;
        return Semantics(
          container: true,
          label: 'theme.semantica'.tr,
          child: Container(
            padding: const EdgeInsets.all(AppSpace.s2),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                for (final m in AppThemeMode.values)
                  Expanded(child: _Option(mode: m, selected: m == current)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Option extends StatelessWidget {
  final AppThemeMode mode;
  final bool selected;
  const _Option({required this.mode, required this.selected});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primary : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: mode == AppThemeMode.system ? 'theme.autoSemantica'.tr : themeModeLabel(mode),
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        elevation: selected ? 1 : 0,
        shadowColor: AppColors.shadow.withValues(alpha: 0.3),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => ThemeController.instance.setMode(mode),
          child: SizedBox(
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(mode.icon, size: 18, color: fg),
                const SizedBox(height: AppSpace.s2),
                Text(
                  themeModeLabel(mode),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Nombre del tema en el idioma de la app.
String themeModeLabel(AppThemeMode mode) => switch (mode) {
      AppThemeMode.system => 'theme.auto'.tr,
      AppThemeMode.light => 'theme.claro'.tr,
      AppThemeMode.dark => 'theme.oscuro'.tr,
    };
