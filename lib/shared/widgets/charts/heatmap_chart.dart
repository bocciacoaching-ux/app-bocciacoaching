import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

class HeatmapChart extends StatelessWidget {
  final List<Map<String, double>> coordinates;

  const HeatmapChart({Key? key, required this.coordinates}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppRadius.sm),
          color: AppColors.background,
        ),
        child: Stack(
          children: [
            // Simplified Heatmap: Points with varying opacity/size or a custom painter
            ...coordinates.map((coord) => Positioned(
                  left: (coord['x']! / 100) * MediaQuery.of(context).size.width * 0.4, // Approximation
                  top: (coord['y']! / 100) * MediaQuery.of(context).size.width * 0.4,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.error.withOpacity(0.3),
                      shape: BoxShape.circle,
                    ),
                  ),
                )),
            Center(
              child: Text(
                "Mapa de Calor",
                style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
