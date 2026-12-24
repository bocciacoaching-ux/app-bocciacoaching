import 'package:boccia_coaching_app/core/i18n/app_translations.dart';
import 'package:boccia_coaching_app/core/services/ranking_service.dart';
import 'package:boccia_coaching_app/modules/athlete/widgets/my_ranking_card.dart';
import 'package:boccia_coaching_app/modules/shared/widgets/ranking_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

Future<void> _pump(WidgetTester tester, Widget child, {double width = 360}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(GetMaterialApp(
    translations: AppTranslations(),
    locale: const Locale('es'),
    fallbackLocale: const Locale('es'),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ));
  await tester.pump();
}

void main() {
  test('El tablero se lee y encuentra mi fila; la fecha no cambia de día', () {
    final b = RankingBoard.fromJson({
      'scope': 'world',
      'rankingDate': '2026-11-30T00:00:00',
      'source': 'World Boccia',
      'entries': [
        {'entryId': 'a', 'position': 1, 'name': 'Ji-woo Han', 'countryName': 'Corea del Sur', 'points': 68.4, 'movement': 0},
        {'entryId': 'b', 'position': 14, 'name': 'Mariana Ríos', 'points': null, 'movement': 3, 'mine': true},
      ],
    });
    expect(b.date, DateTime(2026, 11, 30));
    expect(b.mine!.position, 14);
    expect(b.rows.first.points, 68.4);
  });

  test('Mi ranking sin categoría o rama no tiene lista', () {
    expect(MyRanking.fromJson({'event': 'bc3', 'missing': ['gender']}).list, isNull);
    expect(MyRanking.fromJson({'event': 'bc3', 'branch': 'femenina'}).list, (event: 'bc3', branch: 'femenina'));
  });

  test('Los puntos no muestran decimales de más', () {
    expect(rankingPoints(212), '212');
    expect(rankingPoints(100), '100');
    expect(rankingPoints(68.4), anyOf('68,4', '68.4'));
    expect(rankingPoints(null), '—');
  });

  testWidgets('La tarjeta del inicio muestra los dos puestos en un teléfono angosto', (tester) async {
    await _pump(
      tester,
      MyRankingSummary(
        onTap: () {},
        data: MyRanking(
          countryName: 'Colombia',
          event: 'bc3',
          branch: 'femenina',
          hasRankings: true,
          world: RankingSpot(position: 14, total: 47, movement: 3, date: DateTime(2026, 11, 30)),
          country: const RankingSpot(position: 2, total: 18, movement: -1),
        ),
      ),
      width: 320,
    );
    expect(find.text('Subiste 3 puestos'), findsOneWidget);
    expect(find.text('Bajaste 1 puesto'), findsOneWidget);
    expect(find.text('BC3 · Femenina · Actualizado el 30 nov 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sin puesto invita a revisar la lista', (tester) async {
    await _pump(tester, MyRankingSummary(onTap: () {}, data: const MyRanking(hasRankings: true, missing: ['country'])));
    expect(find.byType(RankingSpotTile), findsNothing);
    expect(find.textContaining('Completa'), findsOneWidget);
  });

  testWidgets('La fila aguanta nombres largos y la letra grande', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.6)),
          child: const RankingCard(children: [
            RankingRowTile(
                position: 1234, name: 'María Fernanda de los Ángeles Rodríguez Castellanos', subtitle: 'Santiago del Estero',
                points: '1234,56', movement: -12, tag: 'Tu atleta', last: true),
          ]),
        ),
      ),
      width: 320,
    );
    expect(find.text('Baja 12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
