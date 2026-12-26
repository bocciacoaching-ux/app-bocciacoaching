import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Preferencia de idioma de la persona.
enum AppLanguage {
  /// Sigue el idioma del teléfono (si es español, inglés o portugués; si no, español).
  auto('', Symbols.language_rounded),
  es('Español', Symbols.translate_rounded),
  en('English', Symbols.translate_rounded),
  pt('Português', Symbols.translate_rounded);

  /// Nombre del idioma en su propio idioma (el de `auto` se traduce con 'lang.auto').
  final String label;
  final IconData icon;
  const AppLanguage(this.label, this.icon);
}

/// Guarda la preferencia de idioma y la aplica (español, inglés o portugués).
///
/// `auto` usa el idioma del dispositivo cuando está soportado. Al cambiarlo se
/// vuelve a dibujar la app con `Get.updateLocale` sin perder la pantalla, y se
/// le avisa al servidor para que las notificaciones lleguen en ese idioma.
class LanguageController extends ChangeNotifier {
  LanguageController._();
  static final LanguageController instance = LanguageController._();

  static const _prefsKey = 'app.language';
  static const supported = ['es', 'en', 'pt'];

  AppLanguage _mode = AppLanguage.auto;
  AppLanguage get mode => _mode;

  /// Idioma efectivo (resuelve `auto` con el del dispositivo).
  String get code {
    if (_mode != AppLanguage.auto) return _mode.name;
    final device = PlatformDispatcher.instance.locale.languageCode.toLowerCase();
    return supported.contains(device) ? device : 'es';
  }

  Locale get locale => Locale(code);

  /// Lee la preferencia guardada. Se llama antes de `runApp`.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      _mode = AppLanguage.values.firstWhere((m) => m.name == saved, orElse: () => AppLanguage.auto);
    } catch (_) {
      _mode = AppLanguage.auto;
    }
  }

  Future<void> setMode(AppLanguage mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    // Vuelve a dibujar la app en el idioma elegido, sin perder la pantalla.
    Get.updateLocale(locale);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {}
    await sendToServer();
  }

  /// Le cuenta al servidor el idioma efectivo, para notificaciones y push.
  /// Falla en silencio: el idioma del aparato no depende del servidor.
  Future<void> sendToServer() async {
    try {
      await HttpLogger.put(
        Uri.parse('${AppConfig.baseUrl}/v1/me/language'),
        headers: const {'Content-Type': 'application/json'},
        showErrorNotices: false,
        body: jsonEncode({'language': code}),
      );
    } catch (_) {}
  }
}
