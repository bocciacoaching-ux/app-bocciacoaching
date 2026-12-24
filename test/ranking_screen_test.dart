import 'dart:convert';

import 'package:boccia_coaching_app/core/constants/app_constants.dart';
import 'package:boccia_coaching_app/core/i18n/app_translations.dart';
import 'package:boccia_coaching_app/core/network/http_logger.dart';
import 'package:boccia_coaching_app/core/services/ranking_service.dart';
import 'package:boccia_coaching_app/core/theme/app_theme.dart';
import 'package:boccia_coaching_app/data/providers/feature_provider.dart';
import 'package:boccia_coaching_app/data/providers/notification_provider.dart';
import 'package:boccia_coaching_app/data/providers/session_provider.dart';
import 'package:boccia_coaching_app/data/providers/team_provider.dart';
import 'package:boccia_coaching_app/modules/shared/views/ranking_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pantalla de Ranking con respuestas de la API de ejemplo.
const _names = [
  ['Ji-woo Han', 'Corea del Sur'], ['Eleni Markou', 'Grecia'], ['Sophie Lambert', 'Francia'], ['Luana Prates', 'Brasil'],
  ['Aoi Tanabe', 'Japón'], ['Marta Queirós', 'Portugal'], ['Nok Srisai', 'Tailandia'], ['Zuzana Hrubá', 'Chequia'],
  ['Valentina Cuesta', 'Colombia'], ['Hanna Lindqvist', 'Suecia'], ['Carla Benítez', 'España'], ['Mariana Ríos', 'Colombia'],
];

Map<String, dynamic> _spot(int position, int total, int movement) =>
    {'position': position, 'total': total, 'movement': movement, 'rankingDate': '2026-11-30T00:00:00'};

http.Client _api({bool athlete = true, String? country = 'CO', bool linked = true, int before = 0}) => MockClient((req) async {
      Object? data;
      final path = req.url.path;
      final world = req.url.queryParameters['scope'] != 'country';
      if (path.endsWith('/rankings/me')) {
        data = {
          'countryCode': country,
          'countryName': country == null ? null : 'Colombia',
          if (athlete) ...{'category': 'BC3', 'event': 'bc3', 'branch': 'femenina'},
          'missing': [if (country == null) 'country'],
          'hasRankings': true,
          if (athlete && linked) ...{'world': _spot(before + 12, before + 12, 3), if (country != null) 'country': _spot(2, 3, 0)},
        };
      } else if (path.endsWith('/rankings/my-athletes')) {
        data = [
          {'athleteId': 'a', 'name': 'Mariana Ríos', 'event': 'bc3', 'branch': 'femenina', 'spot': _spot(world ? before + 12 : 2, before + 12, 3)},
        ];
      } else if (path.endsWith('/rankings')) {
        final rows = world ? [for (var i = 0; i < before; i++) ['Rival ${i + 1}', 'Perú'], ..._names] : [_names[8], _names[11], ['Paola Mejía', 'Bogotá']];
        data = {
          'countryName': world ? null : 'Colombia',
          'rankingDate': '2026-11-30T00:00:00',
          'source': 'World Boccia',
          'fromWorld': !world,
          'canClaim': athlete && !linked,
          'entries': [
            for (final (i, r) in rows.indexed)
              {
                'entryId': '$i', 'position': i + 1, 'name': r[0], 'countryName': r[1], 'points': 68.4 - i * 2.5,
                'movement': (i % 3) - 1,
                'mine': athlete && linked && r[0] == 'Mariana Ríos',
                'myAthlete': !athlete && r[0] == 'Mariana Ríos',
              },
          ],
        };
      }
      return http.Response.bytes(utf8.encode(jsonEncode({'success': true, 'message': '', 'data': data})), 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });

Future<void> pumpRanking(WidgetTester tester, Size size, http.Client client, {bool athlete = true}) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  HttpLogger.client = client;
  HttpLogger.enabled = false;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = SessionProvider();
  await tester.runAsync(() => session.saveSession({
        'userId': 'u1', 'dni': '', 'firstName': 'Mariana', 'lastName': 'Ríos', 'email': 'm@x.co', 'status': true, 'category': 'BC3',
        'rolId': athlete ? AppConstants.roleAthleteId : AppConstants.roleCoachId,
      }));
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: session),
      ChangeNotifierProvider(create: (_) => FeatureProvider()),
      ChangeNotifierProvider(create: (_) => NotificationProvider()),
      ChangeNotifierProvider(create: (_) => TeamProvider()),
    ],
    child: GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      translations: AppTranslations(),
      locale: const Locale('es'),
      home: const RankingScreen(),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('El atleta ve la lista y su puesto fijo abajo, y cambia a la de su país', (tester) async {
    await pumpRanking(tester, const Size(390, 844), _api());
    expect(find.text('Ji-woo Han'), findsOneWidget);
    expect(find.text('Ir a mi puesto'), findsOneWidget);
    expect(find.text('Tú'), findsOneWidget);
    await tester.tap(find.text('Ir a mi puesto'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // La lista bajó hasta mi fila: se vuelve a las pestañas.
    await tester.ensureVisible(find.byType(SegmentedButton<RankingScope>));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(SegmentedButton<RankingScope>), matching: find.text('Colombia')));
    await tester.pump();
    expect(find.textContaining('no tiene lista propia'), findsOneWidget);
    expect(find.text('Paola Mejía'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('En pantalla ancha van las dos listas y mis puestos arriba', (tester) async {
    await pumpRanking(tester, const Size(1360, 1000), _api());
    expect(find.text('Tu puesto mundial'), findsOneWidget);
    expect(find.text('Tu puesto en Colombia'), findsOneWidget);
    expect(find.text('Ji-woo Han'), findsOneWidget);
    expect(find.text('Paola Mejía'), findsOneWidget);
    expect(find.text('Ir a mi puesto'), findsNothing);
  });

  testWidgets('Si no aparece, puede avisar cuál es', (tester) async {
    await pumpRanking(tester, const Size(390, 844), _api(linked: false));
    await tester.tap(find.text('Estoy en la lista'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rios mariana');
    await tester.pump();
    expect(find.descendant(of: find.byType(Dialog), matching: find.text('Mariana Ríos')), findsOneWidget);
    expect(find.descendant(of: find.byType(Dialog), matching: find.text('Ji-woo Han')), findsNothing);
  });

  testWidgets('Sin país en el perfil, la pestaña nacional pide completarlo', (tester) async {
    await pumpRanking(tester, const Size(390, 844), _api(country: null, linked: false));
    await tester.tap(find.text('Mi país'));
    await tester.pump();
    expect(find.text('Completar perfil'), findsOneWidget);
  });

  testWidgets('El entrenador ve primero a sus atletas', (tester) async {
    await pumpRanking(tester, const Size(390, 844), _api(athlete: false), athlete: false);
    expect(find.text('Mis atletas'), findsOneWidget);
    expect(find.text('Tu atleta'), findsOneWidget);
    expect(find.text('Estoy en la lista'), findsNothing);
  });

  testWidgets('La lista larga va por páginas y «Ir a mi puesto» abre la mía', (tester) async {
    await pumpRanking(tester, const Size(390, 844), _api(before: 40)); // 52 filas; la mía es la 52
    expect(find.text('Rival 20'), findsOneWidget);
    expect(find.text('Rival 21'), findsNothing);
    expect(find.text('1–20 de 52'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('Siguiente'));
    await tester.pump();
    await tester.tap(find.byTooltip('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('21–40 de 52'), findsOneWidget);
    // Al cambiar de página se vuelve al comienzo de la lista.
    expect(tester.getTopLeft(find.text('Rival 21')).dy, lessThan(300));

    await tester.tap(find.text('Ir a mi puesto'));
    await tester.pumpAndSettle();
    expect(find.text('41–52 de 52'), findsOneWidget);
    expect(find.text('Tú').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('En pantalla ancha también puede ir a su puesto', (tester) async {
    await pumpRanking(tester, const Size(1360, 1000), _api(before: 40));
    await tester.ensureVisible(find.text('Ir a mi puesto'));
    await tester.pump();
    await tester.tap(find.text('Ir a mi puesto'));
    await tester.pumpAndSettle();
    expect(find.text('41–52 de 52'), findsOneWidget);
    expect(find.text('Ir a mi puesto'), findsNothing);
  });

  testWidgets('El entrenador toca a su atleta y la lista abre en su página', (tester) async {
    await pumpRanking(tester, const Size(390, 844), _api(athlete: false, before: 40), athlete: false);
    expect(find.text('Tu atleta'), findsNothing);
    await tester.tap(find.text('Mariana Ríos').first);
    await tester.pumpAndSettle();
    expect(find.text('Tu atleta'), findsOneWidget);
  });
}
