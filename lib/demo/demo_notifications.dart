// MODO DEMO — bandeja de notificaciones v1 (/api/v1/me/notifications).
// No se versiona.
part of 'mock_api.dart';

extension _DemoNotifications on _DemoStore {
  /// Categoría de la API a partir del nombre del tipo de las notificaciones
  /// de ejemplo (null = la app la deduce por el nombre).
  String? _notifKind(String? type) {
    final t = (type ?? '').toLowerCase();
    if (t.contains('invit')) return 'invitation';
    if (t.contains('entrena')) return 'training';
    if (t.contains('evalua')) return 'evaluation';
    if (t.contains('equipo')) return 'team';
    return null;
  }

  List<Map<String, dynamic>> _myNotifs() =>
      notifications.where((n) => n['receiverId'] == _me).toList()
        ..sort((a, b) => (b['createdAt'] as String).compareTo(a['createdAt'] as String));

  Map<String, dynamic> _notifV1(Map<String, dynamic> n) {
    final kind = _notifKind(n['notificationTypeName'] as String?);
    final read = n['status'] == true;
    return {
      'notificationId': n['notificationMessageId'],
      'title': n['notificationTypeName'],
      'message': n['message'],
      'kind': kind,
      'typeName': n['notificationTypeName'],
      'isRead': read,
      'referenceId': n['referenceId'],
      'createdAt': n['createdAt'],
      'senderId': n['senderId'],
      'senderName': nameOf(n['senderId'] as String),
      'senderImage': null,
      'canRespond': kind == 'invitation' && !read && n['responded'] != true,
    };
  }

  int _unread() => _myNotifs().where((n) => n['status'] != true).length;

  Map<String, dynamic>? _notifById(String id) => notifications
      .where((n) => n['notificationMessageId'] == id && n['receiverId'] == _me)
      .firstOrNull;

  Map<String, _Handler> notificationRoutes() => {
        'GET /v1/me/notifications': (req, body, m) => {
              'items': _myNotifs().map(_notifV1).toList(),
              'unreadCount': _unread(),
              'page': 1,
              'pageSize': 50,
              'total': _myNotifs().length,
            },
        'GET /v1/me/notifications/unread-count': (req, body, m) =>
            {'unreadCount': _unread()},
        'POST /v1/me/notifications/read-all': (req, body, m) {
          for (final n in _myNotifs()) {
            if (_notifV1(n)['canRespond'] != true) n['status'] = true;
          }
          return {'unreadCount': _unread()};
        },
        'POST /v1/me/notifications/([^/]+)/read': (req, body, m) {
          _notifById(m.group(1)!)?['status'] = true;
          return {'unreadCount': _unread()};
        },
        'POST /v1/me/notifications/([^/]+)/accept': (req, body, m) {
          final n = _notifById(m.group(1)!);
          if (n == null) return _Status(404, {'success': false, 'message': 'No encontrada'});
          n['status'] = true;
          n['responded'] = true;
          final team = n['referenceId'] as String?;
          final list = members.putIfAbsent(team ?? _team2, () => []);
          if (!list.contains(_me)) list.add(_me);
          return {'unreadCount': _unread()};
        },
        'POST /v1/me/notifications/([^/]+)/decline': (req, body, m) {
          final n = _notifById(m.group(1)!);
          if (n == null) return _Status(404, {'success': false, 'message': 'No encontrada'});
          n['status'] = true;
          n['responded'] = true;
          return {'unreadCount': _unread()};
        },
        'DELETE /v1/me/notifications/([^/]+)': (req, body, m) {
          notifications.removeWhere((n) => n['notificationMessageId'] == m.group(1));
          return true;
        },
      };
}
