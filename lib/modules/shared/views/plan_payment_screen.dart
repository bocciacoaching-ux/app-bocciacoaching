import 'package:get/get.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/plan_payment_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../core/features/plan_sales.dart';
import '../../../data/providers/feature_provider.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../shared/widgets/exchange_rate_note.dart';

const _months = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

const _maxReceiptBytes = 5 * 1024 * 1024;

bool _isAthlete(BuildContext context) => context.read<SessionProvider>().session?.isAthlete ?? false;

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
  /// Plan elegido al llegar (desde una función bloqueada).
  final String? initialPlanId;

  const PlanPaymentScreen({super.key, this.initialPlanId});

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

  late String? _planId = widget.initialPlanId;
  String _period = 'monthly';
  String? _methodKey;
  String _currency = 'COP';
  DateTime _paidAt = DateTime.now();
  Uint8List? _receipt;
  String _receiptMime = 'image/jpeg';
  final _amount = TextEditingController();
  /// El valor lo puso la app (precio del plan), no el usuario.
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

  void _apply(MyPlanPayments all) {
    final d = all.forRole(isAthlete: _isAthlete(context));
    _data = d;
    if (d.plans.isNotEmpty && !d.plans.any((p) => p.id == _planId)) {
      // Por defecto, el plan que ya tiene (para renovar) o el más económico.
      _planId = d.plans.any((p) => p.id == d.currentPlanId) ? d.currentPlanId : d.plans.first.id;
    }
    if (d.methods.isNotEmpty && !d.methods.any((m) => m.key == _methodKey)) {
      _pickMethod(d.methods.first);
    } else {
      _prefillAmount();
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

  /// El valor es el precio en dólares o, en pesos, su equivalente con la tasa
  /// del día; si no hay tasa, lo escribe el usuario.
  void _prefillAmount() {
    final plan = _plan;
    final cents = plan == null ? null : _data?.amountIn(plan, _period, _currency);
    if (cents != null && (_amount.text.isEmpty || _amountPrefilled)) {
      _amount.text = _currency == 'COP'
          ? formatMoney(cents, 'COP').replaceAll(' COP', '')
          : (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);
      _amountPrefilled = true;
    } else if (cents == null && _amountPrefilled) {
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
            leading: const Icon(Symbols.photo_library_rounded),
            title: Text('planPayment.elegirCapturaFoto'.tr),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Symbols.photo_camera_rounded),
            title: Text('profileImagePicker.tomarFoto'.tr),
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
        _snack('planPayment.comprobantePesaMas5'.tr, error: true);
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
      if (mounted) _snack('profileVerification.noPudoAbrirCamara'.tr, error: true);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _paidAt,
      firstDate: now.subtract(const Duration(days: 90)),
      lastDate: now,
      helpText: 'planPayment.fechaPago'.tr,
    );
    if (picked != null) setState(() => _paidAt = picked);
  }

  String? _missing() {
    if (_plan == null) return 'planPayment.eligePlan'.tr;
    if (_method == null) return 'planPayment.eligeMedioPago'.tr;
    final amount = parseAmount(_amount.text, _currency);
    if (amount == null || amount <= 0) return 'planPayment.escribeValorPagaste'.tr;
    if (_receipt == null) return 'planPayment.subeComprobantePago'.tr;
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
      _snack('planPayment.enviamosTuPagoPara'.tr);
    } else {
      _snack(r.error ?? 'planPayment.noPudoEnviarPago'.tr, error: true);
    }
  }

  Future<void> _cancelPending(ManualPaymentInfo p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('planPayment.cancelarEnvio'.tr),
        content: Text('planPayment.equipoYaNoRevisara'.tr),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('comp.no'.tr)),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('comp.siCancelar'.tr)),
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
    if (!r.ok) _snack(r.error ?? 'planPayment.noPudoCancelar'.tr, error: true);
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
        title: Text('planPayment.mejorarPlan'.tr, style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppType.titleSm)),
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
                        AppButton.secondary(onPressed: _load, child: Text('ic.reintentar'.tr)),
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
                  // Sin medios de pago activos no se puede enviar, pero sí ver qué hay y cuánto cuesta.
                  left = [
                    status,
                    if (d.pending == null) ...[
                      if (d.plans.isNotEmpty) ...[_intro(d), ..._planPicker(d), const SizedBox(height: AppSpace.s8)],
                      _unavailable(d),
                    ],
                  ];
                  right = const [];
                } else {
                  left = [
                    status,
                    _intro(d),
                    ..._planPicker(d),
                    _step('planPayment.n2MedioPago'.tr),
                    _methodChips(d),
                    const SizedBox(height: AppSpace.s12),
                    if (_method != null) _methodDetails(_method!),
                  ];
                  right = [_step('planPayment.n3DatosPago'.tr), ..._paymentForm()];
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
              ? 'planPayment.pagaPorTransferenciaBilletera'.tr
              : (d.currentPlanEndDate == null ? 'pp.planActual' : 'pp.planActualHasta').trParams({
                  'a': '${d.currentPlanName}',
                  'b': d.currentPlanEndDate == null ? '' : _date(d.currentPlanEndDate!),
                }),
          style: TextStyle(fontSize: AppType.bodySm, color: AppColors.textSecondary, height: 1.4),
        ),
      );

  List<Widget> _planPicker(MyPlanPayments d) => [
        _step('1 · Plan'),
        _periodSelector(),
        const SizedBox(height: AppSpace.s12),
        for (final p in d.plans) _planTile(p),
        if (d.local != null) ExchangeRateNote(local: d.local!),
      ];

  Widget _unavailable(MyPlanPayments d) => Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.border),
        ),
        child: Text(
          d.plans.isEmpty
              ? 'planPayment.porAhoraNoHay'.tr
              : 'planPayment.pagosDesdeAppAun'.tr,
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
              boxShadow: on ? AppShadow.sm : null,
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
      padding: const EdgeInsets.all(AppSpace.s2),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(children: [
        seg('monthly', 'pp.mensual'.tr),
        seg('annual', free > 0 ? (free == 1 ? 'pp.anualMesGratis' : 'pp.anualMesesGratis').trParams({'a': '$free'}) : 'pp.anual'.tr),
      ]),
    );
  }

  Widget _planTile(PayablePlan p) {
    final on = p.id == _planId;
    final cents = p.priceFor(_period);
    final local = _data?.local;
    final provider = context.read<FeatureProvider>();
    final includes = [
      for (final key in p.features)
        if (provider.feature(key) case final f?) f.name,
    ];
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
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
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
                  Text(formatMoney(cents, 'USD'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppType.body)),
                  Text(_period == 'annual' ? 'planPayment.ano'.tr : 'planPayment.mes'.tr,
                      style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary)),
                  if (local != null)
                    Text(local.approx(cents), style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary)),
                ]),
              ]),
              if (on && includes.isNotEmpty) ...[
                const SizedBox(height: AppSpace.s12),
                Wrap(spacing: AppSpace.s12, runSpacing: AppSpace.s6, children: [
                  for (final name in includes)
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Symbols.check_rounded, size: 16, color: AppColors.success),
                      const SizedBox(width: AppSpace.s4),
                      Flexible(child: Text(name, style: const TextStyle(fontSize: AppType.bodySm))),
                    ]),
                ]),
              ],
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
              child: Text('planPayment.pagaEstaCuenta'.tr,
                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
            ),
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: m.details));
                _snack('pp.copiados'.tr);
              },
              icon: const Icon(Symbols.content_copy_rounded, size: 16),
              label: Text('planPayment.copiar'.tr),
            ),
          ]),
          SelectableText(m.details, style: const TextStyle(fontSize: AppType.body, height: 1.5, fontWeight: FontWeight.w600)),
          if (m.link != null) ...[
            const SizedBox(height: AppSpace.s8),
            AppButton.secondary(
              onPressed: () => launchUrl(Uri.parse(m.link!), mode: LaunchMode.externalApplication),
              icon: const Icon(Symbols.open_in_new_rounded),
              child: Text('planPayment.pagarCon'.trParams({'a': '${m.name}'})),
            ),
          ],
          if (_plan != null) ...[
            const SizedBox(height: AppSpace.s8),
            _amountDue(m, _plan!),
          ],
        ]),
      );

  /// Cuánto consignar por ese medio: en pesos, el equivalente del día.
  Widget _amountDue(PaymentMethodInfo m, PayablePlan plan) {
    final usd = formatMoney(plan.priceFor(_period), 'USD');
    final cop = m.currency == 'COP' ? _data?.amountIn(plan, _period, 'COP') : null;
    if (cop == null) {
      return Text(
        (m.currency == 'COP' ? 'pp.valorPlanCop' : 'pp.valorPlan').trParams({'a': usd}),
        style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
      );
    }
    return Text(
      'pp.valorConsignar'.trParams({'a': formatMoney(cop, 'COP'), 'b': usd}),
      style: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w700, height: 1.4),
    );
  }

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
              decoration: _input('Valor pagado', hint: _currency == 'COP' ? 'planPayment.ej40000'.tr : 'planPayment.ej999'.tr),
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          SizedBox(
            width: 104,
            child: DropdownButtonFormField<String>(
              key: ValueKey(_currency),
              initialValue: _currency,
              decoration: _input('pp.moneda'.tr),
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
            decoration: _input('planPayment.fechaPago'.tr, suffix: const Icon(Symbols.calendar_today_rounded, size: 18)),
            child: Text(_date(_paidAt)),
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        TextField(
          controller: _reference,
          maxLength: 80,
          decoration: _input('planPayment.referenciaNumeroComprobante'.tr, hint: 'planPayment.opcionalPeroAyudaValidarlo'.tr),
        ),
        _receiptPicker(),
        const SizedBox(height: AppSpace.s12),
        TextField(
          controller: _note,
          maxLength: 500,
          maxLines: 2,
          decoration: _input('planPayment.notaParaEquipoOpcional'.tr, hint: 'planPayment.ejPagueDesdeCuenta'.tr),
        ),
        const SizedBox(height: AppSpace.s8),
        AppButton.primary(
          onPressed: _sending ? null : _submit,
          loading: _sending,
          expand: true,
          child: Text('planPayment.enviarParaValidar'.tr),
        ),
        const SizedBox(height: AppSpace.s8),
        Text(
          'planPayment.loValidamosMaximoDia'.tr,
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
                Icon(Symbols.receipt_long_rounded, color: AppColors.primary),
                const SizedBox(height: AppSpace.s4),
                Text('planPayment.subirComprobante'.tr,
                    style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: AppType.bodySm)),
                Text('planPayment.capturaPantallaFotoMax'.tr,
                    style: TextStyle(color: AppColors.textSecondary, fontSize: AppType.label)),
              ])
            : Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: Image.memory(r, width: 56, height: 56, fit: BoxFit.cover),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Text('planPayment.comprobanteListoKb'.trParams({'a': '${(r.length / 1024).round()}'}),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppType.bodySm)),
                ),
                Text('comun.cambiar'.tr, style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: AppType.label)),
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
        icon: Icon(Symbols.hourglass_top_rounded, color: AppColors.warning),
        title: 'planPayment.pagoRevision'.tr,
        text: (p.submittedAt == null ? 'pp.enRevision' : 'pp.enRevisionEnviado').trParams({
          'a': '${p.planName} ${p.periodLabel} · ${p.amountLabel}',
          'b': p.methodName,
          'c': p.submittedAt == null ? '' : _date(p.submittedAt!),
        }),
        action: onCancel == null
            ? null
            : TextButton(onPressed: () => onCancel!(p), child: Text('planPayment.cancelarEnvio2'.tr)),
      );
    }
    final last = data.last;
    if (last == null) return const SizedBox.shrink();
    if (last.status == 'rejected') {
      return _box(
        color: AppColors.errorContainer,
        icon: Icon(Symbols.error_rounded, color: AppColors.error),
        title: 'planPayment.noPudimosValidarTu'.tr,
        text: ((last.rejectReason ?? '').isEmpty ? 'pp.rechazado' : 'pp.rechazadoMotivo').trParams({
          'a': '${last.planName} ${last.periodLabel} · ${last.amountLabel}',
          'b': last.rejectReason ?? '',
        }),
      );
    }
    final reviewed = last.reviewedAt;
    if (last.status == 'approved' && reviewed != null && DateTime.now().difference(reviewed).inDays < 14) {
      return _box(
        color: AppColors.successContainer,
        icon: Icon(Symbols.check_circle_rounded, color: AppColors.success),
        title: 'planPayment.pagoValidado'.tr,
        text: (last.activatedUntil == null ? 'pp.activo' : 'pp.activoHasta').trParams({
          'a': last.planName,
          'b': last.activatedUntil == null ? '' : _date(last.activatedUntil!),
        }),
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
    // En las apps instaladas no se venden planes ni se habla de pagos.
    if (planSalesEnabled) _load();
  }

  Future<void> _load() async {
    final r = await PlanPaymentService.instance.mine();
    if (!mounted || r.data == null) return;
    setState(() => _data = r.data!.forRole(isAthlete: _isAthlete(context)));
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
    // Con planes configurados se pueden ver aunque aún no haya medios de pago activos.
    final showButton = d.pending == null && d.plans.isNotEmpty;
    if (!showButton && d.pending == null && d.last == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.s12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (d.pending != null || d.last != null) InkWell(onTap: _open, child: status),
        if (showButton)
          AppButton.primary(
            onPressed: _open,
            expand: true,
            icon: const Icon(Symbols.workspace_premium_rounded),
            child: Text(hasPlan ? 'planPayment.renovarCambiarPlan'.tr : 'planPayment.mejorarPlan'.tr),
          ),
      ]),
    );
  }
}
