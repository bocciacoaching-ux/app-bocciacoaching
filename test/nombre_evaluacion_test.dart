import 'package:boccia_coaching_app/core/i18n/app_translations.dart';
import 'package:boccia_coaching_app/core/i18n/i18n_dates.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  setUpAll(() => Get.addTranslations(AppTranslations().keys));

  test('El nombre automático se guarda siempre en español', () {
    Get.locale = const Locale('en');
    final d = DateTime(2026, 12, 23, 9, 5);
    expect(nombreEvaluacion('fuerza', d), 'Control de fuerza · 23 dic 2026 09:05');
    expect(nombreEvaluacion('direccion', d), 'Control de dirección · 23 dic 2026 09:05');
    expect(nombreEvaluacion('saremas', d), 'SAREMAS+ · 23 dic 2026 09:05');
  });

  test('Se muestra en el idioma de la app, venga en el idioma que venga', () {
    Get.locale = const Locale('pt');
    expect(nombreEvaluacionVisible('Strength control · Dec 23, 2026 13:24'), 'Controle de força · 23 dez 2026 13:24');
    expect(nombreEvaluacionVisible('Control de dirección · 23 dic 2026 13:26'), 'Controle de direção · 23 dez 2026 13:26');
    expect(nombreEvaluacionVisible('Fuerza · 23 dic 2026 12:32'), 'Controle de força · 23 dez 2026 12:32');
    Get.locale = const Locale('en');
    expect(nombreEvaluacionVisible('Controle de força · 23 dez 2026 13:24'), 'Strength control · Dec 23, 2026 13:24');
  });

  test('Un nombre escrito a mano no se toca', () {
    Get.locale = const Locale('en');
    expect(nombreEvaluacionVisible('Evaluación de Prueba'), 'Evaluación de Prueba');
    expect(nombreEvaluacionVisible('Selección · semana 3'), 'Selección · semana 3');
    expect(nombreEvaluacionVisible(null), '');
  });
}
