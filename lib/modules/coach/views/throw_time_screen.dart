import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';

import '../../../core/services/micro_plan_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/throw_time.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/macrocycle_style.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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

List<String> get _phaseNames => ['tt.acomodarseBox'.tr, 'tt.gesto'.tr, 'tt.recogerBola'.tr];
List<String> get _phaseShort => ['tt.acomodarse'.tr, 'tt.gesto'.tr, 'tt.recoger'.tr];
const _phaseIcons = [Symbols.accessible_forward_rounded, Symbols.sports_baseball_rounded, Symbols.back_hand_rounded];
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text('throwTime.bola'.trParams({'a': '${ball + 1}', 'b': '${_phaseNames[phase]}'})),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
          decoration: InputDecoration(
            labelText: 'throwTime.segundos'.tr,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('comun.cancelar'.tr)),
          AppButton.primary(onPressed: () => Navigator.pop(ctx, double.tryParse(ctrl.text.replaceAll(',', '.'))), child: Text('comun.guardar'.tr)),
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
      showMacroSnack(context, 'throwTime.registraMenos3Bolas'.tr, error: true);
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
    showMacroSnack(context, r.error ?? r.message ?? 'tt.pruebaGuardada'.tr, error: r.error != null);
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
    showMacroSnack(context, r.error ?? r.message ?? 'throwTime.sesionGuardada'.tr, error: r.error != null);
  }

  // ══════════════════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final name = _data?.athleteName.isNotEmpty == true ? _data!.athleteName : (widget.athleteName ?? 'bc.atleta'.tr);
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('athleteProfile.calculoVpm'.tr, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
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
                        subtitle: 'throwTime.pruebaTiempo10Bolas'.tr,
                        icon: Symbols.timer_rounded,
                        chips: [
                          MacroHeaderChip(
                            icon: Symbols.av_timer_rounded,
                            label: _data?.secondsPerBall == null
                                ? 'throwTime.sinPrueba'.tr
                                : 'throwTime.sPorBola'.trParams({'a': '${_data!.secondsPerBall!.toStringAsFixed(1)}'}),
                          ),
                          if (_data != null)
                            MacroHeaderChip(icon: Symbols.speed_rounded, label: 'throwTime.vpmBase'.trParams({'a': '${_data!.baseVpm}'})),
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
          Icon(Symbols.av_timer_rounded, color: AppColors.primary),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(live ? 'throwTime.tiempoPorBolaPrueba'.tr : 'microPlanner.tiempoPorBola'.tr,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
          ),
          if (!live && last?.date != null)
            Text(MacroStyle.dateYear(last!.date!), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s12),
        if (total == 0)
          Text('throwTime.aunNoHayPrueba'.tr,
              style: TextStyle(color: AppColors.textSecondary))
        else ...[
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(total.toStringAsFixed(1),
                style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: AppColors.primary, height: 1)),
            Padding(
              padding: EdgeInsets.only(left: AppSpace.s6, bottom: AppSpace.s4),
              child: Text('throwTime.segundosPorBola'.tr, style: TextStyle(color: AppColors.textSecondary)),
            ),
            const Spacer(),
            if (live) Text('throwTime.bolas'.trParams({'a': '${done.length}', 'b': '$_balls'}), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
          const SizedBox(height: AppSpace.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.sm),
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
      buttonLabel = 'tt.completa'.tr;
    } else if (!_running) {
      buttonLabel = 'tt.iniciarBola'.trParams({'a': '${_ball + 1}'});
    } else {
      buttonLabel = _phase < 2 ? 'tt.listoA'.trParams({'a': _phaseShort[_phase + 1]}) : 'tt.bolaRecogida'.tr;
    }

    return MacroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        MacroSectionTitle(title: 'microPlanner.prueba10Bolas'.tr, icon: Symbols.timer_rounded),
        Text(
          'throwTime.tocaBotonEmpezarAcomodarse'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s16),
        // Cronómetro
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: (_running ? color : AppColors.iconMuted).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: (_running ? color : AppColors.border).withValues(alpha: 0.5)),
          ),
          child: Column(children: [
            Text(
              _finished ? 'throwTime.listo'.tr : 'throwTime.bola2'.trParams({'a': '${_ball + 1}', 'b': '$_balls', 'c': '${_phaseNames[_phase]}'}),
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
              child: AppButton.primary(onPressed: _finished ? null : _tap, icon: Icon(_running ? Symbols.flag_rounded : Symbols.play_arrow_rounded, size: 28), color: _running ? color : AppColors.primary, child: Text(buttonLabel, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold))),
            ),
            const SizedBox(height: AppSpace.s8),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (_running)
                TextButton.icon(onPressed: _pause, icon: const Icon(Symbols.pause_rounded), label: Text('trainingPlayer.pausar'.tr)),
              TextButton.icon(
                onPressed: _redoBall,
                icon: const Icon(Symbols.replay_rounded),
                label: Text('throwTime.repetirBola'.trParams({'a': '${_ball + 1}'})),
              ),
              TextButton.icon(
                onPressed: _resetAll,
                icon: const Icon(Symbols.restart_alt_rounded),
                label: Text('throwTime.reiniciar'.tr),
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
          title: Text('throwTime.actualizarVpmBaseCon'.tr, style: TextStyle(fontSize: AppType.bodySm)),
        ),
        AppButton.primary(onPressed: _saving || _done.length < 3 ? null : _saveTest, icon: _saving
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Symbols.save_rounded), child: Text('throwTime.guardarPruebaBolas'.trParams({'a': '${_done.length}'}))),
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
        SizedBox(width: 44, child: Text('throwTime.bola3'.tr, style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
        for (var p = 0; p < 3; p++) head(_phaseShort[p], color: _phaseColors[p]),
        head('st.total'.tr),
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
          IconButton(tooltip: 'teamTrainingSettings.restar'.tr,
            onPressed: value - step < 0 ? null : () => onChanged(value - step),
            icon: const Icon(Symbols.remove_circle_rounded),
          ),
          SizedBox(
            width: 64,
            child: Text('$value $unit', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          IconButton(tooltip: 'teamTrainingSettings.sumar'.tr,
            onPressed: () => onChanged(value + step),
            icon: const Icon(Symbols.add_circle_rounded),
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
        MacroSectionTitle(title: 'throwTime.sesionReferenciaAtleta'.tr, icon: Symbols.schedule_rounded),
        Text(
          'throwTime.fisicaGeneralTeoricaPsicologica'.tr,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppSpace.s8),
        field('microPlanner.duracionSesion'.tr, 'min', Symbols.schedule_rounded, _session, (v) => set(() => _session = v.clamp(15, 480))),
        const Divider(height: 12),
        field('throwTime.preparacionFisicaGeneral'.tr, 'min', Symbols.fitness_center_rounded, _physical, (v) => set(() => _physical = v)),
        field('throwTime.preparacionTeorica'.tr, 'min', Symbols.menu_book_rounded, _theory, (v) => set(() => _theory = v)),
        field('throwTime.preparacionPsicologica'.tr, 'min', Symbols.psychology_rounded, _psychology, (v) => set(() => _psychology = v)),
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              'throwTime.minutosParaLanzarMin'.trParams({'a': '${throwMinutes < 0 ? 0 : throwMinutes}'}),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpace.s4),
            Text(
              spb == null
                  ? 'throwTime.hazPrueba10Bolas'.tr
                  : 'throwTime.min60SPor'.trParams({'a': '$throwMinutes', 'b': '${spb.toStringAsFixed(1)}'}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
            if (vpm != null) ...[
              const SizedBox(height: AppSpace.s6),
              Text('throwTime.vpmLanzamientos'.trParams({'a': '$vpm'}),
                  style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: AppColors.primary)),
            ],
            if (throwMinutes <= 0)
              Text('throwTime.minutosFisicaTeoricaPsicologica'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.error)),
          ]),
        ),
        const SizedBox(height: AppSpace.s12),
        AppButton.primary(onPressed: _saving || throwMinutes <= 0 || !_sessionDirty ? null : _saveSession, icon: const Icon(Symbols.save_rounded), child: Text(_data?.secondsPerBall == null ? 'throwTime.guardarSesion'.tr : 'throwTime.guardarSesionActualizarVpm'.tr)),
        if (_data != null) ...[
          const SizedBox(height: AppSpace.s8),
          Text('throwTime.vpmBaseActual'.trParams({'a': '${_data!.baseVpm}', 'b': '${_data!.baseSource}'}),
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
        MacroSectionTitle(title: 'throwTime.pruebasAnteriores'.tr, icon: Symbols.history_rounded),
        for (final t in history)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Symbols.timer_rounded, color: AppColors.primary),
            title: Text('throwTime.sPorBolaBolas'.trParams({'a': '${t.secondsPerBall.toStringAsFixed(1)}', 'b': '${t.throws.length}'})),
            subtitle: Text(
              '${t.date == null ? '' : MacroStyle.dateYear(t.date!)} · '
              'tt.promedios'.trParams({
                'a': t.setupAverage.toStringAsFixed(1),
                'b': t.gestureAverage.toStringAsFixed(1),
                'c': t.collectAverage.toStringAsFixed(1),
              }),
            ),
          ),
      ]),
    );
  }
}
