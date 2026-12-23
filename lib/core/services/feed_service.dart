import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/community_about.dart';
import '../../data/models/feed.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class FeedResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const FeedResult({this.data, this.error, this.message});
  bool get ok => error == null && data != null;
}

/// Comunidad: `/api/v1/feed`.
class FeedService {
  FeedService._();
  static final FeedService instance = FeedService._();

  String get _base => '${AppConfig.baseUrl}/v1/feed';
  static const _json = {'Content-Type': 'application/json'};

  Future<FeedResult<FeedPage>> feed({
    FeedFilter filter = FeedFilter.all,
    String? authorId,
    String? teamId,
    DateTime? before,
    int limit = 15,
    String? tag,
  }) {
    final q = <String, String>{
      'filter': authorId != null || tag != null ? 'all' : filter.key,
      'limit': '$limit',
      if (tag != null) 'tag': tag,
      if (authorId != null) 'authorId': authorId,
      if (teamId != null) 'teamId': teamId,
      if (before != null) 'before': before.toUtc().toIso8601String(),
    };
    return _call(
      () => HttpLogger.get(Uri.parse(_base).replace(queryParameters: q), showErrorNotices: false),
      (d) => FeedPage.fromJson(d as Map<String, dynamic>),
      'feed.noPudoCargarComunidad'.tr,
    );
  }

  Future<FeedResult<FeedPost>> post(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/posts/$id'), showErrorNotices: false),
        (d) => FeedPost.fromJson(d as Map<String, dynamic>),
        'feed.noPudoCargarPublicacion'.tr,
      );

  Future<FeedResult<FeedComposeOptions>> composeOptions() => _call(
        () => HttpLogger.get(Uri.parse('$_base/compose-options'), showErrorNotices: false),
        (d) => FeedComposeOptions.fromJson(d as Map<String, dynamic>),
        'feed.noPudieronCargarTus'.tr,
      );

  Future<FeedResult<FeedPost>> create({
    required String text,
    required FeedAudience audience,
    String? teamId,
    List<String> images = const [],
    List<String> mentions = const [],
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse('$_base/posts'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'text': text,
              'audience': audience.key,
              'teamId': teamId,
              'images': images,
              if (mentions.isNotEmpty) 'mentions': mentions,
            })),
        (d) => FeedPost.fromJson(d as Map<String, dynamic>),
        'feed.noPudoPublicar'.tr,
      );

  Future<FeedResult<FeedPost>> update(
    String id, {
    String? text,
    FeedAudience? audience,
    String? teamId,
    List<String> mentions = const [],
  }) =>
      _call(
        () => HttpLogger.put(Uri.parse('$_base/posts/$id'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'text': text,
              'audience': audience?.key,
              'teamId': teamId,
              if (mentions.isNotEmpty) 'mentions': mentions,
            })),
        (d) => FeedPost.fromJson(d as Map<String, dynamic>),
        'feed.noPudoGuardarPublicacion'.tr,
      );

  Future<FeedResult<bool>> delete(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/posts/$id'), showErrorNotices: false),
        (_) => true,
        'feed.noPudoBorrarPublicacion'.tr,
      );

  Future<FeedResult<FeedReactResult>> react(String id, FeedReaction? reaction) => _call(
        () => HttpLogger.post(Uri.parse('$_base/posts/$id/reaction'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'kind': reaction?.key})),
        (d) => FeedReactResult.fromJson(d as Map<String, dynamic>),
        'feed.noPudoGuardarTu'.tr,
      );

  Future<FeedResult<List<FeedComment>>> comments(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_base/posts/$id/comments'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(FeedComment.fromJson).toList(),
        'feed.noPudieronCargarComentarios'.tr,
      );

  /// Comenta la publicación o, con [parentId], responde a un comentario.
  Future<FeedResult<FeedComment>> comment(
    String id,
    String text, {
    String? parentId,
    List<String> mentions = const [],
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse('$_base/posts/$id/comments'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'text': text,
              'parentCommentId': parentId,
              if (mentions.isNotEmpty) 'mentions': mentions,
            })),
        (d) => FeedComment.fromJson(d as Map<String, dynamic>),
        'feed.noPudoEnviarComentario'.tr,
      );

  Future<FeedResult<bool>> deleteComment(String commentId) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/comments/$commentId'), showErrorNotices: false),
        (_) => true,
        'feed.noPudoBorrarComentario'.tr,
      );

  Future<FeedResult<FeedReactResult>> reactComment(String commentId, FeedReaction? reaction) => _call(
        () => HttpLogger.post(Uri.parse('$_base/comments/$commentId/reaction'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'kind': reaction?.key})),
        (d) => FeedReactResult.fromJson(d as Map<String, dynamic>),
        'feed.noPudoGuardarTu'.tr,
      );

  Future<FeedResult<bool>> report(String id, String reason, String? details) => _call(
        () => HttpLogger.post(Uri.parse('$_base/posts/$id/report'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'reason': reason, 'details': details})),
        (_) => true,
        'feed.noPudoEnviarReporte'.tr,
      );

  Future<FeedResult<bool>> reportComment(String commentId, String reason, String? details) => _call(
        () => HttpLogger.post(Uri.parse('$_base/comments/$commentId/report'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'reason': reason, 'details': details})),
        (_) => true,
        'feed.noPudoEnviarReporte'.tr,
      );

  /// Guarda o quita de guardados. Devuelve si quedó guardada.
  Future<FeedResult<bool>> save(String id, bool save) => _call(
        () => save
            ? HttpLogger.post(Uri.parse('$_base/posts/$id/save'), headers: _json, showErrorNotices: false)
            : HttpLogger.delete(Uri.parse('$_base/posts/$id/save'), showErrorNotices: false),
        (d) => d == true,
        save ? 'feed.noPudoGuardarPublicacion'.tr : 'feed.noPudoQuitarGuardados'.tr,
      );

  /// Bloquea o desbloquea. Devuelve si quedó bloqueado.
  Future<FeedResult<bool>> block(String userId, bool block) => _call(
        () => block
            ? HttpLogger.post(Uri.parse('$_base/users/$userId/block'), headers: _json, showErrorNotices: false)
            : HttpLogger.delete(Uri.parse('$_base/users/$userId/block'), showErrorNotices: false),
        (d) => d == true,
        block ? 'feed.noPudoBloquear'.tr : 'feed.noPudoDesbloquear'.tr,
      );

  Future<FeedResult<List<FeedBlocked>>> blocked() => _call(
        () => HttpLogger.get(Uri.parse('$_base/blocks'), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(FeedBlocked.fromJson).toList(),
        'feed.noPudoCargarLista'.tr,
      );

  /// Sin [query]: etiquetas de la semana. Con [query]: las que empiezan así
  /// (o solo esa, con [exact]).
  Future<FeedResult<List<FeedTag>>> tags({String? query, bool exact = false}) => _call(
        () => HttpLogger.get(
            Uri.parse('$_base/tags').replace(queryParameters: {
              if ((query ?? '').trim().isNotEmpty) 'q': query!.trim(),
              if (exact) 'exact': 'true',
            }),
            showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(FeedTag.fromJson).toList(),
        'feed.noPudieronCargarEtiquetas'.tr,
      );

  /// Personas para mencionar con @.
  Future<FeedResult<List<FeedPerson>>> mentionSuggestions(String query) => _call(
        () => HttpLogger.get(
            Uri.parse('$_base/mention-suggestions').replace(queryParameters: {'q': query.trim()}),
            showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(FeedPerson.fromJson).toList(),
        'feed.noPudoBuscar'.tr,
      );

  /// Etiquetas, personas y publicaciones. Con [posts] en false solo trae
  /// etiquetas y personas (para sugerir mientras se escribe).
  Future<FeedResult<FeedSearchResult>> search(String query, {DateTime? before, int limit = 15, bool posts = true}) =>
      _call(
        () => HttpLogger.get(
            Uri.parse('$_base/search').replace(queryParameters: {
              'q': query.trim(),
              'limit': '$limit',
              if (before != null) 'before': before.toUtc().toIso8601String(),
              if (!posts) 'posts': 'false',
            }),
            showErrorNotices: false),
        (d) => FeedSearchResult.fromJson(d as Map<String, dynamic>),
        'feed.noPudoBuscar'.tr,
      );

  Future<FeedResult<FeedProfile>> profile(String userId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/users/$userId'), showErrorNotices: false),
        (d) => FeedProfile.fromJson(d as Map<String, dynamic>),
        'feed.noPudoCargarPerfil'.tr,
      );

  // ── Perfil: presentación, logros y experiencia ──

  Future<FeedResult<CommunityAbout>> about(String userId) => _call(
        () => HttpLogger.get(Uri.parse('$_base/users/$userId/about'), showErrorNotices: false),
        (d) => CommunityAbout.fromJson(d as Map<String, dynamic>),
        'feed.noPudoCargarPerfil'.tr,
      );

  Future<FeedResult<CommunityAbout>> saveIntro(CommunityIntro intro, ProfileVisibility visibility) => _call(
        () => HttpLogger.put(Uri.parse('$_base/me/about'),
            headers: _json, body: jsonEncode(intro.toJson(visibility)), showErrorNotices: false),
        (d) => CommunityAbout.fromJson(d as Map<String, dynamic>),
        'feed.noPudoGuardarPresentacion'.tr,
      );

  Future<FeedResult<CommunityAbout>> saveItem(CommunityItem item) => _call(
        () => item.id.isEmpty
            ? HttpLogger.post(Uri.parse('$_base/me/about/items'),
                headers: _json, body: jsonEncode(item.toJson()), showErrorNotices: false)
            : HttpLogger.put(Uri.parse('$_base/me/about/items/${item.id}'),
                headers: _json, body: jsonEncode(item.toJson()), showErrorNotices: false),
        (d) => CommunityAbout.fromJson(d as Map<String, dynamic>),
        'pf.noGuardado'.tr,
      );

  Future<FeedResult<CommunityAbout>> setAthletesVisibility(ProfileVisibility v) => _call(
        () => HttpLogger.put(Uri.parse('$_base/me/about/athletes'),
            headers: _json, body: jsonEncode({'visibility': v.key}), showErrorNotices: false),
        (d) => CommunityAbout.fromJson(d as Map<String, dynamic>),
        'pf.noGuardado'.tr,
      );

  Future<FeedResult<CommunityAbout>> showAthleteAchievement(String achievementId, bool show) => _call(
        () => HttpLogger.put(Uri.parse('$_base/me/about/athletes/$achievementId'),
            headers: _json, body: jsonEncode({'show': show}), showErrorNotices: false),
        (d) => CommunityAbout.fromJson(d as Map<String, dynamic>),
        'pf.noGuardado'.tr,
      );

  Future<FeedResult<CommunityAbout>> deleteItem(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/me/about/items/$id'), showErrorNotices: false),
        (d) => CommunityAbout.fromJson(d as Map<String, dynamic>),
        'feed.noPudoEliminar'.tr,
      );

  Future<FeedResult<FeedProfile>> follow(String userId, bool follow) => _call(
        () => follow
            ? HttpLogger.post(Uri.parse('$_base/users/$userId/follow'), headers: _json, showErrorNotices: false)
            : HttpLogger.delete(Uri.parse('$_base/users/$userId/follow'), showErrorNotices: false),
        (d) => FeedProfile.fromJson(d as Map<String, dynamic>),
        follow ? 'feed.noPudoSeguir'.tr : 'feed.noPudoDejarSeguir'.tr,
      );

  Future<FeedResult<List<FeedPerson>>> people({String? query}) => _call(
        () => HttpLogger.get(
            Uri.parse('$_base/people').replace(queryParameters: (query ?? '').trim().isEmpty ? null : {'q': query!.trim()}),
            showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(FeedPerson.fromJson).toList(),
        'feed.noPudoBuscar'.tr,
      );

  Future<FeedResult<List<FeedPerson>>> followList(String userId, {required bool followers}) => _call(
        () => HttpLogger.get(Uri.parse('$_base/users/$userId/${followers ? 'followers' : 'following'}'),
            showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(FeedPerson.fromJson).toList(),
        'feed.noPudoCargarLista'.tr,
      );

  Future<FeedResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return FeedResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return FeedResult(error: 'feed.servidorAunNoTiene'.tr);
      }
      return FeedResult(error: message ?? fallback);
    } catch (_) {
      return FeedResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
