import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/services/athlete_training_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/athlete_training.dart';
import '../../../data/models/section_setup.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../coach/widgets/section_setup_widgets.dart';
import '../widgets/boccia_shot_animation.dart';
import 'quiz_take_screen.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../data/models/play_script.dart';
import '../../../shared/widgets/app_modal.dart';
/// Modo entrenamiento estilo Duolingo: cada ejercicio de la sesión es una
/// tarjeta. Deslizar a la derecha = lo hice; a la izquierda = no lo hice.
/// Arriba, el avance y el cronómetro (desde que el atleta inició la sesión);
/// al terminar, resumen con XP ganada y la racha.
class TrainingPlayerScreen extends StatefulWidget {
  final String sessionId;

  /// El entrenador registra la sesión por el atleta (que no tiene dispositivo).
  final bool coachMode;
  final String? athleteName;

  const TrainingPlayerScreen({super.key, required this.sessionId, this.coachMode = false, this.athleteName});

  @override
  State<TrainingPlayerScreen> createState() => _TrainingPlayerScreenState();
}

enum _Phase { loading, intro, playing, wrapup, finishing, result, error }

class _TrainingPlayerScreenState extends State<TrainingPlayerScreen> with TickerProviderStateMixin {
  late final _service = widget.coachMode ? AthleteTrainingService.coach : AthleteTrainingService.instance;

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

  // Ritmo: desde cuándo corre la tanda actual (última tanda registrada o inicio).
  DateTime _lastMark = DateTime.now();

  // Fatiga percibida al llegar (RPE de fatiga 0-10), antes de iniciar.
  int? _fatigue;

  // Cierre: fotos y retroalimentación del atleta.
  int? _rpe;
  int? _satisfaction;

  // Ejecución adaptativa: bienestar pre/post, auxiliar (BC3) y orden de los bloques.
  int? _wellbeing;
  int? _endFatigue;
  int? _endWellbeing;
  bool _withAssistant = false;
  int? _assistantFatigue;
  int? _assistantWellbeing;
  int? _assistantEndFatigue;
  int? _assistantEndWellbeing;

  /// Orden de los bloques elegido en la pantalla de inicio (ids).
  List<String> _order = [];

  /// Avisa a la hoja de orden (abierta durante la sesión) que el orden cambió.
  final _orderTick = ValueNotifier<int>(0);
  final _comment = TextEditingController();
  bool _uploading = false;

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
    // Durante la sesión el celular no apaga ni bloquea la pantalla.
    _keepScreenOn(true);
  }

  @override
  void dispose() {
    _keepScreenOn(false);
    _ticker?.cancel();
    _toastTimer?.cancel();
    _fly.dispose();
    _comment.dispose();
    _orderTick.dispose();
    super.dispose();
  }

  /// Mantiene la pantalla encendida (en web usa la API Screen Wake Lock). Si el
  /// dispositivo no lo permite, la sesión sigue igual.
  static void _keepScreenOn(bool on) {
    WakelockPlus.toggle(enable: on).catchError((_) {});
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
    _order = [for (final b in p.blocks) if (!_isQuizBlock(p, b.id)) b.id];
    _orderTick.value++;
    if (p.askAssistant && p.isScheduled) _withAssistant = true;
    _baseElapsed = p.elapsedSeconds;
    _lastMark = DateTime.now().subtract(Duration(seconds: p.sinceLastMarkSeconds));
    _watch
      ..reset()
      ..stop();
    _ticker?.cancel();
    if (p.inProgress && !p.isPaused) {
      _watch.start();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    setState(() {
      _phase = p.isDone
          ? _Phase.result
          : p.inProgress
              ? (_pending.isEmpty ? _Phase.wrapup : _Phase.playing)
              : _Phase.intro;
      _drag = Offset.zero;
    });
  }

  /// Segundos que faltan para poder marcar la tanda como hecha (ritmo según el VPM).
  int _remaining(TrainingSection s) {
    // El entrenador registra lo que observa: sin ritmo mínimo.
    if (widget.coachMode || s.minSeconds <= 0) return 0;
    return math.max(0, s.minSeconds - DateTime.now().difference(_lastMark).inSeconds);
  }

  int get _elapsed => _baseElapsed + _watch.elapsed.inSeconds;

  List<TrainingSection> get _sections => _player?.sections ?? const [];
  List<TrainingSection> get _pending => _sections.where((s) => s.isPending).toList();
  TrainingSection? get _current => _pending.isEmpty ? null : _pending.first;
  int get _answered => _sections.length - _pending.length;

  /// Bloque teórico (cuestionario): no entra en el orden de los bloques prácticos.
  static bool _isQuizBlock(TrainingPlayer p, String blockId) =>
      p.sections.any((s) => s.partId == blockId && s.isQuiz);

  /// Pausa o reanuda: el cronómetro se detiene y no se pueden registrar tandas.
  Future<void> _togglePause() async {
    final p = _player;
    if (p == null || _busy) return;
    setState(() => _busy = true);
    final r = await _service.pause(widget.sessionId, !p.isPaused);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      _snack(r.error!);
      return;
    }
    HapticFeedback.mediumImpact();
    _apply(r.data!);
  }

  /// Mueve un bloque en el orden de hoy (antes de empezar o con la sesión en curso).
  Future<void> _move(int from, int to) async {
    if (to < 0 || to >= _order.length) return;
    setState(() {
      final id = _order.removeAt(from);
      _order.insert(to, id);
    });
    _orderTick.value++;
    await _saveOrderIfStarted();
  }

  /// Orden aleatorio de los bloques (dejando primero el rezagado, si lo hay).
  Future<void> _shuffleOrder() async {
    final lagging = _player?.lagging?.partId;
    setState(() {
      _order.shuffle();
      if (lagging != null && _order.remove(lagging)) _order.insert(0, lagging);
    });
    _orderTick.value++;
    await _saveOrderIfStarted();
  }

  /// En curso, el orden se guarda de una vez (los bloques ya empezados no se mueven).
  Future<void> _saveOrderIfStarted() async {
    if (!(_player?.inProgress ?? false)) return;
    final r = await _service.setOrder(widget.sessionId, _order);
    if (!mounted) return;
    if (!r.ok) {
      _snack(r.error!);
      return;
    }
    _apply(r.data!);
  }

  Future<void> _start() async {
    final p = _player;
    if (p == null) return;
    if (p.isScheduled && !p.isToday) {
      _snack('Solo puedes realizar la sesión del día de hoy.');
      return;
    }
    if (p.isScheduled && _fatigue == null) {
      _snack('Antes de empezar, cuéntanos qué tan fatigado llegas (0 a 10).');
      return;
    }
    setState(() => _busy = true);
    LocationFix? fix;
    if (p.isScheduled && p.rules.requireLocation && !widget.coachMode) {
      final loc = await LocationService.current();
      if (!mounted) return;
      if (!loc.ok) {
        setState(() => _busy = false);
        _snack(loc.error!);
        return;
      }
      fix = loc.fix;
    }
    final r = await _service.start(
      widget.sessionId,
      latitude: fix?.latitude,
      longitude: fix?.longitude,
      accuracy: fix?.accuracy,
      fatigueRpe: p.isScheduled ? _fatigue : null,
      wellbeing: p.isScheduled ? _wellbeing : null,
      assistantFatigue: p.isScheduled && _withAssistant ? _assistantFatigue : null,
      assistantWellbeing: p.isScheduled && _withAssistant ? _assistantWellbeing : null,
      partOrder: p.isScheduled ? _order : null,
    );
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

  Future<void> _swipe(bool done, double width) async {
    final section = _current;
    if (section == null || _busy) return;
    if (_player?.isPaused ?? false) {
      _animateTo(Offset.zero);
      _snack('La sesión está en pausa: reanúdala para seguir.');
      return;
    }

    int? hits;
    int? used;
    if (done && section.isQuiz) {
      if (widget.coachMode && !section.quizAnswered) {
        _animateTo(Offset.zero);
        _snack('El cuestionario lo responde el atleta desde su app. Desliza a la izquierda si no lo hará hoy.');
        return;
      }
      // Bloque teórico: primero se responde el cuestionario.
      if (!section.quizAnswered) {
        _animateTo(Offset.zero);
        await _openQuiz(section);
        return;
      }
    } else if (done) {
      // Ritmo: no se puede marcar antes del tiempo mínimo según el tiempo por bola.
      final left = _remaining(section);
      if (left > 0) {
        HapticFeedback.heavyImpact();
        _animateTo(Offset.zero);
        _snack('Vas muy rápido: espera ${formatElapsed(left)} más para completar esta tanda de ${section.throws} lanzamientos.');
        return;
      }
      _busy = true;
      if (section.isOpenGoal) {
        // Solo aciertos: cuenta acierto por acierto hasta lograr la meta (o llegar al tope).
        final r = await _askOpenGoal(section);
        if (!mounted) return;
        if (r == null) {
          _busy = false;
          _animateTo(Offset.zero);
          return;
        }
        hits = r.$1;
        used = r.$2;
      } else {
        final answer = section.throws == 0 ? -1 : await _askHits(section);
        if (!mounted) return;
        if (answer == null) {
          _busy = false;
          _animateTo(Offset.zero);
          return;
        }
        hits = answer < 0 ? null : answer;
      }
    }
    _busy = true;
    HapticFeedback.lightImpact();
    _animateTo(Offset((done ? 1 : -1) * width * 1.4, _drag.dy + 40),
        then: () => _commit(section, done, hits, used: used));
  }

  /// "Solo aciertos": botones Acierto / Falló. Devuelve (aciertos, lanzamientos usados)
  /// o null si cancela. Termina sola al lograr la meta.
  Future<(int, int)?> _askOpenGoal(TrainingSection s) {
    final target = s.targetHits!;
    final cap = s.cap;
    final log = <bool>[];
    return showDialog<(int, int)>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
        final hits = log.where((x) => x).length;
        final used = log.length;
        final reached = hits >= target;
        final out = used >= cap;
        void tap(bool hit) {
          HapticFeedback.selectionClick();
          setLocal(() => log.add(hit));
          final h = log.where((x) => x).length;
          if (h >= target) {
            final u = log.length;
            Future.delayed(const Duration(milliseconds: 350), () {
              if (ctx.mounted) Navigator.pop(ctx, (h, u));
            });
          }
        }

        final pct = used == 0 ? null : (hits * 100 / used).round();
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text(s.codeAndName.$2, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900)),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Aciertos', style: TextStyle(color: AppColors.textSecondary)),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$hits', style: TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: reached ? _done : AppColors.textPrimary)),
                  TextSpan(text: ' de $target', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                ]),
              ),
              const SizedBox(height: 8),
              Text('Lanzamientos usados: $used de $cap${pct == null ? '' : ' · $pct %'}',
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
              const SizedBox(height: 18),
              if (!reached && !out)
                Row(children: [
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: FilledButton.icon(
                        onPressed: () => tap(false),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.error.withValues(alpha: 0.12),
                          foregroundColor: AppColors.error,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.close_rounded),
                        label: const Text('Falló', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: FilledButton.icon(
                        onPressed: () => tap(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: _done.withValues(alpha: 0.14),
                          foregroundColor: _done,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('Acierto', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ])
              else
                Text(
                  reached ? '¡Meta lograda!' : 'Llegaste al tope de $cap lanzamientos.',
                  style: TextStyle(fontWeight: FontWeight.w800, color: reached ? _done : AppColors.warning),
                ),
            ]),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            TextButton(
              // Deshace el último lanzamiento.
              onPressed: log.isEmpty || reached ? null : () => setLocal(() => log.removeLast()),
              child: const Text('Deshacer'),
            ),
            FilledButton(
              onPressed: used == 0 ? null : () => Navigator.pop(ctx, (hits, used)),
              style: FilledButton.styleFrom(backgroundColor: _done),
              child: const Text('Terminar'),
            ),
          ],
        );
      }),
    );
  }

  /// Abre el cuestionario del bloque teórico; al enviarlo, la tarjeta queda lista para marcarla.
  Future<void> _openQuiz(TrainingSection s) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => QuizTakeScreen(partId: s.quizPartId!)),
    );
    if (!mounted || sent != true) return;
    // Se recarga para traer la nota; la tanda se marca como hecha automáticamente.
    final r = await _service.session(widget.sessionId);
    if (!mounted || !r.ok) return;
    final fresh = r.data!.sections.where((x) => x.id == s.id).firstOrNull;
    setState(() {
      s.quizStatus = fresh?.quizStatus ?? 'submitted';
      s.quizPercent = fresh?.quizPercent;
    });
    if (s.isPending && _current == s) await _swipe(true, MediaQuery.of(context).size.width);
  }

  /// Popup "¿Cuántos aciertos de N?". Devuelve null si cancela y -1 si no registra aciertos.
  Future<int?> _askHits(TrainingSection s) {
    var value = s.throws;
    return showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
        final pct = s.throws == 0 ? 0 : (value * 100 / s.throws).round();
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Text('¿Cuántos aciertos de ${s.throws}?', textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900)),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s.codeAndName.$2, textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.textSecondary)),
              if (s.hasMinHits) ...[
                const SizedBox(height: 6),
                Text(
                  value >= s.minHits! ? 'Meta cumplida (mínimo ${s.minHits})' : 'Meta: mínimo ${s.minHits} de ${s.throws}',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: value >= s.minHits! ? _done : AppColors.warning),
                ),
              ],
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton.filledTonal(
                  onPressed: value > 0 ? () => setLocal(() => value--) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                const SizedBox(width: 14),
                Column(children: [
                  Text('$value', style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: _done, height: 1)),
                  Text('$pct %', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                ]),
                const SizedBox(width: 14),
                IconButton.filledTonal(
                  onPressed: value < s.throws ? () => setLocal(() => value++) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ]),
              const SizedBox(height: 10),
              if (s.throws <= 30)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i <= s.throws; i++)
                      InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => setLocal(() => value = i),
                        child: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == value ? _done : AppColors.surface,
                            border: Border.all(color: i == value ? _done : AppColors.neutral8),
                          ),
                          child: Text('$i',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: i == value ? Colors.white : AppColors.textPrimary,
                              )),
                        ),
                      ),
                  ],
                )
              else
                Slider(
                  value: value.toDouble(),
                  min: 0,
                  max: s.throws.toDouble(),
                  divisions: s.throws,
                  activeColor: _done,
                  onChanged: (v) => setLocal(() => value = v.round()),
                ),
            ]),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            TextButton(onPressed: () => Navigator.pop(ctx, -1), child: const Text('Sin registrar')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, value),
              style: FilledButton.styleFrom(backgroundColor: _done),
              child: const Text('Guardar'),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _commit(TrainingSection section, bool done, int? hits, {int? used}) async {
    setState(() {
      section.status = done ? 'terminada' : 'no_realizada';
      section.hits = done ? hits : null;
      section.throwsUsed = done ? used : null;
      _history.add(section);
      _drag = Offset.zero;
      _combo = done ? _combo + 1 : 0;
      _busy = false;
    });
    if (done && (_combo == 3 || _combo == 5 || _combo % 10 == 0)) {
      _showToast(_combo >= 10 ? '¡Imparable! x$_combo 🔥' : '¡Combo x$_combo! 🔥');
    }

    final r = await _service.setSection(section.id, done,
        hits: done ? hits : null, throwsUsed: done && section.isOpenGoal ? used : null);
    if (!mounted) return;
    if (!r.ok) {
      // No se guardó: se devuelve la tarjeta para intentarlo de nuevo.
      setState(() {
        section.status = 'pendiente';
        section.hits = null;
        section.throwsUsed = null;
        _history.remove(section);
        _combo = 0;
      });
      _snack(r.error!);
      return;
    }
    setState(() {
      section.durationSeconds = r.data!.durationSeconds;
      _lastMark = DateTime.now();
    });
    // Fin de un bloque: RPE del bloque y, si quiere, foto de evidencia.
    final block = _player?.blockById(section.partId);
    if (block != null && block.rpe == null && _sections.where((s) => s.partId == block.id).every((s) => !s.isPending)) {
      await _closeBlock(block);
      if (!mounted) return;
    }
    if (_pending.isEmpty) setState(() => _phase = _Phase.wrapup);
  }

  // ══════════════════════════════════════════════════════════════════
  // FIN DE CADA BLOQUE: RPE Y FOTO
  // ══════════════════════════════════════════════════════════════════

  /// Toma el RPE y la foto de los bloques de la respuesta sin perder el estado local.
  void _mergeBlocks(TrainingPlayer fresh) {
    for (final b in fresh.blocks) {
      final local = _player?.blockById(b.id);
      if (local == null) continue;
      local.rpe = b.rpe;
      local.photoUrl = b.photoUrl;
      local.score = b.score;
    }
  }

  Future<XFile?> _pickImage() async {
    final source = await showAppModal<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: AppColors.primary),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null || !mounted) return null;
    try {
      return await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
    } catch (_) {
      _snack('No se pudo acceder a la cámara o la galería.');
      return null;
    }
  }

  static const _scoreFaces = ['😣', '😕', '😐', '🙂', '🤩'];
  static const _scoreLabels = ['Mal', 'Regular', 'Bien', 'Muy bien', 'Excelente'];

  /// Hoja de cierre del bloque: RPE (obligatorio), cómo le salió y foto de evidencia (opcionales).
  Future<void> _closeBlock(TrainingBlock block) async {
    int? rpe = block.rpe;
    int? score = block.score;
    var saving = false;
    var uploading = false;
    final seconds = _player?.partDurations[block.name] ??
        _sections.where((s) => s.partId == block.id).fold<int>(0, (a, s) => a + (s.durationSeconds ?? 0));
    final done = _sections.where((s) => s.partId == block.id && s.isDone).length;
    final total = _sections.where((s) => s.partId == block.id).length;

    await showAppModal<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        Future<void> addPhoto() async {
          final file = await _pickImage();
          if (file == null) return;
          setSheet(() => uploading = true);
          final r = await _service.uploadPartPhoto(block.id, await file.readAsBytes(), file.name);
          if (!mounted) return;
          if (r.ok) _mergeBlocks(r.data!);
          setSheet(() => uploading = false);
          if (!r.ok) _snack(r.error!);
        }

        Future<void> removePhoto() async {
          setSheet(() => uploading = true);
          final r = await _service.deletePartPhoto(block.id);
          if (!mounted) return;
          if (r.ok) _mergeBlocks(r.data!);
          setSheet(() => uploading = false);
          if (!r.ok) _snack(r.error!);
        }

        Future<void> save() async {
          if (rpe == null) return;
          setSheet(() => saving = true);
          final r = await _service.setPartRpe(block.id, rpe!, score: score);
          if (!mounted) return;
          if (!r.ok) {
            setSheet(() => saving = false);
            _snack(r.error!);
            return;
          }
          _mergeBlocks(r.data!);
          HapticFeedback.lightImpact();
          if (ctx.mounted) Navigator.of(ctx).pop();
        }

        final color = _partColor(block.name);
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
                  child: Icon(Icons.flag_rounded, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('¡Terminaste ${block.name}!',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                    Text('$done de $total tandas${seconds > 0 ? ' · ${formatElapsed(seconds)}' : ''}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ]),
                ),
              ]),
              const SizedBox(height: 18),
              Text('¿Qué tan duro fue este bloque?${rpe == null ? '' : '  $rpe · ${_rpeLabel(rpe!)}'}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 8),
              _scale(value: rpe, min: 0, onChanged: (v) => setSheet(() => rpe = v)),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('0 · Nada', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  Text('10 · Máximo', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ]),
              ),
              const SizedBox(height: 18),
              Text('¿Cómo te salió?${score == null ? ' (opcional)' : '  ${_scoreLabels[score! - 1]}'}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              const SizedBox(height: 8),
              Row(children: [
                for (var i = 1; i <= 5; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < 5 ? 6 : 0),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setSheet(() => score = score == i ? null : i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: score == i ? color.withValues(alpha: 0.14) : AppColors.neutral9,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: score == i ? color : AppColors.neutral8, width: score == i ? 1.6 : 1),
                          ),
                          child: Column(children: [
                            Text(_scoreFaces[i - 1], style: const TextStyle(fontSize: 22)),
                            const SizedBox(height: 2),
                            Text(_scoreLabels[i - 1],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: score == i ? FontWeight.w800 : FontWeight.w500,
                                    color: score == i ? AppColors.textPrimary : AppColors.textSecondary)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: 18),
              Row(children: [
                const Icon(Icons.photo_camera_outlined, size: 18, color: AppColors.primary),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text('Evidencia del bloque (opcional)',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                ),
                if (uploading)
                  const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
              ]),
              const SizedBox(height: 8),
              if (block.photoUrl != null)
                Row(children: [
                  AppImage(
                    source: block.photoUrl!,
                    width: 110,
                    height: 110,
                    borderRadius: BorderRadius.circular(14),
                    fallback: Container(
                      width: 110,
                      height: 110,
                      color: AppColors.neutral9,
                      child: const Icon(Icons.broken_image_outlined, color: AppColors.neutral5),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TextButton.icon(
                        onPressed: uploading ? null : addPhoto,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Cambiar foto'),
                      ),
                      TextButton.icon(
                        onPressed: uploading ? null : removePhoto,
                        style: TextButton.styleFrom(foregroundColor: AppColors.error),
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text('Quitar'),
                      ),
                    ]),
                  ),
                ])
              else
                OutlinedButton.icon(
                  onPressed: uploading ? null : addPhoto,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary30),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Agregar foto del bloque'),
                ),
              const SizedBox(height: 20),
              SizedBox(
                height: 54,
                child: FilledButton(
                  onPressed: rpe == null || saving || uploading ? null : save,
                  style: FilledButton.styleFrom(
                    backgroundColor: _done,
                    disabledBackgroundColor: AppColors.neutral7,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                  child: saving
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : Text(rpe == null ? 'Elige tu RPE para continuar' : 'GUARDAR Y CONTINUAR'),
                ),
              ),
            ]),
          ),
        );
      }),
    );
    if (mounted) setState(() {});
  }

  /// Escala de 0 (o 1) a 10 con el color de cada nivel de esfuerzo.
  Widget _scale({required int? value, required ValueChanged<int> onChanged, int min = 1}) => Row(children: [
        for (var i = min; i <= 10; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == i ? _rpeColor(i) : _rpeColor(i).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('$i',
                      style: TextStyle(fontWeight: FontWeight.w900, color: value == i ? Colors.white : _rpeColor(i))),
                ),
              ),
            ),
          ),
      ]);

  Future<void> _undo() async {
    if (_history.isEmpty || _busy) return;
    final last = _history.removeLast();
    final previous = last.status;
    final previousHits = last.hits;
    setState(() {
      last.status = 'pendiente';
      last.hits = null;
      last.durationSeconds = null;
      _combo = 0;
      if (_phase == _Phase.wrapup) _phase = _Phase.playing;
    });
    final r = await _service.setSection(last.id, null);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        last.status = previous;
        last.hits = previousHits;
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

  /// Pasa al cierre (fotos de evidencia + retroalimentación).
  Future<void> _finish({bool early = false}) async {
    if (early) {
      final ok = await _confirm(
        'Terminar la sesión',
        'Te faltan ${_pending.length} ejercicios. Se guardarán como no realizados. ¿Terminar ahora?',
        'Terminar',
      );
      if (!ok) return;
    }
    setState(() => _phase = _Phase.wrapup);
  }

  int get _photoCount => _player?.photos.length ?? 0;
  bool get _photosMissing {
    final rules = _player?.rules;
    return rules != null && rules.requirePhotos && _photoCount < rules.minPhotos;
  }

  Future<void> _submitFinish() async {
    if (_photosMissing) {
      final min = _player!.rules.minPhotos;
      _snack('Tu entrenador pide $min ${min == 1 ? 'foto' : 'fotos'} de evidencia para terminar la sesión.');
      return;
    }
    if (_rpe == null || _satisfaction == null) {
      _snack('Cuéntanos qué tan duro fue y cómo te sentiste.');
      return;
    }
    setState(() => _phase = _Phase.finishing);
    final r = await _service.finish(
      widget.sessionId,
      rpe: _rpe,
      satisfaction: _satisfaction,
      comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
      endFatigue: _endFatigue,
      endWellbeing: _endWellbeing,
      assistantEndFatigue: _withAssistant ? _assistantEndFatigue : null,
      assistantEndWellbeing: _withAssistant ? _assistantEndWellbeing : null,
    );
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _phase = _Phase.wrapup);
      _snack(r.error!);
      return;
    }
    _ticker?.cancel();
    _watch.stop();
    HapticFeedback.heavyImpact();
    // Se recarga la sesión para mostrar el tiempo de cada bloque.
    final fresh = await _service.session(widget.sessionId);
    if (!mounted) return;
    setState(() {
      if (fresh.ok) _player = fresh.data;
      _result = r.data;
      _phase = _Phase.result;
    });
  }

  Future<void> _addPhoto() async {
    final source = await showAppModal<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: AppColors.primary),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null || !mounted) return;
    XFile? file;
    try {
      file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
    } catch (_) {
      _snack('No se pudo acceder a la cámara o la galería.');
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    final bytes = await file.readAsBytes();
    final r = await _service.uploadPhoto(widget.sessionId, bytes, file.name);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (r.ok) _player = _mergePhotos(r.data!);
    });
    if (!r.ok) _snack(r.error!);
  }

  Future<void> _removePhoto(TrainingPhoto photo) async {
    setState(() => _uploading = true);
    final r = await _service.deletePhoto(widget.sessionId, photo.slot);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (r.ok) _player = _mergePhotos(r.data!);
    });
    if (!r.ok) _snack(r.error!);
  }

  /// Toma las fotos de la respuesta sin perder el estado local de las tarjetas.
  TrainingPlayer _mergePhotos(TrainingPlayer fresh) {
    final p = _player!;
    return TrainingPlayer(
      id: p.id,
      date: p.date,
      dayOfWeek: p.dayOfWeek,
      macrocycleName: p.macrocycleName,
      microcycleNumber: p.microcycleNumber,
      microcycleType: p.microcycleType,
      status: p.status,
      plannedDuration: p.plannedDuration,
      elapsedSeconds: p.elapsedSeconds,
      totalThrows: p.totalThrows,
      partNames: p.partNames,
      sections: p.sections,
      partDurations: p.partDurations,
      isToday: p.isToday,
      sinceLastMarkSeconds: p.sinceLastMarkSeconds,
      rules: p.rules,
      photos: fresh.photos,
      feedback: p.feedback,
      blocks: p.blocks,
      startFatigueRpe: p.startFatigueRpe,
    );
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
      ..showSnackBar(AppNotice.snackBar(message));
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final playing = _phase == _Phase.playing || _phase == _Phase.wrapup;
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
              child: Column(children: [
                if (widget.coachMode) _coachBanner(),
                Expanded(
                  child: switch (_phase) {
                    _Phase.loading || _Phase.finishing => _loadingView(),
                    _Phase.error => _errorView(),
                    _Phase.intro => _introView(),
                    _Phase.playing => _playView(),
                    _Phase.wrapup => _wrapupView(),
                    _Phase.result => _resultView(),
                  },
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Franja del modo entrenador: registra por el atleta.
  Widget _coachBanner() => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.sports_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Modo entrenador · registras por ${(widget.athleteName ?? '').trim().isEmpty ? 'el atleta' : widget.athleteName!.trim()}. '
              'Puede retomarla desde su app.',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.primary),
            ),
          ),
        ]),
      );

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
    return LayoutBuilder(builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 40)),
      child: IntrinsicHeight(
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
          Text('Sesión del ${p.dayOfWeek}${p.dayLabel.isEmpty ? '' : ' · ${p.dayLabel}'}',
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
              if (_estMinutes > 0) _introPill(Icons.timer_outlined, '~$_estMinutes min'),
            ],
          ),
          const SizedBox(height: 16),
          if (p.isDone || _order.length < 2)
            for (final e in parts.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 10, height: 10,
                      decoration: BoxDecoration(color: _partColor(e.key), shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text('${e.key} · ${e.value} ejercicios', style: const TextStyle(fontSize: 13)),
                ]),
              )
          else
            _orderEditor(p, parts),
          const SizedBox(height: 14),
          // Reglas del equipo: ubicación, fotos y ritmo.
          if (p.rules.requireLocation)
            _ruleLine(Icons.location_on_outlined,
                'Se verificará que estés en ${(p.rules.venueName ?? '').isEmpty ? 'el escenario' : p.rules.venueName}.'),
          if (p.rules.requirePhotos)
            _ruleLine(Icons.photo_camera_outlined,
                'Al terminar debes subir ${p.rules.minPhotos} ${p.rules.minPhotos == 1 ? 'foto' : 'fotos'} de evidencia.'),
          if (p.rules.enforcePace && (p.rules.secondsPerBall ?? 0) > 0)
            _ruleLine(Icons.speed_rounded,
                'Ritmo: ~${p.rules.secondsPerBall!.toStringAsFixed(1)} s por bola. Cada tanda tiene un tiempo mínimo.'),
          if (!p.isToday && p.isScheduled)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(14)),
              child: const Row(children: [
                Icon(Icons.event_busy_rounded, color: AppColors.warning),
                SizedBox(width: 10),
                Expanded(
                  child: Text('Esta sesión no es de hoy. Solo puedes realizar la sesión del día en curso.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.warning, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          if (p.isScheduled && p.isToday && p.sections.isNotEmpty) ...[
            const SizedBox(height: 14),
            // RPE de fatiga al iniciar: cómo llega el atleta a la sesión.
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _fatigue == null ? AppColors.warning.withValues(alpha: 0.5) : AppColors.neutral8),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  const Icon(Icons.battery_charging_full_rounded, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _fatigue == null
                          ? '¿Qué tan fatigado llegas?'
                          : 'Fatiga al llegar: $_fatigue · ${_fatigueLabel(_fatigue!)}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                ]),
                const SizedBox(height: 10),
                _scale(value: _fatigue, min: 0, onChanged: (v) => setState(() => _fatigue = v)),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('0 · Descansado', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    Text('10 · Agotado', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  ]),
                ),
                const SizedBox(height: 12),
                const Text('Bienestar (sueño, ánimo)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const SizedBox(height: 6),
                _wellbeingRow(_wellbeing, (v) => setState(() => _wellbeing = v)),
                if (p.askAssistant) ...[
                  const Divider(height: 22),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _withAssistant,
                    onChanged: (v) => setState(() => _withAssistant = v),
                    title: const Text('Registrar también el auxiliar (BC3)',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  if (_withAssistant) ...[
                    const Text('Fatiga del auxiliar', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    _scale(value: _assistantFatigue, min: 0, onChanged: (v) => setState(() => _assistantFatigue = v)),
                    const SizedBox(height: 8),
                    const Text('Bienestar del auxiliar', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    _wellbeingRow(_assistantWellbeing, (v) => setState(() => _assistantWellbeing = v)),
                  ],
                ],
              ]),
            ),
          ],
          const SizedBox(height: 12),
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
              onPressed: _busy || p.sections.isEmpty || (!p.isToday && p.isScheduled) || (p.isScheduled && _fatigue == null)
                  ? null
                  : _start,
              style: FilledButton.styleFrom(
                backgroundColor: _done,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, letterSpacing: 0.5),
              ),
              child: _busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : Text(p.sections.isEmpty
                      ? 'Sesión sin ejercicios'
                      : (!p.isToday && p.isScheduled)
                          ? 'Disponible el día de la sesión'
                          : (p.isScheduled && _fatigue == null)
                              ? 'Indica tu fatiga para empezar'
                              : p.inProgress
                              ? '¡CONTINUAR!'
                              : '¡COMENZAR!'),
            ),
          ),
        ],
      ),
      ),
      ),
    ));
  }

  Widget _ruleLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ]),
      );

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
            IconButton(
              tooltip: (_player?.isPaused ?? false) ? 'Reanudar' : 'Pausar',
              onPressed: _busy ? null : _togglePause,
              icon: Icon((_player?.isPaused ?? false) ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  color: AppColors.primary),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: AppColors.neutral4),
              onSelected: (v) {
                if (v == 'finish') _finish(early: true);
                if (v == 'order') _showOrderSheet();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'order', child: Text('Cambiar el orden de los bloques')),
                PopupMenuItem(value: 'finish', child: Text('Terminar la sesión ahora')),
              ],
            ),
          ]),
          if (_player?.isPaused ?? false) _pausedBanner(),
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
    if (s.isQuiz) return _quizCard(s, preview: preview);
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
                    if (s.hasSets)
                      Text(s.setLabel,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                  ]),
                  const SizedBox(height: 10),
                  // Cancha animada: cómo se hace el ejercicio (salida, aproximación, golpe…).
                  Expanded(
                    flex: 3,
                    child: Center(
                      child: BocciaShotAnimation(
                        code: code,
                        name: name,
                        partName: s.partName,
                        setup: s.setup,
                        ownDiagonal: s.ownDiagonal,
                        animate: !preview,
                        script: _scriptOf(s),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text.rich(
                    TextSpan(children: [
                      if (code != null)
                        TextSpan(text: '$code · ', style: TextStyle(color: color)),
                      TextSpan(text: name),
                    ]),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.15),
                  ),
                  const SizedBox(height: 12),
                  // Durante la tanda sí se ve cuántos lanzamientos hacer (y su duración aproximada).
                  Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${s.throws}',
                        style: TextStyle(fontSize: 54, fontWeight: FontWeight.w900, color: color, height: 1)),
                    const SizedBox(width: 6),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text('lanzamientos', style: TextStyle(fontSize: 15, color: AppColors.textSecondary)),
                    ),
                  ]),
                  if (s.hasSets) ...[
                    const SizedBox(height: 8),
                    _setDots(s, color),
                  ],
                  if (s.isOpenGoal || s.hasMinHits) ...[
                    const SizedBox(height: 8),
                    Center(child: _goalChip(s)),
                  ],
                  if (_estSeconds(s) > 0) ...[
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.timer_outlined, size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text('~${formatElapsed(_estSeconds(s))} min',
                          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                    ]),
                  ],
                  const SizedBox(height: 14),
                  // Contra quién y a qué distancia lanza.
                  _targetBox(s, color),
                  // Resto del montaje: modalidad, cajón, color y manos.
                  if (!_setupWithoutDistance(s).isEmpty) ...[
                    const SizedBox(height: 10),
                    Center(child: SectionSetupChips(setup: _setupWithoutDistance(s), throws: s.throws, dense: false)),
                  ],
                  const Spacer(),
                  if ((s.observation ?? '').isNotEmpty &&
                      s.observation != 'Diagonal propia' &&
                      s.observation != 'Con oponente' &&
                      s.observation != 'Con oponente a 3 m')
                    Text(s.observation!, textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  if (!preview && s.minSeconds > 0) ...[
                    const SizedBox(height: 10),
                    _paceChip(s),
                  ],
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

  /// Caritas de bienestar (1-5).
  Widget _wellbeingRow(int? value, ValueChanged<int> onChanged) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (var i = 1; i <= 5; i++)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: value == i ? AppColors.primary10 : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: value == i ? AppColors.primary : Colors.transparent, width: 2),
                ),
                child: Text(const ['😫', '😴', '😐', '🙂', '😀'][i - 1], style: TextStyle(fontSize: value == i ? 30 : 25)),
              ),
            ),
        ],
      );

  /// "Orden de hoy": bloques con flechas para moverlos, aleatorio y aviso del rezagado.
  Widget _orderEditor(TrainingPlayer p, Map<String, int> counts) {
    final names = {for (final b in p.blocks) b.id: b.name};
    final lagging = p.lagging;
    final started = {for (final s in p.sections) if (!s.isPending) s.partId};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (lagging != null)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(12)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Bloque rezagado: ${lagging.name} va en ${lagging.weekPercent.round()} % esta semana'
                '${lagging.incompleteSessions > 0 ? ' (${lagging.incompleteSessions} ${lagging.incompleteSessions == 1 ? 'sesión incompleta' : 'sesiones incompletas'})' : ''}. Hoy va primero.',
                style: const TextStyle(fontSize: 12.5, color: AppColors.warning, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ),
      Row(children: [
        const Expanded(child: Text('Orden de hoy', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
        TextButton.icon(
          onPressed: _shuffleOrder,
          icon: const Icon(Icons.casino_outlined, size: 18),
          label: const Text('Aleatorio'),
        ),
      ]),
      const Text('Cada bloque es independiente: ordénalos como quieras.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 6),
      for (var i = 0; i < _order.length; i++)
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border(left: BorderSide(color: _partColor(names[_order[i]] ?? ''), width: 4)),
          ),
          child: Row(children: [
            Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900, color: AppColors.textSecondary)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(names[_order[i]] ?? 'Bloque', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
                Text(
                  started.contains(_order[i])
                      ? 'Ya empezó'
                      : '${counts[names[_order[i]]] ?? 0} ejercicios${lagging?.partId == _order[i] ? ' · prioridad' : ''}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ]),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: i == 0 || started.contains(_order[i]) ? null : () => _move(i, i - 1),
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: i == _order.length - 1 || started.contains(_order[i]) ? null : () => _move(i, i + 1),
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
          ]),
        ),
    ]);
  }

  /// Hoja para reordenar los bloques con la sesión en curso.
  Future<void> _showOrderSheet() async {
    final p = _player;
    if (p == null) return;
    final counts = <String, int>{};
    for (final s in p.sections) {
      counts[s.partName] = (counts[s.partName] ?? 0) + 1;
    }
    await showAppModal<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        // Cada cambio se guarda al instante; la hoja se redibuja con el orden nuevo.
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            child: AnimatedBuilder(
              animation: _orderTick,
              builder: (_, __) => _orderEditor(_player ?? p, counts),
            ),
          ),
        );
      }),
    );
  }

  /// Cartel de pausa: el tiempo no corre y no se registran tandas.
  Widget _pausedBanner() => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          const Icon(Icons.pause_circle_filled_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'En pausa · ${formatElapsed(_player?.pausedSeconds ?? 0)} en pausas. El tiempo no corre.',
              style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w700),
            ),
          ),
          FilledButton(onPressed: _busy ? null : _togglePause, child: const Text('Reanudar')),
        ]),
      );

  /// Planificado vs. ejecutado por bloque.
  Widget _plannedVsDone(TrainingFinishResult r) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.neutral8),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.fact_check_outlined, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            const Expanded(child: Text('Planificado vs. ejecutado', style: TextStyle(fontWeight: FontWeight.w800))),
            if (r.pausedSeconds > 0)
              Text('+ ${formatElapsed(r.pausedSeconds)} en pausa',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ]),
          for (final b in r.blocks) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13))),
              Text('${b.throwsDone}/${b.throwsPlanned} lanz.',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (b.donePercent / 100).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: AppColors.neutral8,
                valueColor: AlwaysStoppedAnimation(_partColor(b.name)),
              ),
            ),
            if (b.effectiveness != null || b.goalSets > 0)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  [
                    if (b.effectiveness != null) 'Aciertos ${b.effectiveness} %',
                    if (b.goalSets > 0) 'Meta: ${b.goalSetsMet} de ${b.goalSets}',
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: b.goalSets > 0 && b.goalSetsMet < b.goalSets ? AppColors.warning : AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ]),
      );

  /// Meta del ejercicio: "Meta 6 de 10" o "Logra 5 aciertos · tope 12".
  Widget _goalChip(TrainingSection s) {
    final text = s.isOpenGoal
        ? 'Solo aciertos: logra ${s.targetHits} · tope ${s.cap}'
        : 'Meta: ${s.minHits} de ${s.throws} aciertos';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: _done.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.flag_rounded, size: 15, color: _done),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: _done)),
      ]),
    );
  }

  /// Avance de las tandas del ejercicio: hechas, no hechas, la actual y las que faltan.
  Widget _setDots(TrainingSection s, Color color) {
    final sets = _sections.where((x) => x.setGroupId != null && x.setGroupId == s.setGroupId).toList()
      ..sort((a, b) => (a.setIndex ?? 0).compareTo(b.setIndex ?? 0));
    if (sets.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(children: [
        for (var i = 0; i < sets.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: Container(
              height: 7,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: sets[i].id == s.id
                    ? color.withValues(alpha: 0.45)
                    : sets[i].isDone
                        ? color
                        : sets[i].isPending
                            ? AppColors.neutral8
                            : _skip.withValues(alpha: 0.4),
              ),
            ),
          ),
        ],
      ]),
    );
  }

  /// Tarjeta del bloque teórico: cuestionario del reglamento.
  Widget _quizCard(TrainingSection s, {bool preview = false}) {
    const color = AppColors.accent4;
    final right = preview ? 0.0 : (_drag.dx / 120).clamp(0.0, 1.0);
    final answered = s.quizAnswered;
    final pct = s.quizPercent;
    return AspectRatio(
      aspectRatio: 0.78,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: right > 0 ? _done.withValues(alpha: right) : AppColors.neutral8, width: 3),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                child: const Text('Bloque teórico', style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13)),
              ),
              const Spacer(),
            ]),
            const Spacer(),
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [AppColors.accent4, AppColors.accent6]),
              ),
              child: Icon(answered ? Icons.task_alt_rounded : Icons.menu_book_rounded, size: 52, color: AppColors.white),
            ),
            const SizedBox(height: 18),
            Text(s.quizTitle ?? s.partName,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, height: 1.15)),
            const SizedBox(height: 8),
            Text(
              answered
                  ? (s.quizStatus == 'pending_review'
                      ? 'Enviado · tu entrenador calificará las preguntas abiertas'
                      : 'Respondido · ${pct?.round() ?? 0} %')
                  : 'Cuestionario del reglamento World Boccia${(s.observation ?? '').isEmpty ? '' : ' · ${s.observation}'}',
              textAlign: TextAlign.center,
              style: TextStyle(color: answered ? AppColors.success : AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            if (!preview)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: answered
                    ? OutlinedButton.icon(
                        onPressed: () => _openQuiz(s),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('Ver mis respuestas'),
                      )
                    : FilledButton.icon(
                        onPressed: () => _openQuiz(s),
                        style: FilledButton.styleFrom(backgroundColor: color),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('Responder cuestionario', style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
              ),
            if (!preview && answered)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Desliza a la derecha para continuar', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ),
          ]),
        ),
      ),
    );
  }

  /// Duración estimada de la tanda: lanzamientos × tiempo por bola del atleta; sin prueba de
  /// 10 bolas, la parte proporcional de la duración planeada de la sesión.
  int _estSeconds(TrainingSection s) {
    final p = _player;
    if (p == null) return 0;
    final spb = p.rules.secondsPerBall ?? 0;
    if (spb > 0) return (s.throws * spb).round();
    if (p.totalThrows == 0 || p.plannedDuration == 0) return 0;
    return (p.plannedDuration * 60 * s.throws / p.totalThrows).round();
  }

  /// Duración total estimada de la sesión (minutos).
  int get _estMinutes {
    final p = _player;
    if (p == null) return 0;
    if ((p.rules.secondsPerBall ?? 0) > 0) {
      return (p.sections.fold<int>(0, (a, s) => a + _estSeconds(s)) / 60).ceil();
    }
    return p.plannedDuration;
  }

  /// Jugada del entrenador (leída una vez por texto, para no reiniciar la animación).
  final _scripts = <String, PlayScript?>{};
  PlayScript? _scriptOf(TrainingSection s) =>
      s.playJson == null ? null : _scripts.putIfAbsent(s.playJson!, () => PlayScript.tryParse(s.playJson));

  SectionSetup _setupWithoutDistance(TrainingSection s) => s.setup.copyWith(clearDistance: true, clearMeters: true);

  /// Recuadro destacado: a qué distancia lanzar (la que se definió en la cancha).
  Widget _targetBox(TrainingSection s, Color color) {
    final distance = s.setup.hasJack
        ? 'Diagonal ${SectionSetup.metersLabel(s.setup.diagonalMeters!)}'
        : s.setup.distanceText;
    if (distance == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.straighten_rounded, color: color, size: 20),
        const SizedBox(width: 6),
        Text(distance, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color)),
      ]),
    );
  }

  /// Tiempo mínimo de la tanda según el VPM: cuenta regresiva hasta poder marcarla.
  Widget _paceChip(TrainingSection s) {
    final left = _remaining(s);
    final ready = left == 0;
    final color = ready ? _done : AppColors.warning;
    final progress = s.minSeconds == 0 ? 1.0 : 1 - left / s.minSeconds;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ready ? Icons.check_circle_outline_rounded : Icons.hourglass_bottom_rounded, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            ready ? 'Ritmo cumplido · ya puedes marcarla' : 'Ritmo: faltan ${formatElapsed(left)}',
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 13,
                fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: AppColors.neutral8,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ]),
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

  // ── Cierre: fotos de evidencia y retroalimentación ────────────────

  Widget _wrapupView() {
    final p = _player!;
    final done = _sections.where((s) => s.isDone).length;
    final hitsThrows = p.hitsThrows;
    final rules = p.rules;
    final canAdd = _photoCount < 4 && !_uploading;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, color: AppColors.neutral4),
            onPressed: () => Navigator.maybePop(context),
          ),
          const Expanded(
            child: Text('Cierre de la sesión', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          ),
          if (_pending.isNotEmpty)
            TextButton.icon(
              onPressed: () => setState(() => _phase = _Phase.playing),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Ejercicios'),
            ),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            // Resumen rápido.
            Row(children: [
              _resultTile(Icons.check_circle_outline_rounded, '$done/${_sections.length}', 'tandas', _done),
              const SizedBox(width: 10),
              _resultTile(Icons.gps_fixed_rounded,
                  hitsThrows == 0 ? '—' : '${p.hits}/$hitsThrows', 'aciertos', AppColors.accent6),
              const SizedBox(width: 10),
              _resultTile(Icons.percent_rounded,
                  hitsThrows == 0 ? '—' : '${(p.hits * 100 / hitsThrows).round()} %', 'efectividad', AppColors.primary),
            ]),
            const SizedBox(height: 22),

            // Fotos de evidencia.
            Row(children: [
              const Icon(Icons.photo_camera_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Evidencias', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: rules.requirePhotos
                      ? (_photosMissing ? AppColors.warningBg : AppColors.successBg)
                      : AppColors.neutral9,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  rules.requirePhotos ? 'Obligatorio: $_photoCount/${rules.minPhotos}' : 'Opcional',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: rules.requirePhotos
                        ? (_photosMissing ? AppColors.warning : AppColors.success)
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final photo in p.photos)
                Stack(children: [
                  AppImage(
                    source: photo.url,
                    width: 96,
                    height: 96,
                    borderRadius: BorderRadius.circular(14),
                    fallback: Container(
                      width: 96,
                      height: 96,
                      color: AppColors.neutral9,
                      child: const Icon(Icons.broken_image_outlined, color: AppColors.neutral5),
                    ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: _uploading ? null : () => _removePhoto(photo),
                        child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close_rounded, size: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                ]),
              if (_photoCount < 4)
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: canAdd ? _addPhoto : null,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppColors.primary10,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: _uploading
                        ? const Center(
                            child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)))
                        : const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                            SizedBox(height: 4),
                            Text('Agregar', style: TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w700)),
                          ]),
                  ),
                ),
            ]),
            const SizedBox(height: 24),

            // RPE y foto de cada bloque.
            if ((p.blocks).isNotEmpty) ...[
              const Row(children: [
                Icon(Icons.view_agenda_outlined, color: AppColors.primary, size: 20),
                SizedBox(width: 8),
                Text('Bloques', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 8),
              for (final b in p.blocks)
                if (_sections.any((s) => s.partId == b.id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => _closeBlock(b),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: b.rpe == null ? AppColors.warning.withValues(alpha: 0.5) : AppColors.neutral8),
                          ),
                          child: Row(children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(color: _partColor(b.name), shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            if (b.photoUrl != null) ...[
                              const Icon(Icons.photo_outlined, size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                            ],
                            if (b.rpe != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _rpeColor(b.rpe!).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text('RPE ${b.rpe}',
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12, color: _rpeColor(b.rpe!))),
                              )
                            else
                              const Text('Registrar RPE',
                                  style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w800, fontSize: 12)),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.neutral5),
                          ]),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 16),
            ],

            // Retroalimentación del atleta.
            const Row(children: [
              Icon(Icons.forum_outlined, color: AppColors.primary, size: 20),
              SizedBox(width: 8),
              Text('¿Cómo te fue?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 12),
            Text('Esfuerzo percibido${_rpe == null ? '' : ': $_rpe · ${_rpeLabel(_rpe!)}'}',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 1; i <= 10; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _rpe = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _rpe == i ? _rpeColor(i) : _rpeColor(i).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text('$i',
                            style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: _rpe == i ? Colors.white : _rpeColor(i),
                            )),
                      ),
                    ),
                  ),
                ),
            ]),
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Muy suave', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                Text('Máximo', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ]),
            ),
            const SizedBox(height: 16),
            const Text('¿Cómo te sentiste?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (var i = 1; i <= 5; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => setState(() => _satisfaction = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: _satisfaction == i ? AppColors.primary10 : Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _satisfaction == i ? AppColors.primary : Colors.transparent, width: 2),
                    ),
                    child: Column(children: [
                      Text(const ['😣', '😕', '😐', '🙂', '🤩'][i - 1],
                          style: TextStyle(fontSize: _satisfaction == i ? 34 : 28)),
                      Text(const ['Mal', 'Regular', 'Normal', 'Bien', 'Excelente'][i - 1],
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    ]),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            const Text('¿Qué tan fatigado terminas?', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 8),
            _scale(value: _endFatigue, min: 0, onChanged: (v) => setState(() => _endFatigue = v)),
            if (_player?.startFatigueRpe != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Al llegar: ${_player!.startFatigueRpe}',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ),
            const SizedBox(height: 12),
            const Text('Bienestar al terminar', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 6),
            _wellbeingRow(_endWellbeing, (v) => setState(() => _endWellbeing = v)),
            if (_withAssistant) ...[
              const SizedBox(height: 12),
              const Text('Auxiliar (BC3): fatiga y bienestar al terminar',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 6),
              _scale(value: _assistantEndFatigue, min: 0, onChanged: (v) => setState(() => _assistantEndFatigue = v)),
              const SizedBox(height: 6),
              _wellbeingRow(_assistantEndWellbeing, (v) => setState(() => _assistantEndWellbeing = v)),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _comment,
              maxLength: 1000,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: 'Comentario para tu entrenador (opcional): qué salió bien, molestias, dudas…',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: FilledButton(
            onPressed: _uploading ? null : _submitFinish,
            style: FilledButton.styleFrom(
              backgroundColor: _photosMissing || _rpe == null || _satisfaction == null ? AppColors.neutral5 : _done,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            child: const Text('TERMINAR SESIÓN'),
          ),
        ),
      ),
    ]);
  }

  static Color _rpeColor(int v) => v <= 3
      ? const Color(0xFF22C55E)
      : v <= 5
          ? const Color(0xFF84CC16)
          : v <= 7
              ? const Color(0xFFF59E0B)
              : v <= 8
                  ? const Color(0xFFF97316)
                  : const Color(0xFFEF4444);

  static String _fatigueLabel(int v) => v <= 1
      ? 'Descansado'
      : v <= 3
          ? 'Leve'
          : v <= 5
              ? 'Moderada'
              : v <= 7
                  ? 'Alta'
                  : 'Muy alta';

  static String _rpeLabel(int v) => v <= 2
      ? 'Muy suave'
      : v <= 4
          ? 'Suave'
          : v <= 6
              ? 'Moderado'
              : v <= 8
                  ? 'Duro'
                  : 'Máximo';

  // ── Resultado ─────────────────────────────────────────────────────

  Widget _resultView() {
    final r = _result;
    final p = _player;
    final done = r?.sectionsDone ?? _sections.where((s) => s.isDone).length;
    final total = r == null ? _sections.length : r.sectionsDone + r.sectionsSkipped;
    final seconds = r?.durationSeconds ?? p?.elapsedSeconds ?? 0;
    final streak = r?.streak.currentStreak;
    final ratio = total == 0 ? 0.0 : done / total;
    final hits = r?.hits ?? p?.hits ?? 0;
    final hitsThrows = r?.hitsThrows ?? p?.hitsThrows ?? 0;
    final effectiveness = r?.effectiveness ?? (hitsThrows == 0 ? 0.0 : hits * 100 / hitsThrows);
    final blocks = (p?.partDurations ?? const <String, int>{}).entries.where((e) => e.value > 0).toList();
    final title = ratio >= 0.9
        ? '¡Sesión perfecta!'
        : ratio >= 0.6
            ? '¡Buen trabajo!'
            : 'Sesión terminada';

    return LayoutBuilder(builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 40)),
      child: IntrinsicHeight(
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
            _resultTile(Icons.checklist_rounded, '$done/$total', 'tandas', AppColors.accent6),
            const SizedBox(width: 10),
            _resultTile(Icons.bolt_rounded, r == null ? '—' : '+${r.xpEarned}', 'XP', AppColors.accent2),
          ]),
          if (hitsThrows > 0) ...[
            const SizedBox(height: 10),
            Row(children: [
              _resultTile(Icons.gps_fixed_rounded, '$hits/$hitsThrows', 'aciertos', AppColors.accent6),
              const SizedBox(width: 10),
              _resultTile(Icons.percent_rounded, '${effectiveness.round()} %', 'efectividad', AppColors.primary),
            ]),
          ],
          if ((r?.blocks ?? const []).isNotEmpty) ...[
            const SizedBox(height: 12),
            _plannedVsDone(r!),
          ],
          if (blocks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.neutral8),
              ),
              child: Column(children: [
                const Row(children: [
                  Icon(Icons.timer_outlined, size: 16, color: AppColors.primary),
                  SizedBox(width: 6),
                  Text('Tiempo por bloque', style: TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 6),
                for (final e in blocks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(children: [
                      Container(width: 8, height: 8,
                          decoration: BoxDecoration(color: _partColor(e.key), shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(e.key, style: const TextStyle(fontSize: 13))),
                      Text(formatElapsed(e.value),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                    ]),
                  ),
              ]),
            ),
          ],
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
      ),
      ),
    ));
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
