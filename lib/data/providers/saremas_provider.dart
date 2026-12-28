import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/athlete.dart';
import '../models/saremas_throw.dart';
import '../models/active_saremas_evaluation.dart';
import '../models/evaluation_hands.dart';
import '../models/saremas_plan.dart';
import '../models/saremas_salida.dart';
import '../../core/services/assess_saremas_service.dart';

/// Componente técnico fijo para cada lanzamiento SAREMAS+ (1-28).
/// Los 28 lanzamientos están organizados en 4 bloques de 7:
///   Bloque 1 (1-7):  Diagonal Roja
///   Bloque 2 (8-14): Diagonal Azul
///   Bloque 3 (15-21): Diagonal Roja
///   Bloque 4 (22-28): Diagonal Azul
const Map<int, String> kSaremasComponentPerThrow = {
  // ── Bloque 1 – Diagonal Roja ──────────────────────────────────────
  1: 'Salida',
  2: 'Romper',
  3: 'Arrimar',
  4: 'Empujar A',
  5: 'Sapito Ras',
  6: 'Montar',
  7: 'Penal',
  // ── Bloque 2 – Diagonal Azul ──────────────────────────────────────
  8: 'Romper',
  9: 'Arrimar',
  10: 'Empujar F',
  11: 'Romper AE',
  12: 'Apoyar',
  13: 'Empujar A',
  14: 'Penal',
  // ── Bloque 3 – Diagonal Roja ──────────────────────────────────────
  15: 'Romper',
  16: 'Arrimar',
  17: 'Empujar A',
  18: 'Empujar LA',
  19: 'Sapito AE',
  20: 'Arrimar',
  21: 'Penal',
  // ── Bloque 4 – Diagonal Azul ──────────────────────────────────────
  22: 'Salida',
  23: 'Romper',
  24: 'Arrimar',
  25: 'Empujar A',
  26: 'Arrima R Zona',
  27: 'Libre Entrega',
  28: 'Penal',
};

/// Provider que gestiona todo el estado de una evaluación SAREMAS+.
///
/// Son 28 lanzamientos organizados en 4 bloques de 7.
/// Diagonal alterna cada bloque: Roja → Azul → Roja → Azul.
class SaremasProvider extends ChangeNotifier {
  final AssessSaremasService _service = AssessSaremasService();

  // ── Configuración ─────────────────────────────────────────────────
  static const int throwsPerBlock = 7;

  // ── Prueba diseñada por el entrenador ─────────────────────────────
  SaremasTemplate _template = SaremasTemplate.standard();
  SaremasPlan _plan = SaremasPlan.standard();
  String? _templateName;

  SaremasTemplate get template => _template;
  SaremasPlan get plan => _plan;
  String get templateName => _templateName ?? _template.name;

  /// Lanzamientos de la prueba con una mano (28 en la estándar).
  int get planLength => _plan.length;

  /// Bloques de 7 lanzamientos.
  int get blockCount => (planLength + throwsPerBlock - 1) ~/ throwsPerBlock;

  /// Solo antes de iniciar la evaluación.
  void setTemplate(SaremasTemplate value) {
    _template = value;
    _plan = value.plan;
    _templateName = null;
    notifyListeners();
  }

  /// Descripción de los niveles 0-5 del componente actual.
  List<String> get currentRubric => _plan.rubricFor(_selectedComponent ?? '');

  // ── Estado de la evaluación ───────────────────────────────────────
  String? _saremasEvalId;
  int _currentThrowIndex = 0;
  bool _isLoading = false;
  String _evaluationName = '';

  List<Athlete> _selectedAthletes = [];
  List<SaremasThrow> _completedThrows = [];

  // ── Estado del lanzamiento actual ─────────────────────────────────
  int? _currentScore;
  String? _selectedComponent;
  final TextEditingController _observationsController = TextEditingController();

  // Failure tags
  bool _tagFuerza = false;
  bool _tagDireccion = false;
  bool _tagCadencia = false;
  bool _tagTrayectoria = false;

  // ── Datos de la cancha (componente "Salida") ──────────────────
  double? _whiteBallX;
  double? _whiteBallY;
  double? _colorBallX;
  double? _colorBallY;
  double? _estimatedDistance;
  double? _launchPointX;
  double? _launchPointY;
  double? _distanceToLaunchPoint;

  // ── Getters ───────────────────────────────────────────────────────
  String? get saremasEvalId => _saremasEvalId;

  /// Paso de la evaluación (1..totalShotsCount): con ambas manos cuenta los dos lanzamientos de cada zona.
  int get currentThrowNumber => _currentThrowIndex + 1;
  int get currentThrowIndex => _currentThrowIndex;

  /// 28 lanzamientos (56 solo en evaluaciones simultáneas anteriores).
  int get totalShotsCount => _hands.totalSteps(planLength);

  // ── Mano de la evaluación ─────────────────────────────────────────
  /// Una mano (derecha / izquierda) o ambas: con ambas, la mano se elige antes de
  /// cada lanzamiento. Las simultáneas anteriores (dos por zona) se pueden continuar.
  EvaluationHandSetup _hands = EvaluationHandSetup.rightOnly;
  EvaluationHandSetup get hands => _hands;

  /// Solo antes de iniciar la evaluación.
  void setHands(EvaluationHandSetup value) {
    _hands = value;
    notifyListeners();
  }

  /// Mano con la que se lanza ahora.
  String? get currentHand => _hands.choosesHand ? _throwHand : _hands.handOf(_currentThrowIndex);

  /// Mano elegida para el lanzamiento actual (solo si se elige en cada uno).
  String? _throwHand;

  /// Falta elegir la mano: hasta entonces no se puede calificar.
  bool get needsHand => _hands.choosesHand && _throwHand == null;

  void setThrowHand(String hand) {
    _throwHand = hand;
    notifyListeners();
  }

  /// ¿[t] es el lanzamiento actual? Si la mano se elige, basta el número: al
  /// corregirla se reemplaza el mismo lanzamiento.
  bool _isCurrent(SaremasThrow t) =>
      t.throwNumber == zoneThrowNumber && (_hands.choosesHand || t.hand == currentHand);

  /// Número del lanzamiento de la prueba SAREMAS+ (1-28): define componente y diagonal.
  int get zoneThrowNumber => _hands.zoneOf(_currentThrowIndex) + 1;
  bool get isLoading => _isLoading;
  String get evaluationName => _evaluationName;

  List<Athlete> get selectedAthletes => _selectedAthletes;
  List<SaremasThrow> get completedThrows => _completedThrows;

  int? get currentScore => _currentScore;
  String? get selectedComponent => _selectedComponent;
  TextEditingController get observationsController => _observationsController;

  bool get tagFuerza => _tagFuerza;
  bool get tagDireccion => _tagDireccion;
  bool get tagCadencia => _tagCadencia;
  bool get tagTrayectoria => _tagTrayectoria;

  double? get whiteBallX => _whiteBallX;
  double? get whiteBallY => _whiteBallY;
  double? get colorBallX => _colorBallX;
  double? get colorBallY => _colorBallY;
  double? get estimatedDistance => _estimatedDistance;
  double? get launchPointX => _launchPointX;
  double? get launchPointY => _launchPointY;
  double? get distanceToLaunchPoint => _distanceToLaunchPoint;

  /// Indica si el componente actual es "Salida".
  bool get isSalidaComponent =>
      _selectedComponent?.toLowerCase() == 'salida';

  String get currentAthleteName =>
      _selectedAthletes.isNotEmpty ? _selectedAthletes.first.name : '';

  /// Diagonal del bloque actual basada en el índice del lanzamiento.
  /// Bloque 0 (tiros 1-7): Roja
  /// Bloque 1 (tiros 8-14): Azul
  /// Bloque 2 (tiros 15-21): Roja
  /// Bloque 3 (tiros 22-28): Azul
  String get currentDiagonal => _plan.item(zoneThrowNumber)?.diagonal ?? 'Roja';

  /// Número de bloque actual (1-4).
  int get currentBlock => ((zoneThrowNumber - 1) ~/ throwsPerBlock) + 1;

  /// Progreso como fracción 0.0 – 1.0.
  double get progress => currentThrowNumber / totalShotsCount;

  /// Determina si se puede avanzar al siguiente lanzamiento.
  bool get canGoNext {
    if (needsHand || needsPosition || _currentScore == null) return false;
    // Si el puntaje es 0, 1 o 2 → observación obligatoria
    if (_currentScore! <= 2 && _observationsController.text.trim().isEmpty) {
      return false;
    }
    return true;
  }

  // ── Manejo de atletas ─────────────────────────────────────────────
  /// SAREMAS+ es individual: elegir un atleta reemplaza al anterior.
  void addAthlete(Athlete athlete) {
    _selectedAthletes = [athlete];
    notifyListeners();
  }

  void removeAthlete(String athleteId) {
    _selectedAthletes.removeWhere((a) => a.id == athleteId);
    notifyListeners();
  }

  // ── Iniciar evaluación ────────────────────────────────────────────
  Future<void> startNewEvaluation(
    String name,
    String teamId,
    String coachId,
  ) async {
    _isLoading = true;
    notifyListeners();

    try {
      // Crear evaluación en la API
      final result = await _service.addEvaluation(
        description: name,
        teamId: teamId,
        coachId: coachId,
        handMode: _hands.apiMode,
        hand: _hands.apiHand,
        templateId: _template.id,
        plan: _plan.toJson(),
      );
      final data = result?['data'];
      final id = data is Map ? (data['saremasEvaluationId'] ?? data['saremasEvalId'])?.toString() : null;

      // Sin id del servidor no se puede evaluar: los lanzamientos no se guardarían.
      if (id == null || id.isEmpty) {
        throw SaremasStartException(
          result?['message']?.toString() ?? 'saremas.noPudoCrearEvaluacion'.tr,
        );
      }
      _saremasEvalId = id;

      _evaluationName = name;

      // Registrar atletas en la API
      for (final athlete in _selectedAthletes) {
        await _service.addAthleteToEvaluation(
          coachId: coachId,
          athleteId: athlete.id,
          saremasEvalId: _saremasEvalId!,
        );
      }

      _currentThrowIndex = 0;
      _completedThrows = [];
      _positions.clear();
      _resetCurrentThrowState();
    } on SaremasStartException {
      _saremasEvalId = null;
      rethrow;
    } catch (_) {
      _saremasEvalId = null;
      throw SaremasStartException('saremas.noPudoCrearEvaluacion'.tr);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Consulta la API para verificar si existe una evaluación activa
  /// para el equipo y coach dados.
  Future<ActiveSaremasEvaluation?> checkForActiveEvaluation(
      String teamId, String coachId) async {
    _isLoading = true;
    notifyListeners();

    try {
      final activeEval = await _service.getActiveEvaluation(teamId, coachId);
      if (activeEval != null) {
        _isLoading = false;
        notifyListeners();
        return activeEval;
      }
    } catch (_) {
      // Si falla, continuamos sin evaluación activa
    }

    _isLoading = false;
    notifyListeners();
    return null;
  }

  /// Reanuda una evaluación activa existente.
  Future<void> resumeEvaluation(ActiveSaremasEvaluation activeEval) async {
    _isLoading = true;
    notifyListeners();

    _saremasEvalId = activeEval.saremasEvalId;
    _hands = activeEval.handSetup;
    _plan = activeEval.plan ?? SaremasPlan.standard();
    _templateName = activeEval.templateName;

    // Restaurar atletas
    _selectedAthletes = activeEval.athletes
        .map((a) => Athlete(id: a.athleteId, name: a.name ?? ''))
        .toList();

    // Restaurar lanzamientos completados
    _completedThrows = [];
    for (final athlete in activeEval.athletes) {
      for (final t in athlete.throws_) {
        _completedThrows.add(SaremasThrow(
          throwNumber: t.throwNumber,
          diagonal: t.diagonal ?? '',
          technicalComponent: t.technicalComponent ?? '',
          scoreObtained: t.scoreObtained,
          observations: t.observations ?? '',
          failureTags: t.failureTagsList,
          whiteBallX: t.whiteBallX,
          whiteBallY: t.whiteBallY,
          colorBallX: t.colorBallX,
          colorBallY: t.colorBallY,
          estimatedDistance: t.estimatedDistance,
          launchPointX: t.launchPointX,
          launchPointY: t.launchPointY,
          distanceToLaunchPoint: t.distanceToLaunchPoint,
          positionX: t.positionX,
          positionY: t.positionY,
          hand: t.hand,
        ));
      }
    }

    // Restaurar la posición de la cancha de cada grupo
    _positions.clear();
    for (final t in _completedThrows) {
      final group = _plan.positionGroup(t.throwNumber);
      if (group != null && t.positionX != null && t.positionY != null) {
        _positions[group] = Offset(t.positionX!, t.positionY!);
      }
    }

    // Posicionar en el siguiente tiro pendiente
    _currentThrowIndex = _completedThrows.length < totalShotsCount
        ? _completedThrows.length
        : totalShotsCount - 1;
    _resetCurrentThrowState();
    _loadExistingThrowIfAny();

    _isLoading = false;
    notifyListeners();
  }

  /// Cancela la evaluación activa vía API.
  Future<void> cancelEvaluation(String coachId, {String? reason}) async {
    if (_saremasEvalId == null) return;
    _isLoading = true;
    notifyListeners();

    try {
      await _service.cancel(
        saremasEvalId: _saremasEvalId!,
        coachId: coachId,
        reason: reason,
      );
    } catch (_) {
      // Continuar con reset local aunque falle la API
    }

    await resetForNewEvaluation();
    _isLoading = false;
    notifyListeners();
  }

  /// Finaliza la evaluación activa cambiando su estado vía API.
  Future<void> finalizeEvaluation(String teamId) async {
    if (_saremasEvalId == null) return;
    _isLoading = true;
    notifyListeners();

    try {
      await _service.updateState(
        saremasEvalId: _saremasEvalId!,
        evaluationDate: DateTime.now(),
        description: _evaluationName,
        teamId: teamId,
        state: 'Finalizado',
      );
    } catch (_) {
      // Continuamos aunque falle
    }

    _isLoading = false;
    notifyListeners();
  }

  // ── Resetear para nueva evaluación ────────────────────────────────
  Future<void> resetForNewEvaluation() async {
    _saremasEvalId = null;
    _currentThrowIndex = 0;
    _selectedAthletes = [];
    _completedThrows = [];
    _positions.clear();
    _evaluationName = '';
    _hands = EvaluationHandSetup.rightOnly;
    _template = SaremasTemplate.standard();
    _plan = _template.plan;
    _templateName = null;
    _resetCurrentThrowState();
    notifyListeners();
  }

  // ── Selección de puntaje ──────────────────────────────────────────
  void setScore(int score) {
    _currentScore = score;
    notifyListeners();
  }

  // ── Selección de componente técnico ───────────────────────────────
  void setComponent(String component) {
    _selectedComponent = component;
    notifyListeners();
  }

  // ── Toggle tags ───────────────────────────────────────────────────
  void toggleTagFuerza() {
    _tagFuerza = !_tagFuerza;
    notifyListeners();
  }

  void toggleTagDireccion() {
    _tagDireccion = !_tagDireccion;
    notifyListeners();
  }

  void toggleTagCadencia() {
    _tagCadencia = !_tagCadencia;
    notifyListeners();
  }

  void toggleTagTrayectoria() {
    _tagTrayectoria = !_tagTrayectoria;
    notifyListeners();
  }

  // ── Posición de la cancha (cada 6 lanzamientos) ───────────────────
  /// Posición marcada (metros) de cada grupo.
  final Map<int, Offset> _positions = {};

  /// Grupo del lanzamiento actual (null = penal, no usa posición).
  int? get positionGroup => _plan.positionGroup(zoneThrowNumber);
  Offset? get currentPosition => _positions[positionGroup];

  /// Hay que marcar la posición antes de lanzar. Un lanzamiento ya calificado
  /// (evaluaciones anteriores) se puede revisar sin ella.
  bool get needsPosition =>
      positionGroup != null && currentPosition == null && !_completedThrows.any(_isCurrent);

  void setCourtPosition(Offset meters) {
    final group = positionGroup;
    if (group == null) return;
    _positions[group] = meters;
    notifyListeners();
  }

  // ── Salida: la calificación sale de cómo quedaron las bolas ───────
  Offset? get whiteBall => _whiteBallX == null || _whiteBallY == null ? null : Offset(_whiteBallX!, _whiteBallY!);
  Offset? get colorBall => _colorBallX == null || _colorBallY == null ? null : Offset(_colorBallX!, _colorBallY!);

  SalidaResult? get salidaResult {
    final w = whiteBall, c = colorBall;
    if (!isSalidaComponent || w == null || c == null) return null;
    return SalidaResult.of(white: w, color: c, diagonal: currentDiagonal);
  }

  void placeWhiteBall(Offset meters) => _placeBalls(meters, colorBall);

  void placeColorBall(Offset meters) {
    final w = whiteBall;
    if (w != null) _placeBalls(w, meters);
  }

  void _placeBalls(Offset white, Offset? color) {
    final launch = boxPoint(ownBox(currentDiagonal));
    _whiteBallX = white.dx;
    _whiteBallY = white.dy;
    _launchPointX = launch.dx;
    _launchPointY = launch.dy;
    _distanceToLaunchPoint = (launch - white).distance;
    if (color != null) {
      final c = SalidaResult.separate(white, color);
      _colorBallX = c.dx;
      _colorBallY = c.dy;
    }
    final result = salidaResult;
    _estimatedDistance = result == null ? null : result.gapCm / 100;
    _currentScore = result?.score;
    notifyListeners();
  }

  // ── Navegación de tiros ───────────────────────────────────────────
  /// Guarda el lanzamiento y pasa al siguiente. Si el servidor no lo guardó,
  /// se queda en el mismo y devuelve el mensaje para mostrarlo (null = todo bien).
  /// Sin conexión queda en el teléfono y sí avanza.
  Future<String?> nextShot() async {
    if (!canGoNext || _isLoading) return null;

    // Construir tags de fallo
    final tags = <String>[];
    if (_tagFuerza) tags.add('Fuerza');
    if (_tagDireccion) tags.add('Dirección'); // valor que se guarda: no se traduce
    if (_tagCadencia) tags.add('Cadencia');
    if (_tagTrayectoria) tags.add('Trayectoria');

    final throwData = SaremasThrow(
      throwNumber: zoneThrowNumber,
      hand: currentHand,
      diagonal: currentDiagonal,
      technicalComponent: _selectedComponent!,
      scoreObtained: _currentScore!,
      observations: _observationsController.text.trim(),
      failureTags: tags,
      whiteBallX: _whiteBallX,
      whiteBallY: _whiteBallY,
      colorBallX: _colorBallX,
      colorBallY: _colorBallY,
      estimatedDistance: _estimatedDistance,
      launchPointX: _launchPointX,
      launchPointY: _launchPointY,
      distanceToLaunchPoint: _distanceToLaunchPoint,
      positionX: currentPosition?.dx,
      positionY: currentPosition?.dy,
    );

    _isLoading = true;
    notifyListeners();

    // Enviar detalle del tiro a la API
    if (_saremasEvalId != null) {
      Map<String, dynamic>? result;
      try {
        result = await _service.addDetailsToEvaluation(
          throwNumber: throwData.throwNumber,
          diagonal: throwData.diagonal,
          technicalComponent: throwData.technicalComponent,
          scoreObtained: throwData.scoreObtained,
          observations: throwData.observations,
          failureTags: tags.join(','),
          athleteId:
              _selectedAthletes.isNotEmpty ? _selectedAthletes.first.id : '',
          saremasEvalId: _saremasEvalId!,
          whiteBallX: throwData.whiteBallX,
          whiteBallY: throwData.whiteBallY,
          colorBallX: throwData.colorBallX,
          colorBallY: throwData.colorBallY,
          estimatedDistance: throwData.estimatedDistance,
          launchPointX: throwData.launchPointX,
          launchPointY: throwData.launchPointY,
          distanceToLaunchPoint: throwData.distanceToLaunchPoint,
          positionX: throwData.positionX,
          positionY: throwData.positionY,
          hand: throwData.hand,
        );
      } catch (_) {
        result = null;
      }
      if (result == null || result['success'] == false) {
        _isLoading = false;
        notifyListeners();
        final message = result?['message']?.toString() ?? '';
        return message.isEmpty ? 'sx.noGuardado'.tr : message;
      }
    }

    // Si estamos editando un tiro anterior, reemplazamos
    final existingIdx = _completedThrows.indexWhere(_isCurrent);
    if (existingIdx >= 0) {
      _completedThrows[existingIdx] = throwData;
    } else {
      _completedThrows.add(throwData);
    }

    if (_currentThrowIndex < totalShotsCount - 1) {
      _currentThrowIndex++;
      _resetCurrentThrowState();
      _loadExistingThrowIfAny();
    } else {
      // Evaluación finalizada
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding.evaluationDone', true);
    }

    _isLoading = false;
    notifyListeners();
    return null;
  }

  void previousShot() {
    if (_currentThrowIndex > 0) {
      _currentThrowIndex--;
      _resetCurrentThrowState();
      _loadExistingThrowIfAny();
      notifyListeners();
    }
  }

  /// Verifica si ya existe un tiro guardado para el índice actual
  /// y carga su data en el formulario.
  void _loadExistingThrowIfAny() {
    final existing = _completedThrows.where(_isCurrent).toList();
    if (existing.isNotEmpty) {
      final t = existing.first;
      if (_hands.choosesHand) _throwHand = t.hand;
      _currentScore = t.scoreObtained;
      _selectedComponent = t.technicalComponent;
      _observationsController.text = t.observations;
      _tagFuerza = t.failureTags.contains('Fuerza');
      _tagDireccion = t.failureTags.contains('Dirección');
      _tagCadencia = t.failureTags.contains('Cadencia');
      _tagTrayectoria = t.failureTags.contains('Trayectoria');
      _whiteBallX = t.whiteBallX;
      _whiteBallY = t.whiteBallY;
      _colorBallX = t.colorBallX;
      _colorBallY = t.colorBallY;
      _estimatedDistance = t.estimatedDistance;
      _launchPointX = t.launchPointX;
      _launchPointY = t.launchPointY;
      _distanceToLaunchPoint = t.distanceToLaunchPoint;
    }
  }

  void _resetCurrentThrowState() {
    _throwHand = null;
    _currentScore = null;
    // El componente se asigna automáticamente según el número de lanzamiento
    _selectedComponent = _plan.item(zoneThrowNumber)?.component;
    _observationsController.clear();
    _tagFuerza = false;
    _tagDireccion = false;
    _tagCadencia = false;
    _tagTrayectoria = false;
    _whiteBallX = null;
    _whiteBallY = null;
    _colorBallX = null;
    _colorBallY = null;
    _estimatedDistance = null;
    _launchPointX = null;
    _launchPointY = null;
    _distanceToLaunchPoint = null;
  }

  /// Verdadero si se completaron los 28 tiros.
  bool get isEvaluationComplete => _completedThrows.length >= totalShotsCount;

  /// Lanzamientos registrados con la mano [hand].
  List<SaremasThrow> throwsForHand(String hand) =>
      _completedThrows.where((t) => t.hand == hand).toList();

  /// Efectividad (puntos / máximo, 0-100) con la mano [hand].
  double? effectivenessForHand(String hand) {
    final list = throwsForHand(hand);
    if (list.isEmpty) return null;
    return list.fold<int>(0, (s, t) => s + t.scoreObtained) / (list.length * 5) * 100;
  }

  /// Precisión (lanzamientos con 3 o más puntos, 0-100) con la mano [hand].
  double? precisionForHand(String hand) {
    final list = throwsForHand(hand);
    if (list.isEmpty) return null;
    return list.where((t) => t.scoreObtained >= 3).length / list.length * 100;
  }

  /// Resumen estadístico simple.
  Map<String, dynamic> get summaryStats {
    if (_completedThrows.isEmpty) return {};
    final total = _completedThrows.fold<int>(
        0, (sum, t) => sum + t.scoreObtained);
    final avg = total / _completedThrows.length;
    return {
      'totalScore': total,
      'averageScore': avg,
      'throwsCompleted': _completedThrows.length,
      'maxPossible': totalShotsCount * 5,
    };
  }

  @override
  void dispose() {
    _observationsController.dispose();
    super.dispose();
  }
}

/// No se pudo crear la evaluación en el servidor.
class SaremasStartException implements Exception {
  final String message;
  const SaremasStartException(this.message);

  @override
  String toString() => message;
}
