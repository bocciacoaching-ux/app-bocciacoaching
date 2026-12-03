import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';

// ═══════════════════════════════════════════════════════════════════
// Modelos
// ═══════════════════════════════════════════════════════════════════

/// Fecha que llega de la API. Las que no traen zona horaria se guardan en
/// UTC en el servidor, así que se interpretan como UTC y se pasan a local.
DateTime? _date(dynamic value) {
  if (value == null) return null;
  var text = value.toString();
  if (text.isEmpty) return null;
  final hasZone = text.endsWith('Z') ||
      (text.length > 10 && RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(text.substring(10)));
  if (!hasZone) text = '${text}Z';
  return DateTime.tryParse(text)?.toLocal();
}

class SupportTicketSummary {
  final String ticketId;
  final String ticketNumber;
  final String subject;
  final String category;
  final String priority;
  final String status;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? firstResponseAt;

  const SupportTicketSummary({
    required this.ticketId,
    required this.ticketNumber,
    required this.subject,
    required this.category,
    required this.priority,
    required this.status,
    this.createdAt,
    this.updatedAt,
    this.firstResponseAt,
  });

  bool get isClosed => status == 'Cerrado';
  bool get isOpen =>
      status == 'Abierto' || status == 'EnProgreso' || status == 'EsperandoUsuario';

  factory SupportTicketSummary.fromJson(Map<String, dynamic> j) =>
      SupportTicketSummary(
        ticketId: j['ticketId']?.toString() ?? '',
        ticketNumber: j['ticketNumber']?.toString() ?? '',
        subject: j['subject']?.toString() ?? '',
        category: j['category']?.toString() ?? 'Otro',
        priority: j['priority']?.toString() ?? 'Media',
        status: j['status']?.toString() ?? 'Abierto',
        createdAt: _date(j['createdAt']),
        updatedAt: _date(j['updatedAt']),
        firstResponseAt: _date(j['firstResponseAt']),
      );
}

class SupportTicketAttachment {
  final String attachmentId;
  final String? ticketMessageId;
  final String fileName;
  final String contentType;
  final int sizeBytes;
  final bool fromRequester;
  final DateTime? createdAt;

  const SupportTicketAttachment({
    required this.attachmentId,
    this.ticketMessageId,
    required this.fileName,
    required this.contentType,
    required this.sizeBytes,
    required this.fromRequester,
    this.createdAt,
  });

  factory SupportTicketAttachment.fromJson(Map<String, dynamic> j) =>
      SupportTicketAttachment(
        attachmentId: j['attachmentId']?.toString() ?? '',
        ticketMessageId: j['ticketMessageId']?.toString(),
        fileName: j['fileName']?.toString() ?? 'imagen',
        contentType: j['contentType']?.toString() ?? 'image/jpeg',
        sizeBytes: (j['sizeBytes'] as num?)?.toInt() ?? 0,
        fromRequester: j['fromRequester'] == true,
        createdAt: _date(j['createdAt']),
      );
}

class SupportTicketMessage {
  final String messageId;
  final String body;
  final bool isSystem;
  final bool isFromRequester;
  final String? authorName;
  final DateTime? createdAt;
  final List<String> attachmentIds;

  const SupportTicketMessage({
    required this.messageId,
    required this.body,
    required this.isSystem,
    required this.isFromRequester,
    this.authorName,
    this.createdAt,
    this.attachmentIds = const [],
  });

  factory SupportTicketMessage.fromJson(Map<String, dynamic> j) =>
      SupportTicketMessage(
        messageId: j['ticketMessageId']?.toString() ?? '',
        body: j['body']?.toString() ?? '',
        isSystem: j['isSystem'] == true,
        isFromRequester: j['isFromRequester'] == true,
        authorName: j['authorName']?.toString(),
        createdAt: _date(j['createdAt']),
        attachmentIds: (j['attachmentIds'] as List? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class SupportTicketDetail extends SupportTicketSummary {
  final String description;
  final DateTime? resolvedAt;
  final DateTime? closedAt;
  final List<SupportTicketMessage> messages;
  final List<SupportTicketAttachment> attachments;

  const SupportTicketDetail({
    required super.ticketId,
    required super.ticketNumber,
    required super.subject,
    required super.category,
    required super.priority,
    required super.status,
    super.createdAt,
    super.updatedAt,
    super.firstResponseAt,
    required this.description,
    this.resolvedAt,
    this.closedAt,
    this.messages = const [],
    this.attachments = const [],
  });

  /// Imágenes adjuntas al crear el ticket.
  List<SupportTicketAttachment> get initialAttachments =>
      attachments.where((a) => a.ticketMessageId == null).toList();

  SupportTicketAttachment? attachmentById(String id) {
    for (final a in attachments) {
      if (a.attachmentId == id) return a;
    }
    return null;
  }

  factory SupportTicketDetail.fromJson(Map<String, dynamic> j) {
    final base = SupportTicketSummary.fromJson(j);
    return SupportTicketDetail(
      ticketId: base.ticketId,
      ticketNumber: base.ticketNumber,
      subject: base.subject,
      category: base.category,
      priority: base.priority,
      status: base.status,
      createdAt: base.createdAt,
      updatedAt: base.updatedAt,
      firstResponseAt: base.firstResponseAt,
      description: j['description']?.toString() ?? '',
      resolvedAt: _date(j['resolvedAt']),
      closedAt: _date(j['closedAt']),
      messages: (j['messages'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SupportTicketMessage.fromJson)
          .toList(),
      attachments: (j['attachments'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SupportTicketAttachment.fromJson)
          .toList(),
    );
  }
}

/// Imagen elegida por el usuario, pendiente de enviar.
class PendingTicketImage {
  final String fileName;
  final String mimeType;
  final Uint8List bytes;

  const PendingTicketImage({
    required this.fileName,
    required this.mimeType,
    required this.bytes,
  });

  Map<String, dynamic> toJson() => {
        'fileName': fileName,
        'dataUrl': 'data:$mimeType;base64,${base64Encode(bytes)}',
      };
}

class TicketPage {
  final List<SupportTicketSummary> items;
  final int page;
  final int totalPages;
  final int totalItems;

  const TicketPage({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.totalItems,
  });

  bool get hasMore => page < totalPages;
}

/// Resultado de una operación: `data` si salió bien o `error` con el
/// mensaje para mostrar.
class TicketResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const TicketResult.ok(this.data, {this.message}) : error = null;
  const TicketResult.fail(this.error)
      : data = null,
        message = null;
  bool get ok => error == null;
}

// ═══════════════════════════════════════════════════════════════════
// Servicio
// ═══════════════════════════════════════════════════════════════════

/// Tickets de soporte del usuario autenticado (`/api/v1/tickets`), con
/// imágenes adjuntas para documentar la falla.
class SupportTicketService {
  SupportTicketService._();
  static final SupportTicketService instance = SupportTicketService._();

  /// Límites que valida también la API.
  static const int maxImagesPerSend = 5;
  static const int maxImageBytes = 3 * 1024 * 1024;

  String get _base => '${AppConfig.baseUrl}/v1/tickets';
  static const _json = {'Content-Type': 'application/json'};

  /// Caché en memoria de las imágenes ya descargadas.
  final Map<String, Uint8List> _imageCache = {};

  Future<TicketResult<TicketPage>> mine({int page = 1, String? status}) async {
    try {
      final uri = Uri.parse(_base).replace(queryParameters: {
        'page': '$page',
        'pageSize': '20',
        if (status != null) 'status': status,
      });
      final res = await HttpLogger.get(uri, showErrorNotices: false);
      final body = _decode(res.body);
      if (res.statusCode != 200) return TicketResult.fail(_error(body));
      final data = body['data'] as Map<String, dynamic>? ?? const {};
      return TicketResult.ok(TicketPage(
        items: (data['items'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SupportTicketSummary.fromJson)
            .toList(),
        page: (data['page'] as num?)?.toInt() ?? page,
        totalPages: (data['totalPages'] as num?)?.toInt() ?? 1,
        totalItems: (data['totalItems'] as num?)?.toInt() ?? 0,
      ));
    } catch (e) {
      debugPrint('[Tickets] Error listando: $e');
      return const TicketResult.fail(
          'No se pudieron cargar tus tickets. Revisa tu conexión.');
    }
  }

  Future<TicketResult<SupportTicketDetail>> detail(String ticketId) =>
      _detailCall(() => HttpLogger.get(Uri.parse('$_base/$ticketId'),
          showErrorNotices: false));

  Future<TicketResult<SupportTicketDetail>> create({
    required String subject,
    required String description,
    required String category,
    required String priority,
    List<PendingTicketImage> images = const [],
  }) =>
      _detailCall(() => HttpLogger.post(
            Uri.parse(_base),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'subject': subject,
              'description': description,
              'category': category,
              'priority': priority,
              if (images.isNotEmpty)
                'attachments': images.map((i) => i.toJson()).toList(),
            }),
          ), okStatus: const {200, 201});

  Future<TicketResult<SupportTicketDetail>> reply(
    String ticketId, {
    required String message,
    List<PendingTicketImage> images = const [],
  }) =>
      _detailCall(() => HttpLogger.post(
            Uri.parse('$_base/$ticketId/messages'),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'message': message,
              if (images.isNotEmpty)
                'attachments': images.map((i) => i.toJson()).toList(),
            }),
          ));

  Future<TicketResult<SupportTicketDetail>> close(String ticketId) =>
      _detailCall(() => HttpLogger.post(Uri.parse('$_base/$ticketId/close'),
          showErrorNotices: false));

  /// Bytes de una imagen adjunta (con caché en memoria).
  Future<Uint8List?> attachmentBytes(String ticketId, String attachmentId) async {
    final cached = _imageCache[attachmentId];
    if (cached != null) return cached;
    try {
      final res = await HttpLogger.get(
        Uri.parse('$_base/$ticketId/attachments/$attachmentId'),
        showErrorNotices: false,
      );
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      _imageCache[attachmentId] = res.bodyBytes;
      return res.bodyBytes;
    } catch (e) {
      debugPrint('[Tickets] Error descargando adjunto: $e');
      return null;
    }
  }

  Future<TicketResult<SupportTicketDetail>> _detailCall(
    Future<http.Response> Function() call, {
    Set<int> okStatus = const {200},
  }) async {
    try {
      final res = await call();
      final body = _decode(res.body);
      if (!okStatus.contains(res.statusCode)) {
        return TicketResult.fail(_error(body));
      }
      final data = body['data'];
      if (data is! Map<String, dynamic>) {
        return const TicketResult.fail('Respuesta inesperada del servidor.');
      }
      return TicketResult.ok(SupportTicketDetail.fromJson(data),
          message: body['message']?.toString());
    } catch (e) {
      debugPrint('[Tickets] Error: $e');
      return const TicketResult.fail(
          'No se pudo completar la operación. Revisa tu conexión.');
    }
  }

  static Map<String, dynamic> _decode(String body) {
    if (body.isEmpty) return const {};
    try {
      final json = jsonDecode(body);
      return json is Map<String, dynamic> ? json : const {};
    } catch (_) {
      return const {};
    }
  }

  /// Mensaje de error de la API (incluye errores de validación de ASP.NET).
  static String _error(Map<String, dynamic> body) {
    final errors = body['errors'];
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
    }
    final message = body['message'] ?? body['title'];
    return message?.toString() ?? 'No se pudo completar la operación.';
  }
}
