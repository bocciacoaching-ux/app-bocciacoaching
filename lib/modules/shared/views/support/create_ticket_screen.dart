import 'package:flutter/material.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import 'support_ticket_ui.dart';

import '../../../../shared/widgets/app_notice.dart';
import '../../../../core/theme/app_dimens.dart';
/// Formulario para reportar una falla o pedir ayuda, con imágenes adjuntas.
/// Devuelve el [SupportTicketDetail] creado al cerrar la pantalla.
class CreateTicketScreen extends StatefulWidget {
  /// Categoría preseleccionada (por defecto, falla técnica).
  final String initialCategory;

  /// Se muestra encima de otra pantalla (hoja o ventana): botón de cerrar.
  final bool modal;

  const CreateTicketScreen({super.key, this.initialCategory = 'ErrorTecnico', this.modal = false});

  @override
  State<CreateTicketScreen> createState() => _CreateTicketScreenState();
}

class _CreateTicketScreenState extends State<CreateTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subjectCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  late String _category = widget.initialCategory;
  String _priority = 'Media';
  final List<PendingTicketImage> _images = [];
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  Future<void> _addImages() async {
    final picked = await TicketImagePicker.pick(
      context,
      remaining: SupportTicketService.maxImagesPerSend - _images.length,
    );
    if (picked.isEmpty || !mounted) return;
    setState(() => _images.addAll(picked));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _sending = true);
    final result = await SupportTicketService.instance.create(
      subject: _subjectCtrl.text.trim(),
      description: _descriptionCtrl.text.trim(),
      category: _category,
      priority: _priority,
      images: _images,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (!result.ok) {
      setState(() => _error = result.error);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      AppNotice.snackBar(result.message ?? 'Ticket ${result.data!.ticketNumber} creado', type: NoticeType.success),
    );
    Navigator.of(context).pop(result.data);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      maxContentWidth: AppContentWidth.compact,
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          tooltip: widget.modal ? 'Cerrar' : 'Volver',
          icon: Icon(widget.modal ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded, size: widget.modal ? 22 : 18),
          color: AppColors.textSecondary,
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Reportar una falla',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: AppType.bodyLg,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s24 + MediaQuery.of(context).padding.bottom),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.s12),
              decoration: BoxDecoration(
                color: AppColors.primary10,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.support_agent_rounded, color: AppColors.primary),
                  SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text(
                      'Cuéntanos qué pasó y, si puedes, adjunta capturas de pantalla. '
                      'Te avisaremos por correo y podrás seguir el caso desde "Mis tickets".',
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.s20),
            _label('Tipo de solicitud'),
            const SizedBox(height: AppSpace.s8),
            Wrap(
              spacing: AppSpace.s8,
              runSpacing: AppSpace.s8,
              children: TicketLabels.categories.entries.map((e) {
                final selected = e.key == _category;
                return ChoiceChip(
                  avatar: Icon(TicketLabels.categoryIcons[e.key],
                      size: 18,
                      color: selected ? AppColors.white : AppColors.primary),
                  label: Text(e.value),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: AppColors.primaryFill,
                  backgroundColor: AppColors.surface,
                  labelStyle: TextStyle(
                    color: selected ? AppColors.white : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: AppType.bodySm,
                  ),
                  side: BorderSide(
                      color: selected ? AppColors.primary : AppColors.border),
                  onSelected: _sending ? null : (_) => setState(() => _category = e.key),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpace.s20),
            _label('Asunto'),
            const SizedBox(height: AppSpace.s8),
            TextFormField(
              controller: _subjectCtrl,
              enabled: !_sending,
              maxLength: 200,
              textInputAction: TextInputAction.next,
              decoration: _decoration('Ej.: La prueba de fuerza no guarda los lanzamientos'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Escribe un asunto';
                if (t.length < 5) return 'El asunto debe tener al menos 5 caracteres';
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s8),
            _label('Descripción'),
            const SizedBox(height: AppSpace.s8),
            TextFormField(
              controller: _descriptionCtrl,
              enabled: !_sending,
              minLines: 5,
              maxLines: 10,
              maxLength: 4000,
              decoration: _decoration(
                  '¿Qué estabas haciendo?, ¿qué esperabas que pasara y qué pasó? '
                  'Incluye el atleta, la prueba o la pantalla si aplica.'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'Describe la falla o tu solicitud';
                if (t.length < 10) return 'La descripción debe tener al menos 10 caracteres';
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s8),
            _label('Prioridad'),
            const SizedBox(height: AppSpace.s8),
            SegmentedButton<String>(
              segments: TicketLabels.priorities.entries
                  .map((e) => ButtonSegment(value: e.key, label: Text(e.value)))
                  .toList(),
              selected: {_priority},
              showSelectedIcon: false,
              onSelectionChanged:
                  _sending ? null : (s) => setState(() => _priority = s.first),
            ),
            const SizedBox(height: AppSpace.s20),
            Row(
              children: [
                Expanded(child: _label('Imágenes (opcional)')),
                Text(
                  '${_images.length}/${SupportTicketService.maxImagesPerSend}',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
            OutlinedButton.icon(
              onPressed: _sending ||
                      _images.length >= SupportTicketService.maxImagesPerSend
                  ? null
                  : _addImages,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Adjuntar capturas o fotos'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            PendingImagesStrip(
              images: _images,
              size: 84,
              onRemove: (i) => setState(() => _images.removeAt(i)),
            ),
            const SizedBox(height: AppSpace.s4),
            Text(
              'PNG, JPG o WebP · máx. 3 MB por imagen',
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpace.s16),
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: AppColors.error, size: 20),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(_error!,
                          style: TextStyle(color: AppColors.error, fontSize: AppType.bodySm)),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpace.s24),
            FilledButton.icon(
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.white),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(_sending ? 'Enviando…' : 'Enviar ticket'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryFill,
                padding: const EdgeInsets.symmetric(vertical: AppSpace.s16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: AppType.body,
          color: AppColors.textPrimary,
        ),
      );

  InputDecoration _decoration(String hint) => InputDecoration(
        hintText: hint,
        hintMaxLines: 3,
        hintStyle: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.all(AppSpace.s12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
      );
}
