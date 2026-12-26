import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Menú desplegable de la app: los «tres puntos» y cualquier lista de
/// opciones que se abre al tocar algo (un chip, una tarjeta, un ícono).
///
/// Todos los menús salen de acá para verse iguales: misma letra (14,
/// semi-negrita), íconos de 20 en gris, filas de al menos 44 de alto, textos
/// largos en hasta dos líneas, y las opciones peligrosas en rojo, al final y
/// separadas por una línea. Cada parte es opcional: el ícono, la descripción,
/// la marca de elegido o el encabezado se muestran solo si se pasan.
///
/// ```dart
/// AppMenu<String>(
///   onSelected: (v) { ... },
///   items: [
///     AppMenuItem('edit', 'comp.editar'.tr, icon: Symbols.edit_rounded),
///     AppMenuItem('delete', 'privacySecurity.eliminar'.tr,
///         icon: Symbols.delete_rounded, destructive: true),
///   ],
/// )
/// ```
class AppMenu<T> extends StatelessWidget {
  const AppMenu({
    super.key,
    required this.items,
    required this.onSelected,
    this.icon = Symbols.more_vert_rounded,
    this.iconColor,
    this.iconSize,
    this.tooltip,
    this.child,
    this.below = false,
    this.offset,
    this.onOpened,
    this.compact = false,
    this.enabled = true,
  });

  /// Opciones del menú: [AppMenuItem], [AppMenuDivider] y [AppMenuHeader].
  final List<AppMenuEntry<T>> items;

  final ValueChanged<T> onSelected;

  /// Ícono del botón que abre el menú (por defecto, tres puntos verticales).
  /// No se usa si se pasa [child].
  final IconData icon;

  /// Color del ícono del botón; por defecto, gris de íconos.
  final Color? iconColor;
  final double? iconSize;

  /// Texto para lectores de pantalla y al pasar el mouse
  /// (por defecto, «Opciones»).
  final String? tooltip;

  /// Lo que se toca para abrir el menú, en lugar del ícono (un chip, una
  /// tarjeta, un texto).
  final Widget? child;

  /// Abre el menú debajo de lo que se tocó, sin taparlo.
  final bool below;
  final Offset? offset;
  final VoidCallback? onOpened;

  /// Botón sin relleno alrededor del ícono, para filas apretadas.
  final bool compact;
  final bool enabled;

  /// Forma, color y sombra de todos los menús (también la usa el tema).
  static ShapeBorder get shape => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.border),
      );

  /// Ancho mínimo y máximo del menú: los textos más largos pasan a dos líneas.
  static const constraints = BoxConstraints(minWidth: 200, maxWidth: 320);

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: tooltip ?? 'mi.opciones'.tr,
      enabled: enabled,
      onSelected: onSelected,
      onOpened: onOpened,
      position: below ? PopupMenuPosition.under : PopupMenuPosition.over,
      offset: offset ?? (below ? const Offset(0, AppSpace.s4) : Offset.zero),
      padding: compact ? EdgeInsets.zero : const EdgeInsets.all(AppSpace.s8),
      menuPadding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      constraints: constraints,
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.md,
      shadowColor: AppColors.shadow.withValues(alpha: 0.12),
      shape: shape,
      icon: child == null ? Icon(icon, color: iconColor ?? AppColors.iconMuted, size: iconSize) : null,
      iconSize: iconSize,
      itemBuilder: (_) => _entries(),
      child: child,
    );
  }

  /// Arma las filas: las opciones peligrosas van al final, separadas por una
  /// línea; no quedan líneas sueltas al principio, al final ni repetidas; y si
  /// alguna opción tiene ícono, las que no tienen dejan su lugar para que los
  /// textos queden alineados.
  List<PopupMenuEntry<T>> _entries() {
    final normal = <AppMenuEntry<T>>[];
    final danger = <AppMenuItem<T>>[];
    for (final e in items) {
      if (e is AppMenuItem<T> && e.destructive) {
        danger.add(e);
      } else {
        normal.add(e);
      }
    }
    final ordered = <AppMenuEntry<T>>[
      ...normal,
      if (danger.isNotEmpty) AppMenuDivider<T>(),
      ...danger,
    ];
    final clean = <AppMenuEntry<T>>[];
    for (final e in ordered) {
      if (e is AppMenuDivider<T> && (clean.isEmpty || clean.last is AppMenuDivider<T>)) continue;
      clean.add(e);
    }
    while (clean.isNotEmpty && clean.last is AppMenuDivider<T>) {
      clean.removeLast();
    }
    final reserveIcon = clean.any((e) => e is AppMenuItem<T> && e.icon != null);
    return [for (final e in clean) _entry(e, reserveIcon)];
  }

  PopupMenuEntry<T> _entry(AppMenuEntry<T> e, bool reserveIcon) {
    switch (e) {
      case AppMenuItem<T>():
        return PopupMenuItem<T>(
          value: e.value,
          enabled: e.enabled,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
          child: _AppMenuRow(item: e, reserveIcon: reserveIcon),
        );
      case AppMenuDivider<T>():
        return const PopupMenuDivider(height: AppSpace.s8 + 1);
      case AppMenuHeader<T>():
        return _HeaderEntry<T>(e.child);
    }
  }
}

/// Una fila del [AppMenu].
sealed class AppMenuEntry<T> {
  const AppMenuEntry();
}

/// Opción que se puede elegir.
class AppMenuItem<T> extends AppMenuEntry<T> {
  const AppMenuItem(
    this.value,
    this.label, {
    this.icon,
    this.description,
    this.destructive = false,
    this.selected = false,
    this.enabled = true,
  });

  final T value;
  final String label;

  /// Ícono a la izquierda; opcional.
  final IconData? icon;

  /// Segunda línea más chica que explica la opción; opcional.
  final String? description;

  /// Borrar, quitar, salir, bloquear…: en rojo, al final y separada.
  final bool destructive;

  /// La opción que está elegida ahora (equipo, filtro, tema): lleva una
  /// marca a la derecha y el ícono relleno.
  final bool selected;
  final bool enabled;
}

/// Línea que separa grupos de opciones.
class AppMenuDivider<T> extends AppMenuEntry<T> {
  const AppMenuDivider();
}

/// Contenido fijo arriba del menú que no se elige (p. ej. la cuenta y el
/// plan en el menú de perfil).
class AppMenuHeader<T> extends AppMenuEntry<T> {
  const AppMenuHeader(this.child);
  final Widget child;
}

class _AppMenuRow<T> extends StatelessWidget {
  const _AppMenuRow({required this.item, required this.reserveIcon});

  final AppMenuItem<T> item;
  final bool reserveIcon;

  @override
  Widget build(BuildContext context) {
    final color = item.destructive ? AppColors.error : AppColors.textPrimary;
    final iconColor = item.destructive
        ? AppColors.error
        : item.selected
            ? AppColors.primary
            : AppColors.iconMuted;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Row(
        children: [
          if (item.icon != null || reserveIcon) ...[
            SizedBox(
              width: 20,
              child:
                  item.icon == null ? null : Icon(item.icon, size: 20, fill: item.selected ? 1 : 0, color: iconColor),
            ),
            const SizedBox(width: AppSpace.s12),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.body,
                    fontWeight: item.selected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                    height: 1.3,
                  ),
                ),
                if (item.description != null) ...[
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    item.description!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.3),
                  ),
                ],
              ],
            ),
          ),
          if (item.selected) ...[
            const SizedBox(width: AppSpace.s12),
            Icon(Symbols.check_rounded, size: 20, color: AppColors.primary),
          ],
        ],
      ),
    );
    return Semantics(
      selected: item.selected,
      child: item.enabled ? row : Opacity(opacity: 0.45, child: row),
    );
  }
}

class _HeaderEntry<T> extends PopupMenuEntry<T> {
  const _HeaderEntry(this.child);
  final Widget child;

  @override
  double get height => 0;

  @override
  bool represents(T? value) => false;

  @override
  State<_HeaderEntry<T>> createState() => _HeaderEntryState<T>();
}

class _HeaderEntryState<T> extends State<_HeaderEntry<T>> {
  @override
  Widget build(BuildContext context) => widget.child;
}
