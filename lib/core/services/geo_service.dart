import 'dart:convert';

import '../../data/models/geo.dart';
import '../constants/app_config.dart';
import '../network/http_logger.dart';

/// Catálogo de división política (`/api/v1/geo`, público). Guarda en memoria
/// lo que ya se pidió: el catálogo casi nunca cambia.
class GeoService {
  GeoService._();
  static final GeoService instance = GeoService._();

  /// Código de municipio del catálogo: DIVIPOLA (5 dígitos), IBGE (7), INDEC (8)
  /// o prefijo ISO del país + código oficial de 3 a 6 dígitos (CL13101,
  /// PE150122, VE0101, MX19039 y los países que se agreguen).
  /// Debe coincidir con tools/geo/geo_catalog.py de la API.
  static final RegExp municipalityCodePattern =
      RegExp(r'^(\d{5}(\d{2,3})?|[A-Z]{2}\d{3,6})$');

  String get _base => '${AppConfig.baseUrl}/v1/geo';

  List<GeoCountry>? _countries;
  Future<List<GeoCountry>>? _countriesLoading;
  final Map<String, List<GeoSubdivision>> _subs = {};
  final Map<String, List<GeoMunicipality>> _muns = {};
  final Map<String, GeoLocation> _resolved = {};

  /// Versión del catálogo (`GET /geo`, sin caché). Va en `?v=` para que el
  /// navegador no reutilice respuestas guardadas de un catálogo anterior
  /// (por ejemplo, antes de que existieran los municipios de Brasil).
  String? _version;
  Future<String?>? _versionLoading;

  Future<String?> _catalogVersion() {
    if (_version != null) return Future.value(_version);
    return _versionLoading ??= _get(_base).then((d) {
      final v = d is Map ? d['version']?.toString() : null;
      return _version = (v == null || v.isEmpty) ? null : v;
    }).catchError((_) => null).whenComplete(() => _versionLoading = null);
  }

  /// [path] con `?v=<versión>` (o `&v=`) cuando se conoce la versión.
  Future<String> _versioned(String path) async {
    final v = await _catalogVersion();
    final url = '$_base$path';
    if (v == null) return url;
    return '$url${url.contains('?') ? '&' : '?'}v=${Uri.encodeQueryComponent(v)}';
  }

  /// Olvida lo guardado en memoria (p. ej. tras desplegar un catálogo nuevo).
  void clearCache() {
    _countries = null;
    _version = null;
    _subs.clear();
    _muns.clear();
    _resolved.clear();
  }

  /// Países ordenados por nombre (Colombia primero).
  Future<List<GeoCountry>> countries() {
    if (_countries != null) return Future.value(_countries);
    return _countriesLoading ??= _versioned('/countries').then(_get).then((d) {
      final list = (d as List).map((e) => GeoCountry.fromJson(e as Map<String, dynamic>)).toList();
      final co = list.where((c) => c.code == 'CO');
      _countries = [...co, ...list.where((c) => c.code != 'CO')];
      return _countries!;
    }).whenComplete(() => _countriesLoading = null);
  }

  Future<GeoCountry?> country(String? code) async {
    if (code == null || code.isEmpty) return null;
    final list = await countries();
    for (final c in list) {
      if (c.code == code.toUpperCase()) return c;
    }
    return null;
  }

  Future<List<GeoSubdivision>> subdivisions(String countryCode) async {
    final key = countryCode.toUpperCase();
    final cached = _subs[key];
    if (cached != null) return cached;
    final d = await _get(await _versioned('/countries/$key/subdivisions'));
    return _subs[key] = (d as List).map((e) => GeoSubdivision.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<List<GeoMunicipality>> municipalities(String subdivisionCode) async {
    final key = subdivisionCode.toUpperCase();
    final cached = _muns[key];
    if (cached != null) return cached;
    final d = await _get(await _versioned('/subdivisions/$key/municipalities'));
    return _muns[key] = (d as List).map((e) => GeoMunicipality.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Municipios y departamentos que contienen [query] (autocompletar).
  Future<List<GeoLocation>> search(String query, {String? country, int limit = 20}) async {
    final uri = Uri.parse('$_base/search').replace(queryParameters: {
      'q': query,
      if (country != null) 'country': country,
      'limit': '$limit',
    });
    final d = await _get(uri.toString());
    return (d as List).map((e) => GeoLocation.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Nombres de una ubicación guardada con códigos.
  Future<GeoLocation> resolve({String? countryCode, String? subdivisionCode, String? municipalityCode, String? city}) async {
    final key = '$countryCode|$subdivisionCode|$municipalityCode|$city';
    final cached = _resolved[key];
    if (cached != null) return cached;
    if ((countryCode ?? '').isEmpty && (subdivisionCode ?? '').isEmpty && (municipalityCode ?? '').isEmpty) {
      return GeoLocation(city: city);
    }
    final uri = Uri.parse('$_base/resolve').replace(queryParameters: {
      if ((countryCode ?? '').isNotEmpty) 'country': countryCode,
      if ((subdivisionCode ?? '').isNotEmpty) 'subdivision': subdivisionCode,
      if ((municipalityCode ?? '').isNotEmpty) 'municipality': municipalityCode,
      if ((city ?? '').isNotEmpty) 'city': city,
    });
    final d = await _get(uri.toString());
    return _resolved[key] = GeoLocation.fromJson(d as Map<String, dynamic>);
  }

  /// Ubicación a partir de un único código de lugar: municipio (ver
  /// [municipalityCodePattern]), departamento/estado (ISO 3166-2) o país.
  Future<GeoLocation?> resolvePlace(String? code) async {
    if (code == null || code.trim().isEmpty) return null;
    final c = code.trim().toUpperCase();
    try {
      if (municipalityCodePattern.hasMatch(c)) return await resolve(municipalityCode: c);
      if (c.contains('-')) return await resolve(subdivisionCode: c);
      return await resolve(countryCode: c);
    } catch (_) {
      return null;
    }
  }

  Future<Object?> _get(String url) async {
    final res = await HttpLogger.get(Uri.parse(url), headers: const {'Accept': 'application/json'}, showErrorNotices: false);
    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300 && body is Map && body['success'] != false) {
      return body['data'];
    }
    final msg = body is Map ? body['message']?.toString() : null;
    throw GeoException(res.statusCode == 404 && msg == null
        ? 'El servidor aún no tiene el catálogo geográfico. Despliega la API.'
        : msg ?? 'No se pudo cargar la ubicación.');
  }
}

class GeoException implements Exception {
  final String message;
  const GeoException(this.message);
  @override
  String toString() => message;
}
