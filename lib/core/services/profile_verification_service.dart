import 'package:get/get.dart';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../data/models/profile_verification.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

class VerificationResult<T> {
  final T? data;
  final String? error;
  final String? message;
  const VerificationResult({this.data, this.error, this.message});
  bool get ok => error == null && data != null;
}

/// Verificación de perfil y avales del entrenador.
class ProfileVerificationService {
  ProfileVerificationService._();
  static final ProfileVerificationService instance = ProfileVerificationService._();

  String get _me => '${AppConfig.baseUrl}/v1/me/verification';
  String get _coach => '${AppConfig.baseUrl}/v1/coach/verification/endorsements';
  static const _json = {'Content-Type': 'application/json'};

  Future<VerificationResult<MyVerification>> mine() => _call(
        () => HttpLogger.get(Uri.parse(_me), showErrorNotices: false),
        (d) => MyVerification.fromJson(d as Map<String, dynamic>),
        'profileVerification.noPudoCargarTu'.tr,
      );

  Future<VerificationResult<MyVerification>> submit({
    required String fullName,
    DateTime? birthDate,
    required String documentType,
    required String documentNumber,
    String? category,
    String? club,
    required String proofKind,
    String? endorserCoachId,
    required List<VerificationUpload> files,
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse(_me),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'fullName': fullName,
              'birthDate': birthDate == null
                  ? null
                  : DateTime.utc(birthDate.year, birthDate.month, birthDate.day).toIso8601String(),
              'documentType': documentType,
              'documentNumber': documentNumber,
              'category': category,
              'club': club,
              'proofKind': proofKind,
              'endorserCoachId': endorserCoachId,
              'consent': true,
              'files': files.map((f) => f.toJson()).toList(),
            })),
        (d) => MyVerification.fromJson(d as Map<String, dynamic>),
        'profileVerification.noPudoEnviarVerificacion'.tr,
      );

  Future<VerificationResult<MyVerification>> cancel() => _call(
        () => HttpLogger.delete(Uri.parse(_me), showErrorNotices: false),
        (d) => MyVerification.fromJson(d as Map<String, dynamic>),
        'profileVerification.noPudoCancelarSolicitud'.tr,
      );

  Future<VerificationResult<List<EndorsementRequest>>> endorsements() => _call(
        () => HttpLogger.get(Uri.parse(_coach), showErrorNotices: false),
        (d) => (d as List).whereType<Map<String, dynamic>>().map(EndorsementRequest.fromJson).toList(),
        'profileVerification.noPudieronCargarAvales'.tr,
      );

  Future<VerificationResult<bool>> endorse(String verificationId, bool accept) => _call(
        () => HttpLogger.post(Uri.parse('$_coach/$verificationId'),
            headers: _json, showErrorNotices: false, body: jsonEncode({'accept': accept})),
        (_) => true,
        'profileVerification.noPudoRegistrarTu'.tr,
      );

  Future<VerificationResult<T>> _call<T>(
    Future<http.Response> Function() request,
    T Function(Object? data) parse,
    String fallback,
  ) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
        return VerificationResult(data: parse(body['data']), message: message);
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return VerificationResult(error: 'profileVerification.servidorAunNoTiene'.tr);
      }
      if (res.statusCode == 413) {
        return VerificationResult(error: 'profileVerification.fotosPesanDemasiadoTomalas'.tr);
      }
      return VerificationResult(error: message ?? fallback);
    } catch (_) {
      return VerificationResult(error: 'profileVerification.sinConexionConServidor'.tr);
    }
  }
}
