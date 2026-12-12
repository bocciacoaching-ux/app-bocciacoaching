import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_scaffold.dart';
import 'help_guide_detail_screen.dart';
import 'help_guides_data.dart';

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
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.neutral8,
        title: const Text('Guías de uso',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 17)),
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
            padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.of(context).padding.bottom),
            children: [
              const Text(
                'Cada guía es una tarea de principio a fin, con sus pasos en orden.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 14),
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
              const SizedBox(height: 12),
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
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.neutral7)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.neutral7)),
                ),
              ),
              const SizedBox(height: 8),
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
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Semantics(
          header: true,
          child: Text(text,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary)),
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
      HelpRole.deportista => AppColors.accent5,
      HelpRole.todos => AppColors.accent4,
    };
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => HelpGuideDetailScreen(guide: guide))),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.neutral8),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                    color: color.withAlpha((0.12 * 255).round()), borderRadius: BorderRadius.circular(10)),
                child: Icon(guide.icon, color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(guide.title,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
                    const SizedBox(height: 3),
                    Text(guide.summary,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35)),
                    const SizedBox(height: 8),
                    Text('${guide.steps.length} pasos · ${guide.minutes} min',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: color)),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppColors.neutral5),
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
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 36, color: AppColors.neutral5),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
            if (action != null) ...[
              const SizedBox(height: 12),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      );
}
