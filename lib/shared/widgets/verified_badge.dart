import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'app_modal.dart';
import '../../core/theme/app_dimens.dart';

/// Azul de la insignia de verificado (distinto del color primario de la app).
const Color kVerifiedBlue = Color(0xFF1D6FC2);
const Color kVerifiedBg = Color(0xFFE6F1FC);

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Sello de perfil verificado (junto al nombre o sobre la foto).
class VerifiedSeal extends StatelessWidget {
  final double size;
  const VerifiedSeal({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Perfil verificado',
        child: Icon(Icons.verified, size: size, color: kVerifiedBlue),
      );
}

/// Nombre con el sello al lado (respeta maxLines y el recorte del texto).
class VerifiedName extends StatelessWidget {
  final String name;
  final bool verified;
  final TextStyle? style;
  final int? maxLines;
  final TextAlign? textAlign;
  final double sealSize;

  const VerifiedName(
    this.name, {
    super.key,
    required this.verified,
    this.style,
    this.maxLines,
    this.textAlign,
    this.sealSize = 15,
  });

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(text: name, children: [
          if (verified)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(padding: const EdgeInsets.only(left: AppSpace.s4), child: VerifiedSeal(size: sealSize)),
            ),
        ]),
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        textAlign: textAlign,
      );
}

/// Píldora "Perfil verificado"; al tocarla explica qué se comprobó.
class VerifiedBadge extends StatelessWidget {
  final String label;
  final String? name;
  final String? summary;
  final DateTime? verifiedAt;

  const VerifiedBadge({super.key, this.label = 'Perfil verificado', this.name, this.summary, this.verifiedAt});

  @override
  Widget build(BuildContext context) => Material(
        color: kVerifiedBg,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => showVerifiedInfo(context, name: name, summary: summary, verifiedAt: verifiedAt),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s2, AppSpace.s8, AppSpace.s2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const VerifiedSeal(size: 15),
              const SizedBox(width: AppSpace.s4),
              Text(label, style: const TextStyle(fontSize: AppType.caption, fontWeight: FontWeight.w800, color: kVerifiedBlue)),
            ]),
          ),
        ),
      );
}

/// Hoja que explica qué significa la insignia y qué se comprobó.
Future<void> showVerifiedInfo(BuildContext context, {String? name, String? summary, DateTime? verifiedAt}) {
  final parts = (summary ?? '').split(' · ').where((p) => p.trim().isNotEmpty).toList();
  final role = parts.isEmpty ? null : parts.first;
  final rest = parts.length > 1 ? parts.sublist(1) : const <String>[];
  return showAppModal<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s8, AppSpace.s16, AppSpace.s16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: AppSpace.s12),
        Row(children: [
          const VerifiedSeal(size: 34),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name == null ? 'Perfil verificado' : '$name · verificado',
                  style: const TextStyle(fontSize: AppType.bodyLg, fontWeight: FontWeight.w800)),
              Text(
                verifiedAt == null ? 'Verificado por Boccia Coaching' : 'Verificado el ${_date(verifiedAt)} por Boccia Coaching',
                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.s12),
        const _Check('Su identidad coincide con un documento oficial y una selfie.'),
        if (role != null) _Check('Su rol está acreditado: $role${rest.isEmpty ? '' : ' (${rest.join(' · ')})'}.'),
        const SizedBox(height: AppSpace.s8),
        Container(
          padding: const EdgeInsets.all(AppSpace.s8),
          decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
          child: Text(
            'La verificación confirma quién es, no su nivel deportivo. Si algo no cuadra, repórtalo desde Ayuda.',
            style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, height: 1.35),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
            child: const Text('Entendido'),
          ),
        ),
      ]),
    ),
  );
}

class _Check extends StatelessWidget {
  final String text;
  const _Check(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.check_rounded, size: 18, color: AppColors.success),
          const SizedBox(width: AppSpace.s8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: AppType.bodySm, height: 1.35))),
        ]),
      );
}
