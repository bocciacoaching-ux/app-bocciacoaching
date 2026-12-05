import 'app_update_stub.dart' if (dart.library.js_interop) 'app_update_web.dart' as platform;

/// Avisa en la web cuando se despliega una versión nueva de la app, para que
/// nadie se quede trabajando con la anterior. En Android/iOS no hace nada.
abstract final class AppUpdateService {
  static void start() => platform.startUpdateWatcher();
}
