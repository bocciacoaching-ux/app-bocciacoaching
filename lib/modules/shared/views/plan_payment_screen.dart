import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/plan_payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../data/providers/feature_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_modal.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

const _maxReceiptBytes = 5 * 1024 * 1024;

/// Lee el valor escrito: en COP los puntos son miles; en USD se acepta coma o punto decimal.
double? parseAmount(String text, String currency) {
  final t = text.trim();
  if (t.isEmpty) return null;
  if (currency == 'COP') {
    final digits = t.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? null : double.tryParse(digits);
  }
  return double.tryParse(t.replaceAll(RegExp(r'[^0-9.,]'), '').replaceAll(',', '.'));
}

/// Mejorar o renovar el plan pagando por transferencia, Nequi, PayPal...:
/// elige plan y periodo, ve los datos de la cuenta, reporta el pago con su
/// comprobante y el equipo lo valida en el back office.
class PlanPaymentScreen extends StatefulWidget {
  const PlanPaymentScreen({super.key});

  @override
  State<PlanPaymentScreen> createState() => _PlanPaymentScreenState();
}

class _PlanPaymentScreenState extends State<PlanPaymentScreen> {
  final _service = PlanPaymentService.instance;
  final _picker = ImagePicker();

  MyPlanPayments? _data;
  String? _error;
  bool _sending = false;
  bool _cancelling = false;

  String? _planId;
  String _period = 'monthly';
  String? _methodKey;
  String _currency = 'COP';
  DateTime _paidAt = DateTime.now();
  Uint8List? _receipt;
  String _receiptMime = 'image/jpeg';
  final _amount = TextEditingController();
  /// El valor lo puso la app (precio en USD), no el usuario.
  bool _amountPrefilled = false;
  final _reference = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _service.mine();
    if (!mounted) return;
    setState(() {
      _error = r.error;
      if (r.data != null) _apply(r.data!);
    });
    _refreshPlanIfApproved(r.data);
  }

  void _apply(MyPlanPayments d) {
    _data = d;
    if (d.plans.isNotEmpty && !d.plans.any((p) => p.id == _planId)) {
      // Por defecto, el plan que ya tiene (para renovar) o el más económico.
      _planId = d.plans.any((p) => p.id == d.currentPlanId) ? d.currentPlanId : d.plans.first.id;
    }
    if (d.methods.isNotEmpty && !d.methods.any((m) => m.key == _methodKey)) {
      _pickMethod(d.methods.first);
    }
  }

  /// Si acaban de aprobar un pago, la app vuelve a leer el plan para desbloquear funciones.
  void _refreshPlanIfApproved(MyPlanPayments? d) {
    final reviewed = d?.last?.reviewedAt;
    if (d?.last?.status == 'approved' && reviewed != null && DateTime.now().difference(reviewed).inDays < 3) {
      context.read<FeatureProvider>().load(maxAge: Duration.zero);
    }
  }

  void _pickMethod(PaymentMethodInfo m) {
    _methodKey = m.key;
    _currency = m.currency;
    _prefillAmount();
  }

  /// En dólares el valor es el precio del plan; en pesos lo escribe el usuario.
  void _prefillAmount() {
    final plan = _plan;
    if (_currency == 'USD' && plan != null && (_amount.text.isEmpty || _amountPrefilled)) {
      final cents = plan.priceFor(_period);
      _amount.text = (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);
      _amountPrefilled = true;
    } else if (_currency == 'COP' && _amountPrefilled) {
      _amount.clear();
      _amountPrefilled = false;
    }
  }

  PayablePlan? get _plan => _data?.plans.where((p) => p.id == _planId).firstOrNull;
  PaymentMethodInfo? get _method => _data?.methods.where((m) => m.key == _methodKey).firstOrNull;

  void _snack(String msg, {bool error = false}) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), backgroundColor: error ? AppColors.error : null),
      );

  Future<void> _pickReceipt() async {
    var source = ImageSource.gallery;
    if (!kIsWeb) {
      final chosen = await showAppModal<ImageSource>(
        context: context,
        useSafeArea: true,
        builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir captura o foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Tomar foto'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
        ]),
      );
      if (chosen == null) return;
      source = chosen;
    }
    try {
      final x = await _picker.pickImage(source: source, maxWidth: 2000, maxHeight: 2000, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      if (bytes.length > _maxReceiptBytes) {
        _snack('El comprobante pesa más de 5 MB. Usa una captura o una foto más liviana.', error: true);
        return;
      }
      final name = x.name.toLowerCase();
      setState(() {
        _receipt = bytes;
        _receiptMime = x.mimeType ??
            (name.endsWith('.png')
                ? 'image/png'
                : name.endsWith('.webp')
                    ? 'image/webp'
                    : 'image/jpeg');
      });
    } catch (_) {
      if (mounted) _snack('No se pudo abrir la cámara o la galería.', error: true);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidAt,
      firstDate: now.subtract(const Duration(days: 90)),
      lastDate: now,
      helpText: 'Fecha del pago',
    );
    if (picked != null) setState(() => _paidAt = picked);
  }

  String? _missing() {
    if (_plan == null) return 'Elige un plan.';
    if (_method == null) return 'Elige el medio de pago.';
    final amount = parseAmount(_amount.text, _currency);
    if (amount == null || amount <= 0) return 'Escribe el valor que pagaste.';
    if (_receipt == null) return 'Sube el comprobante del pago.';
    return null;
  }

  Future<void> _submit() async {
    final missing = _missing();
    if (missing != null) {
      _snack(missing, error: true);
      return;
    }
    setState(() => _sending = true);
    final r = await _service.submit(
      planId: _planId!,
      period: _period,
      method: _methodKey!,
      amount: parseAmount(_amount.text, _currency)!,
      currency: _currency,
      paidAt: _paidAt,
      reference: _reference.text.trim().isEmpty ? null : _reference.text.trim(),
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      receiptDataUrl: 'data:$_receiptMime;base64,${base64Encode(_receipt!)}',
    );
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (r.data != null) {
        _apply(r.data!);
        _receipt = null;
        _reference.clear();
        _note.clear();
      }
    });
    if (r.ok) {
      _snack('Enviamos tu pago para validarlo. Te avisaremos por la app y por correo.');
    } else {
      _snack(r.error ?? 'No se pudo enviar el pago.', error: true);
    }
  }

  Future<void> _cancelPending(ManualPaymentInfo p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cancelar el envío?'),
        content: const Text('El equipo ya no revisará este pago. Si ya pagaste, podrás enviarlo de nuevo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sí, cancelar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    final r = await _service.cancel(p.id);
    if (!mounted) return;
    setState(() {
      _cancelling = false;
      if (r.data != null) _apply(r.data!);
    });
    if (!r.ok) _snack(r.error ?? 'No se pudo cancelar.', error: true);
  }

  // ── UI ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        title: const Text('Mejorar plan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
        centerTitle: true,
      ),
      body: d == null
          ? Center(
              child: _error == null
                  ? CircularProgressIndicator(color: AppColors.primary)
                  : Padding(
                      padding: const EdgeInsets.all(AppSpace.s24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                        const SizedBox(height: AppSpace.s8),
                        AppButton.secondary(onPressed: _load, child: const Text('Reintentar')),
                      ]),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: LayoutBuilder(builder: (context, c) {
                final wide = c.maxWidth >= 760;
                final status = PlanPaymentStatus(data: d, onCancel: _cancelling ? null : _cancelPending);
                final List<Widget> left;
                final List<Widget> right;
                if (!d.canPay) {
                  left = [status, if (d.pending == null) _unavailable(d)];
                  right = const [];
                } else {
                  left = [
                    status,
                    _intro(d),
                    _step('1 · Plan'),
                    _periodSelector(),
                    const SizedBox(height: AppSpace.s12),
                    for (final p in d.plans) _planTile(p),
                    _step('2 · Medio de pago'),
                    _methodChips(d),
                    const SizedBox(height: AppSpace.s12),
                    if (_method != null) _methodDetails(_method!),
                  ];
                  right = [_step('3 · Datos del pago'), ..._paymentForm()];
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s32),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: wide ? 1040 : 560),
                        child: wide && right.isNotEmpty
                            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
                                const SizedBox(width: AppSpace.s32),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
                              ])
                            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...left, ...right]),
                      ),
                    ),
                  ],
                );
              }),
            ),
    );
  }

  Widget _intro(MyPlanPayments d) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s4),
        child: Text(
          d.currentPlanName == null
              ? 'Paga por transferencia o billetera y activamos tu plan apenas validemos el pago.'
              : 'Tu plan actual es ${d.currentPlanName}'
                  '${d.currentPlanEndDate == null ? '' : ' (hasta el ${_date(d.currentPlanEndDate!)})'}. '
                  'Si renuevas el mismo plan, el tiempo se suma desde su vencimiento.',
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
        ),
      );

  Widget _unavailable(MyPlanPayments d) => Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          d.plans.isEmpty
              ? 'Por ahora no hay planes para comprar desde la app.'
              : 'Los pagos desde la app aún no están disponibles. Escríbenos desde Ayuda y soporte para mejorar tu plan.',
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
        ),
      );

  Widget _step(String text) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.s16, bottom: AppSpace.s8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: AppType.caption,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: AppColors.primaryStrong,
          ),
        ),
      );

  Widget _periodSelector() {
    final free = _data?.plans.map((p) => p.annualFreeMonths).fold<int>(0, (a, b) => a > b ? a : b) ?? 0;
    Widget seg(String value, String label) {
      final on = _period == value;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => setState(() {
            _period = value;
            _prefillAmount();
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? AppColors.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              boxShadow: on ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 2)] : null,
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppType.bodySm,
                  fontWeight: FontWeight.w600,
                  color: on ? AppColors.textPrimary : AppColors.textSecondary,
                )),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(children: [
        seg('monthly', 'Mensual'),
        seg('annual', free > 0 ? 'Anual · $free ${free == 1 ? 'mes gratis' : 'meses gratis'}' : 'Anual'),
      ]),
    );
  }

  Widget _planTile(PayablePlan p) {
    final on = p.id == _planId;
    final price = formatMoney(p.priceFor(_period), _data?.priceCurrency ?? 'USD');
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: Material(
        color: on ? AppColors.primaryContainer : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => setState(() {
            _planId = p.id;
            _prefillAmount();
          }),
          child: Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: on ? AppColors.primary : AppColors.border, width: on ? 2 : 1),
            ),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.body)),
                  if ((p.description ?? '').trim().isNotEmpty)
                    Text(p.description!.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ),
              const SizedBox(width: AppSpace.s8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(price, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                Text(_period == 'annual' ? 'al año' : 'al mes',
                    style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _methodChips(MyPlanPayments d) => Wrap(
        spacing: AppSpace.s8,
        runSpacing: AppSpace.s8,
        children: [
          for (final m in d.methods)
            ChoiceChip(
              label: Text(m.name),
              selected: m.key == _methodKey,
              onSelected: (_) => setState(() => _pickMethod(m)),
              selectedColor: AppColors.primary,
              labelStyle: TextStyle(
                color: m.key == _methodKey ? AppColors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              showCheckmark: false,
            ),
        ],
      );

  Widget _methodDetails(PaymentMethodInfo m) => Container(
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('Paga a esta cuenta',
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            ),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: m.details));
                _snack('Datos copiados.');
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Copiar'),
            ),
          ]),
          SelectableText(m.details, style: const TextStyle(fontSize: AppType.body, height: 1.5, fontWeight: FontWeight.w600)),
          if (m.link != null) ...[
            const SizedBox(height: AppSpace.s8),
            AppButton.secondary(
              onPressed: () => launchUrl(Uri.parse(m.link!), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new_rounded),
              child: Text('Pagar con ${m.name}'),
            ),
          ],
          if (_plan != null) ...[
            const SizedBox(height: AppSpace.s8),
            Text(
              'Valor del plan: ${formatMoney(_plan!.priceFor(_period), _data?.priceCurrency ?? 'USD')}'
              '${m.currency == 'COP' ? '. Si pagas en pesos, usa la tasa del día.' : '.'}',
              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
            ),
          ],
        ]),
      );

  InputDecoration _input(String label, {String? hint, Widget? suffix}) => InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      );

  List<Widget> _paymentForm() => [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              controller: _amount,
              onChanged: (_) => _amountPrefilled = false,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: _input('Valor pagado', hint: _currency == 'COP' ? 'Ej.: 40000' : 'Ej.: 9.99'),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          SizedBox(
            width: 104,
            child: DropdownButtonFormField<String>(
              key: ValueKey(_currency),
              initialValue: _currency,
              decoration: _input('Moneda'),
              items: const [
                DropdownMenuItem(value: 'COP', child: Text('COP')),
                DropdownMenuItem(value: 'USD', child: Text('USD')),
              ],
              onChanged: (v) => setState(() {
                _currency = v ?? _currency;
                _prefillAmount();
              }),
            ),
          ),
        ]),
        const SizedBox(height: AppSpace.s12),
        InkWell(
          onTap: _pickDate,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: InputDecorator(
            decoration: _input('Fecha del pago', suffix: const Icon(Icons.calendar_today_outlined, size: 18)),
            child: Text(_date(_paidAt)),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        TextField(
          controller: _reference,
          maxLength: 80,
          decoration: _input('Referencia o número de comprobante', hint: 'Opcional, pero ayuda a validarlo más rápido'),
        ),
        _receiptPicker(),
        const SizedBox(height: AppSpace.s12),
        TextField(
          controller: _note,
          maxLength: 500,
          maxLines: 2,
          decoration: _input('Nota para el equipo (opcional)', hint: 'Ej.: pagué desde la cuenta de mi papá'),
        ),
        const SizedBox(height: AppSpace.s8),
        AppButton.primary(
          onPressed: _sending ? null : _submit,
          loading: _sending,
          expand: true,
          child: const Text('Enviar para validar'),
        ),
        const SizedBox(height: AppSpace.s8),
        Text(
          'Lo validamos en máximo un día hábil y te avisamos por la app y por correo.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
        ),
      ];

  Widget _receiptPicker() {
    final r = _receipt;
    return InkWell(
      onTap: _pickReceipt,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.s12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: r == null ? AppColors.primary : AppColors.border, width: r == null ? 1.5 : 1),
        ),
        child: r == null
            ? Column(children: [
                Icon(Icons.receipt_long_outlined, color: AppColors.primary),
                const SizedBox(height: AppSpace.s4),
                Text('Subir comprobante',
                    style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                Text('Captura de pantalla o foto, máx. 5 MB',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
              ])
            : Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Image.memory(r, width: 56, height: 56, fit: BoxFit.cover),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text('Comprobante listo · ${(r.length / 1024).round()} KB',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
                ),
                Text('Cambiar', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: AppType.label)),
              ]),
      ),
    );
  }
}

/// Estado del último pago: en revisión, rechazado (con el motivo) o validado.
class PlanPaymentStatus extends StatelessWidget {
  final MyPlanPayments data;
  final void Function(ManualPaymentInfo pending)? onCancel;

  const PlanPaymentStatus({super.key, required this.data, this.onCancel});

  @override
  Widget build(BuildContext context) {
    final p = data.pending;
    if (p != null) {
      return _box(
        color: AppColors.warningContainer,
        icon: Icon(Icons.hourglass_top_rounded, color: AppColors.warning),
        title: 'Pago en revisión',
        text: '${p.planName} ${p.periodLabel} · ${p.amountLabel} por ${p.methodName}'
            '${p.submittedAt == null ? '' : ' · enviado el ${_date(p.submittedAt!)}'}. '
            'Lo validamos en máximo un día hábil y te avisamos.',
        action: onCancel == null
            ? null
            : TextButton(onPressed: () => onCancel!(p), child: const Text('Cancelar envío')),
      );
    }
    final last = data.last;
    if (last == null) return const SizedBox.shrink();
    if (last.status == 'rejected') {
      return _box(
        color: AppColors.errorContainer,
        icon: Icon(Icons.error_outline_rounded, color: AppColors.error),
        title: 'No pudimos validar tu pago',
        text: '${last.planName} ${last.periodLabel} · ${last.amountLabel}.'
            '${(last.rejectReason ?? '').isEmpty ? '' : ' Motivo: ${last.rejectReason}.'} '
            'Revisa los datos y envíalo de nuevo.',
      );
    }
    final reviewed = last.reviewedAt;
    if (last.status == 'approved' && reviewed != null && DateTime.now().difference(reviewed).inDays < 14) {
      return _box(
        color: AppColors.successContainer,
        icon: Icon(Icons.check_circle_outline_rounded, color: AppColors.success),
        title: 'Pago validado',
        text: 'Tu plan ${last.planName} está activo'
            '${last.activatedUntil == null ? '' : ' hasta el ${_date(last.activatedUntil!)}'}.',
      );
    }
    return const SizedBox.shrink();
  }

  Widget _box({required Color color, required Widget icon, required String title, required String text, Widget? action}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s12),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.s12),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.md)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            icon,
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.bodySm)),
                const SizedBox(height: AppSpace.s2),
                Text(text, style: const TextStyle(fontSize: AppType.bodySm, height: 1.4)),
                if (action != null) Align(alignment: Alignment.centerLeft, child: action),
              ]),
            ),
          ]),
        ),
      );
}

/// Tarjeta para el perfil: estado del último pago y botón para mejorar o renovar el plan.
/// No se muestra si no hay medios de pago activos ni pagos que informar.
class PlanPaymentProfileCard extends StatefulWidget {
  const PlanPaymentProfileCard({super.key});

  @override
  State<PlanPaymentProfileCard> createState() => _PlanPaymentProfileCardState();
}

class _PlanPaymentProfileCardState extends State<PlanPaymentProfileCard> {
  MyPlanPayments? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await PlanPaymentService.instance.mine();
    if (!mounted || r.data == null) return;
    setState(() => _data = r.data);
    final last = r.data!.last;
    final reviewed = last?.reviewedAt;
    if (last?.status == 'approved' && reviewed != null && DateTime.now().difference(reviewed).inDays < 3) {
      context.read<FeatureProvider>().load(maxAge: Duration.zero);
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanPaymentScreen()));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) return const SizedBox.shrink();
    final hasPlan = d.currentPlanId != null && d.plans.any((p) => p.id == d.currentPlanId);
    final status = PlanPaymentStatus(data: d);
    final showButton = d.canPay;
    if (!showButton && d.pending == null && d.last == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (d.pending != null || d.last != null) InkWell(onTap: _open, child: status),
        if (showButton)
          AppButton.primary(
            onPressed: _open,
            expand: true,
            icon: const Icon(Icons.workspace_premium_outlined),
            child: Text(hasPlan ? 'Renovar o cambiar plan' : 'Mejorar plan'),
          ),
      ]),
    );
  }
}
