import '../../../core/features/feature_keys.dart';
import '../../../shared/widgets/feature_lock.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/active_evaluation.dart';
import '../../../data/models/active_direction_evaluation.dart';
import '../../../data/models/active_saremas_evaluation.dart';
import '../../../data/providers/force_test_provider.dart';
import '../../../data/providers/direction_test_provider.dart';
import '../../../data/providers/saremas_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../data/providers/team_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../shared/widgets/app_dialog.dart';
import '../../../shared/widgets/info_card.dart';
import '../../../shared/widgets/app_scaffold.dart';

/// Widget reutilizable con el contenido de evaluaciones (sin Scaffold),
/// para poder embeberse dentro del DashboardScreen.
class EvaluationsBody extends StatefulWidget {
  const EvaluationsBody({super.key});

  @override
  State<EvaluationsBody> createState() => _EvaluationsBodyState();
}

class _EvaluationsBodyState extends State<EvaluationsBody> {
  /// `null` = no se ha consultado o no hay evaluación activa (fuerza).
  ActiveEvaluation? _activeEval;

  /// `null` = no se ha consultado o no hay evaluación activa (dirección).
  ActiveDirectionEvaluation? _activeDirectionEval;

  /// `null` = no se ha consultado o no hay evaluación activa (SAREMAS+).
  ActiveSaremasEvaluation? _activeSaremasEval;

  /// `true` mientras se ejecuta la petición GET para fuerza.
  bool _checking = false;

  /// `true` mientras se ejecuta la petición GET para dirección.
  bool _checkingDirection = false;

  /// `true` mientras se ejecuta la petición GET para SAREMAS+.
  bool _checkingSaremas = false;

  // ─────────────────────────────────────────────────────────────────
  //  Clic en la tarjeta de Evaluación de Fuerza
  // ─────────────────────────────────────────────────────────────────
  Future<void> _onForceCardTap() async {
    // Evitar doble tap mientras carga
    if (_checking) return;

    setState(() {
      _checking = true;
      _activeEval = null;
    });

    final provider = context.read<ForceTestProvider>();
    final session = context.read<SessionProvider>().session;
    final team = context.read<TeamProvider>().selectedTeam;

    final coachId = session?.userId ?? '';
    final teamId = team?.teamId ?? '';

    final result = await provider.checkForActiveEvaluation(teamId, coachId);

    if (!mounted) return;

    if (result != null) {
      // Hay una evaluación activa → mostrar la card con info
      setState(() {
        _activeEval = result;
        _checking = false;
      });
    } else {
      // No hay evaluación activa → confirmar antes de navegar al setup
      setState(() {
        _activeEval = null;
        _checking = false;
      });
      if (!mounted) return;
      final confirmed = await AppDialog.confirm(
        context,
        title: 'Nueva evaluación',
        message:
            '¿Deseas iniciar una nueva evaluación de fuerza? Asegúrate de tener a los atletas listos.',
        confirmLabel: 'Iniciar',
        icon: Icons.assignment_add,
      );
      if (!confirmed || !mounted) return;
      await provider.resetForNewEvaluation();
      if (!mounted) return;
      Navigator.of(context).pushNamed('/force-test-module');
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  Continuar la evaluación activa
  // ─────────────────────────────────────────────────────────────────
  Future<void> _continueActiveEvaluation() async {
    final provider = context.read<ForceTestProvider>();
    await provider.resumeEvaluation(_activeEval!);
    if (!mounted) return;
    // Limpiar estado para que al volver la card desaparezca
    setState(() => _activeEval = null);
    Navigator.of(context).pushNamed('/force-test-module');
  }

  // ─────────────────────────────────────────────────────────────────
  //  Descartar la card (volver al estado normal sin navegar)
  // ─────────────────────────────────────────────────────────────────
  void _dismissActiveCard() {
    setState(() => _activeEval = null);
  }

  // ─────────────────────────────────────────────────────────────────
  //  Descartar la evaluación pendiente de fuerza definitivamente
  // ─────────────────────────────────────────────────────────────────
  Future<void> _discardActiveEvaluation() async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Descartar evaluación',
      message:
          '¿Estás seguro de que deseas descartar esta evaluación? Se perderán todos los lanzamientos registrados y no podrás recuperarlos.',
      confirmLabel: 'Descartar',
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<ForceTestProvider>();
    final session = context.read<SessionProvider>().session;
    final coachId = session?.userId ?? '';
    final evalId = _activeEval?.assessStrengthId;

    if (evalId != null) {
      await provider.cancelEvaluation(
        assessStrengthId: evalId,
        coachId: coachId,
        reason: 'Descartada por el coach desde la pantalla de evaluaciones',
      );
    } else {
      await provider.resetForNewEvaluation();
    }

    if (!mounted) return;
    setState(() => _activeEval = null);
  }

  // ─────────────────────────────────────────────────────────────────
  //  Clic en la tarjeta de Evaluación de Control de Dirección
  // ─────────────────────────────────────────────────────────────────
  Future<void> _onDirectionCardTap() async {
    if (_checkingDirection) return;

    setState(() {
      _checkingDirection = true;
      _activeDirectionEval = null;
    });

    final provider = context.read<DirectionTestProvider>();
    final session = context.read<SessionProvider>().session;
    final team = context.read<TeamProvider>().selectedTeam;

    final coachId = session?.userId ?? '';
    final teamId = team?.teamId ?? '';

    final result = await provider.checkForActiveEvaluation(teamId, coachId);

    if (!mounted) return;

    if (result != null) {
      // Hay una evaluación activa → mostrar la card con info
      setState(() {
        _activeDirectionEval = result;
        _checkingDirection = false;
      });
    } else {
      // No hay evaluación activa → confirmar antes de navegar al setup
      setState(() {
        _activeDirectionEval = null;
        _checkingDirection = false;
      });
      if (!mounted) return;
      final confirmed = await AppDialog.confirm(
        context,
        title: 'Nueva evaluación',
        message:
            '¿Deseas iniciar una nueva evaluación de control de dirección? Asegúrate de tener a los atletas listos.',
        confirmLabel: 'Iniciar',
        icon: Icons.sports_rounded,
      );
      if (!confirmed || !mounted) return;
      await provider.resetForNewEvaluation();
      if (!mounted) return;
      Navigator.of(context).pushNamed('/direction-test-module');
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  Continuar la evaluación de dirección activa
  // ─────────────────────────────────────────────────────────────────
  Future<void> _continueActiveDirectionEvaluation() async {
    final provider = context.read<DirectionTestProvider>();
    await provider.resumeEvaluation(_activeDirectionEval!);
    if (!mounted) return;
    setState(() => _activeDirectionEval = null);
    Navigator.of(context).pushNamed('/direction-test-module');
  }

  // ─────────────────────────────────────────────────────────────────
  //  Descartar la card de dirección
  // ─────────────────────────────────────────────────────────────────
  void _dismissActiveDirectionCard() {
    setState(() => _activeDirectionEval = null);
  }

  // ─────────────────────────────────────────────────────────────────
  //  Descartar la evaluación pendiente de dirección definitivamente
  // ─────────────────────────────────────────────────────────────────
  Future<void> _discardActiveDirectionEvaluation() async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Descartar evaluación',
      message:
          '¿Estás seguro de que deseas descartar esta evaluación de dirección? Se perderán todos los lanzamientos registrados y no podrás recuperarlos.',
      confirmLabel: 'Descartar',
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    final provider = context.read<DirectionTestProvider>();
    final session = context.read<SessionProvider>().session;
    final coachId = session?.userId ?? '';
    final evalId = _activeDirectionEval?.assessDirectionId;

    if (evalId != null) {
      await provider.cancelEvaluation(
        assessDirectionId: evalId,
        coachId: coachId,
        reason: 'Descartada por el coach desde la pantalla de evaluaciones',
      );
    } else {
      await provider.resetForNewEvaluation();
    }

    if (!mounted) return;
    setState(() => _activeDirectionEval = null);
  }

  // ─────────────────────────────────────────────────────────────────
  //  Clic en la tarjeta de Evaluación SAREMAS+
  // ─────────────────────────────────────────────────────────────────
  Future<void> _onSaremasCardTap() async {
    if (_checkingSaremas) return;

    setState(() {
      _checkingSaremas = true;
      _activeSaremasEval = null;
    });

    final provider = context.read<SaremasProvider>();
    final session = context.read<SessionProvider>().session;
    final team = context.read<TeamProvider>().selectedTeam;

    final coachId = session?.userId ?? '';
    final teamId = team?.teamId ?? '';

    final result = await provider.checkForActiveEvaluation(teamId, coachId);

    if (!mounted) return;

    if (result != null) {
      setState(() {
        _activeSaremasEval = result;
        _checkingSaremas = false;
      });
    } else {
      setState(() {
        _activeSaremasEval = null;
        _checkingSaremas = false;
      });
      if (!mounted) return;
      final confirmed = await AppDialog.confirm(
        context,
        title: 'Nueva evaluación',
        message:
            '¿Deseas iniciar una nueva evaluación SAREMAS+? Son 28 lanzamientos en 4 diagonales.',
        confirmLabel: 'Iniciar',
        icon: Icons.star_rounded,
      );
      if (!confirmed || !mounted) return;
      await provider.resetForNewEvaluation();
      if (!mounted) return;
      Navigator.of(context).pushNamed('/saremas-test-module');
    }
  }

  // ─────────────────────────────────────────────────────────────────
  //  Continuar la evaluación SAREMAS+ activa
  // ─────────────────────────────────────────────────────────────────
  Future<void> _continueActiveSaremasEvaluation() async {
    final provider = context.read<SaremasProvider>();
    await provider.resumeEvaluation(_activeSaremasEval!);
    if (!mounted) return;
    setState(() => _activeSaremasEval = null);
    Navigator.of(context).pushNamed('/saremas-test-module');
  }

  // ─────────────────────────────────────────────────────────────────
  //  Descartar la card de SAREMAS+
  // ─────────────────────────────────────────────────────────────────
  void _dismissActiveSaremasCard() {
    setState(() => _activeSaremasEval = null);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: false,
      child: ResponsiveUtils.constrainedContainer(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            24.0,
            24.0,
            24.0,
            24.0 + MediaQuery.of(context).padding.bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // ── Tarjeta Evaluación de Fuerza ──────────────────────
            // Con candado si el plan no la incluye (FeatureLocked).
            FeatureLocked(
              featureKey: FeatureKeys.coachEvalStrength,
              child: GestureDetector(
                onTap: _checking ? null : _onForceCardTap,
                child: _buildForceEvaluationCard(),
              ),
            ),

            // ── Card de evaluación activa (aparece después del clic) ─
            if (_activeEval != null) ...[
              const SizedBox(height: 16),
              _buildActiveEvaluationCard(_activeEval!),
            ],

            const SizedBox(height: 24),

            // ── Tarjeta Evaluación de Control de Dirección ─────────
            FeatureLocked(
              featureKey: FeatureKeys.coachEvalDirection,
              child: GestureDetector(
                onTap: _checkingDirection ? null : _onDirectionCardTap,
                child: _buildDirectionEvaluationCard(),
              ),
            ),

            // ── Card de evaluación de dirección activa ─────────────
            if (_activeDirectionEval != null) ...[
              const SizedBox(height: 16),
              _buildActiveDirectionEvaluationCard(_activeDirectionEval!),
            ],

            const SizedBox(height: 24),

            // ── Tarjeta Evaluación SAREMAS+ ────────────────────────
            FeatureLocked(
              featureKey: FeatureKeys.coachEvalSaremas,
              child: GestureDetector(
                onTap: _onSaremasCardTap,
                child: _buildSaremasEvaluationCard(),
              ),
            ),

            // ── Card de evaluación SAREMAS+ activa ─────────────────
            if (_activeSaremasEval != null) ...[
              const SizedBox(height: 16),
              _buildActiveSaremasEvaluationCard(_activeSaremasEval!),
            ],

            const SizedBox(height: 32),

            // ── Info ───────────────────────────────────────────────
            const InfoCard.info(
              title: 'Información sobre las evaluaciones',
              message:
                  'Las evaluaciones están diseñadas para medir el rendimiento de los atletas de forma precisa y objetiva. Selecciona la evaluación apropiada según tus objetivos de entrenamiento.',
              margin: EdgeInsets.zero,
            ),
          ],
        ),
      ),
    ),
  );
}

  // ─────────────────────────────────────────────────────────────────
  //  Tarjeta de Evaluación de Fuerza con indicador de loading
  // ─────────────────────────────────────────────────────────────────
  Widget _buildForceEvaluationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('⚡', style: TextStyle(fontSize: 24)),
              Row(
                children: [
                  if (_checking)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 18,
                      height: 18,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.infoBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'FUERZA',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Evaluación de control de fuerza',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _checking
                ? 'Verificando evaluaciones pendientes…'
                : 'Descripción de la evaluación de fuerza, con detalles sobre su estructura y objetivos.',
            style: TextStyle(
              fontSize: 14,
              color: _checking ? AppColors.primary : AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Card: evaluación activa pendiente
  // ─────────────────────────────────────────────────────────────────
  Widget _buildActiveEvaluationCard(ActiveEvaluation eval) {
    final athleteNames = eval.athletes.map((a) => a.athleteName).join(', ');
    final throwsDone = eval.completedThrowsCount;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary30, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: AppColors.primary20,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Encabezado ────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.actionPrimaryActive],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.primary20,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.pending_actions_rounded,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Evaluación pendiente',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.white,
                    ),
                  ),
                ),
                // Botón cerrar
                GestureDetector(
                  onTap: _dismissActiveCard,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.primary20,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: AppColors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Cuerpo ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow(Icons.edit_note_rounded, 'Nombre', eval.description),
                const SizedBox(height: 10),
                _infoRow(Icons.groups_rounded, 'Equipo', eval.teamName),
                if (athleteNames.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _infoRow(
                      Icons.person_outline_rounded, 'Atletas', athleteNames),
                ],
                const SizedBox(height: 10),
                _infoRow(
                  Icons.sports_rounded,
                  'Lanzamientos',
                  '$throwsDone registrados',
                ),
                const SizedBox(height: 16),

                // ── Barra de progreso ──────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Progreso',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      '$throwsDone / 36 tiros',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: throwsDone / 36,
                    minHeight: 7,
                    backgroundColor: AppColors.neutral8,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.secondary,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // ── Aviso ──────────────────────────────────────────
                const InfoCard.info(
                  message:
                      'No puedes crear una nueva prueba mientras tengas una pendiente.',
                  margin: EdgeInsets.zero,
                ),

                const SizedBox(height: 16),

                // ── Botones ────────────────────────────────────────
                Row(
                  children: [
                    // Botón descartar
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _discardActiveEvaluation,
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text(
                          'Descartar',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.neutral3,
                          side: const BorderSide(color: AppColors.neutral7),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Botón continuar
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _continueActiveEvaluation,
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text(
                          'CONTINUAR',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: AppColors.primary),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.neutral2,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Tarjeta de Evaluación de Control de Dirección con loading
  // ─────────────────────────────────────────────────────────────────
  Widget _buildDirectionEvaluationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('🎯', style: TextStyle(fontSize: 24)),
              Row(
                children: [
                  if (_checkingDirection)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 18,
                      height: 18,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppColors.accent4,
                        ),
                      ),
                    ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.accent4x10,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'TÉCNICA',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent4,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Evaluación de control de dirección',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _checkingDirection
                ? 'Verificando evaluaciones pendientes…'
                : 'Descripción de la evaluación de control de dirección, con detalles sobre su estructura y objetivos.',
            style: TextStyle(
              fontSize: 14,
              color: _checkingDirection
                  ? AppColors.accent4
                  : AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Card: evaluación de dirección activa pendiente
  // ─────────────────────────────────────────────────────────────────
  Widget _buildActiveDirectionEvaluationCard(ActiveDirectionEvaluation eval) {
    final athleteNames = eval.athletes.map((a) => a.athleteName).join(', ');
    final throwsDone = eval.completedThrowsCount;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: AppColors.accent4.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent4.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Encabezado ────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.accent4,
                  AppColors.accent4.withValues(alpha: 0.75),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.pending_actions_rounded,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Evaluación de dirección pendiente',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.white,
                    ),
                  ),
                ),
                // Botón cerrar
                GestureDetector(
                  onTap: _dismissActiveDirectionCard,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: AppColors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Cuerpo ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow(Icons.edit_note_rounded, 'Nombre', eval.description),
                const SizedBox(height: 10),
                _infoRow(Icons.groups_rounded, 'Equipo', eval.teamName),
                if (athleteNames.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _infoRow(
                      Icons.person_outline_rounded, 'Atletas', athleteNames),
                ],
                const SizedBox(height: 10),
                _infoRow(
                  Icons.sports_rounded,
                  'Lanzamientos',
                  '$throwsDone registrados',
                ),
                const SizedBox(height: 16),

                // ── Barra de progreso ──────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Progreso',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      '$throwsDone / 36 tiros',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent4,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: throwsDone / 36,
                    minHeight: 7,
                    backgroundColor: AppColors.neutral8,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.accent4,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                const InfoCard.info(
                  message:
                      'No puedes crear una nueva prueba mientras tengas una pendiente.',
                  margin: EdgeInsets.zero,
                ),

                const SizedBox(height: 16),

                // ── Botones (Descartar / Continuar) ───────────────
                Row(
                  children: [
                    // Botón descartar
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _discardActiveDirectionEvaluation,
                        icon:
                            const Icon(Icons.delete_outline_rounded, size: 18),
                        label: const Text(
                          'Descartar',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.neutral3,
                          side: const BorderSide(color: AppColors.neutral7),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Botón continuar
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: _continueActiveDirectionEvaluation,
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text(
                          'CONTINUAR',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accent4,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Tarjeta de Evaluación SAREMAS+
  // ─────────────────────────────────────────────────────────────────
  Widget _buildSaremasEvaluationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppColors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('⭐', style: TextStyle(fontSize: 24)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.accent5x25,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'SAREMAS+',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Evaluación SAREMAS+',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Evaluación integral de 28 lanzamientos en 4 diagonales, con punteo por componente técnico.',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Card: evaluación SAREMAS+ activa pendiente
  // ─────────────────────────────────────────────────────────────────
  Widget _buildActiveSaremasEvaluationCard(ActiveSaremasEvaluation eval) {
    final athleteNames =
        eval.athletes.map((a) => a.name ?? 'Atleta ${a.athleteId}').join(', ');
    final throwsDone =
        eval.athletes.fold<int>(0, (sum, a) => sum + a.throws_.length);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: AppColors.accent5.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent5.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Encabezado ────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.accent5,
                  AppColors.accent5.withValues(alpha: 0.75),
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.pending_actions_rounded,
                    color: AppColors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Evaluación SAREMAS+ Pendiente',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.white,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _dismissActiveSaremasCard,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: AppColors.white,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Cuerpo ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _infoRow(Icons.edit_note_rounded, 'Nombre',
                    eval.description ?? 'Evaluación SAREMAS+'),
                const SizedBox(height: 10),
                _infoRow(
                    Icons.groups_rounded, 'Equipo', 'Equipo ${eval.teamId}'),
                if (athleteNames.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _infoRow(
                      Icons.person_outline_rounded, 'Atletas', athleteNames),
                ],
                const SizedBox(height: 10),
                _infoRow(
                  Icons.sports_rounded,
                  'Lanzamientos',
                  '$throwsDone registrados',
                ),
                const SizedBox(height: 16),

                // ── Barra de progreso ──────────────────────────────
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Progreso',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      '$throwsDone / 28 tiros',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: throwsDone / 28,
                    minHeight: 7,
                    backgroundColor: AppColors.neutral8,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.accent5,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                const InfoCard.info(
                  message:
                      'No puedes crear una nueva prueba mientras tengas una pendiente.',
                  margin: EdgeInsets.zero,
                ),

                const SizedBox(height: 16),

                // ── Botón continuar ────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _continueActiveSaremasEvaluation,
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text(
                      'CONTINUAR EVALUACIÓN',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent5,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────
  //  Tarjeta genérica de tipo de evaluación (reservada para uso futuro)
  // ─────────────────────────────────────────────────────────────────
}

// ──────────────────────────────────────────────────────────────────────────────
// Pantalla standalone (se mantiene para rutas directas si se necesitara)
// ──────────────────────────────────────────────────────────────────────────────
class EvaluationsScreen extends StatefulWidget {
  const EvaluationsScreen({super.key});

  @override
  State<EvaluationsScreen> createState() => _EvaluationsScreenState();
}

class _EvaluationsScreenState extends State<EvaluationsScreen> {
  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      appBar: AppBar(
        title: const Text('Evaluaciones'),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
      ),
      body: const EvaluationsBody(),
    );
  }
}
