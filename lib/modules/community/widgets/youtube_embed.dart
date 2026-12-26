import 'package:get/get.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

final _youTubePattern = RegExp(
  r'(?:https?:\/\/)?(?:www\.|m\.|music\.)?'
  r'(?:youtube\.com\/(?:watch\?(?:[^\s#]*&)?v=|shorts\/|embed\/|live\/|v\/)|youtu\.be\/|youtube-nocookie\.com\/embed\/)'
  r'([A-Za-z0-9_-]{11})',
  caseSensitive: false,
);

/// Ids de los videos de YouTube que aparecen en un texto (sin repetir, en orden).
List<String> youTubeIdsIn(String text) {
  final ids = <String>[];
  for (final m in _youTubePattern.allMatches(text)) {
    final id = m.group(1)!;
    if (!ids.contains(id)) ids.add(id);
  }
  return ids;
}

/// Quita del texto los enlaces de YouTube que ya se muestran como video.
String withoutYouTubeLinks(String text) => text
    .replaceAll(RegExp(r'(?:https?:\/\/)?(?:www\.|m\.|music\.)?(?:youtube\.com|youtu\.be|youtube-nocookie\.com)\/\S*', caseSensitive: false), '')
    .replaceAll(RegExp(r'[ \t]+\n'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

/// En estas plataformas el video se reproduce dentro de la app; en Windows y
/// Linux se abre en YouTube.
bool get _canPlayInline =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.android ||
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

/// Video que se está reproduciendo (solo uno a la vez en la comunidad).
final ValueNotifier<Object?> _playing = ValueNotifier<Object?>(null);

/// Video de YouTube dentro de una publicación: muestra la miniatura y, al
/// tocarla, lo reproduce ahí mismo sin salir de la app.
class YouTubeEmbed extends StatefulWidget {
  final String videoId;
  const YouTubeEmbed(this.videoId, {super.key});

  @override
  State<YouTubeEmbed> createState() => _YouTubeEmbedState();
}

class _YouTubeEmbedState extends State<YouTubeEmbed> {
  YoutubePlayerController? _controller;
  final Object _token = Object();

  String get _url => 'https://www.youtube.com/watch?v=${widget.videoId}';

  @override
  void initState() {
    super.initState();
    _playing.addListener(_onOtherPlaying);
  }

  @override
  void didUpdateWidget(covariant YouTubeEmbed oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoId != widget.videoId) _stop();
  }

  @override
  void dispose() {
    _playing.removeListener(_onOtherPlaying);
    if (_playing.value == _token) _playing.value = null;
    _controller?.close();
    super.dispose();
  }

  /// Si empieza otro video, este se pausa.
  void _onOtherPlaying() {
    if (_playing.value != _token && _controller != null) {
      _controller!.pauseVideo();
    }
  }

  void _stop() {
    _controller?.close();
    setState(() => _controller = null);
  }

  Future<void> _play() async {
    if (!_canPlayInline) {
      final ok = await launchUrl(Uri.parse(_url), mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        await Clipboard.setData(ClipboardData(text: _url));
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('youtubeEmbed.enlaceVideoCopiado'.tr)));
        }
      }
      return;
    }
    _playing.value = _token;
    setState(() {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: widget.videoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          showFullscreenButton: true,
          strictRelatedVideos: true,
          captionLanguage: 'es',
          interfaceLanguage: 'es',
          playsInline: true,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: controller != null
            ? ColoredBox(
                color: Colors.black,
                child: YoutubePlayer(controller: controller, aspectRatio: 16 / 9),
              )
            : _thumbnail(),
      ),
    );
  }

  Widget _thumbnail() => Material(
        color: Colors.black,
        child: InkWell(
          onTap: _play,
          child: Stack(fit: StackFit.expand, children: [
            Image.network(
              'https://img.youtube.com/vi/${widget.videoId}/hqdefault.jpg',
              semanticLabel: 'youtubeEmbed.reproducirVideo'.tr,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF1F2A33)),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x66000000)],
                ),
              ),
            ),
            Center(
              child: Container(
                width: 64,
                height: 44,
                decoration: BoxDecoration(color: const Color(0xFFFF0000), borderRadius: BorderRadius.circular(AppRadius.md)),
                child: const Icon(Symbols.play_arrow_rounded, color: Colors.white, size: 34),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 8,
              child: Row(children: [
                const Icon(Symbols.smart_display_rounded, color: Colors.white, size: 16),
                const SizedBox(width: AppSpace.s4),
                Text(
                  _canPlayInline ? 'youtubeEmbed.youtubeTocaParaReproducir'.tr : 'youtubeEmbed.youtubeAbreYoutube'.tr,
                  style: const TextStyle(color: Colors.white, fontSize: AppType.caption, fontWeight: FontWeight.w700),
                ),
              ]),
            ),
          ]),
        ),
      );
}

/// Aviso en el editor: el enlace se verá como video.
class YouTubeComposePreview extends StatelessWidget {
  final String videoId;
  final int extra;
  const YouTubeComposePreview(this.videoId, {super.key, this.extra = 0});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        YouTubeEmbed(videoId),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s6),
          child: Text(
            extra > 0
                ? (extra == 1 ? 'yt.mas1' : 'yt.masN').trParams({'a': '$extra'})
                : 'youtubeEmbed.enlaceVeraAsiPublicacion'.tr,
            style: TextStyle(fontSize: AppType.caption, color: AppColors.textSecondary),
          ),
        ),
      ]);
}
