import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import '../theme/app_colors.dart';
import '../theme/app_dimens.dart';

/// Identificador del despliegue (lo pone el Dockerfile con --dart-define).
/// Vacío en desarrollo: ahí no se vigila nada.
const _buildId = String.fromEnvironment('BUILD_ID');

Timer? _timer;
bool _shown = false;

/// Cada 5 minutos, y cada vez que la pestaña vuelve a estar visible, compara
/// su versión con `build_id.txt` del servidor; si cambió, ofrece actualizar.
void startUpdateWatcher() {
  if (_buildId.isEmpty || _timer != null) return;
  _timer = Timer.periodic(const Duration(minutes: 5), (_) => _check());
  web.document.addEventListener(
    'visibilitychange',
    ((web.Event _) {
      if (web.document.visibilityState == 'visible') _check();
    }).toJS,
  );
  Future.delayed(const Duration(seconds: 20), _check);
}

Future<void> _check() async {
  if (_shown) return;
  try {
    final uri = Uri.base
        .resolve('build_id.txt')
        .replace(queryParameters: {'t': '${DateTime.now().millisecondsSinceEpoch}'});
    final res = await http.get(uri);
    if (res.statusCode != 200) return;
    final remote = res.body.trim();
    if (remote.isEmpty || remote == _buildId) return;
    _shown = true;
    _showBanner();
  } catch (_) {
    // Sin conexión: se intenta en la próxima revisión.
  }
}

void _showBanner() {
  Get.showSnackbar(
    GetSnackBar(
      titleText: Text(
        'appUpdateWeb.hayNuevaVersionBoccia'.tr,
        style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w800, fontSize: AppType.body),
      ),
      messageText: Text(
        'appUpdateWeb.actualizaParaVerUltimos'.tr,
        style: TextStyle(color: AppColors.onColor.withAlpha(0xE6), fontSize: AppType.bodySm),
      ),
      icon: const Icon(Symbols.system_update_alt_rounded, color: AppColors.white),
      backgroundColor: AppColors.headerGradientTop,
      snackPosition: SnackPosition.TOP,
      margin: const EdgeInsets.all(AppSpace.s12),
      borderRadius: 14,
      maxWidth: 640,
      isDismissible: true,
      duration: null,
      mainButton: TextButton(
        onPressed: () => web.window.location.reload(),
        child: const Text('ACTUALIZAR', style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w900)),
      ),
    ),
  );
}
