// MODO DEMO — datos de ejemplo (Banco). No se versiona.
//
// Banco de ejercicios en memoria: algunos del Modelo COA, varios de la
// entrenadora demo (coach@demo.com) y otros de la comunidad. Los usuarios
// nuevos solo ven los cuatro bloques del Modelo COA y lo que ellos creen.
part of 'mock_api.dart';

/// Ejercicios del banco (con 'authorId' y 'seed' internos, que no se envían).
final _ejBank = <Map<String, dynamic>>[];

/// Bloques propios (con 'ownerId' interno).
final _ejBlocks = <Map<String, dynamic>>[];
var _ejSeeded = false;
var _ejSeq = 0;

const _ejStdBlocks = <String, String>{
  'propulsion': 'Propulsión',
  'saremas': 'SAREMAS+',
  '2x1': '2x1',
  'escenarios': 'Escenarios de juego',
};

const _ejCoaAuthor = 'Modelo COA';

extension _DemoEjBanco on _DemoStore {
  Map<String, _Handler> ejBancoRoutes() => {
        'GET /v1/exercise-bank': (req, body, m) {
          _ejSeed();
          return [for (final e in _ejBank) if (_ejVisible(e)) _ejOut(e)];
        },
        'GET /v1/exercise-bank/blocks': (req, body, m) {
          _ejSeed();
          return _ejBlockList();
        },
        'POST /v1/exercise-bank/blocks': (req, body, m) {
          _ejSeed();
          final name = (body?['name'] ?? '').toString().trim();
          if (name.isEmpty) return _ejError('Escribe el nombre del bloque.');
          final id = _newId('b10cb10c');
          final b = {'id': id, 'key': 'blk-${id.substring(id.length - 8)}', 'name': name, 'ownerId': _me};
          _ejBlocks.add(b);
          return _ejBlockOut(b);
        },
        'PUT /v1/exercise-bank/blocks/([^/]+)': (req, body, m) {
          _ejSeed();
          final b = _ejMyBlock(m.group(1)!);
          if (b == null) return _ejError('No se encontró el bloque.', 404);
          final name = (body?['name'] ?? '').toString().trim();
          if (name.isNotEmpty) b['name'] = name;
          for (final e in _ejBank) {
            if (e['componentKey'] == b['key']) e['componentName'] = b['name'];
          }
          return _ejBlockOut(b);
        },
        'DELETE /v1/exercise-bank/blocks/([^/]+)': (req, body, m) {
          _ejSeed();
          final b = _ejMyBlock(m.group(1)!);
          if (b == null) return _ejError('No se encontró el bloque.', 404);
          if (_ejBank.any((e) => e['componentKey'] == b['key'])) {
            return _ejError('El bloque tiene ejercicios: muévelos a otro bloque antes de borrarlo.');
          }
          _ejBlocks.remove(b);
          return true;
        },
        'POST /v1/exercise-bank/play-draft': (req, body, m) => {'playJson': jsonEncode(_ejDraftPlay(body))},
        'POST /v1/exercise-bank': (req, body, m) {
          _ejSeed();
          if (body == null || (body['name'] ?? '').toString().trim().isEmpty) {
            return _ejError('Escribe el nombre del ejercicio.');
          }
          final e = <String, dynamic>{
            'id': _newId('e8e8e8e8'),
            'authorId': _me,
            'author': nameOf(_me),
            'isBase': false,
            'seed': false,
          };
          _ejApply(e, body);
          _ejBank.insert(0, e);
          return _ejOut(e);
        },
        'PUT /v1/exercise-bank/([^/]+)/block': (req, body, m) {
          _ejSeed();
          final e = _ejMine(m.group(1)!);
          if (e == null) return _ejError('Solo puedes mover tus ejercicios.', 404);
          final key = (body?['componentKey'] ?? '').toString();
          final name = _ejBlockName(key);
          if (name == null) return _ejError('No se encontró el bloque.', 404);
          e['componentKey'] = key;
          e['componentName'] = name;
          return _ejOut(e);
        },
        'PUT /v1/exercise-bank/([^/]+)': (req, body, m) {
          _ejSeed();
          final e = _ejMine(m.group(1)!);
          if (e == null) return _ejError('Solo puedes editar tus ejercicios.', 404);
          _ejApply(e, body ?? const {});
          return _ejOut(e);
        },
        'GET /v1/exercise-bank/([^/]+)': (req, body, m) {
          _ejSeed();
          final e = _ejBank.where((x) => x['id'] == m.group(1) && _ejVisible(x)).firstOrNull;
          return e == null ? _ejError('No se encontró el ejercicio.', 404) : _ejOut(e);
        },
        'DELETE /v1/exercise-bank/([^/]+)': (req, body, m) {
          _ejSeed();
          final e = _ejMine(m.group(1)!);
          if (e == null) return _ejError('Solo puedes borrar tus ejercicios.', 404);
          _ejBank.remove(e);
          return true;
        },
      };

  // ── Helpers ─────────────────────────────────────────────────────────

  _Status _ejError(String message, [int code = 400]) => _Status(code, {'success': false, 'message': message});

  /// Equipos del usuario actual (como entrenador o como miembro).
  Set<String> get _ejMyTeams => {
        for (final t in teams)
          if (t['coachId'] == _me || (members[t['teamId']] ?? const []).contains(_me)) t['teamId'] as String,
      };

  bool _ejVisible(Map<String, dynamic> e) {
    if (e['authorId'] == _me) return true;
    // Los ejemplos sembrados solo los ve la entrenadora demo con datos.
    if (e['seed'] == true) return _me == demoCoach.id;
    if (e['visibility'] == 'publico') return true;
    return e['visibility'] == 'equipo' && _ejMyTeams.contains(e['teamId']);
  }

  Map<String, dynamic>? _ejMine(String id) =>
      _ejBank.where((e) => e['id'] == id && e['authorId'] == _me && e['isBase'] != true).firstOrNull;

  Map<String, dynamic>? _ejMyBlock(String id) =>
      _ejBlocks.where((b) => b['id'] == id && b['ownerId'] == _me).firstOrNull;

  String? _ejBlockName(String key) =>
      _ejStdBlocks[key] ?? _ejBlocks.where((b) => b['key'] == key && b['ownerId'] == _me).firstOrNull?['name'] as String?;

  Map<String, dynamic> _ejBlockOut(Map<String, dynamic> b) => {
        'id': b['id'],
        'key': b['key'],
        'name': b['name'],
        'isCustom': true,
        'exercises': _ejBank.where((e) => e['componentKey'] == b['key'] && e['authorId'] == _me).length,
      };

  List<Map<String, dynamic>> _ejBlockList() => [
        for (final s in _ejStdBlocks.entries) {'id': null, 'key': s.key, 'name': s.value, 'isCustom': false, 'exercises': 0},
        for (final b in _ejBlocks)
          if (b['ownerId'] == _me) _ejBlockOut(b),
      ];

  Map<String, dynamic> _ejOut(Map<String, dynamic> e) {
    final out = Map<String, dynamic>.of(e)
      ..remove('authorId')
      ..remove('seed');
    out['isMine'] = e['authorId'] == _me && e['isBase'] != true;
    final team = e['teamId'];
    out['teamName'] = team == null ? null : teams.where((t) => t['teamId'] == team).firstOrNull?['nameTeam'];
    return out;
  }

  /// Copia al ejercicio los campos de `toSaveJson()`.
  void _ejApply(Map<String, dynamic> e, Map<String, dynamic> b) {
    const fields = [
      'name', 'objective', 'description', 'method', 'modalities', 'categories', 'level', 'defaultThrows',
      'throwsPerSet', 'goalMode', 'minHitsPerSet', 'targetHits', 'modality', 'box', 'distance', 'meters',
      'jackX', 'jackY', 'visibility', 'teamId', 'playJson',
    ];
    for (final f in fields) {
      if (b.containsKey(f)) e[f] = b[f];
    }
    if (e['visibility'] != 'equipo') e['teamId'] = null;
    final key = (b['componentKey'] ?? e['componentKey'] ?? 'propulsion').toString();
    final blockName = _ejBlockName(key);
    e['componentKey'] = blockName == null ? 'propulsion' : key;
    e['componentName'] = blockName ?? 'Propulsión';
    final code = (b['code'] ?? '').toString().trim();
    if (code.isNotEmpty) {
      e['code'] = code.toUpperCase();
    } else if ((e['code'] ?? '').toString().isEmpty) {
      e['code'] = 'MIO${++_ejSeq}';
    }
  }

  /// Borrador simple de la jugada (en el demo no hay IA): la blanca al centro y
  /// el lanzamiento según lo que diga la descripción.
  Map<String, dynamic> _ejDraftPlay(Map<String, dynamic>? b) {
    final text = _ejFold((b?['description'] ?? '').toString());
    final own = b?['ballColor'] == 'azul' ? 'azul' : 'roja';
    final rival = own == 'azul' ? 'roja' : 'azul';
    final box = ((b?['box'] as num?)?.toInt() ?? (own == 'azul' ? 4 : 3)).clamp(1, 6);
    final hit = text.contains('romp') || text.contains('bochaz') || text.contains('saca') || text.contains('golpe');
    final aerial = text.contains('aere') || text.contains('globo') || text.contains('canaleta');
    final balls = <Map<String, dynamic>>[
      {'id': 'b1', 'color': 'blanca', 'x': 8.5, 'y': 3.0},
      if (hit || text.contains('tapa') || text.contains('bloque')) {'id': 'b2', 'color': rival, 'x': 8.3, 'y': 3.1},
    ];
    return {
      'balls': balls,
      'throws': [
        {
          'id': 't1',
          'color': own,
          'box': box,
          'kind': hit ? 'desplaza' : (aerial ? 'aerea' : 'rodando'),
          'toX': hit ? 8.35 : 8.4,
          'toY': hit ? 3.05 : 2.85,
          if (hit) 'hits': [
            {'ballId': 'b2', 'toX': 9.6, 'toY': 3.6},
          ],
          if (hit) 'force': 'fuerte',
        },
      ],
    };
  }

  // ── Ejemplos ────────────────────────────────────────────────────────

  void _ejSeed() {
    if (_ejSeeded) return;
    _ejSeeded = true;
    final me = demoCoach.id;
    const bLargos = 'b10cb10c-0000-0000-0000-00000000e001';
    const bCanaleta = 'b10cb10c-0000-0000-0000-00000000e002';
    const bGolpes = 'b10cb10c-0000-0000-0000-00000000e003';
    _ejBlocks.addAll([
      {'id': bLargos, 'key': 'blk-0000e001', 'name': 'Potencia y lanzamientos largos', 'ownerId': me},
      {'id': bCanaleta, 'key': 'blk-0000e002', 'name': 'Canaleta BC3', 'ownerId': me},
      {'id': bGolpes, 'key': 'blk-0000e003', 'name': 'Golpes y bochazos', 'ownerId': me},
    ]);

    var n = 0;
    Map<String, dynamic> ex({
      String? id,
      required String block,
      required String code,
      required String name,
      required String objective,
      required String description,
      String method = 'propio',
      String level = 'intermedio',
      List<String> modalities = const ['individual'],
      List<String> categories = const [],
      int? throws,
      int? perSet,
      String goal = 'volumen',
      int? minHits,
      int? target,
      String? modality = 'individual',
      int? box,
      String? distance,
      double? meters,
      int? jackX,
      int? jackY,
      String visibility = 'publico',
      String? teamId,
      String authorId = '',
      String author = '',
      bool base = false,
    }) {
      n++;
      return {
        'id': id ?? 'e8e8e8e8-0000-0000-0000-${n.toString().padLeft(12, '0')}',
        'componentKey': block,
        'componentName': _ejStdBlocks[block] ??
            _ejBlocks.firstWhere((b) => b['key'] == block, orElse: () => {'name': 'Propulsión'})['name'],
        'code': code,
        'name': name,
        'objective': objective,
        'description': description,
        'method': method,
        'modalities': modalities,
        'categories': categories,
        'level': level,
        'defaultThrows': throws,
        'throwsPerSet': goal == 'volumen' ? perSet : null,
        'goalMode': goal,
        'minHitsPerSet': goal == 'volumen' ? minHits : null,
        'targetHits': goal == 'aciertos' ? target : null,
        'modality': modality,
        'box': box,
        'distance': distance,
        'meters': meters,
        'jackX': jackX,
        'jackY': jackY,
        'visibility': visibility,
        'teamId': teamId,
        'author': base ? _ejCoaAuthor : (author.isEmpty ? nameOf(authorId) : author),
        'authorId': base ? '' : authorId,
        'isBase': base,
        'playJson': null,
        'seed': true,
      };
    }

    _ejBank.addAll([
      // ── Modelo COA ──
      ex(
        id: 'coa:propulsion:FUE',
        base: true,
        method: 'coa',
        block: 'propulsion',
        code: 'FUE',
        name: 'Control de fuerza',
        objective: 'Dosificar la fuerza para dejar la bola a la distancia pedida en corta, media y larga.',
        description: 'Blanca fija en tres distancias (3, 5 y 7 m). Series de 6 lanzamientos por distancia; '
            'vale si la bola queda a menos de 50 cm de la blanca. Se anota cada lanzamiento.',
        level: 'basico',
        modalities: const [],
        modality: null,
        throws: 18,
        perSet: 6,
        minHits: 4,
        distance: 'media',
        meters: 5,
      ),
      ex(
        id: 'coa:saremas:ARR',
        base: true,
        method: 'coa',
        block: 'saremas',
        code: 'ARR',
        name: 'Arrimar',
        objective: 'Acercar la bola a la blanca sin tocarla, en distintas zonas de la cancha.',
        description: 'La blanca cambia de zona cada serie (centro, banda izquierda, banda derecha). '
            'Se puntúa de 0 a 5 según la distancia final, como en la evaluación SAREMAS+.',
        modalities: const [],
        modality: null,
        throws: 12,
        perSet: 6,
        minHits: 3,
        distance: 'media',
      ),
      ex(
        id: 'coa:2x1:VEN',
        base: true,
        method: 'coa',
        block: '2x1',
        code: 'VEN',
        name: 'Situaciones de ventaja',
        objective: 'Convertir una ventaja de bolas en puntos sin arriesgar la posición.',
        description: 'El atleta tiene 2 bolas contra 1 del rival, que ya está cerca de la blanca. '
            'Decide si arrima por delante o desplaza la contraria. Se lanza en pares de bolas.',
        level: 'avanzado',
        modalities: const ['individual', 'pares'],
        throws: 20,
        perSet: 2,
        minHits: 1,
        distance: 'media',
        meters: 6,
        jackX: 330,
        jackY: 600,
      ),
      ex(
        id: 'coa:escenarios:FIN',
        base: true,
        method: 'coa',
        block: 'escenarios',
        code: 'FIN',
        name: 'Final de parcial',
        objective: 'Tomar buenas decisiones con la última bola del parcial y el marcador en contra.',
        description: 'El entrenador arma la cancha con un parcial a medio jugar y marcador 2-3. '
            'Al atleta le queda una bola: debe elegir y ejecutar el tiro que más puntos le da.',
        level: 'avanzado',
        modalities: const ['individual', 'pares', 'equipos'],
        throws: 8,
        goal: 'aciertos',
        target: 5,
        modality: null,
      ),

      // ── De la entrenadora demo ──
      ex(
        authorId: me,
        block: 'propulsion',
        code: 'CAL1',
        name: 'Calentamiento progresivo por distancias',
        objective: 'Activar el gesto de lanzamiento y calibrar la fuerza antes de la sesión.',
        description: 'Dos lanzamientos a cada cono (2, 4, 6 y 8 m) y vuelta en orden inverso. '
            'Sin puntaje: el atleta nombra antes a qué cono va y comenta cómo sintió la bola.',
        level: 'basico',
        categories: const ['BC1', 'BC2', 'BC3', 'BC4'],
        throws: 16,
        perSet: 8,
        distance: 'corta',
        box: 3,
        visibility: 'publico',
      ),
      ex(
        authorId: me,
        block: 'propulsion',
        code: 'DIR2',
        name: 'Corredor de dirección entre conos',
        objective: 'Mejorar la salida en línea recta desde el cajón propio.',
        description: 'Dos filas de conos forman un corredor de 40 cm hasta los 6 m. La bola debe recorrerlo '
            'sin tocar los conos. Cada serie se cambia de cajón (3 y 4).',
        categories: const ['BC1', 'BC2', 'BC4'],
        throws: 18,
        perSet: 6,
        minHits: 4,
        distance: 'media',
        box: 3,
        meters: 6,
        visibility: 'equipo',
        teamId: _team1,
      ),
      ex(
        authorId: me,
        block: 'blk-0000e001',
        code: 'LAR3',
        name: 'Lanzamientos largos al cuadro del fondo',
        objective: 'Llegar con control a más de 9 m sin perder dirección.',
        description: 'Se marca un cuadro de 1 x 1 m a 1 m de la línea de fondo. Series de 5 lanzamientos; '
            'vale si la bola queda dentro. Descanso de 1 min entre series para cuidar el hombro.',
        level: 'avanzado',
        categories: const ['BC1', 'BC2'],
        throws: 15,
        perSet: 5,
        minHits: 2,
        distance: 'larga',
        box: 3,
        meters: 9.5,
        jackX: 300,
        jackY: 950,
        visibility: 'privado',
      ),
      ex(
        authorId: me,
        block: 'blk-0000e001',
        code: 'POT4',
        name: 'Potencia con balón medicinal y transferencia',
        objective: 'Transferir la fuerza del tren superior al lanzamiento largo.',
        description: 'Tres lanzamientos de balón medicinal de 1 kg desde la silla y, en seguida, dos bolas '
            'de boccia a la línea de 10 m. Se repite el bloque 4 veces.',
        level: 'intermedio',
        categories: const ['BC2', 'BC4'],
        throws: 8,
        perSet: 2,
        distance: 'larga',
        meters: 10,
        visibility: 'privado',
      ),
      ex(
        authorId: me,
        block: 'saremas',
        code: 'ARR5',
        name: 'Arrime a la zona de 50 cm',
        objective: 'Dejar la bola dentro de un círculo de 50 cm alrededor de la blanca.',
        description: 'Blanca a 5 m con un aro de 50 cm alrededor. Gana el atleta que meta más bolas en 3 '
            'series; si toca la blanca y la saca del aro, ese lanzamiento no vale.',
        categories: const ['BC2'],
        throws: 18,
        perSet: 6,
        minHits: 3,
        distance: 'media',
        box: 4,
        meters: 5,
        jackX: 300,
        jackY: 500,
        visibility: 'equipo',
        teamId: _team1,
      ),
      ex(
        authorId: me,
        block: 'blk-0000e003',
        code: 'ROM6',
        name: 'Bochazo aéreo para abrir la cancha',
        objective: 'Sacar la bola rival que tapa la blanca con un tiro aéreo y fuerte.',
        description: 'Blanca a 6 m y bola contraria 30 cm delante. El atleta lanza aéreo para desplazarla '
            'al menos 1 m sin mover la blanca. Vale si la rival sale de la zona marcada.',
        level: 'avanzado',
        categories: const ['BC1', 'BC2'],
        throws: 12,
        goal: 'aciertos',
        target: 6,
        distance: 'media',
        box: 3,
        meters: 6,
        jackX: 310,
        jackY: 600,
        visibility: 'equipo',
        teamId: _team1,
      ),
      ex(
        authorId: me,
        block: 'blk-0000e003',
        code: 'EMP7',
        name: 'Empujar la blanca a nuestra zona',
        objective: 'Mover la blanca hacia donde tenemos más bolas.',
        description: 'Dos bolas propias a 1 m detrás de la blanca. El atleta empuja la blanca con la bola '
            'para dejarla entre las suyas. Se alterna el cajón para trabajar ángulos.',
        categories: const ['BC1', 'BC2', 'BC4'],
        throws: 10,
        perSet: 5,
        minHits: 2,
        distance: 'media',
        box: 4,
        visibility: 'privado',
      ),
      ex(
        authorId: me,
        block: 'blk-0000e002',
        code: 'BC3A',
        name: 'Canaleta: altura y dirección con asistente',
        objective: 'Que atleta y asistente ajusten juntos altura y orientación de la canaleta.',
        description: 'El atleta indica la dirección con señas acordadas y el asistente mueve la canaleta sin '
            'mirar la cancha. Tres alturas de salida (baja, media, alta) a la misma blanca.',
        categories: const ['BC3'],
        throws: 12,
        perSet: 4,
        minHits: 2,
        distance: 'media',
        box: 3,
        meters: 5,
        visibility: 'equipo',
        teamId: _team1,
      ),
      ex(
        authorId: me,
        block: 'blk-0000e002',
        code: 'BC3B',
        name: 'Canaleta: arrime con bola de bloqueo',
        objective: 'Dejar una bola de bloqueo delante de la blanca usando la canaleta.',
        description: 'Con la blanca a 4 m, el atleta deja su bola 50 cm delante para tapar el camino rival. '
            'Se cambia la extensión de la canaleta en cada serie.',
        level: 'avanzado',
        categories: const ['BC3'],
        modalities: const ['individual', 'pares'],
        throws: 12,
        goal: 'aciertos',
        target: 6,
        distance: 'corta',
        box: 3,
        meters: 4,
        visibility: 'privado',
      ),

      // ── De la comunidad ──
      ex(
        author: 'Rafael Souza',
        authorId: 'comunidad-br',
        method: 'brasil',
        block: 'saremas',
        code: 'SAL-BR',
        name: 'Salida: blanca en la zona V',
        objective: 'Elegir y ejecutar la salida de la blanca según el perfil del rival.',
        description: 'El atleta lanza la blanca a tres zonas (corta, V central, larga) y luego arrima su primera '
            'bola. Se registra qué salida deja mejor posición para la segunda bola.',
        level: 'basico',
        categories: const ['BC1', 'BC2', 'BC3', 'BC4'],
        throws: 12,
        perSet: 4,
        minHits: 2,
        distance: 'media',
      ),
      ex(
        author: 'Marta Ruiz',
        authorId: 'comunidad-es',
        method: 'espana',
        block: 'escenarios',
        code: 'TAC-ES',
        name: 'Bloqueo en pares: tapar el pasillo',
        objective: 'Coordinar a la pareja para cerrar el camino hacia la blanca.',
        description: 'El primer jugador arrima y el segundo deja una bola de bloqueo en el pasillo rival. '
            'Se juegan 4 parciales cortos y se comenta la decisión antes de cada lanzamiento.',
        modalities: const ['pares'],
        modality: 'pares',
        categories: const ['BC3', 'BC4'],
        throws: 16,
        goal: 'aciertos',
        target: 8,
        box: 3,
        distance: 'media',
      ),
      ex(
        author: 'Luis F. Gómez',
        authorId: 'comunidad-co',
        method: 'otro',
        block: '2x1',
        code: 'DEF-SAP',
        name: 'Defensa 2x1: sapito para recuperar el punto',
        objective: 'Recuperar el punto en desventaja montando la bola sobre la del rival.',
        description: 'Rival con dos bolas pegadas a la blanca. El atleta lanza un sapito para quedar encima '
            'o al lado de la blanca. Se lanza en pares; vale si recupera el punto.',
        level: 'avanzado',
        modalities: const ['individual', 'equipos'],
        categories: const ['BC1', 'BC2'],
        throws: 20,
        perSet: 2,
        minHits: 1,
        distance: 'corta',
        meters: 3.5,
      ),
      ex(
        author: 'Luis F. Gómez',
        authorId: 'comunidad-co',
        method: 'propio',
        block: 'escenarios',
        code: 'TIE-1',
        name: 'Bola de tie-break bajo presión',
        objective: 'Resolver el desempate con una sola bola y tiempo limitado.',
        description: 'Blanca en la cruz central. Cada atleta tiene una bola y 45 segundos; gana quien quede '
            'más cerca. Se repite con ruido de público grabado para simular competencia.',
        level: 'intermedio',
        modalities: const ['individual'],
        throws: 6,
        goal: 'aciertos',
        target: 3,
        distance: 'media',
        jackX: 300,
        jackY: 500,
      ),
    ]);
  }
}

/// Texto en minúsculas y sin tildes.
String _ejFold(String v) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ';
  const to = 'aeiouunAEIOUUN';
  final b = StringBuffer();
  for (final ch in v.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase();
}
