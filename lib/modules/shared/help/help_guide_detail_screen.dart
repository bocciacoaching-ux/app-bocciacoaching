import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';
import 'help_guides_data.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';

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
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        shadowColor: AppColors.border,
        title: Text(g.title,
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.bodyLg)),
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
                  child: Padding(padding: const EdgeInsets.all(AppSpace.s20), child: illustration),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s20, AppSpace.s20, AppSpace.s24),
                    children: [_Intro(guide: g), const SizedBox(height: AppSpace.s16), stepsPanel, _Tips(guide: g)],
                  ),
                ),
              ],
            )
          // En celular, el paso actual va justo debajo de la ilustración (se leen juntos)
          // y la lista completa queda compacta más abajo, para saltar entre pasos.
          : ListView(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24),
              children: [
                _Intro(guide: g),
                const SizedBox(height: AppSpace.s12),
                Center(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 260), child: illustration),
                ),
                const SizedBox(height: AppSpace.s12),
                _StepTile(step: g.steps[_current], state: 0, onTap: () {}),
                Padding(
                  padding: EdgeInsets.only(top: AppSpace.s8, bottom: AppSpace.s8),
                  child: Text('helpGuideDetail.todosPasos'.tr,
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: AppType.body, color: AppColors.textPrimary)),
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
        Text(guide.summary, style: TextStyle(fontSize: AppType.body, color: AppColors.textPrimary, height: 1.4)),
        const SizedBox(height: AppSpace.s6),
        Text('helpGuideDetail.pasosUnosMin'.trParams({'a': '${guide.steps.length}', 'b': '${guide.minutes}'}),
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
        if (guide.before != null) ...[
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.chart5Bg,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.chart5.withAlpha(90)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.info_rounded, size: 18, color: AppColors.warning),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: 'helpGuideDetail.antesEmpezar'.tr, style: TextStyle(fontWeight: FontWeight.w700)),
                      ...helpRichText(guide.before!),
                    ]),
                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.4),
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
      label: 'helpGuideDetail.ilustracionPantallaPaso'.trParams({'a': '${guide.title}', 'b': '${step.number}', 'c': '${step.title}'}),
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border, width: 1.5),
            boxShadow: AppShadow.md,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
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
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.chart5, width: 2.5),
                boxShadow: [
                  BoxShadow(color: AppColors.chart5.withAlpha((60 + 80 * _pulse.value).round()), blurRadius: 10),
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
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.chart5, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Text('${widget.number}',
                  style: TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: AppColors.textStrong)),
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
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Semantics(
        button: true,
        selected: active,
        label: (done ? 'hg.pasoVisto' : 'hg.paso').trParams({'a': '${step.number}'}),
        child: Material(
          color: active ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: active ? AppColors.primary : AppColors.border, width: active ? 1.5 : 1),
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
                      color: active || done ? AppColors.primaryFill : AppColors.surfaceVariant,
                    ),
                    child: done
                        ? const Icon(Symbols.check_rounded, size: 16, color: AppColors.white)
                        : Text('${step.number}',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: AppType.bodySm,
                                color: active ? AppColors.white : AppColors.textSecondary)),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(step.title,
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: AppType.body,
                                color: active ? AppColors.textPrimary : AppColors.textSecondary)),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 200),
                          alignment: Alignment.topLeft,
                          child: active && expanded
                              ? Padding(
                                  padding: const EdgeInsets.only(top: AppSpace.s4),
                                  child: Text.rich(
                                    TextSpan(children: helpRichText(step.text)),
                                    style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.45),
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
      padding: const EdgeInsets.only(top: AppSpace.s12),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Symbols.lightbulb_outline_rounded, size: 18, color: AppColors.primary),
              SizedBox(width: AppSpace.s6),
              Text('helpGuideDetail.consejos'.tr, style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
            ]),
            for (final t in guide.tips)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.s8),
                child: Text.rich(
                  TextSpan(children: [const TextSpan(text: '•  '), ...helpRichText(t)]),
                  style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.4),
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
      elevation: AppElevation.lg,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s8),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppContentWidth.medium),
              child: Row(
                children: [
                  AppButton.secondary(onPressed: onPrev, icon: const Icon(Symbols.chevron_left_rounded), child: Text('ag.anterior'.tr)),
                  Expanded(
                    child: Text('helpGuideDetail.paso'.trParams({'a': '${current + 1}', 'b': '$total'}),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                  ),
                  if (!last)
                    AppButton.primary(onPressed: onNext, icon: const Icon(Symbols.chevron_right_rounded), child: Text('ag.siguiente'.tr))
                  else if (route != null)
                    AppButton.primary(onPressed: () => Get.toNamed(route!), icon: const Icon(Symbols.open_in_new_rounded, size: 18), child: Text('helpGuideDetail.irPantalla'.tr))
                  else
                    AppButton.primary(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Symbols.check_rounded, size: 18), child: Text('helpGuideDetail.termine'.tr)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
