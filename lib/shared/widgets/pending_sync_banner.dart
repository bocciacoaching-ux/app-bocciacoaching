import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../core/offline/offline_outbox.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';

/// Aviso de lo guardado sin conexión: cuántas evaluaciones esperan señal para
/// enviarse, con "Sincronizar ahora" y el detalle por evaluación. También
/// muestra las que el servidor rechazó, para descartarlas a conciencia.
class PendingSyncBanner extends StatelessWidget {
  const PendingSyncBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final outbox = OfflineOutbox.instance;
    return AnimatedBuilder(
      animation: outbox,
      builder: (context, _) {
        final pending = outbox.pendingGroups;
        final failed = outbox.failedGroups;
        if (pending.isEmpty && failed.isEmpty) return const SizedBox.shrink();
        final hasFailed = failed.isNotEmpty;
        final color = hasFailed ? AppColors.error : AppColors.warning;
        final text = hasFailed && pending.isEmpty
            ? (failed.length == 1 ? 'ps.rechazada1'.tr : 'ps.rechazadasN'.trParams({'n': '${failed.length}'}))
            : (pending.length == 1 ? 'ps.pendiente1'.tr : 'ps.pendientesN'.trParams({'n': '${pending.length}'}));
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s12),
          child: Material(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              onTap: () => _showDetail(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.s12),
                child: Row(children: [
                  if (outbox.syncing)
                    const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    Icon(hasFailed ? Symbols.error_rounded : Symbols.cloud_upload_rounded, fill: hasFailed ? 1 : 0, size: 20, color: color),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(text,
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.3)),
                  ),
                  if (pending.isNotEmpty)
                    TextButton(
                      onPressed: outbox.syncing ? null : () => outbox.sync(),
                      child: Text('ps.sincronizar'.tr),
                    )
                  else
                    TextButton(onPressed: () => _showDetail(context), child: Text('tablero.ver'.tr)),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDetail(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => const _PendingSyncDialog(),
    );
  }
}

class _PendingSyncDialog extends StatelessWidget {
  const _PendingSyncDialog();

  @override
  Widget build(BuildContext context) {
    final outbox = OfflineOutbox.instance;
    return AnimatedBuilder(
      animation: outbox,
      builder: (context, _) {
        final pending = outbox.pendingGroups;
        final failed = outbox.failedGroups;
        return AlertDialog(
          title: Text('ps.titulo'.tr),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (pending.isEmpty && failed.isEmpty)
                  Text('ps.todoEnviado'.tr),
                if (pending.isNotEmpty) ...[
                  Text('ps.seEnviaran'.tr,
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s8),
                  for (final g in pending)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Symbols.schedule_rounded, color: AppColors.warning),
                      title: Text(g.label),
                      subtitle: Text((g.operations == 1 ? 'ps.registro1' : 'ps.registrosN').trParams({'n': '${g.operations}'})),
                    ),
                ],
                if (failed.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text('ps.rechazadasTitulo'.tr,
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s4),
                  for (final f in failed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Symbols.error_rounded, color: AppColors.error),
                      title: Text(f.label),
                      subtitle: Text(f.message),
                      trailing: TextButton(
                        onPressed: () => OfflineOutbox.instance.discardGroup(f.groupId),
                        child: Text('ps.descartar'.tr),
                      ),
                    ),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text('comun.cerrar'.tr)),
            if (pending.isNotEmpty)
              AppButton.primary(onPressed: outbox.syncing ? null : () => outbox.sync(), child: Text(outbox.syncing ? 'ps.sincronizando'.tr : 'ps.sincronizarAhora'.tr)),
          ],
        );
      },
    );
  }
}
