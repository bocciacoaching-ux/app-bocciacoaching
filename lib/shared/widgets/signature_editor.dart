import 'package:get/get.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/signature_service.dart';
import '../../core/theme/app_colors.dart';

import 'app_notice.dart';
import 'app_modal.dart';
import '../../core/theme/app_dimens.dart';
import 'app_button.dart';
/// Abre el editor de la firma del entrenador (dibujar, subir imagen o
/// eliminar). Devuelve la firma vigente al cerrar (o `null` si no hay).
Future<Uint8List?> showSignatureEditor(BuildContext context, {required String userId}) {
  return showAppModal<Uint8List?>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => _SignatureEditorSheet(userId: userId),
  );
}

class _SignatureEditorSheet extends StatefulWidget {
  final String userId;
  const _SignatureEditorSheet({required this.userId});

  @override
  State<_SignatureEditorSheet> createState() => _SignatureEditorSheetState();
}

class _SignatureEditorSheetState extends State<_SignatureEditorSheet> {
  final _service = SignatureService.instance;
  final _padKey = GlobalKey<_SignaturePadState>();

  Uint8List? _current;
  bool _loading = true;
  bool _saving = false;
  bool _drawing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bytes = await _service.get(widget.userId, refresh: true);
    if (!mounted) return;
    setState(() {
      _current = bytes;
      _loading = false;
      _drawing = bytes == null;
    });
  }

  Future<void> _saveDrawing() async {
    final pad = _padKey.currentState;
    if (pad == null || pad.isEmpty) {
      setState(() => _error = 'signatureEditor.dibujaTuFirmaAntes'.tr);
      return;
    }
    final bytes = await pad.toPng();
    if (bytes == null) return;
    await _save(bytes, 'image/png');
  }

  Future<void> _pickImage() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 900,
        maxHeight: 400,
        imageQuality: 90,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final name = file.name.toLowerCase();
      final mime = file.mimeType ??
          (name.endsWith('.png') ? 'image/png' : 'image/jpeg');
      await _save(bytes, mime == 'image/png' ? 'image/png' : 'image/jpeg');
    } catch (e) {
      setState(() => _error = 'signatureEditor.noPudoLeerImagen'.tr);
    }
  }

  Future<void> _save(Uint8List bytes, String mime) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await _service.save(widget.userId, bytes, mimeType: mime);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (error == null) {
        _current = bytes;
        _drawing = false;
      } else {
        _error = error;
      }
    });
    if (error == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('signatureEditor.firmaGuardada'.tr),
      );
    }
  }

  Future<void> _delete() async {
    setState(() => _saving = true);
    final ok = await _service.delete(widget.userId);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok) {
        _current = null;
        _drawing = true;
      } else {
        _error = 'signatureEditor.noPudoEliminarFirma'.tr;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom +
        MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpace.s20, 0, AppSpace.s20, AppSpace.s20 + bottom),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('perfil.firma'.tr,
                style: TextStyle(fontSize: AppType.titleSm, fontWeight: FontWeight.bold)),
            const SizedBox(height: AppSpace.s4),
            Text(
              'signatureEditor.agregaFinalInformesPdf'.tr,
              style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodySm),
            ),
            const SizedBox(height: AppSpace.s16),
            if (_loading)
              Padding(
                padding: EdgeInsets.all(AppSpace.s32),
                child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
              )
            else if (_drawing) ...[
              _SignaturePad(key: _padKey),
              const SizedBox(height: AppSpace.s8),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => _padKey.currentState?.clear(),
                    icon: const Icon(Symbols.refresh_rounded, size: 18),
                    label: Text('signatureEditor.borrar'.tr),
                  ),
                  const Spacer(),
                  if (_current != null)
                    TextButton(
                      onPressed: () => setState(() => _drawing = false),
                      child: Text('comun.cancelar'.tr),
                    ),
                ],
              ),
            ] else
              Container(
                height: 160,
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.border),
                ),
                child: Image.memory(_current!, fit: BoxFit.contain, semanticLabel: 'signatureEditor.firmaGuardada'.tr),
              ),
            if (_error != null) ...[
              const SizedBox(height: AppSpace.s8),
              Text(_error!, style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
            ],
            const SizedBox(height: AppSpace.s16),
            if (!_loading)
              Wrap(
                spacing: AppSpace.s8,
                runSpacing: AppSpace.s8,
                alignment: WrapAlignment.end,
                children: [
                  if (_current != null && !_drawing)
                    AppButton.secondary(onPressed: _saving ? null : _delete, icon: const Icon(Symbols.delete_outline_rounded, size: 18), color: AppColors.error, child: Text('privacySecurity.eliminar'.tr)),
                  AppButton.secondary(onPressed: _saving ? null : _pickImage, icon: const Icon(Symbols.upload_rounded, size: 18), child: Text('signatureEditor.subirImagen'.tr)),
                  if (!_drawing)
                    AppButton.secondary(onPressed: _saving ? null : () => setState(() => _drawing = true), icon: const Icon(Symbols.draw_rounded, size: 18), child: Text('signatureEditor.dibujarNuevo'.tr))
                  else
                    AppButton.primary(onPressed: _saving ? null : _saveDrawing, icon: _saving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Icon(Symbols.check_rounded, size: 18), child: Text('signatureEditor.guardarFirma'.tr)),
                  if (!_drawing)
                    AppButton.primary(onPressed: () => Navigator.pop(context, _current), child: Text('athleteAddDialogs.listo'.tr)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Área para dibujar la firma con el dedo, el lápiz o el mouse.
class _SignaturePad extends StatefulWidget {
  const _SignaturePad({super.key});

  @override
  State<_SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<_SignaturePad> {
  final List<List<Offset>> _strokes = [];
  Size _size = Size.zero;

  bool get isEmpty => _strokes.every((s) => s.isEmpty);

  void clear() => setState(_strokes.clear);

  /// Exporta la firma a PNG con fondo transparente, recortada al trazo.
  Future<Uint8List?> toPng() async {
    final points = _strokes.expand((s) => s).toList();
    if (points.isEmpty) return null;
    const margin = 12.0;
    const scale = 3.0;
    double minX = points.first.dx, maxX = minX, minY = points.first.dy, maxY = minY;
    for (final p in points) {
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
    }
    final w = (maxX - minX) + margin * 2;
    final h = (maxY - minY) + margin * 2;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);
    canvas.translate(margin - minX, margin - minY);
    _SignaturePainter(_strokes).paint(canvas, _size);
    final image = await recorder
        .endRecording()
        .toImage((w * scale).ceil(), (h * scale).ceil());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data?.buffer.asUint8List();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      _size = Size(c.maxWidth, 180);
      return Container(
        height: 180,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.primary40, width: 1.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Stack(
            children: [
              Positioned(
                left: 24,
                right: 24,
                bottom: 40,
                child: Container(height: 1, color: AppColors.surfaceVariant),
              ),
              if (isEmpty)
                Center(
                  child: Text('signatureEditor.firmaAqui'.tr,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.bodyLg)),
                ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (d) => setState(() => _strokes.add([d.localPosition])),
                onPanUpdate: (d) => setState(() => _strokes.last.add(d.localPosition)),
                child: CustomPaint(
                  painter: _SignaturePainter(_strokes),
                  size: Size.infinite,
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _SignaturePainter extends CustomPainter {
  final List<List<Offset>> strokes;
  _SignaturePainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textStrong
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.isEmpty) continue;
      if (s.length == 1) {
        canvas.drawCircle(s.first, 1.4, paint..style = PaintingStyle.fill);
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (var i = 1; i < s.length - 1; i++) {
        final mid = Offset((s[i].dx + s[i + 1].dx) / 2, (s[i].dy + s[i + 1].dy) / 2);
        path.quadraticBezierTo(s[i].dx, s[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(s.last.dx, s.last.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
