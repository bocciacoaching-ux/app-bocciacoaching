import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/planning_names_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/macrocycle.dart';
import '../../../data/providers/macrocycle_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import '../widgets/macrocycle_export_actions.dart';
import '../widgets/macrocycle_style.dart';
import 'mesocycle_distribution_screen.dart';
import 'team_macrocycle_screen.dart';
import 'macrocycle_detail_screen.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../core/features/feature_keys.dart';
import '../../../data/providers/feature_provider.dart';

/// Lista de macrociclos del equipo seleccionado, agrupados por atleta.
/// Permite crear, ver, exportar a Excel y eliminar.
class MacrocycleListScreen extends StatefulWidget {
  const MacrocycleListScreen({super.key});

  @override
  State<MacrocycleListScreen> createState() => _MacrocycleListScreenState();
}

enum _Filter { all, active, upcoming, finished }

class _MacrocycleListScreenState extends State<MacrocycleListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  _Filter _filter = _Filter.all;

  /// Equipo de la última carga pedida (para recargar si cambia).
  String? _requestedTeamId;
  bool _requested = false;

  /// Lista + detalle en pantallas grandes.
  final _md = MasterDetailController();

  @override
  void initState() {
    super.initState();
    _md.selected.addListener(_onSelected);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await PlanningNamesService.instance.load();
      if (mounted) _reload();
    });
  }

  void _onSelected() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _md.selected.removeListener(_onSelected);
    _md.dispose();
    super.dispose();
  }

  Future<void> _reload() {
    final teamId = context.read<TeamProvider>().selectedTeam?.teamId;
    _requestedTeamId = teamId;
    _requested = true;
    return context.read<MacrocycleProvider>().loadMacrocycles(teamId: teamId);
  }

  Future<void> _openBuilder() async {
    await Navigator.of(context).pushNamed(AppRoutes.macrocycleBuilder);
  }

  /// Pantalla grande: el detalle se abre a la derecha de la lista.
  Future<void> _openDetail(Macrocycle macro) async {
    await _md.open(context, (_) => MacrocycleDetailScreen(macrocycle: macro), key: macro.macrocycleId);
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final team = context.watch<TeamProvider>().selectedTeam;
    final provider = context.watch<MacrocycleProvider>();

    // Si cambia el equipo seleccionado, se recarga la lista.
    if (_requested && team?.teamId != _requestedTeamId) {
      _requestedTeamId = team?.teamId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reload();
      });
    }

    return AppScaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      drawer: const AppDrawer(activeRoute: AppDrawerRoute.macrociclos),
      endDrawer: TeamEndDrawer(onTeamSelected: (t) => context.read<TeamProvider>().selectTeam(t)),
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        leading: AppScaffold.usesPersistentDrawer(context)
            ? null
            : IconButton(tooltip: 'athletes.abrirMenu'.tr,
                icon: Icon(Symbols.menu_rounded, color: AppColors.textSecondary),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
        // La misma barra que las demás secciones: equipo, notificaciones y
        // perfil. El nombre de la sección y sus herramientas van en la tarjeta
        // de arriba de la lista.
        title: TeamSelectorChip(
          teamName: team?.nameTeam ?? 'tablero.sinEquipo'.tr,
          teamFlag: team?.flag ?? '',
          teamSubtitle: team?.country ?? '',
          teamImageUrl: team?.image,
          onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
        ),
        actions: [
          NotificationBell(),
          const ProfileMenuButton(),
          const SizedBox(width: AppSpace.s8),
        ],
      ),
      floatingActionButton: provider.isOffline || team == null
          ? null
          // Con un detalle abierto a la derecha, el botón taparía el detalle.
          : ValueListenableBuilder<int>(
              valueListenable: MasterDetail.openDetails,
              builder: (_, open, __) => open > 0
                  ? const SizedBox.shrink()
                  : FloatingActionButton.extended(
                      onPressed: _openBuilder,
                      backgroundColor: AppColors.primaryFill,
                      foregroundColor: AppColors.white,
                      icon: const Icon(Symbols.add_rounded),
                      label: Text('macrocycleBuilder.nuevoMacrociclo'.tr),
                    ),
            ),
      body: MasterDetailLayout(
        controller: _md,
        masterWidth: 320,
        collapsible: true,
        master: ResponsiveUtils.constrainedContainer(
        maxWidth: AppContentWidth.medium,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
                AppSpace.s16, AppSpace.s16, AppSpace.s16, 96 + MediaQuery.of(context).padding.bottom),
            children: [
              _header(provider, team?.nameTeam),
              const SizedBox(height: AppSpace.s16),
              if (provider.isOffline && provider.hasMacrocycles) ...[
                _offlineBanner(),
                const SizedBox(height: AppSpace.s12),
              ],
              ..._content(provider, team != null),
            ],
          ),
        ),
      ),
      ),
    );
  }

  // ── Encabezado ───────────────────────────────────────────────────

  Widget _header(MacrocycleProvider provider, String? teamName) {
    final macros = provider.macrocycles;
    final active = macros.where((m) => MacroStyle.status(m) == MacroStatus.active).length;
    final athletes = macros.map((m) => m.athleteId).toSet().length;
    return MacroHeader(
      // Con un macrociclo abierto al lado, la tarjeta se achica.
      compact: _md.selected.value != null,
      title: 'menu.macrociclos'.tr,
      subtitle: teamName == null
          ? 'macrocycleList.seleccionaEquipoParaPlanificar'.tr
          : 'macrocycleList.planificacionTemporada'.trParams({'a': '$teamName'}),
      icon: Symbols.calendar_month_rounded,
      chips: [
        MacroHeaderChip(
          icon: Symbols.layers_rounded,
          label: provider.isLoading
              ? 'nav.cargando'.tr
              : macros.length == 1
                  ? 'macrocycleList.n1Macrociclo'.tr
                  : 'macrocycleList.macrociclos'.trParams({'a': '${macros.length}'}),
        ),
        MacroHeaderChip(
          icon: Symbols.play_circle_rounded,
          label: active == 1 ? 'macrocycleList.n1Curso'.tr : 'macrocycleList.curso'.trParams({'a': '$active'}),
          highlight: active > 0,
        ),
        MacroHeaderChip(
          icon: Symbols.people_outline_rounded,
          label: athletes == 1 ? 'macrocycleList.n1Atleta'.tr : 'macrocycleList.atletas'.trParams({'a': '$athletes'}),
        ),
      ],
      // Herramientas de la sección, con nombre (antes eran íconos sueltos en la barra).
      bottom: teamName == null
          ? null
          : Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
              AppButton.inverse(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TeamMacrocycleListScreen()),
                ),
                size: AppButtonSize.sm,
                icon: const Icon(Symbols.calendar_view_month_rounded, size: 16),
                child: Text('ml.vistaEquipo'.tr),
              ),
              AppButton.inverse(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MesocycleDistributionScreen()),
                ),
                size: AppButtonSize.sm,
                icon: const Icon(Symbols.tune_rounded, size: 16),
                child: Text('ml.distribucion'.tr),
              ),
            ]),
    );
  }

  Widget _offlineBanner() {
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(Symbols.cloud_off_rounded, color: AppColors.warning, size: 20),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              'macrocycleList.sinConexionEstasViendo'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.warning, height: 1.35),
            ),
          ),
          TextButton(onPressed: _reload, child: Text('ic.reintentar'.tr)),
        ],
      ),
    );
  }

  // ── Contenido ────────────────────────────────────────────────────

  List<Widget> _content(MacrocycleProvider provider, bool hasTeam) {
    if (provider.isLoading && !provider.hasMacrocycles) {
      return [
        Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpace.s48),
          child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
        ),
      ];
    }
    if (!provider.hasMacrocycles) {
      if (!hasTeam || provider.errorMessage != null) {
        return [
          _emptyState(
            icon: hasTeam ? Symbols.cloud_off_rounded : Symbols.groups_rounded,
            title: hasTeam ? 'macrocycleList.noPudieronCargar'.tr : 'macrocycleList.sinEquipoSeleccionado'.tr,
            message: provider.errorMessage ??
                'macrocycleList.eligeEquipoMenuPara'.tr,
            action: hasTeam
                ? AppButton.secondary(onPressed: _reload, icon: const Icon(Symbols.refresh_rounded), child: Text('ic.reintentar'.tr))
                : null,
          ),
        ];
      }
      return [
        _emptyState(
          icon: Symbols.calendar_month_rounded,
          title: 'macrocycleList.aunNoHayMacrociclos'.tr,
          message:
              'macrocycleList.creaPrimeroEligesAtleta'.tr,
          action: AppButton.primary(onPressed: _openBuilder, icon: const Icon(Symbols.add_rounded), child: Text('microcycleOverview.crearMacrociclo'.tr)),
        ),
      ];
    }

    final filtered = provider.macrocycles.where((m) {
      final status = MacroStyle.status(m);
      return switch (_filter) {
        _Filter.all => true,
        _Filter.active => status == MacroStatus.active,
        _Filter.upcoming => status == MacroStatus.upcoming,
        _Filter.finished => status == MacroStatus.finished,
      };
    }).toList();

    final grouped = <String, List<Macrocycle>>{};
    for (final macro in filtered) {
      final key = macro.athleteName.trim().isEmpty ? 'macrocycleList.sinAtleta'.tr : macro.athleteName.trim();
      grouped.putIfAbsent(key, () => []).add(macro);
    }
    final athletes = grouped.keys.toList()..sort();

    return [
      _filters(provider),
      const SizedBox(height: AppSpace.s12),
      if (filtered.isEmpty)
        _emptyState(
          icon: Symbols.filter_alt_off_rounded,
          title: 'athletes.sinResultados'.tr,
          message: 'macrocycleList.noHayMacrociclosCon'.tr,
        ),
      for (final athlete in athletes) ...[
        _athleteHeader(athlete, grouped[athlete]!.length),
        for (final macro in grouped[athlete]!) _macroCard(macro, provider),
        const SizedBox(height: AppSpace.s8),
      ],
    ];
  }

  Widget _filters(MacrocycleProvider provider) {
    int count(MacroStatus s) =>
        provider.macrocycles.where((m) => MacroStyle.status(m) == s).length;
    final active = count(MacroStatus.active), upcoming = count(MacroStatus.upcoming), finished = count(MacroStatus.finished);
    final options = <(_Filter, String, int)>[
      (_Filter.all, 'ovw.todos'.trParams({'a': '${provider.macrocycles.length}'}), provider.macrocycles.length),
      (_Filter.active, 'macrocycleList.curso2'.trParams({'a': '$active'}), active),
      (_Filter.upcoming, 'macrocycleList.proximos'.trParams({'a': '$upcoming'}), upcoming),
      (_Filter.finished, 'ml.finalizados'.trParams({'a': '$finished'}), finished),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (value, label, n) in options)
            // Un estado sin macrociclos no se ofrece (salvo que ya esté elegido).
            if (n > 0 || value == _Filter.all || value == _filter)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s8),
              child: ChoiceChip(
                label: Text(label),
                selected: _filter == value,
                showCheckmark: false,
                selectedColor: AppColors.primaryFill,
                backgroundColor: AppColors.surface,
                labelStyle: TextStyle(
                  fontSize: AppType.label,
                  fontWeight: FontWeight.w600,
                  color: _filter == value ? AppColors.white : AppColors.textPrimary,
                ),
                side: BorderSide(
                    color: _filter == value ? AppColors.primary : AppColors.border),
                onSelected: (_) => setState(() => _filter = value),
              ),
            ),
        ],
      ),
    );
  }

  Widget _athleteHeader(String name, int count) {
    final initials = name
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return Padding(
      padding: const EdgeInsets.only(left: AppSpace.s2, bottom: AppSpace.s8, top: AppSpace.s4),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.secondary,
            child: Text(initials,
                style: TextStyle(
                    fontSize: AppType.label,
                    fontWeight: FontWeight.bold,
                    color: AppColors.onSecondary)),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(name,
                style: TextStyle(
                    fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
          ),
          MacroTag(label: '$count', color: AppColors.primary),
        ],
      ),
    );
  }

  /// El macro lo edita otro entrenador del atleta (este solo lo ve y propone cambios).
  bool _editedByOther(Macrocycle macro) {
    final me = context.read<SessionProvider>().session?.userId;
    return me != null && macro.coachId != null && macro.coachId!.isNotEmpty && macro.coachId != me;
  }

  Widget _macroCard(Macrocycle macro, MacrocycleProvider provider) {
    final status = MacroStyle.status(macro);
    final byOther = _editedByOther(macro);
    final week = MacroStyle.currentWeek(macro);
    final totalWeeks = macro.weekCount;
    final today = DateTime.now();
    final nextEvent = ([...macro.events]..sort((a, b) => a.startDate.compareTo(b.startDate)))
        .where((e) => !e.endDate.isBefore(DateTime(today.year, today.month, today.day)))
        .firstOrNull;

    String progressText;
    switch (status) {
      case MacroStatus.active:
        progressText = 'macrocycleDetail.semana'.trParams({'a': '${week ?? '-'}', 'b': '$totalWeeks'});
      case MacroStatus.upcoming:
        final days = DateTime(macro.startDate.year, macro.startDate.month, macro.startDate.day)
            .difference(DateTime(today.year, today.month, today.day))
            .inDays;
        progressText = days == 1 ? 'macrocycleList.empiezaManana'.tr : 'macrocycleList.empiezaDias'.trParams({'a': '$days'});
      case MacroStatus.finished:
        progressText = 'macrocycleList.finalizo'.trParams({'a': '${MacroStyle.dateYear(macro.endDate)}'});
    }

    return MacroCard(
      margin: const EdgeInsets.only(bottom: AppSpace.s12),
      accent: status.color,
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s8, AppSpace.s16),
      onTap: () => _openDetail(macro),
      selected: _md.isSelected(macro.macrocycleId),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.primary10,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(Symbols.calendar_month_rounded,
                    color: AppColors.primary, size: 24),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(spacing: AppSpace.s6, runSpacing: AppSpace.s4, children: [
                      MacroStatusTag(status),
                      if (macro.isArchived)
                        MacroTag(label: 'mt.archivado'.tr, color: AppColors.iconMuted, icon: Symbols.inventory_2_rounded),
                      if (byOther)
                        MacroTag(
                          label: 'ml.loEdita'.trParams({'a': (macro.editorName ?? 'ml.otroEntrenador'.tr).split(' ').first}),
                          color: AppColors.chart3,
                          icon: Symbols.visibility_rounded,
                        ),
                    ]),
                    const SizedBox(height: AppSpace.s6),
                    Text(
                      macro.name,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textStrong),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(
                      MacroStyle.range(macro.startDate, macro.endDate),
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              _menu(macro, provider),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: AppSpace.s12),
                MacroPeriodBar(macrocycle: macro, height: 10),
                const SizedBox(height: AppSpace.s8),
                Row(
                  children: [
                    Icon(status.icon, size: 14, color: status.color),
                    const SizedBox(width: AppSpace.s6),
                    Expanded(
                      child: Text(progressText,
                          style: TextStyle(
                              fontSize: AppType.label, fontWeight: FontWeight.w600, color: status.color)),
                    ),
                    Text('macrocycleList.semanas'.trParams({'a': '$totalWeeks'}),
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ],
                ),
                const SizedBox(height: AppSpace.s12),
                Wrap(
                  spacing: AppSpace.s6,
                  runSpacing: AppSpace.s6,
                  children: [
                    // El modelo por bloques (ATR) no tiene etapas.
                    if (!macro.isBlockModel) _pill(Symbols.layers_rounded, 'ml.nEtapas'.trParams({'a': '${macro.periods.length}'})),
                    _pill(Symbols.view_week_rounded, 'ml.nMesociclos'.trParams({'a': '${macro.mesocycleCount}'})),
                    if (macro.isBlockModel) _pill(Symbols.view_week_rounded, 'macrocycleDetail.bloquesAtr'.tr),
                    _pill(Symbols.event_rounded, 'macrocycleDetail.eventos2'.trParams({'a': '${macro.events.length}'})),
                  ],
                ),
                if (nextEvent != null) ...[
                  const SizedBox(height: AppSpace.s12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
                    decoration: BoxDecoration(
                      color: MacroStyle.event(nextEvent.type).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      children: [
                        Icon(MacroStyle.eventIcon(nextEvent.type),
                            size: 16, color: MacroStyle.event(nextEvent.type)),
                        const SizedBox(width: AppSpace.s8),
                        Expanded(
                          child: Text(
                            'macrocycleList.proximo'.trParams({'a': '${nextEvent.name}', 'b': '${MacroStyle.date(nextEvent.startDate)}'}),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: AppType.label, color: AppColors.textPrimary),
                          ),
                        ),
                        MacroTag(
                          label: nextEvent.type.label,
                          color: MacroStyle.event(nextEvent.type),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.iconMuted),
          const SizedBox(width: AppSpace.s4),
          Text(label,
              style: TextStyle(
                  fontSize: AppType.caption, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  Widget _menu(Macrocycle macro, MacrocycleProvider provider) {
    PopupMenuItem<String> item(String value, IconData icon, String label, {Color? color}) =>
        PopupMenuItem<String>(
          value: value,
          child: Row(
            children: [
              Icon(icon, size: 18, color: color ?? AppColors.textSecondary),
              const SizedBox(width: AppSpace.s8),
              Text(label, style: TextStyle(color: color)),
            ],
          ),
        );
    return PopupMenuButton<String>(
      tooltip: 'mi.opciones'.tr,
      icon: Icon(Symbols.more_vert_rounded, color: AppColors.iconMuted),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      onSelected: (value) {
        switch (value) {
          case 'view':
            _openDetail(macro);
          case 'export':
            exportMacrocycleToExcel(context, macro);
          case 'share':
            exportMacrocycleToExcel(context, macro, share: true);
          case 'delete':
            _confirmDelete(macro, provider);
        }
      },
      itemBuilder: (_) => [
        item('view', Symbols.visibility_rounded, 'profile.verDetalle'.tr),
        if (!context.read<FeatureProvider>().isHidden(FeatureKeys.coachMacrocyclesExport)) ...[
          item('export', Symbols.table_view_rounded, 'teamMacrocycle.exportarExcel'.tr, color: AppColors.primary),
          item('share', Symbols.share_rounded, 'macrocycleDetail.compartirExcel'.tr),
        ],
        if (!provider.isOffline && !_editedByOther(macro)) ...[
          const PopupMenuDivider(),
          item('delete', Symbols.delete_outline_rounded, 'privacySecurity.eliminar'.tr, color: AppColors.error),
        ],
      ],
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) {
    return MacroCard(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s24, vertical: AppSpace.s32),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.s16),
            decoration: BoxDecoration(
              color: AppColors.primary10,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: AppColors.primary),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: AppType.bodyLg, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
          const SizedBox(height: AppSpace.s8),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.45)),
          if (action != null) ...[
            const SizedBox(height: AppSpace.s20),
            action,
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDelete(Macrocycle macro, MacrocycleProvider provider) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        icon: Icon(Symbols.delete_outline_rounded, color: AppColors.error, size: 32),
        title: Text('macrocycleList.eliminarMacrociclo'.tr),
        content: Text(
          'macrocycleList.eliminaraConSusEtapas'.trParams({'a': '${macro.name}', 'b': '${macro.athleteName}'}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('comun.cancelar'.tr),
          ),
          AppButton.danger(onPressed: () => Navigator.of(ctx).pop(true), child: Text('privacySecurity.eliminar'.tr)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final error = await provider.deleteMacrocycle(macro);
    if (!mounted) return;
    showMacroSnack(
      context,
      error ?? 'ml.eliminado'.trParams({'a': macro.name}),
      error: error != null,
      success: error == null,
    );
  }
}
