import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/athlete_career.dart';
import '../../../core/services/statistics_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../shared/views/evaluations_screen.dart'
    show EvaluationAthlete, EvaluationPicker;
import 'athletes_screen.dart' show Athlete;
import 'throw_time_screen.dart';
import '../../../shared/widgets/athlete_medals.dart';
import '../../athlete/views/achievements_screen.dart';
import '../widgets/athlete_career_export.dart';
import 'rating_comparison_screen.dart';
import 'intensity_calibration_screen.dart';
import '../../athlete/views/boccia_calibration_screen.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../../../shared/widgets/athlete_sizes_card.dart';
import '../../../data/models/athlete_sizes.dart';
import '../../../core/services/availability_service.dart';
import '../../shared/widgets/data_share_sheet.dart';
import '../../athlete/views/availability_screen.dart' show AvailabilityWeekStrip;

// ---------------------------------------------------------------------------
// Perfil de un atleta: encabezado con la marca, información, rendimiento
// (últimos resultados de cada prueba) y evaluaciones con el mismo diseño y
// comportamiento que la sección Evaluaciones del menú lateral.
// ---------------------------------------------------------------------------
class AthleteProfileScreen extends StatefulWidget {
  final Athlete athlete;

  const AthleteProfileScreen({super.key, required this.athlete});

  @override
  State<AthleteProfileScreen> createState() => _AthleteProfileScreenState();
}

class _AthleteProfileScreenState extends State<AthleteProfileScreen> {
  final _statsService = StatisticsService();
  _AthleteStats? _stats;
  bool _loadingStats = true;
  bool _statsError = false;

  Athlete get athlete => widget.athlete;

  String get _firstName =>
      athlete.name.split(' ').firstWhere((w) => w.isNotEmpty, orElse: () => athlete.name);

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  void _exportCareer(String? teamName) {
    final m = athlete.member;
    showAthleteCareerExport(
      context,
      m != null
          ? AthleteCareerProfile.fromMember(m, teamName: teamName)
          : AthleteCareerProfile(
              athleteId: athlete.id,
              name: athlete.name,
              teamName: teamName,
              category: athlete.classification.isEmpty ? null : athlete.classification,
              club: athlete.club,
              country: athlete.nationality.isEmpty ? null : athlete.nationality,
              dominantHand: athlete.dominantHand,
              active: athlete.status != 'Inactivo',
            ),
    );
  }

  Future<void> _loadStats() async {
    MedalTallyStore.instance.refresh(athlete.id);
    setState(() {
      _loadingStats = true;
      _statsError = false;
    });
    final res = await _statsService.getAthleteFullDashboard(athlete.id);
    if (!mounted) return;
    final data = res != null && res['success'] == true ? res['data'] : null;
    setState(() {
      _loadingStats = false;
      _statsError = data is! Map<String, dynamic>;
      _stats = data is Map<String, dynamic> ? _AthleteStats.fromJson(data) : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final teamName = context.watch<TeamProvider>().selectedTeam?.nameTeam;
    return AppScaffold(
      backgroundColor: AppColors.background,
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _loadStats,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // El encabezado crece cuando el atleta tiene medallas.
            ListenableBuilder(
              listenable: MedalTallyStore.instance,
              builder: (context, _) => _buildSliverAppBar(
                context,
                teamName,
                hasMedals: MedalTallyStore.instance.of(athlete.id)?.hasMedals ?? false,
              ),
            ),
            SliverToBoxAdapter(
              child: ResponsiveUtils.constrainedContainer(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      16, 20, 16, 32 + MediaQuery.of(context).padding.bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle('Información'),
                      _buildInfoCard(),
                      const SizedBox(height: 12),
                      // Prueba de tiempo de 10 bolas → tiempo por bola → VPM.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Icons.timer_outlined, color: AppColors.primary),
                          ),
                          title: const Text('Cálculo del VPM',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Prueba de tiempo de 10 bolas y sesión de referencia'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ThrowTimeScreen(
                                athleteId: athlete.id, athleteName: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Logros del atleta (solo lectura): medallas y torneos.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: Color(0x1FD4A017),
                            child: Icon(Icons.emoji_events_outlined, color: Color(0xFFD4A017)),
                          ),
                          title: const Text('Logros',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Medallas y torneos por nivel, con el entrenador a cargo'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => AchievementsScreen(
                                args: AchievementsArgs(
                                    athleteId: athlete.id, athleteName: athlete.name)),
                          )),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Hoja de vida deportiva: logros y participaciones en PDF o Excel.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Icons.workspace_premium_outlined, color: AppColors.primary),
                          ),
                          title: const Text('Hoja de vida deportiva',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Exporta sus logros, participaciones y trayectoria en PDF o Excel'),
                          trailing: const Icon(Icons.download_rounded),
                          onTap: () => _exportCareer(teamName),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Cómo percibe el atleta cada componente frente a la calificación del entrenador.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.accent6x15,
                            child: Icon(Icons.compare_arrows_rounded, color: AppColors.accent6),
                          ),
                          title: const Text('Atleta vs. entrenador',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Compara su RPE y cómo le salió cada componente con tu calificación'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => RatingComparisonScreen(
                                athleteId: athlete.id, athleteName: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Intensidad que esperabas de cada sesión vs. el RPE que reportó.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Icons.speed_rounded, color: AppColors.primary),
                          ),
                          title: const Text('Calibración de la intensidad',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Lo que esperabas de cada sesión frente al RPE que reportó'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => IntensityCalibrationScreen.athlete(
                                athleteId: athlete.id, title: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Bocias del atleta: ficha, rendimiento con cada cambio y, en BC3, la calibración (solo lectura).
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.accent5x25,
                            child: Icon(Icons.sports_baseball_outlined, color: AppColors.accent5),
                          ),
                          title: const Text('Boccias',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text(
                              'Sus bolas (marca, dureza, peso), su rendimiento con cada cambio y la calibración BC3'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => BocciaCalibrationScreen(
                                athleteId: athlete.id, athleteName: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Días en que el atleta puede entrenar (guía para programar sus sesiones).
                      _Card(child: _AvailabilityCard(athleteId: athlete.id, athleteName: athlete.name)),
                      const SizedBox(height: 24),
                      _sectionTitle('Rendimiento',
                          trailing: _loadingStats
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: AppColors.primary),
                                )
                              : IconButton(
                                  tooltip: 'Actualizar',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _loadStats,
                                  icon: const Icon(Icons.refresh_rounded,
                                      size: 20, color: AppColors.neutral5),
                                )),
                      _buildPerformance(),
                      const SizedBox(height: 24),
                      _sectionTitle('Evaluaciones de $_firstName'),
                      const Padding(
                        padding: EdgeInsets.only(left: 4, bottom: 12),
                        child: Text(
                          'Elige una prueba. El atleta quedará agregado y podrás sumar a otros antes de empezar.',
                          style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              height: 1.4),
                        ),
                      ),
                      EvaluationPicker(
                        athlete: EvaluationAthlete(id: athlete.id, name: athlete.name),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Encabezado con los colores de la marca ──────────────────────────────
  Widget _buildSliverAppBar(BuildContext context, String? teamName, {bool hasMedals = false}) {
    return SliverAppBar(
      expandedHeight: hasMedals ? 342 : 290,
      pinned: true,
      backgroundColor: AppColors.headerGradientTop,
      foregroundColor: AppColors.white,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      leading: IconButton(
        tooltip: 'Volver',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            color: AppColors.white, size: 20),
      ),
      actions: [
        IconButton(
          tooltip: 'Compartir información con otro entrenador',
          onPressed: () => showDataShareSheet(context,
              athleteId: athlete.id, athleteName: athlete.name, mode: DataShareMode.coachShare),
          icon: const Icon(Icons.share_outlined, color: AppColors.white, size: 21),
        ),
      ],
      title: Builder(builder: (context) {
        // El nombre en la barra solo aparece cuando el encabezado está colapsado.
        final settings = context
            .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
        final collapsed = settings == null ||
            settings.currentExtent <= settings.minExtent + 8;
        return AnimatedOpacity(
          opacity: collapsed ? 1 : 0,
          duration: const Duration(milliseconds: 150),
          child: Text(
            athlete.name,
            style: const TextStyle(
                color: AppColors.white,
                fontSize: 17,
                fontWeight: FontWeight.bold),
          ),
        );
      }),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.headerGradientTop,
                AppColors.headerGradientBottom
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              // Isotipo decorativo
              Positioned(
                right: -30,
                bottom: -40,
                child: Icon(Icons.sports_baseball_rounded,
                    size: 200, color: AppColors.white.withValues(alpha: 0.06)),
              ),
              SafeArea(
                bottom: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Avatar(name: athlete.name, image: athlete.image),
                        const SizedBox(height: 12),
                        VerifiedName(
                          athlete.name,
                          verified: athlete.member?.isVerified == true,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          sealSize: 20,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                        if (athlete.member?.isVerified == true) ...[
                          const SizedBox(height: 6),
                          VerifiedBadge(
                            name: athlete.name,
                            summary: athlete.member?.verifiedSummary,
                            verifiedAt: athlete.member?.verifiedDate,
                          ),
                        ],
                        if (hasMedals) const SizedBox(height: 8),
                        AthleteMedals(
                            athleteId: athlete.id,
                            size: 30,
                            alignment: WrapAlignment.center),
                        if (teamName != null && teamName.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            teamName,
                            style: const TextStyle(
                                color: AppColors.accent1, fontSize: 13.5),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (athlete.classification.isNotEmpty)
                              _HeaderChip(
                                icon: Icons.workspace_premium_outlined,
                                label: athlete.classification,
                                highlight: true,
                              ),
                            _HeaderChip(
                              icon: _statusIcon(athlete.status),
                              label: athlete.status.isEmpty
                                  ? 'Activo'
                                  : athlete.status,
                              dotColor: _statusColor(athlete.status),
                            ),
                            if (athlete.nationality.isNotEmpty)
                              _HeaderChip(
                                icon: Icons.flag_outlined,
                                label: athlete.nationality,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppColors.black,
                ),
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );

  // ── Información general ─────────────────────────────────────────────────
  Widget _buildInfoCard() {
    final items = [
      _InfoItem(Icons.workspace_premium_outlined, 'Clasificación',
          athlete.classification.isNotEmpty ? athlete.classification : '—'),
      _InfoItem(Icons.cake_outlined, 'Edad',
          athlete.age > 0 ? '${athlete.age} años' : '—'),
      _InfoItem(Icons.flag_outlined, 'En la boccia',
          switch (athlete.yearsInSport) {
            null => '—',
            0 => 'Menos de un año',
            1 => '1 año',
            final y => '$y años',
          }),
      _InfoItem(Icons.sports_handball_outlined, 'Mano con la que lanza',
          switch (athlete.dominantHand) {
            'derecha' => 'Derecha',
            'izquierda' => 'Izquierda',
            'ambas' => 'Ambas',
            _ => '—',
          }),
      _InfoItem(Icons.shield_outlined, 'Club o liga',
          (athlete.club ?? '').isNotEmpty ? athlete.club! : '—'),
      _InfoItem(Icons.public_rounded, 'Nacionalidad',
          athlete.nationality.isNotEmpty ? athlete.nationality : '—'),
    ];
    final sizes = athlete.member?.sizes ?? AthleteSizes.empty;
    return _Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, c) {
          final columns = c.maxWidth >= 700 ? 3 : 2;
          final width = (c.maxWidth - (columns - 1) * 12) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 16,
            children: [
              for (final item in items)
                SizedBox(width: width, child: _infoTile(item)),
            ],
          );
        }),
        // Tallas y medidas (implementación deportiva), dentro de la información personal.
        const SizedBox(height: 16),
        const Divider(height: 1, color: AppColors.neutral8),
        const SizedBox(height: 14),
        const Row(children: [
          Icon(Icons.checkroom_outlined, size: 18, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Tallas y medidas',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ]),
        const SizedBox(height: 10),
        AthleteSizesCard(
          sizes: sizes,
          flat: true,
          emptyText: 'El deportista aún no registra sus tallas. Puede completarlas en su perfil.',
        ),
      ]),
    );
  }

  Widget _infoTile(_InfoItem item) => Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary10,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(item.icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.label,
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
                const SizedBox(height: 2),
                Text(item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary)),
              ],
            ),
          ),
        ],
      );

  // ── Rendimiento: último resultado de cada prueba ────────────────────────
  Widget _buildPerformance() {
    final s = _stats;
    if (_statsError && s == null) {
      return _Card(
        child: Row(
          children: [
            const Icon(Icons.cloud_off_rounded, color: AppColors.neutral5),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('No se pudieron cargar las estadísticas.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ),
            TextButton(onPressed: _loadStats, child: const Text('Reintentar')),
          ],
        ),
      );
    }

    String pct(double? v) => v == null ? '—' : '${v.toStringAsFixed(0)}%';
    String count(int n) => n == 1 ? '1 evaluación' : '$n evaluaciones';

    final tiles = [
      _StatTile(
        icon: Icons.fitness_center_rounded,
        color: AppColors.distanceShort,
        bg: AppColors.distanceShortBg,
        label: 'Fuerza',
        value: pct(s?.strengthLast),
        caption: s == null
            ? '…'
            : s.strengthAvg == null
                ? count(s.strengthCount)
                : 'Promedio ${pct(s.strengthAvg)} · ${count(s.strengthCount)}',
      ),
      _StatTile(
        icon: Icons.explore_rounded,
        color: AppColors.distanceMedium,
        bg: AppColors.distanceMediumBg,
        label: 'Dirección',
        value: pct(s?.directionLast),
        caption: s == null ? '…' : count(s.directionCount),
      ),
      _StatTile(
        icon: Icons.track_changes_rounded,
        color: AppColors.distanceLong,
        bg: AppColors.distanceLongBg,
        label: 'SAREMAS+',
        value: s?.saremasLast == null ? '—' : s!.saremasLast!.toStringAsFixed(0),
        suffix: s?.saremasLast == null ? null : '/140',
        caption: s == null ? '…' : count(s.saremasCount),
      ),
    ];

    final macro = s?.macrocycleName;
    return Column(
      children: [
        LayoutBuilder(builder: (context, c) {
          if (c.maxWidth < 520) {
            return Column(
              children: [
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  tiles[i],
                ],
              ],
            );
          }
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: tiles[i]),
                ],
              ],
            ),
          );
        }),
        if (macro != null && macro.isNotEmpty) ...[
          const SizedBox(height: 10),
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.calendar_month_outlined,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Macrociclo: $macro',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 13.5),
                      ),
                    ),
                    if (s?.currentPeriod != null)
                      Text(s!.currentPeriod!,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ((s?.macrocycleProgress ?? 0) / 100).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppColors.neutral8,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
                const SizedBox(height: 4),
                Text('${(s?.macrocycleProgress ?? 0).toStringAsFixed(0)}% completado',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static Color _statusColor(String status) => switch (status) {
        'Lesionado' => AppColors.warning,
        'Inactivo' => AppColors.error,
        _ => AppColors.success,
      };

  static IconData _statusIcon(String status) => switch (status) {
        'Lesionado' => Icons.healing_outlined,
        'Inactivo' => Icons.pause_circle_outline_rounded,
        _ => Icons.check_circle_outline_rounded,
      };
}

// ---------------------------------------------------------------------------
// Datos y widgets auxiliares
// ---------------------------------------------------------------------------

/// Campos de `GET /api/Statistics/AthleteFullDashboard/{athleteId}`.
class _AthleteStats {
  final int strengthCount;
  final double? strengthLast;
  final double? strengthAvg;
  final int directionCount;
  final double? directionLast;
  final int saremasCount;
  final double? saremasLast;
  final String? macrocycleName;
  final double? macrocycleProgress;
  final String? currentPeriod;

  const _AthleteStats({
    required this.strengthCount,
    this.strengthLast,
    this.strengthAvg,
    required this.directionCount,
    this.directionLast,
    required this.saremasCount,
    this.saremasLast,
    this.macrocycleName,
    this.macrocycleProgress,
    this.currentPeriod,
  });

  factory _AthleteStats.fromJson(Map<String, dynamic> j) {
    double? d(String k) => (j[k] as num?)?.toDouble();
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    return _AthleteStats(
      strengthCount: i('strengthEvaluationsCompleted'),
      strengthLast: d('strengthLastScore'),
      strengthAvg: d('strengthAverageEffectiveness'),
      directionCount: i('directionEvaluationsCompleted'),
      directionLast: d('directionLastScore'),
      saremasCount: i('saremasEvaluationsCompleted'),
      saremasLast: d('saremasLastTotalScore'),
      macrocycleName: j['activeMacrocycleName']?.toString(),
      macrocycleProgress: d('macrocycleProgressPercentage'),
      currentPeriod: j['currentPeriod']?.toString(),
    );
  }
}

class _InfoItem {
  final IconData icon;
  final String label;
  final String value;
  const _InfoItem(this.icon, this.label, this.value);
}

/// Disponibilidad del atleta (solo lectura): días, franjas y sesiones por día.
class _AvailabilityCard extends StatefulWidget {
  final String athleteId;
  final String athleteName;
  const _AvailabilityCard({required this.athleteId, required this.athleteName});

  @override
  State<_AvailabilityCard> createState() => _AvailabilityCardState();
}

class _AvailabilityCardState extends State<_AvailabilityCard> {
  late final Future<AvailabilityResult<AthleteAvailability>> _future =
      AvailabilityService.instance.forAthlete(widget.athleteId);

  @override
  Widget build(BuildContext context) {
    final first = widget.athleteName.split(' ').first;
    return FutureBuilder<AvailabilityResult<AthleteAvailability>>(
      future: _future,
      builder: (context, snap) {
        final a = snap.data?.data;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const CircleAvatar(
              backgroundColor: AppColors.primary10,
              child: Icon(Icons.event_available_outlined, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Días de entrenamiento', style: TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  snap.connectionState != ConnectionState.done
                      ? 'Cargando…'
                      : a == null
                          ? (snap.data?.error ?? 'No se pudo cargar')
                          : a.isSet
                              ? 'Cuándo puede entrenar $first: tenlo en cuenta al programar'
                              : '$first aún no ha indicado sus días',
                  style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
              ]),
            ),
          ]),
          if (a != null && a.isSet) ...[
            const SizedBox(height: 12),
            AvailabilityWeekStrip(days: a.days),
            const SizedBox(height: 8),
            for (final d in a.days.where((d) => d.available))
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('${d.name}: ${d.summary}', style: const TextStyle(fontSize: 12.5)),
              ),
            if ((a.notes ?? '').isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('“${a.notes}”',
                  style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
            ],
          ],
        ]);
      },
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.neutral8),
          boxShadow: [
            BoxShadow(
              color: AppColors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: child,
      );
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  final String label;
  final String value;
  final String? suffix;
  final String caption;

  const _StatTile({
    required this.icon,
    required this.color,
    required this.bg,
    required this.label,
    required this.value,
    required this.caption,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4, color: color),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary)),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          text: value,
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.black),
                          children: [
                            if (suffix != null)
                              TextSpan(
                                text: suffix,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      Text(caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;
  final Color? dotColor;

  const _HeaderChip({
    required this.icon,
    required this.label,
    this.highlight = false,
    this.dotColor,
  });

  @override
  Widget build(BuildContext context) {
    final fg = highlight ? AppColors.headerGradientTop : AppColors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.secondary
            : AppColors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: 6),
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            )
          else ...[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: fg),
          ),
        ],
      ),
    );
  }
}

/// Foto del atleta (URL o base64) o sus iniciales.
class _Avatar extends StatelessWidget {
  final String name;
  final String? image;
  const _Avatar({required this.name, this.image});

  @override
  Widget build(BuildContext context) {
    return UserAvatar(
      image: image,
      name: name,
      radius: 42,
      fontSize: 28,
      backgroundColor: AppColors.secondary,
      foregroundColor: AppColors.headerGradientTop,
      borderWidth: 3,
      borderColor: AppColors.white.withValues(alpha: 0.25),
    );
  }
}
