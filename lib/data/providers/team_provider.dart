import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/team.dart';
import '../models/team_member.dart';
import '../../core/services/team_service.dart';
import '../../core/constants/app_constants.dart';

enum TeamLoadingStatus { idle, loading, success, error }

class TeamProvider extends ChangeNotifier {
  final TeamService _teamService = TeamService();

  // ── Estado de equipos ─────────────────────────────────────────────────
  List<Team> _teams = [];
  Team? _selectedTeam;
  TeamLoadingStatus _status = TeamLoadingStatus.idle;
  String? _errorMessage;

  List<Team> get teams => List.unmodifiable(_teams);
  Team? get selectedTeam => _selectedTeam;
  TeamLoadingStatus get status => _status;
  String? get errorMessage => _errorMessage;

  /// Equipo elegido la última vez (se recuerda al recargar la página o reabrir la app).
  static const _selectedKey = 'selected_team_id';

  /// Carga de equipos en curso: quien llame mientras tanto espera la misma.
  Future<void>? _inFlight;

  /// true cuando ya se intentó cargar los equipos al menos una vez en esta sesión.
  bool get loadedOnce => _status == TeamLoadingStatus.success || _status == TeamLoadingStatus.error;

  bool get isLoading => _status == TeamLoadingStatus.loading;
  bool get hasError => _status == TeamLoadingStatus.error;
  bool get hasTeams => _teams.isNotEmpty;

  // ── Estado de miembros (atletas) del equipo seleccionado ──────────────
  List<TeamMember> _members = [];
  TeamLoadingStatus _membersStatus = TeamLoadingStatus.idle;
  String? _membersErrorMessage;

  List<TeamMember> get members => List.unmodifiable(_members);
  TeamLoadingStatus get membersStatus => _membersStatus;
  String? get membersErrorMessage => _membersErrorMessage;

  bool get isMembersLoading => _membersStatus == TeamLoadingStatus.loading;
  bool get hasMembersError => _membersStatus == TeamLoadingStatus.error;
  bool get hasMembers => _members.isNotEmpty;

  // ── Equipos ───────────────────────────────────────────────────────────

  /// Obtiene los equipos del coach desde GET /api/v1/users/{userId}/teams
  Future<void> fetchTeams(String coachId) {
    // Si ya hay una carga en curso, se espera esa (antes se devolvía sin esperar
    // y la pantalla seguía sin equipo).
    return _inFlight ??= _fetchTeams(coachId).whenComplete(() => _inFlight = null);
  }

  /// Carga los equipos solo si aún no se han cargado (al abrir una pantalla directamente).
  Future<void> ensureLoaded(String userId) =>
      (_teams.isEmpty && !loadedOnce) || _inFlight != null ? fetchTeams(userId) : Future.value();

  Future<void> _fetchTeams(String coachId) async {
    _status = TeamLoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    final result = await _teamService.getTeamsForUser(coachId: coachId);

    if (result != null) {
      _teams = result;
      // Si no hay equipo seleccionado o el seleccionado ya no existe: el que se eligió
      // la última vez (recarga de la página) o, si no, el primero.
      if (_selectedTeam == null ||
          !_teams.any((t) => t.teamId == _selectedTeam!.teamId)) {
        final savedId = await _savedTeamId();
        _selectedTeam = _teams.where((t) => t.teamId == savedId).firstOrNull ??
            (_teams.isNotEmpty ? _teams.first : null);
      } else {
        // Datos frescos del mismo equipo (nombre, imagen…).
        _selectedTeam = _teams.firstWhere((t) => t.teamId == _selectedTeam!.teamId);
      }
      _status = TeamLoadingStatus.success;
    } else {
      _errorMessage =
          'No se pudieron cargar los equipos. Verifica tu conexión e intenta de nuevo.';
      _status = TeamLoadingStatus.error;
    }

    notifyListeners();

    // Cargar los miembros del equipo seleccionado automáticamente.
    if (_selectedTeam != null) {
      await fetchMembers(_selectedTeam!.teamId);
    }
  }

  /// Selecciona un equipo activo y carga sus miembros.
  Future<void> selectTeam(Team team) async {
    _selectedTeam = team;
    notifyListeners();
    _saveTeamId(team.teamId);
    await fetchMembers(team.teamId);
  }

  // ── Miembros (atletas) ────────────────────────────────────────────────

  /// Obtiene los atletas del equipo desde
  /// GET /api/v1/teams/{teamId}/members?roleId=
  Future<void> fetchMembers(String teamId) async {
    if (_membersStatus == TeamLoadingStatus.loading) return;

    _membersStatus = TeamLoadingStatus.loading;
    _membersErrorMessage = null;
    notifyListeners();

    final result = await _teamService.getUsersForTeam(
      teamId: teamId,
      rolId: AppConstants.roleAthleteId, // deportista
    );

    if (result != null) {
      _members = result;
      _membersStatus = TeamLoadingStatus.success;
    } else {
      _membersErrorMessage =
          'No se pudieron cargar los atletas. Verifica tu conexión e intenta de nuevo.';
      _membersStatus = TeamLoadingStatus.error;
    }

    notifyListeners();
  }

  Future<String?> _savedTeamId() async {
    try {
      return (await SharedPreferences.getInstance()).getString(_selectedKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveTeamId(String? teamId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (teamId == null) {
        await prefs.remove(_selectedKey);
      } else {
        await prefs.setString(_selectedKey, teamId);
      }
    } catch (_) {}
  }

  /// Limpia toda la información (útil al cerrar sesión).
  void clear() {
    _saveTeamId(null);
    _teams = [];
    _selectedTeam = null;
    _status = TeamLoadingStatus.idle;
    _errorMessage = null;
    _members = [];
    _membersStatus = TeamLoadingStatus.idle;
    _membersErrorMessage = null;
    notifyListeners();
  }
}
