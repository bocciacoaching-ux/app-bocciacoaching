class Statistics {
  final double generalEffectiveness;
  final double precision;
  final int effectiveThrows;
  final int failedThrows;
  final DistanceStats shortStats;
  final DistanceStats mediumStats;
  final DistanceStats longStats;
  final List<double> scoreByBlock; // 6 blocks of 6 throws
  final List<int> scoreDistribution; // 0-5
  final List<Map<String, double>> coordinates;

  /// Lanzamientos por bloque (para no graficar bloques sin datos).
  final List<int> blockCounts;

  /// Cada lanzamiento registrado, en orden (estadísticas en vivo).
  final List<ThrowPoint> points;

  Statistics({
    required this.generalEffectiveness,
    required this.precision,
    required this.effectiveThrows,
    required this.failedThrows,
    required this.shortStats,
    required this.mediumStats,
    required this.longStats,
    required this.scoreByBlock,
    required this.scoreDistribution,
    required this.coordinates,
    this.blockCounts = const [],
    this.points = const [],
  });
}

/// Un lanzamiento para las gráficas en vivo.
class ThrowPoint {
  final int order;
  final double distance;
  final int score;

  /// Impacto en la diana (0-100).
  final double x;
  final double y;
  final String? hand;

  const ThrowPoint({
    required this.order,
    required this.distance,
    required this.score,
    required this.x,
    required this.y,
    this.hand,
  });
}

class DistanceStats {
  final String label;
  final int hits;
  final int total;
  final int totalPoints;
  
  DistanceStats({
    required this.label,
    required this.hits,
    required this.total,
    required this.totalPoints,
  });

  double get effectiveness => total == 0 ? 0 : (hits / total) * 100;
  double get precision => total == 0 ? 0 : (totalPoints / (total * 5)) * 100;

  /// Puntos obtenidos sobre el máximo posible (0-100), igual que la efectividad general.
  double get effectivenessByPoints => precision;
}
