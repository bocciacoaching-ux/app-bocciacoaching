import '../../core/services/plan_payment_service.dart' show formatMoney;

/// Moneda del país del usuario con la tasa del día. Es una referencia: los
/// planes se cobran en dólares.
class LocalCurrency {
  final String code;

  /// Unidades de [code] por 1 USD.
  final double rate;
  final DateTime? updatedAt;

  const LocalCurrency({required this.code, required this.rate, this.updatedAt});

  /// `null` si la API no manda la moneda (país desconocido, usa dólares o sin tasa).
  static LocalCurrency? fromJson(Object? json) {
    if (json is! Map) return null;
    final code = json['currency']?.toString() ?? '';
    final rate = (json['rate'] as num?)?.toDouble() ?? 0;
    if (code.isEmpty || rate <= 0) return null;
    final at = DateTime.tryParse(json['updatedAt']?.toString() ?? '');
    return LocalCurrency(code: code, rate: rate, updatedAt: at);
  }

  /// "≈ 41.200 COP" a partir de centavos de dólar.
  String approx(int usdCents) => '≈ ${formatMoney(convertUsd(usdCents, code, rate), code)}';

  /// Centavos de dólar → centavos de [code], sin decimales que den falsa
  /// precisión: pesos colombianos a la centena; montos grandes, a la unidad.
  static int convertUsd(int usdCents, String code, double rate) {
    final value = usdCents / 100 * rate;
    if (code == 'COP') return (value / 100).round() * 100 * 100;
    if (value >= 1000) return value.round() * 100;
    return (value * 100).round();
  }
}
