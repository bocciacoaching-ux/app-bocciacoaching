import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/athlete_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/athlete_training.dart';
import '../../coach/widgets/section_setup_widgets.dart';

/// Modo entrenamiento estilo Duolingo: cada ejercicio de la sesión es una
/// tarjeta. Deslizar a la derecha = lo hice; a la izquierda = no lo hice.
/// Arriba, el avance y el cronómetro (desde que el atleta inició la sesión);
/// al terminar, resumen con XP ganada y la racha.
class TrainingPlayerScreen extends StatefulWidget {
  final String sessionId;
  const TrainingPlayerScreen({super.key, required this.sessionId});

  @override
  State<TrainingPlayerScreen> createState() => _TrainingPlayerScreenState();
}

enum _Phase { loading, intro, playing, finishing, result, error }

class _TrainingPlayerScreenState extends State<TrainingPlayerScreen> with TickerProviderStateMixin {
  final _service = AthleteTrainingService.instance;

  _Phase _phase = _Phase.loading;
  TrainingPlayer? _player;
  TrainingFinishResult? _result;
  String? _error;

  // Cronómetro: segundos que trae el servidor + los que corren en el dispositivo.
  int _baseElapsed = 0;
  final Stopwatch _watch = Stopwatch();
  Timer? _ticker;

  // Tarjeta actual y arrastre.
  Offset _drag = Offset.zero;
  late final AnimationController _fly;
  Animation<Offset>? _flyAnim;
  bool _busy = false;

  // Racha dentro de la sesión ("combo") y deshacer.
  int _combo = 0;
  String? _toast;
  Timer? _toastTimer;
  final List<TrainingSection> _history = [];

  static const _done = Color(0xFF22C55E);
  static const _skip = Color(0xFFEF4444);
  static const _flame = Color(0xFFFF8A00);

  @override
  void initState() {
    super.initState();
    _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
      ..addListener(() {
        final a = _flyAnim;
        if (a != null) setState(() => _drag = a.value);
      });
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _toastTimer?.cancel();
    _fly.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════
  // DATOS
  // ══════════════════════════════════════════════════════════════════

  Future<void> _load() async {
    setState(() => _phase = _Phase.loading);
    final r = await _service.session(widget.sessionId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _error = r.error;
        _phase = _Phase.error;
      });
      return;
    }
    _apply(r.data!);
  }

  void _apply(TrainingPlayer p) {
    _player = p;
    _baseElapsed = p.elapsedSeconds;
    _watch
      ..reset()
      ..stop();
    _ticker?.cancel();
    if (p.inProgress) {
      _watch.start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    setState(() {
      _phase = p.isDone
          ? _Phase.result
          : p.inProgress
              ? (_pending.isEmpty ? _Phase.finishing : _Phase.playing)
              : _Phase.intro;
      _drag = Offset.zero;
    });
    if (p.inProgress && _pending.isEmpty) _finish();
  }

  int get _elapsed => _baseElapsed + _watch.elapsed.inSeconds;

  List<TrainingSection> get _sections => _player?.sections ?? const [];
  List<TrainingSection> get _pending => _sections.where((s) => s.isPending).toList();
  TrainingSection? get _current => _pending.isEmpty ? null : _pending.first;
  int get _answered => _sections.length - _pending.length;

  Future<void> _start() async {
    setState(() => _busy = true);
    final r = await _service.start(widget.sessionId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      _snack(r.error!);
      return;
    }
    HapticFeedback.mediumImpact();
    _apply(r.data!);
  }

  // ══════════════════════════════════════════════════════════════════
  // DESLIZAR
  // ══════════════════════════════════════════════════════════════════

  void _onPanUpdate(DragUpdateDetails d) {
    if (_busy || _fly.isAnimating) return;
    setState(() => _drag += d.delta);
  }

  void _onPanEnd(DragEndDetails d, double width) {
    if (_busy || _fly.isAnimating) return;
    final vx = d.velocity.pixelsPerSecond.dx;
    if (_drag.dx > width * 0.28 || vx > 900) {
      _swipe(true, width);
    } else if (_drag.dx < -width * 0.28 || vx < -900) {
      _swipe(false, width);
    } else {
      _animateTo(Offset.zero);
    }
  }

  void _animateTo(Offset target, {VoidCallback? then}) {
    _flyAnim = Tween(begin: _drag, end: target).animate(CurvedAnimation(parent: _fly, curve: Curves.easeOut));
    _fly
      ..reset()
      ..forward().whenComplete(() => then?.call());
  }

  void _swipe(bool done, double width) {
    final section = _current;
    if (section == null || _busy) return;
    _busy = true;
    HapticFeedback.lightImpact();
    _animateTo(Offset((done ? 1 : -1) * width * 1.4, _drag.dy + 40), then: () => _commit(section, done));
  }

  Future<void> _commit(TrainingSection section, bool done) async {
    setState(() {
      section.status = done ? 'terminada' : 'no_realizada';
      _history.add(section);
      _drag = Offset.zero;
      _combo = done ? _combo + 1 : 0;
      _busy = false;
    });
    if (done && (_combo == 3 || _combo == 5 || _combo % 10 == 0)) {
      _showToast(_combo >= 10 ? '¡Imparable! x$_combo 🔥' : '¡Combo x$_combo! 🔥');
    }

    final r = await _service.setSection(section.id, done);
    if (!mounted) return;
    if (!r.ok) {
      // No se guardó: se devuelve la tarjeta para intentarlo de nuevo.
      setState(() {
        section.status = 'pendiente';
        _history.remove(section);
        _combo = 0;
      });
      _snack(r.error!);
      return;
    }
    if (_pending.isEmpty) _finish();
  }

  Future<void> _undo() async {
    if (_history.isEmpty || _busy) return;
    final last = _history.removeLast();
    final previous = last.status;
    setState(() {
      last.status = 'pendiente';
      _combo = 0;
    });
    final r = await _service.setSection(last.id, null);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        last.status = previous;
        _history.add(last);
      });
      _snack(r.error!);
    }
  }

  void _showToast(String text) {
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  // ══════════════════════════════════════════════════════════════════
  // TERMINAR
  // ══════════════════════════════════════════════════════════════════

  Future<void> _finish({bool early = false}) async {
    if (early) {
      final ok = await _confirm(
        'Terminar la sesión',
        'Te faltan ${_pending.length} ejercicios. Se guardarán como no realizados. ¿Terminar ahora?',
        'Terminar',
      );
      if (!ok) return;
    }
    setState(() => _phase = _Phase.finishing);
    final r = await _service.finish(widget.sessionId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _phase = _pending.isEmpty ? _Phase.finishing : _Phase.playing);
      _snack(r.error!);
      return;
    }
    _ticker?.cancel();
    _watch.stop();
    HapticFeedback.heavyImpact();
    setState(() {
      _result = r.data;
      _phase = _Phase.result;
    });
  }

  Future<bool> _confirm(String title, String message, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Seguir entrenando')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final playing = _phase == _Phase.playing;
    return PopScope(
      canPop: !playing,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await _confirm(
          '¿Salir del entrenamiento?',
          'Tu sesión queda en curso y el cronómetro sigue corriendo. Puedes retomarla desde "Entrenar".',
          'Salir',
        );
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: switch (_phase) {
                _Phase.loading || _Phase.finishing => _loadingView(),
                _Phase.error => _errorView(),
                _Phase.intro => _introView(),
                _Phase.playing => _playView(),
                _Phase.result => _resultView(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _loadingView() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const CircularProgressIndicator(color: AppColors.primary),
        const SizedBox(height: 14),
        Text(_phase == _Phase.finishing ? 'Guardando tu sesión…' : 'Preparando tu entrenamiento…',
            style: const TextStyle(color: AppColors.textSecondary)),
      ]);

  Widget _errorView() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.cloud_off_rounded, size: 40, color: AppColors.primary),
          const SizedBox(height: 10),
          Text(_error ?? 'No se pudo cargar la sesión.', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: _load, child: const Text('Reintentar')),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver')),
        ]),
      );

  // ── Antes de empezar ──────────────────────────────────────────────

  Widget _introView() {
    final p = _player!;
    final parts = <String, int>{};
    for (final s in p.sections) {
      parts[s.partName] = (parts[s.partName] ?? 0) + 1;
    }
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              icon: const Icon(Icons.close_rounded, color: AppColors.neutral4),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const Spacer(),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.7, end: 1),
            duration: const Duration(milliseconds: 800),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 120,
              height: 120,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.primary10, shape: BoxShape.circle),
              child: const Icon(Icons.sports_handball_rounded, size: 64, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 20),
          Text('Sesión del ${p.dayOfWeek}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('${p.macrocycleName} · Semana ${p.microcycleNumber}',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _introPill(Icons.checklist_rounded, '${p.sections.length} ejercicios'),
              _introPill(Icons.sports_baseball_outlined, '${p.totalThrows} lanzamientos'),
              if (p.plannedDuration > 0) _introPill(Icons.timer_outlined, '~${p.plannedDuration} min'),
            ],
          ),
          const SizedBox(height: 16),
          for (final e in parts.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(width: 10, height: 10,
                    decoration: BoxDecoration(color: _partColor(e.key), shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text('${e.key} · ${e.value} ejercicios', style: const TextStyle(fontSize: 13)),
              ]),
            ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(14)),
            child: const Row(children: [
              Icon(Icons.swipe_rounded, color: AppColors.primary),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Desliza a la derecha cuando completes un ejercicio y a la izquierda si no lo hiciste. '
                  'El cronómetro empieza al tocar "Comenzar".',
                  style: TextStyle(fontSize: 12.5, color: AppColors.primary),
                ),
              ),
            ]),
          ),
          const Spacer(),
          SizedBox(
            height: 58,
            child: FilledButton(
              onPressed: _busy ? null : (p.sections.isEmpty ? null : _start),
              style: FilledButton.styleFrom(
                backgroundColor: _done,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 0.5),
              ),
              child: _busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : Text(p.sections.isEmpty ? 'Sesión sin ejercicios' : '¡COMENZAR!'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _introPill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.neutral8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );

  // ── Jugando ───────────────────────────────────────────────────────

  Widget _playView() {
    final total = _sections.length;
    final progress = total == 0 ? 0.0 : _answered / total;
    final current = _current;
    final next = _pending.length > 1 ? _pending[1] : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      child: Column(
        children: [
          // Barra superior: salir, avance y cronómetro.
          Row(children: [
            IconButton(
              icon: const Icon(Icons.close_rounded, color: AppColors.neutral4),
              onPressed: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: progress),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 14,
                    backgroundColor: AppColors.neutral8,
                    valueColor: const AlwaysStoppedAnimation(_done),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.neutral8)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.timer_outlined, size: 16, color: AppColors.primary),
                const SizedBox(width: 4),
                Text(formatElapsed(_elapsed),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
              ]),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.neutral4),
              onSelected: (v) {
                if (v == 'finish') _finish(early: true);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'finish', child: Text('Terminar la sesión ahora')),
              ],
            ),
          ]),
          const SizedBox(height: 6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('Ejercicio ${math.min(_answered + 1, total)} de $total',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            if (_combo >= 2)
              Row(children: [
                const Icon(Icons.local_fire_department_rounded, size: 18, color: _flame),
                Text(' x$_combo', style: const TextStyle(fontWeight: FontWeight.w900, color: _flame)),
              ]),
          ]),
          const SizedBox(height: 10),

          // Tarjetas.
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final width = c.maxWidth;
              return Stack(
                alignment: Alignment.center,
                children: [
                  if (next != null)
                    Transform.scale(
                      scale: 0.94 + 0.06 * math.min(1, _drag.dx.abs() / (width * 0.3)),
                      child: Opacity(opacity: 0.7, child: _card(next, total, preview: true)),
                    ),
                  if (current != null)
                    GestureDetector(
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: (d) => _onPanEnd(d, width),
                      child: Transform.translate(
                        offset: _drag,
                        child: Transform.rotate(
                          angle: (_drag.dx / width) * 0.35,
                          child: _card(current, total),
                        ),
                      ),
                    ),
                  if (_toast != null)
                    Positioned(
                      top: 10,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_toast),
                        tween: Tween(begin: 0.5, end: 1),
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.elasticOut,
                        builder: (_, v, child) => Transform.scale(scale: v, child: child),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(color: _flame, borderRadius: BorderRadius.circular(30),
                              boxShadow: [BoxShadow(color: _flame.withValues(alpha: 0.4), blurRadius: 14)]),
                          child: Text(_toast!,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
          const SizedBox(height: 14),

          // Botones (alternativa al deslizamiento).
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _roundButton(
                icon: Icons.undo_rounded,
                color: AppColors.neutral4,
                size: 48,
                tooltip: 'Deshacer',
                onTap: _history.isEmpty ? null : _undo,
              ),
              const SizedBox(width: 22),
              _roundButton(
                icon: Icons.close_rounded,
                color: _skip,
                size: 70,
                tooltip: 'No la hice',
                onTap: current == null ? null : () => _swipe(false, MediaQuery.of(context).size.width),
              ),
              const SizedBox(width: 22),
              _roundButton(
                icon: Icons.check_rounded,
                color: _done,
                size: 70,
                tooltip: 'La hice',
                onTap: current == null ? null : () => _swipe(true, MediaQuery.of(context).size.width),
              ),
              const SizedBox(width: 22),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 6),
          const Text('← No la hice       ·       La hice →',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _card(TrainingSection s, int total, {bool preview = false}) {
    final (code, name) = s.codeAndName;
    final color = _partColor(s.partName);
    final right = preview ? 0.0 : (_drag.dx / 120).clamp(0.0, 1.0);
    final left = preview ? 0.0 : (-_drag.dx / 120).clamp(0.0, 1.0);

    return AspectRatio(
      aspectRatio: 0.78,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: right > 0
                ? _done.withValues(alpha: right)
                : left > 0
                    ? _skip.withValues(alpha: left)
                    : AppColors.neutral8,
            width: 3,
          ),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                      child: Text(s.partName,
                          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13)),
                    ),
                    const Spacer(),
                    Icon(s.ownDiagonal ? Icons.person_outline_rounded : Icons.people_outline_rounded,
                        size: 18, color: AppColors.neutral5),
                    const SizedBox(width: 4),
                    Text(s.ownDiagonal ? 'Diagonal propia' : 'Oponente a 3 m',
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  ]),
                  const Spacer(),
                  if (code != null)
                    Container(
                      width: 84,
                      height: 84,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: Text(code,
                          style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: code.length > 3 ? 20 : 28)),
                    )
                  else
                    Icon(Icons.sports_handball_rounded, size: 72, color: color),
                  const SizedBox(height: 18),
                  Text(name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.15)),
                  const SizedBox(height: 20),
                  Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${s.throws}',
                        style: TextStyle(fontSize: 54, fontWeight: FontWeight.w900, color: color, height: 1)),
                    const SizedBox(width: 6),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text('lanzamientos', style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
                    ),
                  ]),
                  // Montaje: modalidad, cajón, color, distancia y manos (p. ej. Der 60 % · Izq 40 %).
                  if (!s.setup.isEmpty) ...[
                    const SizedBox(height: 14),
                    Center(child: SectionSetupChips(setup: s.setup, throws: s.throws, dense: false)),
                  ],
                  const Spacer(),
                  if ((s.observation ?? '').isNotEmpty &&
                      s.observation != 'Diagonal propia' &&
                      s.observation != 'Con oponente a 3 m')
                    Text(s.observation!, textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
            ),
            // Sellos "HECHO" / "NO".
            if (right > 0)
              Positioned(top: 28, left: 22, child: _stamp('¡HECHO!', _done, -0.25, right)),
            if (left > 0)
              Positioned(top: 28, right: 22, child: _stamp('NO LA HICE', _skip, 0.25, left)),
          ],
        ),
      ),
    );
  }

  Widget _stamp(String text, Color color, double angle, double opacity) => Opacity(
        opacity: opacity,
        child: Transform.rotate(
          angle: angle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 3),
              borderRadius: BorderRadius.circular(10),
              color: AppColors.surface,
            ),
            child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 20)),
          ),
        ),
      );

  Widget _roundButton({
    required IconData icon,
    required Color color,
    required double size,
    required String tooltip,
    VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: enabled ? AppColors.surface : AppColors.neutral9,
        shape: CircleBorder(side: BorderSide(color: enabled ? color.withValues(alpha: 0.35) : AppColors.neutral8, width: 2)),
        elevation: enabled ? 3 : 0,
        shadowColor: color.withValues(alpha: 0.3),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.48, color: enabled ? color : AppColors.neutral6),
          ),
        ),
      ),
    );
  }

  // ── Resultado ─────────────────────────────────────────────────────

  Widget _resultView() {
    final r = _result;
    final p = _player;
    final done = r?.sectionsDone ?? _sections.where((s) => s.isDone).length;
    final total = r == null ? _sections.length : r.sectionsDone + r.sectionsSkipped;
    final seconds = r?.durationSeconds ?? p?.elapsedSeconds ?? 0;
    final throwsDone = r?.throwsDone ?? _sections.where((s) => s.isDone).fold<int>(0, (a, s) => a + s.throws);
    final streak = r?.streak.currentStreak;
    final ratio = total == 0 ? 0.0 : done / total;
    final title = ratio >= 0.9
        ? '¡Sesión perfecta!'
        : ratio >= 0.6
            ? '¡Buen trabajo!'
            : 'Sesión terminada';

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Stack(alignment: Alignment.center, children: [
              Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(color: _flame.withValues(alpha: 0.12), shape: BoxShape.circle),
              ),
              Icon(ratio >= 0.6 ? Icons.emoji_events_rounded : Icons.check_circle_rounded,
                  size: 92, color: ratio >= 0.6 ? AppColors.accent2 : _done),
            ]),
          ),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('$done de $total ejercicios completados',
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 15)),
          const SizedBox(height: 24),
          Row(children: [
            _resultTile(Icons.timer_outlined, formatElapsed(seconds), 'tiempo', AppColors.primary),
            const SizedBox(width: 10),
            _resultTile(Icons.sports_baseball_outlined, '$throwsDone', 'lanzamientos', AppColors.accent6),
            const SizedBox(width: 10),
            _resultTile(Icons.bolt_rounded, r == null ? '—' : '+${r.xpEarned}', 'XP', AppColors.accent2),
          ]),
          if (streak != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFB347), _flame]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(children: [
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: math.max(0, streak - 1), end: streak),
                  duration: const Duration(milliseconds: 900),
                  builder: (_, v, __) => Text('$v',
                      style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    streak == 1
                        ? '¡Empezaste tu racha! Vuelve en tu próxima sesión.'
                        : '¡Racha de $streak sesiones! No la rompas en la próxima.',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
            ),
          ],
          const Spacer(),
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              child: const Text('CONTINUAR'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultTile(IconData icon, String value, String label, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.35), width: 2),
          ),
          child: Column(children: [
            Icon(icon, color: color),
            const SizedBox(height: 6),
            FittedBox(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20))),
            Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ]),
        ),
      );

  static Color _partColor(String part) {
    final p = part.toLowerCase();
    if (p.contains('propul')) return AppColors.primary;
    if (p.contains('saremas')) return AppColors.accent6;
    if (p.contains('2x1')) return AppColors.accent5;
    if (p.contains('escen')) return AppColors.accent2;
    return AppColors.primary;
  }
}
