/// Tallas y medidas del deportista para la implementación deportiva
/// (uniformes, chaquetas, sudaderas y calzado).
class AthleteSizes {
  final double? heightCm;
  final double? weightKg;
  final String? shirtSize;
  final String? jacketSize;
  final String? pantsSize;
  final String? shoeSize;

  /// Observaciones: adaptaciones por silla de ruedas, prótesis, corte especial…
  final String? notes;

  const AthleteSizes({
    this.heightCm,
    this.weightKg,
    this.shirtSize,
    this.jacketSize,
    this.pantsSize,
    this.shoeSize,
    this.notes,
  });

  static const empty = AthleteSizes();

  /// Tallas de prenda sugeridas (adulto e infantil).
  static const garmentSizes = ['XS', 'S', 'M', 'L', 'XL', 'XXL', 'XXXL', '6', '8', '10', '12', '14', '16'];

  bool get isEmpty =>
      heightCm == null &&
      weightKg == null &&
      _blank(shirtSize) &&
      _blank(jacketSize) &&
      _blank(pantsSize) &&
      _blank(shoeSize) &&
      _blank(notes);

  bool get hasGarments => !_blank(shirtSize) || !_blank(jacketSize) || !_blank(pantsSize) || !_blank(shoeSize);

  /// Índice de masa corporal (null si falta estatura o peso).
  double? get bmi {
    final h = heightCm, w = weightKg;
    if (h == null || w == null || h <= 0) return null;
    final m = h / 100;
    return w / (m * m);
  }

  static bool _blank(String? v) => v == null || v.trim().isEmpty;

  static double? _num(Object? v) {
    if (v == null) return null;
    final d = v is num ? v.toDouble() : double.tryParse(v.toString());
    return d == null || d <= 0 ? null : d;
  }

  static String? _str(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }

  /// Lee los campos de la respuesta del usuario o del miembro de equipo.
  factory AthleteSizes.fromJson(Map<String, dynamic> j) => AthleteSizes(
        heightCm: _num(j['heightCm']),
        weightKg: _num(j['weightKg']),
        shirtSize: _str(j['shirtSize']),
        jacketSize: _str(j['jacketSize']),
        pantsSize: _str(j['pantsSize']),
        shoeSize: _str(j['shoeSize']),
        notes: _str(j['sizeNotes']),
      );

  Map<String, dynamic> toJson() => {
        'heightCm': heightCm,
        'weightKg': weightKg,
        'shirtSize': shirtSize,
        'jacketSize': jacketSize,
        'pantsSize': pantsSize,
        'shoeSize': shoeSize,
        'sizeNotes': notes,
      };

  /// Cuerpo para actualizar el perfil: 0 / vacío borran el valor.
  Map<String, dynamic> toUpdateJson() => {
        'heightCm': heightCm ?? 0,
        'weightKg': weightKg ?? 0,
        'shirtSize': shirtSize ?? '',
        'jacketSize': jacketSize ?? '',
        'pantsSize': pantsSize ?? '',
        'shoeSize': shoeSize ?? '',
        'sizeNotes': notes ?? '',
      };

  static String fmt(double? v, String unit) =>
      v == null ? '—' : '${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1)} $unit';
}
