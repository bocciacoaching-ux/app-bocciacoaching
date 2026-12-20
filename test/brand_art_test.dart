import 'package:boccia_coaching_app/shared/brand/brand_art.dart';
import 'package:boccia_coaching_app/shared/brand/brand_logo_paths.dart';
import 'package:boccia_coaching_app/shared/brand/brand_splash.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('las piezas del logo caben en su caja 98 × 83', () {
    final a = BrandLogoPaths.pieceA.getBounds(), b = BrandLogoPaths.pieceB.getBounds();
    final all = a.expandToInclude(b);
    expect(all.left, greaterThanOrEqualTo(-1));
    expect(all.top, greaterThanOrEqualTo(-1));
    expect(all.right, lessThanOrEqualTo(99));
    expect(all.bottom, lessThanOrEqualTo(84));
  });

  testWidgets('el fondo de marca se dibuja en encabezado y panel, con y sin crear cuenta', (tester) async {
    for (final layout in BrandArtLayout.values) {
      for (final expanded in [false, true]) {
        BrandIntro.pending = true;
        await tester.pumpWidget(MaterialApp(
          home: SizedBox(width: 390, height: 300, child: BrandArtBackground(layout: layout, expanded: expanded)),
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

  testWidgets('la pantalla de inicio arma el logo', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: BrandSplash())));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
