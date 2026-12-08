import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/constants/app_config.dart';
import '../../core/network/http_logger.dart';
import '../../shared/widgets/athlete_medals.dart';
import '../models/notification_message.dart';
import '../providers/team_provider.dart';

/// Estado de carga del provider.
enum NotificationLoadStatus { idle, loading, success, error }

/// Bandeja de notificaciones del usuario autenticado
/// (`/api/v1/me/notifications`): lista, contador de no leídas, marcar como
/// leída(s), borrar y responder invitaciones. Mientras la app está abierta se
/// refresca cada minuto (la campana del tablero lo activa).
class NotificationProvider extends ChangeNotifier {
  static const _pageSize = 50;

  List<NotificationMessage> _notifications = [];
  NotificationLoadStatus _status = NotificationLoadStatus.idle;
  String? _errorMessage;
  int? _serverUnread;

  String? _userId;
  Timer? _poll;
  bool _silentBusy = false;
  DateTime? _lastLoadedAt;

  /// Notificaciones ya vistas: las nuevas de logros refrescan el medallero.
  final Set<String> _seenIds = {};

  String get _base => '${AppConfig.baseUrl}/v1/me/notifications';
  static const _json = {'Content-Type': 'application/json'};

  // ── Getters ──────────────────────────────────────────────────────

  List<NotificationMessage> get notifications => List.unmodifiable(_notifications);
  NotificationLoadStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _status == NotificationLoadStatus.loading;
  bool get hasError => _status == NotificationLoadStatus.error;
  DateTime? get lastLoadedAt => _lastLoadedAt;

  int get unreadCount => _serverUnread ?? _notifications.where((n) => !n.isRead).length;

  List<NotificationMessage> get todayNotifications => _notifications.where((n) => n.isToday).toList();
  List<NotificationMessage> get earlierNotifications => _notifications.where((n) => !n.isToday).toList();

  /// Notificaciones de una categoría (null = todas); [unreadOnly] solo las no leídas.
  List<NotificationMessage> filtered({NotificationKind? kind, bool unreadOnly = false}) => _notifications
      .where((n) => (kind == null || n.kind == kind) && (!unreadOnly || !n.isRead))
      .toList();

  /// Categorías presentes (para los filtros).
  List<NotificationKind> get kinds {
    final present = _notifications.map((n) => n.kind).toSet();
    return NotificationKind.values.where(present.contains).toList();
  }

  // ── Carga ────────────────────────────────────────────────────────

  /// Carga la bandeja (con indicador de carga si aún está vacía).
  /// [isCoach], [page] y [pageSize] se conservan por compatibilidad.
  Future<void> fetchForUser({
    required String userId,
    required bool isCoach,
    int page = 1,
    int pageSize = _pageSize,
  }) async {
    _switchUser(userId);
    _startPolling();
    if (_notifications.isNotEmpty) {
      await refreshSilently();
      return;
    }
    _status = NotificationLoadStatus.loading;
    _errorMessage = null;
    notifyListeners();
    final error = await _loadPage();
    _status = error == null ? NotificationLoadStatus.success : NotificationLoadStatus.error;
    _errorMessage = error;
    notifyListeners();
  }

  /// Para la campana: carga una vez y deja activo el refresco periódico.
  Future<void> ensureLoaded({required String userId, required bool isCoach}) async {
    final same = _userId == userId;
    _switchUser(userId);
    _startPolling();
    if (same && _status == NotificationLoadStatus.success) return;
    await refreshSilently();
  }

  /// Recarga sin mostrar el estado de carga (la lista no parpadea).
  Future<void> refreshSilently() async {
    if (_userId == null || _silentBusy || isLoading) return;
    _silentBusy = true;
    try {
      final error = await _loadPage();
      if (error == null) {
        _status = NotificationLoadStatus.success;
        _errorMessage = null;
        notifyListeners();
      }
    } finally {
      _silentBusy = false;
    }
  }

  /// Un deportista registró un logro: se actualizan sus medallas en pantalla.
  void _refreshMedalsFromNew() {
    for (final n in _notifications) {
      if (!_seenIds.add(n.notificationMessageId)) continue;
      final t = n.target ?? '';
      if (t.startsWith('achievements:')) {
        MedalTallyStore.instance.refresh(t.substring('achievements:'.length).trim());
      }
    }
  }

  /// null = cargó bien; si no, el mensaje de error.
  Future<String?> _loadPage() async {
    try {
      final res = await HttpLogger.get(Uri.parse('$_base?page=1&pageSize=$_pageSize'),
          headers: _json, showErrorNotices: false);
      final body = _decode(res);
      if (res.statusCode == 200 && body?['success'] != false && body?['data'] is Map) {
        final data = body!['data'] as Map;
        _notifications = (data['items'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(NotificationMessage.fromJson)
            .toList();
        _refreshMedalsFromNew();
        _serverUnread = (data['unreadCount'] as num?)?.toInt();
        _lastLoadedAt = DateTime.now();
        return null;
      }
      if (res.statusCode == 404 || res.statusCode == 405) {
        return 'El servidor aún no tiene la nueva bandeja de notificaciones. Despliega la API.';
      }
      return body?['message']?.toString() ?? 'No se pudieron cargar las notificaciones.';
    } catch (_) {
      return 'No hay conexión con el servidor. Revisa tu internet.';
    }
  }

  void _switchUser(String userId) {
    if (_userId == userId) return;
    _userId = userId;
    _notifications = [];
    _serverUnread = null;
    _status = NotificationLoadStatus.idle;
  }

  /// Sondeo ligero: cada 60 s se consulta solo el contador (`unread-count`,
  /// una fila) y la lista completa se recarga únicamente si cambió algo.
  void _startPolling() {
    _poll ??= Timer.periodic(const Duration(seconds: 60), (_) => _pollLight());
  }

  String? _lastStamp;

  Future<void> _pollLight() async {
    if (_userId == null || _silentBusy || isLoading) return;
    try {
      final res = await HttpLogger.get(Uri.parse('$_base/unread-count'), headers: _json, showErrorNotices: false);
      final body = _decode(res);
      if (res.statusCode != 200 || body?['data'] is! Map) return;
      final data = body!['data'] as Map;
      final stamp = '${data['unreadCount']}|${data['latestAt']}';
      if (stamp == _lastStamp) return;
      _lastStamp = stamp;
      await refreshSilently();
    } catch (_) {}
  }

  // ── Acciones ─────────────────────────────────────────────────────

  /// Marca una notificación como leída (optimista).
  Future<void> markAsRead(NotificationMessage notification) async {
    if (notification.isRead) return;
    _update(notification.notificationMessageId, (n) => n.copyWith(isRead: true));
    _serverUnread = _serverUnread == null ? null : math.max(0, _serverUnread! - 1);
    notifyListeners();
    final ok = await _post('${notification.notificationMessageId}/read');
    if (!ok) {
      _update(notification.notificationMessageId, (n) => n.copyWith(isRead: false));
      _serverUnread = null;
      notifyListeners();
    }
  }

  /// Marca todas como leídas (las invitaciones pendientes siguen esperando respuesta).
  Future<void> markAllAsRead() async {
    final before = _notifications;
    _notifications = _notifications.map((n) => n.canRespond ? n : n.copyWith(isRead: true)).toList();
    _serverUnread = _notifications.where((n) => !n.isRead).length;
    notifyListeners();
    if (!await _post('read-all')) {
      _notifications = before;
      _serverUnread = null;
      notifyListeners();
    }
  }

  /// Quita la notificación de la bandeja. Devuelve false si falló.
  Future<bool> delete(NotificationMessage notification) async {
    final before = _notifications;
    _notifications = _notifications.where((n) => n.notificationMessageId != notification.notificationMessageId).toList();
    if (!notification.isRead && _serverUnread != null) _serverUnread = math.max(0, _serverUnread! - 1);
    notifyListeners();
    try {
      final res = await HttpLogger.delete(Uri.parse('$_base/${notification.notificationMessageId}'),
          headers: _json, showErrorNotices: false);
      if (res.statusCode == 200) return true;
    } catch (_) {}
    _notifications = before;
    _serverUnread = null;
    notifyListeners();
    return false;
  }

  /// Acepta una invitación de equipo y recarga los equipos del atleta.
  Future<bool> acceptInvitation(
    NotificationMessage notification, {
    required TeamProvider teamProvider,
    required String userId,
  }) async {
    final ok = await _post('${notification.notificationMessageId}/accept');
    if (ok) {
      _update(notification.notificationMessageId, (n) => n.copyWith(isRead: true, canRespond: false));
      _serverUnread = null;
      notifyListeners();
      await teamProvider.fetchTeams(userId);
      unawaited(refreshSilently());
    }
    return ok;
  }

  /// Rechaza una invitación de equipo (se avisa al entrenador).
  Future<bool> declineInvitation(NotificationMessage notification) async {
    final ok = await _post('${notification.notificationMessageId}/decline');
    if (ok) {
      _update(notification.notificationMessageId, (n) => n.copyWith(isRead: true, canRespond: false));
      _serverUnread = null;
      notifyListeners();
      unawaited(refreshSilently());
    }
    return ok;
  }

  // ── Utilidades ───────────────────────────────────────────────────

  Future<bool> _post(String path) async {
    try {
      final res = await HttpLogger.post(Uri.parse('$_base/$path'), headers: _json, showErrorNotices: false);
      final body = _decode(res);
      if (res.statusCode == 200 && body?['success'] != false) {
        final data = body?['data'];
        if (data is Map && data['unreadCount'] is num) _serverUnread = (data['unreadCount'] as num).toInt();
        return true;
      }
    } catch (_) {}
    return false;
  }

  void _update(String id, NotificationMessage Function(NotificationMessage) f) {
    _notifications = _notifications.map((n) => n.notificationMessageId == id ? f(n) : n).toList();
  }

  static Map<String, dynamic>? _decode(http.Response res) {
    try {
      final b = jsonDecode(res.body);
      return b is Map<String, dynamic> ? b : null;
    } catch (_) {
      return null;
    }
  }

  /// Al cerrar sesión.
  void clear() {
    _poll?.cancel();
    _poll = null;
    _userId = null;
    _notifications = [];
    _serverUnread = null;
    _status = NotificationLoadStatus.idle;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }
}
