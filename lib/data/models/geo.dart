/// División política: países ISO 3166-1, primer nivel ISO 3166-2 y
/// municipios de Colombia (DIVIPOLA del DANE), Brasil (IBGE) y localidades de
/// Argentina (INDEC, 8 dígitos). Ver `GET /api/v1/geo`.
library;

class GeoCountry {
  final String code; // ISO 3166-1 alfa-2 (CO)
  final String alpha3;
  final String name;
  final String nameEn;
  final String flag;
  final String? subdivisionLabel; // Departamento, Estado, Provincia...
  final bool hasMunicipalities;
  /// Segundo nivel: "Municipio" (Colombia, Brasil) o "Localidad" (Argentina).
  final String? municipalityLabel;

  const GeoCountry({
    required this.code,
    this.alpha3 = '',
    required this.name,
    this.nameEn = '',
    this.flag = '',
    this.subdivisionLabel,
    this.hasMunicipalities = false,
    this.municipalityLabel,
  });

  String get municipalityTitle => (municipalityLabel ?? '').isEmpty ? 'Municipio' : municipalityLabel!;

  factory GeoCountry.fromJson(Map<String, dynamic> j) => GeoCountry(
        code: (j['code'] ?? '').toString(),
        alpha3: (j['alpha3'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        nameEn: (j['nameEn'] ?? '').toString(),
        flag: (j['flag'] ?? '').toString(),
        subdivisionLabel: j['subdivisionLabel']?.toString(),
        hasMunicipalities: j['hasMunicipalities'] == true,
        municipalityLabel: j['municipalityLabel']?.toString(),
      );
}

class GeoSubdivision {
  final String code; // ISO 3166-2 (CO-COR)
  final String country;
  final String name;
  final String type;

  const GeoSubdivision({required this.code, required this.country, required this.name, this.type = ''});

  factory GeoSubdivision.fromJson(Map<String, dynamic> j) => GeoSubdivision(
        code: (j['code'] ?? '').toString(),
        country: (j['country'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        type: (j['type'] ?? '').toString(),
      );
}

class GeoMunicipality {
  final String code; // DIVIPOLA (23001), IBGE (3550308), INDEC (82084270) o país + código: CL13101, PE150122, VE0101, MX19039
  final String subdivision;
  final String name;
  final String type;

  const GeoMunicipality({required this.code, required this.subdivision, required this.name, this.type = ''});

  factory GeoMunicipality.fromJson(Map<String, dynamic> j) => GeoMunicipality(
        code: (j['code'] ?? '').toString(),
        subdivision: (j['subdivision'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        type: (j['type'] ?? '').toString(),
      );
}

/// Ubicación elegida: códigos del catálogo y nombres para mostrar.
class GeoLocation {
  final String? countryCode;
  final String? countryName;
  final String? subdivisionCode;
  final String? subdivisionName;
  final String? municipalityCode;
  final String? municipalityName;

  /// Ciudad escrita a mano (países sin municipios en el catálogo).
  final String? city;

  const GeoLocation({
    this.countryCode,
    this.countryName,
    this.subdivisionCode,
    this.subdivisionName,
    this.municipalityCode,
    this.municipalityName,
    this.city,
  });

  static const empty = GeoLocation();

  bool get isEmpty => countryCode == null;

  /// Código más específico: municipio, departamento o país.
  String? get placeCode => municipalityCode ?? subdivisionCode ?? countryCode;

  /// "Montería, Córdoba, Colombia".
  String get display => [municipalityName ?? city, subdivisionName, countryName]
      .where((s) => s != null && s.trim().isNotEmpty)
      .join(', ');

  /// "Montería, Córdoba" (sin el país).
  String get shortDisplay {
    final parts = [municipalityName ?? city, subdivisionName].where((s) => s != null && s.trim().isNotEmpty).toList();
    return parts.isEmpty ? (countryName ?? '') : parts.join(', ');
  }

  factory GeoLocation.fromJson(Map<String, dynamic> j) {
    String? s(String k) {
      final v = j[k]?.toString();
      return v == null || v.isEmpty ? null : v;
    }

    return GeoLocation(
      countryCode: s('countryCode'),
      countryName: s('countryName'),
      subdivisionCode: s('subdivisionCode'),
      subdivisionName: s('subdivisionName'),
      municipalityCode: s('municipalityCode'),
      municipalityName: s('municipalityName'),
      city: s('city'),
    );
  }

  /// Campos que espera la API en usuarios y equipos.
  Map<String, dynamic> toApi() => {
        'countryCode': countryCode ?? '',
        'subdivisionCode': subdivisionCode ?? '',
        'municipalityCode': municipalityCode ?? '',
        'city': city ?? '',
      };

  @override
  bool operator ==(Object other) =>
      other is GeoLocation &&
      other.countryCode == countryCode &&
      other.subdivisionCode == subdivisionCode &&
      other.municipalityCode == municipalityCode &&
      other.city == city;

  @override
  int get hashCode => Object.hash(countryCode, subdivisionCode, municipalityCode, city);
}

/// Bandera (emoji) de un código de país ISO de 2 letras, p. ej. `CO` → 🇨🇴.
/// Devuelve `''` si el código no es válido.
String flagFromCountryCode(String? code) {
  final c = (code ?? '').trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(c)) return '';
  return String.fromCharCodes(c.codeUnits.map((u) => 0x1F1E6 + u - 0x41));
}
