import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';

import 'app_notice.dart';
/// Helper centralizado para que el usuario seleccione una imagen de perfil
/// desde la **cámara** o la **galería**, con un bottom sheet consistente
/// con el sistema de diseño de la app.
///
/// La imagen se devuelve como un objeto [XFile] (referencia al archivo
/// temporal) listo para ser leído como bytes y enviado a la API.
abstract final class ProfileImagePicker {
  static final ImagePicker _picker = ImagePicker();

  /// Muestra un bottom sheet con las opciones disponibles y devuelve la
  /// imagen seleccionada, o `null` si el usuario cancela / hay error.
  ///
  /// La imagen se comprime automáticamente (máx. 1024px, calidad 80) para
  /// reducir el tamaño antes de enviarla a la API.
  static Future<XFile?> pick(BuildContext context) async =>
      (await pickOrRemove(context))?.file;

  /// Igual que [pick], pero si [canRemove] es `true` el menú muestra además
  /// "Quitar foto actual". Devuelve `null` si el usuario cancela.
  static Future<ProfilePhotoChoice?> pickOrRemove(
    BuildContext context, {
    bool canRemove = false,
    String title = 'Foto de perfil',
    String removeSubtitle = 'Volver a mostrar tus iniciales',
    bool frontCamera = true,
  }) async {
    final action = await showModalBottomSheet<_SheetAction>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (ctx) => _SourcePickerSheet(
        canRemove: canRemove,
        title: title,
        removeSubtitle: removeSubtitle,
      ),
    );

    if (action == null) return null;
    if (action == _SheetAction.remove) {
      return const ProfilePhotoChoice._(file: null, remove: true);
    }
    if (!context.mounted) return null;
    final file = await _pickFrom(
      context,
      action == _SheetAction.camera ? ImageSource.camera : ImageSource.gallery,
      frontCamera: frontCamera,
    );
    return file == null ? null : ProfilePhotoChoice._(file: file, remove: false);
  }

  static Future<XFile?> _pickFrom(BuildContext context, ImageSource source, {bool frontCamera = true}) async {

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
        preferredCameraDevice: frontCamera ? CameraDevice.front : CameraDevice.rear,
      );
      return picked;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('No se pudo acceder a la imagen: $e', type: NoticeType.error),
        );
      }
      return null;
    }
  }

  /// Devuelve el tamaño en bytes del archivo seleccionado (útil para
  /// validar antes de subir).
  ///
  /// Usa la API de [XFile] (no `dart:io`), así que funciona también en web.
  static Future<int> sizeInBytes(XFile file) => file.length();
}

/// Resultado de [ProfileImagePicker.pickOrRemove]: una imagen nueva o la
/// petición de quitar la foto actual.
class ProfilePhotoChoice {
  final XFile? file;
  final bool remove;
  const ProfilePhotoChoice._({required this.file, required this.remove});
}

enum _SheetAction { camera, gallery, remove }

class _SourcePickerSheet extends StatelessWidget {
  final bool canRemove;
  final String title;
  final String removeSubtitle;
  const _SourcePickerSheet({
    this.canRemove = false,
    this.title = 'Foto de perfil',
    this.removeSubtitle = 'Volver a mostrar tus iniciales',
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      margin: EdgeInsets.fromLTRB(12, 12, 12, 12 + bottomInset),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color.fromRGBO(0, 0, 0, 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle visual
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.neutral7,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Selecciona el origen de la imagen',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              _SourceOption(
                icon: Icons.photo_camera_rounded,
                title: 'Tomar foto',
                subtitle: 'Usa la cámara del dispositivo',
                onTap: () => Navigator.of(context).pop(_SheetAction.camera),
              ),
              const SizedBox(height: 10),
              _SourceOption(
                icon: Icons.photo_library_rounded,
                title: 'Elegir de la galería',
                subtitle: 'Selecciona una foto existente',
                onTap: () => Navigator.of(context).pop(_SheetAction.gallery),
              ),
              if (canRemove) ...[
                const SizedBox(height: 10),
                _SourceOption(
                  icon: Icons.delete_outline_rounded,
                  title: 'Quitar foto actual',
                  subtitle: removeSubtitle,
                  danger: true,
                  onTap: () => Navigator.of(context).pop(_SheetAction.remove),
                ),
              ],
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  foregroundColor: AppColors.textSecondary,
                ),
                child: const Text(
                  'Cancelar',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceOption extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;

  const _SourceOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.neutral9,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: danger
                    ? AppColors.error.withAlpha(25)
                    : AppColors.primary10,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  color: danger ? AppColors.error : AppColors.primary,
                  size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: danger ? AppColors.error : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: AppColors.neutral5,
            ),
          ],
        ),
      ),
    );
  }
}
