import 'package:get/get.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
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
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';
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

  static Color get _done => AppColors.success;
  static Color get _skip => AppColors.error;
  static Color get _flame => AppColors.streakFlame;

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
      _snack('trainingPlayer.soloPuedesRealizarSesion'.tr);
      return;
    }
    if (p.isScheduled && _fatigue == null) {
      _snack('trainingPlayer.antesEmpezarCuentanosTan'.tr);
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
      _snack('trainingPlayer.sesionEstaPausaReanudala'.tr);
      return;
    }

    int? hits;
    int? used;
    if (done && section.isQuiz) {
      if (widget.coachMode && !section.quizAnswered) {
        _animateTo(Offset.zero);
        _snack('trainingPlayer.cuestionarioLoRespondeAtleta'.tr);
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
        _snack('trainingPlayer.vasMuyRapidoEspera'.trParams({'a': '${formatElapsed(left)}', 'b': '${section.throws}'}));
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
          title: Text(s.codeAndName.$2, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900)),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('sa.aciertos'.tr, style: TextStyle(color: AppColors.textSecondary)),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$hits', style: TextStyle(fontSize: 52, fontWeight: FontWeight.w900, color: reached ? _done : AppColors.textPrimary)),
                  TextSpan(text: 'trainingPlayer.de'.trParams({'a': '$target'}), style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                ]),
              ),
              const SizedBox(height: AppSpace.s8),
              Text('tp.lanzUsados'.trParams({'a': '$used', 'b': '$cap'}) + (pct == null ? '' : ' · $pct %'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
              const SizedBox(height: AppSpace.s16),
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
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                        ),
                        icon: const Icon(Symbols.close_rounded),
                        label: Text('trainingPlayer.fallo'.tr, style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: SizedBox(
                      height: 64,
                      child: FilledButton.icon(
                        onPressed: () => tap(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: _done.withValues(alpha: 0.14),
                          foregroundColor: _done,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
                        ),
                        icon: const Icon(Symbols.check_rounded),
                        label: Text('trainingPlayer.acierto'.tr, style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ])
              else
                Text(
                  reached ? 'trainingPlayer.metaLograda'.tr : 'trainingPlayer.llegasteTopeLanzamientos'.trParams({'a': '$cap'}),
                  style: TextStyle(fontWeight: FontWeight.w800, color: reached ? _done : AppColors.warning),
                ),
            ]),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
            TextButton(
              // Deshace el último lanzamiento.
              onPressed: log.isEmpty || reached ? null : () => setLocal(() => log.removeLast()),
              child: Text('changePassword.deshacer'.tr),
            ),
            AppButton.primary(onPressed: used == 0 ? null : () => Navigator.pop(ctx, (hits, used)), color: _done, child: Text('trainingPlayer.terminar'.tr)),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
          title: Text('trainingPlayer.cuantosAciertos'.trParams({'a': '${s.throws}'}), textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900)),
          content: SizedBox(
            width: 360,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(s.codeAndName.$2, textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary)),
              if (s.hasMinHits) ...[
                const SizedBox(height: AppSpace.s6),
                Text(
                  value >= s.minHits! ? 'trainingPlayer.metaCumplidaMinimo'.trParams({'a': '${s.minHits}'}) : 'trainingPlayer.metaMinimo'.trParams({'a': '${s.minHits}', 'b': '${s.throws}'}),
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: value >= s.minHits! ? _done : AppColors.warning),
                ),
              ],
              const SizedBox(height: AppSpace.s12),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton.filledTonal(tooltip: 'teamTrainingSettings.restar'.tr,
                  onPressed: value > 0 ? () => setLocal(() => value--) : null,
                  icon: const Icon(Symbols.remove_rounded),
                ),
                const SizedBox(width: AppSpace.s12),
                Column(children: [
                  Text('$value', style: TextStyle(fontSize: 46, fontWeight: FontWeight.w900, color: AppColors.primary, height: 1)),
                  Text('$pct %', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                ]),
                const SizedBox(width: AppSpace.s12),
                IconButton.filledTonal(tooltip: 'teamTrainingSettings.sumar'.tr,
                  onPressed: value < s.throws ? () => setLocal(() => value++) : null,
                  icon: const Icon(Symbols.add_rounded),
                ),
              ]),
              const SizedBox(height: AppSpace.s8),
              if (s.throws <= 30)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpace.s6,
                  runSpacing: AppSpace.s6,
                  children: [
                    for (var i = 0; i <= s.throws; i++)
                      InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        onTap: () => setLocal(() => value = i),
                        child: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == value ? AppColors.primaryFill : AppColors.surface,
                            border: Border.all(color: i == value ? AppColors.primaryFill : AppColors.border),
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
                  activeColor: AppColors.primary,
                  onChanged: (v) => setLocal(() => value = v.round()),
                ),
            ]),
          ),
          actionsAlignment: MainAxisAlignment.spaceBetween,
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
            TextButton(onPressed: () => Navigator.pop(ctx, -1), child: Text('trainingPlayer.sinRegistrar'.tr)),
            AppButton.primary(onPressed: () => Navigator.pop(ctx, value), child: Text('comun.guardar'.tr)),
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
      _showToast(_combo >= 10 ? 'trainingPlayer.imparableX'.trParams({'a': '$_combo'}) : 'trainingPlayer.comboX'.trParams({'a': '$_combo'}));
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
            leading: Icon(Symbols.photo_camera_rounded, color: AppColors.primary),
            title: Text('profileImagePicker.tomarFoto'.tr),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: Icon(Symbols.photo_library_rounded, color: AppColors.primary),
            title: Text('profileImagePicker.elegirGaleria'.tr),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null || !mounted) return null;
    try {
      return await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
    } catch (_) {
      _snack('trainingPlayer.noPudoAccederCamara'.tr);
      return null;
    }
  }

  static const _scoreFaces = ['😣', '😕', '😐', '🙂', '🤩'];
  static List<String> get _scoreLabels => ['tp.mal'.tr, 'tp.regular'.tr, 'tp.bien'.tr, 'tp.muyBien'.tr, 'tp.excelente'.tr];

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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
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
            padding: EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s16, AppSpace.s20, AppSpace.s16 + MediaQuery.viewInsetsOf(ctx).bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
                  child: Icon(Symbols.flag_rounded, color: color),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('trainingPlayer.terminaste'.trParams({'a': '${block.name}'}),
                        style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
                    Text('tp.tandas'.trParams({'a': '$done', 'b': '$total'}) + (seconds > 0 ? ' · ${formatElapsed(seconds)}' : ''),
                        style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
                  ]),
                ),
              ]),
              const SizedBox(height: AppSpace.s16),
              Text('tp.queTanDuroBloque'.tr + (rpe == null ? '' : '  $rpe · ${_rpeLabel(rpe!)}'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
              const SizedBox(height: AppSpace.s8),
              _scale(value: rpe, min: 0, onChanged: (v) => setSheet(() => rpe = v)),
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s4),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('trainingPlayer.n0Nada'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  Text('trainingPlayer.n10Maximo'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                ]),
              ),
              const SizedBox(height: AppSpace.s16),
              Text('tp.comoTeSalio'.tr + (score == null ? ' ${'tp.opcionalParen'.tr}' : '  ${_scoreLabels[score! - 1]}'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
              const SizedBox(height: AppSpace.s8),
              Row(children: [
                for (var i = 1; i <= 5; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: i < AppSpace.s4 ? AppSpace.s6 : 0),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        onTap: () => setSheet(() => score = score == i ? null : i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
                          decoration: BoxDecoration(
                            color: score == i ? color.withValues(alpha: 0.14) : AppColors.background,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: score == i ? color : AppColors.border, width: score == i ? 1.6 : 1),
                          ),
                          child: Column(children: [
                            Text(_scoreFaces[i - 1], style: const TextStyle(fontSize: AppType.title)),
                            const SizedBox(height: AppSpace.s2),
                            Text(_scoreLabels[i - 1],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: AppType.caption,
                                    fontWeight: score == i ? FontWeight.w800 : FontWeight.w500,
                                    color: score == i ? AppColors.textPrimary : AppColors.textSecondary)),
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
              const SizedBox(height: AppSpace.s16),
              Row(children: [
                Icon(Symbols.photo_camera_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: AppSpace.s6),
                Expanded(
                  child: Text('trainingPlayer.evidenciaBloqueOpcional'.tr,
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                ),
                if (uploading)
                  SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary)),
              ]),
              const SizedBox(height: AppSpace.s8),
              if (block.photoUrl != null)
                Row(children: [
                  AppImage(
                    source: block.photoUrl!,
                    width: 110,
                    height: 110,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    fallback: Container(
                      width: 110,
                      height: 110,
                      color: AppColors.background,
                      child: Icon(Symbols.broken_image_rounded, color: AppColors.iconMuted),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      TextButton.icon(
                        onPressed: uploading ? null : addPhoto,
                        icon: const Icon(Symbols.refresh_rounded, size: 18),
                        label: Text('profile.cambiarFoto'.tr),
                      ),
                      TextButton.icon(
                        onPressed: uploading ? null : removePhoto,
                        style: TextButton.styleFrom(foregroundColor: AppColors.error),
                        icon: const Icon(Symbols.delete_outline_rounded, size: 18),
                        label: Text('eq.quitar'.tr),
                      ),
                    ]),
                  ),
                ])
              else
                AppButton.secondary(onPressed: uploading ? null : addPhoto, icon: const Icon(Symbols.add_a_photo_rounded), child: Text('trainingPlayer.agregarFotoBloque'.tr)),
              const SizedBox(height: AppSpace.s20),
              SizedBox(
                height: 54,
                child: AppButton.primary(onPressed: rpe == null || saving || uploading ? null : save, child: saving
                      ? const SizedBox(
                          width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : Text(rpe == null ? 'trainingPlayer.eligeTuRpePara'.tr : 'trainingPlayer.guardarContinuar'.tr)),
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
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == i ? _rpeColor(i) : _rpeColor(i).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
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
        'trainingPlayer.terminarSesion'.tr,
        'trainingPlayer.teFaltanEjerciciosGuardaran'.trParams({'a': '${_pending.length}'}),
        'trainingPlayer.terminar'.tr,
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
      _snack((min == 1 ? 'tp.pideFoto' : 'tp.pideFotos').trParams({'a': '$min'}));
      return;
    }
    if (_rpe == null || _satisfaction == null) {
      _snack('trainingPlayer.cuentanosTanDuroFue'.tr);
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
            leading: Icon(Symbols.photo_camera_rounded, color: AppColors.primary),
            title: Text('profileImagePicker.tomarFoto'.tr),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: Icon(Symbols.photo_library_rounded, color: AppColors.primary),
            title: Text('profileImagePicker.elegirGaleria'.tr),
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
      _snack('trainingPlayer.noPudoAccederCamara'.tr);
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('trainingPlayer.seguirEntrenando'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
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
          'trainingPlayer.salirEntrenamiento'.tr,
          'trainingPlayer.tuSesionQuedaCurso'.tr,
          'changePassword.salir'.tr,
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
        margin: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, 0),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Icon(Symbols.sports_rounded, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'tp.modoEntrenador'.trParams({
                'a': (widget.athleteName ?? '').trim().isEmpty ? 'tp.elAtleta'.tr : widget.athleteName!.trim(),
              }),
              style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primary),
            ),
          ),
        ]),
      );

  Widget _loadingView() => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        CircularProgressIndicator(color: AppColors.primary),
        const SizedBox(height: AppSpace.s12),
        Text(_phase == _Phase.finishing ? 'trainingPlayer.guardandoTuSesion'.tr : 'trainingPlayer.preparandoTuEntrenamiento'.tr,
            style: TextStyle(color: AppColors.textSecondary)),
      ]);

  Widget _errorView() => Padding(
        padding: const EdgeInsets.all(AppSpace.s24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Symbols.cloud_off_rounded, size: 40, color: AppColors.primary),
          const SizedBox(height: AppSpace.s8),
          Text(_error ?? 'trainingPlayer.noPudoCargarSesion'.tr, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.s16),
          AppButton.primary(onPressed: _load, child: Text('ic.reintentar'.tr)),
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text('bn.volver'.tr)),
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
      padding: const EdgeInsets.all(AppSpace.s20),
      child: ConstrainedBox(
      constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 40)),
      child: IntrinsicHeight(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(tooltip: 'comun.cerrar'.tr,
              icon: Icon(Symbols.close_rounded, color: AppColors.iconMuted),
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
              child: Icon(Symbols.sports_handball_rounded, size: 64, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: AppSpace.s20),
          Text('tp.sesionDel'.trParams({'a': diaDelServidor(p.dayOfWeek)}) + (p.dayLabel.isEmpty ? '' : ' · ${p.dayLabel}'),
              textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.w900)),
          const SizedBox(height: AppSpace.s4),
          Text('trainingPlayer.semana'.trParams({'a': '${p.macrocycleName}', 'b': '${p.microcycleNumber}'}),
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: AppSpace.s20),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              _introPill(Symbols.checklist_rounded, 'tp.nEjercicios'.trParams({'a': '${p.sections.length}'})),
              if (_estMinutes > 0) _introPill(Symbols.timer_rounded, '~$_estMinutes min'),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          if (p.isDone || _order.length < 2)
            for (final e in parts.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 10, height: 10,
                      decoration: BoxDecoration(color: _partColor(e.key), shape: BoxShape.circle)),
                  const SizedBox(width: AppSpace.s8),
                  Text('trainingPlayer.ejercicios'.trParams({'a': '${e.key}', 'b': '${e.value}'}), style: const TextStyle(fontSize: AppType.bodySm)),
                ]),
              )
          else
            _orderEditor(p, parts),
          const SizedBox(height: AppSpace.s12),
          // Reglas del equipo: ubicación, fotos y ritmo.
          if (p.rules.requireLocation)
            _ruleLine(Symbols.location_on_rounded,
                (p.rules.venueName ?? '').isEmpty
                    ? 'tp.verificaEscenario'.tr
                    : 'tp.verificaEn'.trParams({'a': p.rules.venueName!})),
          if (p.rules.requirePhotos)
            _ruleLine(Symbols.photo_camera_rounded,
                (p.rules.minPhotos == 1 ? 'tp.subirFoto' : 'tp.subirFotos').trParams({'a': '${p.rules.minPhotos}'})),
          if (p.rules.enforcePace && (p.rules.secondsPerBall ?? 0) > 0)
            _ruleLine(Symbols.speed_rounded,
                'trainingPlayer.ritmoSPorBola'.trParams({'a': '${p.rules.secondsPerBall!.toStringAsFixed(1)}'})),
          if (!p.isToday && p.isScheduled)
            Container(
              margin: const EdgeInsets.only(top: AppSpace.s8),
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(children: [
                Icon(Symbols.event_busy_rounded, color: AppColors.warning),
                SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text('trainingPlayer.estaSesionNoEs'.tr,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          if (p.isScheduled && p.isToday && p.sections.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            // RPE de fatiga al iniciar: cómo llega el atleta a la sesión.
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: _fatigue == null ? AppColors.warning.withValues(alpha: 0.5) : AppColors.border),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Icon(Symbols.battery_charging_full_rounded, color: AppColors.primary, size: 20),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(
                      _fatigue == null
                          ? 'trainingPlayer.tanFatigadoLlegas'.tr
                          : 'trainingPlayer.fatigaLlegar'.trParams({'a': '$_fatigue', 'b': '${_fatigueLabel(_fatigue!)}'}),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body),
                    ),
                  ),
                ]),
                const SizedBox(height: AppSpace.s8),
                _scale(value: _fatigue, min: 0, onChanged: (v) => setState(() => _fatigue = v)),
                Padding(
                  padding: EdgeInsets.only(top: AppSpace.s4),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('trainingPlayer.n0Descansado'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                    Text('trainingPlayer.n10Agotado'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  ]),
                ),
                const SizedBox(height: AppSpace.s12),
                Text('trainingPlayer.bienestarSuenoAnimo'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                const SizedBox(height: AppSpace.s6),
                _wellbeingRow(_wellbeing, (v) => setState(() => _wellbeing = v)),
                if (p.askAssistant) ...[
                  const Divider(height: 22),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _withAssistant,
                    onChanged: (v) => setState(() => _withAssistant = v),
                    title: Text('trainingPlayer.registrarTambienAuxiliarBc3'.tr,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                  ),
                  if (_withAssistant) ...[
                    Text('trainingPlayer.fatigaAuxiliar'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    const SizedBox(height: AppSpace.s6),
                    _scale(value: _assistantFatigue, min: 0, onChanged: (v) => setState(() => _assistantFatigue = v)),
                    const SizedBox(height: AppSpace.s8),
                    Text('trainingPlayer.bienestarAuxiliar'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                    const SizedBox(height: AppSpace.s6),
                    _wellbeingRow(_assistantWellbeing, (v) => setState(() => _assistantWellbeing = v)),
                  ],
                ],
              ]),
            ),
          ],
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(children: [
              Icon(Symbols.swipe_rounded, color: AppColors.primary),
              SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  'trainingPlayer.deslizaDerechaCuandoCompletes'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.primary),
                ),
              ),
            ]),
          ),
          const Spacer(),
          SizedBox(
            height: 58,
            child: AppButton.primary(onPressed: _busy || p.sections.isEmpty || (!p.isToday && p.isScheduled) || (p.isScheduled && _fatigue == null)
                  ? null
                  : _start, child: _busy
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                  : Text(p.sections.isEmpty
                      ? 'trainingPlayer.sesionSinEjercicios'.tr
                      : (!p.isToday && p.isScheduled)
                          ? 'trainingPlayer.disponibleDiaSesion'.tr
                          : (p.isScheduled && _fatigue == null)
                              ? 'trainingPlayer.indicaTuFatigaPara'.tr
                              : p.inProgress
                              ? 'trainingPlayer.continuar'.tr
                              : 'trainingPlayer.comenzar'.tr)),
          ),
        ],
      ),
      ),
      ),
    ));
  }

  Widget _ruleLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: AppType.bodySm))),
        ]),
      );

  Widget _introPill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: AppColors.border)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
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
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s16),
      child: Column(
        children: [
          // Barra superior: salir, avance y cronómetro.
          Row(children: [
            IconButton(tooltip: 'comun.cerrar'.tr,
              icon: Icon(Symbols.close_rounded, color: AppColors.iconMuted),
              onPressed: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: progress),
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 14,
                    backgroundColor: AppColors.surfaceVariant,
                    valueColor: AlwaysStoppedAnimation(AppColors.primary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Symbols.timer_rounded, size: 16, color: AppColors.primary),
                const SizedBox(width: AppSpace.s4),
                Text(formatElapsed(_elapsed),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
              ]),
            ),
            IconButton(
              tooltip: (_player?.isPaused ?? false) ? 'trainingPlayer.reanudar'.tr : 'trainingPlayer.pausar'.tr,
              onPressed: _busy ? null : _togglePause,
              icon: Icon((_player?.isPaused ?? false) ? Symbols.play_arrow_rounded : Symbols.pause_rounded,
                  color: AppColors.primary),
            ),
            PopupMenuButton<String>(
              icon: Icon(Symbols.more_vert_rounded, color: AppColors.iconMuted),
              onSelected: (v) {
                if (v == 'finish') _finish(early: true);
                if (v == 'order') _showOrderSheet();
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'order', child: Text('trainingPlayer.cambiarOrdenBloques'.tr)),
                PopupMenuItem(value: 'finish', child: Text('trainingPlayer.terminarSesionAhora'.tr)),
              ],
            ),
          ]),
          if (_player?.isPaused ?? false) _pausedBanner(),
          const SizedBox(height: AppSpace.s6),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('trainingPlayer.ejercicio'.trParams({'a': '${math.min(_answered + 1, total)}', 'b': '$total'}),
                style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            if (_combo >= 2)
              Row(children: [
                Icon(Symbols.local_fire_department_rounded, fill: 1, size: 18, color: _flame),
                Text(' x$_combo', style: TextStyle(fontWeight: FontWeight.w900, color: _flame)),
              ]),
          ]),
          const SizedBox(height: AppSpace.s8),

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
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
                          decoration: BoxDecoration(color: _flame, borderRadius: BorderRadius.circular(AppRadius.xl),
                              boxShadow: [BoxShadow(color: _flame.withValues(alpha: 0.4), blurRadius: 14)]),
                          child: Text(_toast!,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: AppType.bodyLg)),
                        ),
                      ),
                    ),
                ],
              );
            }),
          ),
          const SizedBox(height: AppSpace.s12),

          // Botones (alternativa al deslizamiento).
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _roundButton(
                icon: Symbols.undo_rounded,
                color: AppColors.iconMuted,
                size: 48,
                tooltip: 'changePassword.deshacer'.tr,
                onTap: _history.isEmpty ? null : _undo,
              ),
              const SizedBox(width: AppSpace.s20),
              _roundButton(
                icon: Symbols.close_rounded,
                color: _skip,
                size: 70,
                tooltip: 'trainingPlayer.noHice'.tr,
                onTap: current == null ? null : () => _swipe(false, MediaQuery.of(context).size.width),
              ),
              const SizedBox(width: AppSpace.s20),
              _roundButton(
                icon: Symbols.check_rounded,
                color: _done,
                size: 70,
                tooltip: 'trainingPlayer.hice'.tr,
                onTap: current == null ? null : () => _swipe(true, MediaQuery.of(context).size.width),
              ),
              const SizedBox(width: AppSpace.s20),
              const SizedBox(width: AppSpace.s48),
            ],
          ),
          const SizedBox(height: AppSpace.s6),
          Text('trainingPlayer.noHiceHice'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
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
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color: right > 0
                ? _done.withValues(alpha: right)
                : left > 0
                    ? _skip.withValues(alpha: left)
                    : AppColors.surfaceVariant,
            width: 3,
          ),
          boxShadow: AppShadow.lg,
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpace.s20),
              child: Column(
                children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
                      child: Text(s.partName,
                          style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
                    ),
                    const Spacer(),
                    if (s.hasSets)
                      Text(s.setLabel,
                          style: TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                  ]),
                  const SizedBox(height: AppSpace.s8),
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
                  const SizedBox(height: AppSpace.s8),
                  Text.rich(
                    TextSpan(children: [
                      if (code != null)
                        TextSpan(text: '$code · ', style: TextStyle(color: color)),
                      TextSpan(text: name),
                    ]),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, height: 1.15),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  // Durante la tanda sí se ve cuántos lanzamientos hacer (y su duración aproximada).
                  Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('${s.throws}',
                        style: TextStyle(fontSize: 54, fontWeight: FontWeight.w900, color: color, height: 1)),
                    const SizedBox(width: AppSpace.s6),
                    Padding(
                      padding: EdgeInsets.only(bottom: AppSpace.s8),
                      child: Text('lanzamientos', style: TextStyle(fontSize: AppType.body, color: AppColors.textSecondary)),
                    ),
                  ]),
                  if (s.hasSets) ...[
                    const SizedBox(height: AppSpace.s8),
                    _setDots(s, color),
                  ],
                  if (s.isOpenGoal || s.hasMinHits) ...[
                    const SizedBox(height: AppSpace.s8),
                    Center(child: _goalChip(s)),
                  ],
                  if (_estSeconds(s) > 0) ...[
                    const SizedBox(height: AppSpace.s4),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(Symbols.timer_rounded, size: 16, color: AppColors.textSecondary),
                      const SizedBox(width: AppSpace.s4),
                      Text('trainingPlayer.min'.trParams({'a': '${formatElapsed(_estSeconds(s))}'}),
                          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                    ]),
                  ],
                  const SizedBox(height: AppSpace.s12),
                  // Contra quién y a qué distancia lanza.
                  _targetBox(s, color),
                  // Resto del montaje: modalidad, cajón, color y manos.
                  if (!_setupWithoutDistance(s).isEmpty) ...[
                    const SizedBox(height: AppSpace.s8),
                    Center(child: SectionSetupChips(setup: _setupWithoutDistance(s), throws: s.throws, dense: false)),
                  ],
                  const Spacer(),
                  if ((s.observation ?? '').isNotEmpty &&
                      s.observation != 'Diagonal propia' &&
                      s.observation != 'Con oponente' &&
                      s.observation != 'Con oponente a 3 m')
                    Text(s.observation!, textAlign: TextAlign.center,
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  if (!preview && s.minSeconds > 0) ...[
                    const SizedBox(height: AppSpace.s8),
                    _paceChip(s),
                  ],
                ],
              ),
            ),
            // Sellos "HECHO" / "NO".
            if (right > 0)
              Positioned(top: 28, left: 22, child: _stamp('trainingPlayer.hecho'.tr, _done, -0.25, right)),
            if (left > 0)
              Positioned(top: 28, right: 22, child: _stamp('trainingPlayer.noHice2'.tr, _skip, 0.25, left)),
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
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: () => onChanged(i),
              child: Container(
                padding: const EdgeInsets.all(AppSpace.s6),
                decoration: BoxDecoration(
                  color: value == i ? AppColors.primary10 : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.md),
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
          margin: const EdgeInsets.only(bottom: AppSpace.s8),
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Symbols.warning_amber_rounded, color: AppColors.warning, size: 20),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                'tp.bloqueRezagado'.trParams({
                  'a': lagging.name,
                  'b': '${lagging.weekPercent.round()}',
                  'c': lagging.incompleteSessions > 0
                      ? ' (${(lagging.incompleteSessions == 1 ? 'tp.sesionIncompleta' : 'tp.sesionesIncompletas').trParams({'a': '${lagging.incompleteSessions}'})})'
                      : '',
                }),
                style: TextStyle(fontSize: AppType.label, color: AppColors.warning, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ),
      Row(children: [
        Expanded(child: Text('trainingPlayer.ordenHoy'.tr, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body))),
        TextButton.icon(
          onPressed: _shuffleOrder,
          icon: const Icon(Symbols.casino_rounded, size: 18),
          label: Text('trainingPlayer.aleatorio'.tr),
        ),
      ]),
      Text('trainingPlayer.cadaBloqueEsIndependiente'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s6),
      for (var i = 0; i < _order.length; i++)
        Container(
          margin: const EdgeInsets.only(top: AppSpace.s6),
          padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s4, AppSpace.s4, AppSpace.s4),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border(left: BorderSide(color: _partColor(names[_order[i]] ?? ''), width: 4)),
          ),
          child: Row(children: [
            Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w900, color: AppColors.textSecondary)),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(names[_order[i]] ?? 'st.bloque'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
                Text(
                  started.contains(_order[i])
                      ? 'trainingPlayer.yaEmpezo'.tr
                      : 'tp.nEjercicios'.trParams({'a': '${counts[names[_order[i]]] ?? 0}'}) +
                          (lagging?.partId == _order[i] ? ' · ${'tp.prioridad'.tr}' : ''),
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                ),
              ]),
            ),
            IconButton(tooltip: 'profileVerification.subir'.tr,
              visualDensity: VisualDensity.compact,
              onPressed: i == 0 || started.contains(_order[i]) ? null : () => _move(i, i - 1),
              icon: const Icon(Symbols.keyboard_arrow_up_rounded),
            ),
            IconButton(tooltip: 'trainingPlayer.bajar'.tr,
              visualDensity: VisualDensity.compact,
              onPressed: i == _order.length - 1 || started.contains(_order[i]) ? null : () => _move(i, i + 1),
              icon: const Icon(Symbols.keyboard_arrow_down_rounded),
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
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s16),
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
        margin: const EdgeInsets.only(top: AppSpace.s8),
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.infoBg, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Row(children: [
          Icon(Symbols.pause_circle_rounded, fill: 1, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'trainingPlayer.pausaPausasTiempoNo'.trParams({'a': '${formatElapsed(_player?.pausedSeconds ?? 0)}'}),
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.primary, fontWeight: FontWeight.w700),
            ),
          ),
          AppButton.primary(onPressed: _busy ? null : _togglePause, child: Text('trainingPlayer.reanudar'.tr)),
        ]),
      );

  /// Planificado vs. ejecutado por bloque.
  Widget _plannedVsDone(TrainingFinishResult r) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(Symbols.fact_check_rounded, size: 16, color: AppColors.primary),
            const SizedBox(width: AppSpace.s6),
            Expanded(child: Text('trainingPlayer.planificadoVsEjecutado'.tr, style: TextStyle(fontWeight: FontWeight.w800))),
            if (r.pausedSeconds > 0)
              Text('trainingPlayer.pausa'.trParams({'a': '${formatElapsed(r.pausedSeconds)}'}),
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
          for (final b in r.blocks) ...[
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              Expanded(child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm))),
              Text('trainingPlayer.lanz'.trParams({'a': '${b.throwsDone}', 'b': '${b.throwsPlanned}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
            const SizedBox(height: AppSpace.s4),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: LinearProgressIndicator(
                value: (b.donePercent / 100).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: AppColors.surfaceVariant,
                valueColor: AlwaysStoppedAnimation(_partColor(b.name)),
              ),
            ),
            if (b.effectiveness != null || b.goalSets > 0)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s2),
                child: Text(
                  [
                    if (b.effectiveness != null) 'tp.aciertosPct'.trParams({'a': '${b.effectiveness}'}),
                    if (b.goalSets > 0) 'trainingPlayer.meta'.trParams({'a': '${b.goalSetsMet}', 'b': '${b.goalSets}'}),
                  ].join(' · '),
                  style: TextStyle(
                    fontSize: AppType.caption,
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
        ? 'tp.soloAciertos'.trParams({'a': '${s.targetHits}', 'b': '${s.cap}'})
        : 'trainingPlayer.metaAciertos'.trParams({'a': '${s.minHits}', 'b': '${s.throws}'});
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
      decoration: BoxDecoration(color: _done.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Symbols.flag_rounded, size: 15, color: _done),
        const SizedBox(width: AppSpace.s4),
        Text(text, style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w800, color: _done)),
      ]),
    );
  }

  /// Avance de las tandas del ejercicio: hechas, no hechas, la actual y las que faltan.
  Widget _setDots(TrainingSection s, Color color) {
    final sets = _sections.where((x) => x.setGroupId != null && x.setGroupId == s.setGroupId).toList()
      ..sort((a, b) => (a.setIndex ?? 0).compareTo(b.setIndex ?? 0));
    if (sets.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
      child: Row(children: [
        for (var i = 0; i < sets.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.s4),
          Expanded(
            child: Container(
              height: 7,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.xs),
                color: sets[i].id == s.id
                    ? color.withValues(alpha: 0.45)
                    : sets[i].isDone
                        ? color
                        : sets[i].isPending
                            ? AppColors.surfaceVariant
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
    final color = AppColors.chart4;
    final right = preview ? 0.0 : (_drag.dx / 120).clamp(0.0, 1.0);
    final answered = s.quizAnswered;
    final pct = s.quizPercent;
    return AspectRatio(
      aspectRatio: 0.78,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: right > 0 ? _done.withValues(alpha: right) : AppColors.border, width: 3),
          boxShadow: AppShadow.lg,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s20),
          child: Column(children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.xl)),
                child: Text('trainingPlayer.bloqueTeorico'.tr, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
              ),
              const Spacer(),
            ]),
            const Spacer(),
            Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [AppColors.chart4Fill, AppColors.chart3Fill]),
              ),
              child: Icon(answered ? Symbols.task_alt_rounded : Symbols.menu_book_rounded, size: 52, color: AppColors.white),
            ),
            const SizedBox(height: AppSpace.s16),
            Text(s.quizTitle ?? s.partName,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, height: 1.15)),
            const SizedBox(height: AppSpace.s8),
            Text(
              answered
                  ? (s.quizStatus == 'pending_review'
                      ? 'trainingPlayer.enviadoTuEntrenadorCalificara'.tr
                      : 'tp.respondidoPct'.trParams({'a': '${pct?.round() ?? 0}'}))
                  : 'tp.cuestionarioWB'.tr + ((s.observation ?? '').isEmpty ? '' : ' · ${s.observation}'),
              textAlign: TextAlign.center,
              style: TextStyle(color: answered ? AppColors.success : AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            if (!preview)
              SizedBox(
                width: double.infinity,
                height: 50,
                child: answered
                    ? AppButton.secondary(onPressed: () => _openQuiz(s), icon: const Icon(Symbols.fact_check_rounded), child: Text('trainingPlayer.verMisRespuestas'.tr))
                    : AppButton.primary(onPressed: () => _openQuiz(s), icon: const Icon(Symbols.play_arrow_rounded), color: color, child: Text('trainingPlayer.responderCuestionario'.tr, style: TextStyle(fontWeight: FontWeight.w800))),
              ),
            if (!preview && answered)
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s8),
                child: Text('trainingPlayer.deslizaDerechaParaContinuar'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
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
        ? 'tp.diagonal'.trParams({'a': SectionSetup.metersLabel(s.setup.diagonalMeters!)})
        : s.setup.distanceText;
    if (distance == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Symbols.straighten_rounded, color: color, size: 20),
        const SizedBox(width: AppSpace.s6),
        Text(distance, style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body, color: color)),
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
      padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s8, AppSpace.s12, AppSpace.s8),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(ready ? Symbols.check_circle_rounded : Symbols.hourglass_bottom_rounded, fill: ready ? 1 : 0, size: 16, color: color),
          const SizedBox(width: AppSpace.s6),
          Text(
            ready ? 'trainingPlayer.ritmoCumplidoYaPuedes'.tr : 'trainingPlayer.ritmoFaltan'.trParams({'a': '${formatElapsed(left)}'}),
            style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: AppType.bodySm,
                fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ]),
        const SizedBox(height: AppSpace.s6),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(
            value: progress.clamp(0.0, 1.0),
            minHeight: 5,
            backgroundColor: AppColors.surfaceVariant,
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
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 3),
              borderRadius: BorderRadius.circular(AppRadius.md),
              color: AppColors.surface,
            ),
            child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: AppType.title)),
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
        color: enabled ? AppColors.surface : AppColors.background,
        shape: CircleBorder(side: BorderSide(color: enabled ? color.withValues(alpha: 0.35) : AppColors.border, width: 2)),
        elevation: enabled ? 3 : 0,
        shadowColor: color.withValues(alpha: 0.3),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.48, color: enabled ? color : AppColors.iconMuted),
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
        padding: const EdgeInsets.fromLTRB(AppSpace.s8, AppSpace.s8, AppSpace.s8, 0),
        child: Row(children: [
          IconButton(tooltip: 'comun.cerrar'.tr,
            icon: Icon(Symbols.close_rounded, color: AppColors.iconMuted),
            onPressed: () => Navigator.maybePop(context),
          ),
          Expanded(
            child: Text('trainingPlayer.cierreSesion'.tr, style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
          ),
          if (_pending.isNotEmpty)
            TextButton.icon(
              onPressed: () => setState(() => _phase = _Phase.playing),
              icon: const Icon(Symbols.arrow_back_rounded, size: 18),
              label: Text('trainingPlayer.ejercicios2'.tr),
            ),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s8, AppSpace.s20, AppSpace.s20),
          children: [
            // Resumen rápido.
            Row(children: [
              _resultTile(Symbols.check_circle_rounded, '$done/${_sections.length}', 'tandas', AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              _resultTile(Symbols.gps_fixed_rounded,
                  hitsThrows == 0 ? '—' : '${p.hits}/$hitsThrows', 'aciertos', AppColors.chart3),
              const SizedBox(width: AppSpace.s8),
              _resultTile(Symbols.percent_rounded,
                  hitsThrows == 0 ? '—' : '${(p.hits * 100 / hitsThrows).round()} %', 'efectividad', AppColors.primary),
            ]),
            const SizedBox(height: AppSpace.s20),

            // Fotos de evidencia.
            Row(children: [
              Icon(Symbols.photo_camera_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text('trainingPlayer.evidencias'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                decoration: BoxDecoration(
                  color: rules.requirePhotos
                      ? (_photosMissing ? AppColors.warningBg : AppColors.successBg)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Text(
                  rules.requirePhotos ? 'trainingPlayer.obligatorio'.trParams({'a': '$_photoCount', 'b': '${rules.minPhotos}'}) : 'trainingPlayer.opcional'.tr,
                  style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: FontWeight.w700,
                    color: rules.requirePhotos
                        ? (_photosMissing ? AppColors.warning : AppColors.success)
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ]),
            const SizedBox(height: AppSpace.s8),
            Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
              for (final photo in p.photos)
                Stack(children: [
                  AppImage(
                    source: photo.url,
                    width: 96,
                    height: 96,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    fallback: Container(
                      width: 96,
                      height: 96,
                      color: AppColors.background,
                      child: Icon(Symbols.broken_image_rounded, color: AppColors.iconMuted),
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
                        child: Padding(
                          padding: EdgeInsets.all(AppSpace.s4),
                          child: Icon(Symbols.close_rounded, size: 16, color: Colors.white, semanticLabel: 'trainingPlayer.quitarFoto'.tr),
                        ),
                      ),
                    ),
                  ),
                ]),
              if (_photoCount < 4)
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: canAdd ? _addPhoto : null,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: AppColors.primary10,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                    ),
                    child: _uploading
                        ? const Center(
                            child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)))
                        : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Symbols.add_a_photo_rounded, color: AppColors.primary),
                            SizedBox(height: AppSpace.s4),
                            Text('eq.agregar'.tr, style: TextStyle(fontSize: AppType.label, color: AppColors.primary, fontWeight: FontWeight.w700)),
                          ]),
                  ),
                ),
            ]),
            const SizedBox(height: AppSpace.s24),

            // RPE y foto de cada bloque.
            if ((p.blocks).isNotEmpty) ...[
              Row(children: [
                Icon(Symbols.view_agenda_rounded, color: AppColors.primary, size: 20),
                SizedBox(width: AppSpace.s8),
                Text('trainingPlayer.bloques'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: AppSpace.s8),
              for (final b in p.blocks)
                if (_sections.any((s) => s.partId == b.id))
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.s8),
                    child: Material(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        onTap: () => _closeBlock(b),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: b.rpe == null ? AppColors.warning.withValues(alpha: 0.5) : AppColors.border),
                          ),
                          child: Row(children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(color: _partColor(b.name), shape: BoxShape.circle),
                            ),
                            const SizedBox(width: AppSpace.s8),
                            Expanded(
                              child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            if (b.photoUrl != null) ...[
                              Icon(Symbols.photo_rounded, size: 18, color: AppColors.primary),
                              const SizedBox(width: AppSpace.s8),
                            ],
                            if (b.rpe != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
                                decoration: BoxDecoration(
                                  color: _rpeColor(b.rpe!).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(AppRadius.md),
                                ),
                                child: Text('trainingPlayer.rpe'.trParams({'a': '${b.rpe}'}),
                                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.label, color: _rpeColor(b.rpe!))),
                              )
                            else
                              Text('trainingPlayer.registrarRpe'.tr,
                                  style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w800, fontSize: AppType.label)),
                            const SizedBox(width: AppSpace.s4),
                            Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
                          ]),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: AppSpace.s16),
            ],

            // Retroalimentación del atleta.
            Row(children: [
              Icon(Symbols.forum_rounded, color: AppColors.primary, size: 20),
              SizedBox(width: AppSpace.s8),
              Text('trainingPlayer.comoTeFue'.tr, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: AppSpace.s12),
            Text('tp.esfuerzoPercibido'.tr + (_rpe == null ? '' : ': $_rpe · ${_rpeLabel(_rpe!)}'),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              for (var i = 1; i <= 10; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: () => setState(() => _rpe = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _rpe == i ? _rpeColor(i) : _rpeColor(i).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(AppRadius.md),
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
            Padding(
              padding: EdgeInsets.only(top: AppSpace.s4),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('trainingPlayer.muySuave'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                Text('trainingPlayer.maximo'.tr, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ),
            const SizedBox(height: AppSpace.s16),
            Text('trainingPlayer.comoTeSentiste'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
            const SizedBox(height: AppSpace.s8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              for (var i = 1; i <= 5; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  onTap: () => setState(() => _satisfaction = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
                    decoration: BoxDecoration(
                      color: _satisfaction == i ? AppColors.primary10 : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: _satisfaction == i ? AppColors.primary : Colors.transparent, width: 2),
                    ),
                    child: Column(children: [
                      Text(const ['😣', '😕', '😐', '🙂', '🤩'][i - 1],
                          style: TextStyle(fontSize: _satisfaction == i ? 34 : 28)),
                      Text(['tp.mal'.tr, 'tp.regular'.tr, 'tp.normal'.tr, 'tp.bien'.tr, 'tp.excelente'.tr][i - 1],
                          style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                    ]),
                  ),
                ),
            ]),
            const SizedBox(height: AppSpace.s16),
            Text('trainingPlayer.tanFatigadoTerminas'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
            const SizedBox(height: AppSpace.s8),
            _scale(value: _endFatigue, min: 0, onChanged: (v) => setState(() => _endFatigue = v)),
            if (_player?.startFatigueRpe != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s4),
                child: Text('trainingPlayer.llegar'.trParams({'a': '${_player!.startFatigueRpe}'}),
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ),
            const SizedBox(height: AppSpace.s12),
            Text('trainingPlayer.bienestarTerminar'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
            const SizedBox(height: AppSpace.s6),
            _wellbeingRow(_endWellbeing, (v) => setState(() => _endWellbeing = v)),
            if (_withAssistant) ...[
              const SizedBox(height: AppSpace.s12),
              Text('trainingPlayer.auxiliarBc3FatigaBienestar'.tr,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
              const SizedBox(height: AppSpace.s6),
              _scale(value: _assistantEndFatigue, min: 0, onChanged: (v) => setState(() => _assistantEndFatigue = v)),
              const SizedBox(height: AppSpace.s6),
              _wellbeingRow(_assistantEndWellbeing, (v) => setState(() => _assistantEndWellbeing = v)),
            ],
            const SizedBox(height: AppSpace.s16),
            TextField(
              controller: _comment,
              maxLength: 1000,
              minLines: 2,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: 'trainingPlayer.comentarioParaTuEntrenador'.tr,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s16),
        child: SizedBox(
          height: 56,
          width: double.infinity,
          child: AppButton.primary(onPressed: _uploading ? null : _submitFinish, color: _photosMissing || _rpe == null || _satisfaction == null ? AppColors.iconMuted : AppColors.primaryFill, child: Text('trainingPlayer.terminarSesion2'.tr)),
        ),
      ),
    ]);
  }

  static Color _rpeColor(int v) => v <= 3
      ? AppColors.success
      : v <= 5
          ? AppColors.success
          : v <= 7
              ? AppColors.warning
              : v <= 8
                  ? AppColors.warning
                  : AppColors.error;

  static String _fatigueLabel(int v) => (v <= 1
          ? 'tp.fatDescansado'
          : v <= 3
              ? 'tp.fatLeve'
              : v <= 5
                  ? 'tp.fatModerada'
                  : v <= 7
                      ? 'tp.fatAlta'
                      : 'tp.fatMuyAlta')
      .tr;

  static String _rpeLabel(int v) => (v <= 2
          ? 'trainingPlayer.muySuave'
          : v <= 4
              ? 'tp.rpeSuave'
              : v <= 6
                  ? 'tp.rpeModerado'
                  : v <= 8
                      ? 'tp.rpeDuro'
                      : 'trainingPlayer.maximo')
      .tr;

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
        ? 'trainingPlayer.sesionPerfecta'.tr
        : ratio >= 0.6
            ? 'trainingPlayer.buenTrabajo'.tr
            : 'trainingPlayer.sesionTerminada'.tr;

    return LayoutBuilder(builder: (context, box) => SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpace.s20),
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
              Icon(ratio >= 0.6 ? Symbols.emoji_events_rounded : Symbols.check_circle_rounded,
                  size: 92, color: ratio >= 0.6 ? AppColors.chart5 : _done),
            ]),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppType.headlineLg, fontWeight: FontWeight.w900)),
          const SizedBox(height: AppSpace.s6),
          Text('trainingPlayer.ejerciciosCompletados'.trParams({'a': '$done', 'b': '$total'}),
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.body)),
          const SizedBox(height: AppSpace.s24),
          Row(children: [
            _resultTile(Symbols.timer_rounded, formatElapsed(seconds), 'tiempo', AppColors.primary),
            const SizedBox(width: AppSpace.s8),
            _resultTile(Symbols.checklist_rounded, '$done/$total', 'tandas', AppColors.chart3),
            const SizedBox(width: AppSpace.s8),
            _resultTile(Symbols.bolt_rounded, r == null ? '—' : '+${r.xpEarned}', 'XP', AppColors.chart5),
          ]),
          if (hitsThrows > 0) ...[
            const SizedBox(height: AppSpace.s8),
            Row(children: [
              _resultTile(Symbols.gps_fixed_rounded, '$hits/$hitsThrows', 'aciertos', AppColors.chart3),
              const SizedBox(width: AppSpace.s8),
              _resultTile(Symbols.percent_rounded, '${effectiveness.round()} %', 'efectividad', AppColors.primary),
            ]),
          ],
          if ((r?.blocks ?? const []).isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            _plannedVsDone(r!),
          ],
          if (blocks.isNotEmpty) ...[
            const SizedBox(height: AppSpace.s12),
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(children: [
                Row(children: [
                  Icon(Symbols.timer_rounded, size: 16, color: AppColors.primary),
                  SizedBox(width: AppSpace.s6),
                  Text('trainingPlayer.tiempoPorBloque'.tr, style: TextStyle(fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: AppSpace.s6),
                for (final e in blocks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
                    child: Row(children: [
                      Container(width: 8, height: 8,
                          decoration: BoxDecoration(color: _partColor(e.key), shape: BoxShape.circle)),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(child: Text(e.key, style: const TextStyle(fontSize: AppType.bodySm))),
                      Text(formatElapsed(e.value),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()])),
                    ]),
                  ),
              ]),
            ),
          ],
          if (streak != null) ...[
            const SizedBox(height: AppSpace.s16),
            Container(
              padding: const EdgeInsets.all(AppSpace.s16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [AppColors.ratingFill, _flame]),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Row(children: [
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: math.max(0, streak - 1), end: streak),
                  duration: const Duration(milliseconds: 900),
                  builder: (_, v, __) => Text('$v',
                      style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: AppSpace.s6),
                const Icon(Symbols.local_fire_department_rounded, fill: 1, color: Colors.white, size: 34),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text(
                    streak == 1
                        ? 'trainingPlayer.empezasteTuRachaVuelve'.tr
                        : 'trainingPlayer.rachaSesionesNoRompas'.trParams({'a': '$streak'}),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
            ),
          ],
          const Spacer(),
          SizedBox(
            height: 56,
            child: AppButton.primary(onPressed: () => Navigator.of(context).pop(true), child: Text('rc.continuar'.tr)),
          ),
        ],
      ),
      ),
      ),
    ));
  }

  Widget _resultTile(IconData icon, String value, String label, Color color) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s12, horizontal: AppSpace.s8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: color.withValues(alpha: 0.35), width: 2),
          ),
          child: Column(children: [
            Icon(icon, color: color),
            const SizedBox(height: AppSpace.s6),
            FittedBox(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: AppType.title))),
            Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
        ),
      );

  static Color _partColor(String part) {
    final p = part.toLowerCase();
    if (p.contains('propul')) return AppColors.primary;
    if (p.contains('saremas')) return AppColors.chart3;
    if (p.contains('2x1')) return AppColors.chart2;
    if (p.contains('escen')) return AppColors.chart5;
    return AppColors.primary;
  }
}
