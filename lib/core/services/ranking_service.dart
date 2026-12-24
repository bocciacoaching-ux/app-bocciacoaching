import 'dart:convert';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'competition_service.dart' show competitionEventLabel;

// El ranking no tiene hora: se lee tal cual para que no cambie de día.
DateTime? _day(Object? v) => v is String && v.length >= 10 ? DateTime.tryParse(v.substring(0, 10)) : null;
int? _int(Object? v) => v is num ? v.toInt() : null;

enum RankingScope { world, country }

/// Una lista del ranking: prueba y rama ("BC3 femenina", "Parejas BC4").
typedef RankingList = ({String event, String branch});

/// Todas las listas: individuales por rama, parejas y equipos.
const List<RankingList> rankingLists = [
  (event: 'bc1', branch: 'femenina'),
  (event: 'bc1', branch: 'masculina'),
  (event: 'bc2', branch: 'femenina'),
  (event: 'bc2', branch: 'masculina'),
  (event: 'bc3', branch: 'femenina'),
  (event: 'bc3', branch: 'masculina'),
  (event: 'bc4', branch: 'femenina'),
  (event: 'bc4', branch: 'masculina'),
  (event: 'parejas_bc3', branch: 'unica'),
  (event: 'parejas_bc4', branch: 'unica'),
  (event: 'equipos', branch: 'unica'),
];

String rankingListLabel(RankingList list) {
  if (list.event == 'equipos') return '${'comp.equipos'.tr} BC1/BC2';
  final event = competitionEventLabel(list.event);
  return list.branch == 'unica' ? event : '$event · ${'comp.res.rama.${list.branch}'.tr}';
}

/// "68,4" en español y portugués; "68.4" en inglés.
String rankingPoints(num? value) {
  if (value == null) return '—';
  var t = value.toStringAsFixed(2);
  t = t.replaceFirst(RegExp(r'\.?0+$'), '');
  return Get.locale?.languageCode == 'en' ? t : t.replaceAll('.', ',');
}

/// Puesto en una lista y cuánto cambió frente a la anterior.
class RankingSpot {
  final int position;
  final int total;

  /// Puestos que subió (+) o bajó (−); null si no hay con qué comparar.
  final int? movement;
  final bool isNew;
  final DateTime? date;

  /// El país no tiene lista propia: se ordenó según el mundial.
  final bool fromWorld;

  const RankingSpot({
    required this.position,
    required this.total,
    this.movement,
    this.isNew = false,
    this.date,
    this.fromWorld = false,
  });

  static RankingSpot? fromJson(Object? json) {
    if (json is! Map) return null;
    return RankingSpot(
      position: _int(json['position']) ?? 0,
      total: _int(json['total']) ?? 0,
      movement: _int(json['movement']),
      isNew: json['isNew'] == true,
      date: _day(json['rankingDate']),
      fromWorld: json['fromWorld'] == true,
    );
  }
}

/// Mi ubicación según el país, la categoría y la rama de mi perfil.
class MyRanking {
  final String? countryCode;
  final String? countryName;
  final String? category;
  final String? event;
  final String? branch;

  /// Datos del perfil que faltan: country | category | gender.
  final List<String> missing;
  final RankingSpot? world;
  final RankingSpot? country;
  final bool hasRankings;

  const MyRanking({
    this.countryCode,
    this.countryName,
    this.category,
    this.event,
    this.branch,
    this.missing = const [],
    this.world,
    this.country,
    this.hasRankings = false,
  });

  /// La lista que me corresponde, si el perfil tiene categoría y rama.
  RankingList? get list => event == null || branch == null ? null : (event: event!, branch: branch!);

  factory MyRanking.fromJson(Map<String, dynamic> j) => MyRanking(
        countryCode: j['countryCode'] as String?,
        countryName: j['countryName'] as String?,
        category: j['category'] as String?,
        event: j['event'] as String?,
        branch: j['branch'] as String?,
        missing: [for (final m in (j['missing'] as List?) ?? const []) '$m'],
        world: RankingSpot.fromJson(j['world']),
        country: RankingSpot.fromJson(j['country']),
        hasRankings: j['hasRankings'] == true,
      );
}

class RankingRow {
  final String id;
  final int position;
  final String name;
  final String? country;
  final String? region;
  final num? points;
  final int? movement;
  final bool isNew;

  /// Soy yo (o mi país, en parejas y equipos).
  final bool mine;

  /// Es atleta de mis equipos (entrenador).
  final bool myAthlete;

  const RankingRow({
    required this.id,
    required this.position,
    required this.name,
    this.country,
    this.region,
    this.points,
    this.movement,
    this.isNew = false,
    this.mine = false,
    this.myAthlete = false,
  });

  factory RankingRow.fromJson(Map<String, dynamic> j) => RankingRow(
        id: '${j['entryId']}',
        position: _int(j['position']) ?? 0,
        name: '${j['name'] ?? ''}',
        country: j['countryName'] as String?,
        region: j['region'] as String?,
        points: j['points'] as num?,
        movement: _int(j['movement']),
        isNew: j['isNew'] == true,
        mine: j['mine'] == true,
        myAthlete: j['myAthlete'] == true,
      );
}

class RankingBoard {
  final String? countryName;

  /// null: no hay nada publicado para esa lista.
  final DateTime? date;
  final String? source;
  final bool fromWorld;

  /// Puedo avisar que estoy en la lista (no aparezco vinculado).
  final bool canClaim;
  final bool claimPending;
  final List<RankingRow> rows;

  const RankingBoard({
    this.countryName,
    this.date,
    this.source,
    this.fromWorld = false,
    this.canClaim = false,
    this.claimPending = false,
    this.rows = const [],
  });

  RankingRow? get mine => rows.where((r) => r.mine).firstOrNull;

  factory RankingBoard.fromJson(Map<String, dynamic> j) => RankingBoard(
        countryName: j['countryName'] as String?,
        date: _day(j['rankingDate']),
        source: j['source'] as String?,
        fromWorld: j['fromWorld'] == true,
        canClaim: j['canClaim'] == true,
        claimPending: j['claimPending'] == true,
        rows: [for (final e in (j['entries'] as List?) ?? const []) RankingRow.fromJson(e as Map<String, dynamic>)],
      );
}

/// Puesto de un atleta de mis equipos.
class AthleteRanking {
  final String athleteId;
  final String name;
  final RankingList list;
  final RankingSpot spot;

  const AthleteRanking({required this.athleteId, required this.name, required this.list, required this.spot});

  factory AthleteRanking.fromJson(Map<String, dynamic> j) => AthleteRanking(
        athleteId: '${j['athleteId']}',
        name: '${j['name'] ?? ''}',
        list: (event: '${j['event']}', branch: '${j['branch']}'),
        spot: RankingSpot.fromJson(j['spot']) ?? const RankingSpot(position: 0, total: 0),
      );
}

class RankingResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const RankingResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Ranking mundial y del país del usuario (`/api/v1/rankings`). Lo publica el back office.
class RankingService {
  RankingService._();
  static final RankingService instance = RankingService._();

  String get _base => '${AppConfig.baseUrl}/v1/rankings';

  Future<RankingResult<MyRanking>> mine() => _call(
        () => HttpLogger.get(Uri.parse('$_base/me'), showErrorNotices: false),
        (d) => MyRanking.fromJson(d as Map<String, dynamic>),
      );

  Future<RankingResult<RankingBoard>> board(RankingScope scope, RankingList list) => _call(
        () => HttpLogger.get(
            Uri.parse('$_base?scope=${scope.name}&event=${list.event}&branch=${list.branch}'),
            showErrorNotices: false),
        (d) => RankingBoard.fromJson(d as Map<String, dynamic>),
      );

  Future<RankingResult<List<AthleteRanking>>> myAthletes(RankingScope scope) => _call(
        () => HttpLogger.get(Uri.parse('$_base/my-athletes?scope=${scope.name}'), showErrorNotices: false),
        (d) => [for (final e in (d as List?) ?? const []) AthleteRanking.fromJson(e as Map<String, dynamic>)],
      );

  /// "Estoy en la lista": el back office confirma que esa fila soy yo.
  Future<RankingResult<bool>> claim(String entryId) => _call(
        () => HttpLogger.post(Uri.parse('$_base/entries/$entryId/claim'),
            headers: const {'Content-Type': 'application/json'}, showErrorNotices: false),
        (d) => d == true,
      );

  Future<RankingResult<T>> _call<T>(Future<http.Response> Function() request, T Function(Object? data) parse) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return RankingResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return RankingResult(error: 'competition.servidorAunNoTiene'.tr);
      }
      return RankingResult(error: message ?? 'rk.errorCargar'.tr);
    } catch (_) {
      return RankingResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
