import 'package:boccia_coaching_app/core/i18n/app_translations.dart';
import 'package:boccia_coaching_app/data/models/saremas_plan.dart';
import 'package:boccia_coaching_app/modules/coach/views/saremas_templates_screen.dart';
import 'package:boccia_coaching_app/shared/widgets/saremas_component_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';

SaremasPlan _grouped({int each = 6}) => SaremasPlan.fromGroups([
      for (final c in ['Salida', 'Arrimar', 'Romper', 'Empujar A']) SaremasGroup(component: c, count: each),
    ]);

Widget _host(Widget child, Key key) => GetMaterialApp(
      key: key,
      translations: AppTranslations(),
      locale: const Locale('es'),
      home: child,
    );

void main() {
  group('Prueba por componente', () {
    test('6 salidas y 6 de cada uno de los demás', () {
      final p = _grouped();
      expect(p.length, 24);
      expect([for (final i in p.items) i.number], [for (var n = 1; n <= 24; n++) n]);
      expect(p.items[5].component, 'Salida');
      expect(p.items[6].component, 'Arrimar');
      expect(p.isGrouped, isTrue);
      expect(p.runs.map((g) => g.count), everyElement(6));
      // La posición de la cancha cambia junto con el componente.
      expect(p.positionThrowsLabel(1), '7–12');
    });

    test('la estándar mezcla componentes: no se edita agrupada, pero se puede juntar', () {
      final p = SaremasPlan.standard();
      expect(p.isGrouped, isFalse);
      final m = p.merged;
      expect(m.fold<int>(0, (a, g) => a + g.count), 28);
      expect(SaremasPlan.fromGroups(m).isGrouped, isTrue);
    });

    test('el mismo componente en las dos diagonales son dos grupos', () {
      final p = SaremasPlan.fromGroups(const [
        SaremasGroup(component: 'Salida', count: 6),
        SaremasGroup(component: 'Salida', diagonal: 'Azul', count: 6),
      ]);
      expect(p.isGrouped, isTrue);
      expect(p.componentProgress(7), (1, 6));
    });

    test('avance del componente', () {
      expect(_grouped().componentProgress(8), (2, 6));
      expect(_grouped().runOf(8), 2);
      expect(SaremasPlan.standard().componentProgress(9), (2, 5));
      expect(SaremasPlan.standard().componentProgress(99), (0, 0));
    });

    test('los 14 componentes con 6 lanzamientos caben', () {
      expect(kSaremasComponents.length * 6, lessThanOrEqualTo(SaremasPlan.maxThrows));
    });
  });

  group('Editor', () {
    for (final size in const [Size(320, 2600), Size(834, 1100), Size(1440, 1000)]) {
      testWidgets('el número se repite en todos (${size.width.toInt()} px)', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(_host(
            SaremasTemplateEditorScreen(template: SaremasTemplate(name: 'P', plan: _grouped())), ValueKey(size)));
        await tester.pump();
        expect(find.text('4 componentes × 6 = 24 lanzamientos'), findsOneWidget);
        expect(find.text('×6'), findsNWidgets(4));
        expect(find.text('Lanzamientos 7 a 12'), findsOneWidget);

        await tester.tap(find.byIcon(Symbols.remove_rounded));
        await tester.pump();
        expect(find.text('4 componentes × 5 = 20 lanzamientos'), findsOneWidget);
        expect(find.text('×5'), findsNWidgets(4));

        // Cada uno con su número.
        await tester.tap(find.byType(Switch));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byIcon(Symbols.remove_rounded), findsNWidgets(4));
        await tester.tap(find.byIcon(Symbols.remove_rounded).first);
        await tester.pump();
        expect(find.text('4 componentes · 19 lanzamientos'), findsOneWidget);

        // Al volver a igualar se usa el del primer componente.
        await tester.tap(find.byType(Switch));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('4 componentes × 4 = 16 lanzamientos'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('un componente nuevo entra con el mismo número', (tester) async {
      tester.view.physicalSize = const Size(834, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(
          const SaremasTemplateEditorScreen(template: SaremasTemplate(name: '', plan: SaremasPlan(items: []))),
          const ValueKey('nueva')));
      await tester.pump();
      for (final c in ['Salida', 'Arrimar']) {
        await tester.tap(find.text('Agregar componente'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, c).last);
        await tester.pumpAndSettle();
      }
      expect(find.text('2 componentes × 6 = 12 lanzamientos'), findsOneWidget);
    });

    testWidgets('la estándar duplicada se sigue editando lanzamiento por lanzamiento', (tester) async {
      tester.view.physicalSize = const Size(834, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(
          SaremasTemplateEditorScreen(template: SaremasTemplate(name: 'Copia', plan: SaremasPlan.standard())),
          const ValueKey('mezclada')));
      await tester.pump();
      expect(find.text('Orden de evaluación'), findsOneWidget);
      expect(find.byType(Switch), findsNothing);
      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Agrupar por componente'));
      await tester.pumpAndSettle();
      expect(find.textContaining('· 28 lanzamientos'), findsOneWidget);
    });
  });

  testWidgets('la tarjeta del componente cabe con nombres largos', (tester) async {
    for (final w in [288.0, 720.0]) {
      await tester.pumpWidget(_host(
          Scaffold(
            body: Center(
              child: SizedBox(
                width: w,
                child: const SaremasComponentCard(component: 'Componente propio con nombre largo', number: 2, total: 40),
              ),
            ),
          ),
          ValueKey(w)));
      await tester.pump();
      expect(find.text('Lanzamiento 2 de 40'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
