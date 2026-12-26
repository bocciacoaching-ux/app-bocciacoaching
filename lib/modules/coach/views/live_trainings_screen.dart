import 'package:get/get.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import 'package:provider/provider.dart';

import '../../../data/providers/team_provider.dart';
import '../widgets/live_training_widgets.dart';
import 'intensity_calibration_screen.dart';
import 'live_training_screen.dart';
import 'training_session_detail_screen.dart' show openSessionDetail;
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Tablero "En vivo" del entrenador: solo las sesiones de hoy, con
/// el avance de cada uno actualizándose solo. En pantallas grandes se pueden
/// seguir varias sesiones a la vez, lado a lado (hasta 3).
class LiveTrainingsScreen extends StatefulWidget {
  /// Sesión que se abre al entrar (p. ej. desde la notificación).
  final String? focusSessionId;

  const LiveTrainingsScreen({super.key, this.focusSessionId});

  @override
  State<LiveTrainingsScreen> createState() => _LiveTrainingsScreenState();
}

enum _Filter { all, live, scheduled, finished }

class _LiveTrainingsScreenState extends State<LiveTrainingsScreen> with WidgetsBindingObserver {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _service = LiveTrainingService.instance;

  List<LiveTrainingSummary>? _items;
  String? _error;
  bool _loading = false;
  Timer? _poll;
  Timer? _tick;
  DateTime _now = DateTime.now();
  _Filter _filter = _Filter.all;

  /// Sesiones fijadas en el panel de seguimiento (pantallas grandes).
  final List<String> _pinned = [];

  /// Ancho desde el que se muestran tablero + paneles de seguimiento.
  static const double _splitBreakpoint = 1000;

  @override
  void initState() {
    super.initState();
    if (widget.focusSessionId != null) _pinned.add(widget.focusSessionId!);
    WidgetsBinding.instance.addObserver(this);
    _load();
    _schedule(LiveTrainingService.pollEvery);
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && (_items?.any((x) => x.live) ?? false)) setState(() => _now = DateTime.now());
    });
  }

  Duration _interval = LiveTrainingService.pollEvery;

  /// Sondeo rápido si alguien entrena; lento si no. Se detiene en segundo plano.
  void _schedule(Duration every) {
    if (_poll != null && _interval == every) return;
    _poll?.cancel();
    _interval = every;
    _poll = Timer.periodic(every, (_) => _load(silent: true));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load(silent: true);
      _schedule(_interval);
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _poll?.cancel();
      _poll = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (_loading) return;
    _loading = true;
    if (!silent && mounted) setState(() => _error = null);
    final r = await _service.board();
    _loading = false;
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _items = r.data;
        _error = null;
      } else if (_items == null || !silent) {
        _error = r.error;
      }
      _now = DateTime.now();
    });
    if (r.ok) {
      _schedule(r.data!.any((x) => x.live) ? LiveTrainingService.pollEvery : LiveTrainingService.pollIdle);
    }
  }

  int _maxPinned(double width) => width >= 1500 ? 3 : (width >= 1180 ? 2 : 1);

  void _togglePin(String id, double width) {
    setState(() {
      if (_pinned.remove(id)) return;
      final max = _maxPinned(width);
      if (_pinned.length >= max) _pinned.removeAt(0);
      _pinned.add(id);
    });
  }

  void _openSingle(LiveTrainingSummary s) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LiveTrainingScreen(sessionId: s.id, athleteName: s.athleteName),
    ));
  }

  List<LiveTrainingSummary> get _filtered {
    final list = _items ?? const [];
    return switch (_filter) {
      _Filter.all => list,
      _Filter.live => list.where((x) => x.state == LiveState.inProgress).toList(),
      _Filter.scheduled => list.where((x) => x.state == LiveState.scheduled).toList(),
      _Filter.finished => list.where((x) => x.state == LiveState.finished).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final live = _items?.where((x) => x.live).length ?? 0;
    return AppScaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.enVivo),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        leading: AppScaffold.usesPersistentDrawer(context)
            ? null
            : (Navigator.of(context).canPop()
                ? IconButton(tooltip: 'bn.volver'.tr,
                    icon: Icon(Symbols.arrow_back_rounded, color: AppColors.textSecondary),
                    onPressed: () => Navigator.of(context).pop(),
                  )
                : IconButton(tooltip: 'athletes.abrirMenu'.tr,
                    icon: Icon(Symbols.menu_rounded, color: AppColors.textSecondary),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  )),
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          if (live > 0) ...[LivePulse(size: 8), const SizedBox(width: AppSpace.s6)],
          // En móvil no entra junto a las acciones: «En vivo», como en el menú.
          Flexible(
            child: Text(
              MediaQuery.sizeOf(context).width < 600 ? 'menu.enVivo'.tr : 'liveTrainings.entrenamientosVivo'.tr,
              style: AppTextStyles.titleLarge,
            ),
          ),
        ]),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'liveTrainings.calibracionIntensidadEquipo'.tr,
            onPressed: () {
              final team = context.read<TeamProvider>().selectedTeam;
              final id = team?.teamId;
              if (id == null || id.isEmpty) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('liveTrainings.seleccionaEquipoParaVer'.tr)));
                return;
              }
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => IntensityCalibrationScreen.team(teamId: id, title: team?.nameTeam),
              ));
            },
            icon: Icon(Symbols.speed_rounded, color: AppColors.iconMuted),
          ),
          IconButton(
            tooltip: 'ticketDetail.actualizar'.tr,
            onPressed: _loading ? null : _load,
            icon: Icon(Symbols.refresh_rounded, color: AppColors.iconMuted),
          ),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      body: LayoutBuilder(builder: (context, c) {
        final split = c.maxWidth >= _splitBreakpoint;
        if (!split) return _board(c.maxWidth, split: false);

        // Pantalla grande: tablero a la izquierda y las sesiones fijadas a la derecha.
        final maxPinned = _maxPinned(c.maxWidth);
        while (_pinned.length > maxPinned) {
          _pinned.removeAt(0);
        }
        final boardWidth = (c.maxWidth * 0.3).clamp(330.0, 400.0);
        return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(width: boardWidth, child: _board(boardWidth, split: true)),
          VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
          Expanded(child: _followArea(maxPinned)),
        ]);
      }),
    );
  }

  // ── Tablero ────────────────────────────────────────────────────────

  Widget _board(double width, {required bool split}) {
    final items = _items;
    if (items == null) {
      return Center(
        child: _error == null
            ? CircularProgressIndicator(color: AppColors.primary)
            : _empty(Symbols.cloud_off_rounded, 'liveTrainings.noPudimosCargar'.tr, _error!,
                action: AppButton.secondary(onPressed: _load, child: Text('ic.reintentar'.tr))),
      );
    }

    final list = _filtered;
    final columns = split ? 1 : (width >= 760 ? 2 : 1);
    final cardWidth = (width - 32 - (columns - 1) * 12) / columns;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s24),
        children: [
          _summary(items),
          const SizedBox(height: AppSpace.s12),
          _filters(items),
          const SizedBox(height: AppSpace.s12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.s8),
              child: Text(_error!, style: TextStyle(color: AppColors.warning, fontSize: AppType.label)),
            ),
          if (items.isEmpty)
            _empty(Symbols.sports_handball_rounded, 'liveTrainings.noHaySesionesHoy'.tr,
                'liveTrainings.aquiAparecenSoloSesiones'.tr)
          else if (list.isEmpty)
            _empty(Symbols.filter_alt_off_rounded, 'liveTrainings.nadaConEsteFiltro'.tr, 'liveTrainings.pruebaConOtroFiltro'.tr)
          else
            Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s12, children: [
              for (final s in list)
                SizedBox(
                  width: cardWidth,
                  child: LiveTrainingCard(
                    s: s,
                    now: _now,
                    selected: split && _pinned.contains(s.id),
                    onTap: () => split ? _togglePin(s.id, MediaQuery.sizeOf(context).width) : _openSingle(s),
                    onConduct: s.state == LiveState.finished
                        ? null
                        : () async {
                            await openCoachConducted(context, sessionId: s.id, athleteName: s.athleteName);
                            if (mounted) _load(silent: true);
                          },
                    trailing: split
                        ? Icon(_pinned.contains(s.id) ? Symbols.push_pin_rounded : Symbols.push_pin_rounded, fill: _pinned.contains(s.id) ? 1 : 0,
                            size: 18, color: _pinned.contains(s.id) ? AppColors.primary : AppColors.iconMuted)
                        : Icon(Symbols.chevron_right_rounded, color: AppColors.iconMuted),
                  ),
                ),
            ]),
        ],
      ),
    );
  }

  Widget _summary(List<LiveTrainingSummary> items) {
    final live = items.where((x) => x.state == LiveState.inProgress).length;
    final scheduled = items.where((x) => x.state == LiveState.scheduled).length;
    final finished = items.where((x) => x.state == LiveState.finished).length;
    final idle = items.where((x) => x.idle).length;
    Widget tile(String value, String label, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8, horizontal: AppSpace.s8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(children: [
              Text(value, style: TextStyle(fontSize: AppType.title, fontWeight: FontWeight.w900, color: color)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppType.caption)),
            ]),
          ),
        );
    return Column(children: [
      Row(children: [
        tile('$live', 'entrenando', AppColors.inProgress),
        const SizedBox(width: AppSpace.s8),
        tile('$scheduled', 'liveTrainings.sinIniciar'.tr, AppColors.iconMuted),
        const SizedBox(width: AppSpace.s8),
        tile('$finished', 'terminaron', AppColors.primary),
      ]),
      if (idle > 0) ...[
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(children: [
            Icon(Symbols.hourglass_bottom_rounded, size: 16, color: AppColors.warning),
            const SizedBox(width: AppSpace.s6),
            Expanded(
              child: Text(
                  idle == 1 ? 'liveTrainings.n1AtletaNoRegistra'.tr : 'liveTrainings.atletasNoRegistranNada'.trParams({'a': '$idle'}),
                  style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.warning)),
            ),
          ]),
        ),
      ],
    ]);
  }

  Widget _filters(List<LiveTrainingSummary> items) {
    int count(LiveState s) => items.where((x) => x.state == s).length;
    final options = [
      (_Filter.all, 'tk.filTodos'.tr, items.length),
      (_Filter.live, 'menu.enVivo'.tr, count(LiveState.inProgress)),
      (_Filter.scheduled, 'liveTrainings.sinIniciar2'.tr, count(LiveState.scheduled)),
      (_Filter.finished, 'lt.terminados'.tr, count(LiveState.finished)),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s6),
            child: ChoiceChip(
              label: Text('${o.$2} (${o.$3})'),
              selected: _filter == o.$1,
              onSelected: (_) => setState(() => _filter = o.$1),
              selectedColor: AppColors.primary10,
              labelStyle: TextStyle(
                fontSize: AppType.label,
                fontWeight: _filter == o.$1 ? FontWeight.w800 : FontWeight.w500,
                color: _filter == o.$1 ? AppColors.primary : AppColors.textSecondary,
              ),
              side: BorderSide(color: _filter == o.$1 ? AppColors.primary : AppColors.border),
              showCheckmark: false,
            ),
          ),
      ]),
    );
  }

  // ── Paneles de seguimiento ─────────────────────────────────────────

  Widget _followArea(int maxPinned) {
    if (_pinned.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: _empty(
            Symbols.view_column_rounded,
            'liveTrainings.sigueVariosEntrenamientosVez'.tr,
            (maxPinned == 1 ? 'lt.fijar1' : 'lt.fijarN').trParams({'a': '$maxPinned'}),
          ),
        ),
      );
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final (i, id) in _pinned.indexed) ...[
        if (i > 0) VerticalDivider(width: 1, thickness: 1, color: AppColors.border),
        Expanded(
          child: ColoredBox(
            color: AppColors.background,
            child: LiveTrainingPanel(
              key: ValueKey(id),
              sessionId: id,
              onClose: () => setState(() => _pinned.remove(id)),
              onOpenDetail: () => openSessionDetail(context, id),
            ),
          ),
        ),
      ],
    ]);
  }

  Widget _empty(IconData icon, String title, String text, {Widget? action}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s40, horizontal: AppSpace.s16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 44, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
          const SizedBox(height: AppSpace.s4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
          if (action != null) ...[const SizedBox(height: AppSpace.s12), action],
        ]),
      );
}
