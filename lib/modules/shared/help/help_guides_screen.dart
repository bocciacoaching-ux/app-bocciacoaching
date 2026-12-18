import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import 'help_guide_detail_screen.dart';
import 'help_guides_data.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

/// Guías de uso por flujo, separadas por rol, con buscador.
///
/// Abre por defecto las guías del rol de la sesión (entrenador o deportista); las de
/// "Para todos" (cuenta, perfil, soporte) aparecen en ambos.
class HelpGuidesScreen extends StatefulWidget {
  const HelpGuidesScreen({super.key, this.initialRole});

  /// Rol con el que abre. Si es nulo, se usa el de la sesión.
  final HelpRole? initialRole;

  @override
  State<HelpGuidesScreen> createState() => _HelpGuidesScreenState();
}

class _HelpGuidesScreenState extends State<HelpGuidesScreen> {
  late Future<HelpContent> _content = HelpGuidesRepository.instance.load();
  final _search = TextEditingController();
  HelpRole? _role;
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  HelpRole _sessionRole(BuildContext context) {
    final session = context.read<SessionProvider>().session;
    return (session?.isAthlete ?? false) ? HelpRole.deportista : HelpRole.entrenador;
  }

  @override
  Widget build(BuildContext context) {
    final role = _role ??= widget.initialRole ?? _sessionRole(context);
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.border,
        title: Text('Guías de uso',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
      ),
      body: FutureBuilder<HelpContent>(
        future: _content,
        builder: (context, snap) {
          if (snap.hasError) {
            return _Message(
              icon: Icons.cloud_off_rounded,
              text: 'No pudimos abrir las guías.',
              action: 'Reintentar',
              onAction: () => setState(() => _content = HelpGuidesRepository.instance.load()),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final q = normalizeForSearch(_query.trim());
          final all = snap.data!.forRole(role);
          final guides = q.isEmpty ? all : all.where((g) => g.searchText.contains(q)).toList();
          final common = guides.where((g) => g.role == HelpRole.todos).toList();
          final own = guides.where((g) => g.role != HelpRole.todos).toList();

          return ListView(
            padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
            children: [
              Text(
                'Cada guía es una tarea de principio a fin, con sus pasos en orden.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
              ),
              const SizedBox(height: AppSpace.s12),
              SegmentedButton<HelpRole>(
                segments: const [
                  ButtonSegment(
                      value: HelpRole.entrenador,
                      icon: Icon(Icons.sports_outlined, size: 18),
                      label: Text('Entrenador')),
                  ButtonSegment(
                      value: HelpRole.deportista,
                      icon: Icon(Icons.sports_handball_outlined, size: 18),
                      label: Text('Deportista')),
                ],
                selected: {role},
                showSelectedIcon: false,
                onSelectionChanged: (s) => setState(() => _role = s.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.primary,
                  selectedForegroundColor: AppColors.white,
                ),
              ),
              const SizedBox(height: AppSpace.s12),
              TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar: equipo, sesión, evaluación…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() {
                            _search.clear();
                            _query = '';
                          }),
                        ),
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md), borderSide: BorderSide(color: AppColors.border)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md), borderSide: BorderSide(color: AppColors.border)),
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              if (guides.isEmpty)
                const _Message(
                  icon: Icons.search_off_rounded,
                  text: 'No hay guías con esa búsqueda. Prueba con otra palabra.',
                ),
              if (own.isNotEmpty) ...[
                _Header(role == HelpRole.deportista ? 'Para el deportista' : 'Para el entrenador'),
                _GuideGrid(guides: own),
              ],
              if (common.isNotEmpty) ...[
                const _Header('Para todos'),
                _GuideGrid(guides: common),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s8),
        child: Semantics(
          header: true,
          child: Text(text,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body, color: AppColors.textPrimary)),
        ),
      );
}

/// Una columna en celular; dos en tablet y escritorio.
class _GuideGrid extends StatelessWidget {
  const _GuideGrid({required this.guides});
  final List<HelpGuide> guides;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 640 ? 2 : 1;
      const gap = 12.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final g in guides) SizedBox(width: w, child: _GuideCard(guide: g))],
      );
    });
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.guide});
  final HelpGuide guide;

  @override
  Widget build(BuildContext context) {
    final color = switch (guide.role) {
      HelpRole.entrenador => AppColors.primary,
      HelpRole.deportista => AppColors.chart2,
      HelpRole.todos => AppColors.chart4,
    };
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HelpGuideDetailScreen(guide: guide))),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: color.withAlpha((0.12 * 255).round()), borderRadius: BorderRadius.circular(AppRadius.md)),
                child: Icon(guide.icon, color: color, size: 22),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(guide.title,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body, color: AppColors.textPrimary)),
                    const SizedBox(height: AppSpace.s2),
                    Text(guide.summary,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35)),
                    const SizedBox(height: AppSpace.s8),
                    Text('${guide.steps.length} pasos · ${guide.minutes} min',
                        style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w600, color: color)),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.only(top: AppSpace.s12),
                child: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.iconMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action, this.onAction});
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s40, horizontal: AppSpace.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: AppColors.iconMuted),
            const SizedBox(height: AppSpace.s8),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            if (action != null) ...[
              const SizedBox(height: AppSpace.s12),
              AppButton.primary(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      );
}
