/// Bocias del atleta BC3 y su calibración (`/api/v1/me/boccia-balls`).
///
/// Cada bola se suelta en caída libre por la rampa: con las mediciones
/// (altura → distancia, ambas en cm) la API ajusta una recta por bola y estima
/// a qué altura soltarla para que llegue a cada distancia (150 a 1000 cm).
library;

import 'package:get/get.dart';

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
double? _dN(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String _s(Object? v) => v?.toString() ?? '';

DateTime? _dt(Object? v) {
  final s = _s(v).trim();
  return s.isEmpty ? null : DateTime.tryParse(s);
}

/// Distancias objetivo del documento: 150 a 1000 cm cada 50 cm.
final List<double> ballTargetDistances = [for (var i = 3; i <= 20; i++) i * 50.0];

/// Dureza de la bola (de la más blanda a la más dura).
enum BallHardness {
  muyBlanda('muy_blanda'),
  blanda('blanda'),
  media('media'),
  dura('dura'),
  muyDura('muy_dura');

  final String key;
  const BallHardness(this.key);

  /// Nombre en el idioma de la app.
  String get label => 'ball.dureza.$key'.tr;

  static BallHardness? parse(Object? v) {
    final s = (v ?? '').toString().trim().toLowerCase();
    for (final h in values) {
      if (h.key == s) return h;
    }
    return null;
  }
}

/// Cubiertas posibles: clave de la API → clave de traducción del nombre.
const Map<String, String> ballCovers = {'cuero': 'ball.cuero', 'sintetico': 'ball.sintetico'};

/// Fabricante de bolas con licencia de World Boccia.
class LicensedBallMaker {
  /// Nombre como lo publica World Boccia.
  final String name;
  final String website;

  /// Otras formas de escribirlo ("Handi Life Sport", "Boccas"…), en minúsculas y sin espacios.
  final List<String> aliases;
  const LicensedBallMaker(this.name, this.website, [this.aliases = const []]);
}

/// Período de las licencias vigentes (World Boccia las renueva cada ciclo paralímpico).
const String ballLicensePeriod = '2025–2028';
const String ballLicenseUrl = 'https://www.worldboccia.com/about-boccia/sport-equipment/';

/// Fabricantes con licencia de World Boccia 2025–2028: solo sus bolas se pueden usar en
/// torneos avalados por World Boccia. Fuente: worldboccia.com › Sport Equipment › Ball Licensing.
/// Gravity (Therafin) perdió la licencia al terminar 2025.
const List<LicensedBallMaker> licensedBallMakers = [
  LicensedBallMaker('Apowatec', 'apowatec.com'),
  LicensedBallMaker('Bocha Brasil', 'bochabrasil.com.br'),
  LicensedBallMaker('Bom de Bocha', 'bomdebocha.com.br', ['bomdebochaesportes']),
  LicensedBallMaker('BOCCASBALLS', 'boccas.biz', ['boccas', 'boccasballsunipessoallda']),
  LicensedBallMaker('Handi Life Sport', 'handilifesport.com', ['handilife', 'hls']),
  LicensedBallMaker('PolySports', 'poly-sports.com', ['polysport']),
  LicensedBallMaker('Ree Sports', 'reesportsboccia.com', ['reesport', 'reesportsboccia']),
  LicensedBallMaker('Tutti per Tutti / Prodigy Frontier', 'boccia.pt',
      ['tuttipertutti', 'prodigyfrontier', 'prodigy', 'tutti']),
  LicensedBallMaker('Victory Sports', '', ['victorysport', 'victory']),
];

String _brandKey(String v) => v.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

/// El fabricante con licencia que corresponde a [brand], o null si no está en la lista.
LicensedBallMaker? licensedMakerFor(String? brand) {
  final key = _brandKey(brand ?? '');
  if (key.length < 3) return null;
  for (final m in licensedBallMakers) {
    if (_brandKey(m.name) == key || m.aliases.contains(key)) return m;
  }
  return null;
}

/// Marcas para elegir al registrar la bola (se puede escribir otra).
final List<String> ballBrandSuggestions = [for (final m in licensedBallMakers) m.name];

/// Tipo de piso donde se mide la bola: corre distinto en cada uno.
enum BallFloor {
  baldosa('baldosa', 'B'),
  taraflex('taraflex', 'T'),
  madera('madera', 'M');

  final String key;
  final String short;
  const BallFloor(this.key, this.short);

  /// Nombre y descripción en el idioma de la app.
  String get label => 'ball.piso.$key'.tr;
  String get description => 'ball.pisoDesc.$key'.tr;

  static BallFloor parse(Object? v) {
    final s = (v ?? '').toString().trim().toLowerCase();
    for (final f in values) {
      if (f.key == s) return f;
    }
    return s == 'teraflex' ? taraflex : baldosa;
  }
}

class BallPoint {
  final String id;
  final double heightCm;
  final double distanceCm;
  final DateTime? measuredAt;
  final BallFloor floor;

  /// La bola se salió de la cancha a esa altura ("Bola fuera"). No cuenta para la recta;
  /// la distancia es opcional (0 = no se midió).
  final bool isOut;

  BallPoint.fromJson(Map<String, dynamic> j)
      : id = _s(j['bocciaBallCalibrationId']),
        heightCm = _dN(j['rampHeightCm']) ?? 0,
        distanceCm = _dN(j['distanceCm']) ?? 0,
        measuredAt = _dt(j['measuredAt']),
        floor = BallFloor.parse(j['floor']),
        isOut = j['isOut'] == true;
}

/// Recta y estimaciones de una bola en un piso.
class BallFloorFit {
  final BallFloor floor;
  final int count;
  final double? slope;
  final double? intercept;
  final double? r2;
  final double? minDistanceCm;
  final double? maxDistanceCm;
  final List<BallEstimate> estimates;

  /// Mediciones con la bola fuera en este piso y la altura más baja desde la que se sale.
  final int outCount;
  final double? outFromHeightCm;

  BallFloorFit.fromJson(Map<String, dynamic> j)
      : floor = BallFloor.parse(j['floor']),
        outCount = _i(j['outCount']),
        outFromHeightCm = _dN(j['outFromHeightCm']),
        count = _i(j['count']),
        slope = _dN(j['slope']),
        intercept = _dN(j['intercept']),
        r2 = _dN(j['r2']),
        minDistanceCm = _dN(j['minDistanceCm']),
        maxDistanceCm = _dN(j['maxDistanceCm']),
        estimates = (j['estimates'] is List ? j['estimates'] as List : const [])
            .whereType<Map<String, dynamic>>()
            .map(BallEstimate.fromJson)
            .toList();

  /// Distancia estimada (cm) al soltarla a [heightCm]; null sin recta.
  double? distanceAt(double heightCm) =>
      slope == null ? null : slope! * heightCm + (intercept ?? 0);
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

  /// Calibración por piso (solo los pisos con mediciones).
  final Map<BallFloor, BallFloorFit> floors;

  /// Piso al que corresponde esta vista (null: todas las mediciones).
  final BallFloor? viewFloor;

  // Ficha de la bola.
  final String? brand;
  final String? model;
  final BallHardness? hardness;
  final double? weightG;
  final String? cover; // cuero | sintetico

  /// Desde cuándo está en el juego (última vez que se eligió para jugar).
  final DateTime? inGameSince;

  /// "Handi Life Sport · Pro".
  String? get brandModel {
    final parts = [brand, model].whereType<String>().where((s) => s.trim().isNotEmpty).toList();
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// La marca está en la lista de fabricantes con licencia de World Boccia (null: sin marca).
  bool? get licensed => (brand ?? '').trim().isEmpty ? null : licensedMakerFor(brand) != null;

  bool get hasSpecs => brandModel != null || hardness != null || weightG != null || cover != null;

  BocciaBall._view(BocciaBall b, BallFloor floor, BallFloorFit? fit)
      : id = b.id,
        color = b.color,
        name = b.name,
        notes = b.notes,
        selected = b.selected,
        points = b.points.where((p) => p.floor == floor).toList(),
        slope = fit?.slope,
        intercept = fit?.intercept,
        r2 = fit?.r2,
        minDistanceCm = fit?.minDistanceCm,
        maxDistanceCm = fit?.maxDistanceCm,
        estimates = fit?.estimates ?? const [],
        floors = b.floors,
        viewFloor = floor,
        brand = b.brand,
        model = b.model,
        hardness = b.hardness,
        weightG = b.weightG,
        cover = b.cover,
        inGameSince = b.inGameSince;

  /// La misma bola vista solo con sus mediciones de [floor] (recta y estimaciones de ese piso).
  BocciaBall onFloor(BallFloor floor) => BocciaBall._view(this, floor, floors[floor]);

  /// Cuántas mediciones tiene en [floor] (también las de bola fuera).
  int countOn(BallFloor floor) => points.where((p) => p.floor == floor).length;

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
            .toList(),
        floors = {
          for (final f in (j['floors'] is List ? j['floors'] as List : const [])
              .whereType<Map<String, dynamic>>()
              .map(BallFloorFit.fromJson))
            f.floor: f,
        },
        viewFloor = null,
        brand = _s(j['brand']).trim().isEmpty ? null : _s(j['brand']).trim(),
        model = _s(j['model']).trim().isEmpty ? null : _s(j['model']).trim(),
        hardness = BallHardness.parse(j['hardness']),
        weightG = _dN(j['weightG']),
        cover = _s(j['cover']).trim().isEmpty ? null : _s(j['cover']).trim(),
        inGameSince = _dt(j['inGameSince']);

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

// ── Rendimiento con cada juego de bolas ─────────────────────────────

List<Map<String, dynamic>> _maps(Object? v) =>
    (v is List ? v : const []).whereType<Map<String, dynamic>>().toList();

/// Áreas de evaluación que se comparan: clave de la API → nombre en el idioma de la app.
Map<String, String> get ballPerformanceAreas => {
      'fuerza': 'eval.controlFuerza'.tr,
      'direccion': 'eval.controlDireccion'.tr,
      'saremas': 'SAREMAS+',
    };

class BallChangeItem {
  final String ballId;
  final String kind; // entra | sale
  final String ballName;
  final String color;
  final String? detail;

  BallChangeItem.fromJson(Map<String, dynamic> j)
      : ballId = _s(j['bocciaBallId']),
        kind = _s(j['kind']),
        ballName = _s(j['ballName']),
        color = _s(j['color']),
        detail = _s(j['detail']).trim().isEmpty ? null : _s(j['detail']).trim();

  bool get entered => kind == 'entra';
  bool get isRed => color == 'roja';
}

class BallChangeDay {
  final DateTime date;
  final List<BallChangeItem> items;

  BallChangeDay.fromJson(Map<String, dynamic> j)
      : date = _dt(j['date']) ?? DateTime.now(),
        items = _maps(j['items']).map(BallChangeItem.fromJson).toList();
}

class BallEvalPoint {
  final DateTime date;
  final String area;
  final double percent;

  BallEvalPoint.fromJson(Map<String, dynamic> j)
      : date = _dt(j['date']) ?? DateTime.now(),
        area = _s(j['area']),
        percent = _dN(j['percent']) ?? 0;
}

class BallInSet {
  final String ballId;
  final String name;
  final String color;
  final String? detail;

  BallInSet.fromJson(Map<String, dynamic> j)
      : ballId = _s(j['bocciaBallId']),
        name = _s(j['name']),
        color = _s(j['color']),
        detail = _s(j['detail']).trim().isEmpty ? null : _s(j['detail']).trim();

  bool get isRed => color == 'roja';
}

class BallPeriodArea {
  final String area;
  final double? average;
  final int count;
  final double? change;

  BallPeriodArea.fromJson(Map<String, dynamic> j)
      : area = _s(j['area']),
        average = _dN(j['average']),
        count = _i(j['count']),
        change = _dN(j['change']);
}

class BallPeriod {
  final DateTime? from;
  final DateTime? to;
  final bool current;
  final List<BallInSet> balls;
  final List<BallChangeItem> changes;
  final List<BallPeriodArea> areas;
  final int evaluations;

  BallPeriod.fromJson(Map<String, dynamic> j)
      : from = _dt(j['from']),
        to = _dt(j['to']),
        current = j['current'] == true,
        balls = _maps(j['balls']).map(BallInSet.fromJson).toList(),
        changes = _maps(j['changes']).map(BallChangeItem.fromJson).toList(),
        areas = _maps(j['areas']).map(BallPeriodArea.fromJson).toList(),
        evaluations = _i(j['evaluations']);
}

class BallInsight {
  final String kind; // baja | sube | sin_datos
  final DateTime date;
  final String text;

  BallInsight.fromJson(Map<String, dynamic> j)
      : kind = _s(j['kind']),
        date = _dt(j['date']) ?? DateTime.now(),
        text = _s(j['text']);
}

class BallPerformance {
  final List<BallChangeDay> changes;
  final List<BallEvalPoint> evaluations;
  final List<BallPeriod> periods;
  final List<BallInsight> insights;

  BallPerformance.fromJson(Map<String, dynamic> j)
      : changes = _maps(j['changes']).map(BallChangeDay.fromJson).toList(),
        evaluations = _maps(j['evaluations']).map(BallEvalPoint.fromJson).toList(),
        periods = _maps(j['periods']).map(BallPeriod.fromJson).toList(),
        insights = _maps(j['insights']).map(BallInsight.fromJson).toList();
}
