# material_symbols_icons (solo Rounded)

Copia recortada de [material_symbols_icons](https://pub.dev/packages/material_symbols_icons)
4.2960.0 con **solo el estilo Rounded**, que es el que usa toda la app.

El paquete original declara también las fuentes Outlined y Sharp. Flutter las
incluye completas en la app aunque no se usen (~19 MB de más en iOS y Android),
porque el recorte de íconos solo achica las fuentes que tienen algún ícono en uso.

- Uso igual que el paquete original:
  `import 'package:material_symbols_icons/symbols.dart';` y `Icon(Symbols.home_rounded)`.
- Para actualizar: bajar la versión nueva del paquete (`dart pub cache add
  material_symbols_icons`), copiar `lib/fonts/MaterialSymbolsRounded.ttf` y correr
  `python3 tool/generar.py <carpeta del paquete>`.
