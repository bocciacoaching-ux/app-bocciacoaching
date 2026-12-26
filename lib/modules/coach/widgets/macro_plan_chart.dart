import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/models/macrocycle_event.dart';
import '../../../data/models/mesocycle.dart';
import '../../../data/models/microcycle.dart';
import 'macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Plan anual del macrociclo como en el Excel ("Plan anual"), pero interactivo:
/// meses, semanas, eventos, etapa, mesociclo, microciclo, pico de rendimiento,
/// escala de carga y distribución del entrenamiento por semana.
///
/// Tocar una semana (cualquier celda de su columna) llama a [onWeekTap] para
/// editar sus cargas. La columna de etiquetas queda fija y las semanas se
/// desplazan en horizontal.
class MacroPlanChart extends StatefulWidget {
  final Macrocycle macrocycle;

  /// Semana tocada y su índice en `macrocycle.microcycles`.
  final void Function(Microcycle week, int index)? onWeekTap;

  /// Número de semana resaltada (la que se está editando).
  final int? highlightedWeek;

  /// Semanas con cargas editadas a mano (se marcan con un punto).
  final Set<int> customWeeks;

  /// Texto de ayuda: va en la misma línea que el control de zoom.
  final String? caption;

  const MacroPlanChart({
    super.key,
    required this.macrocycle,
    this.caption,
    this.onWeekTap,
    this.highlightedWeek,
    this.customWeeks = const {},
  });

  @override
  State<MacroPlanChart> createState() => _MacroPlanChartState();
}

class _MacroPlanChartState extends State<MacroPlanChart> {
  final _scroll = ScrollController();
  int? _hover;

  /// Zoom elegido con el control (null: el inicial, que muestra todo el mapa
  /// si entra con letra legible). Escala la tabla entera, etiquetas incluidas.
  double? _zoom;

  /// Escala con la que se dibujó la última vez (para anclar el zoom).
  double _scale = 1;
  static const _maxZoom = 1.6;

  /// Al abrir, si el mapa no entra entero, se ve desde la semana actual (con
  /// dos semanas de contexto antes), no desde la semana 1.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToToday());
  }

  void _scrollToToday() {
    if (!mounted || !_scroll.hasClients) return;
    final weeks = [...widget.macrocycle.microcycles]..sort((a, b) => a.startDate.compareTo(b.startDate));
    final now = DateTime.now();
    final i = weeks.indexWhere((w) => !now.isBefore(w.startDate) && !now.isAfter(w.endDate.add(const Duration(days: 1))));
    if (i <= 2) return;
    _scroll.jumpTo(((i - 2) * _cellW * _scale).clamp(0.0, _scroll.position.maxScrollExtent));
  }

  /// Cambia el zoom manteniendo en su lugar lo que está en el centro.
  void _setZoom(double z, double min) {
    final next = z.clamp(min, _maxZoom);
    if (_scroll.hasClients) {
      final pos = _scroll.position;
      final center = (pos.pixels + pos.viewportDimension / 2) / _scale;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final p = _scroll.position;
        _scroll.jumpTo((center * next - p.viewportDimension / 2).clamp(0.0, p.maxScrollExtent));
      });
    }
    setState(() => _zoom = next);
  }

  // Medidas
  static const _cellW = 42.0;
  static const _hMonth = 24.0;
  static const _hWeek = 26.0;
  static const _hDates = 30.0;
  static const _hEvent = 22.0;
  static const _hRow = 26.0;
  static const _hMicro = 28.0;
  static const _hPeak = 22.0;
  static const _hSection = 22.0;
  static const _hLoad = 96.0;
  static const _hDist = 24.0;

  static List<(String, bool Function(EventType), String, Color)> get _eventRows => [
        ('ch.concentraciones'.tr, _isCamp, 'L', AppColors.chart3),
        ('menu.competencias'.tr, _isComp, 'CN', const Color(0xFFC0392B)),
        ('menu.evaluaciones'.tr, _isEval, 'X', AppColors.chart6),
        ('ch.controles'.tr, _isControl, 'X', const Color(0xFF477D9E)),
        ('ch.intercambios'.tr, _isExchange, 'X', AppColors.chart2),
        ('ih.diaDescanso'.tr, _isRest, 'D', const Color(0xFF1B9337)),
      ];
  static bool _isCamp(EventType t) => t == EventType.concentracion || t == EventType.campus;
  static bool _isComp(EventType t) => t == EventType.competencia;
  static bool _isEval(EventType t) => t == EventType.evaluacion;
  static bool _isControl(EventType t) => t == EventType.controlTecnico;
  static bool _isExchange(EventType t) => t == EventType.intercambio;
  static bool _isRest(EventType t) => t == EventType.descanso;

  static const _months = ['ENE', 'FEB', 'MAR', 'ABR', 'MAY', 'JUN', 'JUL', 'AGO', 'SEP', 'OCT', 'NOV', 'DIC'];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.macrocycle;
    final weeks = [...m.microcycles]..sort((a, b) => a.startDate.compareTo(b.startDate));
    if (weeks.isEmpty) {
      return MacroCard(child: Text('macroPlanChart.sinSemanasParaMostrar'.tr));
    }
    final showPeriods = !m.isBlockModel;
    // Solo las filas de eventos que tienen algo (el Excel las muestra todas).
    final eventRows = _eventRows
        .where((r) => m.events.any((e) => r.$2(e.type) && weeks.any((w) => _overlaps(e, w))))
        .toList();

    return LayoutBuilder(builder: (context, c) {
      final labelW = c.maxWidth < 520 ? 104.0 : 150.0;
      // Escala que hace entrar todo el mapa en el ancho disponible.
      final naturalW = labelW + weeks.length * _cellW;
      final fit = ((c.maxWidth - 2) / naturalW).clamp(0.2, 1.0);
      // Al abrir: todo el mapa, salvo que la letra quede demasiado chica.
      final initial = fit >= 0.6 ? fit : 0.8;
      final scale = (_zoom ?? initial).clamp(fit, _maxZoom);
      _scale = scale;
      // Dibuja [child] a su tamaño natural de [w] de ancho y lo escala.
      Widget scaled(double w, Widget child) => SizedBox(
            width: w * scale,
            child: FittedBox(
              fit: BoxFit.fitWidth,
              alignment: Alignment.topLeft,
              child: SizedBox(width: w, child: child),
            ),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text(widget.caption ?? '',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35)),
          ),
          const SizedBox(width: AppSpace.s8),
          _zoomBar(scale, fit),
        ]),
        const SizedBox(height: AppSpace.s8),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            scaled(labelW, _labels(labelW, eventRows, showPeriods)),
            Expanded(
              child: Scrollbar(
                controller: _scroll,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _scroll,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(bottom: AppSpace.s8),
                  child: scaled(
                    weeks.length * _cellW,
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      _monthRow(weeks),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var i = 0; i < weeks.length; i++) _weekColumn(m, weeks, i, eventRows, showPeriods),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.s8),
        _legend(),
      ]);
    });
  }

  // ── Zoom ─────────────────────────────────────────────────────────────

  /// Control de zoom compacto: − porcentaje + y «ver todo» (el mapa entero
  /// en el ancho disponible).
  Widget _zoomBar(double scale, double fit) {
    final atFit = (scale - fit).abs() < 0.01;
    Widget btn(IconData icon, String tip, VoidCallback? onTap) => IconButton(
          tooltip: tip,
          onPressed: onTap,
          iconSize: 18,
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 36),
          icon: Icon(icon, color: onTap == null ? AppColors.iconMuted : AppColors.primary),
        );
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          btn(Symbols.remove_rounded, 'ml.alejar'.tr, atFit ? null : () => _setZoom(scale - 0.15, fit)),
          Semantics(
            label: 'ml.zoom'.tr,
            child: SizedBox(
              width: 48,
              child: Text('${(scale * 100).round()} %',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textStrong)),
            ),
          ),
          btn(Symbols.add_rounded, 'ml.acercar'.tr, scale >= _maxZoom ? null : () => _setZoom(scale + 0.15, fit)),
          Container(width: 1, height: 20, color: AppColors.border),
          btn(Symbols.fit_screen_rounded, 'ml.verTodo'.tr, atFit ? null : () => _setZoom(fit, fit)),
        ]),
      ),
    );
  }

  // ── Etiquetas (columna fija) ────────────────────────────────────────

  Widget _labels(double w, List<(String, bool Function(EventType), String, Color)> eventRows, bool showPeriods) {
    Widget label(String text, double h, {Color? bg, bool bold = true, Color? fg, Widget? leading}) => Container(
          height: h,
          width: w,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: bg ?? AppColors.background,
            border: Border(
              bottom: BorderSide(color: AppColors.border),
              right: BorderSide(color: AppColors.border),
            ),
          ),
          child: Row(children: [
            if (leading != null) ...[leading, const SizedBox(width: AppSpace.s6)],
            Expanded(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppType.caption,
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    color: fg ?? AppColors.textStrong,
                  )),
            ),
          ]),
        );

    return Column(children: [
      label('ch.meses'.tr, _hMonth, bg: AppColors.headerGradientTop, fg: AppColors.white),
      label('cal.semana'.tr, _hWeek),
      label('macrocycleDetail.fechas'.tr, _hDates, bold: false),
      for (final r in eventRows) label(r.$1, _hEvent, bold: false, fg: r.$4),
      if (showPeriods) label('mp.etapa'.tr, _hRow),
      label('macrocycleDetail.mesociclo'.tr, _hRow),
      label('ch.microciclo'.tr, _hMicro),
      label('microPlanner.picoRendimiento'.tr, _hPeak, bold: false),
      label('to.carga'.tr.toUpperCase(), _hSection, bg: AppColors.primary10),
      Container(
        height: _hLoad,
        width: w,
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border(bottom: BorderSide(color: AppColors.border), right: BorderSide(color: AppColors.border)),
        ),
        padding: const EdgeInsets.only(right: AppSpace.s6, top: AppSpace.s4, bottom: AppSpace.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('100%', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            Text('50%', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            Text('0%', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ],
        ),
      ),
      label('macroPlanChart.distribucion'.tr, _hSection, bg: AppColors.primary10),
      for (final (name, color) in MacroStyle.distribution)
        label(name, _hDist,
            bold: false,
            fg: AppColors.textPrimary,
            leading: Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs)))),
      label('st.total'.tr.toUpperCase(), _hDist, bg: AppColors.headerGradientTop, fg: AppColors.white),
    ]);
  }

  // ── Meses (celdas combinadas) ───────────────────────────────────────

  Widget _monthRow(List<Microcycle> weeks) {
    final spans = <(String, int)>[];
    for (final w in weeks) {
      final name = '${_months[w.startDate.month - 1]}${weeks.first.startDate.year != weeks.last.startDate.year ? ' ${w.startDate.year % 100}' : ''}';
      if (spans.isNotEmpty && spans.last.$1 == name) {
        spans[spans.length - 1] = (name, spans.last.$2 + 1);
      } else {
        spans.add((name, 1));
      }
    }
    return Row(children: [
      for (final (name, n) in spans)
        Container(
          width: _cellW * n,
          height: _hMonth,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primaryFill,
            border: Border(right: BorderSide(color: AppColors.white, width: 1.5)),
          ),
          child: Text(n == 1 ? name.substring(0, 3) : name,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.white, letterSpacing: 0.5)),
        ),
    ]);
  }

  // ── Columna de una semana ──────────────────────────────────────────

  Widget _weekColumn(
    Macrocycle m,
    List<Microcycle> weeks,
    int i,
    List<(String, bool Function(EventType), String, Color)> eventRows,
    bool showPeriods,
  ) {
    final w = weeks[i];
    final index = m.microcycles.indexWhere((x) => x.number == w.number);
    final selected = widget.highlightedWeek == w.number;
    final hovered = _hover == i;
    final current = _isCurrent(w);
    final meso = m.mesocycles.where((x) => x.name == w.mesocycleName).firstOrNull;
    final competition = m.events.any((e) => e.type == EventType.competencia && _overlaps(e, w));
    final peak = w.hasPeakPerformance || w.type == MicrocycleType.competitivo;
    final values = MacroStyle.distributionValues(w.trainingDistribution);
    final total = (w.trainingDistribution.total * 100).round();
    final (barPct, barColor) = competition
        ? (100, const Color(0xFFE74C3C))
        : (w.type == MicrocycleType.competitivo || w.type == MicrocycleType.choque)
            ? (w.type == MicrocycleType.competitivo ? 100 : _barPercent(w.type), AppColors.chart5)
            : (_barPercent(w.type), AppColors.primary);
    final weekEvents = m.events.where((e) => _overlaps(e, w)).map((e) => e.name).toList();

    Widget cell(double h, {Widget? child, Color? bg, String? text, Color? fg, bool bold = false, double size = 10.5}) =>
        Container(
          height: h,
          width: _cellW,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              bottom: BorderSide(color: AppColors.border),
              right: BorderSide(color: AppColors.border),
            ),
          ),
          child: child ??
              (text == null || text.isEmpty
                  ? null
                  : Text(text,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: size,
                        fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                        color: fg ?? AppColors.textPrimary,
                      ))),
        );

    final tooltip = [
      '${'microPlanner.semana'.trParams({'a': '${w.number}'})} · ${MacroStyle.range(w.startDate, w.endDate)}',
      'ch.microcicloDe'.trParams({'a': w.type.label}) + (peak ? ' · ${'ch.pico'.tr}' : ''),
      if (meso != null) 'ch.mesocicloDe'.trParams({'a': meso.name}),
      if (showPeriods && (w.periodName ?? '').isNotEmpty) 'ch.etapaDe'.trParams({'a': w.periodName!}),
      if (weekEvents.isNotEmpty) 'ch.eventosDe'.trParams({'a': weekEvents.join(', ')}),
      for (var k = 0; k < 6; k++) '${MacroStyle.distribution[k].$1}: ${(values[k] * 100).round()}%',
      if (widget.onWeekTap != null) 'macroPlanChart.tocaParaEditarCargas'.tr,
    ].join('\n');

    final column = Column(children: [
      cell(_hWeek,
          text: '${w.number}',
          bold: true,
          fg: selected ? AppColors.white : AppColors.textStrong,
          bg: selected ? AppColors.primary : (current ? AppColors.secondary : null),
          child: widget.customWeeks.contains(w.number)
              ? Stack(alignment: Alignment.center, children: [
                  Text('${w.number}',
                      style: TextStyle(
                          fontSize: AppType.caption,
                          fontWeight: FontWeight.w800,
                          color: selected ? AppColors.white : AppColors.primaryStrong)),
                  Positioned(
                    top: 3,
                    right: 4,
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: selected ? AppColors.white : AppColors.chart5,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ])
              : null),
      cell(_hDates,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${w.startDate.day}', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            Text('${w.endDate.day}', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ])),
      for (final r in eventRows)
        () {
          final hit = m.events.any((e) => r.$2(e.type) && _overlaps(e, w));
          return cell(_hEvent, text: hit ? r.$3 : '', bold: true, fg: r.$4, bg: hit ? r.$4.withValues(alpha: 0.08) : null);
        }(),
      if (showPeriods)
        () {
          final type = _periodType(m, w);
          return cell(_hRow,
              text: _periodAbbrev(weeks, i), bold: true, size: 10, bg: type == null ? null : MacroStyle.period(type).withValues(alpha: 0.22));
        }(),
      cell(_hRow,
          text: meso == null ? '' : _mesoAbbrev(meso.type),
          bold: true,
          size: 10,
          fg: meso == null ? null : MacroStyle.meso(meso.type),
          bg: meso == null ? null : MacroStyle.meso(meso.type).withValues(alpha: 0.12)),
      cell(_hMicro,
          text: _microLabel(w.type),
          bold: true,
          fg: MacroStyle.micro(w.type),
          bg: MacroStyle.micro(w.type).withValues(alpha: 0.14)),
      cell(_hPeak, text: peak ? '▲' : '', fg: AppColors.error, bg: peak ? AppColors.errorContainer : null),
      cell(_hSection, bg: AppColors.primary10),
      cell(_hLoad,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s6, AppSpace.s4, AppSpace.s6, 0),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FractionallySizedBox(
                heightFactor: (barPct / 100).clamp(0.02, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: barColor,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.xs)),
                  ),
                ),
              ),
            ),
          )),
      cell(_hSection, bg: AppColors.primary10),
      for (var k = 0; k < 6; k++)
        cell(_hDist,
            text: '${(values[k] * 100).round()}',
            size: 10,
            fg: values[k] >= 0.3 ? AppColors.white : AppColors.textPrimary,
            // Mapa de calor: más intenso cuanto mayor es el porcentaje.
            bg: values[k] <= 0 ? null : MacroStyle.distribution[k].$2.withValues(alpha: (0.12 + values[k] * 1.6).clamp(0.12, 0.95))),
      cell(_hDist,
          text: '$total',
          bold: true,
          size: 10,
          fg: AppColors.white,
          bg: total == 100 ? AppColors.headerGradientTop : AppColors.error),
    ]);

    final interactive = widget.onWeekTap != null && index >= 0;
    return MouseRegion(
      cursor: interactive ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = i),
      onExit: (_) => setState(() => _hover = null),
      child: Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 450),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: interactive ? () => widget.onWeekTap!(m.microcycles[index], index) : null,
          child: Container(
            foregroundDecoration: BoxDecoration(
              color: hovered && interactive ? AppColors.primary.withValues(alpha: 0.07) : null,
              border: selected ? Border.all(color: AppColors.primary, width: 2) : null,
            ),
            child: column,
          ),
        ),
      ),
    );
  }

  // ── Leyenda ────────────────────────────────────────────────────────

  Widget _legend() {
    Widget chip(String code, String text, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: 1),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(AppRadius.xs)),
            child: Text(code, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: color)),
          ),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]);
    Widget bar(String text, Color color) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.xs))),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]);
    return Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
      for (final t in MicrocycleType.values) chip(_microLabel(t), t.label, MacroStyle.micro(t)),
      bar('ch.cargaNormal'.tr, AppColors.primary),
      bar('ch.choqueComp'.tr, AppColors.chart5),
      bar('macroPlanChart.semanaCompetencia'.tr, const Color(0xFFE74C3C)),
      if (widget.customWeeks.isNotEmpty)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: AppColors.chart5, shape: BoxShape.circle)),
          const SizedBox(width: AppSpace.s4),
          Text('macroPlanChart.cargasEditadas'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]),
    ]);
  }

  // ── Utilidades (mismas abreviaturas del Excel) ──────────────────────

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _overlaps(MacrocycleEvent e, Microcycle w) =>
      !_day(w.startDate).isAfter(_day(e.endDate)) && !_day(w.endDate).isBefore(_day(e.startDate));

  static bool _isCurrent(Microcycle w) {
    final today = _day(DateTime.now());
    return !today.isBefore(_day(w.startDate)) && !today.isAfter(_day(w.endDate));
  }

  static PeriodType? _periodType(Macrocycle m, Microcycle w) {
    for (final p in m.periods) {
      if (p.name == w.periodName) return p.type;
    }
    final d = _day(w.startDate);
    for (final p in m.periods) {
      if (!d.isBefore(_day(p.startDate)) && !d.isAfter(_day(p.endDate))) return p.type;
    }
    return null;
  }

  /// Abreviatura de la etapa (G1, E1, C1, TO…), solo en la primera semana de cada tramo.
  static String _periodAbbrev(List<Microcycle> weeks, int index) {
    final name = weeks[index].periodName ?? '';
    if (index > 0 && weeks[index - 1].periodName == name) return '';
    final lower = name.toLowerCase();
    if (lower.contains('recuperaci')) return 'RC';
    if (lower.contains('transici')) return 'TO';
    final prefix = lower.contains('general')
        ? 'G'
        : lower.contains('especial')
            ? 'E'
            : lower.contains('precompet')
                ? 'P'
                : lower.contains('compet')
                    ? 'C'
                    : '';
    if (prefix.isEmpty) return '';
    var count = 0;
    for (var j = 0; j <= index; j++) {
      final pn = weeks[j].periodName ?? '';
      final starts = j == 0 || weeks[j - 1].periodName != pn;
      final l = pn.toLowerCase();
      final same = switch (prefix) {
        'G' => l.contains('general'),
        'E' => l.contains('especial'),
        'P' => l.contains('precompet'),
        _ => l.contains('compet') && !l.contains('precompet'),
      };
      if (starts && same) count++;
    }
    return '$prefix$count';
  }

  static String _mesoAbbrev(MesocycleType type) => switch (type) {
        MesocycleType.introductorio => 'MI',
        MesocycleType.desarrollador => 'MB',
        MesocycleType.estabilizador => 'ME',
        MesocycleType.precompetitivo => 'MP',
        MesocycleType.competitivo => 'MCP',
        MesocycleType.recuperacion => 'MR',
        MesocycleType.acumulacion => 'AC',
        MesocycleType.transformacion => 'TF',
        MesocycleType.realizacion => 'RE',
      };

  static String _microLabel(MicrocycleType type) => switch (type) {
        MicrocycleType.transitorio => 'μ1',
        MicrocycleType.ordinario => 'μ2',
        MicrocycleType.activacion => 'μ3',
        MicrocycleType.estabilizacion => 'ES',
        MicrocycleType.intensidad => 'μ6',
        MicrocycleType.choque => 'μ4',
        MicrocycleType.competitivo => 'μ5',
        MicrocycleType.recuperacion => 'μ7',
        MicrocycleType.evaluacion => 'EV',
        MicrocycleType.descarga => 'DE',
      };

  /// Llenado de la barra de carga según el tipo de semana (igual que el Excel).
  static int _barPercent(MicrocycleType type) => switch (type) {
        MicrocycleType.transitorio => 42,
        MicrocycleType.ordinario => 48,
        MicrocycleType.activacion => 58,
        MicrocycleType.estabilizacion => 52,
        MicrocycleType.intensidad => 62,
        MicrocycleType.choque => 56,
        MicrocycleType.competitivo => 64,
        MicrocycleType.recuperacion => 43,
        MicrocycleType.evaluacion => 50,
        MicrocycleType.descarga => 40,
      };
}

// ════════════════════════════════════════════════════════════════════
// Editar las cargas de una semana
// ════════════════════════════════════════════════════════════════════

/// Diálogo para editar las cargas de una semana: tipo de microciclo, pico de
/// rendimiento y distribución del entrenamiento (debe sumar 100%).
/// Devuelve la semana modificada o null si se canceló.
Future<Microcycle?> showWeekLoadsDialog(BuildContext context, Microcycle micro) {
  return showDialog<Microcycle>(
    context: context,
    builder: (_) => _WeekLoadsDialog(micro: micro),
  );
}

class _WeekLoadsDialog extends StatefulWidget {
  final Microcycle micro;
  const _WeekLoadsDialog({required this.micro});

  @override
  State<_WeekLoadsDialog> createState() => _WeekLoadsDialogState();
}

class _WeekLoadsDialogState extends State<_WeekLoadsDialog> {
  late MicrocycleType _type = widget.micro.type;
  late bool _peak = widget.micro.hasPeakPerformance;
  late List<int> _values = _percent(widget.micro.trainingDistribution);
  // Personalizada si la semana ya no coincide con la distribución de su tipo.
  late bool _custom = !_same(_values, _percent(TrainingDistribution.forMicrocycleType(widget.micro.type)));

  static List<int> _percent(TrainingDistribution d) =>
      MacroStyle.distributionValues(d).map((v) => (v * 100).round()).toList();
  static bool _same(List<int> a, List<int> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  int get _total => _values.fold(0, (s, v) => s + v);

  void _setType(MicrocycleType t) => setState(() {
        _type = t;
        if (!_custom) _values = _percent(TrainingDistribution.forMicrocycleType(t));
      });

  void _setValue(int i, int v) => setState(() {
        _custom = true;
        _values = [..._values]..[i] = v.clamp(0, 100);
      });

  /// Ajusta el último componente con valor para que el total quede en 100%.
  void _balance() => setState(() {
        final diff = 100 - _total;
        var target = _values.lastIndexWhere((v) => v > 0);
        if (target < 0) target = 2;
        _values = [..._values]..[target] = (_values[target] + diff).clamp(0, 100);
      });

  @override
  Widget build(BuildContext context) {
    final w = widget.micro;
    final valid = _total == 100;
    final wide = MediaQuery.sizeOf(context).width >= 600;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      titlePadding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s20, AppSpace.s4),
      title: Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
          decoration: BoxDecoration(
            color: MacroStyle.micro(_type).withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Text('S${w.number}',
              style: TextStyle(fontWeight: FontWeight.w800, color: MacroStyle.micro(_type), fontSize: AppType.body)),
        ),
        const SizedBox(width: AppSpace.s8),
        Expanded(child: Text('macroPlanChart.cargasSemana'.tr)),
      ]),
      content: SizedBox(
        width: wide ? 520 : double.maxFinite,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              '${MacroStyle.range(w.startDate, w.endDate)}'
              '${(w.mesocycleName ?? '').isEmpty ? '' : ' · ${w.mesocycleName}'}',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s12),
            Text('macroPlanChart.tipoMicrociclo'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: AppSpace.s8),
            Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
              for (final t in MicrocycleType.values)
                ChoiceChip(
                  label: Text(t.label),
                  selected: t == _type,
                  showCheckmark: false,
                  selectedColor: MacroStyle.micro(t),
                  backgroundColor: MacroStyle.micro(t).withValues(alpha: 0.08),
                  labelStyle: TextStyle(
                      color: t == _type ? AppColors.white : MacroStyle.micro(t), fontWeight: FontWeight.w600, fontSize: AppType.label),
                  side: BorderSide(color: MacroStyle.micro(t).withValues(alpha: 0.4)),
                  onSelected: (_) => _setType(t),
                ),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _peak,
              title: Text('microPlanner.picoRendimiento'.tr),
              onChanged: (v) => setState(() => _peak = v),
            ),
            Row(children: [
              Expanded(child: Text('macrocycleDetail.distribucionEntrenamiento'.tr, style: TextStyle(fontWeight: FontWeight.w700))),
              if (_custom)
                TextButton(
                  onPressed: () => setState(() {
                    _custom = false;
                    _values = _percent(TrainingDistribution.forMicrocycleType(_type));
                  }),
                  child: Text('macroPlanChart.usarTipo'.tr),
                ),
            ]),
            const SizedBox(height: AppSpace.s4),
            for (var i = 0; i < 6; i++)
              Row(children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: MacroStyle.distribution[i].$2, borderRadius: BorderRadius.circular(AppRadius.xs)),
                ),
                const SizedBox(width: AppSpace.s8),
                SizedBox(
                  width: wide ? 120 : 96,
                  child: Text(MacroStyle.distribution[i].$1, style: const TextStyle(fontSize: AppType.label)),
                ),
                Expanded(
                  child: Slider(
                    value: _values[i].toDouble(),
                    min: 0,
                    max: 100,
                    divisions: 20,
                    activeColor: MacroStyle.distribution[i].$2,
                    label: '${_values[i]}%',
                    onChanged: (v) => _setValue(i, v.round()),
                  ),
                ),
                SizedBox(
                  width: 74,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _step(Symbols.remove_rounded, () => _setValue(i, _values[i] - 1)),
                    Expanded(
                      child: Text('${_values[i]}%',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700)),
                    ),
                    _step(Symbols.add_rounded, () => _setValue(i, _values[i] + 1)),
                  ]),
                ),
              ]),
            const SizedBox(height: AppSpace.s6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              decoration: BoxDecoration(
                color: valid ? AppColors.successBg : AppColors.errorBg,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(children: [
                Expanded(
                  child: Text(valid ? 'st.total'.tr : 'macroPlanChart.porcentajesDebenSumar100'.tr,
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: AppType.label, color: valid ? AppColors.success : AppColors.error)),
                ),
                if (!valid)
                  TextButton(onPressed: _balance, child: Text('macroPlanChart.ajustar100'.tr)),
                Text('$_total%',
                    style: TextStyle(
                        fontWeight: FontWeight.bold, fontSize: AppType.body, color: valid ? AppColors.success : AppColors.error)),
              ]),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('comun.cancelar'.tr)),
        AppButton.primary(onPressed: valid
              ? () {
                  double v(int i) => _values[i] / 100;
                  Navigator.of(context).pop(w.copyWith(
                    type: _type,
                    hasPeakPerformance: _peak,
                    trainingDistribution: TrainingDistribution(
                      fisicaGeneral: v(0),
                      fisicaEspecial: v(1),
                      tecnica: v(2),
                      tactica: v(3),
                      teorica: v(4),
                      psicologica: v(5),
                    ),
                  ));
                }
              : null, child: Text('sl.aplicar'.tr)),
      ],
    );
  }

  Widget _step(IconData icon, VoidCallback onTap) => InkResponse(
        onTap: onTap,
        radius: 16,
        child: Padding(padding: const EdgeInsets.all(AppSpace.s2), child: Icon(icon, size: 16, color: AppColors.iconMuted)),
      );
}
