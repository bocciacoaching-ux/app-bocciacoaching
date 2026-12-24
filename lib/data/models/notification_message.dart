import 'package:get/get.dart';

/// Categoría visual de una notificación (los tipos de la API son UUID; se
/// reconocen por su nombre).
enum NotificationKind {
  invitation,
  training,
  feedback,
  planning,
  evaluation,
  team,
  performance,
  alert,
  support,
  general;

  /// Nombre en el idioma de la app.
  String get label => 'nkind.$name'.tr;

  /// Categoría que envía la API (`kind`).
  static NotificationKind? fromApi(String? kind) => switch ((kind ?? '').trim().toLowerCase()) {
        'invitation' => NotificationKind.invitation,
        'training' => NotificationKind.training,
        'feedback' => NotificationKind.feedback,
        'planning' => NotificationKind.planning,
        'evaluation' => NotificationKind.evaluation,
        'team' => NotificationKind.team,
        'general' => NotificationKind.general,
        _ => null,
      };

  static NotificationKind of(String? typeName, String? message, String? referenceId) {
    final n = (typeName ?? '').toLowerCase();
    final m = (message ?? '').toLowerCase();
    if (n.contains('invit') || (referenceId != null && m.contains('invit'))) return NotificationKind.invitation;
    if (n.contains('entrena') || n.contains('sesi') || n.contains('micro') || n.contains('macro')) {
      return NotificationKind.training;
    }
    if (n.contains('evalua') || n.contains('prueba') || n.contains('test')) return NotificationKind.evaluation;
    if (n.contains('estad') || n.contains('rendim') || n.contains('logro')) return NotificationKind.performance;
    if (n.contains('alert') || n.contains('warning') || n.contains('aviso')) return NotificationKind.alert;
    if (n.contains('soporte') || n.contains('ticket')) return NotificationKind.support;
    if (m.contains('sesión') || m.contains('entrenamiento')) return NotificationKind.training;
    if (m.contains('evaluaci')) return NotificationKind.evaluation;
    return NotificationKind.general;
  }
}

/// Modelo que representa un mensaje/notificación devuelto por la API.
class NotificationMessage {
  final String notificationMessageId;
  final String? message;
  final String? image;
  final String senderId;
  final String receiverId;
  final String notificationTypeId;
  final String? typeName;
  final bool isRead; // status en la API
  final String? referenceId;
  final DateTime? createdAt;

  /// Campos de la bandeja v1 (`/api/v1/me/notifications`).
  final String? title;
  final String? apiKind;
  final String? senderName;
  final String? senderImage;

  /// El remitente tiene el perfil verificado (p. ej. el entrenador que invita).
  final bool senderVerified;

  /// Pantalla a la que lleva la notificación (`athlete-training`,
  /// `training-session:{id}`, `team:{id}`…). Nula en las antiguas.
  final String? target;

  /// Invitación pendiente: se puede aceptar o rechazar.
  final bool canRespond;

  const NotificationMessage({
    required this.notificationMessageId,
    this.message,
    this.image,
    required this.senderId,
    required this.receiverId,
    required this.notificationTypeId,
    this.typeName,
    required this.isRead,
    this.referenceId,
    this.createdAt,
    this.title,
    this.apiKind,
    this.senderName,
    this.senderImage,
    this.senderVerified = false,
    this.target,
    this.canRespond = false,
  });

  factory NotificationMessage.fromJson(Map<String, dynamic> json) {
    // Bandeja v1: trae `notificationId`, `kind`, `isRead` y la fecha en UTC.
    if (json.containsKey('notificationId')) {
      final created = json['createdAt'] == null ? null : DateTime.tryParse(json['createdAt'].toString());
      return NotificationMessage(
        notificationMessageId: json['notificationId']?.toString() ?? '',
        message: json['message']?.toString(),
        senderId: json['senderId']?.toString() ?? '',
        receiverId: '',
        notificationTypeId: '',
        typeName: json['typeName']?.toString(),
        isRead: json['isRead'] == true,
        referenceId: json['referenceId']?.toString(),
        createdAt: created?.toLocal(),
        title: json['title']?.toString(),
        apiKind: json['kind']?.toString(),
        senderName: json['senderName']?.toString(),
        senderImage: json['senderImage']?.toString(),
        senderVerified: json['senderVerified'] == true,
        target: _blankToNull(json['target']),
        canRespond: json['canRespond'] == true,
      );
    }
    return NotificationMessage(
      notificationMessageId: json['notificationMessageId'] as String? ?? '',
      message: json['message'] as String?,
      image: json['image'] as String?,
      senderId: json['senderId'] as String? ?? '',
      receiverId: json['receiverId'] as String? ?? '',
      notificationTypeId: json['notificationTypeId'] as String? ?? '',
      // La API lo envia como `notificationTypeName`; se acepta `typeName`
      // por compatibilidad.
      typeName: (json['notificationTypeName'] ?? json['typeName']) as String?,
      isRead: json['status'] as bool? ?? false,
      referenceId: json['referenceId'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'notificationMessageId': notificationMessageId,
        'message': message,
        'image': image,
        'senderId': senderId,
        'receiverId': receiverId,
        'notificationTypeId': notificationTypeId,
        'typeName': typeName,
        'status': isRead,
        'referenceId': referenceId,
        'createdAt': createdAt?.toIso8601String(),
      };

  NotificationMessage copyWith({bool? isRead, bool? canRespond}) {
    return NotificationMessage(
      title: title,
      apiKind: apiKind,
      senderName: senderName,
      senderImage: senderImage,
      senderVerified: senderVerified,
      target: target,
      canRespond: canRespond ?? this.canRespond,
      notificationMessageId: notificationMessageId,
      message: message,
      image: image,
      senderId: senderId,
      receiverId: receiverId,
      notificationTypeId: notificationTypeId,
      typeName: typeName,
      isRead: isRead ?? this.isRead,
      referenceId: referenceId,
      createdAt: createdAt,
    );
  }

  static String? _blankToNull(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }

  NotificationKind get kind => NotificationKind.fromApi(apiKind) ?? NotificationKind.of(typeName, message, referenceId);

  /// Grupo por fecha: Hoy, Ayer, Esta semana o Anteriores.
  String get dayGroup {
    final d = createdAt;
    if (d == null) return 'Anteriores';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'Hoy';
    if (diff == 1) return 'Ayer';
    if (diff < 7) return 'tablero.kpiEstaSemana'.tr;
    return 'Anteriores';
  }

  /// Tiempo relativo para mostrar en la UI.
  String get timeAgo {
    if (createdAt == null) return '';
    final diff = DateTime.now().difference(createdAt!);
    if (diff.inMinutes < 1) return 'nm.ahora'.tr;
    if (diff.inMinutes < 60) return 'nm.haceMin'.trParams({'a': '${diff.inMinutes}'});
    if (diff.inHours < 24) return 'nm.haceH'.trParams({'a': '${diff.inHours}'});
    if (diff.inDays == 1) return 'notificationMessage.hace1Dia'.tr;
    if (diff.inDays < 7) return 'notificationMessage.haceDias'.trParams({'a': '${diff.inDays}'});
    return 'nm.haceSem'.trParams({'a': '${(diff.inDays / 7).floor()}'});
  }

  /// Si fue creada hoy.
  bool get isToday {
    if (createdAt == null) return false;
    final now = DateTime.now();
    return createdAt!.year == now.year &&
        createdAt!.month == now.month &&
        createdAt!.day == now.day;
  }
}
