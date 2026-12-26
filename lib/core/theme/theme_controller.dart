import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

/// Preferencia de tema de la persona.
enum AppThemeMode {
  /// Sigue el modo claro/oscuro del teléfono o la computadora.
  system('Automático', Symbols.brightness_auto_rounded),
  light('Claro', Symbols.light_mode_rounded),
  dark('Oscuro', Symbols.dark_mode_rounded);

  final String label;
  final IconData icon;
  const AppThemeMode(this.label, this.icon);
}

/// Guarda la preferencia de tema y la aplica.
///
/// Los colores de [AppColors] se leen de [AppColors.isDark]; al cambiar el
/// tema se actualiza ese valor y se vuelve a dibujar toda la app sin perder
/// la pantalla en la que está la persona.
class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  ThemeController._();
  static final ThemeController instance = ThemeController._();

  static const _prefsKey = 'theme_mode';

  AppThemeMode _mode = AppThemeMode.system;
  AppThemeMode get mode => _mode;

  /// Lee la preferencia guardada y deja listo [AppColors.isDark].
  /// Se llama antes de `runApp` para que la primera pantalla ya salga con el
  /// tema correcto.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      _mode = AppThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => AppThemeMode.system);
    } catch (_) {
      _mode = AppThemeMode.system;
    }
    AppColors.isDark = _resolveDark();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Cambia la preferencia, la guarda y redibuja la app.
  Future<void> setMode(AppThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    _apply();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {
      // Si no se puede guardar, el cambio vale igual para esta sesión.
    }
  }

  /// En modo automático, el sistema avisa cuando cambia de claro a oscuro.
  @override
  void didChangePlatformBrightness() {
    if (_mode == AppThemeMode.system) _apply();
  }

  bool _resolveDark() => switch (_mode) {
        AppThemeMode.light => false,
        AppThemeMode.dark => true,
        AppThemeMode.system =>
          WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
      };

  void _apply() {
    final dark = _resolveDark();
    final changed = dark != AppColors.isDark;
    AppColors.isDark = dark;
    notifyListeners();
    // Los widgets leen los colores al dibujarse: se redibuja todo el árbol
    // (sin perder el estado ni la navegación) para que tomen el tema nuevo.
    if (changed) WidgetsBinding.instance.reassembleApplication();
  }
}
