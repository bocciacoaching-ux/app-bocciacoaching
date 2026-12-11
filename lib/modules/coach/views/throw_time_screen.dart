import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/throw_time.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';

/// Cálculo del VPM de un atleta con la prueba de tiempo de 10 bolas.
///
/// Cada bola se cronometra en tres momentos: acomodarse en el box, hacer el
/// gesto y recoger la bola. El promedio de las 10 es lo que tarda el atleta en
/// una bola; con la sesión de referencia del atleta:
///   VPM = (sesión − física general − teórica − psicológica) × 60 ÷ s por bola.
class ThrowTimeScreen extends StatefulWidget {
  final String athleteId;
  final String? athleteName;

  const ThrowTimeScreen({super.key, required this.athleteId, this.athleteName});

  @override
  State<ThrowTimeScreen> createState() => _ThrowTimeScreenState();
}

const _phaseNames = ['Acomodarse en el box', 'Gesto', 'Recoger la bola'];
const _phaseShort = ['Acomodarse', 'Gesto', 'Recoger'];
const _phaseIcons = [Icons.accessible_forward_rounded, Icons.sports_baseball_rounded, Icons.back_hand_outlined];
List<Color> get _phaseColors => [AppColors.chart1, AppColors.chart3, AppColors.chart4];

class _ThrowTimeScreenState extends State<ThrowTimeScreen> {
  static const _balls = 10;
  final _service = MicroPlanService.instance;

  AthleteThrowTime? _data;
  String? _error;
  bool _loading = true;
  bool _saving = false;

  // ── Prueba en curso ──
  final List<ThrowTime> _throws = List.generate(_balls, (_) => ThrowTime());
  final Stopwatch _sw = Stopwatch();
  Timer? _ticker;
  int _ball = 0;
  int _phase = 0;
  bool _applyToVpm = true;

  // ── Sesión de referencia ──
  int _session = 120;
  int _physical = 0;
  int _theory = 0;
  int _psychology = 0;
  bool _sessionDirty = false;

  bool get _running => _sw.isRunning;
  bool get _finished => _throws.every((t) => t.isComplete);
  List<ThrowTime> get _done => _throws.where((t) => t.isComplete).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await _service.throwTime(widget.athleteId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = r.error;
      if (r.data != null) _setData(r.data!);
    });
  }

  void _setData(AthleteThrowTime d) {
    _data = d;
    _session = d.sessionMinutes > 0 ? d.sessionMinutes : 120;
    _physical = d.physicalMinutes;
    _theory = d.theoryMinutes;
    _psychology = d.psychologyMinutes;
    _sessionDirty = false;
  }

  // ══════════════════════════════════════════════════════════════════
  // CRONÓMETRO
  // ══════════════════════════════════════════════════════════════════

  /// Toque principal: inicia la bola o cierra el momento actual y pasa al siguiente.
  void _tap() {
    HapticFeedback.selectionClick();
    if (_finished) return;
    if (!_running) {
      _sw
        ..reset()
        ..start();
      _ticker ??= Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (mounted) setState(() {});
      });
      setState(() {});
      return;
    }
    final seconds = _sw.elapsedMilliseconds / 1000.0;
    final t = _throws[_ball];
    switch (_phase) {
      case 0:
        t.setup = seconds;
      case 1:
        t.gesture = seconds;
      default:
        t.collect = seconds;
    }
    _sw.reset();
    if (_phase < 2) {
      _phase++;
    } else {
      _phase = 0;
      _ball = _throws.indexWhere((x) => !x.isComplete);
      if (_ball < 0) {
        _ball = _balls - 1;
        _sw.stop();
        _ticker?.cancel();
        _ticker = null;
        HapticFeedback.mediumImpact();
      }
    }
    setState(() {});
  }

  void _pause() {
    _sw
      ..stop()
      ..reset();
    _ticker?.cancel();
    _ticker = null;
    setState(() {});
  }

  /// Repite la bola actual desde "acomodarse".
  void _redoBall() {
    _pause();
    setState(() {
      _throws[_ball] = ThrowTime();
      _phase = 0;
    });
  }

  void _resetAll() {
    _pause();
    setState(() {
      for (var i = 0; i < _balls; i++) {
        _throws[i] = ThrowTime();
      }
      _ball = 0;
      _phase = 0;
    });
  }

  Future<void> _editCell(int ball, int phase) async {
    final t = _throws[ball];
    final current = [t.setup, t.gesture, t.collect][phase];
    final ctrl = TextEditingController(text: current > 0 ? current.toStringAsFixed(1) : '');
    final value = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Bola ${ball + 1} · ${_phaseNames[phase]}'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(
            labelText: 'Segundos',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.replaceAll(',', '.'))),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (value == null || value < 0) return;
    setState(() {
      switch (phase) {
        case 0:
          t.setup = value;
        case 1:
          t.gesture = value;
        default:
          t.collect = value;
      }
    });
  }

  Future<void> _saveTest() async {
    final done = _done;
    if (done.length < 3) {
      showMacroSnack(context, 'Registra al menos 3 bolas completas (la prueba es de 10).', error: true);
      return;
    }
    setState(() => _saving = true);
    final r = await _service.saveThrowTimeTest(widget.athleteId, done, applyToVpm: _applyToVpm);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.data != null) {
        _setData(r.data!);
        for (var i = 0; i < _balls; i++) {
          _throws[i] = ThrowTime();
        }
        _ball = 0;
        _phase = 0;
      }
    });
    showMacroSnack(context, r.error ?? r.message ?? 'Prueba guardada', error: r.error != null);
  }

  Future<void> _saveSession() async {
    setState(() => _saving = true);
    final r = await _service.saveSessionReference(
      widget.athleteId,
      sessionMinutes: _session,
      physicalMinutes: _physical,
      theoryMinutes: _theory,
      psychologyMinutes: _psychology,
    );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (r.data != null) _setData(r.data!);
    });
    showMacroSnack(context, r.error ?? r.message ?? 'Sesión guardada', error: r.error != null);
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final name = _data?.athleteName.isNotEmpty == true ? _data!.athleteName : (widget.athleteName ?? 'Atleta');
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Text('Cálculo del VPM', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(AppSpace.s16),
                children: [
                  ResponsiveUtils.constrainedContainer(
                    maxWidth: 820,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      MacroHeader(
                        title: name,
                        subtitle: 'Prueba de tiempo de 10 bolas → tiempo por bola → VPM',
                        icon: Icons.timer_outlined,
                        chips: [
                          MacroHeaderChip(
                            icon: Icons.av_timer_rounded,
                            label: _data?.secondsPerBall == null
                                ? 'Sin prueba'
                                : '${_data!.secondsPerBall!.toStringAsFixed(1)} s por bola',
                          ),
                          if (_data != null)
                            MacroHeaderChip(icon: Icons.speed_rounded, label: 'VPM base ${_data!.baseVpm}'),
                        ],
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: AppSpace.s12),
                        Text(_error!, style: TextStyle(color: AppColors.error)),
                      ],
                      const SizedBox(height: AppSpace.s16),
                      _resultCard(),
                      const SizedBox(height: AppSpace.s16),
                      _testCard(),
                      const SizedBox(height: AppSpace.s16),
                      _sessionCard(),
                      if ((_data?.history ?? const []).isNotEmpty) ...[
                        const SizedBox(height: AppSpace.s16),
                        _historyCard(),
                      ],
                      const SizedBox(height: AppSpace.s24),
                    ]),
                  ),
                ],
              ),
            ),
    );
  }

  // ── Resultado (tiempo por bola) ───────────────────────────────────

  Widget _resultCard() {
    final done = _done;
    final live = done.isNotEmpty;
    double avg(double Function(ThrowTime) f) => done.isEmpty ? 0 : done.map(f).reduce((a, b) => a + b) / done.length;
    final last = _data?.lastTest;
    final setup = live ? avg((t) => t.setup) : (last?.setupAverage ?? 0);
    final gesture = live ? avg((t) => t.gesture) : (last?.gestureAverage ?? 0);
    final collect = live ? avg((t) => t.collect) : (last?.collectAverage ?? 0);
    final total = setup + gesture + collect;

    return MacroCard(
      accent: AppColors.primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.av_timer_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(live ? 'Tiempo por bola (prueba en curso)' : 'Tiempo por bola',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
          ),
          if (!live && last?.date != null)
            Text(MacroStyle.dateYear(last!.date!), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s12),
        if (total == 0)
          Text('Aún no hay prueba. Cronometra 10 bolas abajo para calcular el VPM del atleta.',
              style: TextStyle(color: AppColors.textSecondary))
        else ...[
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(total.toStringAsFixed(1),
                style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: AppColors.primary, height: 1)),
            Padding(
              padding: EdgeInsets.only(left: AppSpace.s6, bottom: AppSpace.s4),
              child: Text('segundos por bola', style: TextStyle(color: AppColors.textSecondary)),
            ),
            const Spacer(),
            if (live) Text('${done.length} de $_balls bolas', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
          const SizedBox(height: AppSpace.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(children: [
              for (final (i, v) in [setup, gesture, collect].indexed)
                if (v > 0)
                  Expanded(
                    flex: (v * 100).round().clamp(1, 100000),
                    child: Container(height: 12, color: _phaseColors[i]),
                  ),
            ]),
          ),
          const SizedBox(height: AppSpace.s8),
          Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
            for (final (i, v) in [setup, gesture, collect].indexed)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: _phaseColors[i], shape: BoxShape.circle)),
                const SizedBox(width: AppSpace.s4),
                Text('${_phaseShort[i]} ${v.toStringAsFixed(1)} s', style: const TextStyle(fontSize: AppType.label)),
              ]),
          ]),
        ],
      ]),
    );
  }

  // ── Prueba de 10 bolas ────────────────────────────────────────────

  Widget _testCard() {
    final elapsed = _sw.elapsedMilliseconds / 1000.0;
    final color = _phaseColors[_phase];
    final String buttonLabel;
    if (_finished) {
      buttonLabel = 'Prueba completa';
    } else if (!_running) {
      buttonLabel = 'Iniciar bola ${_ball + 1}';
    } else {
      buttonLabel = _phase < 2 ? 'Listo → ${_phaseShort[_phase + 1]}' : 'Bola recogida';
    }

    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MacroSectionTitle(title: 'Prueba de 10 bolas', icon: Icons.timer_outlined),
        Text(
          'Toca el botón al empezar a acomodarse, al terminar de acomodarse (empieza el gesto), al soltar la bola '
          '(empieza la recogida) y cuando la bola está de vuelta. Puedes corregir cualquier tiempo tocándolo.',
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s16),
        // Cronómetro
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: (_running ? color : AppColors.iconMuted).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: (_running ? color : AppColors.border).withValues(alpha: 0.5)),
          ),
          child: Column(children: [
            Text(
              _finished ? '¡Listo!' : 'Bola ${_ball + 1} de $_balls · ${_phaseNames[_phase]}',
              style: TextStyle(fontWeight: FontWeight.w700, color: _running ? color : AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s6),
            Text(
              _running ? elapsed.toStringAsFixed(1) : '0.0',
              style: TextStyle(
                fontSize: 56,
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: _running ? color : AppColors.textSecondary,
                height: 1.1,
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var p = 0; p < 3; p++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
                  child: Icon(_phaseIcons[p],
                      size: 20, color: p == _phase && _running ? _phaseColors[p] : AppColors.border),
                ),
            ]),
            const SizedBox(height: AppSpace.s12),
            SizedBox(
              width: double.infinity,
              height: 64,
              child: FilledButton.icon(
                onPressed: _finished ? null : _tap,
                style: FilledButton.styleFrom(
                  backgroundColor: _running ? color : AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: Icon(_running ? Icons.flag_rounded : Icons.play_arrow_rounded, size: 28),
                label: Text(buttonLabel, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (_running)
                TextButton.icon(onPressed: _pause, icon: const Icon(Icons.pause_rounded), label: const Text('Pausar')),
              TextButton.icon(
                onPressed: _redoBall,
                icon: const Icon(Icons.replay_rounded),
                label: Text('Repetir bola ${_ball + 1}'),
              ),
              TextButton.icon(
                onPressed: _resetAll,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Reiniciar'),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: AppSpace.s12),
        _table(),
        const SizedBox(height: AppSpace.s12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _applyToVpm,
          onChanged: (v) => setState(() => _applyToVpm = v),
          title: const Text('Actualizar el VPM base con este resultado', style: TextStyle(fontSize: AppType.bodySm)),
        ),
        FilledButton.icon(
          onPressed: _saving || _done.length < 3 ? null : _saveTest,
          icon: _saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.save_outlined),
          label: Text('Guardar prueba (${_done.length} bolas)'),
        ),
      ]),
    );
  }

  Widget _table() {
    Widget head(String t, {Color? color}) => Expanded(
          child: Text(t,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: color ?? AppColors.textSecondary)),
        );
    return Column(children: [
      Row(children: [
        SizedBox(width: 44, child: Text('Bola', style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
        for (var p = 0; p < 3; p++) head(_phaseShort[p], color: _phaseColors[p]),
        head('Total'),
      ]),
      const Divider(height: 12),
      for (var b = 0; b < _balls; b++)
        Container(
          color: b == _ball && !_finished ? AppColors.primary10 : null,
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s2),
          child: Row(children: [
            SizedBox(width: 44, child: Text('${b + 1}', style: const TextStyle(fontWeight: FontWeight.w600))),
            for (var p = 0; p < 3; p++)
              Expanded(
                child: InkWell(
                  onTap: _running ? null : () => _editCell(b, p),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                    child: Text(
                      () {
                        final v = [_throws[b].setup, _throws[b].gesture, _throws[b].collect][p];
                        return v > 0 ? v.toStringAsFixed(1) : '—';
                      }(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: AppType.bodySm),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Text(
                _throws[b].total > 0 ? _throws[b].total.toStringAsFixed(1) : '—',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.bodySm,
                  fontWeight: FontWeight.bold,
                  color: _throws[b].isComplete ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ),
          ]),
        ),
    ]);
  }

  // ── Sesión de referencia y VPM ────────────────────────────────────

  Widget _sessionCard() {
    final spb = _done.length >= 3
        ? _done.map((t) => t.total).reduce((a, b) => a + b) / _done.length
        : _data?.secondsPerBall;
    final throwMinutes = _session - _physical - _theory - _psychology;
    final vpm = AthleteThrowTime.vpmFor(spb, _session, _physical, _theory, _psychology);

    Widget field(String label, String unit, IconData icon, int value, ValueChanged<int> onChanged, {int step = 5}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
        child: Row(children: [
          Icon(icon, size: 18, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(label, style: const TextStyle(fontSize: AppType.bodySm))),
          IconButton(tooltip: 'Restar',
            visualDensity: VisualDensity.compact,
            onPressed: value - step < 0 ? null : () => onChanged(value - step),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 64,
            child: Text('$value $unit', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          IconButton(tooltip: 'Sumar',
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged(value + step),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ]),
      );
    }

    void set(void Function() f) => setState(() {
          f();
          _sessionDirty = true;
        });

    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MacroSectionTitle(title: 'Sesión de referencia del atleta', icon: Icons.schedule_rounded),
        Text(
          'Física general, teórica y psicológica se planifican en minutos; el resto de la sesión es para lanzar.',
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        field('Duración de la sesión', 'min', Icons.schedule_rounded, _session, (v) => set(() => _session = v.clamp(15, 480))),
        const Divider(height: 12),
        field('Preparación física general', 'min', Icons.fitness_center_rounded, _physical, (v) => set(() => _physical = v)),
        field('Preparación teórica', 'min', Icons.menu_book_outlined, _theory, (v) => set(() => _theory = v)),
        field('Preparación psicológica', 'min', Icons.psychology_outlined, _psychology, (v) => set(() => _psychology = v)),
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'Minutos para lanzar: ${throwMinutes < 0 ? 0 : throwMinutes} min',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpace.s4),
            Text(
              spb == null
                  ? 'Haz la prueba de 10 bolas para calcular el VPM.'
                  : '$throwMinutes min × 60 ÷ ${spb.toStringAsFixed(1)} s por bola',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
            if (vpm != null) ...[
              const SizedBox(height: AppSpace.s6),
              Text('VPM = $vpm lanzamientos',
                  style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: AppColors.primary)),
            ],
            if (throwMinutes <= 0)
              Text('Los minutos de física, teórica y psicológica no pueden ocupar toda la sesión.',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.error)),
          ]),
        ),
        const SizedBox(height: AppSpace.s12),
        FilledButton.icon(
          onPressed: _saving || throwMinutes <= 0 || !_sessionDirty ? null : _saveSession,
          icon: const Icon(Icons.save_outlined),
          label: Text(_data?.secondsPerBall == null ? 'Guardar sesión' : 'Guardar sesión y actualizar VPM'),
        ),
        if (_data != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('VPM base actual: ${_data!.baseVpm} · ${_data!.baseSource}',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
      ]),
    );
  }

  // ── Historial ─────────────────────────────────────────────────────

  Widget _historyCard() {
    final history = _data!.history;
    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const MacroSectionTitle(title: 'Pruebas anteriores', icon: Icons.history_rounded),
        for (final t in history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Icons.timer_outlined, color: AppColors.primary),
            title: Text('${t.secondsPerBall.toStringAsFixed(1)} s por bola · ${t.throws.length} bolas'),
            subtitle: Text(
              '${t.date == null ? '' : MacroStyle.dateYear(t.date!)} · '
              'acomodarse ${t.setupAverage.toStringAsFixed(1)} s · gesto ${t.gestureAverage.toStringAsFixed(1)} s · '
              'recoger ${t.collectAverage.toStringAsFixed(1)} s',
            ),
          ),
      ]),
    );
  }
}
