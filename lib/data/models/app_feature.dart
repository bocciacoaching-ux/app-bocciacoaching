/// Plan resumido (para invitar a cambiar de plan).
class FeaturePlan {
  final String subscriptionTypeId;
  final String name;
  final double monthlyPrice;
  final double? annualPrice;
  final bool isDefault;

  /// Precio en pesos colombianos; `null` si el plan solo tiene precio en dólares.
  final double? monthlyPriceCop;

  const FeaturePlan({
    required this.subscriptionTypeId,
    required this.name,
    required this.monthlyPrice,
    this.annualPrice,
    this.isDefault = false,
    this.monthlyPriceCop,
  });

  factory FeaturePlan.fromJson(Map<String, dynamic> json) => FeaturePlan(
        subscriptionTypeId: json['subscriptionTypeId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        monthlyPrice: (json['monthlyPrice'] as num?)?.toDouble() ?? 0,
        annualPrice: (json['annualPrice'] as num?)?.toDouble(),
        isDefault: json['isDefault'] == true,
        monthlyPriceCop: (json['monthlyPriceCop'] as num?)?.toDouble(),
      );

  /// Se puede comprar (no es el plan gratuito).
  bool get isPaid => !isDefault && (monthlyPrice > 0 || (monthlyPriceCop ?? 0) > 0);

  /// "US$ 9,99 / mes" o "Gratis".
  String get priceLabel => monthlyPrice <= 0
      ? 'Gratis'
      : 'US\$ ${monthlyPrice.toStringAsFixed(2).replaceAll('.', ',')} / mes';
}

/// Funcionalidad con su estado para el usuario (`GET /v1/features/me`).
class AppFeature {
  final String key;
  final String role;
  final String group;
  final String name;
  final String description;
  final bool isCore;
  final bool enabled;

  /// Apagada para toda la app desde el back office: no se muestra (ni con candado).
  final bool hidden;
  final List<FeaturePlan> availableIn;

  const AppFeature({
    required this.key,
    required this.role,
    required this.group,
    required this.name,
    required this.description,
    required this.isCore,
    required this.enabled,
    this.hidden = false,
    this.availableIn = const [],
  });

  factory AppFeature.fromJson(Map<String, dynamic> json) => AppFeature(
        key: json['key']?.toString() ?? '',
        role: json['role']?.toString() ?? '',
        group: json['group']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        isCore: json['isCore'] == true,
        enabled: json['enabled'] != false && json['hidden'] != true,
        hidden: json['hidden'] == true,
        availableIn: (json['availableIn'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => FeaturePlan.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );

  AppFeature locked() => AppFeature(
        key: key,
        role: role,
        group: group,
        name: name,
        description: description,
        isCore: isCore,
        enabled: false,
        hidden: hidden,
        availableIn: availableIn,
      );
}
