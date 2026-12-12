import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';
import 'help_guides_data.dart';

/// Una guía paso a paso: la ilustración resalta el elemento del paso actual y la
/// persona avanza con Anterior / Siguiente o tocando cualquier paso de la lista.
class HelpGuideDetailScreen extends StatefulWidget {
  const HelpGuideDetailScreen({super.key, required this.guide});
  final HelpGuide guide;

  @override
  State<HelpGuideDetailScreen> createState() => _HelpGuideDetailScreenState();
}

class _HelpGuideDetailScreenState extends State<HelpGuideDetailScreen> {
  int _current = 0;

  HelpGuide get g => widget.guide;
  bool get _isLast => _current == g.steps.length - 1;

  void _go(int i) => setState(() => _current = i.clamp(0, g.steps.length - 1));

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final illustration = _Illustration(guide: g, step: g.steps[_current]);
    final stepsPanel = _StepsPanel(guide: g, current: _current, onSelect: _go);

    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.neutral8,
        title: Text(g.title,
            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 17)),
      ),
      bottomNavigationBar: _NavBar(
        current: _current,
        total: g.steps.length,
        onPrev: _current == 0 ? null : () => _go(_current - 1),
        onNext: _isLast ? null : () => _go(_current + 1),
        route: g.route,
      ),
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Ilustración fija a la izquierda; pasos desplazables a la derecha.
                SizedBox(
                  width: 360,
                  child: Padding(padding: const EdgeInsets.all(20), child: illustration),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(4, 20, 20, 24),
                    children: [_Intro(guide: g), const SizedBox(height: 16), stepsPanel, _Tips(guide: g)],
                  ),
                ),
              ],
            )
          // En celular, el paso actual va justo debajo de la ilustración (se leen juntos)
          // y la lista completa queda compacta más abajo, para saltar entre pasos.
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                _Intro(guide: g),
                const SizedBox(height: 14),
                Center(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: illustration),
                ),
                const SizedBox(height: 14),
                _StepTile(step: g.steps[_current], state: 0, onTap: () {}),
                const Padding(
                  padding: EdgeInsets.only(top: 10, bottom: 8),
                  child: Text('Todos los pasos',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.textPrimary)),
                ),
                _StepsPanel(guide: g, current: _current, onSelect: _go, expandActive: false),
                _Tips(guide: g),
              ],
            ),
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.guide});
  final HelpGuide guide;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(guide.summary, style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.4)),
        const SizedBox(height: 6),
        Text('${guide.steps.length} pasos · unos ${guide.minutes} min',
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        if (guide.before != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.accent2x10,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.accent2.withAlpha(90)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      const TextSpan(text: 'Antes de empezar: ', style: TextStyle(fontWeight: FontWeight.w700)),
                      ...helpRichText(guide.before!),
                    ]),
                    style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Ilustración de la pantalla con el elemento del paso actual resaltado.
class _Illustration extends StatelessWidget {
  const _Illustration({required this.guide, required this.step});
  final HelpGuide guide;
  final HelpStep step;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Ilustración de la pantalla: ${guide.title}. Paso ${step.number}: ${step.title}.',
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.neutral7, width: 1.5),
            boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 4))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(17),
            child: AspectRatio(
              aspectRatio: guide.imageAspect,
              child: LayoutBuilder(builder: (context, c) {
                return Stack(
                  children: [
                    Positioned.fill(child: Image.asset(guide.image, fit: BoxFit.fill)),
                    // Velo suave cuando el paso señala algo, para que el resaltado destaque.
                    AnimatedOpacity(
                      opacity: step.marks.isEmpty ? 0 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: Container(color: const Color(0x1A09101D)),
                    ),
                    // La clave por posición en la lista hace que el resaltado se deslice
                    // de un elemento al siguiente al cambiar de paso.
                    for (final (i, m) in step.marks.indexed)
                      AnimatedPositioned(
                        key: ValueKey(i),
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        left: m.x * c.maxWidth - 4,
                        top: m.y * c.maxHeight - 4,
                        width: m.w * c.maxWidth + 8,
                        height: m.h * c.maxHeight + 8,
                        child: _Highlight(number: step.number),
                      ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _Highlight extends StatefulWidget {
  const _Highlight({required this.number});
  final int number;

  @override
  State<_Highlight> createState() => _HighlightState();
}

class _HighlightState extends State<_Highlight> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Respeta "reducir movimiento" del sistema: sin pulso.
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _pulse.stop();
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) => Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.accent2, width: 2.5),
                boxShadow: [
                  BoxShadow(color: AppColors.accent2.withAlpha((60 + 80 * _pulse.value).round()), blurRadius: 10),
                ],
              ),
            ),
          ),
          Positioned(
            right: -6,
            top: -9,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.accent2, borderRadius: BorderRadius.circular(10)),
              child: Text('${widget.number}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.black)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lista de pasos: el actual se expande; los demás se pueden tocar para saltar.
class _StepsPanel extends StatelessWidget {
  const _StepsPanel({required this.guide, required this.current, required this.onSelect, this.expandActive = true});
  final HelpGuide guide;
  final int current;
  final ValueChanged<int> onSelect;

  /// Si es falso, el paso actual solo se marca (su texto ya se muestra aparte).
  final bool expandActive;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < guide.steps.length; i++)
          _StepTile(
            step: guide.steps[i],
            state: i < current ? 1 : (i == current ? 0 : -1),
            expanded: expandActive,
            onTap: () => onSelect(i),
          ),
      ],
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.state, required this.onTap, this.expanded = true});
  final HelpStep step;
  final bool expanded;

  /// 1 = hecho, 0 = actual, -1 = pendiente.
  final int state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final active = state == 0;
    final done = state == 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: active,
        label: 'Paso ${step.number}${done ? ', visto' : ''}',
        child: Material(
          color: active ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: active ? AppColors.primary : AppColors.neutral8, width: active ? 1.5 : 1),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active || done ? AppColors.primary : AppColors.neutral8,
                    ),
                    child: done
                        ? const Icon(Icons.check_rounded, size: 16, color: AppColors.white)
                        : Text('${step.number}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: active ? AppColors.white : AppColors.textSecondary)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.title,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: active ? AppColors.textPrimary : AppColors.neutral3)),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          alignment: Alignment.topLeft,
                          child: active && expanded
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text.rich(
                                    TextSpan(children: helpRichText(step.text)),
                                    style: const TextStyle(fontSize: 13.5, color: AppColors.textPrimary, height: 1.45),
                                  ),
                                )
                              : const SizedBox(width: double.infinity),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips({required this.guide});
  final HelpGuide guide;

  @override
  Widget build(BuildContext context) {
    if (guide.tips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [
              Icon(Icons.lightbulb_outline_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: 6),
              Text('Consejos', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
            ]),
            for (final t in guide.tips)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text.rich(
                  TextSpan(children: [const TextSpan(text: '•  '), ...helpRichText(t)]),
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.current, required this.total, this.onPrev, this.onNext, this.route});
  final int current, total;
  final VoidCallback? onPrev, onNext;
  final String? route;

  @override
  Widget build(BuildContext context) {
    final last = onNext == null;
    return Material(
      color: AppColors.surface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppContentWidth.medium),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: onPrev,
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: const Text('Anterior'),
                  ),
                  Expanded(
                    child: Text('Paso ${current + 1} de $total',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ),
                  if (!last)
                    FilledButton.icon(
                      onPressed: onNext,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text('Siguiente'),
                    )
                  else if (route != null)
                    FilledButton.icon(
                      onPressed: () => Get.toNamed(route!),
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Ir a la pantalla'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Terminé'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
