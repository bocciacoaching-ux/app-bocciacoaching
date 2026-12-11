import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../shared/widgets/app_button.dart';

/// Diálogo de error reutilizable.
class ErrorDialog {
  static Future<void> show({
    required String message,
    String title = 'Error',
    String buttonText = 'Aceptar',
  }) {
    return Get.dialog(
      AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          AppButton.primary(onPressed: () => Get.back(), expand: true, child: Text(buttonText)),
        ],
      ),
    );
  }
}
