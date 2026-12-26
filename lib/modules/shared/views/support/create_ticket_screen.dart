import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/services/support_ticket_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_scaffold.dart';
import 'support_ticket_ui.dart';

import '../../../../shared/widgets/app_notice.dart';
import '../../../../core/theme/app_dimens.dart';
import '../../../../shared/widgets/app_button.dart';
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
      AppNotice.snackBar(result.message ?? 'createTicket.ticketCreado'.trParams({'a': '${result.data!.ticketNumber}'}), type: NoticeType.success),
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
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        leading: IconButton(
          tooltip: widget.modal ? 'comun.cerrar'.tr : 'bn.volver'.tr,
          icon: Icon(widget.modal ? Symbols.close_rounded : Symbols.arrow_back_ios_new_rounded, size: widget.modal ? 22 : 18),
          color: AppColors.textSecondary,
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
        ),
        title: Text(
          'helpSupport.reportarFalla'.tr,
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
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Symbols.support_agent_rounded, color: AppColors.primary),
                  SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text(
                      'createTicket.cuentanosPasoSiPuedes'.tr,
                      style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textPrimary, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.s20),
            _label('createTicket.tipoSolicitud'.tr),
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
            _label('createTicket.asunto'.tr),
            const SizedBox(height: AppSpace.s8),
            TextFormField(
              controller: _subjectCtrl,
              enabled: !_sending,
              maxLength: 200,
              textInputAction: TextInputAction.next,
              decoration: _decoration('createTicket.ejPruebaFuerzaNo'.tr),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'createTicket.escribeAsunto'.tr;
                if (t.length < 5) return 'createTicket.asuntoDebeTenerMenos'.tr;
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s8),
            _label('pf.descripcion'.tr),
            const SizedBox(height: AppSpace.s8),
            TextFormField(
              controller: _descriptionCtrl,
              enabled: !_sending,
              minLines: 5,
              maxLines: 10,
              maxLength: 4000,
              decoration: _decoration(
                  'createTicket.estabasHaciendoEsperabasPasara'.tr),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'createTicket.describeFallaTuSolicitud'.tr;
                if (t.length < 10) return 'createTicket.descripcionDebeTenerMenos'.tr;
                return null;
              },
            ),
            const SizedBox(height: AppSpace.s8),
            _label('createTicket.prioridad'.tr),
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
                Expanded(child: _label('createTicket.imagenesOpcional'.tr)),
                Text(
                  '${_images.length}/${SupportTicketService.maxImagesPerSend}',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s8),
            AppButton.secondary(onPressed: _sending ||
                      _images.length >= SupportTicketService.maxImagesPerSend
                  ? null
                  : _addImages, icon: const Icon(Symbols.add_photo_alternate_rounded), child: Text('createTicket.adjuntarCapturasFotos'.tr)),
            PendingImagesStrip(
              images: _images,
              size: 84,
              onRemove: (i) => setState(() => _images.removeAt(i)),
            ),
            const SizedBox(height: AppSpace.s4),
            Text(
              'createTicket.pngJpgWebpMax'.tr,
              style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpace.s16),
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Icon(Symbols.error_rounded, color: AppColors.error, size: 20),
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
            AppButton.primary(onPressed: _sending ? null : _submit, icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.white),
                    )
                  : const Icon(Symbols.send_rounded), child: Text(_sending ? 'createTicket.enviando'.tr : 'createTicket.enviarTicket'.tr)),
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
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: AppColors.primary, width: 1.5),
        ),
      );
}
