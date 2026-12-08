import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/team_member.dart';
import '../../../shared/widgets/notifications_bottom_sheet.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../../shared/widgets/profile_menu_button.dart';
import '../../../shared/widgets/team_selector_chip.dart';
import '../../../shared/widgets/team_end_drawer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../core/services/athlete_service.dart';
import '../../../core/services/notification_service.dart';
import '../../../data/providers/team_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';
import '../../../shared/widgets/athlete_medals.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/notification_ui.dart';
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
    );
  }
}

// ---------------------------------------------------------------------------
// Colores de estado
// ---------------------------------------------------------------------------
Color _statusColor(String status) {
  switch (status) {
    case 'Lesionado':
      return AppColors.warning;
    case 'Inactivo':
      return AppColors.error;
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

  const AthletesScreen({
    super.key,
    required this.teamName,
    required this.teamFlag,
    required this.teamSubtitle,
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
        child: ResponsiveUtils.constrainedContainer(
          maxWidth: 1440,
          child: Column(
            children: [
              _buildToolbar(),
              Expanded(
                child: teamProvider.isMembersLoading
                    ? const Center(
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
      floatingActionButton: _buildSpeedDial(),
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
                    label: 'Invitar atleta',
                    icon: Icons.email_outlined,
                    backgroundColor: AppColors.actionSecondaryDefault,
                    foregroundColor: AppColors.actionPrimaryDefault,
                    onTap: () {
                      setState(() => _fabOpen = false);
                      _showInviteAthleteSheet();
                    },
                  ),
                  const SizedBox(height: 10),
                  _SpeedDialOption(
                    heroTag: 'add_athlete',
                    label: 'Agregar atleta',
                    icon: Icons.person_add_outlined,
                    backgroundColor: AppColors.actionPrimaryDefault,
                    foregroundColor: AppColors.actionPrimaryInverted,
                    onTap: () {
                      setState(() => _fabOpen = false);
                      _showAddAthleteForm();
                    },
                  ),
                  const SizedBox(height: 14),
                ],
              ),
            ),
          ),
        ),
        // Botón principal
        FloatingActionButton(
          heroTag: 'main_fab',
          onPressed: () => setState(() => _fabOpen = !_fabOpen),
          backgroundColor: AppColors.actionPrimaryDefault,
          foregroundColor: AppColors.actionPrimaryInverted,
          child: AnimatedRotation(
            turns: _fabOpen ? 0.125 : 0.0, // 45 ° cuando abierto
            duration: const Duration(milliseconds: 200),
            child: const Icon(Icons.add, size: 28),
          ),
        ),
      ],
    );
  }

  // ── Formulario para agregar atleta ───────────────────────────────────────
  void _showAddAthleteForm() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AddAthleteSheet(
        teamId: context.read<TeamProvider>().selectedTeam?.teamId,
        coachId: context.read<SessionProvider>().session?.userId,
        onAthleteAdded: () {
          final tp = context.read<TeamProvider>();
          if (tp.selectedTeam != null) tp.fetchMembers(tp.selectedTeam!.teamId);
        },
      ),
    );
  }

  // ── Formulario para invitar atleta ──────────────────────────────────────
  void _showInviteAthleteSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _InviteAthleteSheet(
        teamId: context.read<TeamProvider>().selectedTeam?.teamId,
        coachId: context.read<SessionProvider>().session?.userId,
      ),
    );
  }

  Widget _buildMembersError(TeamProvider tp) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.errorBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off_rounded, size: 32, color: AppColors.error),
            ),
            const SizedBox(height: 16),
            Text(
              tp.membersErrorMessage ?? 'No se pudieron cargar los atletas.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                final selected = tp.selectedTeam;
                if (selected != null) tp.fetchMembers(selected.teamId);
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar', style: TextStyle(fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.white,
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── AppBar con hamburguesa (drawer) + chip de equipo (endDrawer) ─────────
  PreferredSizeWidget _buildAppBar() {
    final selectedTeamModel = context.watch<TeamProvider>().selectedTeam;
    return AppBar(
      backgroundColor: AppColors.surface,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: AppScaffold.usesPersistentDrawer(context)
          ? null
          : IconButton(
              icon: const Icon(Icons.menu, color: AppColors.textSecondary),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
      title: TeamSelectorChip(
          teamName: _selectedTeam,
          teamFlag: _selectedFlag,
          teamSubtitle: _selectedSubtitle,
          teamImageUrl: selectedTeamModel?.image,
          onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
        ),
      actions: [
        _buildNotificationButton(),
        const ProfileMenuButton(),
        const SizedBox(width: 8),
      ],
    );
  }

  Widget _buildNotificationButton() =>
      NotificationBell(onPressed: () => showNotificationsBottomSheet(context));

  // ── Barra de búsqueda + filtros + toggle de vista ────────────────────────

  // ── Búsqueda y cambio de vista (compartidos por ambos encabezados) ──────
  Widget _searchField() {
    return TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: 'Busca atleta o clasificación',
                    hintStyle: const TextStyle(fontSize: 13, color: AppColors.textDisabled),
                    prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.neutral5),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.neutral7),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.neutral7),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                );
  }

  Widget _viewToggle() {
    return Container(
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.neutral7),
                ),
                child: Row(
                  children: [
                    _viewToggleBtn(Icons.grid_view_rounded, _ViewMode.cards),
                    _viewToggleBtn(Icons.view_list_rounded, _ViewMode.table),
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
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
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
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppColors.black)),
                    if (_selectedSubtitle.isNotEmpty)
                      Text(_selectedSubtitle, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              _summaryTile(Icons.groups_rounded, '${members.length}', 'Deportistas', AppColors.primary),
              const SizedBox(width: 10),
              _summaryTile(Icons.check_circle_outline_rounded, '$active', 'Activos', AppColors.success),
              const SizedBox(width: 10),
              _summaryTile(Icons.pause_circle_outline_rounded, '${members.length - active}', 'Inactivos', AppColors.neutral5),
              // Por clasificación solo si hay espacio.
              for (final c in classes.take(width >= 1100 ? 4 : 0)) ...[
                const SizedBox(width: 10),
                _summaryTile(Icons.emoji_events_outlined, '${byClass[c]}', c, AppColors.accent6),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(width: 360, child: _searchField()),
              const SizedBox(width: 16),
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  _filterChip(null, 'Todos'),
                  _filterChip('Activo', 'Activos'),
                  _filterChip('Inactivo', 'Inactivos'),
                ]),
              ),
              const SizedBox(width: 12),
              _viewToggle(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryTile(IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: color, height: 1.1)),
          Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
        ]),
      ]),
    );
  }

  Widget _toolbarNarrow() {
    final totalMembers = context.watch<TeamProvider>().members.length;
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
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
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: AppColors.black,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _selectedSubtitle,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              // Contador de miembros
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Mini avatares apilados (hasta 3)
                    _MiniAvatarStack(
                      members: context.watch<TeamProvider>().members.take(3).toList(),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '$totalMembers',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // ── Búsqueda + toggle de vista ─────────────────────────────
          Row(
            children: [
              Expanded(child: _searchField()),
              const SizedBox(width: 8),
              // Toggle de vista
              _viewToggle(),
            ],
          ),
          const SizedBox(height: 10),
          // ── Chips de filtro por estado ─────────────────────────────
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(null, 'Todos'),
                const SizedBox(width: 8),
                _filterChip('Activo', 'Activos'),
                const SizedBox(width: 8),
                _filterChip('Lesionado', 'Lesionados'),
                const SizedBox(width: 8),
                _filterChip('Inactivo', 'Inactivos'),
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
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 20, color: active ? AppColors.actionPrimaryInverted : AppColors.neutral5),
      ),
    );
  }

  Widget _filterChip(String? status, String label) {
    final active = _filterStatus == status;
    return GestureDetector(
      onTap: () => setState(() => _filterStatus = status),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.neutral7,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? AppColors.actionPrimaryInverted : AppColors.textSecondary,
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
          padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 240,
            mainAxisExtent: 246,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
          ),
          itemCount: _filtered.length,
          itemBuilder: (_, i) => _AthleteCard(athlete: _filtered[i]),
        );
      }
      return _cardsMobile(bottomPadding);
    });
  }

  Widget _cardsMobile(double bottomPadding) {
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: ResponsiveUtils.valueByDevice<int>(
          context,
          mobile: 2,
          tablet: 3,
          desktop: 4,
        ),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: ResponsiveUtils.valueByDevice<double>(
          context,
          mobile: MediaQuery.of(context).size.width < 360 ? 0.64 : 0.78,
          tablet: 1.0,
          desktop: 1.1,
        ),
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
        padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
        itemCount: list.length + 1,
        itemBuilder: (_, i) => i == 0 ? const _AthleteTableHeader() : _AthleteTableRow(athlete: list[i - 1], last: i == list.length),
      );
    });
  }

  Widget _listMobile(double bottomPadding) {
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomPadding),
      itemCount: _filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _AthleteListRow(athlete: _filtered[i]),
    );
  }

  // ── Estado vacío ─────────────────────────────────────────────────────────
  Widget _buildEmpty() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off_rounded, size: 60, color: AppColors.neutral7),
          SizedBox(height: 12),
          Text('Sin resultados', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.neutral5, fontSize: 16)),
          SizedBox(height: 4),
          Text('Intenta con otro nombre o ajusta los filtros',
              style: TextStyle(fontSize: 12, color: AppColors.neutral6)),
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
    return GestureDetector(
      onTap: () => Navigator.of(context).pushNamed('/athlete-profile', arguments: athlete),
      child: Opacity(
        opacity: inactive ? 0.5 : 1.0,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.06),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Column(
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
                          border: Border.all(color: AppColors.white, width: 2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              // Nombre
              Text(
                athlete.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: inactive ? AppColors.textSecondary : AppColors.black,
                ),
              ),
              if (athlete.nationality.isNotEmpty) ...[
                const SizedBox(height: 2),
                // País
                Text(
                  athlete.nationality,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: 6),
              // Chips: clasificación + score + estado
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 4,
                children: [
                  if (athlete.classification.isNotEmpty)
                    _ClassBadge(classification: athlete.classification),
                  if (athlete.avgScore > 0)
                    _ScoreChip(score: athlete.avgScore),
                  _StatusChip(status: athlete.status),
                ],
              ),
              const SizedBox(height: 6),
              AthleteMedals(athleteId: athlete.id, size: 22, alignment: WrapAlignment.center),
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
      radius: 38,
      fontSize: 20,
      backgroundColor: AppColors.primary10,
      foregroundColor: AppColors.primary,
    );
  }

  Color _dotColor(String status) {
    switch (status) {
      case 'Lesionado':
        return AppColors.warning;
      case 'Inactivo':
        return AppColors.neutral5;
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
    return GestureDetector(
      onTap: () => Navigator.of(context).pushNamed('/athlete-profile', arguments: athlete),
      child: Opacity(
        opacity: inactive ? 0.5 : 1.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: Color.fromRGBO(0, 0, 0, 0.05),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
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
                          border: Border.all(color: AppColors.white, width: 1.5),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              // Nombre + país
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      athlete.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: inactive ? AppColors.textSecondary : AppColors.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      athlete.nationality,
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    AthleteMedals(athleteId: athlete.id, size: 18),
                  ],
                ),
              ),
              // Badge clasificación
              if (athlete.classification.isNotEmpty && !inactive) ...[
                _ClassBadge(classification: athlete.classification),
                const SizedBox(width: 8),
              ],
              // Estrella + score (solo si tiene datos)
              if (athlete.avgScore > 0 && !inactive) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded, size: 15, color: AppColors.accent2),
                    const SizedBox(width: 2),
                    Text(
                      athlete.avgScore.toStringAsFixed(1),
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.black),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
              ],
              // Chip de estado
              _StatusChip(status: athlete.status),
              const SizedBox(width: 8),
              // Chevron
              const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.neutral5),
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
      fontSize: 14,
      backgroundColor: AppColors.primary10,
      foregroundColor: AppColors.primary,
    );
  }

  Color _statusDotColor(String status) {
    switch (status) {
      case 'Lesionado':
        return AppColors.warning;
      case 'Inactivo':
        return AppColors.neutral5;
      default:
        return AppColors.success;
    }
  }
}

// ---------------------------------------------------------------------------
// Widget: tabla de atletas (tablet y computador)
// ---------------------------------------------------------------------------
const _colAthlete = 5;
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
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: AppColors.neutral4)),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
      decoration: const BoxDecoration(
        color: AppColors.neutral9,
        borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        border: Border(
          top: BorderSide(color: AppColors.neutral8),
          left: BorderSide(color: AppColors.neutral8),
          right: BorderSide(color: AppColors.neutral8),
        ),
      ),
      child: Row(children: [
        h('Deportista', _colAthlete),
        h('País', _colCountry),
        h('Clasificación', _colClass),
        h('Promedio', _colScore),
        h('Estado', _colStatus),
        const SizedBox(width: 28),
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
    final radius = last ? const BorderRadius.vertical(bottom: Radius.circular(14)) : BorderRadius.zero;
    return Material(
      color: AppColors.white,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: () => Navigator.of(context).pushNamed('/athlete-profile', arguments: athlete),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border(
              left: const BorderSide(color: AppColors.neutral8),
              right: const BorderSide(color: AppColors.neutral8),
              top: const BorderSide(color: AppColors.neutral8),
              bottom: last ? const BorderSide(color: AppColors.neutral8) : BorderSide.none,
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
                    fontSize: 13,
                    backgroundColor: AppColors.primary10,
                    foregroundColor: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(athlete.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.black)),
                  ),
                  const SizedBox(width: 8),
                  AthleteMedals(athleteId: athlete.id, size: 20),
                ]),
              ),
              Expanded(
                flex: _colCountry,
                child: Text(athlete.nationality.isEmpty ? '—' : athlete.nationality,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ),
              Expanded(
                flex: _colClass,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: athlete.classification.isEmpty
                      ? const Text('—', style: TextStyle(color: AppColors.neutral5))
                      : _ClassBadge(classification: athlete.classification),
                ),
              ),
              Expanded(
                flex: _colScore,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: athlete.avgScore > 0
                      ? _ScoreChip(score: athlete.avgScore)
                      : const Text('—', style: TextStyle(color: AppColors.neutral5)),
                ),
              ),
              Expanded(
                flex: _colStatus,
                child: Align(alignment: Alignment.centerLeft, child: _StatusChip(status: athlete.status)),
              ),
              const SizedBox(width: 28, child: Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.neutral5)),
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
                border: Border.all(color: AppColors.white, width: 1.5),
                color: AppColors.primary10,
              ),
              child: UserAvatar(
                image: m.image,
                name: m.fullName,
                radius: (size - 3) / 2,
                fontSize: 10,
                maxInitials: 1,
                backgroundColor: AppColors.primary10,
                foregroundColor: AppColors.primary,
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        classification,
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.primary),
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: _statusBg(status),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: _statusColor(status)),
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.star_rounded, size: 12, color: AppColors.accent2),
          const SizedBox(width: 3),
          Text(
            score.toStringAsFixed(1),
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.black),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom-sheet: formulario para agregar un atleta
// ---------------------------------------------------------------------------
class _AddAthleteSheet extends StatefulWidget {
  final String? teamId;
  final String? coachId;
  final VoidCallback onAthleteAdded;

  const _AddAthleteSheet({
    required this.teamId,
    required this.coachId,
    required this.onAthleteAdded,
  });

  @override
  State<_AddAthleteSheet> createState() => _AddAthleteSheetState();
}

class _AddAthleteSheetState extends State<_AddAthleteSheet> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameCtrl  = TextEditingController();
  final _lastNameCtrl   = TextEditingController();
  final _emailCtrl      = TextEditingController();
  final _passwordCtrl   = TextEditingController();
  final _dniCtrl        = TextEditingController();
  final _addressCtrl    = TextEditingController();

  DateTime? _seniority;
  bool _status = true; // Activo
  bool _loading = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _dniCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _seniority ?? DateTime(2000),
      firstDate: DateTime(1950),
      lastDate: DateTime.now(),
      helpText: 'Fecha de inicio en la boccia',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: Theme.of(ctx).colorScheme.copyWith(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _seniority = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      final service = AthleteService();
      final result = await service.addAthlete(
        firstName: _firstNameCtrl.text.trim(),
        lastName:  _lastNameCtrl.text.trim(),
        email:     _emailCtrl.text.trim(),
        password:  _passwordCtrl.text,
        dni:       _dniCtrl.text.trim().isEmpty ? null : _dniCtrl.text.trim(),
        address:   _addressCtrl.text.trim().isEmpty ? null : _addressCtrl.text.trim(),
        seniority: _seniority,
        status:    _status,
        coachId:   widget.coachId ?? '',
        teamId:    widget.teamId,
      );

      if (!mounted) return;

      if (result != null) {
        Navigator.of(context).pop();
        widget.onAthleteAdded();
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('Atleta agregado correctamente', type: NoticeType.success),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('Error al agregar el atleta. Intenta de nuevo.', type: NoticeType.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottomPadding),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.neutral7,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              // Título
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primary10,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.person_add_outlined, color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Nuevo Atleta',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.black),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Nombre y Apellido
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: _firstNameCtrl,
                      label: 'Nombre *',
                      icon: Icons.person_outline,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      controller: _lastNameCtrl,
                      label: 'Apellido *',
                      icon: Icons.person_outline,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Email
              _field(
                controller: _emailCtrl,
                label: 'Correo electrónico *',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Requerido';
                  if (!RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,}$').hasMatch(v.trim())) {
                    return 'Email inválido';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // Contraseña
              TextFormField(
                controller: _passwordCtrl,
                obscureText: !_showPassword,
                decoration: InputDecoration(
                  labelText: 'Contraseña *',
                  prefixIcon: const Icon(Icons.lock_outline, size: 20),
                  suffixIcon: IconButton(
                    icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                  ),
                  filled: true,
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.neutral7),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                  ),
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Requerido';
                  if (v.length < 6) return 'Mínimo 6 caracteres';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // DNI y Dirección
              Row(
                children: [
                  Expanded(
                    child: _field(
                      controller: _dniCtrl,
                      label: 'DNI / ID',
                      icon: Icons.badge_outlined,
                      keyboardType: TextInputType.text,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _field(
                      controller: _addressCtrl,
                      label: 'Dirección',
                      icon: Icons.home_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Inicio en la boccia (seniority)
              GestureDetector(
                onTap: _pickDate,
                child: AbsorbPointer(
                  child: TextFormField(
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: 'Inicio en la boccia',
                      prefixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
                      hintText: _seniority == null
                          ? 'Seleccionar fecha'
                          : '${_seniority!.day.toString().padLeft(2, '0')}/${_seniority!.month.toString().padLeft(2, '0')}/${_seniority!.year}',
                      filled: true,
                      fillColor: AppColors.background,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.neutral7),
                      ),
                    ),
                    controller: TextEditingController(
                      text: _seniority == null
                          ? ''
                          : '${_seniority!.day.toString().padLeft(2, '0')}/${_seniority!.month.toString().padLeft(2, '0')}/${_seniority!.year}',
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Estado (activo / inactivo)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.neutral7),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.toggle_on_outlined, size: 20, color: AppColors.neutral4),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text('Estado activo', style: TextStyle(fontSize: 14, color: AppColors.textPrimary)),
                    ),
                    Switch(
                      value: _status,
                      activeThumbColor: AppColors.primary,
                      onChanged: (v) => setState(() => _status = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // Botón guardar
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.actionPrimaryDefault,
                    foregroundColor: AppColors.actionPrimaryInverted,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: AppColors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'Guardar atleta',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 20),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.neutral7),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
      validator: validator,
    );
  }
}

// ---------------------------------------------------------------------------
// Hoja inferior: invitar atleta por correo
// ---------------------------------------------------------------------------
class _InviteAthleteSheet extends StatefulWidget {
  final String? teamId;
  final String? coachId;

  const _InviteAthleteSheet({required this.teamId, required this.coachId});

  @override
  State<_InviteAthleteSheet> createState() => _InviteAthleteSheetState();
}

class _InviteAthleteSheetState extends State<_InviteAthleteSheet> {
  final _formKey  = GlobalKey<FormState>();
  final _emailCtrl   = TextEditingController();
  final _messageCtrl = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (widget.coachId == null || widget.teamId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('No hay equipo seleccionado. Selecciona un equipo primero.', type: NoticeType.error),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await NotificationService().sendTeamInvitation(
        coachId: widget.coachId!,
        email: _emailCtrl.text.trim(),
        teamId: widget.teamId!,
        message: _messageCtrl.text.trim().isEmpty ? null : _messageCtrl.text.trim(),
      );
      if (!mounted) return;
      if (result != null) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('Invitación enviada correctamente.', type: NoticeType.success),
        );
      } else {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          AppNotice.snackBar('No se pudo enviar la invitación. Verifica el correo.', type: NoticeType.error),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('Error al enviar la invitación.', type: NoticeType.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(24, 20, 24, 24 + bottom),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: AppColors.neutral7,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Invitar atleta',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text(
              'Envía una invitación al correo del atleta para unirse a tu equipo.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 20),
            // Email
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Correo del atleta',
                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.neutral7),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                ),
                errorBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.error),
                ),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'El correo es obligatorio';
                final emailReg = RegExp(r'^[\w.-]+@[\w.-]+\.\w{2,}$');
                if (!emailReg.hasMatch(v.trim())) return 'Ingresa un correo válido';
                return null;
              },
            ),
            const SizedBox(height: 14),
            // Mensaje opcional
            TextFormField(
              controller: _messageCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Mensaje (opcional)',
                prefixIcon: const Icon(Icons.message_outlined, size: 20),
                filled: true,
                fillColor: AppColors.background,
                contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.neutral7),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _loading ? null : _submit,
                icon: _loading
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(color: AppColors.white, strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: const Text('Enviar invitación', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.actionPrimaryDefault,
                  foregroundColor: AppColors.actionPrimaryInverted,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(30),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        // Mini FAB
        FloatingActionButton.small(
          heroTag: heroTag,
          onPressed: onTap,
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          elevation: 4,
          child: Icon(icon, size: 20),
        ),
      ],
    );
  }
}
