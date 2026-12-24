import 'dart:convert';

import 'package:boccia_coaching_app/core/network/http_logger.dart';
import 'package:boccia_coaching_app/core/services/competition_service.dart';
import 'package:boccia_coaching_app/core/utils/menu_collapse.dart';
import 'package:boccia_coaching_app/data/providers/feature_provider.dart';
import 'package:boccia_coaching_app/data/providers/session_provider.dart';
import 'package:boccia_coaching_app/modules/shared/views/competition_results_screen.dart';
import 'package:boccia_coaching_app/shared/widgets/app_drawer.dart';
import 'package:boccia_coaching_app/shared/widgets/app_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _entry(String id, String event, String branch, int? position, String delegation, List<String> names,
        {bool mine = false, bool registered = false}) =>
    {
      'entryId': id,
      'event': event,
      'branch': branch,
      'position': position,
      'delegation': delegation,
      'mine': mine,
      'members': [
        for (final n in names)
          {
            'userId': mine ? 'u-$n' : null,
            'firstName': n.split(' ').first,
            'lastName': n.split(' ').skip(1).join(' '),
            'registered': registered || mine,
            'mine': mine,
          },
      ],
    };

Map<String, dynamic> _board({bool canEdit = true}) => {
      'competition': {
        'competitionId': 'c1',
        'name': 'Campeonato Nacional de Boccia',
        'level': 'nacional',
        'category': 'BC1,BC2,BC3,BC4',
        'status': 'done',
        'resultsPending': true,
        'athletes': [
          {'athleteId': 'u-Mateo Herrera', 'name': 'Mateo Herrera'},
          {'athleteId': 'x9', 'name': 'Laura Peña'},
        ],
      },
      'canEdit': canEdit,
      'entries': [
        _entry('e1', 'bc2', 'masculina', 1, 'Antioquia', ['Camilo Rojas'], registered: true),
        _entry('e2', 'bc2', 'masculina', 2, 'Córdoba', ['Mateo Herrera'], mine: true),
        _entry('e3', 'bc2', 'masculina', 3, 'Bogotá', ['Andrés Pardo']),
        _entry('e4', 'bc2', 'masculina', null, 'Valle del Cauca', ['María Fernanda Castro de la Hoz']),
        _entry('e5', 'parejas_bc4', 'unica', 1, 'Bogotá', ['Laura Niño', 'Sergio Vela']),
        _entry('e6', 'equipos', 'unica', 3, 'Córdoba', ['Ana Gil', 'Luis Mora', 'Eva Paz'], mine: true),
      ],
    };

http.Response _json(Object data) => http.Response.bytes(
    utf8.encode(jsonEncode({'success': true, 'message': 'ok', 'data': data})), 200,
    headers: {'content-type': 'application/json; charset=utf-8'});

final _sent = <http.Request>[];

void _mockServer({bool canEdit = true}) {
  _sent.clear();
  HttpLogger.client = MockClient((r) async {
    _sent.add(r);
    if (r.url.path.endsWith('/participant-suggestions')) {
      return _json([
        if ((r.url.queryParameters['q'] ?? '').isNotEmpty)
          {'userId': 's1', 'firstName': 'Camila', 'lastName': 'Rojano', 'category': 'BC2', 'delegation': 'Bolívar', 'mine': false},
      ]);
    }
    return _json(_board(canEdit: canEdit));
  });
}

Future<void> _pump(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => SessionProvider()),
      ChangeNotifierProvider(create: (_) => FeatureProvider()),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Inter'),
      builder: (_, c) => MenuCollapseScope(child: c!),
      home: child,
    ),
  ));
  await tester.pumpAndSettle();
}

const _screen = CompetitionResultsScreen(competitionId: 'c1', name: 'Campeonato Nacional de Boccia');

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MenuCollapse.instance.setCollapsed(false);
  });

  test('la tabla separa por evento y rama', () {
    final b = CompetitionBoard.fromJson(_board());
    expect(b.of('bc2', 'masculina').length, 4);
    expect(b.of('bc2', 'femenina'), isEmpty);
    expect(b.entries.last.names, 'Ana Gil · Luis Mora · Eva Paz');
    expect(competitionEventSize('equipos'), 3);
    expect(competitionEventLabel('parejas_bc3'), 'Parejas BC3');
  });

  for (final (name, size) in const [
    ('celular', Size(390, 844)),
    ('celular pequeño', Size(320, 640)),
    ('tablet', Size(820, 1180)),
    ('escritorio', Size(1440, 900)),
    ('escritorio angosto', Size(1100, 800)),
  ]) {
    testWidgets('$name: abre en la categoría del equipo, con sus puestos y sin desbordes', (tester) async {
      _mockServer();
      await _pump(tester, size, _screen);
      expect(find.text('2.º'), findsWidgets);
      expect(find.text('Antioquia'), findsOneWidget);
      expect(find.text('Mi equipo'), findsWidgets);
      // Pasa a parejas: elige la clase que tiene gente.
      await tester.ensureVisible(find.text('Parejas 1'));
      await tester.tap(find.text('Parejas 1'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sergio Vela'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('al escribir sugiere personas registradas y al elegir completa los datos', (tester) async {
    _mockServer();
    await _pump(tester, const Size(390, 844), _screen);
    await tester.tap(find.text('Agregar participante'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Cam');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Camila Rojano'), findsOneWidget);
    expect(find.text('BC2 · Bolívar'), findsOneWidget);
    await tester.tap(find.text('Camila Rojano'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Rojano'), findsOneWidget);
    expect(find.text('Bolívar'), findsOneWidget);
    expect(find.text('En Boccia Coaching'), findsWidgets);
    await tester.enterText(find.byType(TextField).at(3), '5');
    await tester.tap(find.text('Guardar').last);
    await tester.pumpAndSettle();
    final post = _sent.lastWhere((r) => r.method == 'POST');
    final body = jsonDecode(post.body) as Map<String, dynamic>;
    expect(post.url.path, endsWith('/competitions/c1/entries'));
    expect(body['event'], 'bc2');
    expect(body['branch'], 'masculina');
    expect(body['position'], 5);
    expect((body['members'] as List).single, {'userId': 's1', 'firstName': 'Camila', 'lastName': 'Rojano'});
  });

  testWidgets('si se cambia el nombre después de elegir, se envía sin cuenta', (tester) async {
    _mockServer();
    await _pump(tester, const Size(1440, 900), _screen);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'Cam');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Camila Rojano'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    await tester.enterText(fields.at(2), 'Rojas');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar'));
    await tester.pumpAndSettle();
    final body = jsonDecode(_sent.lastWhere((r) => r.method == 'POST').body) as Map<String, dynamic>;
    expect((body['members'] as List).single['userId'], isNull);
  });

  testWidgets('el atleta la ve sin opciones de edición', (tester) async {
    _mockServer(canEdit: false);
    await _pump(tester, const Size(390, 844),
        const CompetitionResultsScreen(competitionId: 'c1', name: 'Nacional', athlete: true));
    expect(find.text('Agregar participante'), findsNothing);
    expect(find.text('Guardar'), findsNothing);
    expect(find.text('Tú'), findsOneWidget);
    expect(find.text('Mis resultados'), findsWidgets);
  });

  group('menú lateral', () {
    Widget page(String title) => AppScaffold(
          drawer: const AppDrawer(activeRoute: AppDrawerRoute.competencias),
          appBar: AppBar(title: Text(title)),
          body: Builder(builder: (c) => Text('ancho ${AppScaffold.availableWidth(c).round()}')),
        );

    testWidgets('se contrae a íconos, libera ancho y se recuerda en otras pantallas', (tester) async {
      _mockServer();
      await _pump(tester, const Size(1440, 900), page('A'));
      expect(find.text('Competencias'), findsOneWidget);
      expect(find.text('ancho 1159'), findsOneWidget);
      await tester.tap(find.byTooltip('Contraer menú'));
      await tester.pumpAndSettle();
      expect(find.text('Competencias'), findsNothing);
      expect(find.byTooltip('Competencias'), findsOneWidget);
      expect(find.text('ancho 1367'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Otra pantalla abre con el menú como quedó.
      await _pump(tester, const Size(1440, 900), page('B'));
      expect(find.byTooltip('Expandir menú'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getBool('side_menu_collapsed'), isTrue);
      await tester.tap(find.byTooltip('Expandir menú'));
      await tester.pumpAndSettle();
      expect(find.text('Competencias'), findsOneWidget);
    });

    testWidgets('en celular sigue siendo un cajón con nombres', (tester) async {
      _mockServer();
      await MenuCollapse.instance.setCollapsed(true);
      await _pump(tester, const Size(390, 844), page('A'));
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Competencias'), findsOneWidget);
      expect(find.byTooltip('Expandir menú'), findsNothing);
    });
  });
}
