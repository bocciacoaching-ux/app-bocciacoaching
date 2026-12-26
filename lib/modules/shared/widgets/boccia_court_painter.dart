import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'dart:math' as math;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimens.dart';

/// Diámetro oficial de una bola de boccia en metros.
const double kBocciaBallDiameterM = 0.086; // 8.6 cm
const double kBocciaBallRadiusM = kBocciaBallDiameterM / 2;

/// Resultado devuelto por el diálogo de la cancha de boccia.
class BocciaCourtResult {
  final Offset whiteBallPosition; // en metros (x = ancho 0-6, y = largo 0-12.5)
  final Offset colorBallPosition; // en metros
  final Offset launchPoint; // punto de lanzamiento en metros
  final double edgeToEdgeDistance; // distancia borde-a-borde entre bolas
  final double launchToJackDistance; // distancia del punto de lanzamiento al jack

  const BocciaCourtResult({
    required this.whiteBallPosition,
    required this.colorBallPosition,
    required this.launchPoint,
    required this.edgeToEdgeDistance,
    required this.launchToJackDistance,
  });
}

/// Tipo de punto de referencia seleccionado para mover.
enum _SelectedPoint { launch, white, color }

/// Widget interactivo — cancha de boccia vertical con zoom.
///
/// Orientación vertical (arriba → abajo):
///   Y=0..2.50    Cajas 1-6 (1m ancho × 2.50m alto)
///   Y=2.50→5.50  Zona V (punta central Y=4.0, esquinas Y=5.5)
///   Y=7.50       Cruz central
///   Y=12.50      Borde inferior
///
/// Parámetros de diagonal:
///   - Roja  → lanza desde Box 3 (X: 2-3m)
///   - Azul  → lanza desde Box 4 (X: 3-4m)
class BocciaCourtWidget extends StatefulWidget {
  final Offset? initialWhiteBall;
  final Offset? initialColorBall;
  final Offset? initialLaunchPoint;
  final Color teamBallColor;

  /// Número de box de lanzamiento (1-6). Box 3 para roja, Box 4 para azul.
  final int launchBox;

  final ValueChanged<BocciaCourtResult>? onResult;

  /// Pantallas anchas: cancha acostada ocupando el ancho, con los pasos arriba
  /// y las distancias abajo. Necesita alto acotado (se expande).
  final bool wideLayout;

  const BocciaCourtWidget({
    super.key,
    this.initialWhiteBall,
    this.initialColorBall,
    this.initialLaunchPoint,
    this.teamBallColor = Colors.red,
    this.launchBox = 3,
    this.onResult,
    this.wideLayout = false,
  });

  @override
  State<BocciaCourtWidget> createState() => _BocciaCourtWidgetState();
}

class _BocciaCourtWidgetState extends State<BocciaCourtWidget> with SingleTickerProviderStateMixin {
  static const double courtWidthM = 6.00;
  static const double courtLengthM = 12.50;
  static const double boxesHeightM = 2.50;
  static const double boxWidthM = 1.00;

  Offset? _whiteBall;
  Offset? _colorBall;
  Offset? _launchPoint;

  /// Punto seleccionado para mover (cuando _placingStep == 3).
  _SelectedPoint _selectedPoint = _SelectedPoint.white;

  // Estado de colocación secuencial
  // 0 = colocar launch, 1 = colocar white, 2 = colocar color, 3 = done
  int _placingStep = 0;

  // Zoom
  final TransformationController _transformController =
      TransformationController();

  // Zoom automático animado (al poner la blanca se acerca para colocar la de color).
  late final AnimationController _zoomAnim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450))
        ..addListener(() {
          final a = _zoomTween;
          if (a != null) _transformController.value = a.value;
        });
  Animation<Matrix4>? _zoomTween;

  void _animateTo(Matrix4 target) {
    _zoomTween = Matrix4Tween(begin: _transformController.value.clone(), end: target)
        .animate(CurvedAnimation(parent: _zoomAnim, curve: Curves.easeOutCubic));
    _zoomAnim.forward(from: 0);
  }

  /// Acerca la vista centrándola en [meters] (coordenadas de la cancha).
  void _zoomTo(Offset meters, Size courtSize, {double scale = 3.0}) {
    final px = meters.dx / courtWidthM * courtSize.width;
    final py = meters.dy / courtLengthM * courtSize.height;
    final tx = (courtSize.width / 2 - scale * px).clamp(courtSize.width - scale * courtSize.width, 0.0);
    final ty = (courtSize.height / 2 - scale * py).clamp(courtSize.height - scale * courtSize.height, 0.0);
    _animateTo(Matrix4.translationValues(tx, ty, 0).multiplied(Matrix4.diagonal3Values(scale, scale, 1)));
  }

  @override
  void initState() {
    super.initState();
    _launchPoint = widget.initialLaunchPoint;
    _whiteBall = widget.initialWhiteBall;
    _colorBall = widget.initialColorBall;

    // Si no hay launch point, poner uno por defecto en el centro del box
    // Los boxes se numeran de derecha (1) a izquierda (6):
    //   box 1 → columna 5 (más a la derecha), box 6 → columna 0 (más a la izquierda)
    if (_launchPoint == null) {
      final colIndex = 6 - widget.launchBox; // 0-indexed desde la izquierda
      _launchPoint = Offset(
        colIndex * boxWidthM + boxWidthM / 2, // centro X del box
        boxesHeightM - 0.30, // cerca del borde inferior del box
      );
    }

    // Determinar paso de colocación
    if (_whiteBall == null) {
      _placingStep = 1; // launch ya tiene default, colocar white
    } else if (_colorBall == null) {
      _placingStep = 2;
    } else {
      _placingStep = 3;
    }
  }

  @override
  void dispose() {
    _zoomAnim.dispose();
    _transformController.dispose();
    super.dispose();
  }

  /// Distancia centro-a-centro entre bolas.
  double get _centerDistance {
    if (_whiteBall == null || _colorBall == null) return 0.0;
    return _offsetDistance(_whiteBall!, _colorBall!);
  }

  /// Distancia borde-a-borde = centro-a-centro − diámetro de una bola.
  double get _edgeToEdgeDistance {
    final d = _centerDistance - kBocciaBallDiameterM;
    return d < 0 ? 0.0 : d;
  }

  /// Distancia del punto de lanzamiento al jack (bola blanca).
  double get _launchToJackDistance {
    if (_launchPoint == null || _whiteBall == null) return 0.0;
    return _offsetDistance(_launchPoint!, _whiteBall!);
  }

  double _offsetDistance(Offset a, Offset b) {
    final dx = a.dx - b.dx;
    final dy = a.dy - b.dy;
    return math.sqrt(dx * dx + dy * dy);
  }

  void _emitResult() {
    if (_whiteBall != null &&
        _colorBall != null &&
        _launchPoint != null &&
        widget.onResult != null) {
      widget.onResult!(BocciaCourtResult(
        whiteBallPosition: _whiteBall!,
        colorBallPosition: _colorBall!,
        launchPoint: _launchPoint!,
        edgeToEdgeDistance: _edgeToEdgeDistance,
        launchToJackDistance: _launchToJackDistance,
      ));
    }
  }

  Offset _pixelToMeters(Offset pixel, Size courtSize) {
    final x = (pixel.dx / courtSize.width) * courtWidthM;
    final y = (pixel.dy / courtSize.height) * courtLengthM;
    return Offset(x.clamp(0.0, courtWidthM), y.clamp(0.0, courtLengthM));
  }

  /// Convierte coordenadas locales del widget a coordenadas locales de la cancha
  /// (teniendo en cuenta la transformación del InteractiveViewer).
  Offset _toCourtLocal(Offset localPosition) {
    final matrix = Matrix4.inverted(_transformController.value);
    // Aplicar la transformación inversa manualmente
    final storage = matrix.storage;
    final x = storage[0] * localPosition.dx +
        storage[4] * localPosition.dy +
        storage[12];
    final y = storage[1] * localPosition.dx +
        storage[5] * localPosition.dy +
        storage[13];
    return Offset(x, y);
  }

  /// Mueve el punto seleccionado a la posición indicada en metros.
  void _moveSelectedPoint(Offset meters) {
    setState(() {
      switch (_selectedPoint) {
        case _SelectedPoint.white:
          _whiteBall = meters;
          break;
        case _SelectedPoint.color:
          _colorBall = meters;
          break;
        case _SelectedPoint.launch:
          final colIdx = 6 - widget.launchBox;
          final minX = colIdx * boxWidthM;
          final maxX = minX + boxWidthM;
          _launchPoint = Offset(
            meters.dx.clamp(minX, maxX),
            meters.dy.clamp(0, boxesHeightM),
          );
          break;
      }
    });
    _emitResult();
  }

  @override
  Widget build(BuildContext context) {
    final hasBalls = _whiteBall != null && _colorBall != null;

    // ── Pantalla ancha: la cancha horizontal es la protagonista ────
    if (widget.wideLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 5, child: _buildStatusBar()),
              const SizedBox(width: AppSpace.s12),
              Expanded(flex: 6, child: _buildSteps()),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                // Cancha acostada (12,5 × 6 m): ocupa todo el ancho posible.
                final w = math.min(c.maxWidth, c.maxHeight * courtLengthM / courtWidthM);
                return Center(
                  child: SizedBox(
                    width: w,
                    height: w * courtWidthM / courtLengthM,
                    child: _buildCourt(horizontal: true),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              Expanded(child: hasBalls ? _buildDistanceTiles(vertical: false) : _buildZoomHint()),
              const SizedBox(width: AppSpace.s8),
              _buildResetButton(),
            ],
          ),
        ],
      );
    }

    // ── Pantalla angosta: cancha vertical en una columna ──────────
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildStatusBar(),
        const SizedBox(height: AppSpace.s8),
        _buildSteps(),
        const SizedBox(height: AppSpace.s8),
        if (hasBalls) ...[
          _buildDistanceTiles(vertical: false),
          const SizedBox(height: AppSpace.s8),
        ],
        AspectRatio(
          aspectRatio: courtWidthM / courtLengthM,
          child: _buildCourt(horizontal: false),
        ),
        const SizedBox(height: AppSpace.s6),
        _buildZoomHint(),
        const SizedBox(height: AppSpace.s6),
        _buildResetButton(),
      ],
    );
  }

  /// Cancha interactiva (tocar para colocar / mover, pellizcar para zoom).
  /// [horizontal]: se dibuja acostada (boxes a la izquierda, 1 arriba y 6 abajo);
  /// RotatedBox gira también los toques, así que la lógica no cambia.
  Widget _buildCourt({required bool horizontal}) {
    final court = LayoutBuilder(
      builder: (context, constraints) {
        final courtSize = Size(constraints.maxWidth, constraints.maxHeight);
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.border),
            boxShadow: AppShadow.sm,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: GestureDetector(
              // El tap mueve el punto seleccionado, sin consumir pan/pinch
              onTapUp: (details) {
                final courtLocal = _toCourtLocal(details.localPosition);
                final meters = _pixelToMeters(courtLocal, courtSize);
                setState(() {
                  if (_placingStep == 0) {
                    final colIdx = 6 - widget.launchBox;
                    final minX = colIdx * boxWidthM;
                    final maxX = minX + boxWidthM;
                    _launchPoint = Offset(
                      meters.dx.clamp(minX, maxX),
                      meters.dy.clamp(0, boxesHeightM),
                    );
                    _placingStep = 1;
                  } else if (_placingStep == 1) {
                    _whiteBall = meters;
                    _placingStep = 2;
                    // Zoom automático sobre la blanca para colocar la de color.
                    _zoomTo(meters, courtSize);
                  } else if (_placingStep == 2) {
                    _colorBall = meters;
                    _placingStep = 3;
                  } else {
                    _moveSelectedPoint(meters);
                  }
                });
                _emitResult();
              },
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: 1.0,
                maxScale: 8.0,
                panEnabled: true,
                scaleEnabled: true,
                boundaryMargin: const EdgeInsets.all(AppSpace.s40),
                child: ValueListenableBuilder<Matrix4>(
                  valueListenable: _transformController,
                  builder: (context, m, _) => CustomPaint(
                  size: courtSize,
                  painter: _BocciaCourtPainter(
                    zoom: m.getMaxScaleOnAxis(),
                    whiteBall: _whiteBall,
                    colorBall: _colorBall,
                    launchPoint: _launchPoint,
                    teamBallColor: widget.teamBallColor,
                    courtSize: courtSize,
                    highlightBox: widget.launchBox,
                    selectedPoint: _placingStep == 3 ? _selectedPoint : null,
                    edgeToEdgeDistance:
                        (_whiteBall != null && _colorBall != null) ? _edgeToEdgeDistance : null,
                    launchToJackDistance:
                        (_whiteBall != null && _launchPoint != null) ? _launchToJackDistance : null,
                    uprightTurn: horizontal ? math.pi / 2 : 0,
                  ),
                ),
                ),
              ),
            ),
          ),
        );
      },
    );
    final view = horizontal ? RotatedBox(quarterTurns: 3, child: court) : court;
    return Stack(
      children: [
        Positioned.fill(child: view),
        // Botón para volver a ver toda la cancha cuando hay zoom.
        Positioned(
          right: 10,
          top: 10,
          child: ValueListenableBuilder<Matrix4>(
            valueListenable: _transformController,
            builder: (context, m, _) {
              if (m.getMaxScaleOnAxis() <= 1.05) return const SizedBox.shrink();
              return Material(
                color: AppColors.surface,
                elevation: AppElevation.md,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => _animateTo(Matrix4.identity()),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Symbols.zoom_out_map_rounded, size: 16, color: AppColors.primary),
                        SizedBox(width: AppSpace.s6),
                        Text('bocciaCourtPainter.verTodaCancha'.tr,
                            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: FontWeight.w700, color: AppColors.primary)),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildZoomHint() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Symbols.pinch_rounded, size: 15, color: AppColors.iconMuted),
          SizedBox(width: AppSpace.s4),
          Flexible(
            child: Text(
              'bocciaCourtPainter.pellizcaParaHacerZoom'.tr,
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary),
            ),
          ),
        ],
      );

  Widget _buildResetButton() {
    if (_whiteBall == null && _colorBall == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.center,
      child: TextButton.icon(
        onPressed: _resetAll,
        icon: const Icon(Symbols.restart_alt_rounded, size: 18),
        label: Text('bocciaCourtPainter.reiniciarPosiciones'.tr),
        style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
      ),
    );
  }

  void _resetAll() {
    final colIdx = 6 - widget.launchBox; // numeración derecha→izquierda
    setState(() {
      _whiteBall = null;
      _colorBall = null;
      _launchPoint = Offset(
        colIdx * boxWidthM + boxWidthM / 2,
        boxesHeightM - 0.30,
      );
      _placingStep = 1;
      _selectedPoint = _SelectedPoint.white;
      _animateTo(Matrix4.identity());
    });
  }

  // ── Pasos: lanzamiento → blanca → bola (luego, qué punto mover) ──

  Widget _buildSteps() {
    Widget step(int index, _SelectedPoint point, String label, Widget marker) {
      final placed = switch (point) {
        _SelectedPoint.launch => _launchPoint != null && _placingStep > 0,
        _SelectedPoint.white => _whiteBall != null,
        _SelectedPoint.color => _colorBall != null,
      };
      final current = _placingStep == 3 ? _selectedPoint == point : _placingStep == index;
      final editable = _placingStep == 3;
      final color = current ? AppColors.primary : AppColors.iconMuted;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: editable ? () => setState(() => _selectedPoint = point) : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s8),
            decoration: BoxDecoration(
              color: current ? AppColors.primary10 : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: current ? AppColors.primary : AppColors.border, width: current ? 2 : 1),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    marker,
                    const SizedBox(width: AppSpace.s6),
                    Icon(
                      placed ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded, fill: placed ? 1 : 0,
                      size: 15,
                      color: placed ? AppColors.success : AppColors.iconMuted,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, fontWeight: current ? FontWeight.w800 : FontWeight.w600, color: color),
                ),
              ],
            ),
          ),
        ),
      );
    }

    Widget dot(Color fill, {Color? border}) => Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: border ?? fill, width: 1.5),
          ),
        );

    return Row(
      children: [
        step(0, _SelectedPoint.launch, 'Lanzamiento',
            Icon(Symbols.change_history_rounded, size: 17, color: AppColors.chart4)),
        const SizedBox(width: AppSpace.s8),
        step(1, _SelectedPoint.white, 'Blanca', dot(AppColors.white, border: AppColors.iconMuted)),
        const SizedBox(width: AppSpace.s8),
        step(2, _SelectedPoint.color, 'bocciaCourtPainter.bolaColor'.tr, dot(widget.teamBallColor)),
      ],
    );
  }

  // ── Distancias ─────────────────────────────────────────────────

  Widget _buildDistanceTiles({required bool vertical}) {
    final tiles = [
      _distanceTile(
        icon: Symbols.straighten_rounded,
        label: 'bocciaCourtPainter.blancaBolaBordeBorde'.tr,
        meters: _edgeToEdgeDistance,
        color: widget.teamBallColor,
      ),
      if (_launchPoint != null)
        _distanceTile(
          icon: Symbols.near_me_rounded,
          label: 'bocciaCourtPainter.lanzamientoBlanca'.tr,
          meters: _launchToJackDistance,
          color: AppColors.primary,
        ),
    ];
    if (vertical) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.s8),
            tiles[i],
          ],
        ],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.s8),
          Expanded(child: tiles[i]),
        ],
      ],
    );
  }

  Widget _distanceTile({
    required IconData icon,
    required String label,
    required double meters,
    required Color color,
  }) {
    final cm = meters * 100;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border(left: BorderSide(color: color, width: 4)),
        boxShadow: AppShadow.sm,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption, color: AppColors.textSecondary)),
                const SizedBox(height: AppSpace.s2),
                Text(
                  cm < 100 ? 'bocciaCourtPainter.cm'.trParams({'a': '${cm.toStringAsFixed(1)}'}) : '${meters.toStringAsFixed(2)} m',
                  style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.titleSm, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Instrucción del paso actual ────────────────────────────────

  Widget _buildStatusBar() {
    final String text;
    final IconData icon;
    if (_placingStep == 0) {
      text = 'bocciaCourtPainter.tocaDentroBoxPara'.trParams({'a': '${widget.launchBox}'});
      icon = Symbols.change_history_rounded;
    } else if (_placingStep == 1) {
      text = 'bocciaCourtPainter.tocaCanchaDondeQuedo'.tr;
      icon = Symbols.touch_app_rounded;
    } else if (_placingStep == 2) {
      text = 'bocciaCourtPainter.tocaCanchaDondeQuedo2'.tr;
      icon = Symbols.touch_app_rounded;
    } else {
      final pointName = switch (_selectedPoint) {
        _SelectedPoint.launch => 'bocciaCourtPainter.puntoLanzamiento'.tr,
        _SelectedPoint.white => 'bocciaCourtPainter.bolaBlanca'.tr,
        _SelectedPoint.color => 'bocciaCourtPainter.bolaColor2'.tr,
      };
      text = 'bocciaCourtPainter.listoTocaCanchaPara'.trParams({'a': '$pointName'});
      icon = Symbols.open_with_rounded;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.primary10,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: AppColors.primaryFill, shape: BoxShape.circle),
            child: Icon(icon, color: AppColors.white, size: 17),
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.label, fontWeight: FontWeight.w600, color: AppColors.primaryStrong),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════
//  PAINTER — Cancha de Boccia vertical con punto de lanzamiento
// ═══════════════════════════════════════════════════════════════════════════

class _BocciaCourtPainter extends CustomPainter {
  final Offset? whiteBall;
  final Offset? colorBall;
  final Offset? launchPoint;
  final Color teamBallColor;
  final Size courtSize;

  /// Box a resaltar (1-6).
  final int highlightBox;

  /// Punto actualmente seleccionado para mover (null si aún colocando).
  final _SelectedPoint? selectedPoint;

  /// Distancias a mostrar sobre la cancha.
  final double? edgeToEdgeDistance;
  final double? launchToJackDistance;

  static const double courtWidthM = 6.00;
  static const double courtLengthM = 12.50;
  static const double boxesHeightM = 2.50;
  static const double boxWidthM = 1.00;
  static const int boxCount = 6;

  // V
  static const double vTipYM = 4.00;
  static const double vCornerYM = 5.50;

  // Cruz
  static const double crossXM = 3.00;
  static const double crossYM = 7.50;

  _BocciaCourtPainter({
    required this.whiteBall,
    required this.colorBall,
    required this.launchPoint,
    required this.teamBallColor,
    required this.courtSize,
    required this.highlightBox,
    this.selectedPoint,
    this.edgeToEdgeDistance,
    this.launchToJackDistance,
    this.uprightTurn = 0,
    this.zoom = 1,
  });

  /// Zoom actual de la vista: los textos se dividen por él para conservar
  /// su tamaño en pantalla y no tapar las bolas al acercar.
  final double zoom;

  /// Giro que se aplica a los textos para que se lean derechos cuando la
  /// cancha se muestra acostada (RotatedBox de -90°).
  final double uprightTurn;

  void _paintUpright(Canvas canvas, TextPainter tp, Offset center, {double extra = 0}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(uprightTurn + extra);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  double _mToX(double m) => (m / courtWidthM) * courtSize.width;
  double _mToY(double m) => (m / courtLengthM) * courtSize.height;
  Offset _mToPixel(double mx, double my) => Offset(_mToX(mx), _mToY(my));

  /// Radio visual de una bola a escala real (8.6cm diámetro).
  double get _ballRadiusPx {
    final r = _mToX(kBocciaBallRadiusM);
    return r.clamp(4.5, 20.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // ── Fondo ────────────────────────────────────────────────────
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        Paint()..color = const Color(0xFFF7F9FB));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..color = AppColors.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // ── Cajas ────────────────────────────────────────────────────
    final boxPaint = Paint()..color = AppColors.surfaceVariant;
    final boxBorderPaint = Paint()
      ..color = AppColors.iconMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final highlightPaint = Paint()
      ..color = teamBallColor.withAlpha(40);

    for (int i = 0; i < boxCount; i++) {
      final x = _mToX(i * boxWidthM);
      final rect =
          Rect.fromLTWH(x, 0, _mToX(boxWidthM), _mToY(boxesHeightM));

      // Número de box: derecha=1, izquierda=6
      final boxNumber = boxCount - i;
      final isHighlighted = boxNumber == highlightBox;

      canvas.drawRect(rect, boxPaint);

      // Resaltar el box de lanzamiento
      if (isHighlighted) {
        canvas.drawRect(rect, highlightPaint);
      }

      canvas.drawRect(rect, boxBorderPaint);

      // Número
      final tp = TextPainter(
        text: TextSpan(
          text: '$boxNumber',
          style: TextStyle(fontFamily: AppType.fontFamily, 
            color: isHighlighted
                ? teamBallColor
                : AppColors.primaryStrong,
            fontSize: _mToY(0.45).clamp(12, 24).toDouble() / zoom,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _paintUpright(canvas, tp, Offset(x + _mToX(boxWidthM) / 2, _mToY(boxesHeightM) / 2));
    }

    // ── Línea V ──────────────────────────────────────────────────
    final vStrokePaint = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    final vFillPaint = Paint()..color = AppColors.primary.withAlpha(26);

    final vPath = Path()
      ..moveTo(_mToX(courtWidthM / 2), _mToY(vTipYM))
      ..lineTo(_mToX(0), _mToY(vCornerYM))
      ..lineTo(_mToX(0), _mToY(boxesHeightM))
      ..lineTo(_mToX(courtWidthM), _mToY(boxesHeightM))
      ..lineTo(_mToX(courtWidthM), _mToY(vCornerYM))
      ..close();

    canvas.drawPath(vPath, vFillPaint);
    canvas.drawLine(
        _mToPixel(courtWidthM / 2, vTipYM),
        _mToPixel(0, vCornerYM), vStrokePaint);
    canvas.drawLine(
        _mToPixel(courtWidthM / 2, vTipYM),
        _mToPixel(courtWidthM, vCornerYM), vStrokePaint);

    // ── Líneas horizontales ──────────────────────────────────────
    final refPaint = Paint()
      ..color = AppColors.iconMuted.withAlpha(140)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawLine(
        _mToPixel(0, vCornerYM), _mToPixel(courtWidthM, vCornerYM), refPaint);
    canvas.drawLine(
        _mToPixel(0, 7.50), _mToPixel(courtWidthM, 7.50), refPaint);

    // ── Cruz central ─────────────────────────────────────────────
    final crossPaint = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final cax = _mToX(0.30);
    final cay = _mToY(0.30);
    final cx = _mToX(crossXM);
    final cy = _mToY(crossYM);
    canvas.drawLine(Offset(cx - cax, cy), Offset(cx + cax, cy), crossPaint);
    canvas.drawLine(Offset(cx, cy - cay), Offset(cx, cy + cay), crossPaint);

    // ── Dimensiones ──────────────────────────────────────────────
    _drawDimLabel(canvas, '1.0 m', _mToX(0.5), _mToY(-0.20));
    _drawDimLabel(canvas, '2.50 m', _mToX(-0.35), _mToY(1.25), rotate: true);
    _drawDimLabel(canvas, '3.00 m', _mToX(courtWidthM) + _mToX(0.35),
        _mToY((boxesHeightM + vCornerYM) / 2),
        rotate: true);
    _drawDimLabel(canvas, '7.00 m', _mToX(courtWidthM) + _mToX(0.35),
        _mToY((vCornerYM + courtLengthM) / 2),
        rotate: true);
    _drawDimLabel(canvas, '6.00 m', _mToX(3.00), _mToY(-0.20));
    _drawDimLabel(
        canvas, '12.50 m', _mToX(3.00), _mToY(courtLengthM) + _mToY(0.15));
    _drawDimLabel(
        canvas, '5.0 m', _mToX(4.80), _mToY(7.50) + _mToY(0.35));
    // Junto al borde izquierdo, lejos de la V y de la línea de lanzamiento.
    _drawDimLabel(canvas, '1.5 m', _mToX(0.4), _mToY((boxesHeightM + vTipYM) / 2));

    // ── Zonas alrededor de la blanca (como en la prueba de fuerza) ──
    //    verde oscuro = menos de 25 cm, verde claro = menos de 50 cm.
    if (whiteBall != null) {
      final c = _mToPixel(whiteBall!.dx, whiteBall!.dy);
      final rOuter = _mToX(0.50);
      final rInner = _mToX(0.25);
      canvas.drawCircle(c, rOuter, Paint()..color = const Color(0xFFC2D6A8).withAlpha(210));
      canvas.drawCircle(
        c,
        rOuter,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFF8FB37A),
      );
      canvas.drawCircle(c, rInner, Paint()..color = const Color(0xFF4E9A3D).withAlpha(200));
      // Rótulos (en el borde "de arriba" de cada círculo, tal como se ve en pantalla).
      final up = uprightTurn != 0 ? const Offset(1, 0) : const Offset(0, -1);
      for (final (r, label, color) in [
        (rOuter, '50 cm', const Color(0xFF3E6B2E)),
        (rInner, '25 cm', Colors.white),
      ]) {
        final tp = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(fontFamily: AppType.fontFamily, fontSize: AppType.caption / zoom, fontWeight: FontWeight.w700, color: color),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        _paintUpright(canvas, tp, c + up * (r - tp.height * 0.75));
      }
    }

    // ── Punto de lanzamiento (triángulo verde) ───────────────────
    if (launchPoint != null) {
      final lp = _mToPixel(launchPoint!.dx, launchPoint!.dy);
      final s = _ballRadiusPx * 1.2;
      final isSelected = selectedPoint == _SelectedPoint.launch;

      final launchPath = Path()
        ..moveTo(lp.dx, lp.dy - s) // punta arriba
        ..lineTo(lp.dx - s * 0.85, lp.dy + s * 0.6)
        ..lineTo(lp.dx + s * 0.85, lp.dy + s * 0.6)
        ..close();

      canvas.drawPath(
          launchPath,
          Paint()
            ..color = AppColors.chart4
            ..style = PaintingStyle.fill);
      canvas.drawPath(
          launchPath,
          Paint()
            ..color = AppColors.chart3
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);

      // Halo de selección
      if (isSelected) {
        _drawSelectionHalo(canvas, lp, s * 1.8, AppColors.chart4);
      }
    }

    // ── Bolas (a escala real: 8.6cm diámetro) ────────────────────
    final br = _ballRadiusPx;

    if (whiteBall != null) {
      final isSelected = selectedPoint == _SelectedPoint.white;
      if (isSelected) {
        _drawSelectionHalo(canvas, _mToPixel(whiteBall!.dx, whiteBall!.dy),
            br * 2.2, AppColors.primary);
      }
      _drawBall(canvas, whiteBall!, br, Colors.white,
          AppColors.textPrimary, 'J', Colors.black);
    }
    if (colorBall != null) {
      final isSelected = selectedPoint == _SelectedPoint.color;
      if (isSelected) {
        _drawSelectionHalo(canvas, _mToPixel(colorBall!.dx, colorBall!.dy),
            br * 2.2, teamBallColor);
      }
      _drawBall(canvas, colorBall!, br, teamBallColor,
          teamBallColor.withAlpha(178), 'B', Colors.white);
    }

    // ── Línea entre bolas + etiqueta de distancia ────────────────
    if (whiteBall != null && colorBall != null) {
      final wp = _mToPixel(whiteBall!.dx, whiteBall!.dy);
      final cp = _mToPixel(colorBall!.dx, colorBall!.dy);
      // La distancia es borde a borde: la línea va del borde de la blanca
      // al borde de la bola de color, no de centro a centro.
      final span = cp - wp;
      final len = span.distance;
      final br = _ballRadiusPx;
      if (len > br * 2) {
        final dir = span / len;
        final a = wp + dir * br;
        final b = cp - dir * br;
        final edgePaint = Paint()
          ..color = teamBallColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5;
        _drawDashedLine(canvas, a, b, edgePaint, dashWidth: 4, gapWidth: 3);
        // Topes en cada borde.
        final n = Offset(-dir.dy, dir.dx) * 4;
        canvas.drawLine(a - n, a + n, edgePaint..strokeWidth = 2);
        canvas.drawLine(b - n, b + n, edgePaint);
      }

    }

    // ── Línea launch → jack + etiqueta de distancia ──────────────
    if (launchPoint != null && whiteBall != null) {
      final lp = _mToPixel(launchPoint!.dx, launchPoint!.dy);
      final wp = _mToPixel(whiteBall!.dx, whiteBall!.dy);
      _drawDashedLine(
        canvas, lp, wp,
        Paint()
          ..color = AppColors.primary.withAlpha(180)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
        dashWidth: 4,
        gapWidth: 4,
      );

    }

    // ── Etiquetas de distancia: al final y a un lado de su línea ──
    //    (nada las atraviesa: ni su propia línea ni la otra).
    if (launchPoint != null && whiteBall != null && launchToJackDistance != null) {
      final lp = _mToPixel(launchPoint!.dx, launchPoint!.dy);
      final wp = _mToPixel(whiteBall!.dx, whiteBall!.dy);
      // Cerca del lanzamiento (35 % del recorrido), lejos de las zonas de la blanca.
      _drawDistanceLabel(canvas, '${launchToJackDistance!.toStringAsFixed(2)} m', lp + (wp - lp) * 0.35,
          AppColors.primary, dir: _sideOffset(wp - lp, 1));
    }
    if (whiteBall != null && colorBall != null && edgeToEdgeDistance != null) {
      final wp = _mToPixel(whiteBall!.dx, whiteBall!.dy);
      final cp = _mToPixel(colorBall!.dx, colorBall!.dy);
      final cm = edgeToEdgeDistance! * 100;
      final text = cm < 100 ? '${cm.toStringAsFixed(1)} cm' : '${edgeToEdgeDistance!.toStringAsFixed(2)} m';
      // Por fuera de la bola de color, en la prolongación de la línea (lejos de la blanca).
      final span = cp - wp;
      final out = span.distance == 0 ? _sideOffset(const Offset(1, 0), 1) : span / span.distance;
      _drawDistanceLabel(canvas, text, cp + out * _ballRadiusPx, teamBallColor, dir: out);
    }
  }

  /// Desplazamiento perpendicular a [along], hacia "arriba" en pantalla
  /// (tenga en cuenta si la cancha está acostada).
  Offset _sideOffset(Offset along, double amount) {
    final up = uprightTurn != 0 ? const Offset(1, 0) : const Offset(0, -1);
    final len = along.distance;
    if (len == 0) return up * amount;
    var n = Offset(-along.dy / len, along.dx / len);
    if (n.dx * up.dx + n.dy * up.dy < 0) n = -n;
    return n * amount;
  }

  /// Dibuja un halo pulsante alrededor del punto seleccionado.
  void _drawSelectionHalo(
      Canvas canvas, Offset center, double radius, Color color) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withAlpha(40)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = color.withAlpha(120)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  /// Dibuja una etiqueta de distancia con fondo sobre la cancha.
  /// [anchor]: punto de referencia; la etiqueta se coloca a partir de él en la
  /// dirección [dir] (unitaria, coordenadas de la cancha) sin taparlo.
  void _drawDistanceLabel(Canvas canvas, String text, Offset anchor, Color color, {Offset dir = Offset.zero}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: AppType.fontFamily, 
          color: color,
          fontSize: AppType.label / zoom,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final padding = 4.0 / zoom;
    final w = tp.width + padding * 2, h = tp.height + padding * 2;
    // Dirección vista en pantalla (con la cancha acostada, x de la cancha = arriba).
    final sd = uprightTurn != 0 ? Offset(dir.dy, -dir.dx) : dir;
    final half = sd.dx.abs() * w / 2 + sd.dy.abs() * h / 2;
    final c = anchor + dir * (half + 6 / zoom);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(uprightTurn);
    final bgRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: w,
        height: h,
      ),
      Radius.circular(4 / zoom),
    );

    // Fondo blanco semitransparente
    canvas.drawRRect(
      bgRect,
      Paint()..color = Colors.white.withAlpha(220),
    );
    canvas.drawRRect(
      bgRect,
      Paint()
        ..color = color.withAlpha(80)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 / zoom,
    );

    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  void _drawBall(Canvas canvas, Offset ballM, double radius, Color fillColor,
      Color strokeColor, String label, Color labelColor) {
    final p = _mToPixel(ballM.dx, ballM.dy);
    canvas.drawCircle(
        p + const Offset(1.5, 1.5), radius,
        Paint()..color = Colors.black.withAlpha(51));
    canvas.drawCircle(p, radius, Paint()..color = fillColor);
    canvas.drawCircle(
      p, radius,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(fontFamily: AppType.fontFamily, 
          color: labelColor,
          fontSize: (radius * 1.1).clamp(8, 14).toDouble(),
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _paintUpright(canvas, tp, p);
  }

  void _drawDimLabel(Canvas canvas, String text, double x, double y,
      {bool rotate = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontFamily: AppType.fontFamily, 
          color: AppColors.textSecondary,
          fontSize: (courtSize.width * 0.035).clamp(8, 13).toDouble() / zoom,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Las cotas del largo van verticales en la cancha de pie y derechas en la acostada.
    _paintUpright(canvas, tp, Offset(x, y), extra: rotate && uprightTurn == 0 ? -math.pi / 2 : 0);
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint,
      {double dashWidth = 6, double gapWidth = 4}) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist == 0) return;
    final ux = dx / dist, uy = dy / dist;
    double d = 0;
    bool on = true;
    while (d < dist) {
      final seg = on
          ? math.min(dashWidth, dist - d)
          : math.min(gapWidth, dist - d);
      if (on) {
        canvas.drawLine(
          Offset(start.dx + ux * d, start.dy + uy * d),
          Offset(start.dx + ux * (d + seg), start.dy + uy * (d + seg)),
          paint,
        );
      }
      d += seg;
      on = !on;
    }
  }

  @override
  bool shouldRepaint(covariant _BocciaCourtPainter old) {
    return whiteBall != old.whiteBall ||
        colorBall != old.colorBall ||
        launchPoint != old.launchPoint ||
        teamBallColor != old.teamBallColor ||
        highlightBox != old.highlightBox ||
        selectedPoint != old.selectedPoint ||
        edgeToEdgeDistance != old.edgeToEdgeDistance ||
        launchToJackDistance != old.launchToJackDistance ||
        uprightTurn != old.uprightTurn ||
        zoom != old.zoom;
  }
}
