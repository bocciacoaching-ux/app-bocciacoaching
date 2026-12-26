import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';

import 'app_notice.dart';
import 'app_modal.dart';
import '../../core/theme/app_dimens.dart';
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
    String? title,
    String? removeSubtitle,
    bool frontCamera = true,
  }) async {
    final action = await showAppModal<_SheetAction>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: false,
      builder: (ctx) => _SourcePickerSheet(
        canRemove: canRemove,
        title: title ?? 'profileImagePicker.fotoPerfil'.tr,
        removeSubtitle: removeSubtitle ?? 'profileImagePicker.volverIniciales'.tr,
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
          AppNotice.snackBar('profileImagePicker.noPudoAccederImagen'.trParams({'a': '$e'}), type: NoticeType.error),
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
    required this.title,
    required this.removeSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Container(
      margin: EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12 + bottomInset),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadow.lg,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s20, AppSpace.s12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpace.s16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.bodyLg,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpace.s4),
              Text(
                'profileImagePicker.seleccionaOrigenImagen'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.label,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: AppSpace.s20),
              _SourceOption(
                icon: Symbols.photo_camera_rounded,
                title: 'profileImagePicker.tomarFoto'.tr,
                subtitle: 'profileImagePicker.usaCamaraDispositivo'.tr,
                onTap: () => Navigator.of(context).pop(_SheetAction.camera),
              ),
              const SizedBox(height: AppSpace.s8),
              _SourceOption(
                icon: Symbols.photo_library_rounded,
                title: 'profileImagePicker.elegirGaleria'.tr,
                subtitle: 'profileImagePicker.seleccionaFotoExistente'.tr,
                onTap: () => Navigator.of(context).pop(_SheetAction.gallery),
              ),
              if (canRemove) ...[
                const SizedBox(height: AppSpace.s8),
                _SourceOption(
                  icon: Symbols.delete_outline_rounded,
                  title: 'profileImagePicker.quitarFotoActual'.tr,
                  subtitle: removeSubtitle,
                  danger: true,
                  onTap: () => Navigator.of(context).pop(_SheetAction.remove),
                ),
              ],
              const SizedBox(height: AppSpace.s8),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                  foregroundColor: AppColors.textSecondary,
                ),
                child: Text(
                  'comun.cancelar'.tr,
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
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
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
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon,
                  color: danger ? AppColors.error : AppColors.primary,
                  size: 22),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: AppType.body,
                      fontWeight: FontWeight.bold,
                      color: danger ? AppColors.error : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Symbols.arrow_forward_ios_rounded,
              size: 14,
              color: AppColors.iconMuted,
            ),
          ],
        ),
      ),
    );
  }
}
