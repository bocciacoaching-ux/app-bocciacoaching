import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import '../../core/theme/app_colors.dart';
import 'user_avatar.dart';
import '../../core/theme/app_dimens.dart';

/// Chip del AppBar que muestra el equipo activo y abre el end-drawer
/// de cambio de equipo al ser pulsado.
///
/// Muestra el rótulo «Equipo activo» sobre el nombre del equipo y, a la
/// izquierda (en orden de prioridad):
/// 1. La imagen del equipo ([teamImageUrl]) si está disponible.
/// 2. La bandera del país del equipo ([teamFlag]).
/// 3. La inicial del nombre del equipo.
///
/// El país ([teamSubtitle]) no se escribe: lo dice la bandera y se incluye
/// en el texto para lector de pantalla.
class TeamSelectorChip extends StatelessWidget {
  final String teamName;
  final String teamFlag;
  final String teamSubtitle;
  final String? teamImageUrl;
  final VoidCallback onTap;

  /// Clave del chip en sí (sin el espacio que lo alinea), para el recorrido.
  final Key? chipKey;

  /// Acción a mostrar cuando el usuario todavía no tiene equipo, p. ej.
  /// «Crear equipo» (coach) o «Unirte a un equipo» (atleta). Si es `null`,
  /// se muestra «Sin equipo» como nombre.
  final String? emptyAction;

  const TeamSelectorChip({
    this.chipKey,
    super.key,
    required this.teamName,
    required this.teamFlag,
    required this.teamSubtitle,
    required this.onTap,
    this.teamImageUrl,
    this.emptyAction,
  });

  bool get _noTeam => teamName.trim().isEmpty || teamName == 'Sin equipo';

  static const double _avatarSize = 32;

  @override
  Widget build(BuildContext context) {
    // La barra ya limita el título al espacio que queda entre el botón de
    // la izquierda y las acciones; acá solo ponemos un máximo para que no
    // quede demasiado ancho en escritorio.
    const maxChipWidth = 320.0;
    final subtitle = teamSubtitle.isNotEmpty ? ', $teamSubtitle' : '';
    final empty = _noTeam && emptyAction != null;
    final overline = empty ? 'tablero.sinEquipo'.tr : 'nav.equipoActivo'.tr;
    final title = empty ? emptyAction! : teamName;
    final semantics = empty
        ? '${'tablero.sinEquipo'.tr}. $emptyAction'
        : 'nav.equipoActivoSem'.trParams({'equipo': '$teamName$subtitle'});

    // Botón accesible: se anuncia como «Equipo activo: X, país. Cambiar
    // equipo»,
    // se puede enfocar con teclado y responde al pasar el mouse o tocarlo.
    // container: el AppBar envuelve el título en un encabezado; sin esto el
    // chip se funde con él y se anuncia como título, no como botón.
    final chip = Semantics(
      key: chipKey,
      container: true,
      button: true,
      label: semantics,
      excludeSemantics: true,
      // Con poco espacio (móvil con varias acciones en la barra) se ocultan la
      // bandera y «Equipo activo» para que entre el nombre del equipo.
      child: LayoutBuilder(builder: (context, c) {
        final compact = c.maxWidth < 200;
        // (la bandera y «Equipo activo» se anuncian igual en el nombre accesible)
        return ConstrainedBox(
        constraints:
            const BoxConstraints(maxWidth: maxChipWidth, minHeight: 44),
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: AppColors.border),
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.s6, AppSpace.s4, AppSpace.s6, AppSpace.s4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!compact) ...[
                    _buildAvatar(),
                    const SizedBox(width: AppSpace.s8),
                  ] else
                    const SizedBox(width: AppSpace.s4),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // En compacto, solo el nombre (hasta dos líneas).
                        if (!compact) Text(
                          overline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppType.label,
                            height: 1.25,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          title,
                          maxLines: compact ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: compact ? AppType.bodySm : AppType.body,
                            height: compact ? 1.15 : 1.2,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textStrong,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Sin equipo es una acción directa, no un desplegable.
                  if (!empty) ...[
                    const SizedBox(width: AppSpace.s4),
                    Icon(
                      Symbols.expand_more_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  ] else
                    const SizedBox(width: AppSpace.s6),
                ],
              ),
            ),
          ),
        ),
      );
      }),
    );

    // En iPad y escritorio (≥ 600 px) va a la derecha, junto a las
    // notificaciones y el avatar; en móvil queda centrado en la barra.
    if (MediaQuery.sizeOf(context).width >= 600) {
      return Align(alignment: AlignmentDirectional.centerEnd, child: chip);
    }
    return chip;
  }

  Widget _buildAvatar() {
    if (_noTeam && emptyAction != null) {
      return _placeholder(
        child: Icon(Symbols.add_rounded, color: AppColors.primary, size: 20),
      );
    }
    if (teamImageUrl != null && teamImageUrl!.isNotEmpty) {
      return AppImage(
        source: teamImageUrl,
        width: _avatarSize,
        height: _avatarSize,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        fallback: _fallbackAvatar(),
        loading: _placeholder(
          child: SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: AppColors.primary),
          ),
        ),
      );
    }
    return _fallbackAvatar();
  }

  Widget _fallbackAvatar() {
    if (teamFlag.isNotEmpty) {
      // Fondo neutro: el color lo pone la bandera.
      return _placeholder(
        color: AppColors.surfaceVariant,
        child: ExcludeSemantics(
          child: Text(teamFlag,
              style: const TextStyle(fontSize: AppType.titleSm, height: 1)),
        ),
      );
    }
    if (teamName.isNotEmpty && teamName != 'Sin equipo') {
      final initial = teamName.trim()[0].toUpperCase();
      return _placeholder(
        child: Text(
          initial,
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.body,
          ),
        ),
      );
    }
    return _placeholder(
      child: Icon(
        Symbols.group_rounded,
        color: AppColors.primary,
        size: 16,
      ),
    );
  }

  Widget _placeholder({required Widget child, Color? color}) {
    return Container(
      width: _avatarSize,
      height: _avatarSize,
      decoration: BoxDecoration(
        color: color ?? AppColors.primary10,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}
