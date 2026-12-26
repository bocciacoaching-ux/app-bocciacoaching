import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/i18n/language_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Selector de idioma: Automático (el del dispositivo), Español, English o
/// Português. Mismo estilo que el selector de tema; se usa en Perfil →
/// Preferencias.
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LanguageController.instance,
      builder: (context, _) {
        final current = LanguageController.instance.mode;
        return Semantics(
          container: true,
          label: 'lang.titulo'.tr,
          child: Container(
            padding: const EdgeInsets.all(AppSpace.s2),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                for (final m in AppLanguage.values)
                  Expanded(child: _Option(language: m, selected: m == current)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Option extends StatelessWidget {
  final AppLanguage language;
  final bool selected;
  const _Option({required this.language, required this.selected});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.primary : AppColors.textSecondary;
    final label = language == AppLanguage.auto ? 'lang.auto'.tr : language.label;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        elevation: selected ? 1 : 0,
        shadowColor: AppColors.shadow.withValues(alpha: 0.3),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => LanguageController.instance.setMode(language),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(language.icon, size: 20, color: fg),
              const SizedBox(height: AppSpace.s2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppType.caption,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
