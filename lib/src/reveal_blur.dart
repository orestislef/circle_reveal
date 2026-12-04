import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

// Blurring is the most expensive thing a reveal can ask of the GPU, and
// doing it again on every frame with a changing strength is what drops
// frames on low end phones. Both helpers here blur once, into a small
// image, and then only fade that image.

/// What was on the screen before a route came in, already blurred.
class BehindSnapshot {
  BehindSnapshot._(this._image, this._scale, this._area, this.viewSize);

  final ui.Image _image;

  // Image pixels per logical pixel
  final double _scale;

  // The navigator's place in the view, in logical pixels
  final Rect _area;

  /// The size of the view when this was taken. A snapshot is of no use once
  /// the view has another size, after a rotation or a resize.
  final Size viewSize;

  /// Takes it. Call this before the new route is on the screen. Null when
  /// it can't be done, the barrier then blurs live.
  static BehindSnapshot? capture(NavigatorState navigator, double sigma) {
    try {
      final context = navigator.context;
      final view = View.maybeOf(context);
      final box = context.findRenderObject();
      if (view == null || box is! RenderBox || !box.hasSize) return null;
      RenderView? renderView;
      for (final candidate in RendererBinding.instance.renderViews) {
        if (candidate.flutterView == view) renderView = candidate;
      }
      if (renderView == null) return null;
      // The layer tree as it was last painted, without the new route
      // ignore: invalid_use_of_protected_member
      final layer = renderView.layer;
      if (layer is! OffsetLayer) return null;

      // A blurred picture needs few pixels
      final scale = (4 / sigma).clamp(0.25, 1.0);
      final sharp = layer.toImageSync(
        renderView.paintBounds,
        pixelRatio: scale / view.devicePixelRatio,
      );
      final blurred = _blur(
        sharp,
        width: sharp.width,
        height: sharp.height,
        sigma: sigma * scale,
        tileMode: TileMode.clamp,
      );
      sharp.dispose();
      final area = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      return BehindSnapshot._(blurred, scale, area, renderView.size);
    } on Object {
      return null;
    }
  }

  void _paint(Canvas canvas, Size size, double opacity) {
    canvas.drawImageRect(
      _image,
      Rect.fromLTWH(
        _area.left * _scale,
        _area.top * _scale,
        _area.width * _scale,
        _area.height * _scale,
      ),
      Offset.zero & size,
      Paint()
        ..color = Color.fromRGBO(0, 0, 0, opacity)
        ..filterQuality = FilterQuality.low,
    );
  }

  /// Frees the image.
  void dispose() => _image.dispose();
}

/// Draws [image] blurred into a new image of [width] by [height]. [sigma]
/// is in pixels of the new image.
ui.Image _blur(
  ui.Image image, {
  required int width,
  required int height,
  required double sigma,
  required TileMode tileMode,
}) {
  ui.Image draw(void Function(Canvas canvas) paint) {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder));
    final picture = recorder.endRecording();
    final result = picture.toImageSync(width, height);
    picture.dispose();
    return result;
  }

  // Made small first and blurred after, in two steps. Asking for both at
  // once blurs the big image, which is the slow way round.
  final shrinks = width < image.width || height < image.height;
  final small = shrinks
      ? draw(
          (canvas) => canvas.drawImageRect(
            image,
            Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
            Offset.zero & Size(width.toDouble(), height.toDouble()),
            Paint()..filterQuality = FilterQuality.low,
          ),
        )
      : image;
  final blurred = draw(
    (canvas) => canvas.drawImage(
      small,
      Offset.zero,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: tileMode,
        ),
    ),
  );
  if (shrinks) small.dispose();
  return blurred;
}

/// The blur of what is behind a route, coming in as [animation] runs.
class BlurBehind extends AnimatedWidget {
  /// Fades [snapshot] in, or blurs live when there is none.
  const BlurBehind({
    super.key,
    required Animation<double> animation,
    required this.sigma,
    required this.snapshot,
  }) : super(listenable: animation);

  /// How blurred it ends up, in logical pixels.
  final double sigma;

  /// Null blurs live.
  final BehindSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final value = (listenable as Animation<double>).value.clamp(0.0, 1.0);
    if (value == 0) return const SizedBox.expand();
    final strength = Curves.easeOut.transform(value);

    final snapshot = this.snapshot;
    // Depends on the media query so a rotation rebuilds this
    MediaQuery.maybeSizeOf(context);
    final view = View.maybeOf(context);
    if (snapshot != null && view != null) {
      final now = view.physicalSize / view.devicePixelRatio;
      if ((now.width - snapshot.viewSize.width).abs() < 1 &&
          (now.height - snapshot.viewSize.height).abs() < 1) {
        return CustomPaint(
          painter: _BehindPainter(snapshot, strength),
          child: const SizedBox.expand(),
        );
      }
    }
    return BackdropFilter(
      filter: ui.ImageFilter.blur(
        sigmaX: sigma * strength,
        sigmaY: sigma * strength,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _BehindPainter extends CustomPainter {
  _BehindPainter(this.snapshot, this.opacity);

  final BehindSnapshot snapshot;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) =>
      snapshot._paint(canvas, size, opacity);

  @override
  bool shouldRepaint(_BehindPainter oldDelegate) =>
      oldDelegate.snapshot != snapshot || oldDelegate.opacity != opacity;
}

/// Draws [child] once into an image while [driver] runs and shows that
/// image, so whatever moves or scales it does not have to draw the whole
/// page again on every frame. A child with a platform view in it is drawn
/// live.
class HoldAsPicture extends StatefulWidget {
  /// Holds [child] as a picture while [driver] runs.
  const HoldAsPicture({super.key, required this.driver, required this.child});

  /// The route's own animation.
  final Animation<double> driver;

  /// What is held.
  final Widget child;

  @override
  State<HoldAsPicture> createState() => _HoldAsPictureState();
}

class _HoldAsPictureState extends State<HoldAsPicture> {
  final _controller = SnapshotController();
  final _painter = _PicturePainter();

  @override
  void initState() {
    super.initState();
    widget.driver.addStatusListener(_statusChanged);
    _statusChanged(widget.driver.status);
  }

  @override
  void didUpdateWidget(HoldAsPicture oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.driver != widget.driver) {
      oldWidget.driver.removeStatusListener(_statusChanged);
      widget.driver.addStatusListener(_statusChanged);
    }
    _statusChanged(widget.driver.status);
  }

  void _statusChanged(AnimationStatus status) {
    _controller.allowSnapshotting =
        status == AnimationStatus.forward || status == AnimationStatus.reverse;
  }

  @override
  void dispose() {
    widget.driver.removeStatusListener(_statusChanged);
    _controller.dispose();
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SnapshotWidget(
      controller: _controller,
      painter: _painter,
      mode: SnapshotMode.permissive,
      autoresize: true,
      child: widget.child,
    );
  }
}

class _PicturePainter extends SnapshotPainter {
  _PicturePainter();

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) => painter(context, offset);

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    context.canvas.drawImageRect(
      image,
      Offset.zero & sourceSize,
      offset & size,
      Paint()..filterQuality = FilterQuality.low,
    );
  }

  @override
  bool shouldRepaint(_PicturePainter oldDelegate) => false;
}

/// The blur entrance: [child] comes into focus as [animation] runs from 0
/// to 1.
///
/// While [driver] is running, the child is drawn once into an image, the
/// image is blurred once, and the two are cross-faded. A child with a
/// platform view in it can't be drawn into an image and is blurred live.
class BlurIn extends StatefulWidget {
  /// Brings [child] into focus.
  const BlurIn({
    super.key,
    required this.animation,
    required this.driver,
    required this.sigma,
    required this.decal,
    required this.child,
  });

  /// How far the child is in focus, 0 to 1.
  final Animation<double> animation;

  /// The route's own animation. The child is only held as an image while
  /// this runs.
  final Animation<double> driver;

  /// How blurred it starts, in logical pixels.
  final double sigma;

  /// Whether the blur spreads out past the child's edges, for a card on a
  /// see-through route. A full page keeps its edges.
  final bool decal;

  /// What comes into focus.
  final Widget child;

  @override
  State<BlurIn> createState() => _BlurInState();
}

class _BlurInState extends State<BlurIn> {
  final _controller = SnapshotController();
  late _BlurInPainter _painter;

  @override
  void initState() {
    super.initState();
    _painter = _createPainter();
    widget.driver.addStatusListener(_statusChanged);
    _statusChanged(widget.driver.status);
  }

  @override
  void didUpdateWidget(BlurIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.driver != widget.driver) {
      oldWidget.driver.removeStatusListener(_statusChanged);
      widget.driver.addStatusListener(_statusChanged);
    }
    if (oldWidget.animation != widget.animation ||
        oldWidget.sigma != widget.sigma ||
        oldWidget.decal != widget.decal) {
      _painter.dispose();
      _painter = _createPainter();
    }
    _statusChanged(widget.driver.status);
  }

  _BlurInPainter _createPainter() => _BlurInPainter(
    animation: widget.animation,
    sigma: widget.sigma,
    decal: widget.decal,
  );

  void _statusChanged(AnimationStatus status) {
    _controller.allowSnapshotting =
        status == AnimationStatus.forward || status == AnimationStatus.reverse;
  }

  @override
  void dispose() {
    widget.driver.removeStatusListener(_statusChanged);
    _controller.dispose();
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SnapshotWidget(
      controller: _controller,
      painter: _painter,
      mode: SnapshotMode.permissive,
      autoresize: true,
      child: widget.child,
    );
  }
}

class _BlurInPainter extends SnapshotPainter {
  _BlurInPainter({
    required this.animation,
    required this.sigma,
    required this.decal,
  }) {
    animation.addListener(notifyListeners);
  }

  final Animation<double> animation;
  final double sigma;
  final bool decal;

  // The blurred copy of the image it was made from
  ui.Image? _source;
  ui.Image? _blurred;

  double get _shown => animation.value.clamp(0.0, 1.0);

  ui.Image _blurredFor(ui.Image image, double pixelRatio) {
    final cached = _blurred;
    if (cached != null && identical(_source, image)) return cached;
    cached?.dispose();
    final sigmaPixels = sigma * pixelRatio;
    final scale = (4 / sigmaPixels).clamp(0.1, 1.0);
    final width = (image.width * scale).ceil();
    final height = (image.height * scale).ceil();
    _source = image;
    return _blurred = _blur(
      image,
      width: width,
      height: height,
      sigma: sigmaPixels * scale,
      tileMode: decal ? TileMode.decal : TileMode.clamp,
    );
  }

  // The fallback, when the child can't be drawn into an image
  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) {
    final blur = sigma * (1 - _shown);
    if (blur <= 0) {
      painter(context, offset);
      return;
    }
    context.pushLayer(
      ImageFilterLayer(
        imageFilter: ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: decal ? TileMode.decal : TileMode.clamp,
        ),
      ),
      painter,
      offset,
    );
  }

  @override
  void paintSnapshot(
    PaintingContext context,
    Offset offset,
    Size size,
    ui.Image image,
    Size sourceSize,
    double pixelRatio,
  ) {
    final shown = _shown;
    final canvas = context.canvas;
    final area = offset & size;
    final sharp = Paint()..filterQuality = FilterQuality.low;
    if (shown >= 1) {
      canvas.drawImageRect(image, Offset.zero & sourceSize, area, sharp);
      return;
    }
    final blurred = _blurredFor(image, pixelRatio);
    final soft = Paint()..filterQuality = FilterQuality.low;
    final blurredArea =
        Offset.zero & Size(blurred.width.toDouble(), blurred.height.toDouble());
    // The first half shows only the blurred picture, which is small and
    // cheap to draw. The sharp one is as big as the screen and costs a slow
    // GPU most of a frame, so it only joins for the second half.
    if (shown < 0.5) {
      canvas.drawImageRect(blurred, blurredArea, area, soft);
      return;
    }
    final focus = (shown - 0.5) * 2;
    // A page is solid, so the sharp one can stay whole under the blurred
    // one. A card on a see-through route would show its sharp edges through
    // the blur, so there the two swap places.
    if (decal) sharp.color = Color.fromRGBO(0, 0, 0, focus);
    canvas.drawImageRect(image, Offset.zero & sourceSize, area, sharp);
    soft.color = Color.fromRGBO(0, 0, 0, 1 - focus);
    canvas.drawImageRect(blurred, blurredArea, area, soft);
  }

  @override
  bool shouldRepaint(_BlurInPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.sigma != sigma ||
      oldDelegate.decal != decal;

  @override
  void dispose() {
    animation.removeListener(notifyListeners);
    _blurred?.dispose();
    _blurred = null;
    _source = null;
    super.dispose();
  }
}
