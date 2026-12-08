import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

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

/// Colores reales de juego.
const _red = Color(0xFFC0392B);
const _blue = Color(0xFF2E6DA4);

Color ballColor(BocciaBall b) => b.isRed ? _red : _blue;

/// Calibración de boccias del atleta BC3: registra cada bola (color y apodo),
/// sus mediciones (a qué altura de la rampa se suelta y hasta dónde llega) y
/// descarga el PDF con las alturas estimadas para 1,5 a 10 m, una hoja por color.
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

  @override
  void initState() {
    super.initState();
    _load();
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
    final all = _ofColor(red);
    final selected = all.where((b) => b.selected).toList();
    if (selected.isNotEmpty) return selected;
    return all.where((b) => b.calibrated).take(6).toList();
  }

  // ── Acciones ───────────────────────────────────────────────────────

  Future<void> _editBall({BocciaBall? ball, bool red = true}) async {
    final name = TextEditingController(text: ball?.name ?? '');
    final notes = TextEditingController(text: ball?.notes ?? '');
    var color = ball?.isRed ?? red;
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        Future<void> save() async {
          if (name.text.trim().isEmpty || saving) return;
          set(() => saving = true);
          final r = await _service.save(
            ballId: ball?.id,
            color: color ? 'roja' : 'azul',
            name: name.text.trim(),
            notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
          );
          if (!ctx.mounted) return;
          if (!r.ok) {
            set(() => saving = false);
            _snack(r.error!, error: true);
            return;
          }
          _apply(r.data!);
          Navigator.of(ctx).pop();
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text(ball == null ? 'Nueva bola' : 'Editar bola'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, icon: Icon(Icons.circle, color: _red, size: 16), label: Text('Roja')),
                ButtonSegment(value: false, icon: Icon(Icons.circle, color: _blue, size: 16), label: Text('Azul')),
              ],
              selected: {color},
              showSelectedIcon: false,
              onSelectionChanged: (v) => set(() => color = v.first),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: name,
              maxLength: 60,
              autofocus: ball == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nombre o apodo',
                hintText: 'La dura, R1, La lenta…',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: notes,
              maxLength: 200,
              decoration: InputDecoration(
                labelText: 'Notas (opcional)',
                hintText: 'Dureza, textura, cuándo usarla…',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ]),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving ? null : save,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Guardar'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _deleteBall(BocciaBall ball) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('¿Eliminar "${ball.name}"?'),
        content: const Text('Se pierden también sus mediciones de calibración.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Eliminar'),
          ),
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
  }

  Future<void> _addPoint(BocciaBall ball) async {
    final height = TextEditingController();
    final distance = TextEditingController();
    var saving = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        Future<void> save() async {
          final h = double.tryParse(height.text.replaceAll(',', '.'));
          final d = double.tryParse(distance.text.replaceAll(',', '.'));
          if (h == null || d == null || saving) return;
          set(() => saving = true);
          final r = await _service.addPoint(ball.id, heightCm: h, distanceCm: d);
          if (!ctx.mounted) return;
          if (!r.ok) {
            set(() => saving = false);
            _snack(r.error!, error: true);
            return;
          }
          HapticFeedback.lightImpact();
          _apply(r.data!);
          Navigator.of(ctx).pop();
        }

        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Medición de "${ball.name}"'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text(
              'Suelta la bola en caída libre (sin empujarla), mide a qué altura de la rampa la pusiste y hasta dónde llegó.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: height,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Altura en la rampa (cm)',
                hintText: 'Ej.: 45',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: distance,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Distancia que recorrió (cm)',
                hintText: 'Ej.: 450',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onSubmitted: (_) => save(),
            ),
          ]),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
            FilledButton(
              onPressed: saving ? null : save,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Guardar'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _export() async {
    if (_exporting) return;
    final red = _forExport(true);
    final blue = _forExport(false);
    if (red.isEmpty && blue.isEmpty) {
      _snack('Calibra al menos una bola (agrega mediciones) para generar el documento.', error: true);
      return;
    }
    setState(() => _exporting = true);
    try {
      final name = widget.athleteName?.trim().isNotEmpty == true
          ? widget.athleteName!.trim()
          : (context.read<SessionProvider>().session?.fullName.trim() ?? 'Atleta');
      final bytes = await StatsPdfBuilder().buildBallCalibration(athleteName: name, red: red, blue: blue);
      final file = 'Calibracion boccias ${name.split(' ').first}.pdf';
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
        backgroundColor: AppColors.white,
        elevation: 0,
        // Opción del menú: sin salto de "atrás". Si se llegó empujando la
        // pantalla (perfil o modo entrenador), sí se puede volver.
        leading: _readOnly || Navigator.of(context).canPop() && !AppScaffold.usesPersistentDrawer(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back, color: AppColors.neutral3),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : (AppScaffold.usesPersistentDrawer(context)
                ? null
                : IconButton(
                    icon: const Icon(Icons.menu, color: AppColors.neutral3),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  )),
        title: Text(
            _readOnly
                ? 'Boccias · ${(widget.athleteName ?? 'Atleta').split(' ').first}'
                : 'Calibrar boccias',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleLarge.copyWith(fontSize: 18)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Descargar PDF (una hoja por color)',
            onPressed: _exporting ? null : _export,
            icon: _exporting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                : const Icon(Icons.picture_as_pdf_outlined, color: AppColors.primary),
          ),
          const ProfileMenuButton(),
          const SizedBox(width: 8),
        ],
      ),
      body: balls == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: AppColors.primary)
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.neutral5),
                        const SizedBox(height: 10),
                        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
                        const SizedBox(height: 10),
                        OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
                      ]),
                    ),
            )
          : RefreshIndicator(
              color: AppColors.primary,
              onRefresh: _load,
              // Tablet y escritorio: las bolas rojas y las azules lado a lado.
              child: LayoutBuilder(builder: (context, c) {
                final wide = c.maxWidth >= 820;
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(wide ? 20 : 16, 14, wide ? 20 : 16, 32),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        const Icon(Icons.sports_baseball_rounded, color: AppColors.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _readOnly
                                ? 'Calibración registrada por el atleta: cada medición es a qué altura de la rampa '
                                    'soltó la bola (cm) y hasta dónde llegó en la cancha (cm).'
                                : 'Registra cada bola y mide varias veces: a qué altura de la rampa la sueltas (cm) y '
                                    'hasta dónde llega (cm). Con 3 o más mediciones por bola, el PDF estima dónde '
                                    'ponerla para cada distancia (150 a 1000 cm).',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    if (wide)
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: _colorSection(true)),
                        const SizedBox(width: 20),
                        Expanded(child: _colorSection(false)),
                      ])
                    else ...[
                      _colorSection(true),
                      const SizedBox(height: 20),
                      _colorSection(false),
                    ],
                  ],
                );
              }),
            ),
    );
  }

  Widget _colorSection(bool red) {
    final balls = _ofColor(red);
    final selected = balls.where((b) => b.selected).length;
    final color = red ? _red : _blue;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(red ? 'Bolas rojas' : 'Bolas azules', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(width: 8),
        Text('$selected de 6 para jugar', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.neutral8),
          ),
          child: Text(
              _readOnly
                  ? 'El atleta aún no registra bolas ${red ? 'rojas' : 'azules'}.'
                  : 'Aún no registras bolas ${red ? 'rojas' : 'azules'}.',
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        )
      else
        for (final b in balls) _ballCard(b),
    ]);
  }

  Widget _ballCard(BocciaBall b) {
    final color = ballColor(b);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: b.selected ? color.withValues(alpha: 0.55) : AppColors.neutral8, width: b.selected ? 1.5 : 1),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          leading: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 4, offset: const Offset(0, 2)),
            ]),
          ),
          title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
          subtitle: Text(
            [
              '${b.points.length} ${b.points.length == 1 ? 'medición' : 'mediciones'}',
              if (b.minDistanceCm != null) 'calibrada de ${fmtCm(b.minDistanceCm!)} a ${fmtCm(b.maxDistanceCm!)}',
              if (b.r2 != null) 'ajuste ${(b.r2! * 100).round()} %',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (_readOnly)
              (b.selected
                  ? const Tooltip(
                      message: 'Elegida para jugar',
                      child: Icon(Icons.star_rounded, color: AppColors.warning))
                  : const SizedBox.shrink())
            else
              IconButton(
                tooltip: b.selected ? 'Quitar del juego' : 'Elegir para jugar (máx. 6)',
                onPressed: () => _toggleSelected(b),
                icon: Icon(b.selected ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: b.selected ? AppColors.warning : AppColors.neutral6),
              ),
            const Icon(Icons.expand_more_rounded, color: AppColors.neutral5),
          ]),
          children: [
            if ((b.notes ?? '').isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(b.notes!, style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic)),
                ),
              ),
            if (b.points.isEmpty)
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Sin mediciones todavía.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
              )
            else ...[
              for (final p in b.points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(children: [
                    const Icon(Icons.straighten_rounded, size: 15, color: AppColors.neutral5),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('Soltada a ${fmtCm(p.heightCm)} → llegó a ${fmtCm(p.distanceCm)}',
                          style: const TextStyle(fontSize: 12.5)),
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
                        icon: const Icon(Icons.close_rounded, color: AppColors.neutral5),
                      ),
                  ]),
                ),
              if (b.calibrated) ...[
                const SizedBox(height: 6),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Dónde ponerla (estimado):', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final e in b.estimates.where((e) => e.distanceCm % 100 == 0 || e.distanceCm == 150))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: e.extrapolated ? AppColors.neutral9 : color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text('${fmtCm(e.distanceCm)} → ${fmtCm(e.heightCm)}${e.extrapolated ? ' *' : ''}',
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ),
                ]),
                const SizedBox(height: 4),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('* Fuera del rango medido: verifícala en pista.',
                      style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
                ),
              ],
            ],
            if (!_readOnly) ...[
              const SizedBox(height: 8),
              Row(children: [
                OutlinedButton.icon(
                  onPressed: () => _addPoint(b),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Medición'),
                ),
                const SizedBox(width: 8),
                TextButton(onPressed: () => _editBall(ball: b), child: const Text('Editar')),
                const Spacer(),
                IconButton(
                  tooltip: 'Eliminar bola',
                  onPressed: () => _deleteBall(b),
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
