#!/bin/sh
# Prepara build/web para que los navegadores siempre carguen la última versión.
#   sh tool/web/cache_bust.sh build/web <BUILD_ID>
# - build_id.txt: la app lo consulta para avisar "hay una nueva versión".
# - flutter_service_worker.js: limpia el service worker de versiones anteriores.
# - main.dart.js y flutter_bootstrap.js se renombran con el hash de su contenido,
#   así pueden guardarse en caché un año y cada despliegue usa nombres nuevos.
set -e
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
OUT="$1"
BUILD_ID="$2"
cd "$OUT"

echo "$BUILD_ID" > build_id.txt
cp "$SCRIPT_DIR/flutter_service_worker.js" flutter_service_worker.js

if [ -f main.dart.js ] && grep -q '"mainJsPath":"main.dart.js"' flutter_bootstrap.js; then
  H=$(md5sum main.dart.js | cut -c1-12)
  mv main.dart.js "main.dart.$H.js"
  sed -i "s/\"mainJsPath\":\"main.dart.js\"/\"mainJsPath\":\"main.dart.$H.js\"/" flutter_bootstrap.js
  echo "main.dart.js -> main.dart.$H.js"
else
  echo "AVISO: no se encontró mainJsPath en flutter_bootstrap.js; main.dart.js queda sin hash (el servidor lo revalida)."
fi

B=$(md5sum flutter_bootstrap.js | cut -c1-12)
mv flutter_bootstrap.js "flutter_bootstrap.$B.js"
sed -i "s/flutter_bootstrap\.js/flutter_bootstrap.$B.js/" index.html
echo "flutter_bootstrap.js -> flutter_bootstrap.$B.js (build $BUILD_ID)"
