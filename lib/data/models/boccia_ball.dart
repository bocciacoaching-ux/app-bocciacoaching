/// Bocias del atleta BC3 y su calibración (`/api/v1/me/boccia-balls`).
///
/// Cada bola se suelta en caída libre por la rampa: con las mediciones
/// (altura → distancia, ambas en cm) la API ajusta una recta por bola y estima
/// a qué altura soltarla para que llegue a cada distancia (150 a 1000 cm).
library;

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
double? _dN(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String _s(Object? v) => v?.toString() ?? '';

DateTime? _dt(Object? v) {
  final s = _s(v).trim();
  return s.isEmpty ? null : DateTime.tryParse(s);
}

/// Distancias objetivo del documento: 150 a 1000 cm cada 50 cm.
final List<double> ballTargetDistances = [for (var i = 3; i <= 20; i++) i * 50.0];

class BallPoint {
  final String id;
  final double heightCm;
  final double distanceCm;
  final DateTime? measuredAt;

  BallPoint.fromJson(Map<String, dynamic> j)
      : id = _s(j['bocciaBallCalibrationId']),
        heightCm = _dN(j['rampHeightCm']) ?? 0,
        distanceCm = _dN(j['distanceCm']) ?? 0,
        measuredAt = _dt(j['measuredAt']);
}

class BallEstimate {
  final double distanceCm;
  final double heightCm;

  /// Fuera del rango medido: verificar en pista.
  final bool extrapolated;

  BallEstimate.fromJson(Map<String, dynamic> j)
      : distanceCm = _dN(j['distanceCm']) ?? 0,
        heightCm = _dN(j['heightCm']) ?? 0,
        extrapolated = j['extrapolated'] == true;
}

class BocciaBall {
  final String id;
  final String color; // roja | azul
  final String name;
  final String? notes;
  final bool selected;
  final List<BallPoint> points;
  final double? slope;
  final double? intercept;
  final double? r2;
  final double? minDistanceCm;
  final double? maxDistanceCm;
  final List<BallEstimate> estimates;

  BocciaBall.fromJson(Map<String, dynamic> j)
      : id = _s(j['bocciaBallId']),
        color = _s(j['color']).isEmpty ? 'roja' : _s(j['color']),
        name = _s(j['name']),
        notes = _s(j['notes']).trim().isEmpty ? null : _s(j['notes']).trim(),
        selected = j['selected'] == true,
        points = (j['points'] is List ? j['points'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(BallPoint.fromJson)
            .toList(),
        slope = _dN(j['slope']),
        intercept = _dN(j['intercept']),
        r2 = _dN(j['r2']),
        minDistanceCm = _dN(j['minDistanceCm']),
        maxDistanceCm = _dN(j['maxDistanceCm']),
        estimates = (j['estimates'] is List ? j['estimates'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(BallEstimate.fromJson)
            .toList();

  bool get isRed => color == 'roja';
  bool get calibrated => estimates.isNotEmpty;

  /// Altura estimada para [distanceCm] (null si la bola no tiene mediciones).
  BallEstimate? estimateFor(double distanceCm) {
    for (final e in estimates) {
      if ((e.distanceCm - distanceCm).abs() < 0.5) return e;
    }
    return null;
  }
}

/// "72.5 cm" / "450 cm" sin decimales de sobra.
String fmtCm(double v) => v == v.roundToDouble() ? '${v.round()} cm' : '${v.toStringAsFixed(1)} cm';
