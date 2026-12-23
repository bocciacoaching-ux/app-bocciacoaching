/// Entrenamiento teórico sobre el reglamento World Boccia: banco de preguntas,
/// cuestionarios del entrenador, intentos del atleta y su calificación.
library;

import 'package:get/get.dart';

String _s(Object? v) => v?.toString() ?? '';
double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
DateTime? _date(Object? v) => v == null ? null : DateTime.tryParse(v.toString())?.toLocal();
List<Map<String, dynamic>> _list(Object? v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

/// Tipos de pregunta.
enum QuestionType {
  single('single'),
  trueFalse('truefalse'),
  multiple('multiple'),
  open('open');

  final String key;
  const QuestionType(this.key);

  /// Nombre en el idioma de la app.
  String get label => 'qtype.$key'.tr;

  static QuestionType parse(String? k) =>
      QuestionType.values.firstWhere((t) => t.key == k, orElse: () => QuestionType.single);
}

class QuestionOption {
  String id;
  String text;
  bool correct;
  QuestionOption({required this.id, required this.text, this.correct = false});

  factory QuestionOption.fromJson(Map<String, dynamic> j) =>
      QuestionOption(id: _s(j['id']), text: _s(j['text']), correct: j['correct'] == true);

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'correct': correct};

  QuestionOption copy() => QuestionOption(id: id, text: text, correct: correct);

  static List<QuestionOption> trueFalse(bool isTrue) => [
        QuestionOption(id: 'v', text: 'quizEditor.verdadero'.tr, correct: isTrue),
        QuestionOption(id: 'f', text: 'quizEditor.falso'.tr, correct: !isTrue),
      ];
}

/// Pregunta del banco (oficial del reglamento o propia del entrenador).
class BankQuestion {
  final String id;
  final bool official;
  final QuestionType type;
  final String topic;
  final int difficulty;
  final String? ruleRef;
  final String text;
  final List<QuestionOption> options;
  final String? explanation;

  const BankQuestion({
    required this.id,
    required this.official,
    required this.type,
    required this.topic,
    required this.difficulty,
    required this.ruleRef,
    required this.text,
    required this.options,
    required this.explanation,
  });

  factory BankQuestion.fromJson(Map<String, dynamic> j) => BankQuestion(
        id: _s(j['id']),
        official: _s(j['source']) != 'mine',
        type: QuestionType.parse(j['type']?.toString()),
        topic: _s(j['topic']),
        difficulty: _i(j['difficulty']).clamp(1, 3),
        ruleRef: j['ruleRef']?.toString(),
        text: _s(j['text']),
        options: _list(j['options']).map(QuestionOption.fromJson).toList(),
        explanation: j['explanation']?.toString(),
      );

  /// Copia editable para meterla en un cuestionario.
  QuizItem toItem() => QuizItem(
        sourceId: id,
        type: type,
        topic: topic,
        ruleRef: ruleRef,
        text: text,
        options: options.map((o) => o.copy()).toList(),
        explanation: explanation,
        points: type == QuestionType.open ? 2 : 1,
      );
}

class QuestionBank {
  final List<String> topics;
  final List<BankQuestion> questions;
  const QuestionBank({this.topics = const [], this.questions = const []});

  factory QuestionBank.fromJson(Map<String, dynamic> j) => QuestionBank(
        topics: (j['topics'] as List? ?? const []).map((e) => e.toString()).toList(),
        questions: _list(j['questions']).map(BankQuestion.fromJson).toList(),
      );
}

/// Pregunta dentro de un cuestionario (editable).
class QuizItem {
  String? itemId;
  String? sourceId;
  QuestionType type;
  String? topic;
  String? ruleRef;
  String text;
  List<QuestionOption> options;
  String? explanation;
  double points;

  QuizItem({
    this.itemId,
    this.sourceId,
    required this.type,
    this.topic,
    this.ruleRef,
    required this.text,
    required this.options,
    this.explanation,
    this.points = 1,
  });

  bool get official => (sourceId ?? '').startsWith('wb-');

  factory QuizItem.fromJson(Map<String, dynamic> j) => QuizItem(
        itemId: j['itemId']?.toString(),
        sourceId: j['sourceId']?.toString(),
        type: QuestionType.parse(j['type']?.toString()),
        topic: j['topic']?.toString(),
        ruleRef: j['ruleRef']?.toString(),
        text: _s(j['text']),
        options: _list(j['options']).map(QuestionOption.fromJson).toList(),
        explanation: j['explanation']?.toString(),
        points: _d(j['points']) == 0 ? 1 : _d(j['points']),
      );

  Map<String, dynamic> toJson() => {
        'itemId': itemId,
        'sourceId': sourceId,
        'type': type.key,
        'topic': topic,
        'ruleRef': ruleRef,
        'text': text,
        'options': options.map((o) => o.toJson()).toList(),
        'explanation': explanation,
        'points': points,
      };

  QuizItem copy() => QuizItem(
        itemId: itemId,
        sourceId: sourceId,
        type: type,
        topic: topic,
        ruleRef: ruleRef,
        text: text,
        options: options.map((o) => o.copy()).toList(),
        explanation: explanation,
        points: points,
      );
}

class QuizSummary {
  final String id;
  final String title;
  final String? description;
  final int questions;
  final double maxScore;
  final int passPercent;
  final int attempts;
  final double? averagePercent;
  final int pendingReview;
  final int usedInSessions;
  final DateTime? updatedAt;

  const QuizSummary({
    required this.id,
    required this.title,
    this.description,
    this.questions = 0,
    this.maxScore = 0,
    this.passPercent = 70,
    this.attempts = 0,
    this.averagePercent,
    this.pendingReview = 0,
    this.usedInSessions = 0,
    this.updatedAt,
  });

  factory QuizSummary.fromJson(Map<String, dynamic> j) => QuizSummary(
        id: _s(j['quizId']),
        title: _s(j['title']),
        description: j['description']?.toString(),
        questions: _i(j['questions']),
        maxScore: _d(j['maxScore']),
        passPercent: _i(j['passPercent']),
        attempts: _i(j['attempts']),
        averagePercent: j['averagePercent'] == null ? null : _d(j['averagePercent']),
        pendingReview: _i(j['pendingReview']),
        usedInSessions: _i(j['usedInSessions']),
        updatedAt: _date(j['updatedAt']),
      );
}

class Quiz {
  String? id;
  String title;
  String? description;
  String? teamId;
  int passPercent;
  bool shuffleQuestions;
  bool shuffleOptions;
  int attempts;
  List<QuizItem> items;

  Quiz({
    this.id,
    this.title = '',
    this.description,
    this.teamId,
    this.passPercent = 70,
    this.shuffleQuestions = false,
    this.shuffleOptions = false,
    this.attempts = 0,
    List<QuizItem>? items,
  }) : items = items ?? [];

  double get maxScore => items.fold(0, (a, i) => a + i.points);

  factory Quiz.fromJson(Map<String, dynamic> j) => Quiz(
        id: j['quizId']?.toString(),
        title: _s(j['title']),
        description: j['description']?.toString(),
        teamId: j['teamId']?.toString(),
        passPercent: _i(j['passPercent']),
        shuffleQuestions: j['shuffleQuestions'] == true,
        shuffleOptions: j['shuffleOptions'] == true,
        attempts: _i(j['attempts']),
        items: _list(j['items']).map(QuizItem.fromJson).toList(),
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'teamId': teamId,
        'passPercent': passPercent,
        'shuffleQuestions': shuffleQuestions,
        'shuffleOptions': shuffleOptions,
        'items': items.map((i) => i.toJson()).toList(),
      };
}

/// Respuesta corregida de una pregunta.
class AnswerResult {
  final String itemId;
  final int order;
  final QuestionType type;
  final String text;
  final String? ruleRef;
  final List<QuestionOption> options;
  final List<String> selected;
  final String? textAnswer;
  final bool? correct;
  final double? points;
  final double maxPoints;
  final String? explanation;
  final String? feedback;

  const AnswerResult({
    required this.itemId,
    required this.order,
    required this.type,
    required this.text,
    this.ruleRef,
    this.options = const [],
    this.selected = const [],
    this.textAnswer,
    this.correct,
    this.points,
    this.maxPoints = 1,
    this.explanation,
    this.feedback,
  });

  bool get pending => type == QuestionType.open && points == null;

  factory AnswerResult.fromJson(Map<String, dynamic> j) => AnswerResult(
        itemId: _s(j['itemId']),
        order: _i(j['order']),
        type: QuestionType.parse(j['type']?.toString()),
        text: _s(j['text']),
        ruleRef: j['ruleRef']?.toString(),
        options: _list(j['options']).map(QuestionOption.fromJson).toList(),
        selected: (j['selected'] as List? ?? const []).map((e) => e.toString()).toList(),
        textAnswer: j['textAnswer']?.toString(),
        correct: j['correct'] is bool ? j['correct'] as bool : null,
        points: j['points'] == null ? null : _d(j['points']),
        maxPoints: _d(j['maxPoints']),
        explanation: j['explanation']?.toString(),
        feedback: j['feedback']?.toString(),
      );
}

class QuizAttempt {
  final String id;
  final String quizId;
  final String quizTitle;
  final String athleteId;
  final String? athleteName;
  final DateTime? submittedAt;
  final double score;
  final double maxScore;
  final double percent;
  final int passPercent;
  final bool passed;

  /// submitted | pending_review | graded
  final String status;
  final List<AnswerResult> answers;

  const QuizAttempt({
    required this.id,
    required this.quizId,
    required this.quizTitle,
    required this.athleteId,
    this.athleteName,
    this.submittedAt,
    this.score = 0,
    this.maxScore = 0,
    this.percent = 0,
    this.passPercent = 70,
    this.passed = false,
    this.status = 'submitted',
    this.answers = const [],
  });

  bool get pendingReview => status == 'pending_review';

  factory QuizAttempt.fromJson(Map<String, dynamic> j) => QuizAttempt(
        id: _s(j['attemptId']),
        quizId: _s(j['quizId']),
        quizTitle: _s(j['quizTitle']),
        athleteId: _s(j['athleteId']),
        athleteName: j['athleteName']?.toString(),
        submittedAt: _date(j['submittedAt']),
        score: _d(j['score']),
        maxScore: _d(j['maxScore']),
        percent: _d(j['percent']),
        passPercent: _i(j['passPercent']),
        passed: j['passed'] == true,
        status: _s(j['status']).isEmpty ? 'submitted' : _s(j['status']),
        answers: _list(j['answers']).map(AnswerResult.fromJson).toList(),
      );
}

/// Cuestionario para responder (sin respuestas correctas).
class TakeQuiz {
  final String quizId;
  final String partId;
  final String title;
  final String? description;
  final int passPercent;
  final double maxScore;
  final List<QuizItem> items;
  final QuizAttempt? attempt;

  const TakeQuiz({
    required this.quizId,
    required this.partId,
    required this.title,
    this.description,
    this.passPercent = 70,
    this.maxScore = 0,
    this.items = const [],
    this.attempt,
  });

  factory TakeQuiz.fromJson(Map<String, dynamic> j) => TakeQuiz(
        quizId: _s(j['quizId']),
        partId: _s(j['sessionPartId']),
        title: _s(j['title']),
        description: j['description']?.toString(),
        passPercent: _i(j['passPercent']),
        maxScore: _d(j['maxScore']),
        items: _list(j['items']).map(QuizItem.fromJson).toList(),
        attempt: j['attempt'] is Map<String, dynamic> ? QuizAttempt.fromJson(j['attempt'] as Map<String, dynamic>) : null,
      );
}

/// "3", "2,5".
String formatPoints(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ',');
