import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/athlete_home.dart';
import '../../../core/reports/strength_analytics.dart';
import '../../../core/services/achievement_service.dart';
import '../../../core/services/stats_report_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/achievement.dart';
import '../../../data/providers/team_provider.dart';
import '../../shared/views/strength_analytics_view.dart';
import '../../shared/widgets/stats_layout.dart';
import '../views/training_player_screen.dart';
import 'training_streak_card.dart';

/// Inicio del atleta: "Hoy", nivel y racha, indicadores, su semana, su bienestar,
/// su progreso en las pruebas, su perfil de fuerza, próximas sesiones, logros y un
/// consejo calculado con sus datos.
class AthleteHomeSummarySection extends StatefulWidget {
  /// Lista de próximas sesiones (la arma la pantalla de inicio).
  final Widget upcoming;

  const AthleteHomeSummarySection({super.key, required this.upcoming});

  @override
  State<AthleteHomeSummarySection> createState() => _AthleteHomeSummarySectionState();
}

class _AthleteHomeSummarySectionState extends State<AthleteHomeSummarySection> {
  AthleteHomeSummary? _summary;
  StrengthAnalytics? _strength;
  AchievementsSummary? _achievements;
  bool _loading = true;
  String? _teamId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final team = context.watch<TeamProvider>().selectedTeam?.teamId;
    if (team != null && team != _teamId) {
      _teamId = team;
      _loadStrength(team);
    }
  }

  Future<void> _load() async {
    final results = await Future.wait([
      AthleteHomeSummary.fetch(),
      AchievementService.instance.mine(),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as AthleteHomeSummary?;
      _achievements = (results[1] as AchievementResult<AchievementsSummary>).data;
      _loading = false;
    });
  }

  Future<void> _loadStrength(String teamId) async {
    final evals = await StatsReportService().fetchStrengthThrows(teamId);
    if (!mounted || evals == null || _teamId != teamId) return;
    setState(() => _strength = StrengthAnalytics(evals, const StrengthFilter(months: null)));
  }

  Future<void> _refresh() async {
    await _load();
    if (_teamId != null) await _loadStrength(_teamId!);
  }

  static String _n(double v, [int dec = 1]) => v.toStringAsFixed(dec).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    if (_loading && s == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(color: AppColors.primary, strokeWidth: 2)),
      );
    }
    final strength = _strength;
    final hasStrength = strength != null && !strength.isEmpty;
    final tip = _tip(strength);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsGrid([
          StatsCell(4, _TodayCard(summary: s, onChanged: _refresh)),
          const StatsCell(2, TrainingStreakCard()),
        ]),
        const SizedBox(height: 12),
        if (s != null) StatsKpiGrid(_kpis(s)),
        const SizedBox(height: 12),
        StatsGrid([
          if (s != null) ...[
            StatsCell(3, StatsCard(
              title: 'Mi semana',
              subtitle: 'Sesiones de lunes a domingo',
              child: _Week(summary: s),
            )),
            StatsCell(3, StatsCard(
              title: 'Mi bienestar',
              subtitle: 'Últimos 14 días',
              child: _WellnessStrip(summary: s),
            )),
          ],
          if (s != null && s.tests.any((t) => t.points.isNotEmpty))
            StatsCell(hasStrength ? 3 : 6, StatsCard(
              title: 'Mi progreso',
              subtitle: 'Resultado de cada prueba en el tiempo',
              child: StatsDateLines(
                height: 200,
                series: [
                  for (final t in s.tests)
                    if (t.points.isNotEmpty) StatsDateSeries(t.label, _testColor(t.key), t.points),
                ],
              ),
            )),
          if (hasStrength)
            StatsCell(3, StatsCard(
              title: 'Mi perfil de fuerza',
              subtitle: '% de aciertos en cada distancia '
                  '(${strength.evals.length} prueba${strength.evals.length == 1 ? '' : 's'})',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StrengthDistanceBars(strength.byDistance),
                  if (_reachText(strength) != null) ...[
                    const SizedBox(height: 8),
                    _Rich(_reachText(strength)!),
                  ],
                ],
              ),
            )),
          StatsCell(2, widget.upcoming),
          if (_achievements != null && _achievements!.items.isNotEmpty)
            StatsCell(2, StatsCard(title: 'Mis logros', child: _Achievements(_achievements!))),
          if (tip != null)
            StatsCell(2, Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2F7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFC9DCE8)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(children: [
                    Icon(Icons.lightbulb_outline_rounded, color: AppColors.warning, size: 18),
                    SizedBox(width: 6),
                    Text('Consejo para ti', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ]),
                  const SizedBox(height: 8),
                  _Rich(tip),
                ],
              ),
            )),
        ]),
      ],
    );
  }

  static Color _testColor(String key) => switch (key) {
        'fuerza' => AppColors.primary,
        'direccion' => AppColors.accent5,
        _ => AppColors.accent6,
      };

  List<StatsKpi> _kpis(AthleteHomeSummary s) {
    StatsKpi test(String key, String label) {
      final t = s.test(key);
      final d = t?.delta;
      return StatsKpi(
        label,
        t?.last == null ? '–' : '${_n(t!.last!)} %',
        note: d == null
            ? (t?.lastDate == null ? 'sin evaluaciones' : 'una sola evaluación')
            : '${d >= 0 ? '▲' : '▼'} ${_n(d.abs())} vs anterior',
        tone: d == null ? 0 : (d > 0.05 ? 1 : (d < -0.05 ? -1 : 0)),
      );
    }

    final c = s.monthCompliance;
    return [
      StatsKpi(
        'Sesiones del mes',
        s.monthDue == 0 ? '–' : '${s.monthDone} de ${s.monthDue}',
        note: c == null ? 'sin sesiones vencidas' : '${_n(c, 0)} % de cumplimiento',
        tone: c == null ? 0 : (c >= 80 ? 1 : (c < 60 ? -1 : 0)),
      ),
      test('fuerza', 'Fuerza'),
      test('direccion', 'Dirección'),
      test('saremas', 'SAREMAS+'),
    ];
  }

  /// Frase del alcance efectivo de fuerza.
  String? _reachText(StrengthAnalytics a) {
    final r = a.reach;
    if (r == null) return 'Acierta más de la mitad desde 1,5 m para empezar a marcar tu alcance.';
    if (r.dropFrom == null) return '🎯 Aciertas al menos la mitad en todas las distancias. ¡Muy bien!';
    return '🎯 Tu alcance efectivo es hasta **${StrengthAnalytics.meters(r.upTo)}**. Desde '
        '${StrengthAnalytics.meters(r.dropFrom!)} aciertas el ${StrengthAnalytics.pct(r.dropAccuracy, decimals: 0)}: '
        '**trabaja ${r.dropFrom! <= 7 ? 'las distancias medias y largas' : 'las distancias largas'}.**';
  }

  /// Consejo calculado con sus datos de fuerza (fatiga, desviación) o su bienestar.
  String? _tip(StrengthAnalytics? a) {
    if (a != null && !a.isEmpty) {
      final tired = a.evals.where((e) {
        final x = a.thirdTally(0, [e]).avgScore, y = a.thirdTally(2, [e]).avgScore;
        return x != null && y != null && y < x;
      }).length;
      if (a.evals.length >= 2 && tired * 2 > a.evals.length) {
        return 'Rindes menos en la **última parte de las pruebas**. Hidrátate y respira entre '
            'lanzamientos para mantener el control hasta el final.';
      }
      final dev = a.deviation;
      final right = dev.entries.where((e) => e.key > 0).fold(0, (s, e) => s + e.value);
      final left = dev.entries.where((e) => e.key < 0).fold(0, (s, e) => s + e.value);
      if (right + left >= 5 && (right * 10 >= (right + left) * 7 || left * 10 >= (right + left) * 7)) {
        return 'Cuando fallas, la bola se te va **${right >= left ? 'a la derecha' : 'a la izquierda'}**. '
            'Revisa con tu entrenador la alineación del lanzamiento.';
      }
    }
    final w = _summary?.wellnessAverage;
    if (w != null && w < 3) {
      return 'Tu bienestar de las últimas dos semanas está bajo (**${_n(w)} / 5**). Cuéntale a tu '
          'entrenador cómo te sientes y cuida tu descanso.';
    }
    return null;
  }
}

// ═══════════════════════════════════════════════════════════════════
// Hoy
// ═══════════════════════════════════════════════════════════════════

class _TodayCard extends StatelessWidget {
  final AthleteHomeSummary? summary;
  final Future<void> Function() onChanged;
  const _TodayCard({required this.summary, required this.onChanged});

  static const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
      'septiembre', 'octubre', 'noviembre', 'diciembre'];
  static const _days = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];

  @override
  Widget build(BuildContext context) {
    final now = summary?.today ?? DateTime.now();
    final sessions = summary?.todaySessions ?? const <HomeSession>[];
    final session = sessions.where((x) => !x.isDone).firstOrNull ?? sessions.firstOrNull;
    final wellness = summary?.wellnessToday;
    final event = summary?.nextEvent;

    Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
          child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12.5)),
        );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [AppColors.primary, Color(0xFF2F5D78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Hoy · ${_days[now.weekday - 1]} ${now.day} de ${_months[now.month - 1]}',
              style: const TextStyle(color: Color(0xFFDCE9F1), fontSize: 13)),
          const SizedBox(height: 6),
          if (session == null) ...[
            const Text('Hoy no tienes sesión programada',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            const Text('Descansa y recupérate. 💤', style: TextStyle(color: Color(0xFFDCE9F1), fontSize: 13)),
          ] else ...[
            Text(
              '${session.isDone ? '✓ Sesión completada' : 'Sesión de hoy'} · ${session.duration} min'
              '${session.scheduledTime == null ? '' : ' · ${session.scheduledTime}'}',
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              [
                'Microciclo ${session.microcycleNumber}',
                if ((session.microcycleType ?? '').isNotEmpty) session.microcycleType!,
                if (session.parts > 0) '${session.parts} parte${session.parts == 1 ? '' : 's'}',
                if (session.throws > 0) '${session.throws} lanzamientos',
              ].join(' · '),
              style: const TextStyle(color: Color(0xFFDCE9F1), fontSize: 13),
            ),
            if (!session.isDone) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF2F5D78)),
                onPressed: () async {
                  await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => TrainingPlayerScreen(sessionId: session.id)));
                  await onChanged();
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(session.isInProgress ? 'Continuar sesión' : 'Iniciar sesión'),
              ),
            ],
            if (sessions.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Tienes ${sessions.length} sesiones hoy.',
                    style: const TextStyle(color: Color(0xFFDCE9F1), fontSize: 12.5)),
              ),
          ],
          if (wellness != null || event != null) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 6, children: [
              if (wellness != null)
                pill('💚 Bienestar de hoy: ${switch (wellness.level) {
                  'Green' => 'Óptimo',
                  'Yellow' => 'Precaución',
                  'Red' => 'Riesgo',
                  _ => 'Registrado',
                }} (${wellness.score.toStringAsFixed(1).replaceAll('.', ',')})'),
              if (event != null)
                pill(event.daysLeft == 0
                    ? '🏆 ${event.name} es hoy'
                    : '🏆 ${event.name} en ${event.daysLeft} día${event.daysLeft == 1 ? '' : 's'}'),
            ]),
          ],
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Semana y bienestar
// ═══════════════════════════════════════════════════════════════════

class _Week extends StatelessWidget {
  final AthleteHomeSummary summary;
  const _Week({required this.summary});

  static const _names = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  @override
  Widget build(BuildContext context) {
    final today = summary.today;
    final s = summary;
    final parts = <String>[
      if (s.weekLoad != null) 'Carga de la semana: ${s.weekLoad!.round()} UA',
      if (s.weekRpe != null)
        'RPE promedio ${s.weekRpe!.toStringAsFixed(1).replaceAll('.', ',')}'
            '${s.weekPlannedRpe == null ? '' : ' (planificado ${s.weekPlannedRpe!.toStringAsFixed(1).replaceAll('.', ',')})'}',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (final (i, d) in s.week.indexed) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(child: _day(d, i, today != null && d.date == today)),
            ],
          ],
        ),
        if (parts.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(parts.join(' · '), style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        ],
      ],
    );
  }

  Widget _day(HomeDay d, int i, bool isToday) {
    final (bg, fg, mark) = switch (d.status) {
      'done' => (const Color(0xFFDDF2E3), const Color(0xFF16692B), '✓'),
      'missed' => (const Color(0xFFFBE0E0), const Color(0xFF9B2222), '✗'),
      'partial' => (const Color(0xFFFFF0D6), const Color(0xFF8A5A14), '½'),
      'pending' => (const Color(0xFFE6EEF4), const Color(0xFF2F5D78), isToday ? 'Hoy' : '•'),
      _ => (const Color(0xFFF4F6F9), AppColors.textSecondary, isToday ? 'Hoy' : '–'),
    };
    return Tooltip(
      message: switch (d.status) {
        'done' => 'Sesión hecha',
        'missed' => 'No se realizó',
        'partial' => '${d.done} de ${d.sessions} sesiones',
        'pending' => 'Pendiente',
        _ => 'Descanso',
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: isToday ? Border.all(color: AppColors.primary, width: 2) : null,
        ),
        child: Column(children: [
          Text(_names[i], style: TextStyle(fontSize: 11.5, color: fg)),
          Text('${d.date.day}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: fg)),
          Text(mark, style: TextStyle(fontSize: 11.5, color: fg)),
        ]),
      ),
    );
  }
}

class _WellnessStrip extends StatelessWidget {
  final AthleteHomeSummary summary;
  const _WellnessStrip({required this.summary});

  static Color _color(String? level, double score) => switch (level) {
        'Green' => AppColors.success,
        'Yellow' => const Color(0xFFE8B13D),
        'Red' => const Color(0xFFD03B3B),
        _ => score >= 3.5 ? AppColors.success : (score >= 2.5 ? const Color(0xFFE8B13D) : const Color(0xFFD03B3B)),
      };

  @override
  Widget build(BuildContext context) {
    final today = summary.today ?? DateTime.now();
    final byDay = {for (final w in summary.wellness) w.date: w};
    final days = [for (var i = 13; i >= 0; i--) DateTime(today.year, today.month, today.day).subtract(Duration(days: i))];
    final answered = days.where(byDay.containsKey).length;
    if (answered == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('Aún no has respondido el cuestionario de bienestar en estos días.',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 76,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, d) in days.indexed) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Tooltip(
                    message: byDay[d] == null
                        ? '${d.day}/${d.month}: sin respuesta'
                        : '${d.day}/${d.month}: ${byDay[d]!.score.toStringAsFixed(1).replaceAll('.', ',')} / 5',
                    child: Container(
                      height: byDay[d] == null ? 6 : (byDay[d]!.score.clamp(0.5, 5) * 14).toDouble(),
                      decoration: BoxDecoration(
                        color: byDay[d] == null ? AppColors.neutral8 : _color(byDay[d]!.level, byDay[d]!.score),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Promedio ${summary.wellnessAverage?.toStringAsFixed(1).replaceAll('.', ',') ?? '–'} / 5 · '
          'respondiste $answered de 14 días',
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        StatsLegend(const [
          ('Óptimo', AppColors.success),
          ('Precaución', Color(0xFFE8B13D)),
          ('Riesgo', Color(0xFFD03B3B)),
        ]),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════
// Logros y textos
// ═══════════════════════════════════════════════════════════════════

class _Achievements extends StatelessWidget {
  final AchievementsSummary data;
  const _Achievements(this.data);

  @override
  Widget build(BuildContext context) {
    final last = [...data.items]..sort((a, b) => b.eventDate.compareTo(a.eventDate));
    Widget medal(String label, int n, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Icon(Icons.emoji_events_rounded, color: color),
              Text('$n', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              Text(label, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
            ]),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          medal('Oro', data.gold, Medal.oro.color),
          const SizedBox(width: 8),
          medal('Plata', data.silver, Medal.plata.color),
          const SizedBox(width: 8),
          medal('Bronce', data.bronze, Medal.bronce.color),
        ]),
        const SizedBox(height: 10),
        for (final a in last.take(2))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${a.tournament} · ${a.resultLabel}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
          ),
      ],
    );
  }
}

/// Texto con **negritas**.
class _Rich extends StatelessWidget {
  final String text;
  const _Rich(this.text);

  @override
  Widget build(BuildContext context) {
    final parts = text.split('**');
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++)
          if (parts[i].isNotEmpty)
            TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w700) : null),
      ]),
      style: const TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textPrimary),
    );
  }
}
