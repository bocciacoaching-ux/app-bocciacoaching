import 'package:get/get.dart';

// Compartir información de un atleta entre entrenadores, siempre con su
// aprobación (`/api/v1/data-shares`).

DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toLocal();

String? _str(Object? v) {
  final s = v?.toString().trim() ?? '';
  return s.isEmpty ? null : s;
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
int? _intOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double? _double(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

List<Map<String, dynamic>> _maps(Object? v) =>
    [for (final m in (v as List? ?? const []).whereType<Map>()) Map<String, dynamic>.from(m)];

/// Qué información se puede compartir.
enum ShareScope {
  evaluations('evaluations'),
  wellness('wellness'),
  training('training'),
  achievements('achievements');

  final String api;
  const ShareScope(this.api);

  /// Nombre en el idioma de la app.
  String get label => switch (this) {
        ShareScope.evaluations => 'menu.evaluaciones'.tr,
        ShareScope.wellness => 'tablero.bienestar'.tr,
        ShareScope.training => 'ds.entrenamientos'.tr,
        ShareScope.achievements => 'ds.logrosPerfil'.tr,
      };

  static ShareScope? fromApi(String? v) {
    for (final s in values) {
      if (s.api == v) return s;
    }
    return null;
  }

  static List<ShareScope> parse(Object? list) => [
        for (final v in (list as List? ?? const []))
          if (fromApi('$v') != null) fromApi('$v')!,
      ];

  static String labels(Iterable<ShareScope> scopes) => scopes.map((s) => s.label.toLowerCase()).join(', ');
}

/// Evaluación del atleta (solo sus lanzamientos).
class ShareEvaluation {
  final String kind; // strength | direction | saremas
  final String id;
  final DateTime date;
  final String? teamName;
  final String? description;
  final int throws;
  final int points;
  final double? percent;

  const ShareEvaluation({
    required this.kind,
    required this.id,
    required this.date,
    this.teamName,
    this.description,
    this.throws = 0,
    this.points = 0,
    this.percent,
  });

  factory ShareEvaluation.fromJson(Map<String, dynamic> j) => ShareEvaluation(
        kind: '${j['kind'] ?? ''}',
        id: '${j['id'] ?? ''}',
        date: _dt(j['date']) ?? DateTime.now(),
        teamName: _str(j['teamName']),
        description: _str(j['description']),
        throws: _int(j['throws']),
        points: _int(j['points']),
        percent: _double(j['percent']),
      );

  String get kindLabel => switch (kind) {
        'strength' => 'Fuerza',
        'direction' => 'tablero.direccion'.tr,
        'saremas' => 'SAREMAS+',
        _ => 'tablero.evaluacion'.tr,
      };

  String get key => '$kind:$id';
  Map<String, dynamic> toRef() => {'kind': kind, 'id': id};
}

class ShareThrow {
  final int order;
  final int? box;
  final double? distance;
  final double? score;
  final int? deviation;
  final String? component;
  final String? diagonal;
  final String? observations;

  const ShareThrow({
    required this.order,
    this.box,
    this.distance,
    this.score,
    this.deviation,
    this.component,
    this.diagonal,
    this.observations,
  });

  factory ShareThrow.fromJson(Map<String, dynamic> j) => ShareThrow(
        order: _int(j['order']),
        box: _intOrNull(j['box']),
        distance: _double(j['distance']),
        score: _double(j['score']),
        deviation: _intOrNull(j['deviation']),
        component: _str(j['component']),
        diagonal: _str(j['diagonal']),
        observations: _str(j['observations']),
      );
}

class SharePerson {
  final String id;
  final String name;
  final String? image;
  final String? detail;
  const SharePerson({required this.id, required this.name, this.image, this.detail});

  factory SharePerson.fromJson(Map<String, dynamic>? j) => SharePerson(
        id: '${j?['userId'] ?? ''}',
        name: _str(j?['name']) ?? 'nav.usuario'.tr,
        image: _str(j?['image']),
        detail: _str(j?['detail']),
      );
}

/// Un permiso (o solicitud) para compartir.
class DataShare {
  final String id;
  final SharePerson athlete;
  final SharePerson recipient;
  final SharePerson? owner;
  final SharePerson requestedBy;
  final String initiator; // coach | recipient | athlete
  final List<ShareScope> scopes;
  final String mode; // period | items
  final int? durationDays;
  final DateTime? expiresAt;
  final int itemsCount;
  final String? message;
  final String status; // pending | approved | rejected | revoked | cancelled | expired
  final DateTime createdAt;
  final bool canDecide;
  final bool canRevoke;

  const DataShare({
    required this.id,
    required this.athlete,
    required this.recipient,
    this.owner,
    required this.requestedBy,
    required this.initiator,
    required this.scopes,
    required this.mode,
    this.durationDays,
    this.expiresAt,
    this.itemsCount = 0,
    this.message,
    required this.status,
    required this.createdAt,
    this.canDecide = false,
    this.canRevoke = false,
  });

  factory DataShare.fromJson(Map<String, dynamic> j) => DataShare(
        id: '${j['id'] ?? ''}',
        athlete: SharePerson.fromJson(j['athlete'] as Map<String, dynamic>?),
        recipient: SharePerson.fromJson(j['recipient'] as Map<String, dynamic>?),
        owner: j['owner'] is Map ? SharePerson.fromJson(Map<String, dynamic>.from(j['owner'] as Map)) : null,
        requestedBy: SharePerson.fromJson(j['requestedBy'] as Map<String, dynamic>?),
        initiator: '${j['initiator'] ?? 'coach'}',
        scopes: ShareScope.parse(j['scopes']),
        mode: '${j['mode'] ?? 'period'}',
        durationDays: _intOrNull(j['durationDays']),
        expiresAt: _dt(j['expiresAt']),
        itemsCount: _int(j['itemsCount']),
        message: _str(j['message']),
        status: '${j['status'] ?? 'pending'}',
        createdAt: _dt(j['createdAt']) ?? DateTime.now(),
        canDecide: j['canDecide'] == true,
        canRevoke: j['canRevoke'] == true,
      );

  bool get byItems => mode == 'items';
  bool get pending => status == 'pending';
  bool get active => status == 'approved';

  /// "Evaluaciones, bienestar" o "3 evaluaciones elegidas".
  String get what => byItems
      ? '$itemsCount ${itemsCount == 1 ? 'evaluación elegida' : 'evaluaciones elegidas'}'
      : scopes.map((s) => s.label).join(', ');

  /// "90 días", "Hasta que se quite" o "Solo lo elegido".
  String get durationLabel => byItems
      ? 'dataShare.soloLoElegido'.tr
      : durationDays == null
          ? 'dataShare.hastaQuite'.tr
          : 'dataShare.dias'.trParams({'a': '$durationDays'});

  String get statusLabel => switch (status) {
        'pending' => 'mySharedInfo.esperandoAtleta'.tr,
        'approved' => 'Activo',
        'rejected' => 'Rechazado',
        'revoked' => 'Quitado',
        'cancelled' => 'Cancelado',
        'expired' => 'Vencido',
        _ => status,
      };

  /// Frase de quién pide qué, desde el punto de vista del atleta.
  String get requestLine => switch (initiator) {
        'recipient' => 'dataShare.pideVerTuInformacion'.trParams({'a': '${recipient.name}'}),
        'athlete' => 'dataShare.compartisteCon'.trParams({'a': '${recipient.name}'}),
        _ => 'dataShare.quiereCompartirCon'.trParams({'a': '${owner?.name ?? requestedBy.name}', 'b': '${recipient.name}'}),
      };
}

class MyDataShares {
  final List<DataShare> pending;
  final List<DataShare> active;
  final List<DataShare> sent;
  final List<DataShare> history;
  const MyDataShares({this.pending = const [], this.active = const [], this.sent = const [], this.history = const []});

  factory MyDataShares.fromJson(Map<String, dynamic> j) => MyDataShares(
        pending: _maps(j['pending']).map(DataShare.fromJson).toList(),
        active: _maps(j['active']).map(DataShare.fromJson).toList(),
        sent: _maps(j['sent']).map(DataShare.fromJson).toList(),
        history: _maps(j['history']).map(DataShare.fromJson).toList(),
      );
}

class ShareWellness {
  final DateTime date;
  final int sleep, fatigue, musclePain, stress, mood;
  final double average;
  final String? readiness;
  const ShareWellness({
    required this.date,
    required this.sleep,
    required this.fatigue,
    required this.musclePain,
    required this.stress,
    required this.mood,
    required this.average,
    this.readiness,
  });

  factory ShareWellness.fromJson(Map<String, dynamic> j) => ShareWellness(
        date: _dt(j['date']) ?? DateTime.now(),
        sleep: _int(j['sleep']),
        fatigue: _int(j['fatigue']),
        musclePain: _int(j['musclePain']),
        stress: _int(j['stress']),
        mood: _int(j['mood']),
        average: _double(j['averageScore']) ?? 0,
        readiness: _str(j['readinessLevel']),
      );
}

class ShareTraining {
  final String id;
  final DateTime date;
  final String status;
  final int duration;
  final int throws;
  final int doneThrows;
  final int? plannedRpe;
  final int? athleteRpe;
  final List<String> blocks;
  const ShareTraining({
    required this.id,
    required this.date,
    required this.status,
    this.duration = 0,
    this.throws = 0,
    this.doneThrows = 0,
    this.plannedRpe,
    this.athleteRpe,
    this.blocks = const [],
  });

  factory ShareTraining.fromJson(Map<String, dynamic> j) => ShareTraining(
        id: '${j['id'] ?? ''}',
        date: _dt(j['date']) ?? DateTime.now(),
        status: '${j['status'] ?? ''}',
        duration: _int(j['duration']),
        throws: _int(j['throws']),
        doneThrows: _int(j['doneThrows']),
        plannedRpe: _intOrNull(j['plannedRpe']),
        athleteRpe: _intOrNull(j['athleteRpe']),
        blocks: [for (final b in (j['blocks'] as List? ?? const [])) '$b'],
      );

  bool get done => status == 'terminada' || status == 'finalizada';
}

class ShareAchievement {
  final String tournament;
  final DateTime date;
  final String level;
  final String medal;
  final int? position;
  final String? category;
  final String? location;
  const ShareAchievement({
    required this.tournament,
    required this.date,
    required this.level,
    required this.medal,
    this.position,
    this.category,
    this.location,
  });

  factory ShareAchievement.fromJson(Map<String, dynamic> j) => ShareAchievement(
        tournament: '${j['tournament'] ?? ''}',
        date: _dt(j['date']) ?? DateTime.now(),
        level: '${j['level'] ?? ''}',
        medal: '${j['medal'] ?? ''}',
        position: _intOrNull(j['position']),
        category: _str(j['category']),
        location: _str(j['location']),
      );
}

class ShareProfile {
  final String? category, club, dominantHand, country;
  const ShareProfile({this.category, this.club, this.dominantHand, this.country});
  factory ShareProfile.fromJson(Map<String, dynamic> j) => ShareProfile(
        category: _str(j['category']),
        club: _str(j['club']),
        dominantHand: _str(j['dominantHand']),
        country: _str(j['country']),
      );
}

/// Lo que un entrenador puede ver de un atleta por los permisos vigentes.
class SharedAthlete {
  final SharePerson athlete;
  final List<ShareScope> scopes;
  final List<String> sharedBy;
  final DateTime? until;
  final bool onlyItems;
  final List<ShareEvaluation>? evaluations;
  final List<ShareWellness>? wellness;
  final List<ShareTraining>? training;
  final List<ShareAchievement>? achievements;
  final ShareProfile? profile;

  const SharedAthlete({
    required this.athlete,
    this.scopes = const [],
    this.sharedBy = const [],
    this.until,
    this.onlyItems = false,
    this.evaluations,
    this.wellness,
    this.training,
    this.achievements,
    this.profile,
  });

  factory SharedAthlete.fromJson(Map<String, dynamic> j) {
    List<T>? list<T>(String key, T Function(Map<String, dynamic>) f) =>
        j[key] is List ? _maps(j[key]).map(f).toList() : null;
    return SharedAthlete(
      athlete: SharePerson.fromJson(j['athlete'] as Map<String, dynamic>?),
      scopes: ShareScope.parse(j['scopes']),
      sharedBy: [for (final s in (j['sharedBy'] as List? ?? const [])) '$s'],
      until: _dt(j['until']),
      onlyItems: j['onlyItems'] == true,
      evaluations: list('evaluations', ShareEvaluation.fromJson),
      wellness: list('wellness', ShareWellness.fromJson),
      training: list('training', ShareTraining.fromJson),
      achievements: list('achievements', ShareAchievement.fromJson),
      profile: j['profile'] is Map ? ShareProfile.fromJson(Map<String, dynamic>.from(j['profile'] as Map)) : null,
    );
  }

  String get scopesLine => onlyItems && scopes.length == 1
      ? 'Evaluaciones elegidas'
      : scopes.map((s) => s.label).join(' · ');
}
