import 'package:get/get.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../data/models/data_share.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'time_zone_service.dart';

class ShareResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const ShareResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Compartir información de un atleta entre entrenadores (`/api/v1/data-shares`).
class DataShareService {
  DataShareService._();
  static final instance = DataShareService._();

  String get _base => '${AppConfig.baseUrl}/v1/data-shares';
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Time-Zone': TimeZoneService.instance.timeZone,
      };

  Future<ShareResult<T>> _call<T>(Future<http.Response> Function() send, T Function(Object? data) parse, String fallback) async {
    try {
      final r = await send();
      Map<String, dynamic>? body;
      try {
        body = jsonDecode(r.body) as Map<String, dynamic>?;
      } catch (_) {}
      if (r.statusCode >= 200 && r.statusCode < 300 && body?['success'] != false) {
        return ShareResult(data: parse(body?['data']), message: body?['message'] as String?);
      }
      final msg = (body?['message'] as String?)?.trim();
      return ShareResult(error: msg == null || msg.isEmpty ? fallback : msg);
    } catch (e) {
      debugPrint('[DataShareService] $e');
      return ShareResult(error: fallback);
    }
  }

  Future<ShareResult<T>> _get<T>(String path, T Function(Object? data) parse, String fallback) =>
      _call(() => HttpLogger.get(Uri.parse('$_base$path'), headers: _headers, showErrorNotices: false), parse, fallback);

  Future<ShareResult<DataShare>> _post(String path, Object? body, String fallback) => _call(
        () => HttpLogger.post(Uri.parse('$_base$path'),
            headers: _headers, body: body == null ? null : jsonEncode(body), showErrorNotices: false),
        (d) => DataShare.fromJson(d as Map<String, dynamic>),
        fallback,
      );

  static List<Map<String, dynamic>> _list(Object? d) =>
      [for (final m in (d as List? ?? const []).whereType<Map>()) Map<String, dynamic>.from(m)];

  /// Entrenadores del atleta (de sus equipos) o, con [search] de 3+ letras, cualquiera.
  Future<ShareResult<List<SharePerson>>> coaches(String athleteId, {String? search}) {
    final q = (search ?? '').trim();
    final query = 'athleteId=$athleteId${q.length >= 3 ? '&search=${Uri.encodeQueryComponent(q)}' : ''}';
    return _get('/coaches?$query', (d) => _list(d).map(SharePerson.fromJson).toList(), 'teamInvitation.noPudieronCargarEntrenadores'.tr);
  }

  Future<ShareResult<List<ShareEvaluation>>> evaluations(String athleteId) => _get('/evaluations?athleteId=$athleteId',
      (d) => _list(d).map(ShareEvaluation.fromJson).toList(), 'dataShare.noPudieronCargarEvaluaciones'.tr);

  /// Compartir (entrenador o atleta). Con [request] el entrenador pide ver la información.
  Future<ShareResult<DataShare>> create({
    required String athleteId,
    String? recipientId,
    bool request = false,
    List<ShareScope> scopes = const [],
    bool byItems = false,
    int? durationDays,
    List<ShareEvaluation> items = const [],
    String? message,
  }) =>
      _post(
        '',
        {
          'athleteId': athleteId,
          if (recipientId != null) 'recipientCoachId': recipientId,
          'request': request,
          'scopes': [for (final s in scopes) s.api],
          'mode': byItems ? 'items' : 'period',
          if (!byItems && durationDays != null) 'durationDays': durationDays,
          if (byItems) 'items': [for (final i in items) i.toRef()],
          if ((message ?? '').trim().isNotEmpty) 'message': message!.trim(),
        },
        request ? 'dataShare.noPudoEnviarSolicitud'.tr : 'dataShare.noPudoCompartir'.tr,
      );

  Future<ShareResult<MyDataShares>> mine() =>
      _get('/mine', (d) => MyDataShares.fromJson(d as Map<String, dynamic>), 'dataShare.noPudoCargarInformacion'.tr);

  Future<ShareResult<DataShare>> approve(String id) => _post('/$id/approve', null, 'dataShare.noPudoAprobar'.tr);
  Future<ShareResult<DataShare>> reject(String id) => _post('/$id/reject', null, 'dataShare.noPudoRechazar'.tr);
  Future<ShareResult<DataShare>> revoke(String id) => _post('/$id/revoke', null, 'dataShare.noPudoQuitarAcceso'.tr);

  Future<ShareResult<List<SharedAthlete>>> sharedWithMe() => _get('/shared-with-me',
      (d) => _list(d).map(SharedAthlete.fromJson).toList(), 'dataShare.noPudoCargarLo'.tr);

  Future<ShareResult<SharedAthlete>> sharedAthlete(String athleteId) => _get('/shared-with-me/$athleteId',
      (d) => SharedAthlete.fromJson(d as Map<String, dynamic>), 'dataShare.noPudoCargarInformacion2'.tr);

  Future<ShareResult<(ShareEvaluation, List<ShareThrow>)>> sharedEvaluation(String athleteId, ShareEvaluation e) => _get(
        '/shared-with-me/$athleteId/evaluations/${e.kind}/${e.id}',
        (d) {
          final m = d as Map<String, dynamic>;
          return (
            ShareEvaluation.fromJson(Map<String, dynamic>.from(m['summary'] as Map)),
            _list(m['throws']).map(ShareThrow.fromJson).toList(),
          );
        },
        'teamMembership.noPudoCargarEvaluacion'.tr,
      );
}
