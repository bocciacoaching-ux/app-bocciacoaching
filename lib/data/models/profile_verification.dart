/// Verificación de perfil (`/api/v1/me/verification`): el usuario demuestra su
/// identidad (documento + selfie) y su rol deportivo; la revisa el back office.
library;

import 'package:get/get.dart';

String _s(Object? v) => v?.toString() ?? '';
String? _sn(Object? v) => _s(v).trim().isEmpty ? null : _s(v).trim();
DateTime? _dt(Object? v) => _sn(v) == null ? null : DateTime.tryParse(_s(v))?.toLocal();
int _i(Object? v) => v is num ? v.toInt() : int.tryParse(_s(v)) ?? 0;

/// Soportes del rol deportivo: clave de la API → (título, descripción).
// Getters (no const): los textos se traducen al idioma actual.
Map<String, (String, String)> get athleteProofs => {
  'clasificacion': ('profileVerification.tarjetaClasificacionFuncional'.tr, 'profileVerification.clasificacionBc1Bc4Vigente'.tr),
  'certificado_club': ('profileVerification.certificadoClubLiga'.tr, 'profileVerification.cartaFirmadaTeAcredite'.tr),
  'aval_entrenador': ('profileVerification.avalTuEntrenadorVerificado'.tr, 'profileVerification.tuEntrenadorLoConfirma'.tr),
};

Map<String, (String, String)> get coachProofs => {
  'certificado_liga': ('profileVerification.certificadoLigaFederacion'.tr, 'profileVerification.teAcrediteComoEntrenador'.tr),
  'titulo': ('profileVerification.tituloCursoEntrenador'.tr, 'profileVerification.licenciaturaDeporteCursoBisfed'.tr),
  'carta_club': ('profileVerification.cartaClub'.tr, 'profileVerification.firmadaPorPresidenteRepresentant'.tr),
};

Map<String, String> get documentTypes => {
  'CC': 'editProfile.docCC'.tr,
  'TI': 'editProfile.docTI'.tr,
  'CE': 'editProfile.docCE'.tr,
  'PA': 'editProfile.docPA'.tr,
  'PPT': 'editProfile.docPPT'.tr,
};

class VerificationCoach {
  final String userId;
  final String name;
  final String? teamName;

  VerificationCoach.fromJson(Map<String, dynamic> j)
      : userId = _s(j['userId']),
        name = _s(j['name']),
        teamName = _sn(j['teamName']);
}

/// Estado de la verificación del usuario autenticado.
class MyVerification {
  /// none | pending | approved | rejected | more_info
  final String status;

  /// atleta | entrenador
  final String role;
  final DateTime? verifiedAt;
  final String? summary;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? reviewNote;
  final String? proofKind;
  final String? endorsementStatus;
  final String? endorserName;
  final List<VerificationCoach> eligibleCoaches;
  final String? fullName;
  final DateTime? birthDate;
  final String? category;
  final String? club;

  MyVerification.fromJson(Map<String, dynamic> j)
      : status = _sn(j['status']) ?? 'none',
        role = _sn(j['role']) ?? 'atleta',
        verifiedAt = _dt(j['verifiedAt']),
        summary = _sn(j['summary']),
        submittedAt = _dt(j['submittedAt']),
        reviewedAt = _dt(j['reviewedAt']),
        reviewNote = _sn(j['reviewNote']),
        proofKind = _sn(j['proofKind']),
        endorsementStatus = _sn(j['endorsementStatus']),
        endorserName = _sn(j['endorserName']),
        eligibleCoaches = (j['eligibleCoaches'] is List ? j['eligibleCoaches'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(VerificationCoach.fromJson)
            .toList(),
        fullName = _sn(j['fullName']),
        birthDate = _dt(j['birthDate']),
        category = _sn(j['category']),
        club = _sn(j['club']);

  bool get isCoach => role == 'entrenador';
  bool get isVerified => status == 'approved' && verifiedAt != null;
  bool get inReview => status == 'pending';

  /// Puede enviar (o reenviar) la solicitud.
  bool get canSubmit => status == 'none' || status == 'rejected' || status == 'more_info';
}

/// Atleta que le pidió un aval al entrenador.
class EndorsementRequest {
  final String verificationId;
  final String athleteId;
  final String athleteName;
  final String? category;
  final String? club;
  final String? teamName;
  final DateTime? memberSince;
  final int sessions;
  final DateTime? submittedAt;

  EndorsementRequest.fromJson(Map<String, dynamic> j)
      : verificationId = _s(j['verificationId']),
        athleteId = _s(j['athleteId']),
        athleteName = _s(j['athleteName']),
        category = _sn(j['category']),
        club = _sn(j['club']),
        teamName = _sn(j['teamName']),
        memberSince = _dt(j['memberSince']),
        sessions = _i(j['sessions']),
        submittedAt = _dt(j['submittedAt']);
}

/// Archivo para enviar: tipo (doc_front, doc_back, selfie, proof) y data URL.
class VerificationUpload {
  final String kind;
  final String dataUrl;
  const VerificationUpload(this.kind, this.dataUrl);

  Map<String, dynamic> toJson() => {'kind': kind, 'data': dataUrl};
}
