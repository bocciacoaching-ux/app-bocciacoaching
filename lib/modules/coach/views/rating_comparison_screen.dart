import 'package:flutter/material.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/live_training_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/live_training.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../widgets/live_training_widgets.dart';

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
        backgroundColor: AppColors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.neutral3),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text('Atleta vs. entrenador', style: AppTextStyles.titleLarge.copyWith(fontSize: 18)),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        color: AppColors.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          children: [
            if (name != null)
              Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const Text(
              'Compara el RPE y la calidad que el atleta reporta al cerrar cada bloque con tu calificación. '
              'Una diferencia constante indica que conviene conversar sobre cómo percibe la carga.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(spacing: 6, children: [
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
            const SizedBox(height: 14),
            if (_loading && _data == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 60),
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
                  const SizedBox(width: 12),
                  Expanded(child: b),
                ]),
              )
            : Column(children: [a, const SizedBox(height: 12), b]);
      }),
      const SizedBox(height: 8),
      Text('${d.pairs} bloques en ${d.sessions} sesiones', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 18),
      const Text('Por componente', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      for (final (i, c) in d.components.indexed) ...[
        _componentCard(c, i),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 10),
      const Text('Sesión por sesión', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
      const SizedBox(height: 8),
      for (final s in d.sessionsDetail) ...[
        _sessionCard(s),
        const SizedBox(height: 10),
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
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            SizedBox(width: 60, child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: v == null ? 0 : (v / max).clamp(0.0, 1.0),
                  minHeight: 10,
                  backgroundColor: AppColors.neutral8,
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 12),
        if (pairs == 0)
          const Text('Sin calificaciones de los dos todavía.', style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5))
        else ...[
          bar('Atleta', athlete, AppColors.accent6),
          bar('Tú', coach, AppColors.primary),
          const SizedBox(height: 6),
          Wrap(spacing: 16, runSpacing: 6, children: [
            _kv('Diferencia', gap == null ? '—' : '${gap > 0 ? '+' : ''}${gap.toStringAsFixed(1)}'),
            _kv('Acuerdo', agreement == null ? '—' : '${agreement.round()} % $agreementText'),
          ]),
          if (hint != null) ...[
            const SizedBox(height: 8),
            Text(hint, style: const TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic)),
          ],
        ],
      ]),
    );
  }

  Widget _kv(String k, String v) => Text.rich(TextSpan(children: [
        TextSpan(text: '$k: ', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        TextSpan(text: v, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
      ]));

  Widget _componentCard(ComponentComparison c, int index) {
    final color = livePartColor(c.component, index);
    final a = c.agreement;
    String f(double? v) => v == null ? '—' : v.toStringAsFixed(1);
    String g(double? v) => v == null ? '' : ' (${v > 0 ? '+' : ''}${v.toStringAsFixed(1)})';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: color, width: 4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(c.component, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))),
          Text('${c.blocks} bloques', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 18, runSpacing: 6, children: [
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.neutral8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.event_rounded, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800))),
          TextButton(
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.trainingSessionDetail, arguments: s.id),
            child: const Text('Ver sesión'),
          ),
        ]),
        for (final p in s.parts) ...[
          const SizedBox(height: 6),
          Text(p.name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: livePartColor(p.name))),
          const SizedBox(height: 4),
          RatingCompare(athleteRpe: p.athleteRpe, coachRpe: p.coachRpe, athleteScore: p.athleteScore, coachScore: p.coachScore),
          if (p.coachNote != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Tu nota: ${p.coachNote}',
                  style: const TextStyle(fontSize: 11.5, fontStyle: FontStyle.italic, color: AppColors.textSecondary)),
            ),
        ],
      ]),
    );
  }

  Widget _empty(IconData icon, String title, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
        child: Column(children: [
          Icon(icon, size: 44, color: AppColors.neutral5),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 4),
          Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ]),
      );
}
