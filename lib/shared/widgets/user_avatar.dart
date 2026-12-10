import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/constants/app_config.dart';
import '../../core/theme/app_colors.dart';

/// Convierte la imagen que guarda la API en un [ImageProvider].
///
/// La foto de perfil (y a veces el logo de un equipo) puede llegar como:
/// - URL `http(s)://...`
/// - ruta relativa del servidor (`/uploads/...`)
/// - `data:image/png;base64,...`
/// - base64 "puro" (así la guarda `PUT /api/v1/me/photo` en `User.Image`).
///
/// Los proveedores se guardan en caché por valor: así no se decodifica el
/// base64 en cada `build` y la foto no parpadea al redibujar (menú,
/// barra superior, listas).
abstract final class AppImages {
  static const int _maxCache = 60;
  static final LinkedHashMap<String, ImageProvider?> _cache = LinkedHashMap();

  /// `true` si hay algo que intentar mostrar.
  static bool hasImage(String? value) => value != null && value.trim().isNotEmpty;

  static ImageProvider? provider(String? value) {
    if (!hasImage(value)) return null;
    final key = value!.trim();
    if (_cache.containsKey(key)) {
      // LRU: lo mueve al final.
      final hit = _cache.remove(key);
      _cache[key] = hit;
      return hit;
    }
    final created = _create(key);
    _cache[key] = created;
    if (_cache.length > _maxCache) _cache.remove(_cache.keys.first);
    return created;
  }

  static ImageProvider? _create(String value) {
    final lower = value.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return NetworkImage(value);
    }
    if (_isServerPath(value)) {
      // Ruta relativa del servidor: AppConfig.baseUrl termina en /api.
      final base = AppConfig.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
      return NetworkImage('$base$value');
    }
    try {
      var data = value;
      final comma = data.indexOf(',');
      if (lower.startsWith('data:') && comma > 0) data = data.substring(comma + 1);
      data = data.replaceAll(RegExp(r'\s'), '');
      if (data.isEmpty) return null;
      return MemoryImage(base64Decode(base64.normalize(data)));
    } catch (_) {
      return null;
    }
  }

  /// Firma base64 de formatos de imagen comunes. Ojo: un JPEG en base64
  /// empieza por "/9j/", que parece una ruta; nunca debe pedirse como URL
  /// (una URL de megas rompe la conexión HTTP/2 y con ella todas las
  /// peticiones a la API que van por ese mismo canal).
  static final RegExp _base64Signature = RegExp(r'^(/9j/|iVBOR|UklGR|R0lGOD|Qk|PHN2|AAAA)');
  static final RegExp _base64Chars = RegExp(r'^[A-Za-z0-9+/=\s]+$');

  /// `true` solo para rutas cortas del servidor (`/uploads/foto.png`).
  static bool _isServerPath(String value) {
    if (!value.startsWith('/') || value.startsWith('//')) return false;
    if (value.length > 512) return false;
    if (_base64Signature.hasMatch(value)) return false;
    // Una ruta real tiene un nombre de archivo o varios segmentos legibles;
    // base64 largo sin punto ni guiones se trata como imagen embebida.
    return value.contains('.') || value.contains('-') || value.contains('_') || !_base64Chars.hasMatch(value);
  }

  /// Quita una imagen de la caché (p. ej. después de cambiarla).
  static void evict(String? value) {
    if (value != null) _cache.remove(value.trim());
  }
}

/// Iniciales (máx. 2 letras) de un nombre.
String initialsOf(String name, {int max = 2}) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1 || max == 1) {
    final p = parts.first;
    return p.substring(0, p.length < max ? p.length : max).toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

/// Avatar circular de un usuario: foto si la hay (URL o base64) y, si no
/// existe o no se puede cargar, sus iniciales.
class UserAvatar extends StatelessWidget {
  final String? image;
  final String name;
  final double radius;
  final Color backgroundColor;
  final Color foregroundColor;
  final double? fontSize;

  /// Borde blanco alrededor (para avatares sobre fondos de color).
  final double borderWidth;
  final Color borderColor;
  final int maxInitials;

  UserAvatar({
    super.key,
    required this.image,
    required this.name,
    this.radius = 20,
    Color? backgroundColor,
    Color? foregroundColor,
    this.fontSize,
    this.borderWidth = 0,
    Color? borderColor,
    this.maxInitials = 2,
  }) : backgroundColor = backgroundColor ?? AppColors.secondary, foregroundColor = foregroundColor ?? AppColors.onSecondary, borderColor = borderColor ?? AppColors.white;

  @override
  Widget build(BuildContext context) {
    final size = radius * 2;
    final provider = AppImages.provider(image);
    final initials = Container(
      width: size,
      height: size,
      color: backgroundColor,
      alignment: Alignment.center,
      child: Text(
        initialsOf(name, max: maxInitials),
        maxLines: 1,
        style: TextStyle(
          color: foregroundColor,
          fontWeight: FontWeight.bold,
          fontSize: fontSize ?? radius * 0.72,
        ),
      ),
    );

    final content = provider == null
        ? initials
        : Image(
            image: ResizeImage.resizeIfNeeded(
                (size * MediaQuery.devicePixelRatioOf(context)).round(), null, provider),
            width: size,
            height: size,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            frameBuilder: (context, child, frame, sync) =>
                sync || frame != null ? child : initials,
            errorBuilder: (_, __, ___) => initials,
          );

    return Container(
      width: size + borderWidth * 2,
      height: size + borderWidth * 2,
      padding: EdgeInsets.all(borderWidth),
      decoration: borderWidth > 0 ? BoxDecoration(shape: BoxShape.circle, color: borderColor) : null,
      child: ClipOval(child: content),
    );
  }
}

/// Imagen rectangular (logo de equipo, etc.) desde URL o base64, con
/// [fallback] si no hay imagen o falla la carga.
class AppImage extends StatelessWidget {
  final String? source;
  final double width;
  final double height;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final Widget fallback;
  final Widget? loading;
  final String? semanticLabel;

  const AppImage({
    super.key,
    required this.source,
    required this.width,
    required this.height,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.loading,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final provider = AppImages.provider(source);
    if (provider == null) return fallback;
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image(
        image: provider,
        width: width,
        height: height,
        fit: fit,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
        frameBuilder: (context, child, frame, sync) =>
            sync || frame != null ? child : (loading ?? fallback),
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
