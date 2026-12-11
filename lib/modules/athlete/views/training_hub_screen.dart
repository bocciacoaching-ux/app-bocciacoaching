import 'package:flutter/material.dart';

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
        elevation: 0,
        title: Text('Entrenar',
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
            Icon(Icons.cloud_off_rounded, color: AppColors.primary, size: 36),
            const SizedBox(height: AppSpace.s8),
            Text(_error ?? 'No se pudo cargar tu progreso.', textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.s12),
            FilledButton.icon(
              onPressed: _load,
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar'),
            ),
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
              ? 'Sesión en curso'
              : s.today.length > 1
                  ? 'Tus sesiones de hoy (${s.today.where((t) => t.isDone).length} de ${s.today.length} hechas)'
                  : 'Tu sesión de hoy',
          icon: Icons.sports_handball_rounded,
          subtitle: s.current!.inProgress ? 'Retómala donde la dejaste' : 'Desliza cada ejercicio a medida que lo haces',
        ),
        _sessionCta(s.current!, primary: true),
        const SizedBox(height: AppSpace.s20),
      ] else
        _noSessionToday(s),
      if (s.upcoming.isNotEmpty) ...[
        MacroSectionTitle(
          title: 'Próximas sesiones',
          icon: Icons.upcoming_outlined,
          subtitle: '${s.upcoming.length} programadas por tu entrenador',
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
        const MacroSectionTitle(title: 'Completadas', icon: Icons.history_rounded),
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
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: top.withValues(alpha: 0.25), blurRadius: 14, offset: const Offset(0, 6)),
        ],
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
                child: Icon(Icons.local_fire_department_rounded,
                    size: 48, color: onFire ? AppColors.white : AppColors.white.withValues(alpha: 0.5)),
              ),
            ),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.currentStreak}',
                    style: const TextStyle(color: AppColors.white, fontSize: 40, fontWeight: FontWeight.w900, height: 1)),
                Text(s.currentStreak == 1 ? 'sesión seguida' : 'sesiones seguidas',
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
            Icon(Icons.emoji_events_outlined, size: 16, color: AppColors.onColorMuted),
            const SizedBox(width: AppSpace.s6),
            Expanded(
              child: Text(
                'Mejor racha: ${s.bestStreak} · Semana: ${s.weekCompleted}/${s.weekScheduled}',
                style: const TextStyle(color: AppColors.white, fontSize: AppType.label, fontWeight: FontWeight.w600),
              ),
            ),
            if (s.streakAtRisk)
              const MacroHeaderChip(icon: Icons.warning_amber_rounded, label: 'En riesgo', highlight: true),
          ]),
        ],
      ),
    );
  }

  Widget _dayDot(String label, StreakDay d, {bool onFire = false}) {
    final (Color bg, Widget icon) = switch (d.state) {
      // Sobre el fondo naranja, el día hecho se invierte: círculo blanco y llama naranja.
      'done' => onFire
          ? (AppColors.white, Icon(Icons.local_fire_department_rounded, size: 18, color: AppColors.streakFlameFill))
          : (AppColors.streakFlameFill, const Icon(Icons.local_fire_department_rounded, size: 18, color: AppColors.white)),
      'in_progress' => (AppColors.secondary, Icon(Icons.timelapse_rounded, size: 18, color: AppColors.primaryStrong)),
      'missed' => (AppColors.white.withValues(alpha: 0.12), Icon(Icons.close_rounded, size: 16, color: AppColors.white.withValues(alpha: 0.6))),
      'pending' => (AppColors.white.withValues(alpha: 0.18), const Icon(Icons.sports_handball_rounded, size: 16, color: AppColors.white)),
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
              Text('Nivel ${s.level}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
              const Spacer(),
              Text('${s.levelXp} / ${s.levelGoal} XP',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: AppSpace.s8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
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
            Text('+10 XP por ejercicio · +50 XP por sesión terminada · ${s.xp} XP en total',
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
              Text('${s.macrocycleName} · Semana ${s.microcycleNumber}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
            ]),
          ),
          MacroTag(label: type.label, color: MacroStyle.micro(type)),
        ]),
        const SizedBox(height: AppSpace.s12),
        Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
          if (s.duration > 0) _pill(Icons.timer_outlined, '~${s.duration} min'),
          _pill(Icons.checklist_rounded, '${s.sections} ejercicios'),
        ]),
        if (s.inProgress && s.sections > 0) ...[
          const SizedBox(height: AppSpace.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.surfaceVariant,
              valueColor: AlwaysStoppedAnimation(AppColors.success),
            ),
          ),
          const SizedBox(height: AppSpace.s4),
          Text('${s.sectionsDone} de ${s.sections} ejercicios hechos',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
        const SizedBox(height: AppSpace.s12),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            onPressed: () => _open(s),
            style: FilledButton.styleFrom(
              backgroundColor: s.inProgress ? AppColors.inProgress : AppColors.primaryFill,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800),
            ),
            icon: Icon(s.inProgress ? Icons.play_circle_fill_rounded : Icons.bolt_rounded),
            label: Text(s.inProgress ? 'Continuar' : '¡Entrenar ahora!'),
          ),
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
            decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.self_improvement_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Hoy no tienes sesión', style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body)),
              Text(
                next == null
                    ? 'Tu entrenador aún no ha programado más sesiones.'
                    : 'La próxima es el ${_dayTitle(next).toLowerCase()}. Descansa y recupera.',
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
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
          child: Icon(s.isDone ? Icons.local_fire_department_rounded : Icons.event_rounded, color: s.isDone ? flame : color),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_dayTitle(s), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
            Text(
              s.isDone
                  ? '${s.sectionsDone}/${s.sections} ejercicios'
                      '${s.durationSeconds != null ? ' · ${formatElapsed(s.durationSeconds!)}' : ''}'
                  : '${s.duration > 0 ? '~${s.duration} min · ' : ''}${s.sections} ejercicios',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ]),
        ),
        Icon(s.isDone ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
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
      tile(Icons.check_circle_outline_rounded, '${s.totalCompleted}', 'sesiones', AppColors.chart3),
      const SizedBox(width: AppSpace.s8),
      tile(Icons.timer_outlined, '${s.totalMinutes}', 'minutos', AppColors.primary),
      const SizedBox(width: AppSpace.s8),
      tile(Icons.sports_baseball_outlined, '${s.totalThrows}', 'lanzamientos', AppColors.chart3),
    ]);
  }

  Widget _pill(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
        decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s4),
          Text(text, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ]),
      );

  static const _days = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
  static const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  /// Día de la sesión y, si hay varias ese día o tiene hora, "Sesión 2 de 2 · 16:00".
  static String _dayTitle(TrainingSessionCard s) {
    final label = s.dayLabel;
    final base = _dayOnly(s);
    return label.isEmpty ? base : '$base · $label';
  }

  static String _dayOnly(TrainingSessionCard s) {
    final d = s.date;
    if (d == null) return s.dayOfWeek;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    final base = '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';
    if (diff == 0) return 'Hoy · $base';
    if (diff == 1) return 'Mañana · $base';
    return base;
  }
}
