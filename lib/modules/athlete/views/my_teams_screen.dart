import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/team_membership_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../coach/widgets/macrocycle_style.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// Deportista: los equipos de los que hace parte y salir de uno. Sus
/// evaluaciones no se borran al salir: siguen siendo suyas.
class MyTeamsScreen extends StatefulWidget {
  const MyTeamsScreen({super.key});

  @override
  State<MyTeamsScreen> createState() => _MyTeamsScreenState();
}

class _MyTeamsScreenState extends State<MyTeamsScreen> {
  final _service = TeamMembershipService.instance;
  List<MyTeam>? _teams;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _service.myTeams();
    if (!mounted) return;
    setState(() {
      _teams = r.data ?? _teams;
      _error = r.ok ? null : r.error;
    });
  }

  Future<void> _leave(MyTeam t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Salir de ${t.name}?'),
        content: Text(
          '${t.coachName} y el equipo dejarán de ver tu información, entrenamientos y evaluaciones.\n\n'
          'Tus evaluaciones no se borran: siguen siendo tuyas y las verá tu entrenador actual.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(c).pop(true),
            child: const Text('Salir del equipo'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final me = context.read<SessionProvider>().session?.userId;
    if (me == null) return;
    setState(() => _busy.add(t.teamId));
    final r = await _service.removeAthlete(t.teamId, me);
    if (!mounted) return;
    setState(() => _busy.remove(t.teamId));
    showMacroSnack(context, r.ok ? (r.message ?? 'Saliste del equipo.') : r.error!, success: r.ok, error: !r.ok);
    if (!r.ok) return;
    // El resto de la app (inicio, calendario) deja de mostrar ese equipo.
    final teams = context.read<TeamProvider>();
    await _load();
    await teams.fetchTeams(me);
  }

  @override
  Widget build(BuildContext context) {
    final teams = _teams;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: Text('Mis equipos',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm)),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        color: AppColors.primary,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s32),
          children: [
            if (teams == null && _error == null)
              const Padding(padding: EdgeInsets.all(AppSpace.s32), child: Center(child: CircularProgressIndicator()))
            else if (teams == null)
              Padding(
                padding: const EdgeInsets.all(AppSpace.s16),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else if (teams.isEmpty)
              Container(
                padding: const EdgeInsets.all(AppSpace.s16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text('No haces parte de ningún equipo. Cuando un entrenador te invite, la invitación llega a tus notificaciones.',
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(children: [
                  for (var i = 0; i < teams.length; i++) ...[
                    if (i > 0) Divider(height: 1, color: AppColors.border),
                    _row(teams[i]),
                  ],
                ]),
              ),
            const SizedBox(height: AppSpace.s12),
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline_rounded, size: 18, color: AppColors.primary),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text(
                    'Tus evaluaciones son tuyas. Si sales de un equipo no se borran: las verá tu entrenador actual. '
                    'El equipo que dejas ya no verá tu información.',
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.35),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(MyTeam t) {
    final initials = t.name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();
    final since = t.since == null ? '' : ' · desde ${_months[t.since!.month - 1]} ${t.since!.year}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      child: Row(children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(AppRadius.sm)),
          child: Text(initials.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body, color: AppColors.textPrimary)),
            Text('Entrenador: ${t.coachName}$since',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
          ]),
        ),
        if (_busy.contains(t.teamId))
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        else
          PopupMenuButton<String>(
            tooltip: 'Opciones',
            icon: Icon(Icons.more_vert_rounded, color: AppColors.iconMuted),
            onSelected: (_) => _leave(t),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'leave',
                child: Row(children: [
                  Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
                  const SizedBox(width: AppSpace.s8),
                  const Text('Salir del equipo'),
                ]),
              ),
            ],
          ),
      ]),
    );
  }
}
