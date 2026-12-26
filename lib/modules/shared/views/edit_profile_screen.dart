import 'package:get/get.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/services/user_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive_utils.dart';
import '../../../data/models/user_session.dart';
import '../../../data/models/athlete_sizes.dart';
import '../../../data/models/geo.dart';
import '../../../shared/widgets/location_picker.dart';
import '../../../data/providers/session_provider.dart';
import '../../../shared/widgets/profile_image_picker.dart';
import '../../../shared/widgets/app_scaffold.dart';
import '../../../shared/widgets/user_avatar.dart';

import '../../../shared/widgets/app_notice.dart';
import '../../../core/theme/app_dimens.dart';
import '../../../shared/widgets/app_button.dart';
/// Pantalla para editar la información personal del usuario
/// (incluida la foto de perfil).
///
/// La foto se envía al backend como string Base64 en el campo `image`
/// del endpoint `PUT /api/User/UpdateUserInfo`.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _dniCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();

  /// Ubicación con el catálogo geográfico (ISO 3166 + DIVIPOLA).
  GeoLocation _location = GeoLocation.empty;
  final _categoryCtrl = TextEditingController();

  // Datos personales y deportivos.
  final _phoneCtrl = TextEditingController();
  final _emergencyNameCtrl = TextEditingController();
  final _emergencyPhoneCtrl = TextEditingController();
  final _assistantCtrl = TextEditingController();
  final _clubCtrl = TextEditingController();
  DateTime? _birthDate;
  DateTime? _sportStart;
  String? _gender;
  String? _documentType;
  String? _hand;

  // Tallas y medidas (implementación deportiva).
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _shoeCtrl = TextEditingController();
  final _sizeNotesCtrl = TextEditingController();
  String? _shirtSize;
  String? _jacketSize;
  String? _pantsSize;

  static String _numText(double? v) =>
      v == null ? '' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

  static double? _parseNum(String s) {
    final v = double.tryParse(s.trim().replaceAll(',', '.'));
    return v == null || v <= 0 ? null : v;
  }

  AthleteSizes get _sizes => AthleteSizes(
        heightCm: _parseNum(_heightCtrl.text),
        weightKg: _parseNum(_weightCtrl.text),
        shirtSize: _shirtSize,
        jacketSize: _jacketSize,
        pantsSize: _pantsSize,
        shoeSize: _shoeCtrl.text.trim().isEmpty ? null : _shoeCtrl.text.trim().replaceAll(',', '.'),
        notes: _sizeNotesCtrl.text.trim().isEmpty ? null : _sizeNotesCtrl.text.trim(),
      );

  /// Categorías que entrena (entrenador; puede ser más de una).
  final Set<String> _coachCategories = {};
  static const _allCategories = ['BC1', 'BC2', 'BC3', 'BC4'];

  String get _categoryValue {
    final isAthlete = context.read<SessionProvider>().session?.isAthlete ?? false;
    if (isAthlete) return _categoryCtrl.text.trim().toUpperCase();
    return _allCategories.where(_coachCategories.contains).join(',');
  }

  // Getter: el nombre de cada documento se traduce; la clave (CC, TI…) es el dato.
  static Map<String, String> get _documentTypes => {
        'CC': 'editProfile.docCC'.tr,
        'TI': 'editProfile.docTI'.tr,
        'CE': 'editProfile.docCE'.tr,
        'PA': 'editProfile.docPA'.tr,
        'RC': 'editProfile.docRC'.tr,
        'PPT': 'editProfile.docPPT'.tr,
        'OTRO': 'editProfile.docOtro'.tr,
      };

  /// Imagen seleccionada localmente pendiente de subir.
  XFile? _pickedImage;

  /// Bytes de [_pickedImage] (se leen con XFile para que funcione también en web).
  Uint8List? _pickedBytes;

  /// URL/Base64 actual mostrado en el avatar (puede provenir de la API).
  String? _currentImage;

  bool _loading = false;
  bool _hydrated = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hydrated) return;
    final session = context.read<SessionProvider>().session;
    if (session != null) {
      _firstNameCtrl.text = session.firstName;
      _lastNameCtrl.text = session.lastName;
      _emailCtrl.text = session.email;
      _dniCtrl.text = session.dni;
      _addressCtrl.text = session.address ?? '';
      _countryCtrl.text = session.country ?? '';
      _location = session.location;
      _categoryCtrl.text = session.category ?? '';
      _currentImage = session.image;
      _phoneCtrl.text = session.phone ?? '';
      _emergencyNameCtrl.text = session.emergencyContactName ?? '';
      _emergencyPhoneCtrl.text = session.emergencyContactPhone ?? '';
      _assistantCtrl.text = session.sportAssistant ?? '';
      _clubCtrl.text = session.club ?? '';
      _birthDate = session.birthDateValue;
      _sportStart = session.sportStartValue;
      _gender = session.gender;
      _documentType = _documentTypes.containsKey(session.documentType) ? session.documentType : null;
      _hand = session.dominantHand;
      final z = session.sizes;
      _heightCtrl.text = _numText(z.heightCm);
      _weightCtrl.text = _numText(z.weightKg);
      _shoeCtrl.text = z.shoeSize ?? '';
      _sizeNotesCtrl.text = z.notes ?? '';
      _shirtSize = z.shirtSize;
      _jacketSize = z.jacketSize;
      _pantsSize = z.pantsSize;
      _coachCategories
        ..clear()
        ..addAll(session.categories.where(_allCategories.contains));
    }
    _hydrated = true;
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _dniCtrl.dispose();
    _addressCtrl.dispose();
    _countryCtrl.dispose();
    _categoryCtrl.dispose();
    _phoneCtrl.dispose();
    _emergencyNameCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    _assistantCtrl.dispose();
    _clubCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _shoeCtrl.dispose();
    _sizeNotesCtrl.dispose();
    super.dispose();
  }

  // ── Selección de imagen ──────────────────────────────────────────
  Future<void> _onPickImage() async {
    final file = await ProfileImagePicker.pick(context);
    if (file == null) return;

    // Validación de tamaño (~5 MB tras compresión)
    final size = await ProfileImagePicker.sizeInBytes(file);
    if (size > 5 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('editProfile.imagenEsDemasiadoGrande'.tr, type: NoticeType.error),
      );
      return;
    }

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('editProfile.noPudoLeerImagen'.tr, type: NoticeType.error),
      );
      return;
    }

    if (!mounted) return;
    setState(() {
      _pickedImage = file;
      _pickedBytes = bytes;
    });
  }

  void _removePickedImage() {
    setState(() {
      _pickedImage = null;
      _pickedBytes = null;
    });
  }

  // ── Guardar cambios ──────────────────────────────────────────────
  Future<void> _submit() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    final sessionProvider = context.read<SessionProvider>();
    final session = sessionProvider.session;
    if (session == null) {
      setState(() =>
          _errorMessage = 'editProfile.sesionNoEncontradaInicia'.tr);
      return;
    }

    String? imageBase64;
    if (_pickedImage != null) {
      try {
        final bytes = _pickedBytes ?? await _pickedImage!.readAsBytes();
        imageBase64 = base64Encode(bytes);
      } catch (_) {
        setState(() =>
            _errorMessage = 'profile.noPudoProcesarImagen'.tr);
        return;
      }
    }

    setState(() => _loading = true);

    final result = await UserService().updateUserInfo(
      userId: session.userId,
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      dni: _dniCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      location: _location,
      // Compatibilidad: país en texto solo si no se eligió del catálogo.
      country: _location.isEmpty && _countryCtrl.text.trim().isNotEmpty ? _countryCtrl.text.trim() : null,
      // Vacío quita la categoría; el entrenador envía las suyas separadas por coma.
      category: _categoryValue,
      image: imageBase64,
      birthDate: _birthDate,
      seniority: _sportStart,
      gender: _gender ?? '',
      documentType: _documentType ?? '',
      phone: _phoneCtrl.text.trim(),
      emergencyContactName: _emergencyNameCtrl.text.trim(),
      emergencyContactPhone: _emergencyPhoneCtrl.text.trim(),
      dominantHand: _hand ?? '',
      sportAssistant: _assistantCtrl.text.trim(),
      club: _clubCtrl.text.trim(),
      sizes: _sizes,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    if (result['success'] == true) {
      // Actualizamos la sesión localmente para reflejar los cambios sin
      // necesidad de volver a hacer login.
      final data = result['data'];
      String? newImage = _currentImage;
      if (data is Map<String, dynamic>) {
        final apiImage = data['image'];
        if (apiImage is String && apiImage.isNotEmpty) {
          newImage = apiImage;
        } else if (imageBase64 != null) {
          newImage = imageBase64; // fallback al base64 que enviamos
        }
      } else if (imageBase64 != null) {
        newImage = imageBase64;
      }

      await sessionProvider.patchSession(
        firstName: _firstNameCtrl.text.trim(),
        lastName: _lastNameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        dni: _dniCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        location: _location.isEmpty ? null : _location,
        category: _categoryCtrl.text.trim().isEmpty
            ? null
            : _categoryCtrl.text.trim(),
        image: newImage,
      );
      String? iso(DateTime? d) => d == null
          ? null
          : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      String? txt(String s) => s.trim().isEmpty ? null : s.trim();
      final categoryValue = _categoryValue;
      await sessionProvider.patchWith((s) => s.withPersonal(
            category: categoryValue.isEmpty ? null : categoryValue,
            seniority: iso(_sportStart),
            birthDate: iso(_birthDate),
            gender: _gender,
            documentType: _documentType,
            phone: txt(_phoneCtrl.text),
            emergencyContactName: txt(_emergencyNameCtrl.text),
            emergencyContactPhone: txt(_emergencyPhoneCtrl.text),
            dominantHand: _hand,
            sportAssistant: txt(_assistantCtrl.text),
            club: txt(_clubCtrl.text),
            sizes: _sizes,
          ));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('editProfile.perfilActualizadoCorrectamente'.tr, type: NoticeType.success),
      );
      Navigator.of(context).pop(true);
    } else {
      setState(() => _errorMessage =
          result['message'] as String? ?? 'editProfile.noPudoActualizarPerfil'.tr);
    }
  }

  // ── UI helpers ───────────────────────────────────────────────────
  InputDecoration _decoration({
    required String hint,
    required IconData prefixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(prefixIcon, color: AppColors.iconMuted, size: 20),
      hintText: hint,
      hintStyle: TextStyle(color: AppColors.textSecondary, fontSize: AppType.body),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s12),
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
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: AppColors.error, width: 1.5),
      ),
    );
  }

  Widget _label(String text, {bool required = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
            text: text,
            style: TextStyle(
              fontSize: AppType.bodySm,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          if (required)
            TextSpan(
              text: ' *',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
        ]),
      ),
    );
  }

  static int _years(DateTime d) {
    final now = DateTime.now();
    var y = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) y--;
    return y < 0 ? 0 : y;
  }

  static String _yearsLabel(int y) => y == 0 ? 'editProfile.menosAno'.tr : (y == 1 ? 'editProfile.n1Ano'.tr : 'profile.anos'.trParams({'a': '$y'}));

  /// Campo de fecha que abre el calendario; muestra un dato calculado a la derecha.
  Widget _dateField({
    required DateTime? value,
    required String hint,
    required IconData icon,
    required DateTime first,
    required DateTime last,
    required DateTime initial,
    required ValueChanged<DateTime?> onPicked,
    String? suffix,
  }) {
    String fmt(DateTime d) =>
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    DateTime clamp(DateTime d) => d.isBefore(first) ? first : (d.isAfter(last) ? last : d);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: clamp(value ?? initial),
          firstDate: first,
          lastDate: last,
          initialEntryMode: DatePickerEntryMode.calendarOnly,
          initialDatePickerMode: value == null ? DatePickerMode.year : DatePickerMode.day,
        );
        if (picked != null) onPicked(picked);
      },
      child: InputDecorator(
        decoration: _decoration(hint: hint, prefixIcon: icon).copyWith(
          suffixIcon: value == null
              ? Icon(Symbols.calendar_month_rounded, size: 20, color: AppColors.iconMuted)
              : IconButton(
                  tooltip: 'eq.quitar'.tr,
                  icon: const Icon(Symbols.close_rounded, size: 18),
                  onPressed: () => onPicked(null),
                ),
        ),
        isEmpty: value == null,
        child: value == null
            ? null
            : Row(children: [
                Text(fmt(value), style: TextStyle(fontSize: AppType.body, color: AppColors.textPrimary)),
                if (suffix != null) ...[
                  const SizedBox(width: AppSpace.s8),
                  Flexible(
                    child: Text('· $suffix',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppType.label, color: AppColors.primary, fontWeight: FontWeight.w600)),
                  ),
                ],
              ]),
      ),
    );
  }

  /// Opciones excluyentes como chips (tocar la elegida la quita).
  Widget _choices({
    required Map<String, String> options,
    required String? value,
    required ValueChanged<String?> onChanged,
  }) {
    return Wrap(
      spacing: AppSpace.s8,
      runSpacing: AppSpace.s8,
      children: [
        for (final e in options.entries)
          ChoiceChip(
            label: Text(e.value),
            selected: value == e.key,
            showCheckmark: false,
            selectedColor: AppColors.primaryFill,
            backgroundColor: AppColors.surface,
            side: BorderSide(color: value == e.key ? AppColors.primary : AppColors.borderStrong),
            labelStyle: TextStyle(
              color: value == e.key ? AppColors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
            ),
            onSelected: (sel) => onChanged(sel ? e.key : null),
          ),
      ],
    );
  }

  /// Selector de talla de prenda (XS…XXXL e infantiles), con opción de quitarla.
  Widget _sizePicker({required String? value, required IconData icon, required ValueChanged<String?> onChanged}) {
    final options = [...AthleteSizes.garmentSizes, if (value != null && !AthleteSizes.garmentSizes.contains(value)) value];
    return DropdownButtonFormField<String?>(
      initialValue: value,
      isExpanded: true,
      decoration: _decoration(hint: 'editProfile.talla'.tr, prefixIcon: icon),
      items: [
        DropdownMenuItem<String?>(value: null, child: Text('editProfile.sinDefinir'.tr)),
        for (final s in options)
          DropdownMenuItem<String?>(
            value: s,
            child: Text(int.tryParse(s) != null ? 'editProfile.infantil'.trParams({'a': '$s'}) : s),
          ),
      ],
      onChanged: onChanged,
    );
  }

  Widget _errorBanner(String message) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.errorBg,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.error.withAlpha((0.35 * 255).round()),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.error_rounded,
              color: AppColors.error, size: 18),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontSize: AppType.bodySm,
                fontWeight: FontWeight.w500,
                color: AppColors.error,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Avatar con cámara ────────────────────────────────────────────
  Widget _buildAvatar(UserSession? session) {
    ImageProvider? bgImage;
    if (_pickedBytes != null) {
      bgImage = MemoryImage(_pickedBytes!);
    } else if (_currentImage != null && _currentImage!.isNotEmpty) {
      bgImage = _imageProviderFromString(_currentImage!);
    }

    final initials = session != null ? _initials(session) : '?';

    return Center(
      child: SizedBox(
        width: 124,
        height: 124,
        child: Stack(
          children: [
            // Avatar
            Container(
              width: 124,
              height: 124,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.secondary,
                border: Border.all(color: AppColors.white.withValues(alpha: 0.9), width: 3),
                boxShadow: AppShadow.md,
                image: bgImage != null
                    ? DecorationImage(image: bgImage, fit: BoxFit.cover, onError: (_, __) {})
                    : null,
              ),
              alignment: Alignment.center,
              child: bgImage == null
                  ? Text(
                      initials,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 38,
                      ),
                    )
                  : null,
            ),
            // Botón quitar imagen pendiente (solo si se ha seleccionado una)
            if (_pickedImage != null)
              Positioned(
                top: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _removePickedImage,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.errorFill,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.white, width: 2),
                    ),
                    child: Icon(
                      Symbols.close_rounded,
                      size: 18,
                      color: AppColors.white,
                      semanticLabel: 'editProfile.quitarFotoElegida'.tr,
                    ),
                  ),
                ),
              ),
            // Botón cámara
            Positioned(
              bottom: 0,
              right: 0,
              child: Material(
                color: AppColors.primaryFill,
                shape: const CircleBorder(
                  side: BorderSide(color: AppColors.white, width: 3),
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _onPickImage,
                  child: SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Symbols.photo_camera_rounded,
                      size: 20,
                      color: AppColors.white,
                      semanticLabel: 'profile.cambiarFotoPerfil'.tr,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// URL, base64 o data URL (ver [AppImages]).
  static ImageProvider? _imageProviderFromString(String value) => AppImages.provider(value);

  static String _initials(UserSession s) {
    final parts = s.fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first
        .substring(0, parts.first.length.clamp(0, 2))
        .toUpperCase();
  }

  /// Tarjeta de sección del formulario.
  Widget _section({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s16, AppSpace.s16, AppSpace.s16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Icon(icon, size: 17, color: AppColors.primary),
            ),
            const SizedBox(width: AppSpace.s8),
            Text(title,
                style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          ]),
          const SizedBox(height: AppSpace.s16),
          ...children,
        ],
      ),
    );
  }

  Widget _header(UserSession? session) {
    final name = '${_firstNameCtrl.text} ${_lastNameCtrl.text}'.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s20, AppSpace.s20, AppSpace.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadow.glow(AppColors.headerGradientTop),
      ),
      child: Column(
        children: [
          _buildAvatar(session),
          const SizedBox(height: AppSpace.s12),
          Text(
            name.isEmpty ? 'nu.tuPerfil'.tr : name,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpace.s8),
          TextButton.icon(
            onPressed: _loading ? null : _onPickImage,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.white,
              backgroundColor: AppColors.onColorOverlay,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              textStyle: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Symbols.image_rounded, size: 18),
            label: Text(_pickedImage == null ? 'profile.cambiarFotoPerfil'.tr : 'editProfile.elegirOtraImagen'.tr),
          ),
          if (_pickedImage != null) ...[
            const SizedBox(height: AppSpace.s6),
            Text('editProfile.nuevaFotoGuardaTocar'.tr,
                style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.label)),
          ],
        ],
      ),
    );
  }

  /// Encabezado horizontal para pantallas grandes: foto, nombre y datos clave.
  Widget _headerWide(UserSession? session) {
    final name = '${_firstNameCtrl.text} ${_lastNameCtrl.text}'.trim();
    final chips = <(IconData, String)>[
      if ((session?.email ?? '').isNotEmpty) (Symbols.alternate_email_rounded, session!.email),
      if (_categoryValue.isNotEmpty) (Symbols.workspace_premium_rounded, _categoryValue.replaceAll(',', ' · ')),
      if ((session?.club ?? '').isNotEmpty) (Symbols.shield_rounded, session!.club!),
      if (_birthDate != null) (Symbols.cake_rounded, 'profile.anos'.trParams({'a': '${_years(_birthDate!)}'})),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s20, AppSpace.s24, AppSpace.s20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadow.glow(AppColors.headerGradientTop),
      ),
      child: Row(children: [
        _buildAvatar(session),
        const SizedBox(width: AppSpace.s20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              name.isEmpty ? 'nu.tuPerfil'.tr : name,
              style: const TextStyle(color: AppColors.white, fontSize: AppType.title, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpace.s4),
            Text('editProfile.mantenTusDatosDia'.tr,
                style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                for (final (icon, label) in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
                    decoration: BoxDecoration(
                      color: AppColors.onColorOverlay,
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: 15, color: AppColors.white),
                      const SizedBox(width: AppSpace.s6),
                      Text(label,
                          style: const TextStyle(color: AppColors.white, fontSize: AppType.label, fontWeight: FontWeight.w600)),
                    ]),
                  ),
              ]),
            ],
          ]),
        ),
        const SizedBox(width: AppSpace.s16),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          TextButton.icon(
            onPressed: _loading ? null : _onPickImage,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.white,
              backgroundColor: AppColors.onColorOverlay,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              textStyle: const TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.bodySm, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Symbols.image_rounded, size: 18),
            label: Text(_pickedImage == null ? 'profile.cambiarFotoPerfil'.tr : 'editProfile.elegirOtraImagen'.tr),
          ),
          if (_pickedImage != null) ...[
            const SizedBox(height: AppSpace.s6),
            Text('editProfile.guardaTocarGuardarCambios'.tr,
                style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.label)),
          ],
        ]),
      ]),
    );
  }

  Widget _saveBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: AppShadow.md,
      ),
      child: ResponsiveUtils.constrainedContainer(
        maxWidth: AppContentWidth.wide,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: AppButton.secondary(onPressed: _loading ? null : () => Navigator.of(context).pop(), child: Text('comun.cancelar'.tr)),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 48,
                child: AppButton.primary(onPressed: _loading ? null : _submit, icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.white),
                        )
                      : const Icon(Symbols.check_rounded, size: 20), child: Text(_loading ? 'Guardando...' : 'pf.guardarCambios'.tr)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>().session;
    final isAthlete = session?.isAthlete ?? false;

    return AppScaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: AppElevation.none,
        scrolledUnderElevation: 1,
        centerTitle: true,
        title: Text(
          'perfil.editar'.tr,
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm),
        ),
        leading: IconButton(tooltip: 'bn.volver'.tr,
          icon: Icon(Symbols.arrow_back_ios_new_rounded, color: AppColors.textSecondary, size: 18),
          onPressed: _loading ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          if (_loading) LinearProgressIndicator(minHeight: 2, color: AppColors.primary),
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: ResponsiveUtils.constrainedContainer(
                maxWidth: AppContentWidth.wide,
                child: LayoutBuilder(builder: (context, c) {
                  // Tablet y computador: foto a la izquierda y formulario a la derecha,
                  // con los campos cortos de a dos por fila.
                  final wide = c.maxWidth >= 760;
                  // Dos columnas de secciones desde 1100 px.
                  final twoColumns = c.maxWidth >= 1100;
                  Widget pair(List<Widget> a, List<Widget> b) => wide
                      ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: a)),
                          const SizedBox(width: AppSpace.s16),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: b)),
                        ])
                      : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...a, const SizedBox(height: AppSpace.s16), ...b]);
                  final personal = <Widget>[
                        // ── Datos personales ──
                        _section(
                          title: 'editProfile.datosPersonales'.tr,
                          icon: Symbols.person_outline_rounded,
                          children: [
                            pair([
                            _label('comp.nombre'.tr),
                            TextFormField(
                              controller: _firstNameCtrl,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: _decoration(hint: 'editProfile.tuNombre'.tr, prefixIcon: Symbols.person_outline_rounded),
                              validator: (v) => v == null || v.trim().isEmpty ? 'editProfile.introduceTuNombre'.tr : null,
                            ),
                            ], [
                            _label('editProfile.apellidos'.tr),
                            TextFormField(
                              controller: _lastNameCtrl,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: _decoration(hint: 'editProfile.tusApellidos'.tr, prefixIcon: Symbols.badge_rounded),
                              validator: (v) => v == null || v.trim().isEmpty ? 'editProfile.introduceTusApellidos'.tr : null,
                            ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('pf.tipoDocumento'.tr, required: false),
                              DropdownButtonFormField<String>(
                                initialValue: _documentType,
                                isExpanded: true,
                                decoration: _decoration(hint: 'editProfile.selecciona'.tr, prefixIcon: Symbols.badge_rounded),
                                items: [
                                  for (final e in _documentTypes.entries)
                                    DropdownMenuItem(value: e.key, child: Text('${e.key} · ${e.value}', overflow: TextOverflow.ellipsis)),
                                ],
                                onChanged: (v) => setState(() => _documentType = v),
                              ),
                            ], [
                              _label('pf.numeroDocumento'.tr),
                              TextFormField(
                                controller: _dniCtrl,
                                textInputAction: TextInputAction.next,
                                keyboardType: TextInputType.text,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-]')),
                                  LengthLimitingTextInputFormatter(20),
                                ],
                                decoration:
                                    _decoration(hint: 'pf.numeroDocumento'.tr, prefixIcon: Symbols.credit_card_rounded),
                                validator: (v) => v == null || v.trim().isEmpty ? 'editProfile.introduceTuDocumento'.tr : null,
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('editProfile.fechaNacimiento'.tr, required: false),
                              _dateField(
                                value: _birthDate,
                                hint: 'editProfile.ddMmAaaa'.tr,
                                icon: Symbols.cake_rounded,
                                first: DateTime(1920),
                                last: DateTime.now().subtract(const Duration(days: 365 * 3)),
                                initial: DateTime(DateTime.now().year - 20),
                                suffix: _birthDate == null ? null : 'profile.anos'.trParams({'a': '${_years(_birthDate!)}'}),
                                onPicked: (d) => setState(() => _birthDate = d),
                              ),
                            ], [
                              _label('editProfile.sexoRamaCompetencia'.tr, required: false),
                              _choices(
                                options: {'femenino': 'epf.femenino'.tr, 'masculino': 'epf.masculino'.tr},
                                value: _gender,
                                onChanged: (v) => setState(() => _gender = v),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            _label('editProfile.telefonoCelular'.tr, required: false),
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
                                LengthLimitingTextInputFormatter(30),
                              ],
                              decoration: _decoration(hint: 'editProfile.ej57300123'.tr, prefixIcon: Symbols.phone_iphone_rounded),
                            ),
                            // ── Tallas y medidas (implementación deportiva) ──
                            const SizedBox(height: AppSpace.s20),
                            Divider(height: 1, color: AppColors.border),
                            const SizedBox(height: AppSpace.s16),
                            Row(children: [
                              Icon(Symbols.checkroom_rounded, size: 18, color: AppColors.primary),
                              SizedBox(width: AppSpace.s8),
                              Text('editProfile.tallasMedidas'.tr,
                                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                            ]),
                            const SizedBox(height: AppSpace.s12),
                            pair([
                              _label('editProfile.estaturaCm'.tr, required: false),
                              TextFormField(
                                controller: _heightCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'editProfile.ej165'.tr, prefixIcon: Symbols.height_rounded),
                                validator: (v) {
                                  if ((v ?? '').trim().isEmpty) return null;
                                  final n = _parseNum(v!);
                                  return n == null || n < 50 || n > 250 ? 'editProfile.entre50250Cm'.tr : null;
                                },
                              ),
                            ], [
                              _label('editProfile.pesoKg'.tr, required: false),
                              TextFormField(
                                controller: _weightCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'editProfile.ej585'.tr, prefixIcon: Symbols.monitor_weight_rounded),
                                validator: (v) {
                                  if ((v ?? '').trim().isEmpty) return null;
                                  final n = _parseNum(v!);
                                  return n == null || n < 10 || n > 250 ? 'editProfile.entre10250Kg'.tr : null;
                                },
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('editProfile.camiseta'.tr, required: false),
                              _sizePicker(
                                value: _shirtSize,
                                icon: Symbols.checkroom_rounded,
                                onChanged: (v) => setState(() => _shirtSize = v),
                              ),
                            ], [
                              _label('editProfile.chaquetaSudadera'.tr, required: false),
                              _sizePicker(
                                value: _jacketSize,
                                icon: Symbols.dry_cleaning_rounded,
                                onChanged: (v) => setState(() => _jacketSize = v),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('editProfile.pantalon'.tr, required: false),
                              _sizePicker(
                                value: _pantsSize,
                                icon: Symbols.straighten_rounded,
                                onChanged: (v) => setState(() => _pantsSize = v),
                              ),
                            ], [
                              _label('editProfile.calzado'.tr, required: false),
                              TextFormField(
                                controller: _shoeCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                maxLength: 6,
                                decoration: _decoration(hint: 'editProfile.ej38405'.tr, prefixIcon: Symbols.directions_walk_rounded)
                                    .copyWith(counterText: ''),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            _label('bn.observaciones'.tr, required: false),
                            TextFormField(
                              controller: _sizeNotesCtrl,
                              maxLines: 2,
                              maxLength: 300,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: _decoration(
                                hint: 'editProfile.ejSillaRuedasProtesis'.tr,
                                prefixIcon: Symbols.notes_rounded,
                              ),
                            ),
                            Text(
                              'editProfile.usanParaDotacionUniformes'.tr,
                              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                  ];
                  final others = <Widget>[
                        // ── Contacto y ubicación ──
                        _section(
                          title: 'editProfile.contactoUbicacion'.tr,
                          icon: Symbols.contact_mail_rounded,
                          children: [
                            _label('editProfile.correoElectronico'.tr),
                            TextFormField(
                              controller: _emailCtrl,
                              textInputAction: TextInputAction.next,
                              keyboardType: TextInputType.emailAddress,
                              decoration:
                                  _decoration(hint: 'nombre@correo.com', prefixIcon: Symbols.mail_outline_rounded),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'editProfile.introduceTuCorreo'.tr;
                                final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                                return ok ? null : 'editProfile.correoNoValido'.tr;
                              },
                            ),
                            const SizedBox(height: AppSpace.s16),
                            _label('editProfile.ubicacion'.tr, required: false),
                            // País (ISO 3166-1) → departamento (ISO 3166-2) → municipio (DIVIPOLA).
                            LocationPicker(
                              initial: _location.isEmpty && _countryCtrl.text.trim().isNotEmpty
                                  ? GeoLocation(countryName: _countryCtrl.text.trim())
                                  : _location,
                              rowBreakpoint: 560,
                              decoration: (label, icon, {hint}) =>
                                  _decoration(hint: hint ?? label, prefixIcon: icon).copyWith(labelText: label),
                              onChanged: (v) => setState(() => _location = v),
                            ),
                            if (_location.isEmpty && _countryCtrl.text.trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: AppSpace.s6),
                                child: Text(
                                  'editProfile.teniasEligePaisLista'.trParams({'a': '${_countryCtrl.text.trim()}'}),
                                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                                ),
                              ),
                            const SizedBox(height: AppSpace.s16),
                            _label('tablero.direccion'.tr, required: false),
                            TextFormField(
                              controller: _addressCtrl,
                              textInputAction: isAthlete ? TextInputAction.next : TextInputAction.done,
                              textCapitalization: TextCapitalization.sentences,
                              decoration:
                                  _decoration(hint: 'editProfile.calleNumeroBarrio'.tr, prefixIcon: Symbols.location_on_rounded),
                            ),
                          ],
                        ),

                        // ── Contacto de emergencia ──
                        const SizedBox(height: AppSpace.s16),
                        _section(
                          title: 'editProfile.contactoEmergencia'.tr,
                          icon: Symbols.health_and_safety_rounded,
                          children: [
                            pair([
                              _label('comp.nombre'.tr, required: false),
                              TextFormField(
                                controller: _emergencyNameCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'editProfile.quienRespondePorTi'.tr, prefixIcon: Symbols.person_pin_rounded),
                              ),
                            ], [
                              _label('pf.telefono'.tr, required: false),
                              TextFormField(
                                controller: _emergencyPhoneCtrl,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
                                  LengthLimitingTextInputFormatter(30),
                                ],
                                decoration: _decoration(hint: 'editProfile.numeroContacto'.tr, prefixIcon: Symbols.call_rounded),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s8),
                            Text(
                              'editProfile.soloLoVenTus'.tr,
                              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                            ),
                          ],
                        ),

                        // ── Perfil deportivo ──
                        const SizedBox(height: AppSpace.s16),
                        _section(
                          title: 'editProfile.perfilDeportivo'.tr,
                          icon: Symbols.emoji_events_rounded,
                          children: [
                            pair([
                              _label(isAthlete ? 'editProfile.inicioBoccia'.tr : 'editProfile.inicioComoEntrenadorBoccia'.tr, required: false),
                              _dateField(
                                value: _sportStart,
                                hint: 'editProfile.ddMmAaaa'.tr,
                                icon: Symbols.flag_rounded,
                                first: _birthDate ?? DateTime(1950),
                                last: DateTime.now(),
                                initial: _sportStart ?? DateTime(DateTime.now().year - 1),
                                suffix: _sportStart == null ? null : _yearsLabel(_years(_sportStart!)),
                                onPicked: (d) => setState(() => _sportStart = d),
                              ),
                            ], [
                              _label('editProfile.clubLiga'.tr, required: false),
                              TextFormField(
                                controller: _clubCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'editProfile.ejLigaBocciaCordoba'.tr, prefixIcon: Symbols.shield_rounded),
                              ),
                            ]),
                            if (!isAthlete) ...[
                              const SizedBox(height: AppSpace.s16),
                              _label('editProfile.categoriasEntrenas'.tr, required: false),
                              Wrap(
                                spacing: AppSpace.s8,
                                runSpacing: AppSpace.s8,
                                children: [
                                  for (final c in _allCategories)
                                    FilterChip(
                                      label: Text(c),
                                      selected: _coachCategories.contains(c),
                                      showCheckmark: true,
                                      checkmarkColor: AppColors.white,
                                      selectedColor: AppColors.primaryFill,
                                      backgroundColor: AppColors.surface,
                                      side: BorderSide(
                                          color: _coachCategories.contains(c) ? AppColors.primary : AppColors.borderStrong),
                                      labelStyle: TextStyle(
                                        color: _coachCategories.contains(c) ? AppColors.white : AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      onSelected: (v) => setState(() => v ? _coachCategories.add(c) : _coachCategories.remove(c)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: AppSpace.s8),
                              Text(
                                'editProfile.eligeVariasMuestranTu'.tr,
                                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                              ),
                            ],
                            if (isAthlete) ...[
                              const SizedBox(height: AppSpace.s16),
                              _label('editProfile.categoria'.tr, required: false),
                              _choices(
                                options: const {'BC1': 'BC1', 'BC2': 'BC2', 'BC3': 'BC3', 'BC4': 'BC4'},
                                value: _categoryCtrl.text.trim().toUpperCase(),
                                onChanged: (v) => setState(() => _categoryCtrl.text = v ?? ''),
                              ),
                              const SizedBox(height: AppSpace.s16),
                              _label('editProfile.manoConLanza'.tr, required: false),
                              _choices(
                                options: {'derecha': 'eh.derecha'.tr, 'izquierda': 'eh.izquierda'.tr, 'ambas': 'eh.ambas'.tr},
                                value: _hand,
                                onChanged: (v) => setState(() => _hand = v),
                              ),
                              const SizedBox(height: AppSpace.s16),
                              _label(
                                  _categoryCtrl.text.trim().toUpperCase() == 'BC3'
                                      ? 'editProfile.asistenteCanaleta'.tr
                                      : 'editProfile.asistenteDeportivo'.tr,
                                  required: false),
                              TextFormField(
                                controller: _assistantCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                decoration: _decoration(
                                  hint: 'editProfile.nombreAsistenteBc1Bc3'.tr,
                                  prefixIcon: Symbols.accessibility_new_rounded,
                                ),
                              ),
                              const SizedBox(height: AppSpace.s8),
                              Text(
                                'editProfile.tuEntrenadorUsaEstos'.tr,
                                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                              ),
                            ],
                          ],
                        ),
                  ];
                  final footer = <Widget>[
                        if (_errorMessage != null) ...[
                          const SizedBox(height: AppSpace.s16),
                          _errorBanner(_errorMessage!),
                        ],
                        const SizedBox(height: AppSpace.s16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Symbols.shield_rounded, size: 14, color: AppColors.iconMuted),
                            SizedBox(width: AppSpace.s6),
                            Flexible(
                              child: Text(
                                'editProfile.tuInformacionViajaCifrada'.tr,
                                style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
                              ),
                            ),
                          ],
                        ),
                  ];
                  final pad = wide ? 24.0 : 16.0;
                  Widget column(List<Widget> children) =>
                      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
                  final Widget body;
                  if (twoColumns) {
                    // Pantalla grande: encabezado horizontal arriba y el formulario en dos columnas
                    // (datos personales y tallas | contacto, emergencia y perfil deportivo).
                    body = column([
                      _headerWide(session),
                      const SizedBox(height: AppSpace.s20),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: column(personal)),
                        const SizedBox(width: AppSpace.s20),
                        Expanded(child: column(others)),
                      ]),
                      ...footer,
                    ]);
                  } else if (wide) {
                    body = column([
                      _headerWide(session),
                      const SizedBox(height: AppSpace.s20),
                      ...personal,
                      const SizedBox(height: AppSpace.s16),
                      ...others,
                      ...footer,
                    ]);
                  } else {
                    body = column([
                      _header(session),
                      const SizedBox(height: AppSpace.s20),
                      ...personal,
                      const SizedBox(height: AppSpace.s16),
                      ...others,
                      ...footer,
                    ]);
                  }
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(pad, pad, pad, AppSpace.s24),
                    child: Form(key: _formKey, child: body),
                  );
                }),
              ),
            ),
          ),
          _saveBar(),
        ],
      ),
    );
  }
}
