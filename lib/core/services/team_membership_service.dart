import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../data/models/data_share.dart' show ShareThrow;
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class MembershipResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const MembershipResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Equipo del que hace parte el deportista.
class MyTeam {
  final String teamId;
  final String name;
  final String? image;
  final String coachName;
  final DateTime? since;
  const MyTeam({required this.teamId, required this.name, this.image, required this.coachName, this.since});

  factory MyTeam.fromJson(Map<String, dynamic> j) => MyTeam(
        teamId: '${j['teamId'] ?? ''}',
        name: '${j['name'] ?? 'Equipo'}',
        image: (j['image'] as String?)?.trim().isEmpty ?? true ? null : j['image'] as String,
        coachName: '${j['coachName'] ?? 'Entrenador'}',
        since: DateTime.tryParse('${j['since'] ?? ''}')?.toLocal(),
      );
}

/// Evaluación del historial del deportista (de cualquier equipo en que haya estado).
class HistoryEvaluation {
  final String kind; // strength | direction | saremas
  final String id;
  final String teamId;
  final String? teamName;
  final DateTime date;
  final String? description;
  final int throws;
  final int points;
  final double? percent;

  /// De un equipo que el entrenador que consulta no entrena (equipo anterior del atleta).
  final bool fromOtherTeam;

  const HistoryEvaluation({
    required this.kind,
    required this.id,
    required this.teamId,
    this.teamName,
    required this.date,
    this.description,
    this.throws = 0,
    this.points = 0,
    this.percent,
    this.fromOtherTeam = false,
  });

  factory HistoryEvaluation.fromJson(Map<String, dynamic> j) => HistoryEvaluation(
        kind: '${j['kind'] ?? ''}',
        id: '${j['id'] ?? ''}',
        teamId: '${j['teamId'] ?? ''}',
        teamName: j['teamName'] as String?,
        date: DateTime.tryParse('${j['date'] ?? ''}')?.toLocal() ?? DateTime.now(),
        description: j['description'] as String?,
        throws: (j['throws'] as num?)?.toInt() ?? 0,
        points: (j['points'] as num?)?.toInt() ?? 0,
        percent: (j['percent'] as num?)?.toDouble(),
        fromOtherTeam: j['fromOtherTeam'] == true,
      );

  String get kindLabel => switch (kind) {
        'strength' => 'Fuerza',
        'direction' => 'tablero.direccion'.tr,
        'saremas' => 'SAREMAS+',
        _ => 'tablero.evaluacion'.tr,
      };
}

/// Historial agrupado por equipo, del más reciente al más antiguo.
class HistoryGroup {
  final String teamId;
  final String teamName;
  final bool fromOtherTeam;
  final List<HistoryEvaluation> items;
  const HistoryGroup(this.teamId, this.teamName, this.fromOtherTeam, this.items);

  static List<HistoryGroup> of(List<HistoryEvaluation> list) {
    final order = <String>[];
    final byTeam = <String, List<HistoryEvaluation>>{};
    for (final e in list) {
      if (!byTeam.containsKey(e.teamId)) order.add(e.teamId);
      (byTeam[e.teamId] ??= []).add(e);
    }
    return [
      for (final id in order)
        HistoryGroup(id, byTeam[id]!.first.teamName ?? 'Equipo', byTeam[id]!.first.fromOtherTeam, byTeam[id]!),
    ];
  }
}

/// Salir o quitar de un equipo e historial de evaluaciones del deportista.
class TeamMembershipService {
  TeamMembershipService._();
  static final instance = TeamMembershipService._();

  String get _base => '${AppConfig.baseUrl}/v1';

  Future<MembershipResult<T>> _call<T>(Future<http.Response> Function() send, T Function(Object? d) parse, String fallback) async {
    try {
      final r = await send();
      Map<String, dynamic>? body;
      try {
        body = jsonDecode(r.body) as Map<String, dynamic>?;
      } catch (_) {}
      if (r.statusCode >= 200 && r.statusCode < 300 && body?['success'] != false) {
        return MembershipResult(data: parse(body?['data']), message: body?['message'] as String?);
      }
      final msg = (body?['message'] as String?)?.trim();
      return MembershipResult(error: msg == null || msg.isEmpty ? fallback : msg);
    } catch (e) {
      debugPrint('[TeamMembershipService] $e');
      return MembershipResult(error: fallback);
    }
  }

  static List<Map<String, dynamic>> _list(Object? d) =>
      [for (final m in (d as List? ?? const []).whereType<Map>()) Map<String, dynamic>.from(m)];

  /// Equipos del deportista con su entrenador (`GET /v1/me/teams`).
  Future<MembershipResult<List<MyTeam>>> myTeams() => _call(
        () => HttpLogger.get(Uri.parse('$_base/me/teams'), showErrorNotices: false),
        (d) => _list(d).map(MyTeam.fromJson).toList(),
        'teamMembership.noPudieronCargarTus'.tr,
      );

  /// El deportista sale ([athleteId] = el suyo) o un entrenador lo quita del equipo.
  Future<MembershipResult<bool>> removeAthlete(String teamId, String athleteId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/teams/$teamId/athletes/$athleteId'), showErrorNotices: false),
        (_) => true,
        'teamMembership.noPudoSacarEquipo'.tr,
      );

  /// Todas las evaluaciones del deportista (también de equipos anteriores).
  Future<MembershipResult<List<HistoryEvaluation>>> history(String athleteId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/athletes/$athleteId/evaluation-history'), showErrorNotices: false),
        (d) => _list((d as Map?)?['evaluations']).map(HistoryEvaluation.fromJson).toList(),
        'teamMembership.noPudoCargarHistorial'.tr,
      );

  /// Lanzamientos del deportista en una evaluación del historial.
  Future<MembershipResult<List<ShareThrow>>> historyThrows(String athleteId, HistoryEvaluation e) => _call(
        () => HttpLogger.get(Uri.parse('$_base/athletes/$athleteId/evaluation-history/${e.kind}/${e.id}'),
            showErrorNotices: false),
        (d) => _list((d as Map?)?['throws']).map(ShareThrow.fromJson).toList(),
        'teamMembership.noPudoCargarEvaluacion'.tr,
      );
}
