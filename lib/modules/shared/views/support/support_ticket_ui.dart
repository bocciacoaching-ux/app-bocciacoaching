import 'package:get/get.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';

import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_modal.dart';
import '../../../../core/theme/app_dimens.dart';
// ═══════════════════════════════════════════════════════════════════
// Etiquetas y colores
// ═══════════════════════════════════════════════════════════════════

abstract final class TicketLabels {
  // Getters: la clave es el dato que guarda la API; el texto se traduce.
  static Map<String, String> get categories => {
        'ErrorTecnico': 'tk.catFalla'.tr,
        'Evaluaciones': 'menu.evaluaciones'.tr,
        'Cuenta': 'tk.catCuenta'.tr,
        'Suscripcion': 'tk.catSuscripcion'.tr,
        'Otro': 'editProfile.docOtro'.tr,
      };

  static const categoryIcons = <String, IconData>{
    'ErrorTecnico': Symbols.bug_report_rounded,
    'Evaluaciones': Symbols.assignment_rounded,
    'Cuenta': Symbols.person_outline_rounded,
    'Suscripcion': Symbols.workspace_premium_rounded,
    'Otro': Symbols.help_rounded,
  };

  /// Prioridades que puede elegir el usuario ("Urgente" la asigna soporte).
  static Map<String, String> get priorities => {
        'Baja': 'tk.prioBaja'.tr,
        'Media': 'tk.prioMedia'.tr,
        'Alta': 'tk.prioAlta'.tr,
      };

  static Map<String, String> get statuses => {
        'Abierto': 'tk.estAbierto'.tr,
        'EnProgreso': 'tk.estEnProgreso'.tr,
        'EsperandoUsuario': 'tk.estEsperando'.tr,
        'Resuelto': 'tk.estResuelto'.tr,
        'Cerrado': 'tk.estCerrado'.tr,
      };

  static String category(String v) => categories[v] ?? v;
  static String status(String v) => statuses[v] ?? v;
  static String priority(String v) => v == 'Urgente' ? 'tk.urgente'.tr : (priorities[v] ?? v);

  static ({Color fg, Color bg}) statusColors(String status) => switch (status) {
        'Abierto' => (fg: AppColors.info, bg: AppColors.infoBg),
        'EnProgreso' => (fg: AppColors.primary, bg: AppColors.primary10),
        'EsperandoUsuario' => (fg: AppColors.warning, bg: AppColors.warningBg),
        'Resuelto' => (fg: AppColors.success, bg: AppColors.successBg),
        _ => (fg: AppColors.textSecondary, bg: AppColors.surfaceVariant),
      };

  static Color priorityColor(String p) => switch (p) {
        'Urgente' => AppColors.error,
        'Alta' => AppColors.warning,
        'Media' => AppColors.info,
        _ => AppColors.textSecondary,
      };
}

String formatTicketDate(DateTime? d, {bool withTime = true}) {
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  final date = '${two(d.day)}/${two(d.month)}/${d.year}';
  return withTime ? '$date ${two(d.hour)}:${two(d.minute)}' : date;
}

/// "hace 5 min", "hace 3 h", "ayer"... o la fecha si es más antiguo.
String relativeTicketDate(DateTime? d) {
  if (d == null) return '';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'fd.ahora'.tr;
  if (diff.inMinutes < 60) return 'fd.haceMin'.trParams({'a': '${diff.inMinutes}'});
  if (diff.inHours < 24) return 'fd.haceH'.trParams({'a': '${diff.inHours}'});
  if (diff.inDays == 1) return 'fd.ayer'.tr;
  if (diff.inDays < 7) return 'supportTicketUi.haceDias'.trParams({'a': '${diff.inDays}'});
  return formatTicketDate(d, withTime: false);
}

class TicketStatusChip extends StatelessWidget {
  final String status;
  final bool dense;
  const TicketStatusChip({super.key, required this.status, this.dense = false});

  @override
  Widget build(BuildContext context) {
    final c = TicketLabels.statusColors(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? AppSpace.s8 : AppSpace.s8, vertical: dense ? AppSpace.s2 : AppSpace.s4),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Text(
        TicketLabels.status(status),
        style: TextStyle(
          color: c.fg,
          fontSize: dense ? 11 : 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Selección de imágenes
// ═══════════════════════════════════════════════════════════════════

abstract final class TicketImagePicker {
  static final ImagePicker _picker = ImagePicker();

  /// Pregunta cámara o galería y devuelve las imágenes elegidas, ya
  /// comprimidas (máx. 1600 px, calidad 75). [remaining] es cuántas se
  /// pueden agregar todavía.
  static Future<List<PendingTicketImage>> pick(
    BuildContext context, {
    required int remaining,
  }) async {
    if (remaining <= 0) {
      _snack(context,
          'supportTicketUi.puedesAdjuntarHastaImagenes'.trParams({'a': '${SupportTicketService.maxImagesPerSend}'}));
      return const [];
    }

    final source = await showAppModal<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpace.s12),
              Text('ticketDetail.adjuntarImagenes'.tr,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
              const SizedBox(height: AppSpace.s4),
              Text(
                'supportTicketUi.capturasPantallaFotosFalla'.trParams({'a': '$remaining'}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpace.s12),
              ListTile(
                leading: Icon(Symbols.photo_library_rounded, color: AppColors.primary),
                title: Text('profileImagePicker.elegirGaleria'.tr),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(Symbols.photo_camera_rounded, color: AppColors.primary),
                title: Text('profileImagePicker.tomarFoto'.tr),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return const [];

    List<XFile> files;
    try {
      if (source == ImageSource.gallery) {
        files = await _picker.pickMultiImage(
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 75,
        );
      } else {
        final one = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 75,
        );
        files = one == null ? const [] : [one];
      }
    } catch (e) {
      if (context.mounted) _snack(context, 'supportTicketUi.noPudoAccederImagenes'.trParams({'a': '$e'}));
      return const [];
    }

    if (files.length > remaining) {
      if (context.mounted) {
        _snack(context, 'supportTicketUi.soloAgregaronImagenesMaximo'.trParams({'a': '$remaining', 'b': '${SupportTicketService.maxImagesPerSend}'}));
      }
      files = files.take(remaining).toList();
    }

    final result = <PendingTicketImage>[];
    var skipped = 0;
    for (final f in files) {
      final Uint8List bytes;
      try {
        bytes = await f.readAsBytes();
      } catch (_) {
        skipped++;
        continue;
      }
      final mime = _mimeOf(f, bytes);
      if (mime == null || bytes.length > SupportTicketService.maxImageBytes) {
        skipped++;
        continue;
      }
      result.add(PendingTicketImage(
        fileName: f.name.isEmpty ? 'imagen.jpg' : f.name,
        mimeType: mime,
        bytes: bytes,
      ));
    }
    if (skipped > 0 && context.mounted) {
      _snack(context,
          'supportTicketUi.imagenEsNoAgregaron'.trParams({'a': '$skipped'}));
    }
    return result;
  }

  /// Tipo real según la firma del archivo.
  static String? _mimeOf(XFile f, Uint8List b) {
    if (b.length >= 4 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return 'image/png';
    }
    if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return 'image/jpeg';
    if (b.length >= 12 && b[0] == 0x52 && b[1] == 0x49 && b[8] == 0x57 && b[9] == 0x45) {
      return 'image/webp';
    }
    return null;
  }

  static void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar(text),
    );
  }
}

/// Fila de miniaturas de las imágenes pendientes de enviar, con botón para
/// quitar cada una.
class PendingImagesStrip extends StatelessWidget {
  final List<PendingTicketImage> images;
  final ValueChanged<int> onRemove;
  final double size;

  const PendingImagesStrip({
    super.key,
    required this.images,
    required this.onRemove,
    this.size = 72,
  });

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: size + 8,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(top: AppSpace.s8),
        itemCount: images.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpace.s8),
        itemBuilder: (context, i) => Stack(
          clipBehavior: Clip.none,
          children: [
            GestureDetector(
              onTap: () => showTicketImageViewer(context, images[i].bytes, images[i].fileName),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: Image.memory(images[i].bytes,
                    width: size, height: size, fit: BoxFit.cover,
                    semanticLabel: 'supportTicketUi.verImagen'.trParams({'a': '${images[i].fileName}'})),
              ),
            ),
            Positioned(
              top: -6,
              right: -6,
              child: Material(
                color: AppColors.errorFill,
                shape: const CircleBorder(
                    side: BorderSide(color: AppColors.white, width: 2)),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => onRemove(i),
                  child: Padding(
                    padding: EdgeInsets.all(AppSpace.s2),
                    child: Icon(Symbols.close_rounded, size: 14, color: AppColors.white, semanticLabel: 'supportTicketUi.quitarImagen'.tr),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Imágenes adjuntas ya guardadas
// ═══════════════════════════════════════════════════════════════════

/// Miniatura de un adjunto del ticket. La imagen se descarga con el token
/// del usuario (el endpoint está protegido) y se guarda en caché.
class TicketAttachmentThumb extends StatefulWidget {
  final String ticketId;
  final SupportTicketAttachment attachment;
  final double size;

  const TicketAttachmentThumb({
    super.key,
    required this.ticketId,
    required this.attachment,
    this.size = 96,
  });

  @override
  State<TicketAttachmentThumb> createState() => _TicketAttachmentThumbState();
}

class _TicketAttachmentThumbState extends State<TicketAttachmentThumb> {
  late Future<Uint8List?> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = SupportTicketService.instance
        .attachmentBytes(widget.ticketId, widget.attachment.attachmentId);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return FutureBuilder<Uint8List?>(
      future: _future,
      builder: (context, snap) {
        Widget child;
        VoidCallback? onTap;
        if (snap.connectionState != ConnectionState.done) {
          child = const Center(
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        } else if (snap.data == null) {
          child = Center(
            child: Icon(Symbols.broken_image_rounded, color: AppColors.iconMuted),
          );
          onTap = () => setState(_load);
        } else {
          final bytes = snap.data!;
          child = Image.memory(bytes, width: size, height: size, fit: BoxFit.cover,
              semanticLabel: 'supportTicketUi.verImagen'.trParams({'a': '${widget.attachment.fileName}'}));
          onTap = () => showTicketImageViewer(context, bytes, widget.attachment.fileName);
        }
        return Tooltip(
          message: widget.attachment.fileName,
          child: GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Container(
                width: size,
                height: size,
                color: AppColors.surfaceVariant,
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

class TicketAttachmentsWrap extends StatelessWidget {
  final String ticketId;
  final List<SupportTicketAttachment> attachments;
  final double size;

  const TicketAttachmentsWrap({
    super.key,
    required this.ticketId,
    required this.attachments,
    this.size = 88,
  });

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: attachments
          .map((a) => TicketAttachmentThumb(
                key: ValueKey(a.attachmentId),
                ticketId: ticketId,
                attachment: a,
                size: size,
              ))
          .toList(),
    );
  }
}

/// Visor a pantalla completa con zoom.
Future<void> showTicketImageViewer(BuildContext context, Uint8List bytes, String title) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(child: Image.memory(bytes, fit: BoxFit.contain, semanticLabel: title)),
            ),
          ),
          SafeArea(
            child: Row(
              children: [
                IconButton(tooltip: 'comun.cerrar'.tr,
                  icon: const Icon(Symbols.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: AppType.body),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
