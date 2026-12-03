// Guarda o descarga un informe generado (PDF) segun la plataforma.
//
// - Web: descarga el archivo en el navegador.
// - Movil / escritorio: lo guarda en la carpeta de documentos de la app y
//   devuelve la ruta para abrirlo o compartirlo.
export 'report_file_saver_io.dart'
    if (dart.library.js_interop) 'report_file_saver_web.dart';
