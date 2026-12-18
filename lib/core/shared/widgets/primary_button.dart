import 'package:flutter/material.dart';

import '../../../shared/widgets/app_button.dart';

/// Botón principal a todo el ancho. Atajo de [AppButton.primary].
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double? width;

  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final b = AppButton.primary(onPressed: onPressed, loading: isLoading, expand: true, child: Text(text));
    return width == null ? b : SizedBox(width: width, child: b);
  }
}
