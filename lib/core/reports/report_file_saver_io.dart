import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// `true` cuando el archivo se descarga directamente (solo en web).
const bool reportDownloadsDirectly = false;

/// Guarda [bytes] como [fileName] y devuelve la ruta del archivo.
Future<String?> saveReportFile(
  Uint8List bytes,
  String fileName, {
  String mimeType = 'application/pdf',
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final reports = Directory('${dir.path}${Platform.pathSeparator}informes');
  if (!await reports.exists()) await reports.create(recursive: true);
  final file = File('${reports.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}

Future<bool> openReportFile(String path) async {
  final result = await OpenFilex.open(path);
  return result.type == ResultType.done;
}

Future<void> shareReportFile(
  String path, {
  String? text,
  String? subject,
  String mimeType = 'application/pdf',
}) async {
  await SharePlus.instance.share(ShareParams(
    files: [XFile(path, mimeType: mimeType)],
    text: text,
    subject: subject,
  ));
}
