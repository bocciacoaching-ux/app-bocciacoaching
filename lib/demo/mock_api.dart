// MODO DEMO — API simulada en memoria. No se versiona.
import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../core/constants/app_constants.dart';
import '../data/models/microcycle_type_dto.dart';

part 'demo_fixtures.dart';
part 'demo_planning.dart';
part 'demo_training.dart';
part 'demo_notifications.dart';
part 'demo_oscar_new.dart';
part 'demo_ej_banco.dart';
part 'demo_ej_comunidad.dart';
part 'demo_ej_logrosboccias.dart';
part 'demo_ej_vivodispo.dart';
part 'demo_ej_compartir.dart';
part 'demo_equipo.dart';
part 'demo_competencias.dart';
part 'demo_entidad.dart';

class DemoUser {
  final String id, email, password, firstName, lastName, rolId, role;
  const DemoUser(this.id, this.email, this.password, this.firstName,
      this.lastName, this.rolId, this.role);

  bool get isNew => id.endsWith('a1') || id.endsWith('a2');

  Map<String, dynamic> toJson() => {
        'userId': id,
        'dni': role == 'Athlete' ? '10203040' : '43876521',
        'firstName': firstName,
        'lastName': lastName,
        'email': email,
        // Los usuarios nuevos (id terminado en a1/a2) tienen el perfil vacío.
        'address': isNew ? null : 'Medellín, Antioquia',
        'country': isNew ? null : 'Colombia',
        'image': null,
        'category': role == 'Athlete' && !isNew ? 'BC1' : null,
        'seniority': null,
        'status': true,
        'rolId': rolId,
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      };
}

const demoCoach = DemoUser('11111111-1111-1111-1111-000000000001',
    'coach@demo.com', 'demo1234', 'Carla', 'Entrenadora',
    AppConstants.roleCoachId, 'Coach');
const demoAthlete = DemoUser('11111111-1111-1111-1111-000000000002',
    'atleta@demo.com', 'demo1234', 'Andrés', 'Atleta',
    AppConstants.roleAthleteId, 'Athlete');
// Usuarios nuevos, sin datos, para probar el primer ingreso y el onboarding.
const demoCoachNew = DemoUser('11111111-1111-1111-1111-0000000000a1',
    'coach.nuevo@demo.com', 'demo1234', 'Diego', 'Nuevo',
    AppConstants.roleCoachId, 'Coach');
const demoAthleteNew = DemoUser('11111111-1111-1111-1111-0000000000a2',
    'atleta.nuevo@demo.com', 'demo1234', 'Sofía', 'Nueva',
    AppConstants.roleAthleteId, 'Athlete');
// Institución deportiva (liga) y profesional del equipo biomédico.
const demoEntity = DemoUser('11111111-1111-1111-1111-0000000000e1',
    'entidad@demo.com', 'demo1234', 'Laura', 'Restrepo',
    AppConstants.roleEntityId, 'Entity');
const demoBiomed = DemoUser('11111111-1111-1111-1111-0000000000b1',
    'biomedico@demo.com', 'demo1234', 'Paula', 'Mejía',
    AppConstants.roleBiomedicalId, 'Biomedical');
const demoUsers = [demoCoach, demoAthlete, demoCoachNew, demoAthleteNew, demoEntity, demoBiomed];

typedef _Handler = Object? Function(http.BaseRequest req, Map<String, dynamic>? body, RegExpMatch m);

class MockApiClient extends http.BaseClient {
  DemoUser? _current;
  late final _DemoStore _store = _DemoStore(this);

  String _b64(Object o) =>
      base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');

  Map<String, dynamic> _tokens(DemoUser u) {
    final exp = DateTime.now().add(const Duration(days: 30));
    final access = '${_b64({'alg': 'none', 'typ': 'JWT'})}.${_b64({
          'sub': u.id,
          'email': u.email,
          'role': u.role,
          'exp': exp.millisecondsSinceEpoch ~/ 1000,
        })}.demo';
    return {
      'accessToken': access,
      'refreshToken': 'demo-refresh-${u.id}',
      'accessTokenExpiresAt': exp.toIso8601String(),
      'refreshTokenExpiresAt': exp.toIso8601String(),
      'tokenType': 'Bearer',
    };
  }

  DemoUser? _userFromAuth(http.BaseRequest req) {
    final h = req.headers['Authorization'] ?? req.headers['authorization'];
    if (h == null) return _current;
    try {
      final payload = h.split(' ').last.split('.')[1];
      final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(payload))));
      return demoUsers.firstWhere((u) => u.id == claims['sub']);
    } catch (_) {
      return _current;
    }
  }

  late final Map<String, _Handler> _routes = {
    'POST /v1/auth/login': (req, body, m) {
      final u = demoUsers.where((u) =>
          u.email == (body?['email'] as String?)?.toLowerCase().trim() &&
          u.password == body?['password']);
      if (u.isEmpty) return _Status(401, {'success': false, 'message': 'Usuarios demo: coach@demo.com, atleta@demo.com, coach.nuevo@demo.com, atleta.nuevo@demo.com, entidad@demo.com o biomedico@demo.com; contraseña demo1234'});
      _current = u.first;
      return {...u.first.toJson(), 'tokens': _tokens(u.first)};
    },
    'POST /v1/auth/refresh': (req, body, m) {
      final id = (body?['refreshToken'] as String? ?? '').replaceFirst('demo-refresh-', '');
      final u = demoUsers.where((u) => u.id == id);
      if (u.isEmpty) return _Status(401, {'success': false});
      _current = u.first;
      return _tokens(u.first);
    },
    // Funcionalidades por plan: en la demo, plan completo con todo habilitado.
    'GET /v1/features/me': (req, body, m) {
      const plan = {
        'subscriptionTypeId': 'demo-plan-pro',
        'name': 'Pro (demo)',
        'monthlyPrice': 0,
        'annualPrice': 0,
        'isDefault': false,
      };
      final isAthlete = _current?.role == 'Athlete';
      // Nombre y descripción como los manda el backend (en la demo, de ejemplo).
      const coach = {
        'coach.teams': ('Equipos', 'Crea y administra tus equipos.'),
        'coach.athletes': ('Atletas', 'Registra atletas e invítalos a la app.'),
        'coach.evaluations.strength': ('Evaluación de fuerza', 'Control de fuerza en distancias corta, media y larga.'),
        'coach.evaluations.direction': ('Evaluación de dirección', 'Precisión lateral y desvío del lanzamiento.'),
        'coach.evaluations.saremas': ('Evaluación SAREMAS+', 'Técnica del lanzamiento en cuatro diagonales.'),
        'coach.statistics': ('Estadísticas', 'Resultados del equipo y de cada atleta, con informe en PDF.'),
        'coach.body_map': ('Mapa corporal', 'Zonas de dolor que reportan tus atletas.'),
        'coach.wellness.team': ('Bienestar del equipo', 'Cuestionario diario, alertas e historial de 14 días.'),
        'coach.planning.macrocycles': ('Macrociclos', 'Planificación de la temporada por etapas y mesociclos.'),
        'coach.planning.macrocycles.export': ('Exportar macrociclos', 'Descarga la planificación en Excel.'),
        'coach.planning.training': ('Entrenamiento', 'Sesiones y planificador semanal.'),
        'coach.planning.training.rules': ('Reglas de entrenamiento', 'Metas y mínimos por bloque de ejercicios.'),
        'coach.planning.agenda': ('Agenda', 'Calendario de sesiones y eventos del equipo.'),
        'coach.planning.theory': ('Entrenamiento teórico', 'Contenidos teóricos para tus atletas.'),
        'coach.evaluations.saremas.design': ('Diseño de pruebas SAREMAS+', 'Arma tus propias pruebas SAREMAS+.'),
      };
      const athlete = {
        'athlete.calendar': ('Mi calendario', 'Tus sesiones y competencias.'),
        'athlete.statistics': ('Mis estadísticas', 'Tus resultados y tu evolución.'),
        'athlete.wellness.history': ('Historial de bienestar', 'Tus cuestionarios y cómo vas en el tiempo.'),
        'athlete.body_map': ('Mapa corporal', 'Reporta zonas de dolor a tu entrenador.'),
        'athlete.achievements': ('Mis logros', 'Medallas, racha y nivel.'),
      };
      return {
        'plan': plan,
        'planEndDate': DateTime.now().add(const Duration(days: 365)).toUtc().toIso8601String(),
        'planIsTrial': false,
        'features': [
          for (final e in (isAthlete ? athlete : coach).entries)
            {
              'key': e.key,
              'role': isAthlete ? 'Athlete' : 'Coach',
              'group': e.key.split('.')[1],
              'name': e.value.$1,
              'description': e.value.$2,
              'isCore': false,
              'enabled': true,
              'availableIn': [plan],
            },
        ],
      };
    },
    'POST /v1/tickets': (req, body, m) => {'ticketId': 'demo-ticket'},
    // Nombres de planificación personalizados: en la demo, los originales.
    'GET /v1/planning-names': (req, body, m) =>
        {'microcycles': <Object>[], 'mesocycles': <Object>[]},
    'POST /v1/auth/logout': (req, body, m) => {},
    'POST /v1/auth/logout-all': (req, body, m) => {},
    'POST /v1/auth/change-password': (req, body, m) {
      final u = _current ?? demoCoach;
      if (body?['currentPassword'] != u.password) {
        return _Status(400, {'success': false, 'message': 'La contraseña actual es incorrecta (demo: demo1234).'});
      }
      return _tokens(u);
    },
    'POST /v1/auth/password-reset/(request|verify|confirm)': (req, body, m) =>
        {'resetToken': 'demo-reset'},
    ..._store.routes(),
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // Consultas largas (p. ej. el chat del macrociclo con ?wait=): esperar un
    // rato en vez de responder al instante para no consultar en bucle.
    final wait = int.tryParse(request.url.queryParameters['wait'] ?? '') ?? 0;
    if (wait > 0) await Future<void>.delayed(Duration(seconds: wait.clamp(1, 5)));
    final bytes = await request.finalize().toBytes();
    Map<String, dynamic>? body;
    try {
      final d = jsonDecode(utf8.decode(bytes));
      if (d is Map<String, dynamic>) body = d;
    } catch (_) {}
    var path = request.url.path;
    final i = path.indexOf('/api');
    if (i >= 0) path = path.substring(i + 4);
    final key = '${request.method} $path';
    _current = _userFromAuth(request) ?? _current;

    Object? result;
    var matched = false;
    for (final e in _routes.entries) {
      final sp = e.key.indexOf(' ');
      if (e.key.substring(0, sp) != request.method) continue;
      final m = RegExp('^${e.key.substring(sp + 1)}\$', caseSensitive: false).firstMatch(path);
      if (m != null) {
        result = e.value(request, body, m);
        matched = true;
        break;
      }
    }
    if (!matched) {
      // ignore: avoid_print
      print('[DEMO] sin simular: $key ${request.url.query}');
      result = request.method == 'GET' ? <dynamic>[] : <String, dynamic>{};
    }
    var status = 200;
    if (result is _Status) {
      status = result.code;
      return _resp(status, result.body, request);
    }
    return _resp(status, {'success': true, 'message': 'OK', 'data': result}, request);
  }

  http.StreamedResponse _resp(int status, Object body, http.BaseRequest req) {
    final b = utf8.encode(jsonEncode(body));
    return http.StreamedResponse(Stream.value(b), status,
        request: req,
        headers: {'content-type': 'application/json; charset=utf-8'},
        contentLength: b.length);
  }
}

class _Status {
  final int code;
  final Object body;
  _Status(this.code, this.body);
}
