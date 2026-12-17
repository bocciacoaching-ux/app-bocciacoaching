import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/reports/report_file_saver.dart';
import '../../../core/reports/stats_pdf_builder.dart';
import '../../../core/services/boccia_ball_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/boccia_ball.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../widgets/ball_performance_view.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Colores reales de juego.
Color get _red => AppColors.teamRed;

/// Marcas con licencia de World Boccia.
Color get _licensedColor => AppColors.chart2Text;
Color get _blue => AppColors.teamBlue;

Color ballColor(BocciaBall b) => b.isRed ? _red : _blue;

/// Calibración de boccias del atleta BC3: registra cada bola (color y apodo),
/// sus mediciones (a qué altura de la rampa se suelta y hasta dónde llega) y
/// descarga el PDF con las alturas estimadas para 1,5 a 10 m, una hoja por color.
///
/// Cada medición guarda el piso (baldosa, Taraflex o madera): la bola corre
/// distinto en cada uno, así que la calibración se ve y se calcula por piso.
class BocciaCalibrationScreen extends StatefulWidget {
  /// Modo entrenador (solo lectura): calibración de [athleteId].
  final String? athleteId;
  final String? athleteName;

  const BocciaCalibrationScreen({super.key, this.athleteId, this.athleteName});

  @override
  State<BocciaCalibrationScreen> createState() => _BocciaCalibrationScreenState();
}

class _BocciaCalibrationScreenState extends State<BocciaCalibrationScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _service = BocciaBallService.instance;

  /// Entrenador viendo la calibración de un atleta: sin editar.
  bool get _readOnly => widget.athleteId != null;
  List<BocciaBall>? _balls;
  String? _error;
  bool _exporting = false;

  /// Piso que se está viendo: mediciones y estimaciones son solo de este piso.
  BallFloor _floor = BallFloor.baldosa;
  bool _floorRestored = false;
  static const _floorKey = 'boccia_calibration_floor';

  /// Bola abierta por última vez (tabla por piso en escritorio).
  String? _focusId;

  /// Pestaña: 0 = mis bolas, 1 = rendimiento y cambios.
  int _tab = 0;
  BallPerformance? _perf;
  String? _perfError;

  /// El atleta de la sesión es BC3 (rampa): calibración por piso.
  bool _sessionBc3 = false;

  /// BC3: calibración en la rampa. Las demás categorías ven la ficha de cada bola.
  bool get _isBc3 => _sessionBc3 || (_balls ?? const <BocciaBall>[]).any((b) => b.points.isNotEmpty);

  @override
  void initState() {
    super.initState();
    if (!_readOnly) {
      _sessionBc3 = (context.read<SessionProvider>().session?.categories ?? const <String>[])
          .any((c) => c.toUpperCase().contains('BC3'));
    }
    _load();
  }

  Future<void> _loadPerf() async {
    final r = await _service.performance(athleteId: widget.athleteId);
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _perf = r.data;
        _perfError = null;
      } else {
        _perfError = r.error;
      }
    });
  }

  Future<void> _load() async {
    final r = await _service.list(athleteId: widget.athleteId);
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _balls = r.data;
        _error = null;
      } else {
        _error = r.error;
      }
    });
    if (r.ok) _loadPerf();
    if (r.ok && !_floorRestored) await _restoreFloor();
  }

  /// Primera carga: el último piso elegido; si no hay, el piso con más mediciones.
  Future<void> _restoreFloor() async {
    _floorRestored = true;
    String? saved;
    try {
      saved = (await SharedPreferences.getInstance()).getString(_floorKey);
    } catch (_) {}
    if (!mounted) return;
    final BallFloor floor;
    if (saved != null) {
      floor = BallFloor.parse(saved);
    } else {
      floor = BallFloor.values.reduce((a, b) => _countOn(b) > _countOn(a) ? b : a);
    }
    if (floor != _floor) setState(() => _floor = floor);
  }

  void _apply(BocciaBall ball) {
    final list = [..._balls ?? <BocciaBall>[]];
    final i = list.indexWhere((b) => b.id == ball.id);
    if (i < 0) {
      list.add(ball);
    } else {
      list[i] = ball;
    }
    setState(() => _balls = list);
  }

  void _snack(String msg, {bool error = false}) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null),
      );

  List<BocciaBall> _ofColor(bool red) => (_balls ?? const []).where((b) => b.isRed == red).toList();

  /// Bolas que van al PDF: las elegidas; si no hay, las calibradas (máximo 6).
  List<BocciaBall> _forExport(bool red) {
    final all = _ofColor(red).map((b) => b.onFloor(_floor)).toList();
    final selected = all.where((b) => b.selected).toList();
    if (selected.isNotEmpty) return selected;
    return all.where((b) => b.calibrated).take(6).toList();
  }

  // ── Acciones ───────────────────────────────────────────────────────

  Future<void> _editBall({BocciaBall? ball, bool red = true}) async {
    final name = TextEditingController(text: ball?.name ?? '');
    final notes = TextEditingController(text: ball?.notes ?? '');
    final brand = TextEditingController(text: ball?.brand ?? '');
    final model = TextEditingController(text: ball?.model ?? '');
    final weight = TextEditingController(
        text: ball?.weightG == null
            ? ''
            : (ball!.weightG! == ball.weightG!.roundToDouble()
                ? '${ball.weightG!.round()}'
                : ball.weightG!.toStringAsFixed(1)));
    var color = ball?.isRed ?? red;
    BallHardness? hardness = ball?.hardness;
    String? cover = ball?.cover;
    var saving = false;
    final narrow = MediaQuery.sizeOf(context).width < 600;

    Future<void> save(BuildContext ctx, StateSetter set) async {
      if (name.text.trim().isEmpty || saving) return;
      final w = weight.text.trim().isEmpty ? null : double.tryParse(weight.text.trim().replaceAll(',', '.'));
      if (weight.text.trim().isNotEmpty && w == null) {
        _snack('Escribe el peso en gramos (ej.: 275).', error: true);
        return;
      }
      set(() => saving = true);
      final r = await _service.save(
        ballId: ball?.id,
        color: color ? 'roja' : 'azul',
        name: name.text.trim(),
        notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
        brand: brand.text.trim().isEmpty ? null : brand.text.trim(),
        model: model.text.trim().isEmpty ? null : model.text.trim(),
        hardness: hardness,
        weightG: w,
        cover: cover,
      );
      if (!ctx.mounted) return;
      if (!r.ok) {
        set(() => saving = false);
        _snack(r.error!, error: true);
        return;
      }
      _apply(r.data!);
      _loadPerf();
      Navigator.of(ctx).pop();
    }

    InputDecoration deco(String label, {String? hint, String? suffix}) => InputDecoration(
          labelText: label,
          hintText: hint,
          suffixText: suffix,
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        );

    Widget sectionLabel(String t) => Padding(
          padding: const EdgeInsets.only(top: AppSpace.s12, bottom: AppSpace.s6),
          child: Text(t, style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800)),
        );

    List<Widget> fields(BuildContext ctx, StateSetter set) => [
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: true, icon: Icon(Icons.circle, color: _red, size: 16), label: Text('Roja')),
              ButtonSegment(value: false, icon: Icon(Icons.circle, color: _blue, size: 16), label: Text('Azul')),
            ],
            selected: {color},
            showSelectedIcon: false,
            onSelectionChanged: (v) => set(() => color = v.first),
          ),
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: name,
            maxLength: 60,
            autofocus: ball == null && !narrow,
            textCapitalization: TextCapitalization.sentences,
            decoration: deco('Nombre o apodo', hint: 'Ej.: R1 · La firme'),
          ),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: brand,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                decoration: deco('Marca'),
                onChanged: (_) => set(() {}),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: TextField(
                controller: model,
                maxLength: 60,
                textCapitalization: TextCapitalization.words,
                decoration: deco('Modelo (opcional)'),
              ),
            ),
          ]),
          Row(children: [
            Icon(Icons.verified_outlined, size: 15, color: _licensedColor),
            const SizedBox(width: AppSpace.s4),
            Expanded(
              child: Text('Marcas con licencia World Boccia $ballLicensePeriod',
                  style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            ),
            InkWell(
              onTap: () => launchUrl(Uri.parse(ballLicenseUrl), mode: LaunchMode.externalApplication),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
                child: Text('Ver fuente',
                    style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.primary)),
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.s6),
          Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
            for (final b in ballBrandSuggestions)
              ChoiceChip(
                label: Text(b, style: const TextStyle(fontSize: AppType.caption)),
                selected: licensedMakerFor(brand.text)?.name == b,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => set(() => brand.text = b),
              ),
          ]),
          if (brand.text.trim().length >= 3 && licensedMakerFor(brand.text) == null)
            Container(
              margin: const EdgeInsets.only(top: AppSpace.s8),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, size: 16, color: AppColors.warning),
                SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'Esta marca no tiene licencia de World Boccia $ballLicensePeriod: sirve para entrenar y '
                    'para torneos locales, pero no para competencias avaladas por World Boccia.',
                    style: TextStyle(fontSize: AppType.caption, height: 1.35, color: AppColors.textPrimary),
                  ),
                ),
              ]),
            ),
          sectionLabel('Dureza'),
          Row(children: [
            for (final (i, h) in BallHardness.values.indexed) ...[
              if (i > 0) const SizedBox(width: AppSpace.s4),
              Expanded(
                child: _HardnessOption(
                  hardness: h,
                  selected: h == hardness,
                  onTap: () => set(() => hardness = h == hardness ? null : h),
                ),
              ),
            ],
          ]),
          const SizedBox(height: AppSpace.s12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: weight,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: deco('Peso', hint: 'Ej.: 275', suffix: 'g'),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: SegmentedButton<String>(
                segments: [
                  for (final e in ballCovers.entries) ButtonSegment(value: e.key, label: Text(e.value)),
                ],
                selected: {if (cover != null) cover!},
                emptySelectionAllowed: true,
                showSelectedIcon: false,
                onSelectionChanged: (v) => set(() => cover = v.isEmpty ? null : v.first),
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.s12),
          TextField(
            controller: notes,
            maxLength: 200,
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            decoration: deco('Notas (opcional)', hint: 'Cómo se comporta, para qué tiro la usas…'),
          ),
        ];

    List<Widget> actions(BuildContext ctx, StateSetter set) => [
          TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          AppButton.primary(onPressed: saving ? null : () => save(ctx, set), child: saving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Guardar')),
        ];

    final title = ball == null ? 'Nueva bola' : 'Editar bola';
    if (narrow) {
      await showAppModal<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: AppSpace.s12),
                Text(title, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
                const SizedBox(height: AppSpace.s12),
                ...fields(ctx, set),
                const SizedBox(height: AppSpace.s6),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  ...actions(ctx, set).expand((w) => [w, const SizedBox(width: AppSpace.s8)]).take(3),
                ]),
              ]),
            ),
          ),
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
            title: Text(title),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: fields(ctx, set),
                ),
              ),
            ),
            actions: actions(ctx, set),
          ),
        ),
      );
    }
  }

  Future<void> _deleteBall(BocciaBall ball) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('¿Eliminar "${ball.name}"?'),
        content: Text(ball.points.isEmpty
            ? (ball.selected
                ? 'Saldrá de tu juego de bolas y el cambio quedará registrado.'
                : 'Se eliminará su ficha.')
            : 'Se pierden también sus mediciones de calibración.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          AppButton.danger(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await _service.delete(ball.id);
    if (!mounted) return;
    if (!r.ok) {
      _snack(r.error!, error: true);
      return;
    }
    setState(() => _balls = (_balls ?? []).where((b) => b.id != ball.id).toList());
    _loadPerf();
  }

  Future<void> _toggleSelected(BocciaBall ball) async {
    final r = await _service.setSelected(ball.id, !ball.selected);
    if (!mounted) return;
    if (!r.ok) {
      _snack(r.error!, error: true);
      return;
    }
    HapticFeedback.selectionClick();
    _apply(r.data!);
    _loadPerf();
  }

  Future<void> _addPoint(BocciaBall ball) => _pointForm(ball);

  /// Formulario de una medición: nueva o, con [point], para corregirla sin borrarla.
  Future<void> _pointForm(BocciaBall ball, {BallPoint? point}) async {
    String num(double v) => v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1).replaceAll('.', ',');
    final height = TextEditingController(text: point == null ? '' : num(point.heightCm));
    final distance = TextEditingController(
        text: point == null || (point.isOut && point.distanceCm <= 0) ? '' : num(point.distanceCm));
    var floor = point?.floor ?? _floor;
    var isOut = point?.isOut ?? false;
    var saving = false;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final title = point == null ? 'Nueva medición · ${ball.name}' : 'Editar medición · ${ball.name}';

    Future<void> save(BuildContext ctx, StateSetter set) async {
      final h = double.tryParse(height.text.replaceAll(',', '.'));
      // Con la bola fuera la distancia es opcional (0 = no se midió).
      final d = double.tryParse(distance.text.replaceAll(',', '.')) ?? (isOut ? 0.0 : null);
      if (h == null || d == null || saving) return;
      set(() => saving = true);
      final r = point == null
          ? await _service.addPoint(ball.id, heightCm: h, distanceCm: d, floor: floor, isOut: isOut)
          : await _service.updatePoint(point.id, heightCm: h, distanceCm: d, floor: floor, isOut: isOut);
      if (!ctx.mounted) return;
      if (!r.ok) {
        set(() => saving = false);
        _snack(r.error!, error: true);
        return;
      }
      HapticFeedback.lightImpact();
      _apply(r.data!);
      Navigator.of(ctx).pop();
      if (floor != _floor) {
        _setFloor(floor);
        _snack('Medición ${point == null ? 'guardada' : 'movida'} a ${floor.label}');
      } else if (point != null) {
        _snack('Medición actualizada');
      }
    }

    List<Widget> fields(BuildContext ctx, StateSetter set) => [
          Text(
            'Suelta la bola en caída libre (sin empujarla), mide a qué altura de la rampa la pusiste y hasta dónde llegó.',
            style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpace.s12),
          const Text('¿En qué piso la mediste?', style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800)),
          const SizedBox(height: AppSpace.s8),
          for (final f in BallFloor.values)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: _floorTile(
                f,
                selected: f == floor,
                compact: false,
                subtitle: f.description,
                onTap: () => set(() => floor = f),
                trailing: Icon(
                  f == floor ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: f == floor ? floorColor(f) : AppColors.iconMuted,
                ),
              ),
            ),
          const SizedBox(height: AppSpace.s6),
          Row(children: [
            Expanded(
              child: TextField(
                controller: height,
                autofocus: !narrow,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Altura en la rampa',
                  hintText: 'Ej.: 45',
                  suffixText: 'cm',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: TextField(
                controller: distance,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: isOut ? 'Hasta dónde llegó (opcional)' : 'Hasta dónde llegó',
                  hintText: 'Ej.: 450',
                  suffixText: 'cm',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                ),
                onSubmitted: (_) => save(ctx, set),
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.s6),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: isOut,
            onChanged: (v) => set(() => isOut = v),
            secondary: Icon(Icons.logout_rounded, color: isOut ? AppColors.error : AppColors.iconMuted),
            title: const Text('Bola fuera', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text(
              'Se salió de la cancha. No cuenta para estimar alturas, pero marca desde qué altura se sale.',
              style: TextStyle(fontSize: AppType.label),
            ),
          ),
        ];

    List<Widget> actions(BuildContext ctx, StateSetter set) => [
          TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          AppButton.primary(onPressed: saving ? null : () => save(ctx, set), child: saving
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Guardar')),
        ];

    if (narrow) {
      // Móvil: hoja inferior, más cómoda con el teclado abierto.
      await showAppModal<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => Padding(
            padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: AppSpace.s12),
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w800)),
                const SizedBox(height: AppSpace.s8),
                ...fields(ctx, set),
                const SizedBox(height: AppSpace.s12),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  ...actions(ctx, set).expand((w) => [w, const SizedBox(width: AppSpace.s8)]).take(3),
                ]),
              ]),
            ),
          ),
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
            title: Text(point == null ? 'Medición de "${ball.name}"' : 'Editar medición de "${ball.name}"'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: fields(ctx, set),
                ),
              ),
            ),
            actions: actions(ctx, set),
          ),
        ),
      );
    }
  }

  Future<void> _export() async {
    if (_exporting) return;
    final red = _forExport(true);
    final blue = _forExport(false);
    if (red.isEmpty && blue.isEmpty) {
      _snack('Calibra al menos una bola en ${_floor.label} (agrega mediciones) para generar el documento.', error: true);
      return;
    }
    setState(() => _exporting = true);
    try {
      final name = widget.athleteName?.trim().isNotEmpty == true
          ? widget.athleteName!.trim()
          : (context.read<SessionProvider>().session?.fullName.trim() ?? 'Atleta');
      final bytes = await StatsPdfBuilder()
          .buildBallCalibration(athleteName: name, red: red, blue: blue, floorLabel: _floor.label);
      final file = 'Calibracion boccias ${name.split(' ').first} ${_floor.label}.pdf';
      final path = await saveReportFile(bytes, file);
      if (!mounted) return;
      if (reportDownloadsDirectly || path == null) {
        _snack('Documento descargado: $file');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Documento listo: $file'),
          action: SnackBarAction(label: 'Abrir', onPressed: () => openReportFile(path)),
          duration: const Duration(seconds: 6),
        ));
      }
    } catch (_) {
      if (mounted) _snack('No se pudo generar el documento. Intenta de nuevo.', error: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  // ── Piso ───────────────────────────────────────────────────────────

  Future<void> _setFloor(BallFloor f) async {
    if (f == _floor) return;
    HapticFeedback.selectionClick();
    setState(() => _floor = f);
    try {
      await (await SharedPreferences.getInstance()).setString(_floorKey, f.key);
    } catch (_) {}
  }

  int _countOn(BallFloor f) => (_balls ?? const <BocciaBall>[]).fold(0, (s, b) => s + b.countOn(f));
  int _ballsOn(BallFloor f) => (_balls ?? const <BocciaBall>[]).where((b) => b.countOn(f) > 0).length;

  Widget _floorTile(
    BallFloor f, {
    required bool selected,
    required bool compact,
    required VoidCallback onTap,
    String? subtitle,
    Widget? trailing,
  }) {
    final c = floorColor(f);
    final n = _countOn(f);
    final balls = _ballsOn(f);
    final sub = subtitle ??
        (compact
            ? '$n med.'
            : '$n ${n == 1 ? 'medición' : 'mediciones'} · $balls ${balls == 1 ? 'bola' : 'bolas'}');
    return Semantics(
      selected: selected,
      button: true,
      label: 'Piso ${f.label}',
      child: Material(
        color: selected ? c.withValues(alpha: 0.12) : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: selected ? c : AppColors.border, width: selected ? 2 : 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? AppSpace.s8 : AppSpace.s12, vertical: compact ? AppSpace.s8 : AppSpace.s8),
            child: Row(children: [
              FloorSwatch(f, size: compact ? 24 : 30),
              SizedBox(width: compact ? 7 : 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(f.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: compact ? 13 : 13.5, fontWeight: FontWeight.w800)),
                  Text(sub,
                      maxLines: compact ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ]),
              ),
              if (trailing != null)
                trailing
              else if (selected && !compact)
                Icon(Icons.check_rounded, color: c, size: 18),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _floorSelector({required bool vertical, required bool compact}) {
    final tiles = [
      for (final f in BallFloor.values)
        _floorTile(f, selected: f == _floor, compact: compact, onTap: () => _setFloor(f)),
    ];
    if (vertical) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final t in tiles) Padding(padding: const EdgeInsets.only(bottom: AppSpace.s8), child: t),
      ]);
    }
    return Row(children: [
      for (var i = 0; i < tiles.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpace.s8),
        Expanded(child: tiles[i]),
      ],
    ]);
  }

  Widget _floorBand() {
    final c = floorColor(_floor);
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: 18, color: c),
        const SizedBox(width: AppSpace.s8),
        Expanded(
          child: Text.rich(
            TextSpan(style: const TextStyle(fontSize: AppType.label, height: 1.35), children: [
              TextSpan(text: _readOnly ? 'Calibración del atleta en ' : 'Estás viendo la calibración en '),
              TextSpan(text: _floor.label, style: const TextStyle(fontWeight: FontWeight.w800)),
              const TextSpan(
                text: '. Las mediciones (altura en la rampa → hasta dónde llega) y las alturas estimadas '
                    'de cada bola se calculan solo con este piso; con 3 o más mediciones la estimación es confiable.',
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// Altura de referencia para comparar pisos.
  static const _refHeight = 40.0;

  Widget _comparisonCard() {
    final all = _balls ?? const <BocciaBall>[];
    final onlySelected = all.any((b) => b.selected);
    final pool = onlySelected ? all.where((b) => b.selected).toList() : all;
    final values = <BallFloor, double>{};
    final counts = <BallFloor, int>{};
    for (final f in BallFloor.values) {
      final ds = <double>[
        for (final b in pool)
          if ((b.floors[f]?.count ?? 0) >= 2)
            if (b.floors[f]!.distanceAt(_refHeight) case final d? when d > 0) d,
      ];
      if (ds.isNotEmpty) values[f] = ds.reduce((a, b) => a + b) / ds.length;
      counts[f] = pool.fold(0, (s, b) => s + b.countOn(f));
    }
    final maxV = values.values.fold<double>(0, math.max);

    String note;
    if (values.isEmpty) {
      note = 'Registra al menos 2 mediciones por bola en un piso para ver cuánto corren.';
    } else if (values.length < 2) {
      note = 'Mide tus bolas en otro piso para comparar cuánto corren en cada uno.';
    } else if (values[_floor] == null) {
      note = 'Aún no hay datos suficientes en ${_floor.label} para compararlo.';
    } else {
      final cur = values[_floor]!;
      final ref = _floor != BallFloor.baldosa && values.containsKey(BallFloor.baldosa)
          ? BallFloor.baldosa
          : values.keys.firstWhere((f) => f != _floor);
      final pct = ((cur - values[ref]!) / values[ref]! * 100).round();
      note = pct.abs() < 3
          ? 'En ${_floor.label} tus bolas corren casi igual que en ${ref.label.toLowerCase()}.'
          : pct < 0
              ? 'En ${_floor.label} tus bolas corren ${pct.abs()} % menos que en ${ref.label.toLowerCase()}: súbelas más en la rampa.'
              : 'En ${_floor.label} tus bolas corren $pct % más que en ${ref.label.toLowerCase()}: bájalas en la rampa.';
    }
    final weak = [
      for (final f in values.keys)
        if ((counts[f] ?? 0) < 6) f.label,
    ];
    if (weak.isNotEmpty && values.length >= 2) {
      note += ' ${weak.join(' y ')} ${weak.length == 1 ? 'tiene' : 'tienen'} pocas mediciones (estimación débil).';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('Cómo corren según el piso', style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
        Text('soltadas a ${_refHeight.round()} cm · ${onlySelected ? 'bolas elegidas' : 'todas las bolas'}',
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        for (final f in BallFloor.values)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.s6),
            child: Row(children: [
              SizedBox(
                width: 70,
                child: Text(f.label,
                    style: TextStyle(fontSize: AppType.label, fontWeight: f == _floor ? FontWeight.w800 : FontWeight.w400)),
              ),
              Expanded(
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.xs)),
                  alignment: Alignment.centerLeft,
                  child: values[f] == null || maxV <= 0
                      ? null
                      : FractionallySizedBox(
                          widthFactor: (values[f]! / (maxV * 1.1)).clamp(0.02, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: floorColor(f),
                              borderRadius: const BorderRadius.horizontal(right: Radius.circular(AppRadius.xs)),
                            ),
                          ),
                        ),
                ),
              ),
              SizedBox(
                width: 54,
                child: Text(
                  values[f] == null ? '—' : '${(values[f]! / 100).toStringAsFixed(2)} m',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: FontWeight.w700,
                    color: values[f] == null ? AppColors.textSecondary : AppColors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ]),
          ),
        const SizedBox(height: AppSpace.s2),
        Text(note, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary, height: 1.35)),
      ]),
    );
  }

  /// Bola que se muestra en la tabla por piso (escritorio): la última abierta.
  BocciaBall? get _focusBall {
    final all = _balls ?? const <BocciaBall>[];
    return all.where((b) => b.id == _focusId).firstOrNull ??
        all.where((b) => b.selected && b.floors.isNotEmpty).firstOrNull ??
        all.where((b) => b.floors.isNotEmpty).firstOrNull;
  }

  Widget _floorTable(BocciaBall b) {
    const distances = [200.0, 300.0, 400.0, 500.0, 600.0, 700.0, 800.0, 900.0];
    final cur = floorColor(_floor).withValues(alpha: 0.1);
    Widget cell(String t, {bool head = false, bool right = true, bool hl = false, bool muted = false}) => Container(
          color: hl ? cur : null,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
          alignment: right ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(t,
              style: TextStyle(
                fontSize: head ? 11 : 12.5,
                fontWeight: head || hl ? FontWeight.w700 : FontWeight.w400,
                color: head || muted ? AppColors.textSecondary : AppColors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              )),
        );
    String value(BallFloor f, double d) {
      for (final e in b.floors[f]?.estimates ?? const <BallEstimate>[]) {
        if ((e.distanceCm - d).abs() < 0.5) return '${fmtCm(e.heightCm)}${e.extrapolated ? ' *' : ''}';
      }
      return '–';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Dónde ponerla · ${b.name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800)),
        Text('altura en la rampa por piso', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        const SizedBox(height: AppSpace.s8),
        Table(
          columnWidths: const {0: FlexColumnWidth(0.9)},
          border: TableBorder(horizontalInside: BorderSide(color: AppColors.background)),
          children: [
            TableRow(
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              children: [
                cell('Distancia', head: true, right: false),
                for (final f in BallFloor.values) cell(f.label, head: true, hl: f == _floor),
              ],
            ),
            for (final d in distances)
              TableRow(children: [
                cell('${(d / 100).round()} m', right: false),
                for (final f in BallFloor.values)
                  cell(value(f, d), hl: f == _floor, muted: value(f, d) == '–'),
              ]),
          ],
        ),
        const SizedBox(height: AppSpace.s6),
        Text('* Extrapolada · – sin datos suficientes en ese piso',
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
      ]),
    );
  }

  // ── UI ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final balls = _balls;
    return AppScaffold(
      key: _scaffoldKey,
      maxContentWidth: AppContentWidth.wide,
      backgroundColor: AppColors.background,
      drawer: _readOnly ? null : const AppDrawer(activeRoute: AppDrawerRoute.boccias),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        // Opción del menú: sin salto de "atrás". Si se llegó empujando la
        // pantalla (perfil o modo entrenador), sí se puede volver.
        leading: _readOnly || Navigator.of(context).canPop() && !AppScaffold.usesPersistentDrawer(context)
            ? IconButton(tooltip: 'Volver',
                icon: Icon(Icons.arrow_back, color: AppColors.textSecondary),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : (AppScaffold.usesPersistentDrawer(context)
                ? null
                : IconButton(tooltip: 'Abrir menú',
                    icon: Icon(Icons.menu, color: AppColors.textSecondary),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  )),
        title: Text(
            _readOnly
                ? 'Boccias · ${(widget.athleteName ?? 'Atleta').split(' ').first}'
                : 'Mis boccias',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleLarge.copyWith(fontSize: AppType.titleSm)),
        centerTitle: true,
        actions: [
          if (_isBc3)
            IconButton(
              tooltip: 'Descargar PDF de ${_floor.label} (una hoja por color)',
              onPressed: _exporting ? null : _export,
              icon: _exporting
                  ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                  : Icon(Icons.picture_as_pdf_outlined, color: AppColors.primary),
            ),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      body: balls == null
          ? Center(
              child: _error == null
                  ? CircularProgressIndicator(color: AppColors.primary)
                  : Padding(
                      padding: const EdgeInsets.all(AppSpace.s24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.iconMuted),
                        const SizedBox(height: AppSpace.s8),
                        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                        const SizedBox(height: AppSpace.s8),
                        AppButton.secondary(onPressed: _load, child: const Text('Reintentar')),
                      ]),
                    ),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _load,
              // Móvil: una columna. Tablet: selector y comparación arriba, bolas en dos columnas.
              // Escritorio: además, panel lateral con la comparación y la tabla por piso.
              child: LayoutBuilder(builder: (context, c) {
                final desktop = c.maxWidth >= 1120;
                final wide = c.maxWidth >= 820;
                Widget label(String t) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s8),
                      child: Text(t.toUpperCase(),
                          style: TextStyle(
                              fontSize: AppType.caption,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: AppColors.textSecondary)),
                    );
                final ballCols = wide
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: _colorSection(true)),
                        const SizedBox(width: AppSpace.s20),
                        Expanded(child: _colorSection(false)),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _colorSection(true),
                        const SizedBox(height: AppSpace.s20),
                        _colorSection(false),
                      ]);
                final List<Widget> children;
                if (!_isBc3 && desktop) {
                  // Escritorio (BC1, BC2, BC4): bolas a la izquierda y rendimiento al lado.
                  children = [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          _specsBand(),
                          const SizedBox(height: AppSpace.s4),
                          ballCols,
                        ]),
                      ),
                      const SizedBox(width: AppSpace.s20),
                      SizedBox(
                        width: 430,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          label('Rendimiento y cambios de bolas'),
                          _performance(twoColumns: false),
                        ]),
                      ),
                    ]),
                  ];
                } else if (_tab == 1) {
                  children = [_tabs(), const SizedBox(height: AppSpace.s12), _performance(twoColumns: wide)];
                } else if (!_isBc3) {
                  children = [_tabs(), const SizedBox(height: AppSpace.s12), _specsBand(), const SizedBox(height: AppSpace.s4), ballCols];
                } else if (desktop) {
                  final focus = _focusBall;
                  children = [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          label('Piso de la medición'),
                          _floorSelector(vertical: false, compact: false),
                          const SizedBox(height: AppSpace.s12),
                          _floorBand(),
                          const SizedBox(height: AppSpace.s8),
                          ballCols,
                        ]),
                      ),
                      const SizedBox(width: AppSpace.s20),
                      SizedBox(
                        width: 340,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          label('Comparación general'),
                          _comparisonCard(),
                          if (focus != null) ...[const SizedBox(height: AppSpace.s12), _floorTable(focus)],
                        ]),
                      ),
                    ]),
                  ];
                } else if (wide) {
                  children = [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        flex: 21,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          label('Piso de la medición'),
                          _floorSelector(vertical: true, compact: false),
                        ]),
                      ),
                      const SizedBox(width: AppSpace.s16),
                      Expanded(
                        flex: 20,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          label('Comparación general'),
                          _comparisonCard(),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: AppSpace.s8),
                    _floorBand(),
                    const SizedBox(height: AppSpace.s8),
                    ballCols,
                  ];
                } else {
                  children = [
                    label('Piso de la medición'),
                    _floorSelector(vertical: false, compact: true),
                    const SizedBox(height: AppSpace.s8),
                    _floorBand(),
                    const SizedBox(height: AppSpace.s12),
                    _comparisonCard(),
                    const SizedBox(height: AppSpace.s4),
                    ballCols,
                  ];
                }
                // BC3: las pestañas van encima de la calibración por piso.
                if (_isBc3 && _tab == 0) children.insertAll(0, [_tabs(), const SizedBox(height: AppSpace.s12)]);
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(wide ? AppSpace.s20 : AppSpace.s16, AppSpace.s12, wide ? AppSpace.s20 : AppSpace.s16, AppSpace.s32),
                  children: children,
                );
              }),
            ),
    );
  }

  // ── Ficha y rendimiento (todas las categorías) ─────────────────────

  Widget _tabs() {
    const items = [
      (Icons.sports_baseball_outlined, 'Mis bolas'),
      (Icons.insights_rounded, 'Rendimiento y cambios'),
    ];
    return Container(
      padding: const EdgeInsets.all(AppSpace.s2),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(children: [
        for (final (i, (icon, text)) in items.indexed)
          Expanded(
            child: Semantics(
              selected: _tab == i,
              button: true,
              child: Material(
                color: _tab == i ? AppColors.surface : Colors.transparent,
                elevation: _tab == i ? 1 : 0,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  onTap: () {
                    if (_tab == i) return;
                    HapticFeedback.selectionClick();
                    setState(() => _tab = i);
                    if (i == 1 && _perf == null) _loadPerf();
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s8),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(icon, size: 17, color: _tab == i ? AppColors.primary : AppColors.textSecondary),
                      const SizedBox(width: AppSpace.s6),
                      Flexible(
                        child: Text(text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppType.bodySm,
                              fontWeight: FontWeight.w700,
                              color: _tab == i ? AppColors.textPrimary : AppColors.textSecondary,
                            )),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _specsBand() => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              _readOnly
                  ? 'Bolas del atleta con su marca, dureza y peso. La ★ marca las 6 por color con las que juega; '
                      'cada cambio queda registrado para compararlo con su rendimiento.'
                  : 'Registra la marca, modelo, dureza y peso de cada bola y marca con ★ las 6 por color con las '
                      'que juegas. Cada cambio queda guardado para compararlo con tu rendimiento.',
              style: const TextStyle(fontSize: AppType.label, height: 1.35),
            ),
          ),
        ]),
      );

  Widget _performance({required bool twoColumns}) {
    final p = _perf;
    if (p == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s32),
        child: Center(
          child: _perfError == null
              ? CircularProgressIndicator(color: AppColors.primary)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_perfError!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s8),
                  AppButton.secondary(onPressed: _loadPerf, child: const Text('Reintentar')),
                ]),
        ),
      );
    }
    return BallPerformanceView(data: p, twoColumns: twoColumns, readOnly: _readOnly);
  }

  Widget _specChip(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Text(text,
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
      );

  /// La marca tiene licencia de World Boccia.
  Widget _licenseChip() => Tooltip(
        message: 'Fabricante con licencia de World Boccia $ballLicensePeriod: válida en torneos internacionales',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
          decoration: BoxDecoration(color: AppColors.chart2Bg, borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.verified_rounded, size: 11, color: _licensedColor),
            SizedBox(width: AppSpace.s2),
            Text('Licencia WB',
                style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: _licensedColor)),
          ]),
        ),
      );

  /// Marca · modelo, dureza, peso y cubierta.
  Widget _specChips(BocciaBall b) => Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
        if (b.brandModel != null) _specChip(b.brandModel!),
        if (b.licensed == true) _licenseChip(),
        if (b.hardness != null) HardnessChip(b.hardness!),
        if (b.weightG != null)
          _specChip('${b.weightG! == b.weightG!.roundToDouble() ? b.weightG!.round() : b.weightG!.toStringAsFixed(1)} g'),
        if (b.cover != null) _specChip(ballCovers[b.cover] ?? b.cover!),
      ]);

  /// Entró al juego hace poco: etiqueta "Entró 18 nov".
  bool _recentlyIn(BocciaBall b) =>
      b.selected && b.inGameSince != null && DateTime.now().difference(b.inGameSince!).inDays <= 45;

  /// Contenido desplegado de una bola sin calibración en rampa (BC1, BC2, BC4).
  List<Widget> _plainChildren(BocciaBall b) => [
        if ((b.notes ?? '').isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s6),
              child: Text(b.notes!, style: const TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic)),
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Row(children: [
            Icon(Icons.event_outlined, size: 15, color: AppColors.iconMuted),
            const SizedBox(width: AppSpace.s6),
            Expanded(
              child: Text(
                b.selected
                    ? (b.inGameSince == null
                        ? 'En el juego'
                        : 'En el juego desde el ${ballDay(b.inGameSince!)}')
                    : 'Fuera del juego${_readOnly ? '' : ': toca la ★ para elegirla'}',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ),
          ]),
        ),
        if (!_readOnly) ...[
          const SizedBox(height: AppSpace.s6),
          Row(children: [
            TextButton.icon(
              onPressed: () => _editBall(ball: b),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text('Editar ficha'),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Eliminar bola',
              onPressed: () => _deleteBall(b),
              icon: Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
            ),
          ]),
        ],
      ];

  Widget _colorSection(bool red) {
    final balls = _ofColor(red);
    final selected = balls.where((b) => b.selected).length;
    final color = red ? _red : _blue;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: AppSpace.s8),
      Row(children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.s8),
        Text(red ? 'Bolas rojas' : 'Bolas azules', style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w900)),
        const SizedBox(width: AppSpace.s8),
        Flexible(
          child: Text('$selected de 6 para jugar',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ),
        const Spacer(),
        if (!_readOnly)
          TextButton.icon(
            onPressed: () => _editBall(red: red),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Agregar'),
          ),
      ]),
      if (balls.isEmpty)
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Text(
              _readOnly
                  ? 'El atleta aún no registra bolas ${red ? 'rojas' : 'azules'}.'
                  : 'Aún no registras bolas ${red ? 'rojas' : 'azules'}.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
        )
      else
        for (final b in balls) _ballCard(b),
    ]);
  }

  /// B 6 · T 4 · M – : en qué pisos está calibrada la bola.
  Widget _floorPips(BocciaBall b) => Wrap(spacing: AppSpace.s4, runSpacing: AppSpace.s4, children: [
        for (final f in BallFloor.values)
          Builder(builder: (_) {
            final n = b.countOn(f);
            final c = floorColor(f);
            final cur = f == _floor && n > 0;
            return Tooltip(
              message: '${f.label}: ${n == 0 ? 'sin mediciones' : '$n ${n == 1 ? 'medición' : 'mediciones'}'}',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                decoration: BoxDecoration(
                  color: n > 0 ? c.withValues(alpha: 0.13) : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(
                    color: cur ? c : (n > 0 ? Colors.transparent : AppColors.border),
                    width: cur ? 1.4 : 1,
                  ),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: n > 0 ? c : AppColors.border,
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s4),
                  Text('${f.short} ${n > 0 ? n : '–'}',
                      style: TextStyle(
                        fontSize: AppType.caption,
                        fontWeight: FontWeight.w700,
                        color: n > 0 ? AppColors.textPrimary : AppColors.textSecondary,
                      )),
                ]),
              ),
            );
          }),
      ]);

  Widget _ballCard(BocciaBall b) {
    final color = ballColor(b);
    final v = b.onFloor(_floor);
    final floorName = _floor.label;
    final missingHere = v.points.isEmpty && b.points.isNotEmpty;
    final others = [
      for (final f in BallFloor.values)
        if (f != _floor && b.countOn(f) > 0) '${b.countOn(f)} en ${f.label.toLowerCase()}',
    ];
    // Las de bola fuera no cuentan para la recta; marcan desde qué altura se sale.
    final inCourt = v.points.where((p) => !p.isOut).length;
    final outFrom = b.floors[_floor]?.outFromHeightCm;
    final info = v.points.isEmpty
        ? (b.points.isEmpty ? 'Sin mediciones todavía' : 'Sin mediciones en $floorName')
        : [
            '${v.points.length} ${v.points.length == 1 ? 'medición' : 'mediciones'} en $floorName',
            if (v.minDistanceCm != null) 'de ${fmtCm(v.minDistanceCm!)} a ${fmtCm(v.maxDistanceCm!)}',
            if (v.r2 != null) 'ajuste ${(v.r2! * 100).round()} %',
            if (outFrom != null) 'se sale desde ${fmtCm(outFrom)}',
            if (inCourt < 3) 'necesita 3 o más dentro de la cancha',
          ].join(' · ');
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: b.selected ? color.withValues(alpha: 0.55) : AppColors.border, width: b.selected ? 1.5 : 1),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey('ball-${b.id}'),
          onExpansionChanged: (open) {
            if (open && _focusId != b.id) setState(() => _focusId = b.id);
          },
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s2),
          childrenPadding: const EdgeInsets.fromLTRB(AppSpace.s12, 0, AppSpace.s12, AppSpace.s12),
          leading: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 4, offset: const Offset(0, 2)),
            ]),
          ),
          title: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.s6, runSpacing: AppSpace.s2, children: [
            Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
            if (_recentlyIn(b))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                decoration: BoxDecoration(color: AppColors.warningContainer, borderRadius: BorderRadius.circular(AppRadius.sm)),
                child: Text('Entró ${ballDay(b.inGameSince!)}',
                    style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.warning)),
              ),
          ]),
          subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (_isBc3)
              Text(
                info,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            if (b.hasSpecs)
              Padding(padding: EdgeInsets.only(top: _isBc3 ? AppSpace.s4 : AppSpace.s2), child: _specChips(b))
            else if (!_isBc3)
              Text(
                _readOnly ? 'Sin ficha' : 'Sin ficha: agrega marca, dureza y peso en Editar ficha',
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
              ),
            if (_isBc3) ...[
              const SizedBox(height: AppSpace.s4),
              _floorPips(b),
            ],
          ]),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (_readOnly)
              (b.selected
                  ? Tooltip(
                      message: 'Elegida para jugar',
                      child: Icon(Icons.star_rounded, color: AppColors.rating))
                  : const SizedBox.shrink())
            else
              IconButton(
                tooltip: b.selected ? 'Quitar del juego' : 'Elegir para jugar (máx. 6)',
                onPressed: () => _toggleSelected(b),
                icon: Icon(b.selected ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: b.selected ? AppColors.rating : AppColors.iconMuted),
              ),
            Icon(Icons.expand_more_rounded, color: AppColors.iconMuted),
          ]),
          children: !_isBc3 ? _plainChildren(b) : [
            if ((b.notes ?? '').isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s8),
                  child: Text(b.notes!, style: const TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic)),
                ),
              ),
            if (missingHere)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
                decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Row(children: [
                  Icon(Icons.warning_amber_rounded, size: 17, color: AppColors.warning),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      'Sin mediciones en $floorName. Tiene ${others.join(' y ')}; '
                      '${_readOnly ? 'aún no está calibrada' : 'mídela en este piso para estimar alturas'}.',
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                    ),
                  ),
                ]),
              )
            else if (v.points.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text('Sin mediciones todavía.',
                    style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
              )
            else ...[
              for (final p in v.points)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s2),
                  child: Row(children: [
                    Icon(p.isOut ? Icons.logout_rounded : Icons.straighten_rounded,
                        size: 15, color: p.isOut ? AppColors.error : AppColors.iconMuted),
                    const SizedBox(width: AppSpace.s6),
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: 'Soltada a ${fmtCm(p.heightCm)} → '),
                          if (p.isOut) ...[
                            TextSpan(
                                text: 'bola fuera',
                                style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
                            if (p.distanceCm > 0) TextSpan(text: ' (llegó a ${fmtCm(p.distanceCm)})'),
                          ] else
                            TextSpan(text: 'llegó a ${fmtCm(p.distanceCm)}'),
                        ]),
                        style: const TextStyle(fontSize: AppType.label),
                      ),
                    ),
                    if (!_readOnly)
                      IconButton(
                        tooltip: 'Editar medición',
                        iconSize: 17,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _pointForm(b, point: p),
                        icon: Icon(Icons.edit_outlined, color: AppColors.primary),
                      ),
                    if (!_readOnly)
                      IconButton(
                        tooltip: 'Eliminar medición',
                        iconSize: 17,
                        visualDensity: VisualDensity.compact,
                        onPressed: () async {
                          final r = await _service.deletePoint(p.id);
                          if (!mounted) return;
                          r.ok ? _apply(r.data!) : _snack(r.error!, error: true);
                        },
                        icon: Icon(Icons.close_rounded, color: AppColors.iconMuted),
                      ),
                  ]),
                ),
              if (v.calibrated) ...[
                const SizedBox(height: AppSpace.s6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Dónde ponerla en $floorName (estimado):',
                      style: const TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: AppSpace.s6),
                Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s6, children: [
                  for (final e in v.estimates.where((e) => e.distanceCm % 100 == 0 || e.distanceCm == 150))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                      decoration: BoxDecoration(
                        color: e.extrapolated ? AppColors.background : color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text('${fmtCm(e.distanceCm)} → ${fmtCm(e.heightCm)}${e.extrapolated ? ' *' : ''}',
                          style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700)),
                    ),
                ]),
                const SizedBox(height: AppSpace.s4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('* Fuera del rango medido en este piso: verifícala en pista.',
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ),
              ],
            ],
            if (!_readOnly) ...[
              const SizedBox(height: AppSpace.s8),
              Row(children: [
                AppButton.secondary(onPressed: () => _addPoint(b), icon: const Icon(Icons.add_rounded, size: 18), child: Text(missingHere ? 'Medición en $floorName' : 'Medición')),
                const SizedBox(width: AppSpace.s8),
                TextButton(onPressed: () => _editBall(ball: b), child: const Text('Editar')),
                const Spacer(),
                IconButton(
                  tooltip: 'Eliminar bola',
                  onPressed: () => _deleteBall(b),
                  icon: Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Color de cada piso (selector, barras, marcas).
Color floorColor(BallFloor f) => switch (f) {
      BallFloor.baldosa => const Color(0xFF7C8794),
      BallFloor.taraflex => const Color(0xFF2E8C7F),
      BallFloor.madera => const Color(0xFFA86E2E),
    };

/// Muestra de textura del piso: baldosas, piso deportivo o tablas de madera.
class FloorSwatch extends StatelessWidget {
  final BallFloor floor;
  final double size;

  const FloorSwatch(this.floor, {super.key, this.size = 28});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.27),
          border: Border.all(color: switch (floor) {
            BallFloor.baldosa => const Color(0xFFAEB5BD),
            BallFloor.taraflex => const Color(0xFF23756A),
            BallFloor.madera => const Color(0xFF93602A),
          }),
        ),
        child: CustomPaint(painter: _FloorPainter(floor)),
      );
}

class _FloorPainter extends CustomPainter {
  final BallFloor floor;

  _FloorPainter(this.floor);

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    switch (floor) {
      case BallFloor.baldosa:
        canvas.drawRect(rect, Paint()..color = const Color(0xFFC9CED4));
        final line = Paint()
          ..color = Colors.white
          ..strokeWidth = math.max(1.2, s.width / 22);
        for (var i = 1; i < 3; i++) {
          final x = s.width * i / 3;
          canvas.drawLine(Offset(x, 0), Offset(x, s.height), line);
          final y = s.height * i / 3;
          canvas.drawLine(Offset(0, y), Offset(s.width, y), line);
        }
      case BallFloor.taraflex:
        canvas.drawRect(rect, Paint()..color = const Color(0xFF2E8C7F));
        final stripe = Paint()..color = const Color(0xFF3A9C8F);
        final step = s.height / 5;
        for (var y = step / 2; y < s.height; y += step) {
          canvas.drawRect(Rect.fromLTWH(0, y, s.width, step / 2), stripe);
        }
      case BallFloor.madera:
        canvas.drawRect(rect, Paint()..color = const Color(0xFFC48A4A));
        final plank = s.width / 3;
        final light = Paint()..color = const Color(0xFFCF9858);
        final seam = Paint()
          ..color = const Color(0xFF93602A)
          ..strokeWidth = 1;
        for (var i = 0; i < 3; i++) {
          if (i.isOdd) canvas.drawRect(Rect.fromLTWH(plank * i, 0, plank, s.height), light);
          if (i > 0) canvas.drawLine(Offset(plank * i, 0), Offset(plank * i, s.height), seam);
        }
        canvas.drawLine(Offset(0, s.height * 0.6), Offset(plank, s.height * 0.6), seam);
        canvas.drawLine(Offset(plank * 2, s.height * 0.35), Offset(s.width, s.height * 0.35), seam);
    }
  }

  @override
  bool shouldRepaint(_FloorPainter old) => old.floor != floor;
}


/// Escala de dureza: un solo tono, de claro (blanda) a oscuro (dura).
const List<Color> _hardnessFill = [
  Color(0xFFEDE9F6),
  Color(0xFFD9D0EE),
  Color(0xFFB9A9DF),
  Color(0xFF8D74C9),
  Color(0xFF5E44A0),
];

/// En oscuro la escala va de un morado tenue (blanda) a uno intenso (dura),
/// para no poner fondos claros sobre la página oscura.
Color hardnessColor(BallHardness h) => AppColors.isDark
    ? const Color(0xFF8D74C9).withValues(alpha: 0.18 + 0.16 * h.index)
    : _hardnessFill[h.index];
Color hardnessInk(BallHardness h) =>
    AppColors.isDark ? (h.index >= 3 ? Colors.white : const Color(0xFFD9D0EE)) : (h.index >= 3 ? Colors.white : const Color(0xFF2E2152));

/// "Dureza media" con el tono de su nivel.
class HardnessChip extends StatelessWidget {
  final BallHardness hardness;
  const HardnessChip(this.hardness, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
        decoration: BoxDecoration(color: hardnessColor(hardness), borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Text('Dureza ${hardness.label.toLowerCase()}',
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: hardnessInk(hardness))),
      );
}

/// Opción de dureza en la ficha de la bola.
class _HardnessOption extends StatelessWidget {
  final BallHardness hardness;
  final bool selected;
  final VoidCallback onTap;

  const _HardnessOption({required this.hardness, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        label: 'Dureza ${hardness.label}',
        child: Material(
          color: selected ? (AppColors.isDark ? const Color(0xFF8D74C9).withValues(alpha: 0.22) : const Color(0xFFF3EFFB)) : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(
              color: selected ? (AppColors.isDark ? const Color(0xFFB9A9DF) : const Color(0xFF5E44A0)) : AppColors.border,
              width: selected ? 2 : 1.2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s2, AppSpace.s8, AppSpace.s2, AppSpace.s6),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                FractionallySizedBox(
                  widthFactor: 0.7,
                  child: Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: hardnessColor(hardness),
                      borderRadius: BorderRadius.circular(AppRadius.xs),
                      border: hardness.index == 0 ? Border.all(color: const Color(0xFFD9D0EE)) : null,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.s4),
                Text(hardness.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppType.caption,
                      fontWeight: FontWeight.w700,
                      color: selected ? (AppColors.isDark ? const Color(0xFFD9D0EE) : const Color(0xFF2E2152)) : AppColors.textSecondary,
                    )),
              ]),
            ),
          ),
        ),
      );
}
