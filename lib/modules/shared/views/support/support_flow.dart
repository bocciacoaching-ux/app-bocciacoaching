import 'package:flutter/material.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import 'create_ticket_screen.dart';
import 'ticket_detail_screen.dart';

/// Atajos del flujo de soporte para no encadenar pantallas:
/// el formulario de nuevo ticket se abre encima (hoja inferior en el
/// celular, ventana en tablet/computador) y el ticket se abre directo.
abstract final class SupportFlow {
  /// Abre el formulario de nuevo ticket sin salir de la pantalla actual.
  /// Devuelve el ticket creado, o null si se canceló.
  static Future<SupportTicketDetail?> create(BuildContext context, {String category = 'ErrorTecnico'}) {
    final size = MediaQuery.sizeOf(context);
    final form = ClipRRect(
      borderRadius: size.width >= 700
          ? BorderRadius.circular(20)
          : const BorderRadius.vertical(top: Radius.circular(20)),
      child: CreateTicketScreen(initialCategory: category, modal: true),
    );
    if (size.width >= 700) {
      return showDialog<SupportTicketDetail>(
        context: context,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.all(24),
          backgroundColor: AppColors.background,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 640, maxHeight: size.height * 0.9),
            child: form,
          ),
        ),
      );
    }
    return showModalBottomSheet<SupportTicketDetail>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(heightFactor: 0.94, child: form),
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
