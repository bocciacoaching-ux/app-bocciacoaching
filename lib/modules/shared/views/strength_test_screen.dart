import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_scaffold.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
class StrengthTestScreen extends StatefulWidget {
  final String evaluationType;
  final List<String> athletes;

  const StrengthTestScreen({
    super.key,
    required this.evaluationType,
    required this.athletes,
  });

  @override
  State<StrengthTestScreen> createState() => _StrengthTestScreenState();
}

class _StrengthTestScreenState extends State<StrengthTestScreen> {
  late int currentAthleteIndex;
  late Map<String, List<Map<String, dynamic>>> athleteResults;
  
  // Distancias disponibles para la prueba
  final List<String> distances = ['Corta', 'Media', 'Larga'];
  late Map<String, TextEditingController> distanceControllers;

  @override
  void initState() {
    super.initState();
    currentAthleteIndex = 0;
    athleteResults = {
      for (var athlete in widget.athletes) athlete: [],
    };
    distanceControllers = {
      'Corta': TextEditingController(),
      'Media': TextEditingController(),
      'Larga': TextEditingController(),
    };
  }

  @override
  void dispose() {
    for (var controller in distanceControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String get currentAthlete => widget.athletes[currentAthleteIndex];

  void _saveResult() {
    final corta = distanceControllers['Corta']?.text;
    final media = distanceControllers['Media']?.text;
    final larga = distanceControllers['Larga']?.text;

    if (corta?.isEmpty ?? true) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('Por favor completa la distancia corta', type: NoticeType.warning),
      );
      return;
    }

    athleteResults[currentAthlete]?.add({
      'corta': corta,
      'media': media,
      'larga': larga,
      'timestamp': DateTime.now(),
    });

    _clearFields();

    if (currentAthleteIndex < widget.athletes.length - 1) {
      setState(() {
        currentAthleteIndex++;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('Resultado guardado. Siguiente atleta: $currentAthlete', type: NoticeType.success),
      );
    } else {
      _showCompletionDialog();
    }
  }

  void _clearFields() {
    distanceControllers['Corta']?.clear();
    distanceControllers['Media']?.clear();
    distanceControllers['Larga']?.clear();
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('¡Prueba Completada!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Resultados guardados para ${widget.athletes.length} atleta(s)',
              style: const TextStyle(fontSize: AppType.bodyLg),
            ),
            const SizedBox(height: AppSpace.s16),
            const Text(
              'Resultados:',
              style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            ...widget.athletes.map((athlete) => Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
              child: Text(
                '• $athlete: ${athleteResults[athlete]?.length ?? 0} prueba(s)',
                style: const TextStyle(fontSize: AppType.bodySm),
              ),
            )),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              Navigator.of(context).popUntil((route) => route.isFirst);
            },
            child: const Text('Volver al inicio'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              // Mostrar estadísticas
              _showStatistics();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
            ),
            child: const Text(
              'Ver Estadísticas',
              style: TextStyle(color: AppColors.white),
            ),
          ),
        ],
      ),
    );
  }

  void _showStatistics() {
    Navigator.of(context).pushNamed('/test-statistics', arguments: {
      'evaluationType': widget.evaluationType,
      'athletes': widget.athletes,
      'results': athleteResults,
    });
  }

  String _getEvaluationTitle() {
    return widget.evaluationType == 'strength'
        ? 'Prueba de control de fuerza'
        : 'Prueba de control de dirección';
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      appBar: AppBar(
        title: Text(_getEvaluationTitle()),
        backgroundColor: AppColors.primaryFill,
        foregroundColor: AppColors.white,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s24, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Athlete info
            Container(
              padding: const EdgeInsets.all(AppSpace.s16),
              decoration: BoxDecoration(
                color: AppColors.infoBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Atleta actual',
                    style: TextStyle(
                      fontSize: AppType.label,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s8),
                  Text(
                    currentAthlete,
                    style: TextStyle(
                      fontSize: AppType.title,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  Row(
                    children: [
                      Text(
                        '${currentAthleteIndex + 1} de ${widget.athletes.length}',
                        style: TextStyle(
                          fontSize: AppType.body,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (currentAthleteIndex + 1) / widget.athletes.length,
                            minHeight: 6,
                            backgroundColor: AppColors.border,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.s32),
            // Title
            Text(
              'Modulación de fuerza en distancias cortas, medias y largas',
              style: TextStyle(
                fontSize: AppType.bodyLg,
                fontWeight: FontWeight.w600,
                color: AppColors.textStrong,
              ),
            ),
            const SizedBox(height: AppSpace.s24),
            // Form fields
            ..._buildDistanceFields(),
            const SizedBox(height: AppSpace.s32),
            // Save button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _saveResult,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryFill,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Guardar Resultado',
                  style: TextStyle(
                    fontSize: AppType.bodyLg,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  List<Widget> _buildDistanceFields() {
    return distances.map((distance) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              distance,
              style: TextStyle(
                fontSize: AppType.body,
                fontWeight: FontWeight.w600,
                color: AppColors.textStrong,
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            TextField(
              controller: distanceControllers[distance],
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                hintText: 'Ingresa el valor en metros',
                hintStyle: TextStyle(color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.borderStrong),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: AppColors.borderStrong),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(
                    color: AppColors.primary,
                    width: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}
