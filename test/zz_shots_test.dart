import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boccia_coaching_app/core/network/http_logger.dart';
import 'package:boccia_coaching_app/core/services/competition_service.dart';
import 'package:boccia_coaching_app/core/utils/menu_collapse.dart';
import 'package:boccia_coaching_app/data/providers/feature_provider.dart';
import 'package:boccia_coaching_app/data/providers/session_provider.dart';
import 'package:boccia_coaching_app/modules/shared/views/competition_results_screen.dart';
import 'package:boccia_coaching_app/shared/widgets/app_drawer.dart';
import 'package:boccia_coaching_app/shared/widgets/app_scaffold.dart';
import 'package:boccia_coaching_app/core/theme/app_theme.dart';
import 'package:boccia_coaching_app/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _shotKey = GlobalKey();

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
    child: RepaintBoundary(key: _shotKey, child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      builder: (_, c) => MenuCollapseScope(child: c!),
      home: child,
    )),
  ));
  await tester.pumpAndSettle();
}

const _screen = CompetitionResultsScreen(competitionId: 'c1', name: 'Campeonato Nacional de Boccia');

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final b = _shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage();
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('shots').createSync();
    File('shots/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    for (final f in manifest) {
      final l = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        l.addFont(rootBundle.load(Uri.decodeFull(a['asset'] as String)));
      }
      await l.load();
    }
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets('capturas', (tester) async {
    _mockServer();
    await _pump(tester, const Size(390, 844), _screen);
    await _shot(tester, 'm1');
    await tester.tap(find.text('Agregar participante'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Cam');
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, 'm2');
    await _pump(tester, const Size(820, 1000), Container());
    await _pump(tester, const Size(820, 1000), _screen);
    await _shot(tester, 't1');
    await _pump(tester, const Size(1440, 900), Container());
    await _pump(tester, const Size(1440, 900), _screen);
    await tester.enterText(find.byType(TextField).at(1), 'Cam');
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, 'd1');
    await MenuCollapse.instance.setCollapsed(true);
    await _pump(tester, const Size(1440, 900), Container());
    await _pump(tester, const Size(1440, 900), _screen);
    await _shot(tester, 'd2');
    AppColors.isDark = true;
    await _pump(tester, const Size(1440, 900), Container());
    await _pump(tester, const Size(1440, 900), _screen);
    await _shot(tester, 'd3');
    AppColors.isDark = false;
  });
}
