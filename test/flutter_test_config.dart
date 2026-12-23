import 'dart:async';

import 'package:boccia_coaching_app/core/i18n/app_translations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

/// Se ejecuta antes de cada archivo de pruebas (lo detecta `flutter test`):
/// - inicia el binding, que usan los avisos (AppMessenger) y la navegación
///   aunque la prueba no sea de widgets;
/// - carga las traducciones en español, el idioma de los textos esperados.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  Get.addTranslations(AppTranslations().keys);
  Get.locale = const Locale('es');
  await testMain();
}
