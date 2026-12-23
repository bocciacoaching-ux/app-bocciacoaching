import 'package:boccia_coaching_app/shared/brand/brand_art.dart';
import 'package:boccia_coaching_app/shared/brand/brand_logo_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('las piezas del logo caben en su caja 98 × 83', () {
    // getBounds incluye los puntos de control de las curvas, que pueden quedar
    // fuera del dibujo; se mide el contorno real recorriéndolo.
    Rect tight(Path p) {
      Rect? r;
      for (final m in p.computeMetrics()) {
        for (var d = 0.0; d <= m.length; d += 0.25) {
          final pos = m.getTangentForOffset(d)!.position;
          final dot = Rect.fromLTWH(pos.dx, pos.dy, 0, 0);
          r = r == null ? dot : r.expandToInclude(dot);
        }
      }
      return r!;
    }
    final all = tight(BrandLogoPaths.pieceA).expandToInclude(tight(BrandLogoPaths.pieceB));
    expect(all.left, greaterThanOrEqualTo(-1));
    expect(all.top, greaterThanOrEqualTo(-1));
    expect(all.right, lessThanOrEqualTo(99));
    expect(all.bottom, lessThanOrEqualTo(84));
  });

  testWidgets('el fondo de marca se dibuja en encabezado y panel, con y sin crear cuenta', (tester) async {
    for (final layout in BrandArtLayout.values) {
      for (final expanded in [false, true]) {
        BrandIntro.pending = true;
        // Una clave por caso: así cada vuelta crea el fondo de nuevo (initState
        // es el que consume BrandIntro.pending) en vez de reutilizar el anterior.
        await tester.pumpWidget(MaterialApp(
          home: SizedBox(
            width: 390,
            height: 300,
            child: BrandArtBackground(key: ValueKey('$layout-$expanded'), layout: layout, expanded: expanded),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      }
    }
    expect(BrandIntro.pending, isFalse);
  });

  testWidgets('con "reducir movimiento" no se anima', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: MaterialApp(home: BrandArtBackground()),
    ));
    // Sin animación continua: no queda nada pendiente.
    expect(tester.hasRunningAnimations, isFalse);
  });
}
