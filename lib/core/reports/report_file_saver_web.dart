import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// `true` cuando el archivo se descarga directamente (solo en web).
const bool reportDownloadsDirectly = true;

/// Descarga [bytes] en el navegador con el nombre [fileName].
Future<String?> saveReportFile(
  Uint8List bytes,
  String fileName, {
  String mimeType = 'application/pdf',
}) async {
  final blob = web.Blob(
    <JSAny>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: mimeType),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.appendChild(anchor);
  anchor.click();
  anchor.remove();
  // Se libera despues de un momento para no cortar la descarga.
  Future<void>.delayed(const Duration(seconds: 5),
      () => web.URL.revokeObjectURL(url));
  return null;
}

Future<bool> openReportFile(String path) async => false;

Future<void> shareReportFile(
  String path, {
  String? text,
  String? subject,
  String mimeType = 'application/pdf',
}) async {}
