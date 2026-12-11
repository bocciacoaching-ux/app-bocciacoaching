import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/play_script.dart';
import '../../../data/models/section_setup.dart';
import '../../athlete/widgets/boccia_shot_animation.dart';
import '../../shared/widgets/court_drawing.dart';

const _red = Color(0xFFD32F2F);
const _blue = Color(0xFF1565C0);

Color playBallColor(String c) => switch (c) {
      'blanca' => BocciaCourt.jackColor,
      'azul' => _blue,
      _ => _red,
    };

enum _Kind { ball, target, hit }

/// Elemento de la jugada que se puede mover en la cancha.
class _Handle {
  final _Kind kind;

  /// Bola inicial: su id. Lanzamiento o golpe: índice del lanzamiento.
  final String? ballId;
  final int throwIndex;
  final int hitIndex;
  const _Handle.ball(this.ballId)
      : kind = _Kind.ball,
        throwIndex = -1,
        hitIndex = -1;
  const _Handle.target(this.throwIndex)
      : kind = _Kind.target,
        ballId = null,
        hitIndex = -1;
  const _Handle.hit(this.throwIndex, this.hitIndex)
      : kind = _Kind.hit,
        ballId = null;

  @override
  bool operator ==(Object other) =>
      other is _Handle &&
      other.kind == kind &&
      other.ballId == ballId &&
      other.throwIndex == throwIndex &&
      other.hitIndex == hitIndex;

  @override
  int get hashCode => Object.hash(kind, ballId, throwIndex, hitIndex);
}

/// Editor de la jugada sobre la cancha: bolas iniciales y lanzamientos (de qué
/// cajón, cómo entran, dónde quedan y qué golpean). Se toca o arrastra en la
/// cancha para ubicar; la lista de pasos permite editar cada lanzamiento.
/// Modifica [script] y avisa con [onChanged].
class PlayEditor extends StatefulWidget {
  final PlayScript script;
  final VoidCallback onChanged;

  /// Color y cajón del atleta (para los lanzamientos nuevos).
  final String ownColor;
  final int ownBox;

  const PlayEditor({
    super.key,
    required this.script,
    required this.onChanged,
    this.ownColor = 'roja',
    this.ownBox = 3,
  });

  @override
  State<PlayEditor> createState() => _PlayEditorState();
}

class _PlayEditorState extends State<PlayEditor> {
  _Handle? _sel;

  /// null | 'ball:blanca' | 'ball:roja' | 'ball:azul' | 'throw'
  String? _placing;
  bool _playing = false;
  final List<String> _undo = [];

  /// Copia para la animación (se renueva solo cuando cambia la jugada).
  PlayScript? _preview;

  PlayScript get sc => widget.script;

  void _snapshot() {
    _undo.add(sc.encode() ?? '{}');
    if (_undo.length > 40) _undo.removeAt(0);
  }

  void _changed() {
    _preview = null;
    widget.onChanged();
    setState(() {});
  }

  void _restore() {
    if (_undo.isEmpty) return;
    final prev = PlayScript.tryParse(_undo.removeLast()) ?? PlayScript();
    sc.balls
      ..clear()
      ..addAll(prev.balls);
    sc.throws
      ..clear()
      ..addAll(prev.throws);
    _sel = null;
    _changed();
  }

  Offset _posOf(_Handle h) => switch (h.kind) {
        _Kind.ball => sc.balls.firstWhere((b) => b.id == h.ballId).at,
        _Kind.target => sc.throws[h.throwIndex].to,
        _Kind.hit => sc.throws[h.throwIndex].hits[h.hitIndex].to,
      };

  void _moveTo(_Handle h, Offset m) {
    final x = PlayScript.clampX(m.dx);
    final y = PlayScript.clampY(m.dy);
    switch (h.kind) {
      case _Kind.ball:
        final b = sc.balls.firstWhere((b) => b.id == h.ballId);
        b
          ..x = x
          ..y = y;
      case _Kind.target:
        sc.throws[h.throwIndex]
          ..toX = x
          ..toY = y;
      case _Kind.hit:
        sc.throws[h.throwIndex].hits[h.hitIndex]
          ..toX = x
          ..toY = y;
    }
  }

  List<_Handle> get _handles => [
        for (final b in sc.balls) _Handle.ball(b.id),
        for (var i = 0; i < sc.throws.length; i++) ...[
          _Handle.target(i),
          for (var j = 0; j < sc.throws[i].hits.length; j++) _Handle.hit(i, j),
        ],
      ];

  _Handle? _near(Offset m) {
    _Handle? best;
    var bestD = 0.4;
    for (final h in _handles.reversed) {
      final d = (_posOf(h) - m).distance;
      if (d < bestD) {
        best = h;
        bestD = d;
      }
    }
    return best;
  }

  void _tap(Offset m) {
    final x = PlayScript.clampX(m.dx);
    final y = PlayScript.clampY(m.dy);
    if (_placing != null) {
      _snapshot();
      if (_placing!.startsWith('ball:')) {
        final color = _placing!.substring(5);
        final id = sc.nextBallId(color);
        sc.balls.add(PlayBall(id: id, color: color, x: x, y: y));
        _sel = _Handle.ball(id);
      } else {
        sc.throws.add(PlayThrow(
            id: 't${sc.throws.length + 1}', color: widget.ownColor, box: widget.ownBox, kind: 'rodando', toX: x, toY: y));
        _sel = _Handle.target(sc.throws.length - 1);
      }
      _placing = null;
      _changed();
      return;
    }
    final hit = _near(m);
    if (hit != null) {
      setState(() => _sel = hit);
      return;
    }
    if (_sel != null) {
      _snapshot();
      _moveTo(_sel!, m);
      _changed();
    }
  }

  _Handle? _dragging;

  void _panStart(Offset m) {
    final h = _near(m);
    if (h == null) return;
    _snapshot();
    _dragging = h;
    setState(() => _sel = h);
  }

  void _panUpdate(Offset m) {
    if (_dragging == null) return;
    _moveTo(_dragging!, m);
    setState(() {});
  }

  void _panEnd() {
    if (_dragging == null) return;
    _dragging = null;
    _changed();
  }

  void _deleteSelected() {
    final s = _sel;
    if (s == null) return;
    _snapshot();
    switch (s.kind) {
      case _Kind.ball:
        sc.balls.removeWhere((b) => b.id == s.ballId);
      case _Kind.target:
        sc.throws.removeAt(s.throwIndex);
      case _Kind.hit:
        sc.throws[s.throwIndex].hits.removeAt(s.hitIndex);
    }
    sc.renumber();
    _sel = null;
    _changed();
  }

  String get _hint {
    if (_placing == 'throw') return 'Toca la cancha donde queda la bola lanzada.';
    if (_placing != null) return 'Toca la cancha para ubicar la bola.';
    final s = _sel;
    if (s == null) return 'Toca una bola o el final de una flecha para elegirla; arrástrala para moverla.';
    return switch (s.kind) {
      _Kind.ball => '${sc.ballLabel(s.ballId!)}: toca la cancha o arrástrala para moverla.',
      _Kind.target => 'Lanzamiento ${s.throwIndex + 1}: toca la cancha para cambiar dónde queda.',
      _Kind.hit =>
        'Lanzamiento ${s.throwIndex + 1}: toca dónde termina ${sc.ballLabel(sc.throws[s.throwIndex].hits[s.hitIndex].ballId).toLowerCase()}.',
    };
  }

  // ── Editar un lanzamiento ─────────────────────────────────────────

  Future<void> _editThrow(int index) async {
    final t = sc.throws[index];
    final before = sc.positionsBefore(index);
    final ids = sc.idsBefore(index);
    var color = t.color;
    var box = t.box;
    var kind = t.kind;
    final hits = {for (final h in t.hits) h.ballId: h.to};
    final note = TextEditingController(text: t.note ?? '');
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(ctx).viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Lanzamiento ${index + 1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const Text('Para cambiar dónde queda, cierra y toca la cancha.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 14),
              const Text('Bola', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 6),
              SegmentedButton<String>(
                segments: [
                  for (final c in const ['roja', 'azul', 'blanca'])
                    ButtonSegment(
                      value: c,
                      icon: CircleAvatar(radius: 7, backgroundColor: playBallColor(c)),
                      label: Text('${c[0].toUpperCase()}${c.substring(1)}'),
                    ),
                ],
                selected: {color},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setSheet(() {
                  color = v.first;
                  // Individual: roja en el 3, azul en el 4.
                  if (color == 'roja' && box == 4) box = 3;
                  if (color == 'azul' && box == 3) box = 4;
                }),
              ),
              const SizedBox(height: 14),
              const Text('Desde el cajón', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 6),
              SegmentedButton<int>(
                segments: [for (var b = 1; b <= 6; b++) ButtonSegment(value: b, label: Text('$b'))],
                selected: {box},
                showSelectedIcon: false,
                onSelectionChanged: (v) => setSheet(() => box = v.first),
              ),
              const SizedBox(height: 14),
              const Text('Cómo entra', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final k in PlayScript.kinds)
                  ChoiceChip(
                    label: Text(PlayScript.kindLabels[k]!),
                    selected: kind == k,
                    onSelected: (_) => setSheet(() => kind = k),
                  ),
              ]),
              const SizedBox(height: 14),
              const Text('Golpea a', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              if (ids.isEmpty)
                const Text('No hay otras bolas en la cancha todavía.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary))
              else
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final id in ids)
                    FilterChip(
                      avatar: CircleAvatar(radius: 7, backgroundColor: playBallColor(sc.colorOf(id) ?? 'blanca')),
                      label: Text(sc.ballLabel(id)),
                      selected: hits.containsKey(id),
                      onSelected: (v) => setSheet(() {
                        if (!v) {
                          hits.remove(id);
                          return;
                        }
                        // Por defecto la golpeada sigue la dirección del lanzamiento 0,8 m.
                        final at = before[id] ?? t.to;
                        final d = at - Offset(2.5, box - 0.5);
                        final dir = d.distance == 0 ? const Offset(1, 0) : d / d.distance;
                        final to = at + dir * 0.8;
                        hits[id] = Offset(PlayScript.clampX(to.dx), PlayScript.clampY(to.dy));
                      }),
                    ),
                ]),
              if (hits.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Después puedes arrastrar en la cancha dónde termina cada bola golpeada.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: note,
                maxLength: 160,
                decoration: InputDecoration(
                  labelText: 'Nota (opcional)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  isDense: true,
                ),
              ),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, 'delete'),
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, minimumSize: const Size.fromHeight(44)),
                    child: const Text('Borrar paso'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, 'ok'),
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary, minimumSize: const Size.fromHeight(44)),
                    child: const Text('Listo'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
    final noteText = note.text.trim();
    note.dispose();
    if (action == null || !mounted) return;
    _snapshot();
    if (action == 'delete') {
      sc.throws.removeAt(index);
      sc.renumber();
      _sel = null;
    } else {
      t
        ..color = color
        ..box = box
        ..kind = kind
        ..note = noteText.isEmpty ? null : noteText;
      t.hits
        ..clear()
        ..addAll([for (final e in hits.entries) PlayHit(ballId: e.key, toX: e.value.dx, toY: e.value.dy)]);
      _sel = _Handle.target(index);
    }
    _changed();
  }

  // ── UI ────────────────────────────────────────────────────────────

  String _fmt(double m) => '${m.toStringAsFixed(1).replaceAll('.', ',')} m';

  String _throwText(int i) {
    final t = sc.throws[i];
    final kind = PlayScript.kindLabels[t.kind]!;
    final hits = t.hits.map((h) => sc.ballLabel(h.ballId).toLowerCase()).join(', ');
    final dist = _fmt(t.toX - 2.5);
    return '$kind → queda a $dist de la línea${hits.isEmpty ? '' : ' · golpea: $hits'}';
  }

  @override
  Widget build(BuildContext context) {
    final selThrow = _sel?.kind == _Kind.target ? _sel!.throwIndex : null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        final w = math.min(box.maxWidth, 760.0);
        final h = w * BocciaCourt.width / BocciaCourt.length;
        final k = w / BocciaCourt.length;
        Offset m(Offset local) => local / k;
        if (_playing) {
          _preview ??= sc.copy();
          return Center(
            child: SizedBox(
              width: w,
              child: BocciaShotAnimation(
                code: null,
                name: '',
                partName: '',
                setup: SectionSetup.empty,
                ownDiagonal: false,
                script: _preview,
              ),
            ),
          );
        }
        return Center(
          child: GestureDetector(
            onTapUp: (d) => _tap(m(d.localPosition)),
            onPanStart: (d) => _panStart(m(d.localPosition)),
            onPanUpdate: (d) => _panUpdate(m(d.localPosition)),
            onPanEnd: (_) => _panEnd(),
            child: CustomPaint(
              size: Size(w, h),
              painter: _PlayEditorPainter(sc, _sel, widget.ownBox, playBallColor(widget.ownColor)),
            ),
          ),
        );
      }),
      const SizedBox(height: 6),
      Text(_playing ? 'Así la verá el atleta.' : _hint,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        PopupMenuButton<String>(
          tooltip: 'Agregar una bola que ya está en la cancha',
          enabled: !_playing && sc.balls.length < PlayScript.maxBalls,
          onSelected: (c) => setState(() {
            _placing = 'ball:$c';
            _sel = null;
          }),
          itemBuilder: (_) => [
            for (final c in const ['blanca', 'roja', 'azul'])
              PopupMenuItem(
                value: c,
                child: Row(children: [
                  CircleAvatar(radius: 8, backgroundColor: playBallColor(c)),
                  const SizedBox(width: 8),
                  Text('${c[0].toUpperCase()}${c.substring(1)}'),
                ]),
              ),
          ],
          child: Chip(
            avatar: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text('Bola'),
            backgroundColor: _placing?.startsWith('ball:') == true ? AppColors.primary.withValues(alpha: 0.15) : null,
          ),
        ),
        ActionChip(
          avatar: const Icon(Icons.call_made_rounded, size: 18),
          label: const Text('Lanzamiento'),
          backgroundColor: _placing == 'throw' ? AppColors.primary.withValues(alpha: 0.15) : null,
          onPressed: _playing || sc.throws.length >= PlayScript.maxThrows
              ? null
              : () => setState(() {
                    _placing = _placing == 'throw' ? null : 'throw';
                    _sel = null;
                  }),
        ),
        ActionChip(
          avatar: Icon(_playing ? Icons.edit_rounded : Icons.play_arrow_rounded, size: 18),
          label: Text(_playing ? 'Editar' : 'Reproducir'),
          onPressed: sc.isEmpty
              ? null
              : () => setState(() {
                    _playing = !_playing;
                    _placing = null;
                  }),
        ),
        ActionChip(
          avatar: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Deshacer'),
          onPressed: _undo.isEmpty || _playing ? null : _restore,
        ),
        if (_sel != null && !_playing)
          ActionChip(
            avatar: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
            label: const Text('Borrar'),
            onPressed: _deleteSelected,
          ),
      ]),
      if (selThrow != null && !_playing) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text('Lanzamiento ${selThrow + 1}:', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
          for (final k in PlayScript.kinds)
            ChoiceChip(
              label: Text(PlayScript.kindLabels[k]!),
              selected: sc.throws[selThrow].kind == k,
              onSelected: (_) {
                _snapshot();
                sc.throws[selThrow].kind = k;
                _changed();
              },
            ),
        ]),
      ],
      const SizedBox(height: 12),
      const Text('Pasos de la jugada', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      if (sc.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Todavía no hay jugada: genera un borrador con la descripción o agrega bolas y lanzamientos.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ),
      if (sc.balls.isNotEmpty)
        _stepTile(
          number: '1',
          title: 'Inicio',
          body: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final b in sc.balls)
              Row(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(
                    radius: 6,
                    backgroundColor: playBallColor(b.color),
                    child: b.color == 'blanca'
                        ? Container(
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.neutral6)))
                        : null),
                const SizedBox(width: 4),
                Text('${sc.ballLabel(b.id)} a ${_fmt(b.x - 2.5)}', style: const TextStyle(fontSize: 12.5)),
              ]),
          ]),
          subtitle: 'Bolas que ya están en la cancha',
        ),
      for (var i = 0; i < sc.throws.length; i++)
        _stepTile(
          number: '${i + (sc.balls.isEmpty ? 1 : 2)}',
          title: 'Lanza ${sc.throws[i].color} · cajón ${sc.throws[i].box}',
          dot: playBallColor(sc.throws[i].color),
          body: Text(_throwText(i), style: const TextStyle(fontSize: 12.5)),
          subtitle: sc.throws[i].note,
          selected: selThrow == i,
          onEdit: _playing ? null : () => _editThrow(i),
          onTap: _playing ? null : () => setState(() => _sel = _Handle.target(i)),
        ),
    ]);
  }

  Widget _stepTile({
    required String number,
    required String title,
    required Widget body,
    String? subtitle,
    Color? dot,
    bool selected = false,
    VoidCallback? onEdit,
    VoidCallback? onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.primary : AppColors.neutral8, width: selected ? 1.6 : 1),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 11,
              backgroundColor: AppColors.primary,
              child: Text(number, style: const TextStyle(color: AppColors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (dot != null) ...[CircleAvatar(radius: 6, backgroundColor: dot), const SizedBox(width: 6)],
                  Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13))),
                ]),
                const SizedBox(height: 2),
                body,
                if ((subtitle ?? '').isNotEmpty)
                  Text(subtitle!, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ]),
            ),
            if (onEdit != null) TextButton(onPressed: onEdit, child: const Text('Editar')),
          ]),
        ),
      );
}

class _PlayEditorPainter extends CustomPainter {
  final PlayScript sc;
  final _Handle? sel;
  final int ownBox;
  final Color ownColor;
  _PlayEditorPainter(this.sc, this.sel, this.ownBox, this.ownColor);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / BocciaCourt.length;
    Offset p(Offset m) => m * k;
    BocciaCourt.clip(canvas, size);
    BocciaCourt.paintBase(canvas, size, box: ownBox, highlight: ownColor, grid: true);
    BocciaCourt.paintAthlete(canvas, k, box: ownBox, shirt: ownColor);

    final r = math.max(0.2 * k, 6.0);
    final line = Paint()
      ..color = const Color(0xFF1F2A33).withValues(alpha: 0.55)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    void arrowHead(Offset from, Offset to) {
      final d = to - from;
      if (d.distance < 1) return;
      final u = d / d.distance;
      final n = Offset(-u.dy, u.dx);
      final tip = to - u * r;
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo((tip - u * 9 + n * 5).dx, (tip - u * 9 + n * 5).dy)
        ..lineTo((tip - u * 9 - n * 5).dx, (tip - u * 9 - n * 5).dy)
        ..close();
      canvas.drawPath(path, Paint()..color = const Color(0xFF1F2A33).withValues(alpha: 0.7));
    }

    void dashed(Path path, Paint paint) {
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 11) {
          canvas.drawPath(metric.extractPath(d, math.min(d + 6, metric.length)), paint);
        }
      }
    }

    void badge(Offset at, String text) {
      canvas.drawCircle(at, 9, Paint()..color = AppColors.primary);
      final tp = TextPainter(
        text: TextSpan(text: text, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }

    // Trayectorias de los lanzamientos y de las bolas golpeadas.
    for (var i = 0; i < sc.throws.length; i++) {
      final t = sc.throws[i];
      final from = p(t.from);
      final to = p(t.to);
      final path = Path()..moveTo(from.dx, from.dy);
      Offset labelAt;
      Offset lastFrom = from;
      switch (t.kind) {
        case 'aerea':
          final mid = (from + to) / 2 - Offset(0, 1.1 * k);
          path.quadraticBezierTo(mid.dx, mid.dy, to.dx, to.dy);
          labelAt = (from + to) / 2 - Offset(0, 0.65 * k);
          lastFrom = mid;
          dashed(path, line);
        case 'banda':
          final wall = p(Offset((t.from.dx + t.toX) / 2 + 0.4, t.toY < 3 ? 0.15 : 5.85));
          path
            ..lineTo(wall.dx, wall.dy)
            ..lineTo(to.dx, to.dy);
          labelAt = wall + Offset(0, t.toY < 3 ? 12 : -12);
          lastFrom = wall;
          canvas.drawPath(path, line);
        default:
          path.lineTo(to.dx, to.dy);
          labelAt = (from + to) / 2 - Offset(0, 11);
          canvas.drawPath(path, line);
      }
      arrowHead(lastFrom, to);
      badge(labelAt, '${i + 1}');

      final before = sc.positionsBefore(i);
      for (final h in t.hits) {
        final at = before[h.ballId];
        if (at == null) continue;
        final hp = Path()
          ..moveTo(p(at).dx, p(at).dy)
          ..lineTo(p(h.to).dx, p(h.to).dy);
        dashed(hp, Paint()
          ..color = const Color(0xFF6D7580)
          ..strokeWidth = 1.6
          ..style = PaintingStyle.stroke);
        arrowHead(p(at), p(h.to));
        final c = playBallColor(sc.colorOf(h.ballId) ?? 'blanca');
        canvas.drawCircle(p(h.to), r, Paint()..color = c.withValues(alpha: 0.35));
        canvas.drawCircle(p(h.to), r, Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
      }
    }

    // Bolas iniciales y bolas lanzadas (donde quedan).
    for (final b in sc.balls) {
      BocciaCourt.paintBall(canvas, p(b.at), r, playBallColor(b.color));
    }
    for (final t in sc.throws) {
      BocciaCourt.paintBall(canvas, p(t.to), r, playBallColor(t.color));
    }

    // Selección.
    final s = sel;
    if (s != null) {
      Offset? at;
      switch (s.kind) {
        case _Kind.ball:
          for (final b in sc.balls) {
            if (b.id == s.ballId) at = b.at;
          }
        case _Kind.target:
          if (s.throwIndex < sc.throws.length) at = sc.throws[s.throwIndex].to;
        case _Kind.hit:
          if (s.throwIndex < sc.throws.length && s.hitIndex < sc.throws[s.throwIndex].hits.length) {
            at = sc.throws[s.throwIndex].hits[s.hitIndex].to;
          }
      }
      if (at != null) {
        canvas.drawCircle(p(at), r + 5, Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
      }
    }
    BocciaCourt.paintBorder(canvas, size);
  }

  @override
  bool shouldRepaint(covariant _PlayEditorPainter old) => true;
}
