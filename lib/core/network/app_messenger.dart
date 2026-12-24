import 'package:get/get.dart';
import 'package:flutter/material.dart';

import '../../shared/widgets/app_notice.dart';

/// Avisos globales (snackbars) que se pueden mostrar sin `BuildContext`,
/// por ejemplo desde la capa HTTP. Su [key] se asigna a
/// `GetMaterialApp.scaffoldMessengerKey`.
abstract final class AppMessenger {
  static final GlobalKey<ScaffoldMessengerState> key =
      GlobalKey<ScaffoldMessengerState>();

  static String get forbiddenMessage => 'am.sinPermisos'.tr;
  static String get tooManyRequestsMessage => 'wellness.esperaMinutoEIntentalo'.tr;

  static String? _lastMessage;
  static DateTime? _lastShownAt;

  /// Evita repetir el mismo aviso si llegan varias respuestas seguidas
  /// (p. ej. una pantalla que dispara 5 peticiones y todas dan 403).
  static const Duration _dedupeWindow = Duration(seconds: 3);

  static void showForbidden([String? message]) =>
      show(message ?? forbiddenMessage, isError: true);

  static void showTooManyRequests() =>
      show(tooManyRequestsMessage, isError: false);

  /// Mensaje de sesion vencida (guards, arranque y refresh rechazado).
  static String get sessionExpiredMessage => 'wellness.tuSesionExpiroInicia'.tr;

  /// Muestra el aviso despues del frame actual. Sirve cuando se llama
  /// durante una navegacion (guards) o al arrancar, cuando el
  /// ScaffoldMessenger todavia no existe: reintenta unos frames.
  static void showAfterFrame(String message,
      {bool isError = false, int attempts = 10}) {
    final WidgetsBinding binding;
    try {
      binding = WidgetsBinding.instance;
    } catch (_) {
      return; // Sin binding (pruebas unitarias): no hay donde mostrarlo.
    }
    binding.addPostFrameCallback((_) {
      if (key.currentState == null && attempts > 0) {
        showAfterFrame(message, isError: isError, attempts: attempts - 1);
        binding.scheduleFrame();
        return;
      }
      show(message, isError: isError);
    });
  }

  static void show(String message, {bool isError = false}) {
    final now = DateTime.now();
    if (_lastMessage == message &&
        _lastShownAt != null &&
        now.difference(_lastShownAt!) < _dedupeWindow) {
      return;
    }
    final messenger = key.currentState;
    if (messenger == null) return;
    _lastMessage = message;
    _lastShownAt = now;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        AppNotice.snackBar(message, type: isError ? NoticeType.error : NoticeType.warning),
      );
  }
}
