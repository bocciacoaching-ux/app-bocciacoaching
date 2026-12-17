import 'package:flutter/material.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import 'create_ticket_screen.dart';
import 'ticket_detail_screen.dart';
import '../../../../core/theme/app_dimens.dart';

/// Atajos del flujo de soporte para no encadenar pantallas:
/// el formulario de nuevo ticket se abre encima en una ventana centrada y
/// el ticket se abre directo.
abstract final class SupportFlow {
  /// Abre el formulario de nuevo ticket sin salir de la pantalla actual.
  /// Devuelve el ticket creado, o null si se canceló.
  static Future<SupportTicketDetail?> create(BuildContext context, {String category = 'ErrorTecnico'}) {
    final size = MediaQuery.sizeOf(context);
    final narrow = size.width < 600;
    // Ventana centrada en todos los tamaños (el formulario trae su propia barra para cerrar).
    return showDialog<SupportTicketDetail>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: EdgeInsets.symmetric(horizontal: narrow ? AppSpace.s12 : AppSpace.s24, vertical: AppSpace.s24),
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 640, maxHeight: size.height * 0.9),
          child: CreateTicketScreen(initialCategory: category, modal: true),
        ),
      ),
    );
  }

  /// Abre un ticket (conversación con soporte).
  static Future<void> open(BuildContext context, String ticketId, {SupportTicketDetail? initial}) =>
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TicketDetailScreen(ticketId: ticketId, initial: initial)),
      );

  /// Reportar una falla y, al crearla, abrir su conversación: un solo paso.
  static Future<SupportTicketDetail?> reportAndOpen(BuildContext context) async {
    final created = await create(context);
    if (created != null && context.mounted) {
      await open(context, created.ticketId, initial: created);
    }
    return created;
  }
}
