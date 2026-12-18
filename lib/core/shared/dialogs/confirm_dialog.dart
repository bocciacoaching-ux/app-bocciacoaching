import 'package:flutter/material.dart';
import '../../../shared/widgets/app_button.dart';
import 'package:get/get.dart';

/// Diálogo de confirmación reutilizable.
class ConfirmDialog {
  static Future<bool?> show({
    required String title,
    required String message,
    String confirmText = 'Confirmar',
    String cancelText = 'Cancelar',
    Color? confirmColor,
  }) {
    return Get.dialog<bool>(
      AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text(cancelText),
          ),
          AppButton.primary(
            onPressed: () => Get.back(result: true),
            color: confirmColor,
            child: Text(confirmText),
          ),
        ],
      ),
    );
  }
}
