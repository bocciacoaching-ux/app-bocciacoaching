import 'package:boccia_coaching_app/core/i18n/app_translations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Los tres idiomas tienen exactamente las mismas claves', () {
    final keys = AppTranslations().keys;
    final es = keys['es']!.keys.toSet();
    final en = keys['en']!.keys.toSet();
    final pt = keys['pt']!.keys.toSet();
    expect(en.difference(es), isEmpty, reason: 'claves en inglés que no están en español');
    expect(es.difference(en), isEmpty, reason: 'claves sin traducir al inglés');
    expect(pt.difference(es), isEmpty, reason: 'claves en portugués que no están en español');
    expect(es.difference(pt), isEmpty, reason: 'claves sin traducir al portugués');
  });

  test('Ningún texto queda vacío', () {
    for (final lang in AppTranslations().keys.entries) {
      for (final e in lang.value.entries) {
        expect(e.value.trim(), isNotEmpty, reason: '${lang.key}:${e.key} está vacío');
      }
    }
  });

  test('Los textos con parámetros los tienen en los tres idiomas', () {
    final keys = AppTranslations().keys;
    final withParams = {
      for (final e in keys['es']!.entries)
        // Un «@» suelto (p. ej. «Escribe @ para mencionar») no es un parámetro.
        if (RegExp(r'@\w+').hasMatch(e.value)) e.key,
    };
    for (final key in withParams) {
      final param = RegExp(r'@\w+').firstMatch(keys['es']![key]!)!.group(0)!;
      expect(keys['en']![key], contains(param), reason: '$key sin $param en inglés');
      expect(keys['pt']![key], contains(param), reason: '$key sin $param en portugués');
    }
  });
}
