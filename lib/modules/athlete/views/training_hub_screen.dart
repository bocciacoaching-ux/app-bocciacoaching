import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/services/athlete_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/athlete_training.dart';
import '../../../data/models/microcycle.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../coach/widgets/macrocycle_style.dart';
import 'training_player_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/i18n/i18n_dates.dart';

/// "Entrenar": racha, nivel y la sesión de hoy del deportista. Desde aquí se
/// abre el modo entrenamiento (tarjetas que se deslizan).
class TrainingHubScreen extends StatefulWidget {
  const TrainingHubScreen({super.key});

  @override
  State<TrainingHubScreen> createState() => _TrainingHubScreenState();
}

class _TrainingHubScreenState extends State<TrainingHubScreen> {
  TrainingStreak? _streak;
  String? _error;
  bool _loading = true;

  static Color get flame => AppColors.streakFlame;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final r = await AthleteTrainingService.instance.streak();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.data != null) _streak = r.data;
      _error = r.data == null ? r.error : null;
    });
  }

  Future<void> _open(TrainingSessionCard s) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingPlayerScreen(sessionId: s.id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: Text('menu.entrenar'.tr,
            style: TextStyle(color: AppColors.textStrong, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
        actions: const [ProfileMenuButton(), SizedBox(width: AppSpace.s8)],
      ),
      drawer: AppDrawer(activeRoute: AppDrawerRoute.entrenar, teamName: '', teamFlag: ''),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ResponsiveUtils.constrainedContainer(
          maxWidth: 760,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32 + MediaQuery.of(context).padding.bottom),
              children: _content(),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content() {
    final s = _streak;
    if (s == null) {
      if (_loading) {
        return [
          SizedBox(height: 140),
          Center(child: CircularProgressIndicator(color: AppColors.primary)),
        ];
      }
      return [
        const SizedBox(height: AppSpace.s64),
        MacroCard(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(children: [
            Icon(Symbols.cloud_off_rounded, color: AppColors.primary, size: 36),
            const SizedBox(height: AppSpace.s8),
            Text(_error ?? 'trainingHub.noPudoCargarTu'.tr, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s12),
            AppButton.primary(onPressed: _load, icon: const Icon(Symbols.refresh_rounded, size: 18), child: Text('ic.reintentar'.tr)),
          ]),
        ),
      ];
    }

    return [
      _streakHero(s),
      const SizedBox(height: AppSpace.s12),
      _levelCard(s),
      const SizedBox(height: AppSpace.s20),
      if (s.current != null) ...[
        MacroSectionTitle(
          title: s.current!.inProgress
              ? 'trainingHub.sesionCurso'.tr
              : s.today.length > 1
                  ? 'trainingHub.tusSesionesHoyHechas'.trParams({'a': '${s.today.where((t) => t.isDone).length}', 'b': '${s.today.length}'})
                  : 'trainingHub.tuSesionHoy'.tr,
          icon: Symbols.sports_handball_rounded,
          subtitle: s.current!.inProgress ? 'trainingHub.retomalaDondeDejaste'.tr : 'trainingHub.deslizaCadaEjercicioMedida'.tr,
        ),
        _sessionCta(s.current!, primary: true),
        const SizedBox(height: AppSpace.s20),
      ] else
        _noSessionToday(s),
      if (s.upcoming.isNotEmpty) ...[
        MacroSectionTitle(
          title: 'tablero.proximasSesiones'.tr,
          icon: Symbols.upcoming_rounded,
          subtitle: 'trainingHub.programadasPorTuEntrenador'.trParams({'a': '${s.upcoming.length}'}),
        ),
        for (final u in s.upcoming) ...[
          _sessionRow(u),
          const SizedBox(height: AppSpace.s8),
        ],
        const SizedBox(height: AppSpace.s12),
      ],
      _statsRow(s),
      if (s.recent.isNotEmpty) ...[
        const SizedBox(height: AppSpace.s20),
        MacroSectionTitle(title: 'trainingHub.completadas'.tr, icon: Symbols.history_rounded),
        for (final r in s.recent) ...[
          _sessionRow(r),
          const SizedBox(height: AppSpace.s8),
        ],
      ],
    ];
  }

  // ── Racha ─────────────────────────────────────────────────────────

  Widget _streakHero(TrainingStreak s) {
    const labels = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    // Con racha, la tarjeta toma el mismo color que la tarjeta de racha del inicio.
    final onFire = s.currentStreak > 0;
    final top = onFire ? AppColors.streakFlameFill : AppColors.headerGradientTop;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: onFire ? [AppColors.streakFlameFill, AppColors.streakFlameFill] : [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadow.glow(top),
      ),
      child: Column(
        children: [
          Row(children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: onFire ? AppColors.white.withValues(alpha: 0.22) : AppColors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Symbols.local_fire_department_rounded, fill: 1,
                    size: 48, color: onFire ? AppColors.white : AppColors.white.withValues(alpha: 0.5)),
              ),
            ),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.currentStreak}',
                    style: const TextStyle(color: AppColors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1)),
                Text(s.currentStreak == 1 ? 'rc.seguida1'.tr : 'rc.seguidasN'.tr,
                    style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.body, fontWeight: FontWeight.w600)),
                const SizedBox(height: AppSpace.s6),
                Text(s.message, style: const TextStyle(color: AppColors.white, fontSize: AppType.bodySm, height: 1.3)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.s16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < 7; i++)
                _dayDot(labels[i], i < s.week.length ? s.week[i] : const StreakDay(null, 'rest', false), onFire: onFire),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Row(children: [
            Icon(Symbols.emoji_events_rounded, size: 16, color: AppColors.onColorMuted),
            const SizedBox(width: AppSpace.s6),
            Expanded(
              child: Text(
                'trainingHub.mejorRachaSemana'.trParams({'a': '${s.bestStreak}', 'b': '${s.weekCompleted}', 'c': '${s.weekScheduled}'}),
                style: const TextStyle(color: AppColors.white, fontSize: AppType.label, fontWeight: FontWeight.w600),
              ),
            ),
            if (s.streakAtRisk)
              MacroHeaderChip(icon: Symbols.warning_amber_rounded, label: 'trainingHub.riesgo'.tr, highlight: true),
          ]),
        ],
      ),
    );
  }

  Widget _dayDot(String label, StreakDay d, {bool onFire = false}) {
    final (Color bg, Widget icon) = switch (d.state) {
      // Sobre el fondo naranja, el día hecho se invierte: círculo blanco y llama naranja.
      'done' => onFire
          ? (AppColors.white, Icon(Symbols.local_fire_department_rounded, fill: 1, size: 18, color: AppColors.streakFlameFill))
          : (AppColors.streakFlameFill, const Icon(Symbols.local_fire_department_rounded, fill: 1, size: 18, color: AppColors.white)),
      'in_progress' => (AppColors.secondary, Icon(Symbols.timelapse_rounded, size: 18, color: AppColors.primaryStrong)),
      'missed' => (AppColors.white.withValues(alpha: 0.12), Icon(Symbols.close_rounded, size: 16, color: AppColors.white.withValues(alpha: 0.6))),
      'pending' => (AppColors.white.withValues(alpha: 0.18), const Icon(Symbols.sports_handball_rounded, size: 16, color: AppColors.white)),
      _ => (Colors.transparent, Container(width: 5, height: 5, decoration: BoxDecoration(color: AppColors.white.withValues(alpha: 0.35), shape: BoxShape.circle))),
    };
    return Column(children: [
      Text(label,
          style: TextStyle(
              color: d.isToday ? AppColors.white : AppColors.onColorMuted.withValues(alpha: 0.8),
              fontSize: AppType.label,
              fontWeight: d.isToday ? FontWeight.w900 : FontWeight.w600)),
      const SizedBox(height: AppSpace.s6),
      Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: d.isToday ? Border.all(color: AppColors.white, width: 2) : null,
        ),
        child: icon,
      ),
    ]);
  }

  // ── Nivel ─────────────────────────────────────────────────────────

  Widget _levelCard(TrainingStreak s) {
    final ratio = s.levelGoal == 0 ? 0.0 : (s.levelXp / s.levelGoal).clamp(0.0, 1.0);
    return MacroCard(
      child: Row(children: [
        Container(
          width: 48,
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [AppColors.chart5Fill, AppColors.streakFlameFill]),
            shape: BoxShape.circle,
          ),
          child: Text('${s.level}',
              style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.w900, fontSize: AppType.title)),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('trainingHub.nivel'.trParams({'a': '${s.level}'}), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
              const Spacer(),
              Text('trainingHub.xp'.trParams({'a': '${s.levelXp}', 'b': '${s.levelGoal}'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: AppSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: ratio),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => LinearProgressIndicator(
                  value: v,
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation(AppColors.chart5),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.s4),
            Text('trainingHub.n10XpPorEjercicio'.trParams({'a': '${s.xp}'}),
                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
          ]),
        ),
      ]),
    );
  }

  // ── Sesiones ──────────────────────────────────────────────────────

  Widget _sessionCta(TrainingSessionCard s, {required bool primary}) {
    final type = MicrocycleType.parse(s.microcycleType);
    final progress = s.sections == 0 ? 0.0 : s.sectionsDone / s.sections;
    return MacroCard(
      accent: s.inProgress ? AppColors.inProgress : AppColors.primary,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_dayTitle(s), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
              const SizedBox(height: AppSpace.s2),
              Text('trainingPlayer.semana'.trParams({'a': '${s.macrocycleName}', 'b': '${s.microcycleNumber}'}),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          MacroTag(label: type.label, color: MacroStyle.micro(type)),
        ]),
        const SizedBox(height: AppSpace.s12),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          if (s.duration > 0) _pill(Symbols.timer_rounded, '~${s.duration} min'),
          _pill(Symbols.checklist_rounded, 'tp.nEjercicios'.trParams({'a': '${s.sections}'})),
        ]),
        if (s.inProgress && s.sections > 0) ...[
          const SizedBox(height: AppSpace.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation(AppColors.success),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          Text('trainingHub.ejerciciosHechos'.trParams({'a': '${s.sectionsDone}', 'b': '${s.sections}'}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
        const SizedBox(height: AppSpace.s12),
        SizedBox(
          height: 52,
          child: AppButton.primary(onPressed: () => _open(s), icon: Icon(s.inProgress ? Symbols.play_circle_rounded : Symbols.bolt_rounded), color: s.inProgress ? AppColors.inProgress : AppColors.primaryFill, child: Text(s.inProgress ? 'rc.continuar'.tr : 'trainingHub.entrenarAhora'.tr)),
        ),
      ]),
    );
  }

  Widget _noSessionToday(TrainingStreak s) {
    final next = s.upcoming.isEmpty ? null : s.upcoming.first;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s20),
      child: MacroCard(
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(Symbols.self_improvement_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('trainingHub.hoyNoTienesSesion'.tr, style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
              Text(
                next == null
                    ? 'trainingHub.tuEntrenadorAunNo'.tr
                    : 'trainingHub.proximaEsDescansaRecupera'.trParams({'a': '${_dayTitle(next).toLowerCase()}'}),
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _sessionRow(TrainingSessionCard s) {
    final color = s.isDone ? AppColors.success : (s.inProgress ? AppColors.warning : AppColors.primary);
    return MacroCard(
      padding: const EdgeInsets.all(AppSpace.s12),
      onTap: () => _open(s),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Icon(s.isDone ? Symbols.local_fire_department_rounded : Symbols.event_rounded, fill: s.isDone ? 1 : 0, color: s.isDone ? flame : color),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_dayTitle(s), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
            Text(
              s.isDone
                  ? 'tp.nEjercicios'.trParams({'a': '${s.sectionsDone}/${s.sections}'}) +
                      (s.durationSeconds != null ? ' · ${formatElapsed(s.durationSeconds!)}' : '')
                  : (s.duration > 0 ? '~${s.duration} min · ' : '') + 'tp.nEjercicios'.trParams({'a': '${s.sections}'}),
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        Icon(s.isDone ? Symbols.check_circle_rounded : Symbols.chevron_right_rounded, fill: s.isDone ? 1 : 0,
            color: s.isDone ? AppColors.success : AppColors.iconMuted),
      ]),
    );
  }

  Widget _statsRow(TrainingStreak s) {
    Widget tile(IconData icon, String value, String label, Color color) => Expanded(
          child: MacroCard(
            padding: const EdgeInsets.all(AppSpace.s12),
            child: Column(children: [
              Icon(icon, color: color),
              const SizedBox(height: AppSpace.s6),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: AppType.titleSm)),
              Text(label, textAlign: TextAlign.center,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
            ]),
          ),
        );
    return Row(children: [
      tile(Symbols.check_circle_rounded, '${s.totalCompleted}', 'th.sesiones'.tr, AppColors.chart3),
      const SizedBox(width: AppSpace.s8),
      tile(Symbols.timer_rounded, '${s.totalMinutes}', 'th.minutos'.tr, AppColors.primary),
      const SizedBox(width: AppSpace.s8),
      tile(Symbols.sports_baseball_rounded, '${s.totalThrows}', 'th.lanzamientos'.tr, AppColors.chart3),
    ]);
  }

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.xl)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
      );


  /// Día de la sesión y, si hay varias ese día o tiene hora, "Sesión 2 de 2 · 16:00".
  static String _dayTitle(TrainingSessionCard s) {
    final label = s.dayLabel;
    final base = _dayOnly(s);
    return label.isEmpty ? base : '$base · $label';
  }

  static String _dayOnly(TrainingSessionCard s) {
    final d = s.date;
    if (d == null) return diaDelServidor(s.dayOfWeek);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    final base = diaYFecha(d);
    if (diff == 0) return 'th.hoy'.trParams({'a': base});
    if (diff == 1) return 'trainingHub.manana'.trParams({'a': '$base'});
    return base;
  }
}
