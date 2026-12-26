import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

/// Modal centrado en la pantalla: reemplaza las hojas que suben desde abajo.
///
/// Recibe los mismos parámetros que `showModalBottomSheet` para cambiarlo sin
/// tocar el contenido; los propios de la hoja (manija, arrastre, forma) se
/// ignoran. En el teléfono ocupa casi todo el ancho; en tablet y escritorio
/// tiene un ancho máximo y queda al centro. Nunca pasa del 88 % del alto: el
/// contenido largo se desplaza dentro. Tiene una ✕ para cerrar y se cierra
/// tocando fuera (salvo [isDismissible] = false).
Future<T?> showAppModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool? showDragHandle,
  Color? backgroundColor,
  ShapeBorder? shape,
  bool useSafeArea = false,
  BoxConstraints? constraints,
  bool isDismissible = true,
  bool enableDrag = true,
  bool showClose = true,
  double maxWidth = 560,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: isDismissible,
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      final narrow = size.width < 600;
      final width = constraints != null && constraints.maxWidth.isFinite ? constraints.maxWidth : maxWidth;
      return Dialog(
        // Las hojas con fondo transparente dibujaban su propio fondo: el modal usa el de la app.
        backgroundColor: backgroundColor == null || backgroundColor.a == 0 ? AppColors.surface : backgroundColor,
        surfaceTintColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: narrow ? AppSpace.s12 : AppSpace.s32, vertical: AppSpace.s24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width, maxHeight: size.height * 0.88),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (showClose && isDismissible)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpace.s4, right: AppSpace.s4),
                  child: IconButton(
                    tooltip: 'Cerrar',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Symbols.close_rounded, color: AppColors.textSecondary),
                    onPressed: () => Navigator.of(ctx).maybePop(),
                  ),
                ),
              )
            else
              const SizedBox(height: AppSpace.s16),
            Flexible(
              // El diálogo ya sube con el teclado: el contenido no suma ese espacio otra vez.
              child: MediaQuery.removeViewInsets(
                context: ctx,
                removeBottom: true,
                child: Builder(builder: builder),
              ),
            ),
          ]),
        ),
      );
    },
  );
}
