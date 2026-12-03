import 'package:boccia_coaching_app/modules/shared/views/body_map_screen.dart';
import 'package:boccia_coaching_app/shared/widgets/body_map_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ángulo Y del Transform más cercano por encima del mapa de [view].
double _angleOf(WidgetTester tester, BodyView view) {
  final map = find.byWidgetPredicate(
      (w) => w is HumanBodyMap && w.view == view);
  final t = tester.widget<Transform>(
      find.ancestor(of: map, matching: find.byType(Transform)).first);
  // rotateY: m[0][0] = cos(angle).
  return t.transform.entry(0, 0);
}

Future<void> _pump(WidgetTester tester, {bool reduceMotion = false}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(disableAnimations: reduceMotion),
        child: w!),
    home: const BodyMapScreen(pickerMode: true),
  ));
  await tester.pump();
}

void main() {
  testWidgets('Al pasar a la espalda el cuerpo gira (dos caras en el medio)',
      (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Espalda').first);
    await tester.pump(); // inicia el giro
    await tester.pump(const Duration(milliseconds: 150));
    // Primera mitad: la cara de frente está rotada (cos < 1) y sigue visible.
    expect(find.byWidgetPredicate((w) => w is HumanBodyMap), findsNWidgets(2));
    expect(_angleOf(tester, BodyView.front), lessThan(0.99));
    await tester.pump(const Duration(milliseconds: 250));
    // Segunda mitad: la espalda entra todavía girada.
    expect(_angleOf(tester, BodyView.back), lessThan(0.99));
    await tester.pumpAndSettle();
    expect(find.byWidgetPredicate((w) => w is HumanBodyMap), findsOneWidget);
    expect(_angleOf(tester, BodyView.back), closeTo(1, 1e-6));
  });

  testWidgets('Con «reducir movimiento» el cambio es inmediato', (tester) async {
    await _pump(tester, reduceMotion: true);
    await tester.tap(find.text('Espalda').first);
    await tester.pump();
    await tester.pump();
    expect(find.byWidgetPredicate((w) => w is HumanBodyMap), findsOneWidget);
    expect(find.byWidgetPredicate(
        (w) => w is HumanBodyMap && w.view == BodyView.back), findsOneWidget);
  });

  testWidgets('Agregar zonas no achica el cuerpo', (tester) async {
    await _pump(tester, reduceMotion: true);
    final before = tester.getSize(find.byType(HumanBodyMap));
    final origin = tester.getTopLeft(find.byType(HumanBodyMap));
    // Tres toques en zonas distintas del frente.
    for (final p in const [Offset(0.5, 0.35), Offset(0.4, 0.62), Offset(0.6, 0.62)]) {
      await tester.tapAt(origin + Offset(before.width * p.dx, before.height * p.dy));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(find.byType(InputChip), findsWidgets);
    expect(tester.getSize(find.byType(HumanBodyMap)), before);
    // Deja vencer el aviso de confirmación del último toque.
    await tester.pump(const Duration(seconds: 5));
  });
}
