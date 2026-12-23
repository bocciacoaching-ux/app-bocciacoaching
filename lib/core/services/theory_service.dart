import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/theory.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class TheoryResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const TheoryResult({this.data, this.error, this.message});
  bool get ok => error == null;
}

/// Entrenamiento teórico: banco del reglamento, cuestionarios, bloque teórico
/// en sesiones, resultados y respuestas del atleta.
class TheoryService {
  TheoryService._();
  static final TheoryService instance = TheoryService._();

  String get _v1 => '${AppConfig.baseUrl}/v1';
  static const _json = {'Content-Type': 'application/json'};

  // ── Banco ────────────────────────────────────────────────────────

  Future<TheoryResult<QuestionBank>> bank({String? topic, String? type, String? search, String source = 'all'}) {
    final q = {
      'source': source,
      if (topic != null) 'topic': topic,
      if (type != null) 'type': type,
      if ((search ?? '').trim().isNotEmpty) 'search': search!.trim(),
    };
    return _call(
      () => HttpLogger.get(Uri.parse('$_v1/rule-questions').replace(queryParameters: q), headers: _json, showErrorNotices: false),
      (d) => QuestionBank.fromJson(d as Map<String, dynamic>),
      'theory.noPudoCargarBanco'.tr,
    );
  }

  Future<TheoryResult<BankQuestion>> saveQuestion(QuizItem q, {String? id}) {
    final body = jsonEncode({
      'type': q.type.key,
      'topic': q.topic ?? 'theory.misPreguntas'.tr,
      'difficulty': 2,
      'ruleRef': q.ruleRef,
      'text': q.text,
      'options': q.options.map((o) => o.toJson()).toList(),
      'explanation': q.explanation,
    });
    return _call(
      () => id == null
          ? HttpLogger.post(Uri.parse('$_v1/rule-questions'), headers: _json, body: body, showErrorNotices: false)
          : HttpLogger.put(Uri.parse('$_v1/rule-questions/$id'), headers: _json, body: body, showErrorNotices: false),
      (d) => BankQuestion.fromJson(d as Map<String, dynamic>),
      'theory.noPudoGuardarPregunta'.tr,
    );
  }

  Future<TheoryResult<bool>> deleteQuestion(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_v1/rule-questions/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'theory.noPudoBorrarPregunta'.tr,
      );

  // ── Cuestionarios ────────────────────────────────────────────────

  Future<TheoryResult<List<QuizSummary>>> quizzes({String? teamId}) => _call(
        () => HttpLogger.get(
          Uri.parse('$_v1/quizzes').replace(queryParameters: {if (teamId != null) 'teamId': teamId}),
          headers: _json,
          showErrorNotices: false,
        ),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(QuizSummary.fromJson).toList(),
        'theory.noPudieronCargarCuestionarios'.tr,
      );

  Future<TheoryResult<Quiz>> quiz(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_v1/quizzes/$id'), headers: _json, showErrorNotices: false),
        (d) => Quiz.fromJson(d as Map<String, dynamic>),
        'bn.errorCuestionario'.tr,
      );

  Future<TheoryResult<Quiz>> saveQuiz(Quiz quiz) => _call(
        () => quiz.id == null
            ? HttpLogger.post(Uri.parse('$_v1/quizzes'), headers: _json, body: jsonEncode(quiz.toJson()), showErrorNotices: false)
            : HttpLogger.put(Uri.parse('$_v1/quizzes/${quiz.id}'),
                headers: _json, body: jsonEncode(quiz.toJson()), showErrorNotices: false),
        (d) => Quiz.fromJson(d as Map<String, dynamic>),
        'theory.noPudoGuardarCuestionario'.tr,
      );

  Future<TheoryResult<bool>> deleteQuiz(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_v1/quizzes/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'theory.noPudoBorrarCuestionario'.tr,
      );

  Future<TheoryResult<Quiz>> generate({
    String? title,
    String? teamId,
    int count = 10,
    List<String> topics = const [],
    List<String> types = const [],
    int? difficulty,
    bool includeMine = true,
  }) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_v1/quizzes/generate'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({
            'title': title,
            'teamId': teamId,
            'count': count,
            'topics': topics,
            'types': types,
            'difficulty': difficulty,
            'includeMine': includeMine,
          }),
        ),
        (d) => Quiz.fromJson(d as Map<String, dynamic>),
        'theory.noPudoGenerarCuestionario'.tr,
      );

  /// Agrega un bloque teórico con el cuestionario a la sesión.
  Future<TheoryResult<bool>> attachToSession(String sessionId, String quizId, {String? name}) => _call(
        () => HttpLogger.post(
          Uri.parse('$_v1/training-sessions/$sessionId/theory-blocks'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({'quizId': quizId, 'name': name}),
        ),
        (_) => true,
        'theory.noPudoAgregarBloque'.tr,
      );

  // ── Resultados ───────────────────────────────────────────────────

  Future<TheoryResult<List<QuizAttempt>>> attempts(String quizId) => _call(
        () => HttpLogger.get(Uri.parse('$_v1/quizzes/$quizId/attempts'), headers: _json, showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(QuizAttempt.fromJson).toList(),
        'theory.noPudieronCargarResultados'.tr,
      );

  Future<TheoryResult<QuizAttempt>> attempt(String id) => _call(
        () => HttpLogger.get(Uri.parse('$_v1/quiz-attempts/$id'), headers: _json, showErrorNotices: false),
        (d) => QuizAttempt.fromJson(d as Map<String, dynamic>),
        'theory.noPudoCargarIntento'.tr,
      );

  Future<TheoryResult<QuizAttempt>> grade(String attemptId, List<({String itemId, double points, String? feedback})> grades) =>
      _call(
        () => HttpLogger.put(
          Uri.parse('$_v1/quiz-attempts/$attemptId/grade'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({
            'grades': [
              for (final g in grades) {'itemId': g.itemId, 'points': g.points, 'feedback': g.feedback},
            ],
          }),
        ),
        (d) => QuizAttempt.fromJson(d as Map<String, dynamic>),
        'liveTraining.noPudoGuardarCalificacion'.tr,
      );

  // ── Atleta ───────────────────────────────────────────────────────

  Future<TheoryResult<TakeQuiz>> take(String partId) => _call(
        () => HttpLogger.get(Uri.parse('$_v1/me/theory/parts/$partId'), headers: _json, showErrorNotices: false),
        (d) => TakeQuiz.fromJson(d as Map<String, dynamic>),
        'bn.errorCuestionario'.tr,
      );

  Future<TheoryResult<QuizAttempt>> submit(String partId, Map<String, ({List<String> selected, String? text})> answers) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_v1/me/theory/parts/$partId/submit'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({
            'answers': [
              for (final e in answers.entries) {'itemId': e.key, 'selected': e.value.selected, 'text': e.value.text},
            ],
          }),
        ),
        (d) => QuizAttempt.fromJson(d as Map<String, dynamic>),
        'theory.noPudieronEnviarTus'.tr,
      );

  Future<TheoryResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return TheoryResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return TheoryResult(error: 'theory.servidorAunNoTiene'.tr);
      }
      return TheoryResult(error: message ?? fallback);
    } catch (_) {
      return TheoryResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
