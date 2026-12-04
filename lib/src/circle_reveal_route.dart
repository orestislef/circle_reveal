import 'dart:ui' as ui show Image;
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'circle_reveal_transition.dart';
import 'reveal_origin.dart';
import 'reveal_style.dart';

/// A full screen page that opens in a circle growing out of [origin], and
/// closes back into it.
///
/// ```dart
/// Navigator.of(context).push(CircleRevealRoute(
///   origin: RevealOrigin.fromContext(context),
///   builder: (context) => const DetailsScreen(),
/// ));
/// ```
///
/// [pushCircleReveal] does the same in one call, and [CircleReveal] wraps a
/// widget so tapping it opens the page.
class CircleRevealRoute<T> extends PageRoute<T> {
  /// A page that opens out of [origin].
  CircleRevealRoute({
    required this.builder,
    required this.origin,
    this.style = const RevealStyle(),
    this.maintainState = true,
    super.settings,
    super.requestFocus,
    super.fullscreenDialog,
    super.allowSnapshotting,
  }) : _anchor = origin.measure()?.center;

  /// Builds the page.
  final WidgetBuilder builder;

  /// Where the circle starts and ends.
  final RevealOrigin origin;

  /// How it looks and moves.
  final RevealStyle style;

  // Measured when the route is made, which is in a tap handler or similar,
  // never while building
  final Offset? _anchor;

  @override
  final bool maintainState;

  @override
  Duration get transitionDuration => style.duration;

  @override
  Duration get reverseTransitionDuration => style.reverseDuration;

  @override
  Color? get barrierColor => style.barrierColor;

  @override
  String? get barrierLabel => null;

  @override
  Widget buildModalBarrier() =>
      _blurBehind(super.buildModalBarrier(), animation!, style.barrierBlur);

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      style.behindScale == 1 ? null : _behindTransition;

  Widget? _behindTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) {
    return _ZoomBehind(
      animation: secondaryAnimation,
      style: style,
      anchor: _anchor,
      allowSnapshotting: allowSnapshotting,
      child: child,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: builder(context),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return CircleRevealTransition(
      animation: animation,
      origin: origin,
      style: style,
      child: child,
    );
  }
}

/// A dialog that flies out of [origin] in a growing circle, and flies back
/// into it when it closes.
///
/// [builder] returns the dialog the way it would for `showDialog`: a
/// Material `AlertDialog` or `Dialog`, a Cupertino alert, or your own card
/// inside a [Center]. The circle is sized to the dialog's card, not to the
/// screen.
///
/// [showCircleRevealDialog] does the same in one call.
class CircleRevealDialogRoute<T> extends PopupRoute<T> {
  /// A dialog that opens out of [origin].
  CircleRevealDialogRoute({
    required this.builder,
    required this.origin,
    this.style = const RevealStyle.dialog(),
    this.barrierDismissible = true,
    this.barrierLabel,
    this.useSafeArea = true,
    super.settings,
    super.requestFocus,
    super.traversalEdgeBehavior,
  }) : _anchor = origin.measure()?.center;

  /// Builds the dialog.
  final WidgetBuilder builder;

  /// Where the circle starts and ends.
  final RevealOrigin origin;

  /// How it looks and moves.
  final RevealStyle style;

  /// Whether the dialog avoids the notch, the status bar and the like.
  final bool useSafeArea;

  final Offset? _anchor;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  Color? get barrierColor => style.barrierColor;

  @override
  Duration get transitionDuration => style.duration;

  @override
  Duration get reverseTransitionDuration => style.reverseDuration;

  @override
  Widget buildModalBarrier() =>
      _blurBehind(super.buildModalBarrier(), animation!, style.barrierBlur);

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      style.behindScale == 1 ? null : _behindTransition;

  Widget? _behindTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    bool allowSnapshotting,
    Widget? child,
  ) {
    return _ZoomBehind(
      animation: secondaryAnimation,
      style: style,
      anchor: _anchor,
      allowSnapshotting: allowSnapshotting,
      child: child,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget dialog = Builder(builder: builder);
    if (useSafeArea) dialog = SafeArea(child: dialog);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: DisplayFeatureSubScreen(anchorPoint: _anchor, child: dialog),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return CircleRevealTransition(
      animation: animation,
      origin: origin,
      style: style,
      fitToContent: true,
      absorbOutside: false,
      child: child,
    );
  }
}

/// Opens [builder]'s page in a circle growing out of the widget [context]
/// belongs to, or out of [from] when given.
///
/// ```dart
/// Builder(
///   builder: (context) => IconButton(
///     icon: const Icon(Icons.info),
///     onPressed: () => pushCircleReveal(
///       context,
///       builder: (context) => const InfoScreen(),
///     ),
///   ),
/// )
/// ```
///
/// Completes with the value the page is popped with.
Future<T?> pushCircleReveal<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
  RevealOrigin? from,
  RevealStyle style = const RevealStyle(),
  bool rootNavigator = false,
  RouteSettings? settings,
  bool fullscreenDialog = false,
  bool maintainState = true,
}) {
  return Navigator.of(context, rootNavigator: rootNavigator).push<T>(
    CircleRevealRoute<T>(
      builder: builder,
      origin: from ?? RevealOrigin.fromContext(context),
      style: style,
      settings: settings,
      fullscreenDialog: fullscreenDialog,
      maintainState: maintainState,
    ),
  );
}

/// Shows [builder]'s dialog flying out of the widget [context] belongs to, or
/// out of [from] when given. Like `showDialog`, it completes with the value
/// the dialog is popped with, or null when dismissed.
Future<T?> showCircleRevealDialog<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
  RevealOrigin? from,
  RevealStyle style = const RevealStyle.dialog(),
  bool barrierDismissible = true,
  String? barrierLabel,
  bool useSafeArea = true,
  bool rootNavigator = true,
  RouteSettings? settings,
}) {
  return Navigator.of(context, rootNavigator: rootNavigator).push<T>(
    CircleRevealDialogRoute<T>(
      builder: builder,
      origin: from ?? RevealOrigin.fromContext(context),
      style: style,
      barrierDismissible: barrierDismissible,
      barrierLabel: barrierLabel,
      useSafeArea: useSafeArea,
      settings: settings,
    ),
  );
}

Widget _blurBehind(Widget barrier, Animation<double> animation, double blur) {
  if (blur <= 0) return barrier;
  return Stack(
    fit: StackFit.expand,
    children: [
      IgnorePointer(
        child: _BlurBehind(animation: animation, blur: blur),
      ),
      barrier,
    ],
  );
}

class _BlurBehind extends AnimatedWidget {
  const _BlurBehind({required Animation<double> animation, required this.blur})
    : super(listenable: animation);

  final double blur;

  @override
  Widget build(BuildContext context) {
    final value = (listenable as Animation<double>).value.clamp(0.0, 1.0);
    if (value == 0) return const SizedBox.expand();
    final sigma = blur * Curves.easeOut.transform(value);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: const SizedBox.expand(),
    );
  }
}

/// Zooms the route behind around the origin while this one opens.
///
/// While it moves, the route behind is drawn once into an image and the
/// image is scaled, the way Flutter's own zoom page transition does it.
/// Drawing the whole page again at a new size on every frame is too slow on
/// low end phones.
class _ZoomBehind extends StatefulWidget {
  const _ZoomBehind({
    required this.animation,
    required this.style,
    required this.anchor,
    required this.allowSnapshotting,
    required this.child,
  });

  final Animation<double> animation;
  final RevealStyle style;
  final Offset? anchor;
  final bool allowSnapshotting;
  final Widget? child;

  @override
  State<_ZoomBehind> createState() => _ZoomBehindState();
}

class _ZoomBehindState extends State<_ZoomBehind> {
  final _controller = SnapshotController();
  late _ZoomBehindPainter _painter;

  @override
  void initState() {
    super.initState();
    _painter = _createPainter();
    widget.animation.addStatusListener(_statusChanged);
    _statusChanged(widget.animation.status);
  }

  @override
  void didUpdateWidget(_ZoomBehind oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.style != widget.style ||
        oldWidget.anchor != widget.anchor) {
      oldWidget.animation.removeStatusListener(_statusChanged);
      widget.animation.addStatusListener(_statusChanged);
      _painter.dispose();
      _painter = _createPainter();
    }
    _statusChanged(widget.animation.status);
  }

  _ZoomBehindPainter _createPainter() => _ZoomBehindPainter(
    animation: widget.animation,
    style: widget.style,
    anchor: widget.anchor,
  );

  void _statusChanged(AnimationStatus status) {
    _controller.allowSnapshotting =
        widget.allowSnapshotting &&
        (status == AnimationStatus.forward ||
            status == AnimationStatus.reverse);
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_statusChanged);
    _controller.dispose();
    _painter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SnapshotWidget(
      controller: _controller,
      painter: _painter,
      // Falls back to drawing the page itself when it has a platform view
      mode: SnapshotMode.permissive,
      autoresize: true,
      child: widget.child,
    );
  }
}

class _ZoomBehindPainter extends SnapshotPainter {
  _ZoomBehindPainter({
    required this.animation,
    required this.style,
    required this.anchor,
  }) {
    animation.addListener(notifyListeners);
  }

  final Animation<double> animation;
  final RevealStyle style;
  final Offset? anchor;

  Matrix4 _transform(Offset offset, Size size) {
    final curve = animation.status == AnimationStatus.reverse
        ? style.reverseCurve
        : style.curve;
    final t = curve.transform(animation.value.clamp(0.0, 1.0));
    final scale = 1 + (style.behindScale - 1) * t;
    final point = anchor ?? (offset + size.center(Offset.zero));
    return Matrix4.translationValues(point.dx, point.dy, 0)
      ..multiply(Matrix4.diagonal3Values(scale, scale, 1))
      ..multiply(Matrix4.translationValues(-point.dx, -point.dy, 0));
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset,
    Size size,
    PaintingContextCallback painter,
  ) {
    if (animation.isDismissed) {
      painter(context, offset);
      return;
    }
    context.pushTransform(true, Offset.zero, _transform(offset, size), (
      context,
      _,
    ) {
      painter(context, offset);
    });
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
    final canvas = context.canvas;
    canvas.save();
    canvas.transform(_transform(offset, size).storage);
    canvas.drawImageRect(
      image,
      Offset.zero & sourceSize,
      offset & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ZoomBehindPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.style != style ||
      oldDelegate.anchor != anchor;

  @override
  void dispose() {
    animation.removeListener(notifyListeners);
    super.dispose();
  }
}
