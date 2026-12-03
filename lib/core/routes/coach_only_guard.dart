import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import '../../data/providers/session_provider.dart';
import '../theme/app_colors.dart';
import '../utils/menu_navigation.dart';
import 'app_routes.dart';

/// Rutas que solo puede usar el entrenador (crear y registrar evaluaciones).
///
/// Si un atleta llega a una de ellas (enlace, notificación, ruta escrita a
/// mano), ve un aviso y un acceso a "Mis evaluaciones" en lugar de la
/// pantalla. La API también rechaza la creación con 403.
class CoachOnlyGuard extends GetMiddleware {
  CoachOnlyGuard() : super(priority: 4);

  @override
  Widget onPageBuilt(Widget page) => CoachOnlyView(child: page);
}

class CoachOnlyView extends StatelessWidget {
  final Widget child;
  const CoachOnlyView({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isAthlete = context.watch<SessionProvider>().session?.isAthlete ?? false;
    if (!isAthlete) return child;

    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        automaticallyImplyLeading: canPop,
        title: const Text('Evaluaciones',
            style: TextStyle(color: AppColors.black, fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.primary10,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.lock_person_outlined, color: AppColors.primary, size: 34),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Solo tu entrenador puede crear evaluaciones',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Cuando termine una evaluación, verás tus resultados, estadísticas y '
                  'gráficas en "Mis evaluaciones".',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => MenuNavigation.go(context, AppRoutes.myEvaluations),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.insights_rounded, size: 18),
                  label: const Text('Ver mis evaluaciones'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
