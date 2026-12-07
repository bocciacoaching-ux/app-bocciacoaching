import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/athlete.dart';
import '../models/force_test_config.dart';
import '../models/evaluation_throw.dart';
import '../models/statistics.dart';
import '../models/active_evaluation.dart';
import '../models/evaluation_hands.dart';
import '../../core/services/assess_strength_service.dart';

class ForceTestProvider extends ChangeNotifier {
  final AssessStrengthService _service = AssessStrengthService();
  
  String? _assessStrengthId;
  int _currentShotIndex = 0;
  List<Athlete> _selectedAthletes = [];
  List<EvaluationThrow> _completedThrows = [];
  List<ForceTestConfig> _testConfig = [];
  bool _isLoading = false;

  Offset? _currentSelection;
  int? _currentScore;
  final TextEditingController _observationsController = TextEditingController();

  // Cause chips state
  bool _causeDirection = false;
  bool _causeForce = false;
  bool _causeTrajectory = false;
  bool _causeCadence = false;
  
  // Evaluation metadata
  String _evaluationName = '';

  String? get assessStrengthId => _assessStrengthId;
  int get currentShotNumber => _currentShotIndex + 1;
  /// Total de lanzamientos: 36, o 72 con ambas manos.
  int get totalShots => _hands.totalSteps(_testConfig.length);
  List<Athlete> get selectedAthletes => _selectedAthletes;
  List<EvaluationThrow> get completedThrows => _completedThrows;
  bool get isLoading => _isLoading;
  
  Offset? get currentSelection => _currentSelection;
  int? get currentScore => _currentScore;
  TextEditingController get observationsController => _observationsController;

  // Cause chips getters
  bool get causeDirection => _causeDirection;
  bool get causeForce => _causeForce;
  bool get causeTrajectory => _causeTrajectory;
  bool get causeCadence => _causeCadence;
  
  // Evaluation name
  String get evaluationName => _evaluationName;

  String get currentAthleteName =>
      _selectedAthletes.isNotEmpty ? _selectedAthletes.first.name : '';
  
  /// Zona del lanzamiento actual (con ambas manos, cada zona se repite dos veces).
  ForceTestConfig? get currentShotConfig =>
      _testConfig.isNotEmpty && _hands.zoneOf(_currentShotIndex) < _testConfig.length
          ? _testConfig[_hands.zoneOf(_currentShotIndex)]
          : null;

  int? get previousBoxNumber =>
      _currentShotIndex > 0 ? _testConfig[_hands.zoneOf(_currentShotIndex - 1)].boxNumber : null;

  int? get nextBoxNumber => _currentShotIndex + 1 < totalShots
      ? _testConfig[_hands.zoneOf(_currentShotIndex + 1)].boxNumber
      : null;

  // ── Mano de la evaluación ─────────────────────────────────────────
  /// Una mano (derecha / izquierda) o ambas: con ambas, en cada zona se lanza
  /// primero con la derecha y luego con la izquierda (doble de lanzamientos).
  EvaluationHandSetup _hands = EvaluationHandSetup.rightOnly;
  EvaluationHandSetup get hands => _hands;

  /// Solo antes de iniciar la evaluación.
  void setHands(EvaluationHandSetup value) {
    _hands = value;
    notifyListeners();
  }

  /// Mano con la que se lanza ahora.
  String? get currentHand => _hands.handOf(_currentShotIndex);

  /// Zona actual (1..zoneCount) y número de zonas de la prueba.
  int get currentZoneNumber => _hands.zoneOf(_currentShotIndex) + 1;
  int get zoneCount => _testConfig.length;

  /// Guarda el lanzamiento del paso actual (reemplaza si se volvió atrás a corregirlo).
  void _storeThrow<T>(List<T> list, T value) {
    if (_currentShotIndex < list.length) {
      list[_currentShotIndex] = value;
    } else {
      list.add(value);
    }
  }


  bool get canGoNext {
    if (_currentScore == null) return false;
    if (_currentScore! <= 2) {
      // Basta con haber seleccionado al menos un chip de causa O haber escrito observación
      final hasChip = _causeDirection || _causeForce || _causeTrajectory || _causeCadence;
      final hasNote = _observationsController.text.trim().isNotEmpty;
      if (!hasChip && !hasNote) return false;
    }
    return true;
  }

  ForceTestProvider() {
    _loadConfig();
    _checkActiveEvaluation();
  }

  Future<void> _loadConfig() async {
    final String response = await rootBundle.loadString('assets/data/test.force.json');
    final data = await json.decode(response) as List;
    _testConfig = data.map((e) => ForceTestConfig.fromJson(e)).toList();
    notifyListeners();
  }

  Future<void> _checkActiveEvaluation() async {
    final prefs = await SharedPreferences.getInstance();
    _assessStrengthId = prefs.getString('assessStrengthId');
    notifyListeners();
  }

  /// Consulta la API para verificar si existe una evaluación activa
  /// para el equipo y coach dados.
  /// Retorna el [ActiveEvaluation] si existe, o `null` si no hay ninguna.
  Future<ActiveEvaluation?> checkForActiveEvaluation(String teamId, String coachId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _service.getActiveEvaluation(teamId, coachId);
      if (result != null &&
          result['success'] == true &&
          result['data'] != null) {
        final activeEval = ActiveEvaluation.fromJson(
          result['data'] as Map<String, dynamic>,
        );
        _isLoading = false;
        notifyListeners();
        return activeEval;
      }
    } catch (e) {
      // Si falla la verificación (p. ej. datos inesperados), se registra para
      // poder diagnosticarlo y se continúa sin evaluación activa.
      debugPrint('[ForceTestProvider] Error leyendo la evaluación activa: $e');
    }

    // Respaldo: versiones anteriores de la API solo devolvían la evaluación
    // activa del propio entrenador, aunque la creación se bloquea para todo
    // el equipo. Se busca una evaluación en estado "A" en el listado del
    // equipo y se cargan sus detalles.
    final fallback = await _findActiveInTeamEvaluations(teamId);

    _isLoading = false;
    notifyListeners();
    return fallback;
  }

  Future<ActiveEvaluation?> _findActiveInTeamEvaluations(String teamId) async {
    if (teamId.isEmpty) return null;
    try {
      final list = await _service.getTeamEvaluations(teamId);
      final data = list?['data'];
      if (data is! List) return null;
      final active = data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((e) => e['state']?.toString() == 'A')
          .toList()
        ..sort((a, b) => (b['createdAt']?.toString() ?? '')
            .compareTo(a['createdAt']?.toString() ?? ''));
      if (active.isEmpty) return null;

      final id = (active.first['assessStrengthId'] ?? active.first['id'])
          ?.toString();
      if (id == null || id.isEmpty) return null;

      final details = await _service.getEvaluationDetails(id);
      final d = details?['data'];
      final json = d is Map
          ? Map<String, dynamic>.from(d)
          : Map<String, dynamic>.from(active.first);
      return ActiveEvaluation.fromJson({
        ...json,
        'assessStrengthId': json['assessStrengthId'] ?? id,
        'state': 'A',
        'createdByCoachId': json['createdByCoachId'] ?? json['coachId'],
        'createdByCoachName': json['createdByCoachName'] ?? json['coachName'],
        'createdByCoachEmail':
            json['createdByCoachEmail'] ?? json['coachEmail'],
      });
    } catch (e) {
      debugPrint('[ForceTestProvider] Error buscando evaluación activa: $e');
      return null;
    }
  }

  /// Reanuda una evaluación activa existente: restaura el estado del provider
  /// con los datos de la evaluación activa (atletas, lanzamientos, índice actual).
  Future<void> resumeEvaluation(ActiveEvaluation activeEval) async {
    _isLoading = true;
    notifyListeners();

    _assessStrengthId = activeEval.assessStrengthId;
    _hands = activeEval.handSetup;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('assessStrengthId', _assessStrengthId!);

    // Restaurar atletas desde la evaluación activa
    _selectedAthletes = activeEval.athletes
        .map((a) => Athlete(id: a.athleteId, name: a.athleteName))
        .toList();

    // Restaurar lanzamientos completados
    _completedThrows = activeEval.throws
        .map((t) => EvaluationThrow(
              boxNumber: t.boxNumber,
              throwOrder: t.throwOrder,
              targetDistance: t.targetDistance,
              scoreObtained: t.scoreObtained.toInt(),
              observations: t.observations,
              status: t.status,
              athleteId: t.athleteId,
              assessStrengthId: activeEval.assessStrengthId,
              coordinateX: 0.0,
              coordinateY: 0.0,
              hand: t.hand,
            ))
        .toList()
      // Orden de la prueba: zona y, con ambas manos, derecha antes que izquierda.
      ..sort((a, b) => _hands
          .stepOf(a.throwOrder - 1, a.hand)
          .compareTo(_hands.stepOf(b.throwOrder - 1, b.hand)));

    // Posicionar el índice en el siguiente lanzamiento pendiente
    _currentShotIndex = _completedThrows.length < totalShots
        ? _completedThrows.length
        : totalShots - 1;

    _resetCurrentShotState();

    _isLoading = false;
    notifyListeners();
  }

  void setSelection(double x, double y, int score) {
    _currentSelection = Offset(x, y);
    _currentScore = score;
    notifyListeners();
  }

  void toggleCauseDirection() {
    _causeDirection = !_causeDirection;
    notifyListeners();
  }

  void toggleCauseForce() {
    _causeForce = !_causeForce;
    notifyListeners();
  }

  void toggleCauseTrajectory() {
    _causeTrajectory = !_causeTrajectory;
    notifyListeners();
  }

  void toggleCauseCadence() {
    _causeCadence = !_causeCadence;
    notifyListeners();
  }

  void addAthlete(Athlete athlete) {
    if (!_selectedAthletes.any((a) => a.id == athlete.id)) {
      _selectedAthletes.add(athlete);
      notifyListeners();
    }
  }

  void removeAthlete(String id) {
    _selectedAthletes.removeWhere((a) => a.id == id);
    notifyListeners();
  }

  /// Limpia todo el estado para comenzar una nueva evaluación desde cero.
  Future<void> resetForNewEvaluation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('assessStrengthId');
    _assessStrengthId = null;
    _currentShotIndex = 0;
    _selectedAthletes = [];
    _completedThrows = [];
    _hands = EvaluationHandSetup.rightOnly;
    _resetCurrentShotState();
  }

  /// Cancela la evaluación activa en la API y limpia el estado local.
  /// [assessStrengthId] es el ID de la evaluación a cancelar.
  /// [coachId] es el ID del coach que realiza la cancelación.
  /// [reason] es un mensaje opcional de motivo.
  Future<bool> cancelEvaluation({
    required String assessStrengthId,
    required String coachId,
    String? reason,
  }) async {
    final result = await _service.cancel(
      assessStrengthId: assessStrengthId,
      coachId: coachId,
      reason: reason,
    );
    await resetForNewEvaluation();
    return result != null;
  }

  Future<void> startNewEvaluation(String name, String teamId, String coachId) async {
    _isLoading = true;
    _evaluationName = name;
    notifyListeners();

    try {
      final result = await _service.addEvaluation(
        description: name,
        teamId: teamId,
        coachId: coachId,
        handMode: _hands.apiMode,
        hand: _hands.apiHand,
      );
      final id = result != null
          ? (result['data']?['assessStrengthId'])?.toString()
          : null;
      if (id == null || id.isEmpty) {
        // Antes se inventaba un id local "de demo": los lanzamientos no se
        // guardaban y, si ya habia una evaluacion activa, se perdia en
        // silencio. Ahora se informa el motivo.
        throw EvaluationStartException(
          (result?['message'] as String?) ??
              'No se pudo crear la evaluación. Revisa tu conexión e inténtalo de nuevo.',
        );
      }
      _assessStrengthId = id;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('assessStrengthId', _assessStrengthId!);
      
      // Attempt to add athletes but don't block if it fails in demo
      // Add athletes one by one using the new API signature
      for (final athleteId in _selectedAthletes.map((a) => a.id)) {
        await _service.addAthleteToEvaluation(
          coachId: coachId,
          athleteId: athleteId,
          assessStrengthId: _assessStrengthId!,
        );
      }
      
      _currentShotIndex = 0;
      _completedThrows = [];
      _resetCurrentShotState();
    } on EvaluationStartException {
      _isLoading = false;
      notifyListeners();
      rethrow;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      throw EvaluationStartException(
          'No se pudo crear la evaluación. Revisa tu conexión e inténtalo de nuevo.');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> nextShot() async {
    if (!canGoNext || currentShotConfig == null || _assessStrengthId == null) return;

    final evaluationThrow = EvaluationThrow(
      boxNumber: currentShotConfig!.boxNumber,
      throwOrder: currentShotConfig!.shotNumber,
      targetDistance: currentShotConfig!.targetDistance,
      scoreObtained: _currentScore!,
      observations: _observationsController.text,
      status: true,
      athleteId: _selectedAthletes.isNotEmpty ? _selectedAthletes.first.id : '',
      assessStrengthId: _assessStrengthId!,
      coordinateX: _currentSelection!.dx,
      coordinateY: _currentSelection!.dy,
      hand: currentHand,
    );

    _isLoading = true;
    notifyListeners();

    // En modo demo permitimos avanzar aunque falle el guardado en servidor
    await _service.addDetailsToEvaluation(
      boxNumber: evaluationThrow.boxNumber,
      throwOrder: evaluationThrow.throwOrder,
      targetDistance: evaluationThrow.targetDistance,
      scoreObtained: evaluationThrow.scoreObtained.toDouble(),
      observations: evaluationThrow.observations,
      status: evaluationThrow.status,
      athleteId: evaluationThrow.athleteId,
      assessStrengthId: evaluationThrow.assessStrengthId,
      coordinateX: evaluationThrow.coordinateX,
      coordinateY: evaluationThrow.coordinateY,
      hand: evaluationThrow.hand,
    );

    _storeThrow(_completedThrows, evaluationThrow);
    if (_currentShotIndex < totalShots - 1) {
      _currentShotIndex++;
      _resetCurrentShotState();
    } else {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('assessStrengthId');
      await prefs.setBool('onboarding.evaluationDone', true);
      _assessStrengthId = null;
    }

    _isLoading = false;
    notifyListeners();
  }

  void previousShot() {
    if (_currentShotIndex > 0) {
      _currentShotIndex--;
      // Load previous data if exists
      if (_completedThrows.length > _currentShotIndex) {
        final prevThrow = _completedThrows[_currentShotIndex];
        _currentSelection = Offset(prevThrow.coordinateX, prevThrow.coordinateY);
        _currentScore = prevThrow.scoreObtained;
        _observationsController.text = prevThrow.observations;
      } else {
        _resetCurrentShotState();
      }
      notifyListeners();
    }
  }

  void _resetCurrentShotState() {
    _currentSelection = null;
    _currentScore = null;
    _causeDirection = false;
    _causeForce = false;
    _causeTrajectory = false;
    _causeCadence = false;
    _observationsController.clear();
    notifyListeners();
  }

  Statistics get stats => _statsOf(_completedThrows);

  /// Estadísticas solo de la mano [hand] (evaluación simultánea con ambas manos).
  Statistics statsForHand(String hand) =>
      _statsOf(_completedThrows.where((t) => t.hand == hand).toList());

  /// Lanzamientos registrados con la mano [hand].
  int throwsForHand(String hand) => _completedThrows.where((t) => t.hand == hand).length;

  Statistics _statsOf(List<EvaluationThrow> throws) {
    int totalPoints = 0;
    int effectiveThrows = 0;
    int failedThrows = 0;
    
    DistanceStats short = DistanceStats(label: "Corta", hits: 0, total: 0, totalPoints: 0);
    DistanceStats medium = DistanceStats(label: "Media", hits: 0, total: 0, totalPoints: 0);
    DistanceStats long = DistanceStats(label: "Larga", hits: 0, total: 0, totalPoints: 0);
    
    List<int> distribution = List.filled(6, 0);
    List<double> blocks = List.filled(6, 0);
    List<int> blockCounts = List.filled(6, 0);

    for (var t in throws) {
      totalPoints += t.scoreObtained;
      if (t.scoreObtained >= 0 && t.scoreObtained <= 5) {
        distribution[t.scoreObtained]++;
      }
      
      bool isHit = t.scoreObtained >= 3;
      if (isHit) effectiveThrows++; else failedThrows++;

      int blockIdx = (t.throwOrder - 1) ~/ 6;
      if (blockIdx < 6) {
        blocks[blockIdx] += t.scoreObtained;
        blockCounts[blockIdx]++;
      }

      if (t.targetDistance <= 4.0) {
        short = _updateDistanceStats(short, t.scoreObtained);
      } else if (t.targetDistance <= 7.0) {
        medium = _updateDistanceStats(medium, t.scoreObtained);
      } else {
        long = _updateDistanceStats(long, t.scoreObtained);
      }
    }

    double genEff = throws.isEmpty ? 0 : (totalPoints / (throws.length * 5)) * 100;
    double precision = throws.isEmpty ? 0 : (effectiveThrows / throws.length) * 100;

    return Statistics(
      generalEffectiveness: genEff,
      precision: precision,
      effectiveThrows: effectiveThrows,
      failedThrows: failedThrows,
      shortStats: short,
      mediumStats: medium,
      longStats: long,
      scoreByBlock: List.generate(6, (i) => blockCounts[i] == 0 ? 0 : blocks[i] / blockCounts[i]),
      scoreDistribution: distribution,
      coordinates: throws.map((e) => {'x': e.coordinateX, 'y': e.coordinateY}).toList(),
      blockCounts: List.of(blockCounts),
      points: [
        for (final t in throws)
          ThrowPoint(
            order: t.throwOrder,
            distance: t.targetDistance,
            score: t.scoreObtained,
            x: t.coordinateX,
            y: t.coordinateY,
            hand: t.hand,
          ),
      ],
    );
  }

  DistanceStats _updateDistanceStats(DistanceStats current, int score) {
    return DistanceStats(
      label: current.label,
      hits: current.hits + (score >= 3 ? 1 : 0),
      total: current.total + 1,
      totalPoints: current.totalPoints + score,
    );
  }
}

/// No se pudo iniciar la evaluacion en el servidor (p. ej. ya hay una activa).
class EvaluationStartException implements Exception {
  final String message;
  const EvaluationStartException(this.message);

  @override
  String toString() => message;
}
