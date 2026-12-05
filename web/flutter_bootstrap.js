{{flutter_js}}
{{flutter_build_config}}

// Sin service worker: la caché la controla el servidor (ver nginx.conf) y
// main.dart.js lleva un hash en el nombre en cada despliegue.
_flutter.loader.load();
