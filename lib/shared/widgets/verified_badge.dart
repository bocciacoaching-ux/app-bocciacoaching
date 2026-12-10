import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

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
              child: Padding(padding: const EdgeInsets.only(left: 4), child: VerifiedSeal(size: sealSize)),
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
            padding: const EdgeInsets.fromLTRB(5, 3, 10, 3),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const VerifiedSeal(size: 15),
              const SizedBox(width: 4),
              Text(label, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: kVerifiedBlue)),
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
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: AppColors.neutral7, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 14),
        Row(children: [
          const VerifiedSeal(size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name == null ? 'Perfil verificado' : '$name · verificado',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text(
                verifiedAt == null ? 'Verificado por Boccia Coaching' : 'Verificado el ${_date(verifiedAt)} por Boccia Coaching',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        const _Check('Su identidad coincide con un documento oficial y una selfie.'),
        if (role != null) _Check('Su rol está acreditado: $role${rest.isEmpty ? '' : ' (${rest.join(' · ')})'}.'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.neutral9, borderRadius: BorderRadius.circular(10)),
          child: const Text(
            'La verificación confirma quién es, no su nivel deportivo. Si algo no cuadra, repórtalo desde Ayuda.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.35),
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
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
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_rounded, size: 18, color: AppColors.success),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13, height: 1.35))),
        ]),
      );
}
