import 'package:flutter/material.dart';

import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/live_training_widgets.dart';
import 'training_session_detail_screen.dart' show openSessionDetail;
import '../../../core/theme/app_dimens.dart';

/// Atleta vs. entrenador: cómo percibe el atleta cada componente (RPE y
/// calidad de ejecución) frente a la calificación del entrenador.
class RatingComparisonScreen extends StatefulWidget {
  final String athleteId;
  final String? athleteName;

  const RatingComparisonScreen({super.key, required this.athleteId, this.athleteName});

  @override
  State<RatingComparisonScreen> createState() => _RatingComparisonScreenState();
}

class _RatingComparisonScreenState extends State<RatingComparisonScreen> {
  static const _ranges = [30, 90, 180, 365];
  int _days = 90;
  RatingComparison? _data;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final to = DateTime.now();
    final r = await LiveTrainingService.instance.comparison(widget.athleteId, from: to.subtract(Duration(days: _days)), to: to);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _data = r.data;
      } else {
        _error = r.error;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = _data?.athleteName.isNotEmpty == true ? _data!.athleteName : widget.athleteName;
    return AppScaffold(
      maxContentWidth: AppContentWidth.medium,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        leading: IconButton(tooltip: 'Volver',
          icon: Icon(Icons.arrow_back, color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('Atleta vs. entrenador', style: AppTextStyles.titleLarge.copyWith(fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
          children: [
            if (name != null)
              Text(name, style: const TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.w900)),
            Text(
              'Compara el RPE y la calidad que el atleta reporta al cerrar cada bloque con tu calificación. '
              'Una diferencia constante indica que conviene conversar sobre cómo percibe la carga.',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpace.s12),
            Wrap(spacing: AppSpace.s6, children: [
              for (final d in _ranges)
                ChoiceChip(
                  label: Text(d == 365 ? '1 año' : '$d días'),
                  selected: _days == d,
                  showCheckmark: false,
                  selectedColor: AppColors.primary10,
                  onSelected: _loading
                      ? null
                      : (_) {
                          setState(() => _days = d);
                          _load();
                        },
                ),
            ]),
            const SizedBox(height: AppSpace.s12),
            if (_loading && _data == null)
              Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s64),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_error != null && _data == null)
              _empty(Icons.cloud_off_rounded, 'No pudimos cargar', _error!)
            else if (_data != null)
              ..._content(_data!),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(RatingComparison d) {
    if (d.pairs == 0) {
      return [
        _empty(Icons.compare_arrows_rounded, 'Aún no hay datos para comparar',
            'Califica los bloques desde "Entrenamientos en vivo" o desde el detalle de la sesión. '
                'Cuando el atleta también reporte su RPE, aparecerá aquí la comparación.'),
      ];
    }
    final o = d.overall;
    return [
      LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 640;
        final a = _overallCard('Esfuerzo (RPE 0-10)', Icons.fitness_center_rounded, o.athleteRpe, o.coachRpe, o.rpeGap,
            o.rpeAgreement, o.rpePairs, 10, 'difieren a lo sumo 1 punto', _rpeHint(o.rpeGap));
        final b = _overallCard('Calidad de ejecución (1-5)', Icons.star_rounded, o.athleteScore, o.coachScore, o.scoreGap,
            o.scoreAgreement, o.scorePairs, 5, 'coinciden', _scoreHint(o.scoreGap));
        return wide
            ? IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: a),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(child: b),
                ]),
              )
            : Column(children: [a, const SizedBox(height: AppSpace.s12), b]);
      }),
      const SizedBox(height: AppSpace.s8),
      Text('${d.pairs} bloques en ${d.sessions} sesiones', style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
      const SizedBox(height: AppSpace.s16),
      const Text('Por componente', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w900)),
      const SizedBox(height: AppSpace.s8),
      for (final (i, c) in d.components.indexed) ...[
        _componentCard(c, i),
        const SizedBox(height: AppSpace.s8),
      ],
      const SizedBox(height: AppSpace.s8),
      const Text('Sesión por sesión', style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w900)),
      const SizedBox(height: AppSpace.s8),
      for (final s in d.sessionsDetail) ...[
        _sessionCard(s),
        const SizedBox(height: AppSpace.s8),
      ],
    ];
  }

  String? _rpeHint(double? gap) {
    if (gap == null) return null;
    if (gap >= 1.5) return 'El atleta siente los bloques más duros de lo que tú observas.';
    if (gap <= -1.5) return 'El atleta reporta menos esfuerzo del que tú observas.';
    return 'Perciben el esfuerzo de forma parecida.';
  }

  String? _scoreHint(double? gap) {
    if (gap == null) return null;
    if (gap >= 1) return 'El atleta se califica mejor de lo que tú lo ves.';
    if (gap <= -1) return 'El atleta es más exigente consigo mismo que tú.';
    return 'Coinciden en cómo salieron los bloques.';
  }

  Widget _overallCard(String title, IconData icon, double? athlete, double? coach, double? gap, double? agreement,
      int pairs, int max, String agreementText, String? hint) {
    String f(double? v) => v == null ? '—' : v.toStringAsFixed(1);
    Widget bar(String label, double? v, Color color) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.s6),
          child: Row(children: [
            SizedBox(width: 60, child: Text(label, style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: LinearProgressIndicator(
                  value: v == null ? 0 : (v / max).clamp(0.0, 1.0),
                  minHeight: 10,
                  backgroundColor: AppColors.surfaceVariant,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ),
            SizedBox(
                width: 40,
                child: Text(f(v), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: AppSpace.s12),
        if (pairs == 0)
          Text('Sin calificaciones de los dos todavía.', style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label))
        else ...[
          bar('Atleta', athlete, AppColors.chart3),
          bar('Tú', coach, AppColors.primary),
          const SizedBox(height: AppSpace.s6),
          Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s6, children: [
            _kv('Diferencia', gap == null ? '—' : '${gap > 0 ? '+' : ''}${gap.toStringAsFixed(1)}'),
            _kv('Acuerdo', agreement == null ? '—' : '${agreement.round()} % $agreementText'),
          ]),
          if (hint != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(hint, style: const TextStyle(fontSize: AppType.label, fontStyle: FontStyle.italic)),
          ],
        ],
      ]),
    );
  }

  Widget _kv(String k, String v) => Text.rich(TextSpan(children: [
        TextSpan(text: '$k: ', style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
        TextSpan(text: v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.label)),
      ]));

  Widget _componentCard(ComponentComparison c, int index) {
    final color = livePartColor(c.component, index);
    final a = c.agreement;
    String f(double? v) => v == null ? '—' : v.toStringAsFixed(1);
    String g(double? v) => v == null ? '' : ' (${v > 0 ? '+' : ''}${v.toStringAsFixed(1)})';
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(c.component, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body))),
          Text('${c.blocks} bloques', style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: AppSpace.s8),
        Wrap(spacing: AppSpace.s16, runSpacing: AppSpace.s6, children: [
          _kv('RPE atleta', f(a.athleteRpe)),
          _kv('RPE tú', '${f(a.coachRpe)}${g(a.rpeGap)}'),
          _kv('Calidad atleta', f(a.athleteScore)),
          _kv('Calidad tú', '${f(a.coachScore)}${g(a.scoreGap)}'),
          if (a.rpeAgreement != null) _kv('Acuerdo RPE', '${a.rpeAgreement!.round()} %'),
        ]),
      ]),
    );
  }

  Widget _sessionCard(SessionComparison s) {
    final date = s.date;
    final label = date == null
        ? 'Sesión'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.event_rounded, size: 16, color: AppColors.primary),
          const SizedBox(width: AppSpace.s6),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))),
          TextButton(
            onPressed: () => openSessionDetail(context, s.id),
            child: const Text('Ver sesión'),
          ),
        ]),
        for (final p in s.parts) ...[
          const SizedBox(height: AppSpace.s6),
          Text(p.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.label, color: livePartColor(p.name))),
          const SizedBox(height: AppSpace.s4),
          RatingCompare(athleteRpe: p.athleteRpe, coachRpe: p.coachRpe, athleteScore: p.athleteScore, coachScore: p.coachScore),
          if (p.coachNote != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s4),
              child: Text('Tu nota: ${p.coachNote}',
                  style: TextStyle(fontSize: AppType.caption, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
            ),
        ],
      ]),
    );
  }

  Widget _empty(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s40, horizontal: AppSpace.s16),
        child: Column(children: [
          Icon(icon, size: 44, color: AppColors.iconMuted),
          const SizedBox(height: AppSpace.s8),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
          const SizedBox(height: AppSpace.s4),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm)),
        ]),
      );
}
