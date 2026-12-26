import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/athlete_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/athlete_training.dart';
import '../views/training_player_screen.dart';
import '../../../core/theme/app_dimens.dart';

/// Tarjeta de racha para el inicio del deportista: llamas, mensaje y acceso
/// directo a la sesión de hoy (o a "Entrenar").
///
/// Con [inHeader] se muestra como el recuadro de «Próxima competencia» del
/// coach: translúcido, para ir dentro del encabezado azul del inicio.
class TrainingStreakCard extends StatefulWidget {
  final bool inHeader;
  const TrainingStreakCard({super.key, this.inHeader = false});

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
    final action = hasCurrent ? (s.current!.inProgress ? 'rc.continuar'.tr : 'menu.entrenar'.tr) : 'tablero.ver'.tr;
    if (widget.inHeader) return _headerBox(s, action);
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
            const Icon(Symbols.local_fire_department_rounded, fill: 1, color: Colors.white, size: 40),
            const SizedBox(width: AppSpace.s8),
            Text('${s.currentStreak}',
                style: const TextStyle(color: Colors.white, fontSize: AppType.headlineLg, fontWeight: FontWeight.w900)),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.currentStreak == 1 ? 'rc.seguida1'.tr : 'rc.seguidasN'.tr,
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
                action,
                style: TextStyle(
                    color: s.currentStreak > 0 ? _flame : AppColors.primaryStrong, fontWeight: FontWeight.w900),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _headerBox(TrainingStreak s, String action) => Semantics(
        button: true,
        label: 'rc.semantica'.trParams({
          'n': '${s.currentStreak}',
          'seguidas': s.currentStreak == 1 ? 'rc.seguida1'.tr : 'rc.seguidasN'.tr,
          'mensaje': s.message,
          'accion': action,
        }),
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: _go,
            child: Ink(
              // Mismos colores que la tarjeta de móvil: naranja con racha, azul sin ella.
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: s.currentStreak > 0
                      ? [AppColors.streakFlameFill, AppColors.streakFlameFill]
                      : [AppColors.primaryStrong, AppColors.headerGradientBottom],
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Container(
              constraints: const BoxConstraints(minWidth: 220, maxWidth: 300),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('rc.titulo'.tr,
                    style: TextStyle(fontSize: AppType.caption, letterSpacing: 0.4, color: Colors.white)),
                const SizedBox(height: AppSpace.s2),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Symbols.local_fire_department_rounded, fill: 1, color: Colors.white, size: 26),
                  const SizedBox(width: AppSpace.s4),
                  Text((s.currentStreak == 1 ? 'rc.sesion1' : 'rc.sesionesN').trParams({'n': '${s.currentStreak}'}),
                      style: const TextStyle(fontSize: AppType.headline, fontWeight: FontWeight.bold, color: Colors.white)),
                ]),
                Text(s.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppType.label, color: Colors.white)),
                const SizedBox(height: AppSpace.s8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s6),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.md)),
                  child: Text(action,
                      style: TextStyle(
                          fontSize: AppType.label,
                          color: s.currentStreak > 0 ? _flame : AppColors.primaryStrong,
                          fontWeight: FontWeight.w900)),
                ),
              ]),
            ),
            ),
          ),
        ),
      );
}
