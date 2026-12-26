import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../../core/reports/athlete_career.dart';
import '../../../core/services/statistics_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../shared/views/evaluations_screen.dart'
    show EvaluationAthlete, EvaluationPicker;
import 'athletes_screen.dart' show Athlete, athleteStatusText;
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
import '../../../core/services/team_membership_service.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../shared/views/athlete_evaluation_history_screen.dart';
import '../../shared/widgets/data_share_sheet.dart';
import '../../athlete/views/availability_screen.dart' show AvailabilityWeekStrip;
import '../widgets/athlete_availability_dialog.dart' show availabilityTotals;
import '../../../core/theme/app_dimens.dart';
import '../widgets/athlete_health_restrictions.dart';
import '../../../shared/widgets/app_button.dart';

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

  void _openHistory() => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => AthleteEvaluationHistoryScreen(athleteId: athlete.id, athleteName: athlete.name),
      ));

  /// Quita al deportista del equipo seleccionado. Sus evaluaciones no se borran.
  Future<void> _removeFromTeam() async {
    final teams = context.read<TeamProvider>();
    final team = teams.selectedTeam;
    if (team == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('athleteProfile.quitar'.trParams({'a': '${athlete.name}', 'b': '${team.nameTeam}'})),
        content: Text(
          'athleteProfile.dejarasVerSuInformacion'.tr,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text('bn.volver'.tr)),
          AppButton.danger(onPressed: () => Navigator.of(c).pop(true), child: Text('eq.quitar'.tr)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await TeamMembershipService.instance.removeAthlete(team.teamId, athlete.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(AppNotice.snackBar(
      r.ok ? (r.message ?? 'athleteProfile.deportistaQuitadoEquipo'.tr) : r.error!,
      type: r.ok ? NoticeType.success : NoticeType.error,
    ));
    if (!r.ok) return;
    await teams.fetchMembers(team.teamId);
    if (mounted) Navigator.of(context).pop(true);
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
                      AppSpace.s16, AppSpace.s20, AppSpace.s16, AppSpace.s32 + MediaQuery.of(context).padding.bottom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Restricciones del equipo biomédico (si las hay).
                      AthleteHealthRestrictionsCard(athleteId: athlete.id),
                      _sectionTitle('athleteProfile.informacion'.tr),
                      _buildInfoCard(),
                      const SizedBox(height: AppSpace.s12),
                      // Prueba de tiempo de 10 bolas → tiempo por bola → VPM.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Symbols.timer_rounded, color: AppColors.primary),
                          ),
                          title: Text('athleteProfile.calculoVpm'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'athleteProfile.pruebaTiempo10Bolas'.tr),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ThrowTimeScreen(
                                athleteId: athlete.id, athleteName: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Historial: sus evaluaciones de todos los equipos (también anteriores).
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Symbols.history_rounded, color: AppColors.primary),
                          ),
                          title: Text('athleteProfile.historialEvaluaciones'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text('athleteProfile.todasSusEvaluacionesTambien'.tr),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: _openHistory,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Logros del atleta (solo lectura): medallas y torneos.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.medalGold.withAlpha(0x1F),
                            child: Icon(Symbols.emoji_events_rounded, color: AppColors.medalGold),
                          ),
                          title: Text('athleteProfile.logros'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'athleteProfile.medallasTorneosPorNivel'.tr),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => AchievementsScreen(
                                args: AchievementsArgs(
                                    athleteId: athlete.id, athleteName: athlete.name)),
                          )),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Hoja de vida deportiva: logros y participaciones en PDF o Excel.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Symbols.workspace_premium_rounded, color: AppColors.primary),
                          ),
                          title: Text('athleteProfile.hojaVidaDeportiva'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'athleteProfile.exportaSusLogrosParticipaciones'.tr),
                          trailing: const Icon(Symbols.download_rounded),
                          onTap: () => _exportCareer(teamName),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Cómo percibe el atleta cada componente frente a la calificación del entrenador.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.chart3Bg,
                            child: Icon(Symbols.compare_arrows_rounded, color: AppColors.chart3),
                          ),
                          title: Text('athleteProfile.atletaVsEntrenador'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'athleteProfile.comparaSuRpeComo'.tr),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => RatingComparisonScreen(
                                athleteId: athlete.id, athleteName: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Intensidad que esperabas de cada sesión vs. el RPE que reportó.
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.primary10,
                            child: Icon(Symbols.speed_rounded, color: AppColors.primary),
                          ),
                          title: Text('athleteProfile.calibracionIntensidad'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'athleteProfile.loEsperabasCadaSesion'.tr),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => IntensityCalibrationScreen.athlete(
                                athleteId: athlete.id, title: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Bocias del atleta: ficha, rendimiento con cada cambio y, en BC3, la calibración (solo lectura).
                      _Card(
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.chart2Bg,
                            child: Icon(Symbols.sports_baseball_rounded, color: AppColors.chart2),
                          ),
                          title: Text('athleteProfile.boccias'.tr,
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'athleteProfile.susBolasMarcaDureza'.tr),
                          trailing: const Icon(Symbols.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => BocciaCalibrationScreen(
                                athleteId: athlete.id, athleteName: athlete.name),
                          )),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s12),
                      // Días en que el atleta puede entrenar (guía para programar sus sesiones).
                      _Card(child: _AvailabilityCard(athleteId: athlete.id, athleteName: athlete.name)),
                      const SizedBox(height: AppSpace.s24),
                      _sectionTitle('menu.rendimiento'.tr,
                          trailing: _loadingStats
                              ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: AppColors.primary),
                                )
                              : IconButton(
                                  tooltip: 'ticketDetail.actualizar'.tr,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: _loadStats,
                                  icon: Icon(Symbols.refresh_rounded,
                                      size: 20, color: AppColors.iconMuted),
                                )),
                      _buildPerformance(),
                      const SizedBox(height: AppSpace.s24),
                      _sectionTitle('athleteProfile.evaluaciones'.trParams({'a': '$_firstName'})),
                      Padding(
                        padding: EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s12),
                        child: Text(
                          'athleteProfile.eligePruebaAtletaQuedara'.tr,
                          style: TextStyle(
                              fontSize: AppType.bodySm,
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
      elevation: AppElevation.none,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.xl)),
      ),
      clipBehavior: Clip.antiAlias,
      leading: IconButton(
        tooltip: 'bn.volver'.tr,
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Symbols.arrow_back_ios_new_rounded,
            color: AppColors.white, size: 20),
      ),
      actions: [
        PopupMenuButton<String>(
          tooltip: 'mi.opciones'.tr,
          icon: const Icon(Symbols.more_vert_rounded, color: AppColors.white),
          onSelected: (v) => switch (v) {
            'share' => showDataShareSheet(context,
                athleteId: athlete.id, athleteName: athlete.name, mode: DataShareMode.coachShare),
            'history' => _openHistory(),
            _ => _removeFromTeam(),
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'share',
              child: Row(children: [Icon(Symbols.share_rounded, size: 18), SizedBox(width: AppSpace.s8), Text('athleteProfile.compartirInformacion'.tr)]),
            ),
            PopupMenuItem(
              value: 'history',
              child: Row(children: [Icon(Symbols.history_rounded, size: 18), SizedBox(width: AppSpace.s8), Text('athleteProfile.historialEvaluaciones'.tr)]),
            ),
            PopupMenuItem(
              value: 'remove',
              child: Row(children: [
                Icon(Symbols.person_remove_rounded, size: 18, color: AppColors.error),
                const SizedBox(width: AppSpace.s8),
                Text('athleteProfile.quitarEquipo'.tr, style: TextStyle(color: AppColors.error)),
              ]),
            ),
          ],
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
                fontSize: AppType.bodyLg,
                fontWeight: FontWeight.bold),
          ),
        );
      }),
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: Container(
          decoration: BoxDecoration(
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
                child: Icon(Symbols.sports_baseball_rounded,
                    size: 200, color: AppColors.white.withValues(alpha: 0.06)),
              ),
              SafeArea(
                bottom: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s40, AppSpace.s20, AppSpace.s16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Avatar(name: athlete.name, image: athlete.image),
                        const SizedBox(height: AppSpace.s12),
                        VerifiedName(
                          athlete.name,
                          verified: athlete.member?.isVerified == true,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          sealSize: 20,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: AppType.title,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                          ),
                        ),
                        if (athlete.member?.isVerified == true) ...[
                          const SizedBox(height: AppSpace.s6),
                          VerifiedBadge(
                            name: athlete.name,
                            summary: athlete.member?.verifiedSummary,
                            verifiedAt: athlete.member?.verifiedDate,
                          ),
                        ],
                        if (hasMedals) const SizedBox(height: AppSpace.s8),
                        AthleteMedals(
                            athleteId: athlete.id,
                            size: 30,
                            alignment: WrapAlignment.center),
                        if (teamName != null && teamName.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.s2),
                          Text(
                            teamName,
                            style: TextStyle(
                                color: AppColors.onColorMuted, fontSize: AppType.bodySm),
                          ),
                        ],
                        const SizedBox(height: AppSpace.s12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: AppSpace.s8,
                          runSpacing: AppSpace.s8,
                          children: [
                            if (athlete.classification.isNotEmpty)
                              _HeaderChip(
                                icon: Symbols.workspace_premium_rounded,
                                label: athlete.classification,
                                highlight: true,
                              ),
                            _HeaderChip(
                              icon: _statusIcon(athlete.status),
                              label: athlete.status.isEmpty
                                  ? 'profile.activo'.tr
                                  : athleteStatusText(athlete.status),
                              dotColor: _statusColor(athlete.status),
                            ),
                            if (athlete.nationality.isNotEmpty)
                              _HeaderChip(
                                icon: Symbols.flag_rounded,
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
        padding: const EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: AppType.bodyLg,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textStrong,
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
      _InfoItem(Symbols.workspace_premium_rounded, 'comp.clasificacion'.tr,
          athlete.classification.isNotEmpty ? athlete.classification : '—'),
      _InfoItem(Symbols.cake_rounded, 'ap.edad'.tr,
          athlete.age > 0 ? 'athleteProfile.anos'.trParams({'a': '${athlete.age}'}) : '—'),
      _InfoItem(Symbols.flag_rounded, 'athleteProfile.boccia'.tr,
          switch (athlete.yearsInSport) {
            null => '—',
            0 => 'athleteProfile.menosAno'.tr,
            1 => 'editProfile.n1Ano'.tr,
            final y => 'athleteProfile.anos'.trParams({'a': '$y'}),
          }),
      _InfoItem(Symbols.sports_handball_rounded, 'editProfile.manoConLanza'.tr,
          switch (athlete.dominantHand) {
            'derecha' => 'eh.derecha'.tr,
            'izquierda' => 'eh.izquierda'.tr,
            'ambas' => 'eh.ambas'.tr,
            _ => '—',
          }),
      _InfoItem(Symbols.shield_rounded, 'editProfile.clubLiga'.tr,
          (athlete.club ?? '').isNotEmpty ? athlete.club! : '—'),
      _InfoItem(Symbols.public_rounded, 'ap.nacionalidad'.tr,
          athlete.nationality.isNotEmpty ? athlete.nationality : '—'),
    ];
    final sizes = athlete.member?.sizes ?? AthleteSizes.empty;
    return _Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        LayoutBuilder(builder: (context, c) {
          final columns = c.maxWidth >= 700 ? 3 : 2;
          final width = (c.maxWidth - (columns - 1) * 12) / columns;
          return Wrap(
            spacing: AppSpace.s12,
            runSpacing: AppSpace.s16,
            children: [
              for (final item in items)
                SizedBox(width: width, child: _infoTile(item)),
            ],
          );
        }),
        // Tallas y medidas (implementación deportiva), dentro de la información personal.
        const SizedBox(height: AppSpace.s16),
        Divider(height: 1, color: AppColors.border),
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          Icon(Symbols.checkroom_rounded, size: 18, color: AppColors.primary),
          SizedBox(width: AppSpace.s8),
          Text('editProfile.tallasMedidas'.tr,
              style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
        ]),
        const SizedBox(height: AppSpace.s8),
        AthleteSizesCard(
          sizes: sizes,
          flat: true,
          emptyText: 'athleteProfile.deportistaAunNoRegistra'.tr,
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
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(item.icon, size: 20, color: AppColors.primary),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.label,
                    style: TextStyle(
                        fontSize: AppType.caption, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s2),
                Text(item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: AppType.body,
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
            Icon(Symbols.cloud_off_rounded, color: AppColors.iconMuted),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text('athleteProfile.noPudieronCargarEstadisticas'.tr,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
            ),
            TextButton(onPressed: _loadStats, child: Text('ic.reintentar'.tr)),
          ],
        ),
      );
    }

    String pct(double? v) => v == null ? '—' : '${v.toStringAsFixed(0)}%';
    String count(int n) => n == 1 ? 'athleteProfile.n1Evaluacion'.tr : 'athleteEvaluations.evaluaciones'.trParams({'a': '$n'});

    final tiles = [
      _StatTile(
        icon: Symbols.fitness_center_rounded,
        color: AppColors.distanceShort,
        bg: AppColors.distanceShortBg,
        label: 'tablero.fuerza'.tr,
        value: pct(s?.strengthLast),
        caption: s == null
            ? '…'
            : s.strengthAvg == null
                ? count(s.strengthCount)
                : 'athleteProfile.promedio'.trParams({'a': '${pct(s.strengthAvg)}', 'b': '${count(s.strengthCount)}'}),
      ),
      _StatTile(
        icon: Symbols.explore_rounded,
        color: AppColors.distanceMedium,
        bg: AppColors.distanceMediumBg,
        label: 'tablero.direccion'.tr,
        value: pct(s?.directionLast),
        caption: s == null ? '…' : count(s.directionCount),
      ),
      _StatTile(
        icon: Symbols.track_changes_rounded,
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
                  if (i > 0) const SizedBox(height: AppSpace.s8),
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
                  if (i > 0) const SizedBox(width: AppSpace.s8),
                  Expanded(child: tiles[i]),
                ],
              ],
            ),
          );
        }),
        if (macro != null && macro.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Symbols.calendar_month_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(
                        'athleteProfile.macrociclo'.trParams({'a': '$macro'}),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: AppType.bodySm),
                      ),
                    ),
                    if (s?.currentPeriod != null)
                      Text(s!.currentPeriod!,
                          style: TextStyle(
                              fontSize: AppType.label, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: AppSpace.s8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: LinearProgressIndicator(
                    value: ((s?.macrocycleProgress ?? 0) / 100).clamp(0.0, 1.0),
                    minHeight: 7,
                    backgroundColor: AppColors.surfaceVariant,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.primary),
                  ),
                ),
                const SizedBox(height: AppSpace.s4),
                Text('athleteProfile.completado'.trParams({'a': '${(s?.macrocycleProgress ?? 0).toStringAsFixed(0)}'}),
                    style: TextStyle(
                        fontSize: AppType.caption, color: AppColors.textSecondary)),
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
        'Lesionado' => Symbols.healing_rounded,
        'Inactivo' => Symbols.pause_circle_rounded,
        _ => Symbols.check_circle_rounded,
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

  /// «Juan puede entrenar 4 días a la semana: tenlo en cuenta al programar».
  static String _daysLine(String first, int days) => 'disp.puedeEntrenar'.trParams({
        'nombre': first,
        'cantidad': '$days',
        'unidad': days == 1 ? 'disp.diaSemana'.tr : 'disp.diasSemana'.tr,
      });

  @override
  Widget build(BuildContext context) {
    final first = widget.athleteName.split(' ').first;
    return FutureBuilder<AvailabilityResult<AthleteAvailability>>(
      future: _future,
      builder: (context, snap) {
        final a = snap.data?.data;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              backgroundColor: AppColors.primary10,
              child: Icon(Symbols.event_available_rounded, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('disp.titulo'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  snap.connectionState != ConnectionState.done
                      ? 'nav.cargando'.tr
                      : a == null
                          ? (snap.data?.error ?? 'athleteProfile.noPudoCargar'.tr)
                          : a.isSet
                              ? _daysLine(first, availabilityTotals(a.days).days)
                              : 'athleteProfile.aunNoHaIndicado'.trParams({'a': '$first'}),
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ]),
            ),
          ]),
          if (a != null && a.isSet) ...[
            const SizedBox(height: AppSpace.s12),
            AvailabilityWeekStrip(days: a.days),
            const SizedBox(height: AppSpace.s8),
            for (final d in a.days.where((d) => d.available))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.s2),
                child: Text('${d.name}: ${d.summary}', style: const TextStyle(fontSize: AppType.label)),
              ),
            if ((a.notes ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.s6),
              Text('“${a.notes}”',
                  style: TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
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
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
          boxShadow: AppShadow.sm,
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
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
        boxShadow: AppShadow.sm,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4, color: color),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s12, AppSpace.s12, AppSpace.s12, AppSpace.s12),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: TextStyle(
                              fontSize: AppType.label,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary)),
                      const SizedBox(height: AppSpace.s2),
                      Text.rich(
                        TextSpan(
                          text: value,
                          style: TextStyle(
                              fontSize: AppType.title,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textStrong),
                          children: [
                            if (suffix != null)
                              TextSpan(
                                text: suffix,
                                style: TextStyle(
                                    fontSize: AppType.bodySm,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary),
                              ),
                          ],
                        ),
                      ),
                      Text(caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: AppType.caption, color: AppColors.textSecondary)),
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
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.secondary
            : AppColors.onColorOverlay,
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null)
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(right: AppSpace.s6),
              decoration:
                  BoxDecoration(color: dotColor, shape: BoxShape.circle),
            )
          else ...[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: AppSpace.s6),
          ],
          Text(
            label,
            style: TextStyle(
                fontSize: AppType.label, fontWeight: FontWeight.w600, color: fg),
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
      fontSize: AppType.headlineLg,
      backgroundColor: AppColors.secondary,
      foregroundColor: AppColors.primaryStrong,
      borderWidth: 3,
      borderColor: AppColors.white.withValues(alpha: 0.25),
    );
  }
}
