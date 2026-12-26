import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../../data/models/team_member.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../shared/widgets/athlete_medals.dart';
import '../../../core/reports/athlete_career.dart';
import '../../../core/reports/report_file_saver.dart';
import '../../../core/reports/training_excel_export.dart';
import '../widgets/athlete_add_dialogs.dart';
import '../widgets/athlete_career_export.dart';
import '../widgets/macrocycle_style.dart';

import '../../../shared/widgets/notification_ui.dart';
import '../../../shared/widgets/master_detail.dart';
import '../../../shared/widgets/verified_badge.dart';
import 'athlete_profile_screen.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
// ---------------------------------------------------------------------------
// Modelo UI de atleta (construido a partir de TeamMember de la API)
// ---------------------------------------------------------------------------
class Athlete {
  final String id;
  final String name;
  final String classification; // BC1, BC2, BC3, BC4
  final String nationality;
  final String flag;
  final int age;
  final String position;
  final String status; // 'Activo' | 'Inactivo'
  final double avgScore;
  final String? image;

  /// Años en la boccia, mano con la que lanza y club (null si no los registró).
  final int? yearsInSport;
  final String? dominantHand;
  final String? club;

  /// Datos completos del miembro (para la hoja de vida deportiva).
  final TeamMember? member;

  const Athlete({
    required this.id,
    required this.name,
    required this.classification,
    required this.nationality,
    this.flag = '',
    this.age = 0,
    this.position = '',
    required this.status,
    this.avgScore = 0.0,
    this.image,
    this.yearsInSport,
    this.dominantHand,
    this.club,
    this.member,
  });

  /// Crea un [Athlete] a partir de un [TeamMember] de la API.
  factory Athlete.fromTeamMember(TeamMember m) {
    return Athlete(
      id: m.userId.toString(),
      name: m.fullName,
      classification: m.category ?? '',
      nationality: m.country ?? '',
      status: m.statusLabel,
      image: m.image,
      age: m.age ?? 0,
      yearsInSport: m.yearsInSport,
      dominantHand: m.dominantHand,
      club: m.club,
      member: m,
    );
  }
}

// ---------------------------------------------------------------------------
// Hoja de vida deportiva (exportar logros y participaciones)
// ---------------------------------------------------------------------------
void _exportCareer(BuildContext context, Athlete a) {
  final teamName = context.read<TeamProvider>().selectedTeam?.nameTeam;
  final m = a.member;
  final profile = m != null
      ? AthleteCareerProfile.fromMember(m, teamName: teamName)
      : AthleteCareerProfile(
          athleteId: a.id,
          name: a.name,
          teamName: teamName,
          category: a.classification.isEmpty ? null : a.classification,
          club: a.club,
          country: a.nationality.isEmpty ? null : a.nationality,
          dominantHand: a.dominantHand,
          active: a.status != 'Inactivo',
        );
  showAthleteCareerExport(context, profile);
}

/// Botón para exportar la hoja de vida deportiva del deportista.
class _CareerButton extends StatelessWidget {
  final Athlete athlete;
  final double size;
  const _CareerButton({required this.athlete, this.size = 34});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'athletes.exportarHojaVidaDeportiva'.tr,
        child: Material(
          color: AppColors.primary10,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _exportCareer(context, athlete),
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(Symbols.workspace_premium_rounded, size: size * 0.53, color: AppColors.primary),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Colores de estado
// ---------------------------------------------------------------------------
Color _statusColor(String status) {
  switch (status) {
    case 'Lesionado':
      return AppColors.warning;
    case 'Inactivo':
      return AppColors.iconMuted;
    default:
      return AppColors.success;
  }
}

Color _statusBg(String status) => _statusColor(status).withAlpha(28);

// ---------------------------------------------------------------------------
// Pantalla principal
// ---------------------------------------------------------------------------
class AthletesScreen extends StatefulWidget {
  final String teamName;
  final String teamFlag;
  final String teamSubtitle;

  /// Abre «Invitar atleta» apenas se muestra la pantalla (primeros pasos:
  /// después de crear el equipo, se sigue directo a invitar).
  final bool openInvite;

  const AthletesScreen({
    super.key,
    required this.teamName,
    required this.teamFlag,
    required this.teamSubtitle,
    this.openInvite = false,
  });

  @override
  State<AthletesScreen> createState() => _AthletesScreenState();
}

enum _ViewMode { cards, table }

class _AthletesScreenState extends State<AthletesScreen> {
  _ViewMode _viewMode = _ViewMode.table;
  String _search = '';
  String? _filterStatus; // null = todos

  // Equipo activo (puede cambiar desde el endDrawer)
  late String _selectedTeam;
  late String _selectedFlag;
  late String _selectedSubtitle;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  bool _fabOpen = false;

  @override
  void initState() {
    super.initState();
    _selectedTeam    = widget.teamName;
    _selectedFlag    = widget.teamFlag;
    _selectedSubtitle = widget.teamSubtitle;

    // Si aún no se han cargado los miembros, cargarlos del equipo seleccionado.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tp = context.read<TeamProvider>();
      if (tp.selectedTeam != null && tp.members.isEmpty && !tp.isMembersLoading) {
        tp.fetchMembers(tp.selectedTeam!.teamId);
      }
      if (widget.openInvite && mounted) _showInviteAthleteSheet();
    });
  }

  /// Convierte los miembros del provider en la lista UI [Athlete] filtrada.
  List<Athlete> get _filtered {
    final tp = context.read<TeamProvider>();
    final all = tp.members.map(Athlete.fromTeamMember).toList();
    return all.where((a) {
      final matchSearch = _search.isEmpty ||
          a.name.toLowerCase().contains(_search.toLowerCase()) ||
          a.classification.toLowerCase().contains(_search.toLowerCase());
      final matchStatus = _filterStatus == null || a.status == _filterStatus;
      return matchSearch && matchStatus;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final teamProvider = context.watch<TeamProvider>();

    return AppScaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.background,
      appBar: _buildAppBar(),
      drawer: AppDrawer(
        activeRoute: AppDrawerRoute.atletas,
        teamName: _selectedTeam,
        teamFlag: _selectedFlag,
      ),
      endDrawer: TeamEndDrawer(
        onTeamSelected: (team) {
          context.read<TeamProvider>().selectTeam(team);
          setState(() {
            _selectedTeam     = team.nameTeam;
            _selectedFlag     = '';
            _selectedSubtitle = team.country ?? '';
            _search       = '';
            _filterStatus = null;
          });
        },
        showAdminSection: false,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Pantalla grande: tabla de atletas y, al abrir uno, su perfil a la derecha.
        child: MasterDetailLayout(
          master: ResponsiveUtils.constrainedContainer(
          maxWidth: 1440,
          child: Column(
            children: [
              _buildToolbar(),
              Expanded(
                child: teamProvider.isMembersLoading
                    ? Center(
                        child: CircularProgressIndicator(color: AppColors.primary),
                      )
                    : teamProvider.hasMembersError
                        ? _buildMembersError(teamProvider)
                        : _filtered.isEmpty
                            ? _buildEmpty()
                            : _viewMode == _ViewMode.cards
                                ? _buildCardsView()
                                : _buildTableView(),
              ),
            ],
          ),
        ),
        ),
      ),
      // Con el perfil abierto a la derecha, el botón flotante taparía el detalle.
      floatingActionButton: ValueListenableBuilder<int>(
        valueListenable: MasterDetail.openDetails,
        // En un equipo de una entidad los atletas solo los agrega la entidad.
        builder: (ctx, open, __) => open > 0 || (ctx.watch<TeamProvider>().selectedTeam?.isOrganizationTeam ?? false)
            ? const SizedBox.shrink()
            : _buildSpeedDial(),
      ),
    );
  }

  // ── Speed-dial FAB ───────────────────────────────────────────────────────
  Widget _buildSpeedDial() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // Sub-acciones (visibles solo cuando está abierto)
        AnimatedSlide(
          offset: _fabOpen ? Offset.zero : const Offset(0, 0.3),
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: _fabOpen ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: !_fabOpen,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _SpeedDialOption(
                    heroTag: 'invite_athlete',
                    label: 'athletes.invitarAtleta'.tr,
                    icon: Symbols.email_rounded,
                    backgroundColor: AppColors.secondary,
                    foregroundColor: AppColors.onSecondary,
                    onTap: () {
                      setState(() => _fabOpen = false);
                      _showInviteAthleteSheet();
                    },
                  ),
                  const SizedBox(height: AppSpace.s8),
                  _SpeedDialOption(
                    heroTag: 'add_athlete',
                    label: 'athletes.registrarAtleta'.tr,
                    icon: Symbols.person_add_rounded,
                    backgroundColor: AppColors.primaryFill,
                    foregroundColor: AppColors.onColor,
                    onTap: () {
                      setState(() => _fabOpen = false);
                      _showAddAthleteForm();
                    },
                  ),
                  const SizedBox(height: AppSpace.s12),
                ],
              ),
            ),
          ),
        ),
        // Botón principal
        FloatingActionButton(
          heroTag: 'main_fab',
          onPressed: () => setState(() => _fabOpen = !_fabOpen),
          tooltip: _fabOpen ? 'athletes.cerrarAcciones'.tr : 'eq.agregar'.tr,
          backgroundColor: AppColors.primaryFill,
          foregroundColor: AppColors.onColor,
          child: AnimatedRotation(
            turns: _fabOpen ? 0.125 : 0.0, // 45 ° cuando abierto
            duration: const Duration(milliseconds: 200),
            child: const Icon(Symbols.add_rounded, size: 28),
          ),
        ),
      ],
    );
  }

  // ── Formulario para agregar atleta ───────────────────────────────────────
  Future<void> _showAddAthleteForm() async {
    final tp = context.read<TeamProvider>();
    final team = tp.selectedTeam;
    final added = await showAddAthleteDialog(
      context,
      teamId: team?.teamId,
      teamName: team?.nameTeam,
      coachId: context.read<SessionProvider>().session?.userId,
    );
    if (!added || !mounted) return;
    if (team != null) tp.fetchMembers(team.teamId);
    showMacroSnack(context, 'athletes.deportistaRegistradoEquipo'.tr, success: true);
  }

  // ── Formulario para invitar atleta ──────────────────────────────────────
  Future<void> _showInviteAthleteSheet() async {
    final team = context.read<TeamProvider>().selectedTeam;
    final message = await showInviteAthleteDialog(
      context,
      teamId: team?.teamId,
      teamName: team?.nameTeam,
      coachId: context.read<SessionProvider>().session?.userId,
    );
    // Con cuenta: "la verá en sus notificaciones"; sin cuenta: "le enviamos un correo para crearla".
    if (message != null && mounted) showMacroSnack(context, message, success: true);
  }

  Widget _buildMembersError(TeamProvider tp) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                shape: BoxShape.circle,
              ),
              child: Icon(Symbols.wifi_off_rounded, size: 32, color: AppColors.error),
            ),
            const SizedBox(height: AppSpace.s16),
            Text(
              tp.membersErrorMessage ?? 'athletes.noPudieronCargarAtletas'.tr,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm, height: 1.5),
            ),
            const SizedBox(height: AppSpace.s20),
            AppButton.primary(onPressed: () {
                final selected = tp.selectedTeam;
                if (selected != null) tp.fetchMembers(selected.teamId);
              }, icon: const Icon(Symbols.refresh_rounded), expand: true, child: Text('ic.reintentar'.tr, style: TextStyle(fontWeight: FontWeight.bold))),
          ],
        ),
      ),
    );
  }

  // ── Tallas del equipo (implementación deportiva) ─────────────────────────
  bool _exportingSizes = false;

  Future<void> _exportSizes() async {
    final tp = context.read<TeamProvider>();
    final team = tp.selectedTeam;
    if (team == null || tp.members.isEmpty) {
      showMacroSnack(context, 'athletes.seleccionaEquipoConDeportistas'.tr, error: true);
      return;
    }
    final missing = tp.members.where((m) => !m.sizes.hasGarments).length;
    setState(() => _exportingSizes = true);
    try {
      final (name, path) = await TeamSizesExcelExport.export(tp.members, teamName: team.nameTeam);
      if (!mounted) return;
      if (!reportDownloadsDirectly && path != null) {
        await shareReportFile(path, mimeType: TrainingExcelExport.xlsxMimeType, subject: 'as.tallas'.trParams({'a': team.nameTeam}));
      }
      if (!mounted) return;
      showMacroSnack(
        context,
        missing > 0
            ? (missing == 1 ? 'ath.tallasFalta1' : 'ath.tallasFaltanN').trParams({'a': name, 'b': '$missing'})
            : 'ath.tallasExportadas'.trParams({'a': name}),
        success: missing == 0,
      );
    } catch (_) {
      if (mounted) showMacroSnack(context, 'athletes.noPudoGenerarExcel'.tr, error: true);
    } finally {
      if (mounted) setState(() => _exportingSizes = false);
    }
  }

  // ── AppBar con hamburguesa (drawer) + chip de equipo (endDrawer) ─────────
  PreferredSizeWidget _buildAppBar() {
    final selectedTeamModel = context.watch<TeamProvider>().selectedTeam;
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: AppElevation.none,
      automaticallyImplyLeading: false,
      leading: AppScaffold.usesPersistentDrawer(context)
          ? null
          : IconButton(tooltip: 'athletes.abrirMenu'.tr,
              icon: Icon(Symbols.menu_rounded, color: AppColors.textSecondary),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
      title: TeamSelectorChip(
          teamName: _selectedTeam,
          teamFlag: selectedTeamModel?.flag ?? _selectedFlag,
          teamSubtitle: _selectedSubtitle,
          teamImageUrl: selectedTeamModel?.image,
          onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
        ),
      actions: [
        IconButton(
          tooltip: 'athletes.tallasEquipoExcel'.tr,
          icon: _exportingSizes
              ? SizedBox(
                  width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
              : Icon(Symbols.checkroom_rounded, color: AppColors.primary),
          onPressed: _exportingSizes ? null : _exportSizes,
        ),
        _buildNotificationButton(),
        const ProfileMenuButton(),
        const SizedBox(width: AppSpace.s8),
      ],
    );
  }

  Widget _buildNotificationButton() =>
      NotificationBell();

  // ── Barra de búsqueda + filtros + toggle de vista ────────────────────────

  // ── Búsqueda y cambio de vista (compartidos por ambos encabezados) ──────
  Widget _searchField() {
    return TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: 'athletes.buscaAtletaClasificacion'.tr,
                    hintStyle: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                    prefixIcon: Icon(Symbols.search_rounded, size: 20, color: AppColors.iconMuted),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: AppSpace.s12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      borderSide: BorderSide(color: AppColors.primary),
                    ),
                  ),
                );
  }

  Widget _viewToggle() {
    return Container(
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    _viewToggleBtn(Symbols.grid_view_rounded, _ViewMode.cards),
                    _viewToggleBtn(Symbols.view_list_rounded, _ViewMode.table),
                  ],
                ),
              );
  }

  /// Encabezado según el ancho: en tablet y computador, título con resumen
  /// a la derecha y búsqueda, filtros y vista en una sola fila.
  Widget _buildToolbar() => LayoutBuilder(
        builder: (context, c) => c.maxWidth >= 760 ? _toolbarWide(c.maxWidth) : _toolbarNarrow(),
      );

  Widget _toolbarWide(double width) {
    final members = context.watch<TeamProvider>().members;
    final active = members.where((m) => m.statusLabel == 'Activo').length;
    final byClass = <String, int>{};
    for (final m in members) {
      final c = (m.category ?? '').trim();
      if (c.isNotEmpty) byClass[c] = (byClass[c] ?? 0) + 1;
    }
    final classes = byClass.keys.toList()..sort();
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s16, AppSpace.s24, AppSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_selectedTeam,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.bold, color: AppColors.textStrong)),
                    if (_selectedSubtitle.isNotEmpty)
                      Text(_selectedSubtitle, style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              _summaryTile(Symbols.groups_rounded, '${members.length}', 'as.deportistas'.tr, AppColors.primary),
              const SizedBox(width: AppSpace.s8),
              _summaryTile(Symbols.check_circle_rounded, '$active', 'as.activos'.tr, AppColors.success),
              const SizedBox(width: AppSpace.s8),
              _summaryTile(Symbols.pause_circle_rounded, '${members.length - active}', 'as.inactivos'.tr, AppColors.iconMuted),
              // Por clasificación solo si hay espacio.
              for (final c in classes.take(width >= 1100 ? 4 : 0)) ...[
                const SizedBox(width: AppSpace.s8),
                _summaryTile(Symbols.emoji_events_rounded, '${byClass[c]}', c, AppColors.chart3),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          Row(
            children: [
              SizedBox(width: 360, child: _searchField()),
              const SizedBox(width: AppSpace.s16),
              Expanded(
                child: Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                  _filterChip(null, 'tk.filTodos'.tr),
                  _filterChip('Activo', 'as.activos'.tr),
                  _filterChip('Inactivo', 'as.inactivos'.tr),
                ]),
              ),
              const SizedBox(width: AppSpace.s12),
              _viewToggle(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryTile(IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: AppSpace.s8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w900, color: color, height: 1.1)),
          Text(label, style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]),
      ]),
    );
  }

  Widget _toolbarNarrow() {
    final totalMembers = context.watch<TeamProvider>().members.length;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Encabezado: nombre de equipo + contador ────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedTeam,
                      style: TextStyle(
                        fontSize: AppType.title,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textStrong,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(
                      _selectedSubtitle,
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              // Contador de miembros
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Mini avatares apilados (hasta 3)
                    _MiniAvatarStack(
                      members: context.watch<TeamProvider>().members.take(3).toList(),
                    ),
                    const SizedBox(width: AppSpace.s6),
                    Text(
                      '$totalMembers',
                      style: TextStyle(
                        fontSize: AppType.bodyLg,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          // ── Búsqueda + toggle de vista ─────────────────────────────
          Row(
            children: [
              Expanded(child: _searchField()),
              const SizedBox(width: AppSpace.s8),
              // Toggle de vista
              _viewToggle(),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          // ── Chips de filtro por estado ─────────────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(null, 'tk.filTodos'.tr),
                const SizedBox(width: AppSpace.s8),
                _filterChip('Activo', 'as.activos'.tr),
                const SizedBox(width: AppSpace.s8),
                _filterChip('Lesionado', 'as.lesionados'.tr),
                const SizedBox(width: AppSpace.s8),
                _filterChip('Inactivo', 'as.inactivos'.tr),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _viewToggleBtn(IconData icon, _ViewMode mode) {
    final active = _viewMode == mode;
    return GestureDetector(
      onTap: () => setState(() => _viewMode = mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(AppSpace.s8),
        decoration: BoxDecoration(
          color: active ? AppColors.primaryFill : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(icon, size: 20, color: active ? AppColors.onColor : AppColors.iconMuted,
            semanticLabel: mode == _ViewMode.cards ? 'athletes.verComoTarjetas'.tr : 'athletes.verComoTabla'.tr),
      ),
    );
  }

  Widget _filterChip(String? status, String label) {
    final active = _filterStatus == status;
    return GestureDetector(
      onTap: () => setState(() => _filterStatus = status),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s4),
        decoration: BoxDecoration(
          color: active ? AppColors.primaryFill : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: AppType.label,
            fontWeight: FontWeight.w600,
            color: active ? AppColors.onColor : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  // ── Vista en tarjetas ────────────────────────────────────────────────────
  Widget _buildCardsView() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return LayoutBuilder(builder: (context, c) {
      // Tablet y computador: tantas columnas como quepan (tarjetas de ~230 px).
      if (c.maxWidth >= 600) {
        return GridView.builder(
          padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s20, AppSpace.s24, AppSpace.s24 + bottomPadding),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent: 246,
            crossAxisSpacing: AppSpace.s16,
            mainAxisSpacing: AppSpace.s16,
          ),
          itemCount: _filtered.length,
          itemBuilder: (_, i) => _AthleteCard(athlete: _filtered[i]),
        );
      }
      return _cardsMobile(bottomPadding, c.maxWidth);
    });
  }

  /// Menos de 600 px (celular o la lista angosta junto al perfil abierto):
  /// las columnas salen del ancho real, no del de la pantalla.
  Widget _cardsMobile(double bottomPadding, double width) {
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s16 + bottomPadding),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppSpace.s12,
        mainAxisSpacing: AppSpace.s12,
        childAspectRatio: width < 360 ? 0.64 : 0.78,
      ),
      itemCount: _filtered.length,
      itemBuilder: (_, i) => _AthleteCard(athlete: _filtered[i]),
    );
  }

  // ── Vista en lista (cards por fila) ─────────────────────────────────────
  Widget _buildTableView() {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth < 840) return _listMobile(bottomPadding);
      // Tablet y computador: tabla con columnas.
      final list = _filtered;
      return ListView.builder(
        padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s20, AppSpace.s24, AppSpace.s24 + bottomPadding),
        itemCount: list.length + 1,
        itemBuilder: (_, i) => i == 0 ? const _AthleteTableHeader() : _AthleteTableRow(athlete: list[i - 1], last: i == list.length),
      );
    });
  }

  Widget _listMobile(double bottomPadding) {
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s16 + bottomPadding),
      itemCount: _filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpace.s8),
      itemBuilder: (_, i) => _AthleteListRow(athlete: _filtered[i]),
    );
  }

  // ── Estado vacío ─────────────────────────────────────────────────────────
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.search_off_rounded, size: 60, color: AppColors.border),
          SizedBox(height: AppSpace.s12),
          Text('athletes.sinResultados'.tr, style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textSecondary, fontSize: AppType.bodyLg)),
          SizedBox(height: AppSpace.s4),
          Text('athletes.intentaConOtroNombre'.tr,
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget: tarjeta de atleta
// ---------------------------------------------------------------------------
class _AthleteCard extends StatelessWidget {
  final Athlete athlete;
  const _AthleteCard({required this.athlete});

  @override
  Widget build(BuildContext context) {
    final inactive = athlete.status == 'Inactivo';
    final selected = MasterDetail.selectedKey(context) == athlete.id;
    return GestureDetector(
      onTap: () => MasterDetail.open(context, (_) => AthleteProfileScreen(athlete: athlete), key: athlete.id),
      child: Opacity(
        opacity: inactive ? 0.5 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: selected ? AppColors.primary10 : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            boxShadow: AppShadow.sm,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
          child: Stack(fit: StackFit.passthrough, children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Avatar con punto de estado
              Stack(
                alignment: Alignment.center,
                children: [
                  _buildAvatar(),
                  if (!inactive)
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: _dotColor(athlete.status),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.surface, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.s8),
              // Nombre
              VerifiedName(
                athlete.name,
                verified: athlete.member?.isVerified == true,
                textAlign: TextAlign.center,
                maxLines: 2,
                sealSize: 14,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: AppType.bodySm,
                  color: inactive ? AppColors.textSecondary : AppColors.textStrong,
                ),
              ),
              if (athlete.nationality.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s2),
                // País
                Text(
                  athlete.nationality,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: AppSpace.s6),
              // Chips: clasificación + score + estado
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpace.s4,
                runSpacing: AppSpace.s4,
                children: [
                  if (athlete.classification.isNotEmpty)
                    _ClassBadge(classification: athlete.classification),
                  if (athlete.avgScore > 0)
                    _ScoreChip(score: athlete.avgScore),
                  _StatusChip(status: athlete.status),
                ],
              ),
              const SizedBox(height: AppSpace.s6),
              AthleteMedals(athleteId: athlete.id, size: 22, alignment: WrapAlignment.center),
            ],
          ),
          Positioned(top: 0, right: 0, child: _CareerButton(athlete: athlete, size: 30)),
          ]),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    return UserAvatar(
      image: athlete.image,
      name: athlete.name,
      radius: 38,
      fontSize: AppType.title,
      backgroundColor: AppColors.primary10,
      foregroundColor: AppColors.primary,
    );
  }

  Color _dotColor(String status) {
    switch (status) {
      case 'Lesionado':
        return AppColors.warning;
      case 'Inactivo':
        return AppColors.iconMuted;
      default:
        return AppColors.success;
    }
  }
}

// ---------------------------------------------------------------------------
// Widget: fila de atleta en vista lista
// ---------------------------------------------------------------------------
class _AthleteListRow extends StatelessWidget {
  final Athlete athlete;
  const _AthleteListRow({required this.athlete});

  @override
  Widget build(BuildContext context) {
    final inactive = athlete.status == 'Inactivo';
    final selected = MasterDetail.selectedKey(context) == athlete.id;
    return GestureDetector(
      onTap: () => MasterDetail.open(context, (_) => AthleteProfileScreen(athlete: athlete), key: athlete.id),
      child: Opacity(
        opacity: inactive ? 0.5 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary10 : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.md),
            boxShadow: AppShadow.sm,
          ),
          child: Row(
            children: [
              // Avatar
              Stack(
                children: [
                  _buildAvatar(),
                  if (!inactive)
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: _statusDotColor(athlete.status),
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.surface, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: AppSpace.s12),
              // Nombre + país
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    VerifiedName(
                      athlete.name,
                      verified: athlete.member?.isVerified == true,
                      maxLines: 1,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: AppType.body,
                        color: inactive ? AppColors.textSecondary : AppColors.textStrong,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s2),
                    Text(
                      athlete.nationality,
                      style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpace.s4),
                    AthleteMedals(athleteId: athlete.id, size: 18),
                  ],
                ),
              ),
              // Badge clasificación
              if (athlete.classification.isNotEmpty && !inactive) ...[
                _ClassBadge(classification: athlete.classification),
                const SizedBox(width: AppSpace.s8),
              ],
              // Estrella + score (solo si tiene datos)
              if (athlete.avgScore > 0 && !inactive) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Symbols.star_rounded, fill: 1, size: 15, color: AppColors.chart5),
                    const SizedBox(width: AppSpace.s2),
                    Text(
                      athlete.avgScore.toStringAsFixed(1),
                      style: TextStyle(fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.textStrong),
                    ),
                  ],
                ),
                const SizedBox(width: AppSpace.s8),
              ],
              // Chip de estado
              _StatusChip(status: athlete.status),
              const SizedBox(width: AppSpace.s8),
              _CareerButton(athlete: athlete, size: 32),
              const SizedBox(width: AppSpace.s4),
              // Chevron
              Icon(Symbols.chevron_right_rounded, size: 20, color: AppColors.iconMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    return UserAvatar(
      image: athlete.image,
      name: athlete.name,
      radius: 24,
      fontSize: AppType.body,
      backgroundColor: AppColors.primary10,
      foregroundColor: AppColors.primary,
    );
  }

  Color _statusDotColor(String status) {
    switch (status) {
      case 'Lesionado':
        return AppColors.warning;
      case 'Inactivo':
        return AppColors.iconMuted;
      default:
        return AppColors.success;
    }
  }
}

// ---------------------------------------------------------------------------
// Widget: tabla de atletas (tablet y computador)
// ---------------------------------------------------------------------------
const _colAthlete = 5;
const _colMedals = 3;
const _colCountry = 3;
const _colClass = 2;
const _colScore = 2;
const _colStatus = 2;

class _AthleteTableHeader extends StatelessWidget {
  const _AthleteTableHeader();

  @override
  Widget build(BuildContext context) {
    Widget h(String t, int flex) => Expanded(
          flex: flex,
          child: Text(t.toUpperCase(),
              style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: AppColors.textSecondary)),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.md)),
        border: Border(
          top: BorderSide(color: AppColors.border),
          left: BorderSide(color: AppColors.border),
          right: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(children: [
        h('bc.atleta'.tr, _colAthlete),
        h('as.medallas'.tr, _colMedals),
        h('register.pais'.tr, _colCountry),
        h('comp.clasificacion'.tr, _colClass),
        h('ep.promedio'.tr, _colScore),
        h('se.estado'.tr, _colStatus),
        const SizedBox(width: 78),
      ]),
    );
  }
}

class _AthleteTableRow extends StatelessWidget {
  final Athlete athlete;
  final bool last;
  const _AthleteTableRow({required this.athlete, required this.last});

  @override
  Widget build(BuildContext context) {
    final inactive = athlete.status == 'Inactivo';
    final radius = last ? const BorderRadius.vertical(bottom: Radius.circular(AppRadius.md)) : BorderRadius.zero;
    return Material(
      color: AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => MasterDetail.open(context, (_) => AthleteProfileScreen(athlete: athlete), key: athlete.id),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border(
              left: BorderSide(color: AppColors.border),
              right: BorderSide(color: AppColors.border),
              top: BorderSide(color: AppColors.border),
              bottom: last ? BorderSide(color: AppColors.border) : BorderSide.none,
            ),
          ),
          child: Opacity(
            opacity: inactive ? 0.55 : 1,
            child: Row(children: [
              Expanded(
                flex: _colAthlete,
                child: Row(children: [
                  UserAvatar(
                    image: athlete.image,
                    name: athlete.name,
                    radius: 20,
                    fontSize: AppType.bodySm,
                    backgroundColor: AppColors.primary10,
                    foregroundColor: AppColors.primary,
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: VerifiedName(athlete.name,
                        verified: athlete.member?.isVerified == true,
                        maxLines: 1,
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textStrong)),
                  ),
                  const SizedBox(width: AppSpace.s12),
                ]),
              ),
              Expanded(
                flex: _colMedals,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: AthleteMedals(
                    athleteId: athlete.id,
                    size: 22,
                    fixedSlots: true,
                    placeholder: Text('—', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                ),
              ),
              Expanded(
                flex: _colCountry,
                child: Text(athlete.nationality.isEmpty ? '—' : athlete.nationality,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
              ),
              Expanded(
                flex: _colClass,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: athlete.classification.isEmpty
                      ? Text('—', style: TextStyle(color: AppColors.textSecondary))
                      : _ClassBadge(classification: athlete.classification),
                ),
              ),
              Expanded(
                flex: _colScore,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: athlete.avgScore > 0
                      ? _ScoreChip(score: athlete.avgScore)
                      : Text('—', style: TextStyle(color: AppColors.textSecondary)),
                ),
              ),
              Expanded(
                flex: _colStatus,
                child: Align(alignment: Alignment.centerLeft, child: _StatusChip(status: athlete.status)),
              ),
              SizedBox(
                width: 78,
                child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  _CareerButton(athlete: athlete),
                  const SizedBox(width: AppSpace.s8),
                  Icon(Symbols.chevron_right_rounded, size: 20, color: AppColors.iconMuted),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget: mini avatares apilados para el contador del header
// ---------------------------------------------------------------------------
class _MiniAvatarStack extends StatelessWidget {
  final List<TeamMember> members;
  const _MiniAvatarStack({required this.members});

  @override
  Widget build(BuildContext context) {
    const double size = 26;
    const double overlap = 10;
    final count = members.length.clamp(0, 3);
    if (count == 0) return const SizedBox.shrink();
    return SizedBox(
      width: size + (count - 1) * (size - overlap),
      height: size,
      child: Stack(
        children: List.generate(count, (i) {
          final m = members[i];
          return Positioned(
            left: i * (size - overlap),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 1.5),
                color: AppColors.primaryContainer,
              ),
              child: UserAvatar(
                image: m.image,
                name: m.fullName,
                radius: (size - 3) / 2,
                fontSize: AppType.caption,
                maxInitials: 1,
                backgroundColor: AppColors.primaryContainer,
                foregroundColor: AppColors.onPrimaryContainer,
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Badges reutilizables
// ---------------------------------------------------------------------------
class _ClassBadge extends StatelessWidget {
  final String classification;
  const _ClassBadge({required this.classification});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        classification,
        style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: AppColors.primary),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: _statusBg(status),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        athleteStatusText(status),
        style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: _statusColor(status)),
      ),
    );
  }
}

class _ScoreChip extends StatelessWidget {
  final double score;
  const _ScoreChip({required this.score});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
      decoration: BoxDecoration(
        color: AppColors.chart5Bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.star_rounded, fill: 1, size: 12, color: AppColors.chart5),
          const SizedBox(width: AppSpace.s2),
          Text(
            score.toStringAsFixed(1),
            style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.bold, color: AppColors.textStrong),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Widget auxiliar: opción del speed-dial
// ---------------------------------------------------------------------------
class _SpeedDialOption extends StatelessWidget {
  final String heroTag;
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  const _SpeedDialOption({
    required this.heroTag,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Etiqueta
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            boxShadow: AppShadow.sm,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppType.bodySm,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.s12),
        // Mini FAB
        FloatingActionButton.small(
          heroTag: heroTag,
          onPressed: onTap,
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          elevation: AppElevation.md,
          child: Icon(icon, size: 20),
        ),
      ],
    );
  }
}

/// Estado del atleta en el idioma de la app (la API manda "Activo", "Inactivo", "Lesionado").
String athleteStatusText(String status) => switch (status) {
      'Activo' => 'profile.activo'.tr,
      'Inactivo' => 'as.inactivo'.tr,
      'Lesionado' => 'as.lesionado'.tr,
      _ => status,
    };
