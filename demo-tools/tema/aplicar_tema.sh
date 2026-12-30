#!/usr/bin/env bash
# Aplica los cambios de color del tema claro/oscuro a los archivos nuevos de main
# (p. ej. después de traer cambios de Oscar). Uso, desde la raíz del repo:
#   demo-tools/tema/aplicar_tema.sh <commit-base>
# donde <commit-base> es el demo-local anterior al rebase (los archivos que
# cambiaron entre ese punto y origin/development son los que se tokenizan).
set -euo pipefail
D="$(cd "$(dirname "$0")" && pwd)"
BASE="${1:?falta el commit base (demo-local antes del rebase)}"
export PATH=/opt/flutter/bin:$PATH
LIST=$(mktemp)
# solo los que siguen existiendo (los borrados en main no se tocan)
git diff --name-only "$BASE"...origin/development -- lib | grep '\.dart$' | while read -r f; do [ -f "$f" ] && echo "$f"; done > "$LIST" || true
echo "archivos de main: $(wc -l < "$LIST")"
python3 "$D/codemod_osc.py" "$LIST"      # blancos/primarios/estados de fondo y colores sueltos
python3 "$D/rename.py" "$D"              # nombres viejos (neutral*, accent*, ...) -> tokens con significado
python3 "$D/btnr.py"                     # botones con radio 12
python3 "$D/../diseno/formas.py" $(cat "$LIST")   # radios, sombras y elevación -> AppRadius/AppShadow/AppElevation
python3 "$D/../diseno/simbolos.py" $(cat "$LIST")   # íconos Icons.x -> Symbols.x_rounded (Material Symbols Rounded)
# colores escritos a mano que entran en un token que ya tenemos -> ese token
mkdir -p build; python3 "$D/unificar_hex.py" "$LIST" | tee build/unificar_hex.log | grep -E "^[A-Z]"; echo "detalle: build/unificar_hex.log"
ERR=$(mktemp)
for i in 1 2 3 4 5 6 7 8; do             # quita 'const' donde ahora hay getters del tema
  dart analyze --format=machine lib 2>&1 | grep '^ERROR' > "$ERR" || true
  n=$(wc -l < "$ERR"); echo "errores: $n"; [ "$n" -eq 0 ] && break
  python3 "$D/deconst2.py" "$ERR" >/dev/null
done
# los 'final' que quedaron con AppColors pasan a getters (si no, no cambian al pasar a oscuro)
python3 "$D/getters.py" | tail -1
dart analyze --format=machine lib 2>&1 | grep '^ERROR' > "$ERR" || true
git checkout -q -- analysis_options.yaml macos windows linux pubspec.lock 2>/dev/null || true
[ -s "$ERR" ] && { echo "Quedan errores por resolver a mano:"; cut -d'|' -f3,4,5,8 "$ERR"; exit 1; } || echo "listo"

# Menús: todos con AppMenu. Avisa si entró un PopupMenuButton nuevo.
sueltos=$(grep -rln "PopupMenuButton" lib --include=*.dart | grep -v -e '^lib/demo/' -e 'app_menu.dart' -e 'app_theme.dart' || true)
if [ -n "$sueltos" ]; then
  echo "AVISO: hay PopupMenuButton fuera de AppMenu (pasarlos a AppMenu):"
  echo "$sueltos"
fi
