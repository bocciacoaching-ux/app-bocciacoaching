import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Si la persona dejó contraído el menú lateral fijo (escritorio).
///
/// Es una sola preferencia para toda la aplicación: se contrae en una pantalla
/// y sigue así en las demás y la próxima vez que se abre la app.
class MenuCollapse extends ChangeNotifier {
  MenuCollapse._();
  static final MenuCollapse instance = MenuCollapse._();

  static const _prefsKey = 'side_menu_collapsed';

  bool _collapsed = false;
  bool get collapsed => _collapsed;

  /// Lee la preferencia guardada. Se llama antes de `runApp` para que el menú
  /// no cambie de ancho al abrir.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _collapsed = prefs.getBool(_prefsKey) ?? false;
    } catch (_) {
      _collapsed = false;
    }
  }

  Future<void> toggle() => setCollapsed(!_collapsed);

  Future<void> setCollapsed(bool value) async {
    if (value == _collapsed) return;
    _collapsed = value;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, value);
    } catch (_) {
      // Si no se puede guardar, el cambio vale igual para esta sesión.
    }
  }
}

/// Va en la raíz de la app: las pantallas que miden el ancho disponible se
/// vuelven a dibujar cuando el menú se contrae o se expande.
class MenuCollapseScope extends InheritedNotifier<MenuCollapse> {
  MenuCollapseScope({super.key, required super.child}) : super(notifier: MenuCollapse.instance);

  static bool of(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<MenuCollapseScope>();
    return MenuCollapse.instance.collapsed;
  }
}
