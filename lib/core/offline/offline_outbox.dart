import 'package:get/get.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_config.dart';
import '../network/app_messenger.dart';
import '../network/http_logger.dart';

/// Una operación pendiente de enviar a la API (se guardó sin conexión).
class OfflineOp {
  final String id;

  /// Agrupa las operaciones de una misma evaluación: si una falla en el
  /// servidor, el grupo completo se marca como fallido (sus datos dependen
  /// entre sí).
  final String groupId;

  /// Nombre que ve la persona, p. ej. "Fuerza · Evaluación del martes".
  final String label;

  /// POST o PUT.
  final String method;

  /// Ruta relativa a [AppConfig.baseUrl], p. ej. '/AssessStrength/AddEvaluation'.
  final String path;

  final Map<String, dynamic> body;

  /// Si esta operación crea algo con un id temporal: el id temporal usado y
  /// las claves donde buscar el id real en la respuesta (en data o en la raíz).
  final String? captureTempId;
  final List<String> captureKeys;

  final DateTime createdAt;

  OfflineOp({
    required this.id,
    required this.groupId,
    required this.label,
    required this.method,
    required this.path,
    required this.body,
    this.captureTempId,
    this.captureKeys = const [],
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'label': label,
        'method': method,
        'path': path,
        'body': body,
        'captureTempId': captureTempId,
        'captureKeys': captureKeys,
        'createdAt': createdAt.toIso8601String(),
      };

  factory OfflineOp.fromJson(Map<String, dynamic> j) => OfflineOp(
        id: '${j['id']}',
        groupId: '${j['groupId']}',
        label: '${j['label'] ?? ''}',
        method: '${j['method'] ?? 'POST'}',
        path: '${j['path']}',
        body: (j['body'] as Map?)?.cast<String, dynamic>() ?? {},
        captureTempId: j['captureTempId'] as String?,
        captureKeys: (j['captureKeys'] as List?)?.map((e) => '$e').toList() ?? const [],
        createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
      );
}

/// Un grupo que el servidor rechazó al sincronizar (p. ej. validación).
class OfflineFailedGroup {
  final String groupId;
  final String label;
  final String message;
  final DateTime at;

  OfflineFailedGroup({required this.groupId, required this.label, required this.message, required this.at});

  Map<String, dynamic> toJson() => {'groupId': groupId, 'label': label, 'message': message, 'at': at.toIso8601String()};

  factory OfflineFailedGroup.fromJson(Map<String, dynamic> j) => OfflineFailedGroup(
        groupId: '${j['groupId']}',
        label: '${j['label'] ?? ''}',
        message: '${j['message'] ?? ''}',
        at: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
      );
}

/// Resumen de un grupo pendiente, para mostrarlo en la pantalla de sincronización.
class OfflinePendingGroup {
  final String groupId;
  final String label;
  final int operations;
  final DateTime createdAt;
  const OfflinePendingGroup({required this.groupId, required this.label, required this.operations, required this.createdAt});
}

/// Cola local para trabajar sin conexión.
///
/// Cuando una evaluación no se puede enviar (sin señal en la cancha), sus
/// llamadas a la API se guardan aquí, en el teléfono, en orden. Al volver la
/// conexión (al abrir o volver a la app, o con "Sincronizar ahora") se envían
/// una por una. Los ids temporales (`local-…`) se reemplazan por los reales
/// que devuelva el servidor.
class OfflineOutbox extends ChangeNotifier {
  OfflineOutbox._();
  static final OfflineOutbox instance = OfflineOutbox._();

  static const _storageKey = 'offline.outbox.v1';
  static const _tempPrefix = 'local-';

  /// Para las pruebas: reemplaza el envío real por uno simulado.
  @visibleForTesting
  static Future<http.Response> Function(String method, Uri uri, Map<String, String> headers, String body)? sender;

  final List<OfflineOp> _ops = [];
  final List<OfflineFailedGroup> _failed = [];
  final Map<String, String> _idMap = {};
  bool _loaded = false;
  bool _syncing = false;
  DateTime? _lastNetworkFail;
  final Set<String> _announcedGroups = {};

  bool get syncing => _syncing;
  int get pendingCount => _ops.length;
  List<OfflineFailedGroup> get failedGroups => List.unmodifiable(_failed);

  List<OfflinePendingGroup> get pendingGroups {
    final byGroup = <String, List<OfflineOp>>{};
    for (final op in _ops) {
      byGroup.putIfAbsent(op.groupId, () => []).add(op);
    }
    return [
      for (final e in byGroup.entries)
        OfflinePendingGroup(
          groupId: e.key,
          label: e.value.first.label,
          operations: e.value.length,
          createdAt: e.value.first.createdAt,
        ),
    ];
  }

  // ── Ids temporales ────────────────────────────────────────────────

  static String newTempId() =>
      '$_tempPrefix${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(0xFFFFFF).toRadixString(16)}';

  static bool isTempId(String? id) => id != null && id.startsWith(_tempPrefix);

  /// ¿El error es de red (sin conexión, DNS, tiempo agotado)? Un error de
  /// datos o del servidor NO cuenta: esos no se resuelven reintentando.
  static bool isNetworkError(Object e) {
    if (e is TimeoutException || e is http.ClientException) return true;
    final s = e.toString();
    return s.contains('SocketException') ||
        s.contains('HandshakeException') ||
        s.contains('Failed host lookup') ||
        s.contains('Connection refused') ||
        s.contains('Connection reset') ||
        s.contains('Network is unreachable');
  }

  // ── Persistencia ──────────────────────────────────────────────────

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      _ops
        ..clear()
        ..addAll(((data['ops'] as List?) ?? const []).whereType<Map>().map((m) => OfflineOp.fromJson(m.cast<String, dynamic>())));
      _failed
        ..clear()
        ..addAll(((data['failed'] as List?) ?? const []).whereType<Map>().map((m) => OfflineFailedGroup.fromJson(m.cast<String, dynamic>())));
      _idMap
        ..clear()
        ..addAll(((data['idMap'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')));
      notifyListeners();
    } catch (e) {
      debugPrint('[OfflineOutbox] No se pudo cargar la cola: $e');
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode({
          'ops': _ops.map((o) => o.toJson()).toList(),
          'failed': _failed.map((f) => f.toJson()).toList(),
          'idMap': _idMap,
        }),
      );
    } catch (e) {
      debugPrint('[OfflineOutbox] No se pudo guardar la cola: $e');
    }
  }

  // ── Encolar y enviar ──────────────────────────────────────────────

  /// ¿Hay operaciones pendientes de este grupo (evaluación)?
  bool hasGroup(String groupId) => _ops.any((o) => o.groupId == groupId);

  /// Intenta enviar a la API; si no hay conexión (o el grupo ya tiene
  /// operaciones en cola, para conservar el orden), la operación se guarda
  /// en el teléfono y devuelve null. El llamador responde como si hubiera
  /// funcionado, con el id temporal si aplica.
  Future<http.Response?> sendOrQueue({
    required String method,
    required String path,
    required Map<String, dynamic> body,
    required String groupId,
    required String label,
    String? captureTempId,
    List<String> captureKeys = const [],
    Duration timeout = const Duration(seconds: 12),
  }) async {
    await load();
    // Va directo a la cola si el grupo ya tiene operaciones pendientes (para
    // conservar el orden) o si el cuerpo usa un id temporal aún sin resolver.
    final mustQueue = hasGroup(groupId) || _firstTempIdIn(body) != null;
    if (!mustQueue) {
      try {
        return await _send(method, path, body).timeout(timeout);
      } catch (e) {
        if (!isNetworkError(e)) rethrow;
        _lastNetworkFail = DateTime.now();
      }
    }
    await _enqueue(OfflineOp(
      id: newTempId(),
      groupId: groupId,
      label: label,
      method: method,
      path: path,
      body: body,
      captureTempId: captureTempId,
      captureKeys: captureKeys,
    ));
    return null;
  }

  Future<void> _enqueue(OfflineOp op) async {
    _ops.add(op);
    await _save();
    if (_announcedGroups.add(op.groupId)) {
      AppMessenger.show('offlineOutbox.sinConexionEstaGuardando'.tr);
    }
    notifyListeners();
    // Por si la señal volvió: un intento, sin insistir en cada lanzamiento.
    final last = _lastNetworkFail;
    if (last == null || DateTime.now().difference(last) > const Duration(seconds: 45)) {
      unawaited(sync());
    }
  }

  /// Descarta un grupo pendiente (p. ej. el entrenador canceló la evaluación
  /// hecha sin conexión) o un grupo fallido de la lista.
  Future<void> discardGroup(String groupId) async {
    _ops.removeWhere((o) => o.groupId == groupId);
    _failed.removeWhere((f) => f.groupId == groupId);
    _announcedGroups.remove(groupId);
    await _save();
    notifyListeners();
  }

  /// Envía lo pendiente, en orden. Se detiene si sigue sin haber conexión
  /// (la cola queda intacta) o si la sesión está vencida. Si el servidor
  /// rechaza una operación, su grupo completo pasa a "fallidos" para que la
  /// persona lo vea y decida.
  Future<void> sync() async {
    await load();
    if (_syncing || _ops.isEmpty) return;
    _syncing = true;
    notifyListeners();
    var changed = false;
    final skipGroups = <String>{};
    try {
      for (var i = 0; i < _ops.length;) {
        final op = _ops[i];
        if (skipGroups.contains(op.groupId)) {
          i++;
          continue;
        }
        final body = _substituteIds(op.body);
        if (_firstTempIdIn(body) != null && op.captureTempId == null) {
          // Depende de un id que aún no existe (su creación falló antes): se salta.
          skipGroups.add(op.groupId);
          i++;
          continue;
        }
        http.Response response;
        try {
          response = await _send(op.method, op.path, body).timeout(const Duration(seconds: 20));
        } catch (e) {
          if (isNetworkError(e)) {
            _lastNetworkFail = DateTime.now();
            break; // sigue sin conexión: se intentará después
          }
          rethrow;
        }
        if (response.statusCode == 401 || response.statusCode == 403) break; // sesión: reintentar luego
        if (response.statusCode >= 200 && response.statusCode < 300) {
          if (op.captureTempId != null) {
            final real = _extractId(response.body, op.captureKeys);
            if (real != null && real.isNotEmpty) _idMap[op.captureTempId!] = real;
          }
          _ops.removeAt(i);
          changed = true;
          continue;
        }
        // El servidor la rechazó: el grupo completo falla (sus datos dependen entre sí).
        final message = _serverMessage(response);
        _failed.add(OfflineFailedGroup(groupId: op.groupId, label: op.label, message: message, at: DateTime.now()));
        _ops.removeWhere((o) => o.groupId == op.groupId);
        skipGroups.add(op.groupId);
        changed = true;
      }
    } finally {
      _syncing = false;
      if (changed) {
        await _save();
        if (_ops.isEmpty && _failed.isEmpty) {
          AppMessenger.show('offlineOutbox.todoLoGuardadoTelefono'.tr);
          _announcedGroups.clear();
        }
      }
      notifyListeners();
    }
  }

  // ── Internos ──────────────────────────────────────────────────────

  Future<http.Response> _send(String method, String path, Map<String, dynamic> body) {
    final uri = Uri.parse('${AppConfig.baseUrl}$path');
    final headers = {'Content-Type': 'application/json'};
    final encoded = jsonEncode(body);
    if (sender != null) return sender!(method, uri, headers, encoded);
    return method == 'PUT'
        ? HttpLogger.put(uri, headers: headers, body: encoded)
        : HttpLogger.post(uri, headers: headers, body: encoded);
  }

  Map<String, dynamic> _substituteIds(Map<String, dynamic> body) {
    dynamic replace(dynamic v) {
      if (v is String && isTempId(v)) return _idMap[v] ?? v;
      if (v is Map) return v.map((k, x) => MapEntry(k, replace(x)));
      if (v is List) return v.map(replace).toList();
      return v;
    }

    return (replace(body) as Map).cast<String, dynamic>();
  }

  String? _firstTempIdIn(dynamic v) {
    if (v is String && isTempId(v) && _idMap[v] == null) return v;
    if (v is Map) {
      for (final x in v.values) {
        final t = _firstTempIdIn(x);
        if (t != null) return t;
      }
    }
    if (v is List) {
      for (final x in v) {
        final t = _firstTempIdIn(x);
        if (t != null) return t;
      }
    }
    return null;
  }

  static String? _extractId(String responseBody, List<String> keys) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map) return null;
      final data = decoded['data'];
      for (final key in keys) {
        if (data is Map && data[key] != null) return '${data[key]}';
        if (decoded[key] != null) return '${decoded[key]}';
      }
    } catch (_) {}
    return null;
  }

  static String _serverMessage(http.Response r) {
    try {
      final decoded = jsonDecode(r.body);
      if (decoded is Map && decoded['message'] is String && (decoded['message'] as String).isNotEmpty) {
        return decoded['message'] as String;
      }
    } catch (_) {}
    return 'offlineOutbox.servidorRechazoCodigo'.trParams({'a': '${r.statusCode}'});
  }

  /// Solo para pruebas.
  @visibleForTesting
  Future<void> resetForTests() async {
    _ops.clear();
    _failed.clear();
    _idMap.clear();
    _announcedGroups.clear();
    _lastNetworkFail = null;
    _loaded = true;
    await _save();
    notifyListeners();
  }

  @visibleForTesting
  Map<String, String> get idMapForTests => Map.unmodifiable(_idMap);
}
