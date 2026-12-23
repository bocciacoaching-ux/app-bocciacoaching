/// Macro compartido del atleta (`/api/v1/macrocycles/{id}/...`): quién lo
/// edita, sus entrenadores, solicitudes de cambio y el chat del macro.
library;

import 'package:get/get.dart';

String _s(Object? v) => v?.toString() ?? '';
String? _sn(Object? v) => _s(v).trim().isEmpty ? null : _s(v).trim();
DateTime? _dt(Object? v) => _sn(v) == null ? null : DateTime.tryParse(_s(v))?.toLocal();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;
List<Map<String, dynamic>> _maps(Object? v) =>
    (v is List ? v : const []).whereType<Map<String, dynamic>>().toList();

/// Niveles de equipo: clave de la API → nombre.
Map<String, String> get teamLevels => {
      for (final k in ['club', 'liga', 'regional', 'federacion']) k: 'teamLevel.$k'.tr,
    };

String teamLevelLabel(String? level) => teamLevels[level ?? 'club'] ?? 'teamLevel.club'.tr;

class MacroCoach {
  final String userId;
  final String name;
  final String? teamName;
  final String teamLevel;
  final bool verified;
  final bool isEditor;

  MacroCoach.fromJson(Map<String, dynamic> j)
      : userId = _s(j['userId']),
        name = _s(j['name']),
        teamName = _sn(j['teamName']),
        teamLevel = _sn(j['teamLevel']) ?? 'club',
        verified = j['verified'] == true,
        isEditor = j['isEditor'] == true;
}

class MacroCollab {
  final String macrocycleId;
  final String athleteId;
  final String athleteName;
  final String name;
  final bool archived;
  final bool canEdit;
  final MacroCoach? editor;
  final List<MacroCoach> coaches;
  final MacroCoach? pendingEditor;
  final bool transferOfferedToMe;
  final int pendingRequests;
  final int comments;

  MacroCollab.fromJson(Map<String, dynamic> j)
      : macrocycleId = _s(j['macrocycleId']),
        athleteId = _s(j['athleteId']),
        athleteName = _s(j['athleteName']),
        name = _s(j['name']),
        archived = j['archived'] == true,
        canEdit = j['canEdit'] == true,
        editor = j['editor'] is Map<String, dynamic> ? MacroCoach.fromJson(j['editor']) : null,
        coaches = _maps(j['coaches']).map(MacroCoach.fromJson).toList(),
        pendingEditor = j['pendingEditor'] is Map<String, dynamic> ? MacroCoach.fromJson(j['pendingEditor']) : null,
        transferOfferedToMe = j['transferOfferedToMe'] == true,
        pendingRequests = _i(j['pendingRequests']),
        comments = _i(j['comments']);
}

class ChangeRequest {
  final String id;
  final MacroCoach requester;
  final String targetKind;
  final String? targetId;
  final String targetLabel;
  final String field;
  final String? currentValue;
  final String proposedValue;
  final String reason;
  final String status; // pending | accepted | rejected
  final String? decidedByName;
  final DateTime? decidedAt;
  final String? decisionNote;
  final bool autoApplies;
  final int comments;
  final DateTime? createdAt;

  ChangeRequest.fromJson(Map<String, dynamic> j)
      : id = _s(j['changeRequestId']),
        requester = MacroCoach.fromJson(j['requester'] is Map<String, dynamic> ? j['requester'] : const {}),
        targetKind = _sn(j['targetKind']) ?? 'general',
        targetId = _sn(j['targetId']),
        targetLabel = _s(j['targetLabel']),
        field = _sn(j['field']) ?? 'other',
        currentValue = _sn(j['currentValue']),
        proposedValue = _s(j['proposedValue']),
        reason = _s(j['reason']),
        status = _sn(j['status']) ?? 'pending',
        decidedByName = _sn(j['decidedByName']),
        decidedAt = _dt(j['decidedAt']),
        decisionNote = _sn(j['decisionNote']),
        autoApplies = j['autoApplies'] == true,
        comments = _i(j['comments']),
        createdAt = _dt(j['createdAt']);

  bool get pending => status == 'pending';
}

class MacroComment {
  final String id;
  final String? changeRequestId;
  final String authorId;
  final String authorName;
  final String authorLevel;
  final bool authorVerified;
  final bool mine;
  final String text;
  final DateTime createdAt;

  /// Enviado desde este dispositivo y aún sin confirmar por el servidor.
  final bool sending;

  MacroComment.fromJson(Map<String, dynamic> j)
      : id = _s(j['commentId']),
        changeRequestId = _sn(j['changeRequestId']),
        authorId = _s(j['authorId']),
        authorName = _s(j['authorName']),
        authorLevel = _sn(j['authorLevel']) ?? 'club',
        authorVerified = j['authorVerified'] == true,
        mine = j['mine'] == true,
        text = _s(j['text']),
        createdAt = _dt(j['createdAt']) ?? DateTime.now(),
        sending = false;

  MacroComment.local({required this.id, required this.text, this.changeRequestId})
      : authorId = '',
        authorName = 'mco.tu'.tr,
        authorLevel = 'club',
        authorVerified = false,
        mine = true,
        createdAt = DateTime.now(),
        sending = true;
}

class MacroCommentsPage {
  final List<MacroComment> items;
  final DateTime? serverTime;
  final DateTime? requestsStamp;

  MacroCommentsPage.fromJson(Map<String, dynamic> j)
      : items = _maps(j['items']).map(MacroComment.fromJson).toList(),
        serverTime = DateTime.tryParse(_s(j['serverTime'])),
        requestsStamp = DateTime.tryParse(_s(j['requestsStamp']));
}
