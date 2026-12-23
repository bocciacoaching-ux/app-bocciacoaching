/// Doble carga: días en los que el atleta tiene compromiso con la Selección
/// (equipo de nivel federación) y las autorizaciones para programarle sesión
/// desde otro equipo (`/api/v1/double-load`).
library;

import 'package:get/get.dart';

String _s(dynamic v) => v?.toString() ?? '';
DateTime? _d(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

/// Estados de una solicitud.
class DoubleLoadStatus {
  static const notRequested = 'sin_pedir';
  static const pending = 'pendiente';
  static const approved = 'aprobada';
  static const rejected = 'rechazada';
  static const cancelled = 'cancelada';
}

/// Día de la semana con compromiso de la Selección.
class DoubleLoadDay {
  /// lunes … domingo.
  final String day;
  final DateTime? date;
  final String nationalTeamId;
  final String nationalTeamName;

  /// "Sesión de la Selección", "Concentración: Bogotá"…
  final String detail;
  final String status;
  final String? requestId;
  final String? decisionNote;

  const DoubleLoadDay({
    required this.day,
    required this.date,
    required this.nationalTeamId,
    required this.nationalTeamName,
    required this.detail,
    required this.status,
    this.requestId,
    this.decisionNote,
  });

  /// Sin autorización aprobada no se puede programar ese día.
  bool get blocked => status != DoubleLoadStatus.approved;
  bool get pending => status == DoubleLoadStatus.pending;
  bool get rejected => status == DoubleLoadStatus.rejected;
  bool get approved => status == DoubleLoadStatus.approved;

  factory DoubleLoadDay.fromJson(Map<String, dynamic> j) => DoubleLoadDay(
        day: _s(j['day']),
        date: _d(j['date']),
        nationalTeamId: _s(j['nationalTeamId']),
        nationalTeamName: _s(j['nationalTeamName']),
        detail: _s(j['detail']),
        status: _s(j['status']).isEmpty ? DoubleLoadStatus.notRequested : _s(j['status']),
        requestId: j['requestId']?.toString(),
        decisionNote: j['decisionNote']?.toString(),
      );
}

/// Solicitud de doble carga (recibida por la Selección o enviada por mí).
class DoubleLoadRequest {
  final String requestId;
  final String athleteId;
  final String athleteName;
  final DateTime? date;
  final String requesterId;
  final String requesterName;
  final String requesterTeamName;

  /// club | liga | regional.
  final String requesterTeamLevel;
  final String microcycleId;
  final String nationalTeamName;
  final String? nationalDetail;
  final String? reason;
  final String status;
  final String? decidedByName;
  final DateTime? decidedAt;
  final String? decisionNote;
  final bool canDecide;
  final bool canCancel;

  const DoubleLoadRequest({
    required this.requestId,
    required this.athleteId,
    required this.athleteName,
    required this.date,
    required this.requesterId,
    required this.requesterName,
    required this.requesterTeamName,
    required this.requesterTeamLevel,
    required this.microcycleId,
    required this.nationalTeamName,
    required this.status,
    this.nationalDetail,
    this.reason,
    this.decidedByName,
    this.decidedAt,
    this.decisionNote,
    this.canDecide = false,
    this.canCancel = false,
  });

  bool get pending => status == DoubleLoadStatus.pending;

  String get levelLabel => switch (requesterTeamLevel) {
        'regional' => 'teamLevel.regional'.tr,
        'liga' => 'teamLevel.liga'.tr,
        'federacion' => 'ent.kind.federacion'.tr,
        _ => 'ent.kind.club'.tr,
      };

  factory DoubleLoadRequest.fromJson(Map<String, dynamic> j) => DoubleLoadRequest(
        requestId: _s(j['requestId']),
        athleteId: _s(j['athleteId']),
        athleteName: _s(j['athleteName']),
        date: _d(j['date']),
        requesterId: _s(j['requesterId']),
        requesterName: _s(j['requesterName']),
        requesterTeamName: _s(j['requesterTeamName']),
        requesterTeamLevel: _s(j['requesterTeamLevel']),
        microcycleId: _s(j['microcycleId']),
        nationalTeamName: _s(j['nationalTeamName']),
        nationalDetail: j['nationalDetail']?.toString(),
        reason: j['reason']?.toString(),
        status: _s(j['status']),
        decidedByName: j['decidedByName']?.toString(),
        decidedAt: _d(j['decidedAt']),
        decisionNote: j['decisionNote']?.toString(),
        canDecide: j['canDecide'] == true,
        canCancel: j['canCancel'] == true,
      );
}

class DoubleLoadInbox {
  final List<DoubleLoadRequest> incoming;
  final List<DoubleLoadRequest> outgoing;
  final int pendingIncoming;

  const DoubleLoadInbox({this.incoming = const [], this.outgoing = const [], this.pendingIncoming = 0});

  factory DoubleLoadInbox.fromJson(Map<String, dynamic> j) {
    List<DoubleLoadRequest> list(dynamic v) => v is List
        ? v.whereType<Map<String, dynamic>>().map(DoubleLoadRequest.fromJson).toList()
        : const [];
    return DoubleLoadInbox(
      incoming: list(j['incoming']),
      outgoing: list(j['outgoing']),
      pendingIncoming: (j['pendingIncoming'] as num?)?.toInt() ?? 0,
    );
  }
}
