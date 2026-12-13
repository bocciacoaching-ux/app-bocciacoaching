import 'dart:convert';

import '../../data/models/bank_exercise.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';
import 'micro_plan_service.dart' show MicroPlanResult;

/// Banco de ejercicios (`/api/v1/exercise-bank`).
class ExerciseBankService {
  ExerciseBankService._();
  static final ExerciseBankService instance = ExerciseBankService._();

  String get _base => '${AppConfig.baseUrl}/v1/exercise-bank';
  static const _json = {'Content-Type': 'application/json'};

  /// Copia en memoria de la última lista (para abrir el banco sin esperar).
  List<BankExercise>? cached;

  Future<MicroPlanResult<List<BankExercise>>> list() async {
    final r = await _call(
      () => HttpLogger.get(Uri.parse(_base), showErrorNotices: false),
      (d) => (d as List).whereType<Map<String, dynamic>>().map(BankExercise.fromJson).toList(),
      'No se pudo cargar el banco de ejercicios.',
    );
    if (r.ok) cached = r.data;
    return r;
  }

  Future<MicroPlanResult<BankExercise>> save(BankExercise e, {String? id}) => _call(
        () => id == null
            ? HttpLogger.post(Uri.parse(_base), headers: _json, showErrorNotices: false, body: jsonEncode(e.toSaveJson()))
            : HttpLogger.put(Uri.parse('$_base/$id'), headers: _json, showErrorNotices: false, body: jsonEncode(e.toSaveJson())),
        (d) => BankExercise.fromJson(d as Map<String, dynamic>),
        'No se pudo guardar el ejercicio.',
      );

  /// Borrador de la jugada a partir de la descripción (IA). Devuelve el JSON de la jugada.
  Future<MicroPlanResult<String>> draftPlay({
    required String description,
    String? componentKey,
    String? code,
    String? name,
    String? ballColor,
    int? box,
  }) =>
      _call(
        () => HttpLogger.post(
          Uri.parse('$_base/play-draft'),
          headers: _json,
          showErrorNotices: false,
          body: jsonEncode({
            'description': description,
            'componentKey': componentKey,
            'code': code,
            'name': name,
            'ballColor': ballColor,
            'box': box,
          }),
        ),
        (d) => (d as Map<String, dynamic>)['playJson'].toString(),
        'No se pudo generar la jugada.',
      );

  // ── Bloques: los del Modelo COA y los propios (solo los ve quien los crea) ──

  /// Copia en memoria de los últimos bloques.
  List<BankBlock>? cachedBlocks;

  Future<MicroPlanResult<List<BankBlock>>> blocks() async {
    final r = await _call(
      () => HttpLogger.get(Uri.parse('$_base/blocks'), showErrorNotices: false),
      (d) => (d as List).whereType<Map<String, dynamic>>().map(BankBlock.fromJson).toList(),
      'No se pudieron cargar los bloques.',
    );
    if (r.ok) cachedBlocks = r.data;
    return r;
  }

  Future<MicroPlanResult<BankBlock>> createBlock(String name) => _call(
        () => HttpLogger.post(Uri.parse('$_base/blocks'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'name': name})),
        (d) => BankBlock.fromJson(d as Map<String, dynamic>),
        'No se pudo crear el bloque.',
      );

  Future<MicroPlanResult<BankBlock>> renameBlock(String id, String name) => _call(
        () => HttpLogger.put(Uri.parse('$_base/blocks/$id'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'name': name})),
        (d) => BankBlock.fromJson(d as Map<String, dynamic>),
        'No se pudo renombrar el bloque.',
      );

  Future<MicroPlanResult<bool>> deleteBlock(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/blocks/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'No se pudo borrar el bloque.',
      );

  /// Cambia un ejercicio propio de bloque.
  Future<MicroPlanResult<BankExercise>> move(String id, String componentKey) => _call(
        () => HttpLogger.put(Uri.parse('$_base/$id/block'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'componentKey': componentKey})),
        (d) => BankExercise.fromJson(d as Map<String, dynamic>),
        'No se pudo mover el ejercicio.',
      );

  Future<MicroPlanResult<bool>> delete(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id'), headers: _json, showErrorNotices: false),
        (_) => true,
        'No se pudo borrar el ejercicio.',
      );

  Future<MicroPlanResult<T>> _call<T>(
    Future<dynamic> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return MicroPlanResult(data: parse(body['data']), message: message);
      }
      if (res.statusCode == 404 && message == null || res.statusCode == 405) {
        return const MicroPlanResult(error: 'El servidor aún no tiene el banco de ejercicios. Despliega la API.');
      }
      return MicroPlanResult(error: message ?? fallback);
    } catch (_) {
      return const MicroPlanResult(error: 'No se pudo conectar con el servidor. Revisa tu conexión.');
    }
  }
}
