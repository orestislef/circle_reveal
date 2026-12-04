import 'package:flutter/widgets.dart';

/// The vibration when something opens.
enum RevealHaptic {
  /// No vibration.
  none,

  /// The lightest tick, like a picker. What a `CircleReveal` does by default.
  selection,

  /// A light impact.
  light,

  /// A medium impact.
  medium,

  /// A heavy impact.
  heavy,
}

/// How the circle travels.
enum RevealMotion {
  /// The circle stays centered on the origin and grows until it covers the
  /// whole page. The default for pages.
  expand,

  /// The circle leaves the origin and flies to where the content sits,
  /// growing on the way. The default for dialogs.
  fly,
}

/// What the reveal looks like at the very start, on the origin.
enum RevealStart {
  /// A single point at the origin's center.
  point,

  /// A circle as big as the origin widget.
  circle,

  /// The origin widget's own shape, a card's rounded rectangle for example,
  /// morphing into the circle as it grows. The corners are read from the
  /// widget when it has a decoration, a clip or a Material shape, or set
  /// them with [RevealStyle.originRadius]. The default, so a reveal closes
  /// back into exactly the widget it came from.
  shape,
}

/// How [RevealStyle.barrierBlur] blurs what is behind.
enum RevealBlurMode {
  /// What is behind is drawn into an image once, blurred once, and that
  /// image fades in. Smooth on any phone. What is behind does not update
  /// under the blur while the page or dialog is open. The default.
  snapshot,

  /// A real backdrop blur on every frame. Follows whatever moves behind it,
  /// a video or a map, and costs a lot more on low end phones.
  live,
}

/// How the content itself comes in, on top of the circle.
///
/// With a solid [RevealStyle.color] the content always fades in after the
/// circle has grown, and this adds to that fade. Without one the content is
/// inside the circle the whole time and this plays while the circle grows.
enum RevealEntrance {
  /// Nothing extra.
  none,

  /// Fades in.
  fade,

  /// Zooms in from [RevealStyle.entranceScale].
  zoom,

  /// Slides in from [RevealStyle.entranceOffset].
  slide,

  /// Comes into focus from a blur of [RevealStyle.entranceBlur].
  blur,
}

/// Everything about how a reveal looks and moves.
///
/// There are two looks:
///
///  * **See-through**, the default. The page itself shows inside the growing
///    circle.
///  * **Color first**, when you give it a [color]. A solid circle in that
///    color grows out of the origin first, and the content fades in once it
///    has covered the screen. On close the content fades out, then the circle
///    shrinks back into the origin. Use the page's background color so the
///    hand-off is seamless, and the origin widget's color as [originColor] so
///    the circle turns back into the widget.
@immutable
class RevealStyle {
  /// The style for full screen pages.
  const RevealStyle({
    this.duration = const Duration(milliseconds: 700),
    this.reverseDuration = const Duration(milliseconds: 500),
    this.curve = Curves.easeInOutCubic,
    this.reverseCurve = Curves.easeInCubic,
    this.motion = RevealMotion.expand,
    this.color,
    this.originColor,
    this.start = RevealStart.shape,
    this.originRadius,
    this.originShape,
    this.entrance = RevealEntrance.none,
    this.entranceScale = 0.92,
    this.entranceOffset = const Offset(0, 48),
    this.entranceBlur = 12,
    this.cornerRadius = 0,
    this.elevation = 0,
    this.shadowColor = const Color(0xFF000000),
    this.edgeColor,
    this.edgeWidth = 2,
    this.barrierColor,
    this.barrierBlur = 0,
    this.barrierBlurMode = RevealBlurMode.snapshot,
    this.behindScale = 1,
  });

  /// The style for dialogs: a bubble flies out of the origin to the middle of
  /// the screen over a dimmed background, and opens into the dialog.
  const RevealStyle.dialog({
    this.duration = const Duration(milliseconds: 550),
    this.reverseDuration = const Duration(milliseconds: 400),
    this.curve = Curves.easeOutCubic,
    this.reverseCurve = Curves.easeInCubic,
    this.motion = RevealMotion.fly,
    this.color,
    this.originColor,
    this.start = RevealStart.shape,
    this.originRadius,
    this.originShape,
    this.entrance = RevealEntrance.zoom,
    this.entranceScale = 0.7,
    this.entranceOffset = const Offset(0, 48),
    this.entranceBlur = 12,
    this.cornerRadius = 28,
    this.elevation = 0,
    this.shadowColor = const Color(0xFF000000),
    this.edgeColor,
    this.edgeWidth = 2,
    this.barrierColor = const Color(0x8A000000),
    this.barrierBlur = 0,
    this.barrierBlurMode = RevealBlurMode.snapshot,
    this.behindScale = 1,
  });

  /// The style for bottom sheets: the dialog style, with the sheet fading in
  /// where it stands. A sheet is as wide as the screen, so zooming it in
  /// after the shape has landed reads as the sheet opening a second time.
  const RevealStyle.sheet({
    this.duration = const Duration(milliseconds: 550),
    this.reverseDuration = const Duration(milliseconds: 400),
    this.curve = Curves.easeOutCubic,
    this.reverseCurve = Curves.easeInCubic,
    this.motion = RevealMotion.fly,
    this.color,
    this.originColor,
    this.start = RevealStart.shape,
    this.originRadius,
    this.originShape,
    this.entrance = RevealEntrance.none,
    this.entranceScale = 0.92,
    this.entranceOffset = const Offset(0, 48),
    this.entranceBlur = 12,
    this.cornerRadius = 28,
    this.elevation = 0,
    this.shadowColor = const Color(0xFF000000),
    this.edgeColor,
    this.edgeWidth = 2,
    this.barrierColor = const Color(0x8A000000),
    this.barrierBlur = 0,
    this.barrierBlurMode = RevealBlurMode.snapshot,
    this.behindScale = 1,
  });

  /// The style for menus: a panel next to the origin that the circle opens
  /// quickly, with nothing dimmed behind it.
  const RevealStyle.menu({
    this.duration = const Duration(milliseconds: 320),
    this.reverseDuration = const Duration(milliseconds: 220),
    this.curve = Curves.easeOutCubic,
    this.reverseCurve = Curves.easeInCubic,
    this.motion = RevealMotion.expand,
    this.color,
    this.originColor,
    this.start = RevealStart.shape,
    this.originRadius,
    this.originShape,
    this.entrance = RevealEntrance.none,
    this.entranceScale = 0.92,
    this.entranceOffset = const Offset(0, 48),
    this.entranceBlur = 12,
    this.cornerRadius = 12,
    this.elevation = 0,
    this.shadowColor = const Color(0xFF000000),
    this.edgeColor,
    this.edgeWidth = 2,
    this.barrierColor,
    this.barrierBlur = 0,
    this.barrierBlurMode = RevealBlurMode.snapshot,
    this.behindScale = 1,
  });

  /// How long opening takes.
  final Duration duration;

  /// How long closing takes.
  final Duration reverseDuration;

  /// The easing while opening.
  final Curve curve;

  /// The easing while closing.
  final Curve reverseCurve;

  /// Whether the circle grows in place or flies to the content.
  final RevealMotion motion;

  /// Fill of the circle for the color first look. Null shows the page inside
  /// the circle instead.
  final Color? color;

  /// The circle's color while it is as small as the origin, blending into
  /// [color] as it grows. Give it the origin widget's color and the circle
  /// looks like the widget itself opening up. Only used with [color].
  final Color? originColor;

  /// What the reveal starts as: a point, a circle as big as the origin, or
  /// the origin's own shape.
  final RevealStart start;

  /// Corner radius of the origin widget for [RevealStart.shape]. Null reads
  /// it from the widget, and uses square corners when it can't tell.
  final double? originRadius;

  /// The origin widget's shape for [RevealStart.shape], when it is not a
  /// rounded rectangle: a `StarBorder`, a `BeveledRectangleBorder`, your own
  /// [ShapeBorder]. The reveal starts as this shape and a circle grows out
  /// of it. Null reads it from the widget when it is clipped or decorated
  /// with one.
  final ShapeBorder? originShape;

  /// How the content comes in, on top of the circle.
  final RevealEntrance entrance;

  /// Where [RevealEntrance.zoom] starts. Below 1 zooms in, above 1 zooms out.
  final double entranceScale;

  /// Where [RevealEntrance.slide] starts, relative to the content's place.
  final Offset entranceOffset;

  /// How blurred [RevealEntrance.blur] starts, in logical pixels.
  final double entranceBlur;

  /// Corner radius of the content once the circle has reached it. Only used
  /// when the circle is sized to the content (dialogs), so a solid circle ends
  /// with your dialog's corners. Match it to the dialog's shape.
  final double cornerRadius;

  /// Shadow under the circle while it grows. 0 draws none.
  final double elevation;

  /// Color of that shadow.
  final Color shadowColor;

  /// A ring along the circle's edge while it grows. Null draws none.
  final Color? edgeColor;

  /// Thickness of that ring.
  final double edgeWidth;

  /// Color laid over what is behind while the route is open. Null for none.
  final Color? barrierColor;

  /// Blur of what is behind, in logical pixels, easing in with the
  /// animation. 0 for none. Blur is heavy on low end phones, keep it modest.
  final double barrierBlur;

  /// Scale of the page behind once this one is open, around the origin.
  /// Above 1 the page behind zooms into the origin as the circle grows, below
  /// 1 it falls back. 1 leaves it alone.
  ///
  /// Works when the route behind is a Material or Cupertino page, or any
  /// other route that accepts a delegated transition.
  final double behindScale;

  /// How [barrierBlur] is done, see [RevealBlurMode].
  final RevealBlurMode barrierBlurMode;

  /// A copy with the given fields replaced.
  RevealStyle copyWith({
    Duration? duration,
    Duration? reverseDuration,
    Curve? curve,
    Curve? reverseCurve,
    RevealMotion? motion,
    Color? color,
    Color? originColor,
    RevealStart? start,
    double? originRadius,
    ShapeBorder? originShape,
    RevealEntrance? entrance,
    double? entranceScale,
    Offset? entranceOffset,
    double? entranceBlur,
    double? cornerRadius,
    double? elevation,
    Color? shadowColor,
    Color? edgeColor,
    double? edgeWidth,
    Color? barrierColor,
    double? barrierBlur,
    double? behindScale,
    RevealBlurMode? barrierBlurMode,
  }) {
    return RevealStyle(
      duration: duration ?? this.duration,
      reverseDuration: reverseDuration ?? this.reverseDuration,
      curve: curve ?? this.curve,
      reverseCurve: reverseCurve ?? this.reverseCurve,
      motion: motion ?? this.motion,
      color: color ?? this.color,
      originColor: originColor ?? this.originColor,
      start: start ?? this.start,
      originRadius: originRadius ?? this.originRadius,
      originShape: originShape ?? this.originShape,
      entrance: entrance ?? this.entrance,
      entranceScale: entranceScale ?? this.entranceScale,
      entranceOffset: entranceOffset ?? this.entranceOffset,
      entranceBlur: entranceBlur ?? this.entranceBlur,
      cornerRadius: cornerRadius ?? this.cornerRadius,
      elevation: elevation ?? this.elevation,
      shadowColor: shadowColor ?? this.shadowColor,
      edgeColor: edgeColor ?? this.edgeColor,
      edgeWidth: edgeWidth ?? this.edgeWidth,
      barrierColor: barrierColor ?? this.barrierColor,
      barrierBlur: barrierBlur ?? this.barrierBlur,
      behindScale: behindScale ?? this.behindScale,
      barrierBlurMode: barrierBlurMode ?? this.barrierBlurMode,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RevealStyle &&
        other.duration == duration &&
        other.reverseDuration == reverseDuration &&
        other.curve == curve &&
        other.reverseCurve == reverseCurve &&
        other.motion == motion &&
        other.color == color &&
        other.originColor == originColor &&
        other.start == start &&
        other.originRadius == originRadius &&
        other.originShape == originShape &&
        other.entrance == entrance &&
        other.entranceScale == entranceScale &&
        other.entranceOffset == entranceOffset &&
        other.entranceBlur == entranceBlur &&
        other.cornerRadius == cornerRadius &&
        other.elevation == elevation &&
        other.shadowColor == shadowColor &&
        other.edgeColor == edgeColor &&
        other.edgeWidth == edgeWidth &&
        other.barrierColor == barrierColor &&
        other.barrierBlur == barrierBlur &&
        other.behindScale == behindScale &&
        other.barrierBlurMode == barrierBlurMode;
  }

  @override
  int get hashCode => Object.hashAll([
    duration,
    reverseDuration,
    curve,
    reverseCurve,
    motion,
    color,
    originColor,
    start,
    originRadius,
    originShape,
    entrance,
    entranceScale,
    entranceOffset,
    entranceBlur,
    cornerRadius,
    elevation,
    shadowColor,
    edgeColor,
    edgeWidth,
    barrierColor,
    barrierBlur,
    behindScale,
    barrierBlurMode,
  ]);
}
