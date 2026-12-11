import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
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

  static const _documentTypes = {
    'CC': 'Cédula de ciudadanía',
    'TI': 'Tarjeta de identidad',
    'CE': 'Cédula de extranjería',
    'PA': 'Pasaporte',
    'RC': 'Registro civil',
    'PPT': 'Permiso de protección temporal',
    'OTRO': 'Otro',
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
        AppNotice.snackBar('La imagen es demasiado grande (máx. 5 MB).', type: NoticeType.error),
      );
      return;
    }

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        AppNotice.snackBar('No se pudo leer la imagen seleccionada.', type: NoticeType.error),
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
          _errorMessage = 'Sesión no encontrada. Inicia sesión de nuevo.');
      return;
    }

    String? imageBase64;
    if (_pickedImage != null) {
      try {
        final bytes = _pickedBytes ?? await _pickedImage!.readAsBytes();
        imageBase64 = base64Encode(bytes);
      } catch (_) {
        setState(() =>
            _errorMessage = 'No se pudo procesar la imagen seleccionada.');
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
        AppNotice.snackBar('Perfil actualizado correctamente', type: NoticeType.success),
      );
      Navigator.of(context).pop(true);
    } else {
      setState(() => _errorMessage =
          result['message'] as String? ?? 'No se pudo actualizar el perfil.');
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
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.borderStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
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

  static String _yearsLabel(int y) => y == 0 ? 'menos de un año' : (y == 1 ? '1 año' : '$y años');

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
      borderRadius: BorderRadius.circular(12),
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
              ? Icon(Icons.calendar_month_outlined, size: 20, color: AppColors.iconMuted)
              : IconButton(
                  tooltip: 'Quitar',
                  icon: const Icon(Icons.close_rounded, size: 18),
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
      decoration: _decoration(hint: 'Talla', prefixIcon: icon),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Sin definir')),
        for (final s in options)
          DropdownMenuItem<String?>(
            value: s,
            child: Text(int.tryParse(s) != null ? '$s (infantil)' : s),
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
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.error.withAlpha((0.35 * 255).round()),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded,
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
                boxShadow: [
                  BoxShadow(
                    color: const Color.fromRGBO(0, 0, 0, 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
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
                    child: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.white,
                      semanticLabel: 'Quitar foto elegida',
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
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.photo_camera_rounded,
                      size: 20,
                      color: AppColors.white,
                      semanticLabel: 'Cambiar foto de perfil',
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
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: AppColors.primary10, borderRadius: BorderRadius.circular(9)),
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
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.headerGradientTop.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildAvatar(session),
          const SizedBox(height: AppSpace.s12),
          Text(
            name.isEmpty ? 'Tu perfil' : name,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.white, fontSize: AppType.titleSm, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppSpace.s8),
          TextButton.icon(
            onPressed: _loading ? null : _onPickImage,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.white,
              backgroundColor: AppColors.onColorOverlay,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              textStyle: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: Text(_pickedImage == null ? 'Cambiar foto de perfil' : 'Elegir otra imagen'),
          ),
          if (_pickedImage != null) ...[
            const SizedBox(height: AppSpace.s6),
            Text('La nueva foto se guarda al tocar "Guardar cambios".',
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
      if ((session?.email ?? '').isNotEmpty) (Icons.alternate_email_rounded, session!.email),
      if (_categoryValue.isNotEmpty) (Icons.workspace_premium_outlined, _categoryValue.replaceAll(',', ' · ')),
      if ((session?.club ?? '').isNotEmpty) (Icons.shield_outlined, session!.club!),
      if (_birthDate != null) (Icons.cake_outlined, '${_years(_birthDate!)} años'),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s20, AppSpace.s24, AppSpace.s20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.headerGradientTop, AppColors.headerGradientBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.headerGradientTop.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(children: [
        _buildAvatar(session),
        const SizedBox(width: AppSpace.s20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              name.isEmpty ? 'Tu perfil' : name,
              style: const TextStyle(color: AppColors.white, fontSize: AppType.title, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: AppSpace.s4),
            Text('Mantén tus datos al día: tus entrenadores los usan para planificar y para la dotación.',
                style: TextStyle(color: AppColors.onColorMuted, fontSize: AppType.bodySm)),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              Wrap(spacing: AppSpace.s8, runSpacing: AppSpace.s8, children: [
                for (final (icon, label) in chips)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s6),
                    decoration: BoxDecoration(
                      color: AppColors.onColorOverlay,
                      borderRadius: BorderRadius.circular(20),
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
              textStyle: const TextStyle(fontSize: AppType.bodySm, fontWeight: FontWeight.w600),
            ),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: Text(_pickedImage == null ? 'Cambiar foto de perfil' : 'Elegir otra imagen'),
          ),
          if (_pickedImage != null) ...[
            const SizedBox(height: AppSpace.s6),
            Text('Se guarda al tocar "Guardar cambios".',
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
        boxShadow: [BoxShadow(color: Color.fromRGBO(0, 0, 0, 0.08), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: ResponsiveUtils.constrainedContainer(
        maxWidth: AppContentWidth.wide,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _loading ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(color: AppColors.primary30, width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700),
                  ),
                  child: const Text('Cancelar'),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _loading ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryFill,
                    disabledBackgroundColor: AppColors.actionPrimaryDisabled,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: AppType.body, fontWeight: FontWeight.w700),
                  ),
                  icon: _loading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2.2, color: AppColors.white),
                        )
                      : const Icon(Icons.check_rounded, size: 20),
                  label: Text(_loading ? 'Guardando...' : 'Guardar cambios'),
                ),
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
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: true,
        title: Text(
          'Editar perfil',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: AppType.titleSm),
        ),
        leading: IconButton(tooltip: 'Volver',
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textSecondary, size: 18),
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
                          title: 'Datos personales',
                          icon: Icons.person_outline_rounded,
                          children: [
                            pair([
                            _label('Nombre'),
                            TextFormField(
                              controller: _firstNameCtrl,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: _decoration(hint: 'Tu nombre', prefixIcon: Icons.person_outline_rounded),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Introduce tu nombre' : null,
                            ),
                            ], [
                            _label('Apellidos'),
                            TextFormField(
                              controller: _lastNameCtrl,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              onChanged: (_) => setState(() {}),
                              decoration: _decoration(hint: 'Tus apellidos', prefixIcon: Icons.badge_outlined),
                              validator: (v) => v == null || v.trim().isEmpty ? 'Introduce tus apellidos' : null,
                            ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('Tipo de documento', required: false),
                              DropdownButtonFormField<String>(
                                initialValue: _documentType,
                                isExpanded: true,
                                decoration: _decoration(hint: 'Selecciona', prefixIcon: Icons.badge_outlined),
                                items: [
                                  for (final e in _documentTypes.entries)
                                    DropdownMenuItem(value: e.key, child: Text('${e.key} · ${e.value}', overflow: TextOverflow.ellipsis)),
                                ],
                                onChanged: (v) => setState(() => _documentType = v),
                              ),
                            ], [
                              _label('Número de documento'),
                              TextFormField(
                                controller: _dniCtrl,
                                textInputAction: TextInputAction.next,
                                keyboardType: TextInputType.text,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\-]')),
                                  LengthLimitingTextInputFormatter(20),
                                ],
                                decoration:
                                    _decoration(hint: 'Número de documento', prefixIcon: Icons.credit_card_outlined),
                                validator: (v) => v == null || v.trim().isEmpty ? 'Introduce tu documento' : null,
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('Fecha de nacimiento', required: false),
                              _dateField(
                                value: _birthDate,
                                hint: 'dd/mm/aaaa',
                                icon: Icons.cake_outlined,
                                first: DateTime(1920),
                                last: DateTime.now().subtract(const Duration(days: 365 * 3)),
                                initial: DateTime(DateTime.now().year - 20),
                                suffix: _birthDate == null ? null : '${_years(_birthDate!)} años',
                                onPicked: (d) => setState(() => _birthDate = d),
                              ),
                            ], [
                              _label('Sexo (rama de competencia)', required: false),
                              _choices(
                                options: const {'femenino': 'Femenino', 'masculino': 'Masculino'},
                                value: _gender,
                                onChanged: (v) => setState(() => _gender = v),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            _label('Teléfono celular', required: false),
                            TextFormField(
                              controller: _phoneCtrl,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
                                LengthLimitingTextInputFormatter(30),
                              ],
                              decoration: _decoration(hint: 'Ej. +57 300 123 4567', prefixIcon: Icons.phone_iphone_rounded),
                            ),
                            // ── Tallas y medidas (implementación deportiva) ──
                            const SizedBox(height: AppSpace.s20),
                            Divider(height: 1, color: AppColors.border),
                            const SizedBox(height: AppSpace.s16),
                            Row(children: [
                              Icon(Icons.checkroom_outlined, size: 18, color: AppColors.primary),
                              SizedBox(width: AppSpace.s8),
                              Text('Tallas y medidas',
                                  style: TextStyle(fontSize: AppType.body, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                            ]),
                            const SizedBox(height: AppSpace.s12),
                            pair([
                              _label('Estatura (cm)', required: false),
                              TextFormField(
                                controller: _heightCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'Ej. 165', prefixIcon: Icons.height_rounded),
                                validator: (v) {
                                  if ((v ?? '').trim().isEmpty) return null;
                                  final n = _parseNum(v!);
                                  return n == null || n < 50 || n > 250 ? 'Entre 50 y 250 cm' : null;
                                },
                              ),
                            ], [
                              _label('Peso (kg)', required: false),
                              TextFormField(
                                controller: _weightCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'Ej. 58.5', prefixIcon: Icons.monitor_weight_outlined),
                                validator: (v) {
                                  if ((v ?? '').trim().isEmpty) return null;
                                  final n = _parseNum(v!);
                                  return n == null || n < 10 || n > 250 ? 'Entre 10 y 250 kg' : null;
                                },
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('Camiseta', required: false),
                              _sizePicker(
                                value: _shirtSize,
                                icon: Icons.checkroom_outlined,
                                onChanged: (v) => setState(() => _shirtSize = v),
                              ),
                            ], [
                              _label('Chaqueta o sudadera', required: false),
                              _sizePicker(
                                value: _jacketSize,
                                icon: Icons.dry_cleaning_outlined,
                                onChanged: (v) => setState(() => _jacketSize = v),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            pair([
                              _label('Pantalón', required: false),
                              _sizePicker(
                                value: _pantsSize,
                                icon: Icons.straighten_rounded,
                                onChanged: (v) => setState(() => _pantsSize = v),
                              ),
                            ], [
                              _label('Calzado', required: false),
                              TextFormField(
                                controller: _shoeCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                textInputAction: TextInputAction.next,
                                maxLength: 6,
                                decoration: _decoration(hint: 'Ej. 38 o 40.5', prefixIcon: Icons.directions_walk_rounded)
                                    .copyWith(counterText: ''),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s16),
                            _label('Observaciones', required: false),
                            TextFormField(
                              controller: _sizeNotesCtrl,
                              maxLines: 2,
                              maxLength: 300,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: _decoration(
                                hint: 'Ej. silla de ruedas, prótesis, pantalón con corte especial',
                                prefixIcon: Icons.notes_rounded,
                              ),
                            ),
                            Text(
                              'Se usan para la dotación de uniformes e implementación deportiva del equipo.',
                              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                  ];
                  final others = <Widget>[
                        // ── Contacto y ubicación ──
                        _section(
                          title: 'Contacto y ubicación',
                          icon: Icons.contact_mail_outlined,
                          children: [
                            _label('Correo electrónico'),
                            TextFormField(
                              controller: _emailCtrl,
                              textInputAction: TextInputAction.next,
                              keyboardType: TextInputType.emailAddress,
                              decoration:
                                  _decoration(hint: 'nombre@correo.com', prefixIcon: Icons.mail_outline_rounded),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) return 'Introduce tu correo';
                                final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
                                return ok ? null : 'Correo no válido';
                              },
                            ),
                            const SizedBox(height: AppSpace.s16),
                            _label('Ubicación', required: false),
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
                                  'Tenías "${_countryCtrl.text.trim()}". Elige el país de la lista para completarlo.',
                                  style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                                ),
                              ),
                            const SizedBox(height: AppSpace.s16),
                            _label('Dirección', required: false),
                            TextFormField(
                              controller: _addressCtrl,
                              textInputAction: isAthlete ? TextInputAction.next : TextInputAction.done,
                              textCapitalization: TextCapitalization.sentences,
                              decoration:
                                  _decoration(hint: 'Calle, número y barrio', prefixIcon: Icons.location_on_outlined),
                            ),
                          ],
                        ),

                        // ── Contacto de emergencia ──
                        const SizedBox(height: AppSpace.s16),
                        _section(
                          title: 'Contacto de emergencia',
                          icon: Icons.health_and_safety_outlined,
                          children: [
                            pair([
                              _label('Nombre', required: false),
                              TextFormField(
                                controller: _emergencyNameCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'Quién responde por ti', prefixIcon: Icons.person_pin_outlined),
                              ),
                            ], [
                              _label('Teléfono', required: false),
                              TextFormField(
                                controller: _emergencyPhoneCtrl,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.next,
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s()-]')),
                                  LengthLimitingTextInputFormatter(30),
                                ],
                                decoration: _decoration(hint: 'Número de contacto', prefixIcon: Icons.call_outlined),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.s8),
                            Text(
                              'Solo lo ven tus entrenadores, para avisar en caso de emergencia en entrenamientos o competencias.',
                              style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                            ),
                          ],
                        ),

                        // ── Perfil deportivo ──
                        const SizedBox(height: AppSpace.s16),
                        _section(
                          title: 'Perfil deportivo',
                          icon: Icons.emoji_events_outlined,
                          children: [
                            pair([
                              _label(isAthlete ? 'Inicio en la boccia' : 'Inicio como entrenador de boccia', required: false),
                              _dateField(
                                value: _sportStart,
                                hint: 'dd/mm/aaaa',
                                icon: Icons.flag_outlined,
                                first: _birthDate ?? DateTime(1950),
                                last: DateTime.now(),
                                initial: _sportStart ?? DateTime(DateTime.now().year - 1),
                                suffix: _sportStart == null ? null : _yearsLabel(_years(_sportStart!)),
                                onPicked: (d) => setState(() => _sportStart = d),
                              ),
                            ], [
                              _label('Club o liga', required: false),
                              TextFormField(
                                controller: _clubCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: _decoration(hint: 'Ej. Liga de Boccia de Córdoba', prefixIcon: Icons.shield_outlined),
                              ),
                            ]),
                            if (!isAthlete) ...[
                              const SizedBox(height: AppSpace.s16),
                              _label('Categorías que entrenas', required: false),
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
                                'Elige una o varias. Se muestran en tu perfil y ayudan a organizar tus equipos.',
                                style: TextStyle(fontSize: AppType.label, color: AppColors.textSecondary),
                              ),
                            ],
                            if (isAthlete) ...[
                              const SizedBox(height: AppSpace.s16),
                              _label('Categoría', required: false),
                              _choices(
                                options: const {'BC1': 'BC1', 'BC2': 'BC2', 'BC3': 'BC3', 'BC4': 'BC4'},
                                value: _categoryCtrl.text.trim().toUpperCase(),
                                onChanged: (v) => setState(() => _categoryCtrl.text = v ?? ''),
                              ),
                              const SizedBox(height: AppSpace.s16),
                              _label('Mano con la que lanza', required: false),
                              _choices(
                                options: const {'derecha': 'Derecha', 'izquierda': 'Izquierda', 'ambas': 'Ambas'},
                                value: _hand,
                                onChanged: (v) => setState(() => _hand = v),
                              ),
                              const SizedBox(height: AppSpace.s16),
                              _label(
                                  _categoryCtrl.text.trim().toUpperCase() == 'BC3'
                                      ? 'Asistente de canaleta'
                                      : 'Asistente deportivo',
                                  required: false),
                              TextFormField(
                                controller: _assistantCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                decoration: _decoration(
                                  hint: 'Nombre del asistente (BC1 y BC3)',
                                  prefixIcon: Icons.accessibility_new_rounded,
                                ),
                              ),
                              const SizedBox(height: AppSpace.s8),
                              Text(
                                'Tu entrenador usa estos datos para organizar evaluaciones, entrenamientos y estadísticas.',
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
                            Icon(Icons.shield_outlined, size: 14, color: AppColors.iconMuted),
                            SizedBox(width: AppSpace.s6),
                            Flexible(
                              child: Text(
                                'Tu información viaja cifrada de forma segura.',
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
