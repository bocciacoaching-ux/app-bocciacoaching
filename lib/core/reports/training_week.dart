import '../../data/models/coach_agenda.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Carga de un día: lanzamientos planificados, hechos y perdidos.
class DayLoad {
  final DateTime date;
  final int planned;
  final int done;

  /// De sesiones canceladas o que pasaron sin hacerse.
  final int lost;
  const DayLoad(this.date, this.planned, this.done, this.lost);
}

/// Tablero de la semana del entrenador: sesiones por día, carga y quién entrena ahora.
class TrainingWeek {
  final DateTime weekStart;
  final List<AgendaSession> sessions;
  final DateTime today;

  TrainingWeek(DateTime weekStart, Iterable<AgendaSession> sessions, {DateTime? today})
      : weekStart = _day(weekStart),
        sessions = sessions.toList(),
        today = _day(today ?? DateTime.now());

  List<DateTime> get days => [for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i))];

  static int _time(String? t) {
    final p = (t ?? '').split(':');
    if (p.length != 2) return 24 * 60;
    return (int.tryParse(p[0]) ?? 24) * 60 + (int.tryParse(p[1]) ?? 0);
  }

  /// Sesiones del día: por hora y luego por atleta.
  List<AgendaSession> on(DateTime day) {
    final d = _day(day);
    return sessions.where((s) => _day(s.date) == d).toList()
      ..sort((a, b) {
        final t = _time(a.scheduledTime).compareTo(_time(b.scheduledTime));
        return t != 0 ? t : a.athleteName.toLowerCase().compareTo(b.athleteName.toLowerCase());
      });
  }

  /// Pasó sin hacerse: día anterior a hoy y sigue programada.
  bool missed(AgendaSession s) => _day(s.date).isBefore(today) && s.canMove;

  DayLoad load(DateTime day) {
    var planned = 0, done = 0, lost = 0;
    for (final s in on(day)) {
      if (s.cancelled) {
        lost += s.throws;
        continue;
      }
      planned += s.throws;
      done += s.isDone ? (s.doneThrows > 0 ? s.doneThrows : s.throws) : s.doneThrows;
      if (missed(s)) lost += s.throws;
    }
    return DayLoad(_day(day), planned, done, lost);
  }

  List<DayLoad> get loads => [for (final d in days) load(d)];

  int get live => sessions.where((s) => s.inProgress).length;

  int get planned => sessions.where((s) => !s.cancelled).length;

  int get done => sessions.where((s) => s.isDone).length;

  /// Solo las sesiones de los atletas indicados (null = todos).
  TrainingWeek only(Set<String>? athleteIds) => athleteIds == null
      ? this
      : TrainingWeek(weekStart, sessions.where((s) => athleteIds.contains(s.athleteId)), today: today);

  /// Bloque normalizado para elegir su color (Propulsión, SAREMAS+, 2x1, Escenarios u otro).
  static String blockKind(String name) {
    final n = name.toLowerCase();
    if (n.contains('propul')) return 'propulsion';
    if (n.contains('saremas')) return 'saremas';
    if (n.contains('2x1') || n.contains('2 x 1')) return '2x1';
    if (n.contains('escenario')) return 'escenarios';
    return 'otro';
  }
}
