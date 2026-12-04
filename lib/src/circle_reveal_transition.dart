import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'reveal_blur.dart';
import 'reveal_origin.dart';
import 'reveal_style.dart';

// Color first: the circle grows during the first part of the animation and
// the content comes in during the rest. They do not overlap, so the content
// never has to be clipped to a screen sized circle, which is the expensive
// part on a slow GPU.
const double _circleEnd = 0.55;
const double _contentStart = 0.55;

// The reveal fades in over the origin during this first part of the growth,
// and fades off it at the end of closing. Without it the origin's own
// content (an icon, a label) pops back in on the last frame.
const double _originFadeEnd = 0.05;

/// Shows [child] inside a circle that grows out of [origin] as [animation]
/// runs from 0 to 1, and shrinks back into it from 1 to 0.
///
/// The routes in this package use it for you. Use it yourself when you build
/// your own route or page, for example a go_router `CustomTransitionPage`:
///
/// ```dart
/// CustomTransitionPage(
///   child: const DetailsScreen(),
///   transitionDuration: const Duration(milliseconds: 700),
///   transitionsBuilder: (context, animation, secondaryAnimation, child) =>
///       CircleRevealTransition(
///         animation: animation,
///         origin: RevealOrigin.fromPoint(tapPosition),
///         child: child,
///       ),
/// )
/// ```
///
/// When the platform asks for reduced motion it fades instead.
class CircleRevealTransition extends StatefulWidget {
  /// Reveals [child] out of [origin] as [animation] runs.
  const CircleRevealTransition({
    super.key,
    required this.animation,
    required this.origin,
    this.style = const RevealStyle(),
    this.fitToContent = false,
    this.absorbOutside = true,
    required this.child,
  });

  /// Drives the reveal, 0 is closed and 1 is open. Usually the route's
  /// animation.
  final Animation<double> animation;

  /// Where the circle starts.
  final RevealOrigin origin;

  /// How it looks and moves. The durations and the barrier belong to whoever
  /// runs [animation], everything else is read here.
  final RevealStyle style;

  /// Size the circle to the visible content instead of the whole route.
  ///
  /// The content is the first widget that draws something, going down
  /// through the ones that only place their child like [Center], [Padding]
  /// and [SafeArea]. For a dialog that is its card. This is what dialogs
  /// want, a centered card on a see-through route.
  final bool fitToContent;

  /// Whether taps outside the circle are swallowed while it moves. Pages want
  /// that, so nothing behind them can be tapped halfway through. Dialogs let
  /// them through to the barrier.
  final bool absorbOutside;

  /// What is revealed.
  final Widget child;

  @override
  State<CircleRevealTransition> createState() => _CircleRevealTransitionState();
}

class _CircleRevealTransitionState extends State<CircleRevealTransition> {
  late CurvedAnimation _circle;
  CurvedAnimation? _content;

  @override
  void initState() {
    super.initState();
    _createCurves();
  }

  @override
  void didUpdateWidget(CircleRevealTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.style.curve != widget.style.curve ||
        oldWidget.style.reverseCurve != widget.style.reverseCurve ||
        (oldWidget.style.color == null) != (widget.style.color == null)) {
      _disposeCurves();
      _createCurves();
    }
  }

  void _createCurves() {
    final style = widget.style;
    if (style.color == null) {
      _circle = CurvedAnimation(
        parent: widget.animation,
        curve: style.curve,
        reverseCurve: style.reverseCurve,
      );
      _content = null;
    } else {
      _circle = CurvedAnimation(
        parent: widget.animation,
        curve: Interval(0, _circleEnd, curve: style.curve),
        reverseCurve: Interval(0, _circleEnd, curve: style.reverseCurve),
      );
      _content = CurvedAnimation(
        parent: widget.animation,
        curve: const Interval(_contentStart, 1, curve: Curves.easeOut),
        reverseCurve: const Interval(_contentStart, 1, curve: Curves.easeIn),
      );
    }
  }

  void _disposeCurves() {
    _circle.dispose();
    _content?.dispose();
  }

  @override
  void dispose() {
    _disposeCurves();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return FadeTransition(opacity: widget.animation, child: widget.child);
    }
    final style = widget.style;
    var child = widget.child;
    var wrapped = true;
    if (style.entrance == RevealEntrance.zoom ||
        style.entrance == RevealEntrance.slide) {
      // Moved and scaled as a picture, not drawn again on every frame
      child = HoldAsPicture(driver: widget.animation, child: child);
    } else if (style.entrance == RevealEntrance.blur &&
        style.entranceBlur > 0) {
      child = BlurIn(
        animation: _content ?? _circle,
        driver: widget.animation,
        sigma: style.entranceBlur,
        // A full page keeps its edges, a dialog blurs out into the barrier
        decal: widget.fitToContent,
        child: child,
      );
    } else {
      wrapped = false;
    }
    return _Reveal(
      animation: widget.animation,
      circle: _circle,
      content: _content,
      origin: widget.origin,
      style: style,
      fitToContent: widget.fitToContent,
      absorbOutside: widget.absorbOutside,
      wrapped: wrapped,
      child: child,
    );
  }
}

class _Reveal extends SingleChildRenderObjectWidget {
  const _Reveal({
    required this.animation,
    required this.circle,
    required this.content,
    required this.origin,
    required this.style,
    required this.fitToContent,
    required this.absorbOutside,
    required this.wrapped,
    super.child,
  });

  final Animation<double> animation;
  final Animation<double> circle;
  final Animation<double>? content;
  final RevealOrigin origin;
  final RevealStyle style;
  final bool fitToContent;
  final bool absorbOutside;

  /// Whether the child is one of this file's own wrappers around the real
  /// content.
  final bool wrapped;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderReveal(
    animation: animation,
    circle: circle,
    content: content,
    origin: origin,
    style: style,
    fitToContent: fitToContent,
    absorbOutside: absorbOutside,
  )..wrapped = wrapped;

  @override
  void updateRenderObject(BuildContext context, _RenderReveal renderObject) {
    renderObject
      ..animation = animation
      ..circle = circle
      ..content = content
      ..origin = origin
      ..style = style
      ..fitToContent = fitToContent
      ..absorbOutside = absorbOutside
      ..wrapped = wrapped;
  }
}

/// Where everything was on the last painted frame. Hit testing and
/// coordinate conversions use it, so they match what is on the screen.
class _Frame {
  const _Frame({
    required this.center,
    required this.radius,
    required this.shape,
    required this.path,
    required this.outline,
    required this.transform,
    required this.fillColor,
    required this.veilColor,
    required this.visible,
    required this.covers,
    required this.opacity,
    required this.edgeFade,
  });

  /// The circle, in local coordinates.
  final Offset center;
  final double radius;

  /// What the content is clipped to: the circle, or the origin's shape on
  /// its way to becoming one. A circle is a rounded rectangle too.
  final RRect shape;

  /// The clip when the origin has a shape of its own that a rounded
  /// rectangle can't draw: that shape with the circle growing out of it.
  /// Null once the circle has swallowed it.
  final Path? path;

  /// [shape] cut to the content's own shape, when fitting to content.
  final Path? outline;

  /// Moves and scales the content, null when it stays put.
  final Matrix4? transform;

  /// Solid fill for the color first look, null for see-through.
  final Color? fillColor;

  /// Drawn over the content of a color first page while it comes in, in the
  /// page's own color and fading away. It looks like the content fading in
  /// and costs far less than fading a whole page.
  final Color? veilColor;

  /// Whether any content shows yet.
  final bool visible;

  /// Whether the circle has grown past every corner, so nothing needs
  /// clipping any more.
  final bool covers;

  /// Of the content, 0 to 1.
  final double opacity;

  /// How much of the shadow and the edge ring to draw, 0 to 1. They fade
  /// out near both ends, so they never linger on the origin or the content.
  final double edgeFade;
}

class _RenderReveal extends RenderProxyBox {
  _RenderReveal({
    required Animation<double> animation,
    required Animation<double> circle,
    required Animation<double>? content,
    required RevealOrigin origin,
    required RevealStyle style,
    required bool fitToContent,
    required bool absorbOutside,
  }) : _animation = animation,
       _circle = circle,
       _content = content,
       _origin = origin,
       _style = style,
       _fitToContent = fitToContent,
       _absorbOutside = absorbOutside;

  Animation<double> _animation;
  set animation(Animation<double> value) {
    if (value == _animation) return;
    if (attached) _stopListening();
    _animation = value;
    if (attached) _listen();
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  Animation<double> _circle;
  set circle(Animation<double> value) {
    if (value == _circle) return;
    _circle = value;
    markNeedsPaint();
  }

  Animation<double>? _content;
  set content(Animation<double>? value) {
    if (value == _content) return;
    _content = value;
    markNeedsPaint();
  }

  RevealOrigin _origin;
  set origin(RevealOrigin value) {
    if (value == _origin) return;
    _origin = value;
    markNeedsPaint();
  }

  RevealStyle _style;
  set style(RevealStyle value) {
    if (value == _style) return;
    _style = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool _fitToContent;
  set fitToContent(bool value) {
    if (value == _fitToContent) return;
    _fitToContent = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool _absorbOutside;
  set absorbOutside(bool value) => _absorbOutside = value;

  bool _wrapped = false;
  set wrapped(bool value) {
    if (value == _wrapped) return;
    _wrapped = value;
    markNeedsPaint();
  }

  _Frame? _frame;

  final _clipLayer = LayerHandle<ClipRRectLayer>();
  final _clipPathLayer = LayerHandle<ClipPathLayer>();
  final _opacityLayer = LayerHandle<OpacityLayer>();
  final _transformLayer = LayerHandle<TransformLayer>();

  bool get _revealing => _animation.status != AnimationStatus.completed;

  void _listen() {
    _animation.addListener(_tick);
    _animation.addStatusListener(_statusChanged);
  }

  void _stopListening() {
    _animation.removeListener(_tick);
    _animation.removeStatusListener(_statusChanged);
  }

  // Fading the see-through look over the origin needs a layer, but only
  // while the circle is still small
  bool get _fadingOnOrigin =>
      _style.color == null && _circle.value < _originFadeEnd;
  bool _wasFadingOnOrigin = false;

  void _tick() {
    final fading = _fadingOnOrigin;
    if (fading != _wasFadingOnOrigin) {
      _wasFadingOnOrigin = fading;
      markNeedsCompositingBitsUpdate();
    }
    markNeedsPaint();
  }

  void _statusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) _opened = true;
    _wasFadingOnOrigin = _fadingOnOrigin;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_animation.status == AnimationStatus.completed) _opened = true;
    _listen();
  }

  @override
  void detach() {
    _stopListening();
    super.detach();
  }

  @override
  void dispose() {
    _dropLayers();
    super.dispose();
  }

  // Fading the content needs a layer of its own
  @override
  bool get alwaysNeedsCompositing =>
      child != null &&
      _revealing &&
      ((_style.color != null && _fitToContent) ||
          (_style.color == null && _style.entrance == RevealEntrance.fade) ||
          _fadingOnOrigin);

  // ---------------------------------------------------------------- geometry

  // Opening may start somewhere else than it closes into, see
  // [RevealOrigin.measureStart]
  bool _opened = false;

  Rect _originRect(Rect bounds) {
    final start = _opened || _animation.status == AnimationStatus.reverse
        ? null
        : _origin.measureStart();
    final global = start != null
        ? Rect.fromLTWH(start.dx, start.dy, 0, 0)
        : _origin.measure();
    if (global != null) {
      final toLocal = getTransformTo(null);
      if (toLocal.invert() != 0) {
        return MatrixUtils.transformRect(toLocal, global);
      }
    }
    return Rect.fromCenter(center: bounds.center, width: 0, height: 0);
  }

  /// Boxes that only place or wrap their one child and draw nothing
  /// themselves: padding, alignment, size limits, semantics, pointer
  /// handling.
  static bool _onlyLaysOut(RenderBox box) {
    return box is RenderShiftedBox ||
        box is RenderConstrainedBox ||
        box is RenderLimitedBox ||
        box is RenderSemanticsAnnotations ||
        box is RenderSemanticsGestureHandler ||
        box is RenderExcludeSemantics ||
        box is RenderMergeSemantics ||
        box is RenderBlockSemantics ||
        box is RenderPointerListener ||
        box is RenderMouseRegion ||
        box is RenderIgnorePointer ||
        box is RenderAbsorbPointer ||
        box is RenderRepaintBoundary ||
        box is RenderOffstage;
  }

  /// The dialog itself, in local coordinates: the first box below that
  /// draws something, skipping the safe area, padding and centering around
  /// it. The whole box when there is no such thing.
  Rect _contentRect(Rect bounds) {
    final top = child;
    RenderObject? node = top;
    while (top != null && node is RenderBox && node.hasSize) {
      RenderObject? only;
      var count = 0;
      node.visitChildren((child) {
        only = child;
        count++;
      });
      // Some entrances wrap the content in a box of their own
      final wrapper = node == top && _wrapped && count == 1;
      if (count != 1 || !(wrapper || _onlyLaysOut(node))) {
        return MatrixUtils.transformRect(
          node.getTransformTo(top),
          Offset.zero & node.size,
        );
      }
      node = only;
    }
    return bounds;
  }

  static double _farthestCorner(Rect rect, Offset point) {
    return [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ].map((corner) => (corner - point).distance).reduce(math.max);
  }

  static Matrix4 _scaleAround(Offset point, double scale) {
    return Matrix4.translationValues(point.dx, point.dy, 0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
      ..multiply(Matrix4.translationValues(-point.dx, -point.dy, 0));
  }

  _Frame _computeFrame() {
    final bounds = Offset.zero & size;
    final origin = _originRect(bounds);
    final content = _fitToContent ? _contentRect(bounds) : bounds;
    final style = _style;
    final t = _circle.value;
    final colorFirst = style.color != null;
    // How far the content has come in: after the circle with a solid fill,
    // together with it otherwise
    final shown = (_content?.value ?? t).clamp(0.0, 1.0);

    final startRadius = style.start == RevealStart.point
        ? 0.0
        : origin.shortestSide / 2;

    final Offset center;
    final double endRadius;
    final Offset shift;
    final Offset zoomCenter;
    switch (style.motion) {
      case RevealMotion.expand:
        center = origin.center;
        endRadius = _farthestCorner(content, center);
        shift = Offset.zero;
        zoomCenter = center;
      case RevealMotion.fly:
        final home = content.center;
        shift = (origin.center - home) * (1 - t);
        center = home + shift;
        final halfDiagonal =
            math.sqrt(
              content.width * content.width + content.height * content.height,
            ) /
            2;
        endRadius = halfDiagonal;
        zoomCenter = home;
    }
    final radius = lerpDouble(startRadius, endRadius, t)!;

    // The content's own entrance, on top of the circle
    var scale = 1.0;
    var slide = Offset.zero;
    // A page comes in under a veil instead of fading itself, see [_Frame]
    final veiled = colorFirst && !_fitToContent;
    var opacity = colorFirst ? shown : 1.0;
    switch (style.entrance) {
      case RevealEntrance.none:
        break;
      case RevealEntrance.fade:
        opacity = shown;
      case RevealEntrance.zoom:
        scale = lerpDouble(style.entranceScale, 1, shown)!;
      case RevealEntrance.slide:
        slide = style.entranceOffset * (1 - shown);
      case RevealEntrance.blur:
        // Done by a wrapper around the content, see [BlurIn]
        break;
    }

    if (veiled) opacity = 1.0;
    final originFade = (t / _originFadeEnd).clamp(0.0, 1.0);
    if (!colorFirst) opacity = math.min(opacity, originFade);

    Matrix4? transform;
    if (scale != 1) transform = _scaleAround(zoomCenter, scale);
    final move = shift + slide;
    if (move != Offset.zero) {
      transform = Matrix4.translationValues(move.dx, move.dy, 0)
        ..multiply(transform ?? Matrix4.identity());
    }

    final shaped = style.start == RevealStart.shape && !origin.isEmpty;
    final custom = shaped
        ? style.originShape?.getOuterPath(Offset.zero & origin.size) ??
              _origin.measureOutline()
        : null;
    final RRect shape;
    Path? path;
    if (custom != null) {
      // A shape of its own: it grows a little while a circle grows out of
      // its middle and swallows it, about a third of the way in. From there
      // on it is a plain circle, which is much cheaper to clip to.
      final reach = origin.size.bottomRight(Offset.zero).distance / 2;
      final grown = lerpDouble(1, math.max(0.8 * endRadius / reach, 1), t)!;
      final r = math.max(endRadius * t, 0.0);
      shape = RRect.fromRectAndRadius(
        Rect.fromCircle(center: center, radius: r),
        Radius.circular(r),
      );
      if (r < reach * grown) {
        final place = Matrix4.translationValues(center.dx, center.dy, 0)
          ..multiply(Matrix4.diagonal3Values(grown, grown, 1))
          ..multiply(
            Matrix4.translationValues(-origin.width / 2, -origin.height / 2, 0),
          );
        final moved = custom.transform(place.storage);
        path = r > 0
            ? Path.combine(
                PathOperation.union,
                moved,
                Path()..addOval(shape.outerRect),
              )
            : moved;
      }
    } else if (shaped) {
      // The origin's own rounded rectangle, growing and rounding off until
      // it is the circle
      final width = lerpDouble(origin.width, endRadius * 2, t)!;
      final height = lerpDouble(origin.height, endRadius * 2, t)!;
      final startCorner =
          (style.originRadius ?? _origin.measureCornerRadius() ?? 0.0).clamp(
            0.0,
            origin.shortestSide / 2,
          );
      final corner = lerpDouble(
        startCorner,
        endRadius,
        t,
      )!.clamp(0.0, math.max(math.min(width, height) / 2, 0.0)).toDouble();
      shape = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: center,
          width: math.max(width, 0),
          height: math.max(height, 0),
        ),
        Radius.circular(corner),
      );
    } else {
      final r = math.max(radius, 0.0);
      shape = RRect.fromRectAndRadius(
        Rect.fromCircle(center: center, radius: r),
        Radius.circular(r),
      );
    }
    // Only a dialog needs a real path: the shape cut to the card
    final outline = _fitToContent
        ? Path.combine(
            PathOperation.intersect,
            path ?? (Path()..addRRect(shape)),
            Path()..addRRect(
              RRect.fromRectAndRadius(
                content.shift(shift),
                Radius.circular(style.cornerRadius),
              ),
            ),
          )
        : null;

    Color? fillColor;
    Color? veilColor;
    final color = style.color;
    if (color != null) {
      final blended =
          Color.lerp(
            style.originColor ?? color,
            color,
            Curves.easeOut.transform(t.clamp(0.0, 1.0)),
          ) ??
          color;
      // A dialog's own card takes over from the fill as it comes in. A page
      // keeps the fill under it until the end, it is the page's background.
      final fillOpacity = _fitToContent ? 1 - shown * shown * shown : 1.0;
      fillColor = blended.withValues(
        alpha: blended.a * fillOpacity * originFade,
      );
      if (veiled && shown < 1) {
        veilColor = blended.withValues(alpha: blended.a * (1 - shown));
      }
    }

    final inside = bounds.deflate(0.5);
    final covers =
        !_fitToContent &&
        shape.contains(inside.topLeft) &&
        shape.contains(inside.topRight) &&
        shape.contains(inside.bottomLeft) &&
        shape.contains(inside.bottomRight);

    return _Frame(
      center: center,
      radius: radius,
      shape: shape,
      path: path,
      outline: outline,
      transform: transform,
      fillColor: fillColor,
      veilColor: veilColor,
      visible: !(colorFirst && shown <= 0) && opacity > 0,
      covers: covers,
      opacity: opacity.clamp(0.0, 1.0),
      edgeFade: math.min(t / 0.15, (1 - t) / 0.25).clamp(0.0, 1.0),
    );
  }

  // ---------------------------------------------------------------- painting

  void _dropLayers() {
    _clipLayer.layer = null;
    _clipPathLayer.layer = null;
    _opacityLayer.layer = null;
    _transformLayer.layer = null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (!_revealing) {
      _frame = null;
      _dropLayers();
      context.paintChild(child, offset);
      return;
    }
    final frame = _frame = _computeFrame();
    if (frame.radius <= 0) {
      _dropLayers();
      return;
    }

    final style = _style;
    final bounds = offset & size;
    final shape = frame.shape.shift(offset);
    final outline = frame.outline?.shift(offset);
    final path = frame.path?.shift(offset);

    // Rectangles and rounded rectangles are far cheaper to draw and to clip
    // to than a path, which matters once the circle is as big as the screen
    void drawShape(Paint paint) {
      if (outline != null) {
        context.canvas.drawPath(outline, paint);
      } else if (frame.covers) {
        context.canvas.drawRect(bounds, paint);
      } else if (path != null) {
        context.canvas.drawPath(path, paint);
      } else {
        context.canvas.drawRRect(shape, paint);
      }
    }

    final elevation = style.elevation * frame.edgeFade;
    if (elevation > 0 && !frame.covers) {
      context.canvas.drawShadow(
        outline ?? path ?? (Path()..addRRect(shape)),
        style.shadowColor,
        elevation,
        false,
      );
    }
    // Once the circle covers everything and the page is showing, the page
    // is its own background and the fill is only wanted where the page is
    // not: nowhere when it is in its own place, a border around it while
    // it zooms or slides in. Every full screen layer left out is a few
    // milliseconds back on a low end phone.
    final fillColor = frame.fillColor;
    if (fillColor != null && fillColor.a > 0) {
      final paint = Paint()..color = fillColor;
      final moved = frame.transform;
      if (!(frame.covers && frame.visible && outline == null)) {
        drawShape(paint);
      } else if (moved != null) {
        // A little under the page's edge, so no seam shows
        final page = MatrixUtils.transformRect(
          moved,
          Offset.zero & size,
        ).shift(offset).deflate(1).intersect(bounds);
        if (page.width > 0 && page.height > 0) {
          // Four plain strips. One shape with a hole in it is a path to the
          // GPU and costs more than it saves.
          final canvas = context.canvas;
          canvas.drawRect(
            Rect.fromLTRB(bounds.left, bounds.top, bounds.right, page.top),
            paint,
          );
          canvas.drawRect(
            Rect.fromLTRB(
              bounds.left,
              page.bottom,
              bounds.right,
              bounds.bottom,
            ),
            paint,
          );
          canvas.drawRect(
            Rect.fromLTRB(bounds.left, page.top, page.left, page.bottom),
            paint,
          );
          canvas.drawRect(
            Rect.fromLTRB(page.right, page.top, bounds.right, page.bottom),
            paint,
          );
        } else {
          context.canvas.drawRect(bounds, paint);
        }
      }
    }

    final clipPath = frame.path;
    if (frame.visible && frame.covers) {
      _clipLayer.layer = null;
      _clipPathLayer.layer = null;
      _paintContent(context, offset, child, frame);
    } else if (frame.visible && clipPath != null) {
      _clipLayer.layer = null;
      _clipPathLayer.layer = context.pushClipPath(
        needsCompositing,
        offset,
        Offset.zero & size,
        clipPath,
        (context, offset) => _paintContent(context, offset, child, frame),
        oldLayer: _clipPathLayer.layer,
      );
    } else if (frame.visible) {
      _clipPathLayer.layer = null;
      _clipLayer.layer = context.pushClipRRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        frame.shape,
        (context, offset) => _paintContent(context, offset, child, frame),
        oldLayer: _clipLayer.layer,
      );
    } else {
      _dropLayers();
    }

    final veilColor = frame.veilColor;
    if (frame.visible && veilColor != null && veilColor.a > 0) {
      drawShape(Paint()..color = veilColor);
    }

    final edgeColor = style.edgeColor;
    if (edgeColor != null &&
        style.edgeWidth > 0 &&
        frame.edgeFade > 0 &&
        !frame.covers) {
      drawShape(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = style.edgeWidth
          ..color = edgeColor.withValues(alpha: edgeColor.a * frame.edgeFade),
      );
    }
  }

  void _paintContent(
    PaintingContext context,
    Offset offset,
    RenderBox child,
    _Frame frame,
  ) {
    void paintMoved(PaintingContext context, Offset offset) {
      final transform = frame.transform;
      if (transform == null) {
        _transformLayer.layer = null;
        context.paintChild(child, offset);
      } else {
        _transformLayer.layer = context.pushTransform(
          needsCompositing,
          offset,
          transform,
          (context, offset) => context.paintChild(child, offset),
          oldLayer: _transformLayer.layer,
        );
      }
    }

    if (frame.opacity >= 1) {
      _opacityLayer.layer = null;
      paintMoved(context, offset);
    } else {
      _opacityLayer.layer = context.pushOpacity(
        offset,
        (frame.opacity * 255).round(),
        paintMoved,
        oldLayer: _opacityLayer.layer,
      );
    }
  }

  // ------------------------------------------------------------- hit testing

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final frame = _revealing ? _frame : null;
    if (frame != null &&
        (!frame.visible ||
            !(frame.path?.contains(position) ??
                frame.shape.contains(position)))) {
      if (_absorbOutside && size.contains(position)) {
        result.add(BoxHitTestEntry(this, position));
        return true;
      }
      return false;
    }
    return super.hitTest(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    final transform = _revealing ? _frame?.transform : null;
    if (child == null || transform == null) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: transform,
      position: position,
      hitTest: (result, position) => child.hitTest(result, position: position),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final moved = _revealing ? _frame?.transform : null;
    if (moved != null) transform.multiply(moved);
  }
}
