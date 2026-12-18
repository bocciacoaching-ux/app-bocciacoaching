import 'package:flutter/material.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/athlete_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/athlete_training.dart';
import '../views/training_player_screen.dart';
import '../../../core/theme/app_dimens.dart';

/// Tarjeta de racha para el inicio del deportista: llamas, mensaje y acceso
/// directo a la sesión de hoy (o a "Entrenar").
class TrainingStreakCard extends StatefulWidget {
  const TrainingStreakCard({super.key});

  @override
  State<TrainingStreakCard> createState() => _TrainingStreakCardState();
}

class _TrainingStreakCardState extends State<TrainingStreakCard> {
  TrainingStreak? _streak;
  static Color get _flame => AppColors.streakFlame;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await AthleteTrainingService.instance.streak();
    if (mounted && r.data != null) setState(() => _streak = r.data);
  }

  Future<void> _go() async {
    final current = _streak?.current;
    if (current != null) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingPlayerScreen(sessionId: current.id)));
    } else {
      await Navigator.of(context).pushNamed(AppRoutes.athleteTraining);
    }
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = _streak;
    if (s == null) return const SizedBox.shrink();
    final hasCurrent = s.current != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: _go,
        child: Ink(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: s.currentStreak > 0
                  ? [AppColors.streakFlameFill, AppColors.streakFlameFill]
                  : [AppColors.primaryStrong, AppColors.headerGradientBottom],
            ),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(children: [
            const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 40),
            const SizedBox(width: AppSpace.s8),
            Text('${s.currentStreak}',
                style: const TextStyle(color: Colors.white, fontSize: AppType.headlineLg, fontWeight: FontWeight.w900)),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.currentStreak == 1 ? 'sesión seguida' : 'sesiones seguidas',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                Text(s.message, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: AppType.label)),
              ]),
            ),
            const SizedBox(width: AppSpace.s8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Text(
                hasCurrent ? (s.current!.inProgress ? 'Continuar' : 'Entrenar') : 'Ver',
                style: TextStyle(
                    color: s.currentStreak > 0 ? _flame : AppColors.primaryStrong, fontWeight: FontWeight.w900),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
