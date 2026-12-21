import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/app_config.dart';
import '../network/http_logger.dart';

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;
int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// "40.000 COP" / "9,99 USD" a partir de centavos.
String formatMoney(int cents, String currency) {
  final value = cents / 100;
  final whole = value.truncate();
  final digits = whole.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  final cents2 = ((value - whole).abs() * 100).round();
  final decimals = cents2 == 0 ? '' : ',${cents2.toString().padLeft(2, '0')}';
  return '${whole < 0 ? '-' : ''}$buf$decimals $currency';
}

/// Plan que se puede pagar (precios en centavos de USD).
class PayablePlan {
  final String id;
  final String name;
  final String? description;
  final int monthlyPriceInCents;
  final int annualPriceInCents;

  const PayablePlan({
    required this.id,
    required this.name,
    this.description,
    required this.monthlyPriceInCents,
    required this.annualPriceInCents,
  });

  int priceFor(String period) => period == 'annual' ? annualPriceInCents : monthlyPriceInCents;

  /// Meses que se ahorran al pagar el año (0 si no hay descuento).
  int get annualFreeMonths {
    if (monthlyPriceInCents <= 0) return 0;
    final saved = monthlyPriceInCents * 12 - annualPriceInCents;
    return saved <= 0 ? 0 : (saved / monthlyPriceInCents).round();
  }

  factory PayablePlan.fromJson(Map<String, dynamic> j) => PayablePlan(
        id: '${j['subscriptionTypeId']}',
        name: '${j['name'] ?? ''}',
        description: j['description'] as String?,
        monthlyPriceInCents: _int(j['monthlyPriceInCents']),
        annualPriceInCents: _int(j['annualPriceInCents']),
      );
}

/// Medio de pago (cuenta bancaria, Nequi, PayPal...) con los datos para pagar.
class PaymentMethodInfo {
  final String key;
  final String name;
  final String details;
  final String? link;
  final String currency;

  const PaymentMethodInfo({
    required this.key,
    required this.name,
    required this.details,
    this.link,
    required this.currency,
  });

  factory PaymentMethodInfo.fromJson(Map<String, dynamic> j) => PaymentMethodInfo(
        key: '${j['key']}',
        name: '${j['name'] ?? ''}',
        details: '${j['details'] ?? ''}',
        link: (j['link'] as String?)?.trim().isEmpty ?? true ? null : j['link'] as String,
        currency: '${j['currency'] ?? 'COP'}',
      );
}

/// Pago que reportó el usuario.
class ManualPaymentInfo {
  final String id;
  final String planName;
  final String period;
  final String methodName;
  final int amountInCents;
  final String currency;
  final String status;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;
  final String? rejectReason;
  final DateTime? activatedUntil;

  const ManualPaymentInfo({
    required this.id,
    required this.planName,
    required this.period,
    required this.methodName,
    required this.amountInCents,
    required this.currency,
    required this.status,
    this.submittedAt,
    this.reviewedAt,
    this.rejectReason,
    this.activatedUntil,
  });

  String get amountLabel => formatMoney(amountInCents, currency);
  String get periodLabel => period == 'annual' ? 'anual' : 'mensual';

  factory ManualPaymentInfo.fromJson(Map<String, dynamic> j) => ManualPaymentInfo(
        id: '${j['manualPaymentId']}',
        planName: '${j['planName'] ?? ''}',
        period: '${j['period'] ?? 'monthly'}',
        methodName: '${j['methodName'] ?? ''}',
        amountInCents: _int(j['amountInCents']),
        currency: '${j['currency'] ?? 'COP'}',
        status: '${j['status'] ?? 'pending'}',
        submittedAt: _date(j['submittedAt']),
        reviewedAt: _date(j['reviewedAt']),
        rejectReason: j['rejectReason'] as String?,
        activatedUntil: _date(j['activatedUntil']),
      );
}

/// Estado de los pagos del usuario: planes, medios de pago y su último pago.
class MyPlanPayments {
  final String? currentPlanName;
  final String? currentPlanId;
  final DateTime? currentPlanEndDate;
  final String priceCurrency;
  final List<PayablePlan> plans;
  final List<PaymentMethodInfo> methods;
  final ManualPaymentInfo? pending;
  final ManualPaymentInfo? last;

  const MyPlanPayments({
    this.currentPlanName,
    this.currentPlanId,
    this.currentPlanEndDate,
    this.priceCurrency = 'USD',
    this.plans = const [],
    this.methods = const [],
    this.pending,
    this.last,
  });

  /// Se puede pagar: hay planes, medios activos y ningún pago en revisión.
  bool get canPay => pending == null && plans.isNotEmpty && methods.isNotEmpty;

  factory MyPlanPayments.fromJson(Map<String, dynamic> j) => MyPlanPayments(
        currentPlanName: j['currentPlanName'] as String?,
        currentPlanId: j['currentPlanId']?.toString(),
        currentPlanEndDate: _date(j['currentPlanEndDate']),
        priceCurrency: '${j['priceCurrency'] ?? 'USD'}',
        plans: (j['plans'] as List? ?? const []).whereType<Map<String, dynamic>>().map(PayablePlan.fromJson).toList(),
        methods: (j['methods'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(PaymentMethodInfo.fromJson)
            .toList(),
        pending: j['pending'] is Map<String, dynamic> ? ManualPaymentInfo.fromJson(j['pending']) : null,
        last: j['last'] is Map<String, dynamic> ? ManualPaymentInfo.fromJson(j['last']) : null,
      );
}

class PlanPaymentResult<T> {
  final T? data;
  final String? error;
  const PlanPaymentResult({this.data, this.error});
  bool get ok => error == null && data != null;
}

/// Pago de planes por transferencia, Nequi, PayPal...: el usuario reporta el
/// pago con su comprobante y el equipo lo valida en el back office.
class PlanPaymentService {
  PlanPaymentService._();
  static final PlanPaymentService instance = PlanPaymentService._();

  String get _base => '${AppConfig.baseUrl}/v1/me/plan-payments';
  static const _json = {'Content-Type': 'application/json'};

  Future<PlanPaymentResult<MyPlanPayments>> mine() =>
      _call(() => HttpLogger.get(Uri.parse(_base), showErrorNotices: false), 'No se pudo cargar tu plan.');

  Future<PlanPaymentResult<MyPlanPayments>> submit({
    required String planId,
    required String period,
    required String method,
    required double amount,
    required String currency,
    required DateTime paidAt,
    String? reference,
    String? note,
    required String receiptDataUrl,
  }) =>
      _call(
        () => HttpLogger.post(Uri.parse(_base),
            headers: _json,
            showErrorNotices: false,
            body: jsonEncode({
              'subscriptionTypeId': planId,
              'period': period,
              'method': method,
              'amount': amount,
              'currency': currency,
              // Mediodía en Colombia: la fecha no cambia de día por la zona horaria.
              'paidAt': DateTime.utc(paidAt.year, paidAt.month, paidAt.day, 17).toIso8601String(),
              'reference': reference,
              'note': note,
              'receipt': receiptDataUrl,
            })),
        'No se pudo enviar el pago.',
      );

  Future<PlanPaymentResult<MyPlanPayments>> cancel(String id) => _call(
        () => HttpLogger.delete(Uri.parse('$_base/$id'), showErrorNotices: false),
        'No se pudo cancelar el envío.',
      );

  Future<PlanPaymentResult<MyPlanPayments>> _call(Future<http.Response> Function() request, String fallback) async {
    try {
      final res = await request();
      final body = res.body.isEmpty ? null : jsonDecode(res.body);
      final message = body is Map ? body['message']?.toString() : null;
      if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false && body['data'] is Map) {
        return PlanPaymentResult(data: MyPlanPayments.fromJson(Map<String, dynamic>.from(body['data'] as Map)));
      }
      if ((res.statusCode == 404 && message == null) || res.statusCode == 405) {
        return const PlanPaymentResult(error: 'El servidor aún no tiene los pagos de planes. Despliega la API.');
      }
      if (res.statusCode == 413) {
        return const PlanPaymentResult(error: 'El comprobante pesa demasiado. Usa una foto más liviana.');
      }
      return PlanPaymentResult(error: message ?? fallback);
    } catch (_) {
      return const PlanPaymentResult(error: 'Sin conexión con el servidor. Revisa tu internet.');
    }
  }
}
