import 'package:flutter/material.dart';

import '../../../core/services/feed_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/feed.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/verified_badge.dart';
import '../widgets/feed_widgets.dart';

/// Personas bloqueadas en la comunidad, con la opción de desbloquear.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final _svc = FeedService.instance;
  List<FeedBlocked>? _list;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _svc.blocked();
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : r.error;
      _list = r.data ?? _list ?? [];
    });
  }

  Future<void> _unblock(FeedBlocked b) async {
    final id = b.person.userId;
    setState(() => _busy.add(id));
    final r = await _svc.block(id, false);
    if (!mounted) return;
    setState(() {
      _busy.remove(id);
      if (r.ok) _list?.removeWhere((x) => x.person.userId == id);
    });
    feedSnack(context, r.ok ? '${b.person.name} ya no está en tu lista de bloqueados.' : r.error!, error: !r.ok);
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 0,
        title: const Text('Usuarios bloqueados', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        centerTitle: true,
      ),
      body: list == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  const Text(
                    'En la comunidad no ves las publicaciones ni los comentarios de estas personas, y ellas no ven los '
                    'tuyos. Tampoco pueden seguirte ni mencionarte. No se les avisa del bloqueo.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 8),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error)),
                    )
                  else if (list.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Text('No has bloqueado a nadie.',
                          textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                    ),
                  for (final b in list) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(children: [
                        FeedAvatar(b.person, radius: 19),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            VerifiedName(b.person.name,
                                verified: b.person.verified,
                                maxLines: 1,
                                sealSize: 13,
                                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(
                              [
                                b.person.subtitle,
                                if (b.blockedAt != null) 'bloqueado ${feedTimeAgo(b.blockedAt!)}',
                              ].join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        _busy.contains(b.person.userId)
                            ? const Padding(
                                padding: EdgeInsets.all(8),
                                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                              )
                            : OutlinedButton(
                                onPressed: () => _unblock(b),
                                style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                                child: const Text('Desbloquear'),
                              ),
                      ]),
                    ),
                    const Divider(height: 1),
                  ],
                ],
              ),
            ),
    );
  }
}
