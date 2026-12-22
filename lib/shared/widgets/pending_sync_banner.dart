import 'package:flutter/material.dart';

import '../../core/offline/offline_outbox.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';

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
            ? (failed.length == 1
                ? 'El servidor rechazó 1 evaluación guardada en el teléfono.'
                : 'El servidor rechazó ${failed.length} evaluaciones guardadas en el teléfono.')
            : (pending.length == 1
                ? '1 evaluación guardada en el teléfono, pendiente de enviarse.'
                : '${pending.length} evaluaciones guardadas en el teléfono, pendientes de enviarse.');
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
                    Icon(hasFailed ? Icons.error_outline_rounded : Icons.cloud_upload_outlined, size: 20, color: color),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Text(text,
                        style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.3)),
                  ),
                  if (pending.isNotEmpty)
                    TextButton(
                      onPressed: outbox.syncing ? null : () => outbox.sync(),
                      child: const Text('Sincronizar'),
                    )
                  else
                    TextButton(onPressed: () => _showDetail(context), child: const Text('Ver')),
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
          title: const Text('Guardado en el teléfono'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (pending.isEmpty && failed.isEmpty)
                  const Text('Todo se envió. No queda nada pendiente.'),
                if (pending.isNotEmpty) ...[
                  Text('Se enviarán solos al volver la conexión, o con «Sincronizar ahora».',
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s8),
                  for (final g in pending)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.schedule_rounded, color: AppColors.warning),
                      title: Text(g.label),
                      subtitle: Text('${g.operations} ${g.operations == 1 ? 'registro' : 'registros'}'),
                    ),
                ],
                if (failed.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.s8),
                  Text('Rechazadas por el servidor (no se volverán a intentar):',
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary)),
                  const SizedBox(height: AppSpace.s4),
                  for (final f in failed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: Icon(Icons.error_outline_rounded, color: AppColors.error),
                      title: Text(f.label),
                      subtitle: Text(f.message),
                      trailing: TextButton(
                        onPressed: () => OfflineOutbox.instance.discardGroup(f.groupId),
                        child: const Text('Descartar'),
                      ),
                    ),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
            if (pending.isNotEmpty)
              FilledButton(
                onPressed: outbox.syncing ? null : () => outbox.sync(),
                child: Text(outbox.syncing ? 'Sincronizando…' : 'Sincronizar ahora'),
              ),
          ],
        );
      },
    );
  }
}
