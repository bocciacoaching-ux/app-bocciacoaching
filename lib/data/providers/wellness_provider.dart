import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/wellness_exceptions.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/wellness_service.dart';
import '../models/wellness.dart';

/// Resultado de consultar `GET /wellness/me/today` para el gate diario.
enum WellnessGateStatus {
  /// Aun no se consulto.
  unknown,

  /// Consultando.
  checking,

  /// No aplica (entrenador / admin): sin gate.
  notRequired,

  /// Debe responder el cuestionario ahora (obligatorio).
  mustComplete,

  /// Ya respondio hoy.
  completed,

  /// Fallo la consulta (sin red...): se muestra reintento.
  error,
}

/// Resultado de enviar el cuestionario de hoy.
class WellnessSubmitResult {
  final WellnessAssessment assessment;

  /// `true` si el backend respondio 409 (ya existia: otra sesion o
  /// dispositivo) y se devuelve el registro existente.
  final bool alreadyExisted;

  /// Mensaje del backend para mostrar (p. ej. el del 409).
  final String? message;

  const WellnessSubmitResult(this.assessment,
      {this.alreadyExisted = false, this.message});
}

/// Estado global del bienestar del usuario: cuestionario (en cache durante
/// la sesion), estado de hoy y decision del gate diario.
class WellnessProvider extends ChangeNotifier {
  WellnessProvider({WellnessService? service, DateTime Function()? clock})
      : _service = service ?? WellnessService(),
        _clock = clock ?? DateTime.now {
    _authSubscription = AuthService.events.listen((event) {
      if (event == AuthEvent.loggedOut) clear();
    });
  }

  final WellnessService _service;
  final DateTime Function() _clock;
  StreamSubscription<AuthEvent>? _authSubscription;

  WellnessService get service => _service;

  // ── Cuestionario ─────────────────────────────────────────────────────
  WellnessQuestionnaire? _questionnaire;
  Future<WellnessQuestionnaire>? _questionnaireLoading;

  WellnessQuestionnaire? get questionnaire => _questionnaire;

  /// Carga el cuestionario una vez por sesion (despues usa la cache).
  Future<WellnessQuestionnaire> loadQuestionnaire({bool force = false}) {
    final cached = _questionnaire;
    if (cached != null && !force) return Future.value(cached);
    return _questionnaireLoading ??= _service.getQuestionnaire().then((q) {
      _questionnaire = q;
      notifyListeners();
      return q;
    }).whenComplete(() => _questionnaireLoading = null);
  }

  // ── Estado de hoy / gate ─────────────────────────────────────────────
  WellnessTodayStatus? _today;
  WellnessGateStatus _gateStatus = WellnessGateStatus.unknown;
  String? _errorMessage;
  DateTime? _checkedDay;
  Future<WellnessGateStatus>? _checking;

  WellnessTodayStatus? get today => _today;
  WellnessGateStatus get gateStatus => _gateStatus;
  String? get errorMessage => _errorMessage;

  /// Registro de hoy del usuario (si ya respondio).
  WellnessAssessment? get todayAssessment =>
      _today?.completed == true ? _today?.assessment : null;

  /// Dia local de hoy.
  DateTime get localToday => WellnessDates.dayOf(_clock());

  /// Hay que volver a consultar: nunca se consulto, fallo, o cambio el dia
  /// local desde la ultima consulta (p. ej. al volver al dia siguiente).
  bool get needsCheck =>
      _checkedDay == null ||
      _gateStatus == WellnessGateStatus.error ||
      !WellnessDates.isSameDay(_checkedDay, localToday);

  /// Decision del gate a partir del estado de hoy.
  static WellnessGateStatus decideGate(WellnessTodayStatus status) {
    if (!status.required) return WellnessGateStatus.notRequired;
    if (status.mustComplete) return WellnessGateStatus.mustComplete;
    if (status.completed) return WellnessGateStatus.completed;
    return WellnessGateStatus.notRequired;
  }

  /// Consulta `GET /wellness/me/today`. Si ya hay una consulta en curso
  /// devuelve esa misma. Con [force] = false y datos del dia, no consulta.
  Future<WellnessGateStatus> checkToday({bool force = false}) {
    if (!force && !needsCheck) return Future.value(_gateStatus);
    return _checking ??= _doCheck().whenComplete(() => _checking = null);
  }

  Future<WellnessGateStatus> _doCheck() async {
    _gateStatus = WellnessGateStatus.checking;
    _errorMessage = null;
    notifyListeners();
    try {
      final status = await _service.getMyToday();
      _today = status;
      _gateStatus = decideGate(status);
      _checkedDay = localToday;
    } on WellnessException catch (e) {
      _gateStatus = WellnessGateStatus.error;
      _errorMessage = e.message;
    }
    notifyListeners();
    return _gateStatus;
  }

  // ── Envio ────────────────────────────────────────────────────────────

  /// `POST /wellness/me`. Con 409 (ya respondio en otra sesion o
  /// dispositivo) vuelve a pedir `me/today` y devuelve el registro existente.
  Future<WellnessSubmitResult> submitToday(
    WellnessAnswers answers, {
    String? teamId,
  }) async {
    try {
      final assessment = await _service.submitMine(answers, teamId: teamId);
      _setTodayAssessment(assessment);
      return WellnessSubmitResult(assessment);
    } on WellnessAlreadySubmitted catch (e) {
      await checkToday(force: true);
      final existing = todayAssessment;
      if (existing == null) rethrow;
      return WellnessSubmitResult(existing,
          alreadyExisted: true, message: e.message);
    }
  }

  /// `PUT /wellness/{id}` (correccion). Si es el de hoy, actualiza el estado.
  Future<WellnessAssessment> updateAssessment(
    String dailyWellnessId,
    WellnessAnswers answers,
  ) async {
    final updated = await _service.update(dailyWellnessId, answers);
    if (updated.isOnDay(localToday) &&
        (_today?.assessment == null ||
            _today!.assessment!.dailyWellnessId == updated.dailyWellnessId)) {
      _setTodayAssessment(updated);
    }
    return updated;
  }

  void _setTodayAssessment(WellnessAssessment assessment) {
    _today = WellnessTodayStatus(
      date: assessment.assessmentDate ?? localToday,
      timeZone: _today?.timeZone,
      required: true,
      completed: true,
      mustComplete: false,
      assessment: assessment,
    );
    _gateStatus = WellnessGateStatus.completed;
    _checkedDay = localToday;
    _errorMessage = null;
    notifyListeners();
  }

  /// Limpia todo (al cerrar sesion).
  void clear() {
    _questionnaire = null;
    _today = null;
    _gateStatus = WellnessGateStatus.unknown;
    _errorMessage = null;
    _checkedDay = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
