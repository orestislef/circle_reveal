import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a reveal starts: a widget on the screen, or a fixed spot.
///
/// An origin made from a widget is measured again on every frame of the
/// animation. If the widget moves while the page is open (the phone turns,
/// the list below scrolls) the page closes back into where the widget is now,
/// not where it was when it opened. When the widget is gone the last place it
/// was seen is used.
abstract class RevealOrigin {
  /// Lets subclasses be const.
  const RevealOrigin();

  /// The widget that [context] belongs to, usually the one that was tapped.
  ///
  /// [at] is a point inside that widget, in its own coordinates (like
  /// [TapUpDetails.localPosition]). Without it the circle starts at the
  /// widget's center. With it the origin is that point, for opening and for
  /// closing.
  ///
  /// [startAt] is such a point too, but only for opening: the circle grows
  /// out of it, and closes back into the whole widget and its shape. Good
  /// for cards, where the finger is rarely on the center.
  factory RevealOrigin.fromContext(
    BuildContext context, {
    Offset? at,
    Offset? startAt,
  }) = _ContextOrigin;

  /// The widget that [key] is attached to. Same as [RevealOrigin.fromContext]
  /// for when you hold a key instead of a context.
  factory RevealOrigin.fromKey(GlobalKey key, {Offset? at, Offset? startAt}) =
      _KeyOrigin;

  /// A fixed rectangle in global coordinates. The circle starts at its center.
  const factory RevealOrigin.fromRect(Rect rect) = _RectOrigin;

  /// A fixed point in global coordinates, like a tap's
  /// [TapUpDetails.globalPosition].
  factory RevealOrigin.fromPoint(Offset point) =>
      _RectOrigin(Rect.fromLTWH(point.dx, point.dy, 0, 0));

  /// Where the last finger or mouse button went down or came up, when that
  /// was no longer than [maxAge] ago. Null when there was no such tap.
  ///
  /// For opening from code that has no context of the tapped widget, like a
  /// dialog shown from a screen's own method:
  ///
  /// ```dart
  /// final origin = RevealOrigin.lastTap();
  /// ```
  ///
  /// Taps are watched from the first call on, so the very first one may
  /// return null. Call [trackTaps] in `main` to have it from the start.
  static RevealOrigin? lastTap({
    Duration maxAge = const Duration(milliseconds: 1500),
  }) {
    trackTaps();
    final at = _tapAt;
    final clock = _tapClock;
    if (at == null || clock == null) return null;
    if (clock.elapsed - _tapTime > maxAge) return null;
    return RevealOrigin.fromPoint(at);
  }

  /// Starts remembering where the screen was last touched, for [lastTap].
  /// Needs no widget. Call it after `WidgetsFlutterBinding.ensureInitialized`
  /// or from inside the app. Calling it again does nothing.
  static void trackTaps() {
    if (_tapClock != null) return;
    _tapClock = Stopwatch()..start();
    WidgetsBinding.instance.pointerRouter.addGlobalRoute(_noteTap);
  }

  /// Forgets the last tap, so tests do not see the taps of other tests.
  @visibleForTesting
  static void debugForgetLastTap() => _tapAt = null;

  static Offset? _tapAt;
  static Duration _tapTime = Duration.zero;
  static Stopwatch? _tapClock;

  static void _noteTap(PointerEvent event) {
    if (event is PointerDownEvent || event is PointerUpEvent) {
      _tapAt = event.position;
      _tapTime = _tapClock?.elapsed ?? Duration.zero;
    }
  }

  /// The origin in global coordinates right now.
  ///
  /// Null only when it was never measurable, for example a context whose
  /// widget was never laid out. The route then starts from the middle of the
  /// screen.
  Rect? measure();

  /// The corner radius of the origin widget, for `RevealStart.shape`. Null
  /// when it is not a widget or its shape can't be told.
  double? measureCornerRadius() => null;

  /// The outline of the origin widget when it is not a rounded rectangle (a
  /// star, a bevel, a custom clip), for `RevealStart.shape`. In the widget's
  /// own coordinates, its top left corner at zero. Null when it is a plain
  /// or rounded box, or not a widget.
  Path? measureOutline() => null;

  /// The point the circle grows out of while opening, in global coordinates,
  /// when that is not the middle of [measure]. Closing goes back into
  /// [measure]. Null for most origins.
  Offset? measureStart() => null;
}

/// Global rect of the render box behind [context], or of the point [at]
/// inside it. Null when there is nothing laid out to measure.
Rect? _measureContext(BuildContext? context, Offset? at) {
  if (context == null || !context.mounted) return null;
  final RenderObject? box;
  try {
    box = context.findRenderObject();
  } on FlutterError {
    // An element that is being moved around in this very frame
    return null;
  }
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  final transform = box.getTransformTo(null);
  if (at != null) {
    final point = MatrixUtils.transformPoint(transform, at);
    return Rect.fromLTWH(point.dx, point.dy, 0, 0);
  }
  return MatrixUtils.transformRect(transform, Offset.zero & box.size);
}

/// Corner radius of the first thing below [context] that has a shape: a
/// decoration, a rounded clip, or a Material surface. Null when nothing
/// does.
double? _cornerRadiusOf(BuildContext? context) {
  if (context == null || !context.mounted) return null;
  final RenderObject? top;
  try {
    top = context.findRenderObject();
  } on FlutterError {
    return null;
  }
  RenderObject? node = top;
  // Shapes sit right under the widget, a few wrappers deep at most
  for (var depth = 0; depth < 24 && node is RenderBox; depth++) {
    if (!node.hasSize) return null;
    final size = node.size;
    final round = size.shortestSide / 2;
    final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
    double? fromBorder(ShapeBorder? border) {
      if (border is CircleBorder || border is StadiumBorder) return round;
      if (border is RoundedRectangleBorder) {
        return border.borderRadius.resolve(direction).topLeft.x;
      }
      if (border is ContinuousRectangleBorder) {
        return border.borderRadius.resolve(direction).topLeft.x / 2;
      }
      if (border is BeveledRectangleBorder) return 0;
      return null;
    }

    double? radius;
    if (node is RenderDecoratedBox) {
      final decoration = node.decoration;
      if (decoration is BoxDecoration) {
        radius = decoration.shape == BoxShape.circle
            ? round
            : decoration.borderRadius?.resolve(direction).topLeft.x ?? 0;
      } else if (decoration is ShapeDecoration) {
        radius = fromBorder(decoration.shape);
      }
    } else if (node is RenderClipRRect) {
      radius = node.borderRadius.resolve(direction).topLeft.x;
    } else if (node is RenderClipOval) {
      radius = round;
    } else if (node is RenderPhysicalModel) {
      radius = node.shape == BoxShape.circle
          ? round
          : node.borderRadius?.topLeft.x ?? 0;
    } else if (node is RenderPhysicalShape) {
      final clipper = node.clipper;
      if (clipper is ShapeBorderClipper) radius = fromBorder(clipper.shape);
    } else if (node is RenderClipPath) {
      final clipper = node.clipper;
      if (clipper is ShapeBorderClipper) radius = fromBorder(clipper.shape);
    }
    if (radius != null) return radius.clamp(0.0, round);

    RenderObject? only;
    var count = 0;
    node.visitChildren((child) {
      only = child;
      count++;
    });
    if (count != 1) return null;
    node = only;
  }
  return null;
}

/// Outline of the first thing below [context] that has a shape which is not
/// a rounded rectangle, in the coordinates of [context]'s box. Null when the
/// first shape found is a plain or rounded one, or nothing has a shape.
Path? _outlineOf(BuildContext? context) {
  if (context == null || !context.mounted) return null;
  final RenderObject? top;
  try {
    top = context.findRenderObject();
  } on FlutterError {
    return null;
  }
  if (top is! RenderBox) return null;
  final direction = Directionality.maybeOf(context) ?? TextDirection.ltr;
  RenderObject? node = top;
  for (var depth = 0; depth < 24 && node is RenderBox; depth++) {
    if (!node.hasSize) return null;
    final box = node;
    final area = Offset.zero & box.size;
    bool rounded(ShapeBorder border) =>
        border is CircleBorder ||
        border is StadiumBorder ||
        border is RoundedRectangleBorder ||
        border is ContinuousRectangleBorder;

    Path? found;
    var plain = false;
    Path? fromClipper(CustomClipper<Path>? clipper) {
      if (clipper is ShapeBorderClipper) {
        if (rounded(clipper.shape)) {
          plain = true;
          return null;
        }
        return clipper.shape.getOuterPath(area, textDirection: direction);
      }
      return clipper?.getClip(box.size);
    }

    if (box is RenderDecoratedBox) {
      final decoration = box.decoration;
      if (decoration is ShapeDecoration && !rounded(decoration.shape)) {
        found = decoration.shape.getOuterPath(area, textDirection: direction);
      } else {
        plain = true;
      }
    } else if (box is RenderPhysicalShape) {
      found = fromClipper(box.clipper);
    } else if (box is RenderClipPath) {
      found = fromClipper(box.clipper);
    } else if (box is RenderClipRRect ||
        box is RenderClipOval ||
        box is RenderPhysicalModel) {
      plain = true;
    }
    if (plain) return null;
    if (found != null) {
      return box == top
          ? found
          : found.transform(box.getTransformTo(top).storage);
    }

    RenderObject? only;
    var count = 0;
    box.visitChildren((child) {
      only = child;
      count++;
    });
    if (count != 1) return null;
    node = only;
  }
  return null;
}

class _ContextOrigin extends RevealOrigin {
  _ContextOrigin(this.context, {this.at, this.startAt}) {
    _last = _measureContext(context, at);
    measureStart();
  }

  final BuildContext context;
  final Offset? at;
  final Offset? startAt;
  Rect? _last;
  Offset? _start;

  @override
  Offset? measureStart() => startAt == null
      ? null
      : _start = _measureContext(context, startAt)?.center ?? _start;

  @override
  Rect? measure() => _last = _measureContext(context, at) ?? _last;

  @override
  double? measureCornerRadius() =>
      _radius = (at == null ? _cornerRadiusOf(context) : null) ?? _radius;

  @override
  Path? measureOutline() =>
      _outline = (at == null ? _outlineOf(context) : null) ?? _outline;

  double? _radius;
  Path? _outline;
}

class _KeyOrigin extends RevealOrigin {
  _KeyOrigin(this.key, {this.at, this.startAt}) {
    _last = _measureContext(key.currentContext, at);
    measureStart();
  }

  final GlobalKey key;
  final Offset? at;
  final Offset? startAt;
  Rect? _last;
  Offset? _start;

  @override
  Offset? measureStart() => startAt == null
      ? null
      : _start = _measureContext(key.currentContext, startAt)?.center ?? _start;

  @override
  Rect? measure() => _last = _measureContext(key.currentContext, at) ?? _last;

  @override
  double? measureCornerRadius() => _radius =
      (at == null ? _cornerRadiusOf(key.currentContext) : null) ?? _radius;

  @override
  Path? measureOutline() => _outline =
      (at == null ? _outlineOf(key.currentContext) : null) ?? _outline;

  double? _radius;
  Path? _outline;
}

class _RectOrigin extends RevealOrigin {
  const _RectOrigin(this.rect);

  final Rect rect;

  @override
  Rect? measure() => rect;
}
