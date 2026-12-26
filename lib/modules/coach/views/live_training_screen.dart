import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/live_training_widgets.dart';
import 'training_session_detail_screen.dart' show openSessionDetail;
import '../../../core/theme/app_dimens.dart';

/// Seguimiento en vivo de una sola sesión (teléfono, o al tocar la notificación).
class LiveTrainingScreen extends StatelessWidget {
  final String sessionId;
  final String? athleteName;

  const LiveTrainingScreen({super.key, required this.sessionId, this.athleteName});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: Icon(Symbols.arrow_back_rounded, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          LivePulse(size: 8),
          const SizedBox(width: AppSpace.s6),
          Flexible(
            child: Text(athleteName == null ? 'menu.enVivo'.tr : 'liveTraining.vivo'.trParams({'a': '$athleteName'}),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTextStyles.titleLarge.copyWith(fontSize: AppType.titleSm)),
          ),
        ]),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'liveTraining.todosEntrenamientosVivo'.tr,
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.liveTrainings),
            icon: Icon(Symbols.dashboard_rounded, color: AppColors.iconMuted),
          ),
          const SizedBox(width: AppSpace.s4),
        ],
      ),
      body: LiveTrainingPanel(
        sessionId: sessionId,
        embedded: true,
        onOpenDetail: () => openSessionDetail(context, sessionId),
      ),
    );
  }
}
