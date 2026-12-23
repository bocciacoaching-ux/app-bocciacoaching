import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/models/achievement.dart';
import '../../data/models/boccia_ball.dart';
import '../../data/models/my_evaluations.dart';
import 'athlete_career.dart';
import 'stats_report_models.dart';
import '../../data/models/training_indicators.dart';

/// Secciones que se pueden incluir en el PDF.
enum StatsPdfSection { resumen, fuerza, direccion, saremas, atleta }

extension StatsPdfSectionLabel on StatsPdfSection {
  String get label => switch (this) {
        StatsPdfSection.resumen => 'Resumen general',
        StatsPdfSection.fuerza => 'Control de fuerza',
        StatsPdfSection.direccion => 'Control de dirección',
        StatsPdfSection.saremas => 'SAREMAS+',
        StatsPdfSection.atleta => 'Informe del atleta',
      };
}

/// Firma que se agrega al final del informe.
class StatsPdfSignature {
  final Uint8List image;
  final String name;
  final String role;
  const StatsPdfSignature({required this.image, required this.name, this.role = 'Entrenador'});
}

/// Genera los informes de estadisticas en PDF con el membrete de la marca:
/// cabecera con el logo horizontal, pie con numeracion de paginas y marca de
/// agua con el isotipo (solo el simbolo, sin el texto "Boccia Coaching").
class StatsPdfBuilder {
  // Colores de marca (AppColors).
  static final _primary = PdfColor.fromHex('#477D9E');
  static final _dark = PdfColor.fromHex('#2F536A');
  static final _secondary = PdfColor.fromHex('#A9D9DB');
  static final _cream = PdfColor.fromHex('#F2F7ED');
  static final _text = PdfColor.fromHex('#2C3A4B');
  static final _muted = PdfColor.fromHex('#6D7580');
  static final _line = PdfColor.fromHex('#DADEE3');
  static final _rowAlt = PdfColor.fromHex('#F4F6F9');
  static final _teal = PdfColor.fromHex('#14B8A6');
  static final _indigo = PdfColor.fromHex('#6366F1');
  static final _warning = PdfColor.fromHex('#DA821E');

  static const _logoAsset = 'assets/images/logo-horizontal-azul.svg';
  static const _isoAsset = 'assets/images/isotipo-azul.svg';

  late String _logoSvg;
  late String _isoSvg;

  Future<void> _loadAssets() async {
    _logoSvg = await rootBundle.loadString(_logoAsset);
    _isoSvg = await rootBundle.loadString(_isoAsset);
  }

  // ════════════════════════════════════════════════════════════════════
  // API PUBLICA
  // ════════════════════════════════════════════════════════════════════

  /// Informe del equipo. Si se pasa [athlete] y la seccion `atleta` esta
  /// incluida, se agrega el informe individual al final.
  Future<Uint8List> buildTeamReport(
    TeamReport report, {
    Set<StatsPdfSection> sections = const {
      StatsPdfSection.resumen,
      StatsPdfSection.fuerza,
      StatsPdfSection.direccion,
      StatsPdfSection.saremas,
    },
    AthleteReport? athlete,
    StatsPdfSignature? signature,
  }) async {
    await _loadAssets();
    final doc = _newDocument('Estadísticas - ${report.teamName}');

    final body = <pw.Widget>[
      _coverBlock(
        title: 'Informe de estadísticas',
        subtitle: report.teamName,
        date: report.generatedAt,
        chips: [
          for (final s in StatsPdfSection.values)
            if (sections.contains(s) &&
                (s != StatsPdfSection.atleta || athlete != null))
              s.label,
        ],
      ),
    ];

    if (sections.contains(StatsPdfSection.resumen)) {
      body.addAll(_resumen(report));
    }
    if (sections.contains(StatsPdfSection.fuerza)) {
      body.addAll(_fuerza(report));
    }
    if (sections.contains(StatsPdfSection.direccion)) {
      body.addAll(_direccion(report.lastDirection, report.directionEvaluations));
    }
    if (sections.contains(StatsPdfSection.saremas)) {
      body.addAll(_saremas(report.saremas, report.lastSaremas,
          report.saremasEvaluations));
    }
    if (sections.contains(StatsPdfSection.atleta) && athlete != null) {
      body.addAll(_atleta(athlete));
    }
    if (signature != null) body.add(_signatureBlock(signature, report.generatedAt));

    doc.addPage(_page(
      headerTitle: 'Informe de estadísticas',
      headerSubtitle: report.teamName,
      generatedAt: report.generatedAt,
      body: body,
    ));
    return doc.save();
  }

  /// Informe individual de un atleta (lo usa tambien el rol atleta).
  Future<Uint8List> buildAthleteReport(AthleteReport athlete,
      {String? teamName, StatsPdfSignature? signature}) async {
    await _loadAssets();
    final now = DateTime.now();
    final doc = _newDocument('Estadísticas - ${athlete.athleteName}');
    doc.addPage(_page(
      headerTitle: 'Informe del atleta',
      headerSubtitle: athlete.athleteName,
      generatedAt: now,
      body: [
        _coverBlock(
          title: 'Informe del atleta',
          subtitle: athlete.athleteName,
          date: now,
          chips: [if (teamName != null && teamName.isNotEmpty) teamName],
        ),
        ..._atleta(athlete, withTitle: false),
        if (signature != null) _signatureBlock(signature, now),
      ],
    ));
    return doc.save();
  }

  /// Indicadores de entrenamiento por componente técnico (equipo o atleta).
  Future<Uint8List> buildTrainingReport(
    TrainingIndicators d, {
    required String teamName,
    StatsPdfSignature? signature,
  }) async {
    await _loadAssets();
    final now = DateTime.now();
    final who = d.athleteName ?? teamName;
    final period = '${formatShortDate(d.from)} – ${formatShortDate(d.to)}';
    String pct(double? v) => v == null ? '–' : '${v.toStringAsFixed(1)} %';

    final body = <pw.Widget>[
      _coverBlock(
        title: 'Indicadores de entrenamiento',
        subtitle: who,
        date: now,
        chips: [
          period,
          if (d.athleteName != null) teamName else '${d.athletes} atletas',
        ],
      ),
      _sectionTitle('Resumen del periodo'),
      _kpis([
        ('Sesiones hechas', '${d.sessionsDone} / ${d.sessions}'),
        ('Lanzamientos', '${d.total.done} / ${d.total.planned}'),
        ('Cumplimiento', pct(d.total.compliance)),
        ('Efectividad', pct(d.total.effectiveness)),
        ('Esfuerzo (RPE)', d.avgRpe == null ? '–' : d.avgRpe!.toStringAsFixed(1)),
      ]),
      _caption('Cumplimiento: lanzamientos hechos sobre los planificados. '
          'Efectividad: aciertos sobre los lanzamientos con aciertos registrados.'),
      _sectionTitle('Por componente técnico'),
    ];

    if (d.components.isEmpty) {
      body.add(_empty('No hay sesiones de entrenamiento en el periodo.'));
    } else {
      body.add(_subTitle('Efectividad'));
      body.add(_hBars([
        for (final c in d.components)
          (c.name, c.v.effectiveness ?? 0.0, 100.0, pct(c.v.effectiveness)),
      ], color: _primary));
      body.add(_subTitle('Cumplimiento del volumen'));
      body.add(_hBars([
        for (final c in d.components)
          (c.name, c.v.compliance ?? 0.0, 100.0, '${pct(c.v.compliance)} (${c.v.done}/${c.v.planned})'),
      ], color: _teal));
      for (final c in d.components) {
        body.add(_subTitle('${c.name} · ${c.v.done} lanzamientos · efectividad ${pct(c.v.effectiveness)}'));
        body.add(_table(
          headers: ['Ejercicio', 'Planif.', 'Hechos', 'Aciertos', 'Cumpl.', 'Efect.'],
          rows: [
            for (final e in c.exercises)
              [
                e.label,
                '${e.v.planned}',
                '${e.v.done}',
                e.v.scored > 0 ? '${e.v.hits}/${e.v.scored}' : '–',
                pct(e.v.compliance),
                pct(e.v.effectiveness),
              ],
          ],
          flex: const [3.4, 1.0, 1.0, 1.3, 1.1, 1.1],
        ));
      }
    }

    if (d.athleteName == null && d.athleteRows.isNotEmpty) {
      final keys = d.components.map((c) => c.key).toList();
      body.add(_sectionTitle('Por atleta'));
      body.add(_table(
        headers: [
          'Atleta',
          'Sesiones',
          'Lanz.',
          'Efect.',
          for (final c in d.components) c.name,
        ],
        rows: [
          for (final a in d.athleteRows)
            [
              a.name,
              '${a.sessionsDone}/${a.sessions}',
              '${a.v.done}',
              pct(a.v.effectiveness),
              for (final k in keys) pct(a.effectivenessByComponent[k]),
            ],
        ],
        flex: [2.6, 1.2, 1.0, 1.0, for (final _ in keys) 1.1],
      ));
    }

    if (d.weeks.length > 1) {
      body.add(_sectionTitle('Evolución semanal'));
      body.add(_table(
        headers: ['Semana', 'Lanz.', 'Cumpl.', 'Efect.', for (final c in d.components) c.name],
        rows: [
          for (final w in d.weeks)
            [
              formatShortDate(w.weekStart),
              '${w.v.done}',
              pct(w.v.compliance),
              pct(w.v.effectiveness),
              for (final c in d.components) pct(w.effectivenessByComponent[c.key]),
            ],
        ],
        flex: [1.4, 1.0, 1.0, 1.0, for (final _ in d.components) 1.1],
      ));
    }

    if (signature != null) body.add(_signatureBlock(signature, now));

    final doc = _newDocument('Indicadores de entrenamiento - $who');
    doc.addPage(_page(
      headerTitle: 'Indicadores de entrenamiento',
      headerSubtitle: '$who · $period',
      generatedAt: now,
      body: body,
    ));
    return doc.save();
  }

  /// Informe "Mis evaluaciones" del atleta: resultados de cada evaluación
  /// terminada y su evolución en fuerza, dirección y SAREMAS+.
  Future<Uint8List> buildMyEvaluationsReport(MyEvaluations data,
      {String? teamName}) async {
    await _loadAssets();
    final now = DateTime.now();
    final name = data.athleteName.isEmpty ? 'Atleta' : data.athleteName;
    final doc = _newDocument('Mis evaluaciones - $name');
    String label(MyEvaluationResult e, int k) =>
        e.date != null ? formatShortDate(e.date) : 'Eval. ${k + 1}';
    String trend(List<MyEvaluationResult> list, {String unit = ' pts'}) {
      final t = MyEvaluations.trendOf(list);
      if (t == null) return 'Se necesita más de una evaluación para ver la tendencia.';
      return 'Variación entre la primera y la última evaluación: '
          '${t >= 0 ? '+' : ''}${t.toStringAsFixed(1)}$unit.';
    }

    final body = <pw.Widget>[
      _coverBlock(
        title: 'Mis evaluaciones',
        subtitle: name,
        date: now,
        chips: [
          if (teamName != null && teamName.isNotEmpty) teamName,
          '${data.total} evaluaciones',
        ],
      ),
      _kpis([
        ('Evaluaciones', '${data.total}'),
        ('Fuerza (promedio)', pct(data.strengthAverage)),
        ('Dirección (promedio)', pct(data.directionAverage)),
        ('SAREMAS+ (promedio)', data.saremasAverage == null ? '-' : '${num1(data.saremasAverage)} / 140'),
        ('Última evaluación', formatShortDate(data.lastDate)),
      ]),
    ];

    if (data.isEmpty) {
      body.add(_empty('Aún no tienes evaluaciones terminadas.'));
    }

    // ── Fuerza ──
    if (data.strength.isNotEmpty) {
      final list = data.strength;
      final last = list.last;
      body.addAll([
        _sectionTitle('Control de fuerza'),
        _kpis([
          ('Evaluaciones', '${list.length}'),
          ('Última efectividad', pct(last.effectiveness)),
          ('Última precisión', pct(last.accuracy)),
          ('Mejor efectividad', pct(list.map((e) => e.effectiveness).reduce((a, b) => a > b ? a : b))),
        ]),
        _subTitle('Evolución de la efectividad'),
        _columnChart([
          for (var k = 0; k < list.length; k++) (label(list[k], k), list[k].effectiveness),
        ], maxValue: 100, suffix: '%'),
        _note(trend(list)),
        _subTitle('Última evaluación por distancia'),
        _distanceBars(
          DistanceTriple(last.shortEffectiveness, last.mediumEffectiveness, last.longEffectiveness),
          DistanceTriple(last.shortAccuracy, last.mediumAccuracy, last.longAccuracy),
        ),
        _subTitle('Detalle'),
        _table(
          headers: ['Fecha', 'Evaluación', 'Efectividad', 'Precisión', 'Efectivos', 'Entrenador'],
          flex: [1.1, 2.2, 1, 1, 0.9, 1.6],
          rows: [
            for (final e in list.reversed)
              [
                formatShortDate(e.date),
                e.description.isEmpty ? '-' : e.description,
                pct(e.effectiveness),
                pct(e.accuracy),
                '${e.effectiveThrows}/${e.effectiveThrows + e.failedThrows}',
                e.coachName.isEmpty ? '-' : e.coachName,
              ],
          ],
        ),
      ]);
    }

    // ── Dirección ──
    if (data.direction.isNotEmpty) {
      final list = data.direction;
      final last = list.last;
      body.addAll([
        _sectionTitle('Control de dirección'),
        _kpis([
          ('Evaluaciones', '${list.length}'),
          ('Última efectividad', pct(last.effectiveness)),
          ('Desvío izquierda', pct(last.deviatedLeft)),
          ('Desvío derecha', pct(last.deviatedRight)),
          ('Tendencia', last.tendency),
        ]),
        _subTitle('Evolución de la efectividad'),
        _columnChart([
          for (var k = 0; k < list.length; k++) (label(list[k], k), list[k].effectiveness),
        ], maxValue: 100, suffix: '%'),
        _note(trend(list)),
        _subTitle('Última evaluación por distancia'),
        _hBars([
          ('Corta', last.shortEffectiveness, 100, pct(last.shortEffectiveness)),
          ('Media', last.mediumEffectiveness, 100, pct(last.mediumEffectiveness)),
          ('Larga', last.longEffectiveness, 100, pct(last.longEffectiveness)),
        ], color: _teal),
        _subTitle('Detalle'),
        _table(
          headers: ['Fecha', 'Evaluación', 'Efectividad', 'Izq.', 'Der.', 'Tendencia'],
          flex: [1.1, 2.4, 1, 0.8, 0.8, 1.1],
          rows: [
            for (final e in list.reversed)
              [
                formatShortDate(e.date),
                e.description.isEmpty ? '-' : e.description,
                pct(e.effectiveness),
                pct(e.deviatedLeft),
                pct(e.deviatedRight),
                e.tendency,
              ],
          ],
        ),
      ]);
    }

    // ── SAREMAS+ ──
    if (data.saremas.isNotEmpty) {
      final list = data.saremas;
      final last = list.last;
      body.addAll([
        _sectionTitle('Evaluación SAREMAS+'),
        _kpis([
          ('Evaluaciones', '${list.length}'),
          ('Último puntaje', '${last.totalScore} / ${last.maxScore}'),
          ('Promedio por lanzamiento', '${num1(last.averageScore, decimals: 2)} / 5'),
          ('Mejor puntaje', '${list.map((e) => e.totalScore).reduce((a, b) => a > b ? a : b)}'),
        ]),
        _subTitle('Evolución del puntaje'),
        _columnChart([
          for (var k = 0; k < list.length; k++) (label(list[k], k), list[k].totalScore.toDouble()),
        ], maxValue: 140),
        _note(trend(list, unit: ' puntos porcentuales')),
        if (data.saremasComponents.isNotEmpty) ...[
          _subTitle('Promedio por componente técnico (0 a 5)'),
          _hBars([
            for (final c in data.saremasComponents)
              (_prettyKey(c.component), c.average, 5, c.average.toStringAsFixed(2)),
          ], color: _indigo),
        ],
        _subTitle('Detalle'),
        _table(
          headers: ['Fecha', 'Evaluación', 'Puntaje', 'Promedio', 'Lanzamientos', 'Entrenador'],
          flex: [1.1, 2.2, 1, 0.9, 1, 1.6],
          rows: [
            for (final e in list.reversed)
              [
                formatShortDate(e.date),
                e.description.isEmpty ? '-' : e.description,
                '${e.totalScore} / ${e.maxScore}',
                e.averageScore.toStringAsFixed(2),
                '${e.throws}',
                e.coachName.isEmpty ? '-' : e.coachName,
              ],
          ],
        ),
      ]);
    }

    doc.addPage(_page(
      headerTitle: 'Mis evaluaciones',
      headerSubtitle: name,
      generatedAt: now,
      body: body,
    ));
    return doc.save();
  }

  /// Hoja de vida deportiva: perfil, palmarés, trayectoria por año e
  /// historial completo de participaciones.
  Future<Uint8List> buildCareerReport(
    AthleteCareerProfile p,
    AthleteCareerStats s, {
    StatsPdfSignature? signature,
  }) async {
    await _loadAssets();
    final now = DateTime.now();
    final doc = _newDocument('Hoja de vida deportiva - ${p.name}');
    final gold = PdfColor.fromHex('#D4A017');
    final silver = PdfColor.fromHex('#9AA5B1');
    final bronze = PdfColor.fromHex('#CD7F32');

    String years(int? v) => v == null ? '-' : '$v ${v == 1 ? 'año' : 'años'}';
    final best = s.best;

    doc.addPage(_page(
      headerTitle: 'Hoja de vida deportiva',
      headerSubtitle: p.name,
      generatedAt: now,
      body: [
        _coverBlock(
          title: 'Hoja de vida deportiva',
          subtitle: p.name,
          date: now,
          chips: [
            if ((p.teamName ?? '').isNotEmpty) p.teamName!,
            if (p.category != null) 'Clasificación ${p.category}',
            if (p.club != null) p.club!,
            if (p.yearsInSport != null) '${years(p.yearsInSport)} en la boccia',
            p.active ? 'Activo' : 'Inactivo',
          ],
        ),

        // ── Perfil ──
        _sectionTitle('Perfil del deportista'),
        _kvGrid([
          ('Fecha de nacimiento', p.birthDate == null ? '-' : '${careerDate(p.birthDate)} (${years(p.age)})'),
          ('Género', p.genderLabel),
          ('Documento', p.document ?? '-'),
          ('País', p.country ?? '-'),
          ('Clasificación', p.category ?? '-'),
          ('Mano dominante', p.handLabel),
          ('Club', p.club ?? '-'),
          ('Equipo', p.teamName ?? '-'),
          ('Inicio en la boccia', p.sportStart == null ? '-' : '${careerDate(p.sportStart)} (${years(p.yearsInSport)})'),
          ('Correo', p.email ?? '-'),
        ]),

        // ── Palmarés ──
        _sectionTitle('Palmarés'),
        if (s.tournaments == 0)
          _empty('Aún no tiene participaciones registradas.')
        else ...[
          _kpis([
            ('Torneos', '${s.tournaments}'),
            ('Oro', '${s.gold}'),
            ('Plata', '${s.silver}'),
            ('Bronce', '${s.bronze}'),
            ('Podios', '${s.podiumRate.round()}%'),
          ]),
          _kpis([
            ('Temporadas compitiendo', '${s.seasons}'),
            ('Primer torneo', careerDate(s.first)),
            ('Último torneo', careerDate(s.last)),
            ('Internacionales', '${s.byLevel[AchievementLevel.internacional] ?? 0}'),
          ]),
          if (best != null)
            pw.Container(
              margin: const pw.EdgeInsets.only(top: 4, bottom: 4),
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _cream,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: _secondary, width: 0.8),
              ),
              child: pw.Row(children: [
                pw.Text('Mejor resultado: ',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: _dark)),
                pw.Expanded(
                  child: pw.Text(
                      '${careerResult(best)} en ${best.tournament} (${best.level.label}, ${best.eventDate.year})'),
                ),
              ]),
            ),
          _subTitle('Participaciones y medallas por nivel'),
          _hBars([
            for (final l in AchievementLevel.values.reversed)
              (
                l.label,
                (s.byLevel[l] ?? 0).toDouble(),
                _maxOf(s.byLevel.values.map((v) => v.toDouble())),
                '${s.byLevel[l] ?? 0} torneos · ${s.medalsByLevel[l] ?? 0} medallas',
              ),
          ], color: _primary),
          if (s.byModality.length > 1 || !s.byModality.containsKey('Sin modalidad')) ...[
            _subTitle('Por modalidad'),
            _hBars([
              for (final e in s.byModality.entries)
                (e.key, e.value.toDouble(), _maxOf(s.byModality.values.map((v) => v.toDouble())), '${e.value}'),
            ], color: _teal),
          ],

          if (s.byTeam.isNotEmpty) ...[
            _subTitle('Por equipo o club'),
            _note('Los logros son del deportista: se suman los de todos los equipos y clubes en los que ha estado.'),
            pw.SizedBox(height: 4),
            _table(
              headers: ['Equipo o club', 'Torneos', 'Oro', 'Plata', 'Bronce'],
              rows: [
                for (final t in s.byTeam)
                  [
                    t.current ? '${t.name} (actual)' : t.name,
                    '${t.tournaments}',
                    '${t.gold}',
                    '${t.silver}',
                    '${t.bronze}',
                  ],
              ],
              flex: [4, 1, 0.8, 0.8, 0.8],
            ),
          ],

          // ── Trayectoria por año ──
          _sectionTitle('Trayectoria por temporada'),
          _columnChart([
            for (final y in s.years.reversed) ('${y.year}', y.tournaments.toDouble()),
          ], maxValue: _maxOf(s.years.map((y) => y.tournaments.toDouble())), decimals: 0),
          pw.SizedBox(height: 6),
          _table(
            headers: ['Temporada', 'Torneos', 'Oro', 'Plata', 'Bronce', 'Mejor resultado'],
            rows: [
              for (final y in s.years)
                [
                  '${y.year}',
                  '${y.tournaments}',
                  '${y.gold}',
                  '${y.silver}',
                  '${y.bronze}',
                  y.best == null ? '-' : '${careerResult(y.best!)} · ${y.best!.tournament}',
                ],
            ],
            flex: [1.2, 1, 0.8, 0.8, 0.8, 4.4],
          ),

          // ── Destacados ──
          if (s.highlights.isNotEmpty) ...[
            _sectionTitle('Logros destacados'),
            _note('Medallas en torneos nacionales e internacionales.'),
            pw.SizedBox(height: 4),
            for (final a in s.highlights.take(12))
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 4),
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    left: pw.BorderSide(
                        color: switch (a.medal) { Medal.oro => gold, Medal.plata => silver, _ => bronze }, width: 3),
                  ),
                  color: _rowAlt,
                ),
                child: pw.Row(children: [
                  pw.Expanded(
                    child: pw.Text('${a.tournament} · ${a.level.label} · ${careerPlace(a)}',
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5)),
                  ),
                  pw.Text('${careerResult(a)} · ${a.eventDate.year}', style: const pw.TextStyle(fontSize: 8.5)),
                ]),
              ),
          ],

          // ── Historial ──
          _sectionTitle('Historial de participaciones'),
          _table(
            headers: ['Fecha', 'Torneo', 'Nivel', 'Lugar', 'Equipo', 'Cat.', 'Modalidad', 'Resultado', 'Entrenador'],
            rows: [
              for (final a in s.items)
                [
                  careerDate(a.eventDate),
                  a.tournament,
                  a.level.label,
                  careerPlace(a),
                  careerTeam(a),
                  a.category ?? '-',
                  kAchievementModalities[a.modality ?? ''] ?? '-',
                  careerResult(a),
                  (a.coachName ?? '').trim().isEmpty ? '-' : a.coachName!.trim(),
                ],
            ],
            flex: [1.2, 2.6, 1.2, 1.6, 1.7, 0.7, 1.2, 1.4, 1.7],
          ),
        ],
        if (signature != null) _signatureBlock(signature, now),
      ],
    ));
    return doc.save();
  }

  /// Datos en dos columnas (etiqueta / valor).
  pw.Widget _kvGrid(List<(String, String)> items) {
    pw.Widget cell((String, String) it) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.6)),
          ),
          child: pw.Row(children: [
            pw.SizedBox(
              width: 92,
              child: pw.Text(it.$1, style: pw.TextStyle(fontSize: 8, color: _muted)),
            ),
            pw.Expanded(
              child: pw.Text(it.$2, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ),
          ]),
        );
    final rows = <pw.Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      rows.add(pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(child: cell(items[i])),
        pw.SizedBox(width: 12),
        pw.Expanded(child: i + 1 < items.length ? cell(items[i + 1]) : pw.SizedBox()),
      ]));
    }
    return pw.Column(children: rows);
  }

  // ════════════════════════════════════════════════════════════════════
  // PAGINA CON MEMBRETE
  // ════════════════════════════════════════════════════════════════════

  /// Calibración de boccias (BC3): una hoja por color, con una tarjeta por
  /// bola y la tabla de alturas para cada distancia (150 a 1000 cm).
  Future<Uint8List> buildBallCalibration({
    required String athleteName,
    required List<BocciaBall> red,
    required List<BocciaBall> blue,
    String? floorLabel,
  }) async {
    await _loadAssets();
    final now = DateTime.now();
    final subtitle = floorLabel == null ? athleteName : '$athleteName · Piso: $floorLabel';
    final doc = _newDocument('Calibración de boccias - $subtitle');
    _addBallPage(doc, now, subtitle, 'rojas', red, PdfColor.fromHex('#C0392B'));
    _addBallPage(doc, now, subtitle, 'azules', blue, PdfColor.fromHex('#2E6DA4'));
    return doc.save();
  }

  void _addBallPage(pw.Document doc, DateTime now, String athleteName, String label,
      List<BocciaBall> balls, PdfColor color) {
    doc.addPage(_page(
      headerTitle: 'Calibración de boccias',
      headerSubtitle: athleteName,
      generatedAt: now,
      body: [
        // ── Título de la hoja ──
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          pw.Container(
            width: 26,
            height: 26,
            decoration: pw.BoxDecoration(
              color: color,
              shape: pw.BoxShape.circle,
              border: pw.Border.all(color: PdfColors.white, width: 1.5),
              boxShadow: const [pw.BoxShadow(color: PdfColor.fromInt(0x22000000), blurRadius: 2)],
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text('Bolas $label',
                style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: _dark)),
            pw.Text('Dónde poner cada bola en la rampa según la distancia que necesitas',
                style: pw.TextStyle(fontSize: 9, color: _muted)),
          ]),
          pw.Spacer(),
          if (balls.isNotEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: pw.BoxDecoration(
                color: _cream,
                borderRadius: pw.BorderRadius.circular(12),
              ),
              child: pw.Text('${balls.length} ${balls.length == 1 ? 'bola' : 'bolas'} · caída libre, sin impulso',
                  style: pw.TextStyle(fontSize: 8.5, color: _dark, fontWeight: pw.FontWeight.bold)),
            ),
        ]),
        pw.SizedBox(height: 10),

        if (balls.isEmpty)
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: _rowAlt,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Text('Sin bolas ${label} elegidas para jugar.',
                style: pw.TextStyle(color: _muted, fontStyle: pw.FontStyle.italic)),
          )
        else ...[
          // ── Cómo usar la hoja ──
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: pw.BoxDecoration(
              color: _cream,
              borderRadius: pw.BorderRadius.circular(8),
              border: pw.Border.all(color: _secondary, width: 0.8),
            ),
            child: pw.Row(children: [
              _howStep('1', 'Mide a qué distancia necesitas llegar'),
              _howStep('2', 'Busca esa fila y la columna de tu bola'),
              _howStep('3', 'Suelta la bola a esa altura de la rampa', last: true),
            ]),
          ),
          pw.SizedBox(height: 10),

          // ── Una tarjeta por bola ──
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < balls.length; i++) ...[
                if (i > 0) pw.SizedBox(width: 6),
                pw.Expanded(child: _ballCard(i + 1, balls[i], color)),
              ],
            ],
          ),
          pw.SizedBox(height: 10),

          _ballTable(balls, color),
          pw.SizedBox(height: 8),

          // ── Leyenda ──
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Expanded(
              child: pw.Text(
                'Cada celda es la ALTURA EN LA RAMPA (cm). Los valores con * están fuera de lo medido '
                'en esa bola: verifícalos en pista. “—” = la bola aún no tiene mediciones suficientes. '
                'Las líneas gruesas separan tiro corto, medio y largo.',
                style: pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ),
          ]),
        ],
      ],
    ));
  }

  pw.Widget _howStep(String n, String text, {bool last = false}) => pw.Expanded(
        child: pw.Row(children: [
          pw.Container(
            width: 13,
            height: 13,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(color: _primary, shape: pw.BoxShape.circle),
            child: pw.Text(n,
                style: pw.TextStyle(fontSize: 8, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
          ),
          pw.SizedBox(width: 5),
          pw.Expanded(child: pw.Text(text, style: pw.TextStyle(fontSize: 8.2, color: _text))),
          if (!last) pw.SizedBox(width: 6),
        ]),
      );

  pw.Widget _ballCard(int number, BocciaBall b, PdfColor color) {
    final range = b.minDistanceCm == null
        ? 'Sin mediciones'
        : 'Llega de ${fmtCm(b.minDistanceCm!)} a ${fmtCm(b.maxDistanceCm!)}';
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 6),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(7),
        border: pw.Border.all(color: _line, width: 0.8),
      ),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(children: [
          _ballChip(number, color, size: 15),
          pw.SizedBox(width: 5),
          pw.Expanded(
            child: pw.Text(b.name,
                maxLines: 1,
                overflow: pw.TextOverflow.clip,
                style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: _dark)),
          ),
        ]),
        pw.SizedBox(height: 4),
        pw.Text(range, style: pw.TextStyle(fontSize: 7.6, color: _muted)),
        pw.Text(
          '${b.points.length} ${b.points.length == 1 ? 'medición' : 'mediciones'}'
          '${b.r2 == null ? '' : ' · confianza ${(b.r2! * 100).round()} %'}',
          style: pw.TextStyle(fontSize: 7.6, color: _muted),
        ),
        if ((b.notes ?? '').isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(b.notes!,
              maxLines: 2,
              overflow: pw.TextOverflow.clip,
              style: pw.TextStyle(fontSize: 7.4, color: _text, fontStyle: pw.FontStyle.italic)),
        ],
      ]),
    );
  }

  pw.Widget _ballChip(int number, PdfColor color, {double size = 14}) => pw.Container(
        width: size,
        height: size,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(color: color, shape: pw.BoxShape.circle),
        child: pw.Text('$number',
            style: pw.TextStyle(
                fontSize: size * 0.55, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
      );

  pw.Widget _ballTable(List<BocciaBall> balls, PdfColor color) {
    // Separadores de tiro corto (≤300), medio (350-650) y largo (≥700).
    const zoneBreaks = [350.0, 700.0];

    pw.Widget distanceCell(double d) => pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          alignment: pw.Alignment.centerRight,
          child: pw.Text('${d.round()} cm',
              style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _dark)),
        );

    pw.Widget valueCell(BocciaBall b, double d) {
      final e = b.estimateFor(d);
      if (e == null) {
        return pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 4),
          alignment: pw.Alignment.center,
          child: pw.Text('—', style: pw.TextStyle(fontSize: 9, color: _line)),
        );
      }
      final text = e.heightCm == e.heightCm.roundToDouble()
          ? '${e.heightCm.round()}'
          : e.heightCm.toStringAsFixed(1);
      return pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 4),
        alignment: pw.Alignment.center,
        child: pw.Text(e.extrapolated ? '$text *' : text,
            style: pw.TextStyle(
              fontSize: 9.3,
              fontWeight: e.extrapolated ? pw.FontWeight.normal : pw.FontWeight.bold,
              fontStyle: e.extrapolated ? pw.FontStyle.italic : pw.FontStyle.normal,
              color: e.extrapolated ? _muted : _text,
            )),
      );
    }

    return pw.ClipRRect(
      horizontalRadius: 7,
      verticalRadius: 7,
      child: pw.Table(
        border: pw.TableBorder(
          verticalInside: pw.BorderSide(color: _line, width: 0.4),
          left: pw.BorderSide(color: _line, width: 0.8),
          right: pw.BorderSide(color: _line, width: 0.8),
          top: pw.BorderSide(color: _line, width: 0.8),
          bottom: pw.BorderSide(color: _line, width: 0.8),
        ),
        columnWidths: {
          0: const pw.FixedColumnWidth(74),
          for (var i = 0; i < balls.length; i++) i + 1: const pw.FlexColumnWidth(),
        },
        children: [
          // Encabezado: número y nombre de cada bola.
          pw.TableRow(
            decoration: pw.BoxDecoration(color: _dark),
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                alignment: pw.Alignment.centerRight,
                child: pw.Text('DISTANCIA',
                    style: pw.TextStyle(
                        fontSize: 7.5, color: PdfColors.white, fontWeight: pw.FontWeight.bold)),
              ),
              for (var i = 0; i < balls.length; i++)
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 5),
                  child: pw.Column(children: [
                    _ballChip(i + 1, color, size: 13),
                    pw.SizedBox(height: 2),
                    pw.Text(balls[i].name,
                        maxLines: 1,
                        overflow: pw.TextOverflow.clip,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(fontSize: 7.5, color: PdfColors.white)),
                  ]),
                ),
            ],
          ),
          for (final (i, d) in ballTargetDistances.indexed)
            pw.TableRow(
              decoration: pw.BoxDecoration(
                color: i.isOdd ? _rowAlt : PdfColors.white,
                border: zoneBreaks.contains(d)
                    ? pw.Border(top: pw.BorderSide(color: _primary, width: 1.4))
                    : null,
              ),
              children: [
                distanceCell(d),
                for (final b in balls) valueCell(b, d),
              ],
            ),
        ],
      ),
    );
  }

  pw.Document _newDocument(String title) => pw.Document(
        title: title,
        author: 'Boccia Coaching',
        creator: 'Boccia Coaching',
        subject: 'Informe de estadísticas',
      );

  pw.MultiPage _page({
    required String headerTitle,
    required String headerSubtitle,
    required DateTime generatedAt,
    required List<pw.Widget> body,
  }) {
    return pw.MultiPage(
      pageTheme: pw.PageTheme(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 34),
        theme: pw.ThemeData.base().copyWith(
          defaultTextStyle: pw.ThemeData.base()
              .defaultTextStyle
              .copyWith(fontSize: 9.5, color: _text),
        ),
        buildBackground: (context) => pw.FullPage(
          ignoreMargins: true,
          child: pw.Center(
            child: pw.Opacity(
              opacity: 0.06,
              child: pw.SvgImage(svg: _isoSvg, width: 380),
            ),
          ),
        ),
      ),
      header: (context) => _header(headerTitle, headerSubtitle),
      footer: (context) => _footer(context, generatedAt),
      build: (context) => body,
    );
  }

  pw.Widget _header(String title, String subtitle) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      child: pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.SvgImage(svg: _logoSvg, height: 30),
              pw.Spacer(),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(title,
                      style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: _dark)),
                  pw.SizedBox(height: 2),
                  pw.Text(subtitle,
                      style: pw.TextStyle(fontSize: 8.5, color: _muted)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(height: 2.2, color: _primary),
          pw.Container(height: 1.2, color: _secondary),
        ],
      ),
    );
  }

  pw.Widget _footer(pw.Context context, DateTime generatedAt) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _line, width: 0.8)),
      ),
      child: pw.Row(
        children: [
          pw.Text('Boccia Coaching',
              style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                  color: _primary)),
          pw.Text('  ·  Generado el ${formatShortDate(generatedAt)}',
              style: pw.TextStyle(fontSize: 8, color: _muted)),
          pw.Spacer(),
          pw.Text('Página ${context.pageNumber} de ${context.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: _muted)),
        ],
      ),
    );
  }

  pw.Widget _coverBlock({
    required String title,
    required String subtitle,
    required DateTime date,
    List<String> chips = const [],
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 16),
      padding: const pw.EdgeInsets.all(16),
      decoration: pw.BoxDecoration(
        color: _dark,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title.toUpperCase(),
              style: pw.TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 1.2,
                  color: _secondary,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(subtitle,
              style: pw.TextStyle(
                  fontSize: 20,
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text('Fecha de generación: ${formatShortDate(date)}',
              style: pw.TextStyle(fontSize: 9, color: _cream)),
          if (chips.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in chips)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: pw.BoxDecoration(
                      color: _primary,
                      borderRadius: pw.BorderRadius.circular(10),
                    ),
                    child: pw.Text(c,
                        style: pw.TextStyle(
                            fontSize: 8, color: PdfColors.white)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  // SECCIONES
  // ════════════════════════════════════════════════════════════════════

  List<pw.Widget> _resumen(TeamReport r) {
    final i = r.indicators;
    return [
      _sectionTitle('Resumen general'),
      _kpis([
        ('Atletas', '${i.totalAthletes}'),
        ('Atletas activos', '${i.activeAthletes}'),
        ('Pruebas completadas', '${i.completedTests}'),
        ('Promedio general', pct(i.generalAverage)),
        ('Evaluaciones registradas', '${r.totalEvaluations}'),
      ]),
      _kpis([
        ('Eval. de fuerza', '${r.strengthEvaluations.length}'),
        ('Eval. de dirección', '${r.directionEvaluations.length}'),
        ('Eval. SAREMAS+', '${r.saremasEvaluations.length}'),
        ('Tareas pendientes', '${i.pendingTasks}'),
      ]),
      if (r.monthly.isNotEmpty) ...[
        _subTitle('Evolución mensual del rendimiento promedio'),
        _columnChart(
          r.monthly.map((m) => (m.label, m.averagePerformance)).toList(),
          maxValue: 100,
          suffix: '%',
        ),
        pw.SizedBox(height: 6),
        _table(
          headers: ['Mes', 'Rendimiento promedio', 'Pruebas'],
          rows: [
            for (final m in r.monthly)
              [m.label, pct(m.averagePerformance), '${m.testsCount}'],
          ],
        ),
      ],
      if (r.topAthletes.isNotEmpty) ...[
        _subTitle('Atletas con mejor rendimiento'),
        _table(
          headers: ['#', 'Atleta', 'Puntaje de rendimiento', 'Última evaluación'],
          rows: [
            for (var k = 0; k < r.topAthletes.length; k++)
              [
                '${k + 1}',
                r.topAthletes[k].athleteName,
                num1(r.topAthletes[k].performanceScore),
                formatShortDate(r.topAthletes[k].lastEvaluationDate),
              ],
          ],
        ),
      ],
      if (r.recentTests.isNotEmpty) ...[
        _subTitle('Pruebas recientes'),
        _table(
          headers: ['Fecha', 'Atleta', 'Prueba', 'Resultado', 'Estado'],
          rows: [
            for (final t in r.recentTests)
              [
                formatShortDate(t.testDate),
                t.athleteName,
                t.testType,
                num1(t.score),
                t.status,
              ],
          ],
        ),
      ],
    ];
  }

  List<pw.Widget> _fuerza(TeamReport r) {
    final s = r.strength;
    final a = s.averages;
    return [
      _sectionTitle('Control de fuerza'),
      if (s.isEmpty)
        _empty('No hay resultados del control de fuerza para este equipo.')
      else ...[
        _kpis([
          ('Efectividad promedio', pct(a.effectiveness)),
          ('Precisión promedio', pct(a.accuracy)),
          ('Lanz. efectivos (prom.)', num1(a.effectiveThrows)),
          ('Lanz. fallidos (prom.)', num1(a.failedThrows)),
          ('Atletas evaluados', '${s.athletes.length}'),
        ]),
        _subTitle('Rendimiento del equipo por distancia'),
        _distanceBars(a.effectivenessByDistance, a.accuracyByDistance),
        _subTitle('Ranking de atletas por efectividad'),
        _hBars([
          for (final at in s.athletes)
            (at.athleteName, at.effectiveness, 100.0, pct(at.effectiveness)),
        ], color: _primary),
        pw.SizedBox(height: 8),
        _table(
          headers: [
            'Atleta',
            'Efectividad',
            'Precisión',
            'Efectivos',
            'Fallidos',
            'Corta',
            'Media',
            'Larga',
          ],
          rows: [
            for (final at in s.athletes)
              [
                at.athleteName,
                pct(at.effectiveness),
                pct(at.accuracy),
                '${at.effectiveThrows}',
                '${at.failedThrows}',
                pct(at.effectivenessByDistance.short, decimals: 0),
                pct(at.effectivenessByDistance.medium, decimals: 0),
                pct(at.effectivenessByDistance.long, decimals: 0),
              ],
          ],
          flex: const [3, 2, 2, 1.5, 1.5, 1.3, 1.3, 1.3],
        ),
        _note('Corta, media y larga muestran la efectividad por distancia.'),
      ],
      if (r.strengthEvaluations.isNotEmpty) ...[
        _subTitle('Historial de evaluaciones de fuerza'),
        _evaluationsTable(r.strengthEvaluations),
      ],
    ];
  }

  List<pw.Widget> _direccion(
      EvaluationAthletes? last, List<EvaluationSummary> evaluations) {
    return [
      _sectionTitle('Control de dirección'),
      if (last == null || last.athletes.isEmpty)
        _empty('No hay resultados del control de dirección para este equipo.')
      else ...[
        _caption('Evaluación analizada: ${last.evaluation.title} '
            '(${formatShortDate(last.evaluation.date)})'),
        _kpis([
          ('Efectividad promedio', pct(last.averages.effectiveness)),
          ('Precisión promedio', pct(last.averages.accuracy)),
          ('Desviados a la izquierda', '${last.deviatedLeft}'),
          ('Desviados a la derecha', '${last.deviatedRight}'),
          ('Atletas', '${last.athletes.length}'),
        ]),
        _subTitle('Rendimiento por distancia'),
        _distanceBars(last.averages.effectivenessByDistance,
            last.averages.accuracyByDistance),
        _subTitle('Tendencia de desviación'),
        _hBars([
          (
            'Izquierda',
            last.deviatedLeft.toDouble(),
            (last.deviatedLeft + last.deviatedRight).toDouble(),
            '${last.deviatedLeft}'
          ),
          (
            'Derecha',
            last.deviatedRight.toDouble(),
            (last.deviatedLeft + last.deviatedRight).toDouble(),
            '${last.deviatedRight}'
          ),
        ], color: _warning),
        pw.SizedBox(height: 8),
        _table(
          headers: [
            'Atleta',
            'Efectividad',
            'Precisión',
            'Efectivos',
            'Fallidos',
            'Desv. izq.',
            'Desv. der.',
          ],
          rows: [
            for (final at in last.athletes)
              [
                at.athleteName,
                pct(at.effectiveness),
                pct(at.accuracy),
                '${at.effectiveThrows}',
                '${at.failedThrows}',
                '${at.deviatedLeft} (${pct(at.deviatedLeftPct, decimals: 0)})',
                '${at.deviatedRight} (${pct(at.deviatedRightPct, decimals: 0)})',
              ],
          ],
          flex: const [3, 1.8, 1.8, 1.4, 1.4, 1.8, 1.8],
        ),
      ],
      if (evaluations.isNotEmpty) ...[
        _subTitle('Historial de evaluaciones de dirección'),
        _evaluationsTable(evaluations),
      ],
    ];
  }

  List<pw.Widget> _saremas(SaremasTeamStats team, SaremasEvaluationStats? last,
      List<EvaluationSummary> evaluations) {
    return [
      _sectionTitle('SAREMAS+'),
      if (team.isEmpty && last == null)
        _empty('No hay evaluaciones SAREMAS+ para este equipo.')
      else ...[
        _kpis([
          ('Evaluaciones', '${team.totalEvaluations}'),
          ('Completadas', '${team.completedEvaluations}'),
          ('Puntaje promedio del equipo', num1(team.averageTeamScore)),
          ('Atletas evaluados', '${team.athletes.length}'),
        ]),
        if (team.athletes.isNotEmpty) ...[
          _subTitle('Puntaje promedio por atleta'),
          _hBars([
            for (final at in team.athletes)
              (
                at.athleteName,
                at.averageScore,
                _maxOf(team.athletes.map((e) => e.averageScore)),
                num1(at.averageScore)
              ),
          ], color: _teal),
          pw.SizedBox(height: 8),
          _table(
            headers: [
              'Atleta',
              'Evaluaciones',
              'Promedio',
              'Mejor puntaje',
              'Última evaluación',
            ],
            rows: [
              for (final at in team.athletes)
                [
                  at.athleteName,
                  '${at.evaluationsCompleted}',
                  num1(at.averageScore),
                  at.bestScore?.toString() ?? '-',
                  formatShortDate(at.lastEvaluationDate),
                ],
            ],
          ),
        ],
        if (last != null) ..._saremasEvaluation(last),
      ],
      if (evaluations.isNotEmpty) ...[
        _subTitle('Historial de evaluaciones SAREMAS+'),
        _table(
          headers: ['Fecha', 'Evaluación', 'Estado', 'Atletas', 'Total', 'Promedio'],
          rows: [
            for (final e in evaluations)
              [
                formatShortDate(e.date),
                e.title,
                e.stateLabel,
                '${e.athletesCount}',
                num1(e.totalScore, decimals: 0),
                num1(e.averageScore),
              ],
          ],
          flex: const [1.6, 3.4, 1.5, 1.2, 1.2, 1.3],
        ),
      ],
    ];
  }

  List<pw.Widget> _saremasEvaluation(SaremasEvaluationStats s) {
    return [
      _subTitle('Última evaluación: ${s.evaluation.title} '
          '(${formatShortDate(s.evaluation.date)})'),
      _kpis([
        ('Puntaje total', '${num1(s.totalScore, decimals: 0)} / '
            '${num1(s.maxPossibleScore, decimals: 0)}'),
        ('Logro', pct(s.scorePct)),
        ('Promedio por lanzamiento', num1(s.averageScore, decimals: 2)),
        ('Lanzamientos', '${s.throwsCompleted}'),
        if (s.averageDistance != null)
          ('Distancia media', '${num1(s.averageDistance, decimals: 2)} m'),
      ]),
      if (s.byDiagonal.isNotEmpty) ...[
        _caption('Promedio por diagonal'),
        _hBars([
          for (final b in s.byDiagonal)
            (_prettyKey(b.key), b.average, 4.0, num1(b.average, decimals: 2)),
        ], color: _primary),
      ],
      if (s.byComponent.isNotEmpty) ...[
        _caption('Promedio por componente'),
        _hBars([
          for (final b in s.byComponent)
            (_prettyKey(b.key), b.average, 4.0, num1(b.average, decimals: 2)),
        ], color: _teal),
      ],
      if (s.byBlock.isNotEmpty) ...[
        _caption('Puntaje por bloque'),
        _table(
          headers: ['Bloque', 'Total', 'Promedio'],
          rows: [
            for (final b in s.byBlock)
              [
                _prettyKey(b.key),
                num1(b.total, decimals: 0),
                num1(b.average, decimals: 2)
              ],
          ],
        ),
      ],
      if (s.failureTags.isNotEmpty) ...[
        _caption('Causas de fallo más frecuentes'),
        _hBars([
          for (final t in s.failureTags.take(10))
            (
              _prettyKey(t.key),
              t.value.toDouble(),
              s.failureTags.first.value.toDouble(),
              '${t.value}'
            ),
        ], color: _warning),
      ],
    ];
  }

  List<pw.Widget> _atleta(AthleteReport a, {bool withTitle = true}) {
    final d = a.dashboard;
    return [
      if (withTitle) _sectionTitle('Informe del atleta: ${a.athleteName}'),
      _kpis([
        ('Eval. de fuerza', '${d.strengthEvaluations}'),
        ('Última fuerza', pct(d.strengthLastScore)),
        ('Efectividad media', pct(d.strengthAverageEffectiveness)),
        ('Eval. de dirección', '${d.directionEvaluations}'),
        ('Última dirección', pct(d.directionLastScore)),
      ]),
      _kpis([
        ('Eval. SAREMAS+', '${d.saremasEvaluations}'),
        ('Último SAREMAS+', d.saremasLastTotalScore?.toString() ?? '-'),
        ('Promedio SAREMAS+', num1(d.saremasAverageScore)),
        ('Macrociclo activo', d.activeMacrocycleName ?? 'Sin macrociclo'),
        ('Avance del macrociclo', pct(d.macrocycleProgress, decimals: 0)),
      ]),
      if (d.currentPeriod != null && d.currentPeriod!.isNotEmpty)
        _caption('Periodo actual del macrociclo: ${d.currentPeriod}'),
      if (a.lastStrength != null) ...[
        _subTitle('Último resultado de fuerza por distancia'),
        _distanceBars(a.lastStrength!.effectivenessByDistance,
            a.lastStrength!.accuracyByDistance),
      ],
      if (a.strengthHistory.isNotEmpty) ...[
        _subTitle('Evolución en el control de fuerza'),
        _columnChart([
          for (var k = 0; k < a.strengthHistory.length; k++)
            (
              a.strengthHistory[k].date != null
                  ? formatShortDate(a.strengthHistory[k].date)
                  : 'Eval. ${k + 1}',
              a.strengthHistory[k].effectiveness
            ),
        ], maxValue: 100, suffix: '%'),
        pw.SizedBox(height: 6),
        _table(
          headers: ['Evaluación', 'Efectividad', 'Precisión'],
          rows: [
            for (var k = 0; k < a.strengthHistory.length; k++)
              [
                a.strengthHistory[k].date != null
                    ? formatShortDate(a.strengthHistory[k].date)
                    : 'Evaluación ${k + 1}',
                pct(a.strengthHistory[k].effectiveness),
                pct(a.strengthHistory[k].accuracy),
              ],
          ],
        ),
        if (a.strengthHistory.length >= 2)
          _note('Variación de efectividad entre la primera y la última '
              'evaluación: ${a.strengthTrend >= 0 ? '+' : ''}'
              '${a.strengthTrend.toStringAsFixed(1)} puntos.'),
      ],
      if (a.saremas.points.isNotEmpty) ...[
        _subTitle('Evolución en SAREMAS+'),
        _columnChart([
          for (final p in a.saremas.points)
            (formatShortDate(p.date), p.totalScore.toDouble()),
        ], maxValue: 140, suffix: ''),
        pw.SizedBox(height: 6),
        _note('Promedio general: ${num1(a.saremas.overallAverage)}  ·  '
            'Tendencia: ${_trendLabel(a.saremas.trend)}'),
      ],
    ];
  }

  /// Bloque de firma: imagen sobre una línea, nombre, cargo y fecha.
  pw.Widget _signatureBlock(StatsPdfSignature s, DateTime date) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 28),
      alignment: pw.Alignment.centerLeft,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Container(
            width: 220,
            height: 70,
            alignment: pw.Alignment.bottomLeft,
            child: pw.Image(pw.MemoryImage(s.image), fit: pw.BoxFit.contain),
          ),
          pw.Container(width: 220, height: 0.8, color: _text),
          pw.SizedBox(height: 4),
          pw.Text(s.name,
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _dark)),
          pw.Text(s.role, style: pw.TextStyle(fontSize: 8.5, color: _muted)),
          pw.Text('Fecha: ${formatShortDate(date)}', style: pw.TextStyle(fontSize: 8.5, color: _muted)),
        ],
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════════
  // COMPONENTES
  // ════════════════════════════════════════════════════════════════════

  pw.Widget _sectionTitle(String text) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 14, bottom: 8),
        padding: const pw.EdgeInsets.only(left: 8, top: 3, bottom: 3),
        decoration: pw.BoxDecoration(
          border: pw.Border(left: pw.BorderSide(color: _primary, width: 3)),
        ),
        child: pw.Text(text,
            style: pw.TextStyle(
                fontSize: 14, fontWeight: pw.FontWeight.bold, color: _dark)),
      );

  pw.Widget _subTitle(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10, bottom: 6),
        child: pw.Text(text,
            style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: _primary)),
      );

  pw.Widget _caption(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
        child: pw.Text(text,
            style: pw.TextStyle(
                fontSize: 9, fontWeight: pw.FontWeight.bold, color: _text)),
      );

  pw.Widget _note(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 4),
        child: pw.Text(text,
            style: pw.TextStyle(
                fontSize: 8, color: _muted, fontStyle: pw.FontStyle.italic)),
      );

  pw.Widget _empty(String text) => pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _rowAlt,
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Text(text, style: pw.TextStyle(color: _muted)),
      );

  pw.Widget _kpis(List<(String, String)> items) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          for (var k = 0; k < items.length; k++) ...[
            if (k > 0) pw.SizedBox(width: 6),
            pw.Expanded(
              child: pw.Container(
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  border: pw.Border.all(color: _line, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(items[k].$2,
                        maxLines: 1,
                        style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: _dark)),
                    pw.SizedBox(height: 2),
                    pw.Text(items[k].$1,
                        style: pw.TextStyle(fontSize: 7.5, color: _muted)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Barras horizontales: (etiqueta, valor, maximo, texto del valor).
  pw.Widget _hBars(List<(String, double, double, String)> items,
      {required PdfColor color}) {
    const track = 300.0;
    return pw.Column(
      children: [
        for (final it in items)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 2),
            child: pw.Row(
              children: [
                pw.SizedBox(
                  width: 120,
                  child: pw.Text(it.$1,
                      maxLines: 1, style: const pw.TextStyle(fontSize: 8.5)),
                ),
                pw.Container(
                  width: track,
                  height: 9,
                  alignment: pw.Alignment.centerLeft,
                  decoration: pw.BoxDecoration(
                    color: _rowAlt,
                    borderRadius: pw.BorderRadius.circular(2),
                  ),
                  child: pw.Container(
                    width: track * _frac(it.$2, it.$3),
                    height: 9,
                    decoration: pw.BoxDecoration(
                      color: color,
                      borderRadius: pw.BorderRadius.circular(2),
                    ),
                  ),
                ),
                pw.SizedBox(width: 6),
                pw.Text(it.$4,
                    style: pw.TextStyle(
                        fontSize: 8.5, fontWeight: pw.FontWeight.bold)),
              ],
            ),
          ),
      ],
    );
  }

  /// Efectividad y precision por distancia, en barras agrupadas.
  pw.Widget _distanceBars(DistanceTriple eff, DistanceTriple acc) {
    const names = ['Corta', 'Media', 'Larga'];
    final colors = [_primary, _teal, _indigo];
    const track = 260.0;
    pw.Widget bar(double v, PdfColor c, String label) => pw.Row(children: [
          pw.SizedBox(
              width: 62,
              child: pw.Text(label,
                  style: pw.TextStyle(fontSize: 7.5, color: _muted))),
          pw.Container(
            width: track,
            height: 8,
            alignment: pw.Alignment.centerLeft,
            decoration: pw.BoxDecoration(
                color: _rowAlt, borderRadius: pw.BorderRadius.circular(2)),
            child: pw.Container(
              width: track * _frac(v, 100),
              height: 8,
              decoration: pw.BoxDecoration(
                  color: c, borderRadius: pw.BorderRadius.circular(2)),
            ),
          ),
          pw.SizedBox(width: 6),
          pw.Text(pct(v), style: const pw.TextStyle(fontSize: 8)),
        ]);

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        for (var k = 0; k < 3; k++)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 58,
                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                  alignment: pw.Alignment.center,
                  decoration: pw.BoxDecoration(
                    color: colors[k],
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(names[k],
                      style: pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.white,
                          fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(width: 8),
                pw.Column(children: [
                  bar(eff.values[k], colors[k], 'Efectividad'),
                  pw.SizedBox(height: 2),
                  bar(acc.values[k], _secondary, 'Precisión'),
                ]),
              ],
            ),
          ),
      ],
    );
  }

  /// Grafico de columnas simple: (etiqueta, valor).
  pw.Widget _columnChart(List<(String, double)> items,
      {required double maxValue, String suffix = '', int? decimals}) {
    const height = 110.0;
    final maxV = items.isEmpty
        ? maxValue
        : [maxValue, ...items.map((e) => e.$2)].reduce((a, b) => a > b ? a : b);
    return pw.Container(
      height: height + 34,
      padding: const pw.EdgeInsets.fromLTRB(4, 6, 4, 0),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          for (final it in items)
            pw.Expanded(
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Text(
                      '${it.$2.toStringAsFixed(decimals ?? (it.$2 >= 100 ? 0 : 1))}$suffix',
                      style: pw.TextStyle(fontSize: 6.5, color: _muted)),
                  pw.SizedBox(height: 2),
                  pw.Container(
                    width: 14,
                    height: (height * _frac(it.$2, maxV)).clamp(1.0, height),
                    decoration: pw.BoxDecoration(
                      color: _primary,
                      borderRadius: pw.BorderRadius.only(
                        topLeft: pw.Radius.circular(2),
                        topRight: pw.Radius.circular(2),
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(it.$1,
                      maxLines: 1,
                      style: pw.TextStyle(fontSize: 6.5, color: _text)),
                  pw.SizedBox(height: 3),
                ],
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _table({
    required List<String> headers,
    required List<List<String>> rows,
    List<double>? flex,
  }) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      border: null,
      headerStyle: pw.TextStyle(
          fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: _dark),
      cellStyle: const pw.TextStyle(fontSize: 8),
      cellAlignment: pw.Alignment.centerLeft,
      headerAlignment: pw.Alignment.centerLeft,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
      oddRowDecoration: pw.BoxDecoration(color: _rowAlt),
      columnWidths: flex == null
          ? null
          : {
              for (var k = 0; k < flex.length; k++)
                k: pw.FlexColumnWidth(flex[k]),
            },
    );
  }

  pw.Widget _evaluationsTable(List<EvaluationSummary> list) => _table(
        headers: ['Fecha', 'Evaluación', 'Entrenador', 'Estado', 'Atletas', 'Lanz.'],
        rows: [
          for (final e in list)
            [
              formatShortDate(e.date),
              e.title,
              e.coachName.isEmpty ? '-' : e.coachName,
              e.stateLabel,
              '${e.athletesCount}',
              '${e.throwsCount}',
            ],
        ],
        flex: const [1.6, 3.2, 2.4, 1.5, 1.2, 1.1],
      );

  // ════════════════════════════════════════════════════════════════════
  // UTILIDADES
  // ════════════════════════════════════════════════════════════════════

  static double _frac(double v, double max) {
    if (max <= 0 || v <= 0) return 0;
    final f = v / max;
    return f > 1 ? 1 : f;
  }

  static double _maxOf(Iterable<double> values) {
    if (values.isEmpty) return 1;
    final m = values.reduce((a, b) => a > b ? a : b);
    return m <= 0 ? 1 : m;
  }

  static String _trendLabel(double t) {
    if (t > 0.05) return 'en mejora (+${t.toStringAsFixed(2)})';
    if (t < -0.05) return 'en descenso (${t.toStringAsFixed(2)})';
    return 'estable';
  }
}

/// Convierte claves de la API ("diagonal_1", "FalloDeFuerza") en texto
/// legible.
String _prettyKey(String key) {
  var s = key.replaceAll('_', ' ').replaceAll('-', ' ');
  s = s.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]!.toLowerCase()}');
  if (s.isEmpty) return key;
  return s[0].toUpperCase() + s.substring(1);
}

/// Version publica para la UI.
String prettyStatsKey(String key) => _prettyKey(key);
