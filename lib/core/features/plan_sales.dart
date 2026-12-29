import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

/// Cambia el valor en las pruebas (que no corren en web).
@visibleForTesting
bool? debugPlanSales;

/// Los planes solo se venden en la web: App Store y Google Play no admiten
/// cobrar funciones de la app por consignación. En las apps instaladas no se
/// muestran precios ni la compra.
bool get planSalesEnabled => debugPlanSales ?? kIsWeb;
