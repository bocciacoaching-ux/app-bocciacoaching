import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/i18n_dates.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimens.dart';
import '../../data/models/local_currency.dart';

/// Aclara que se cobra en dólares y de cuándo es la tasa de la referencia.
/// El enlace es obligatorio: lo exige quien publica las tasas.
class ExchangeRateNote extends StatelessWidget {
  final LocalCurrency local;
  final TextAlign textAlign;

  const ExchangeRateNote({super.key, required this.local, this.textAlign = TextAlign.start});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.4);
    final at = local.updatedAt;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: textAlign == TextAlign.center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(
          (at == null ? 'cambio.nota' : 'cambio.notaFecha')
              .trParams({'a': local.code, 'b': at == null ? '' : fechaCorta(at.toLocal())}),
          textAlign: textAlign,
          style: style,
        ),
        InkWell(
          onTap: () => launchUrl(Uri.parse('https://www.exchangerate-api.com'), mode: LaunchMode.externalApplication),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
            child: Text('Rates By Exchange Rate API', style: style.copyWith(decoration: TextDecoration.underline)),
          ),
        ),
      ],
    );
  }
}
