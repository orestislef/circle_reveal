import 'dart:math' as math;
import 'dart:ui' as ui show Image;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;
import 'package:flutter/widgets.dart';

import 'circle_reveal_transition.dart';
import 'reveal_blur.dart';
import 'reveal_haptic.dart';
import 'reveal_origin.dart';
import 'reveal_sheet.dart';
import 'reveal_style.dart';

/// Which gestures close a page or a dialog.
enum RevealBackGesture {
  /// What the platform does. On Android the predictive back gesture shrinks
  /// the circle under the finger before it lets go. On iOS and macOS a page
  /// can be swiped back from the edge of the screen. The default.
  platform,

  /// Predictive back, and the swipe from the edge on every platform.
  always,

  /// No gestures. The back button and `Navigator.pop` still close it.
  none,
}

/// Where a [CircleRevealDialogRoute] puts what its builder returns.
enum RevealPlacement {
  /// Wherever the builder puts it. An `AlertDialog` centers itself.
  dialog,

  /// Along the bottom edge, a bottom sheet.
  sheet,

  /// Next to the origin widget, below it when there is room and above it
  /// when there is not. A menu.
  menu,
}

/// What every route in this package does the same way.
mixin _RevealRoute<T> on ModalRoute<T> {
  RevealOrigin get origin;
  RevealStyle get style;
  RevealBackGesture get backGesture;

  // A dialog, sheet or menu: sized to its card, on a see-through route
  bool get _fitsContent;

  // Whether the platform's own pages can be swiped back
  bool get _swipesLikeThePlatform;

  // Measured when the route goes in, which is in a tap handler or similar
  Offset? _anchor;
  Rect? _originInNavigator;
  BehindSnapshot? _behind;

  @override
  void install() {
    final measured = origin.measure();
    _anchor = measured?.center;
    final navigator = this.navigator;
    final box = navigator?.context.findRenderObject();
    if (measured != null && box is RenderBox && box.hasSize) {
      final toLocal = Matrix4.tryInvert(box.getTransformTo(null));
      if (toLocal != null) {
        _originInNavigator = MatrixUtils.transformRect(toLocal, measured);
      }
    }
    if (navigator != null &&
        style.barrierBlur > 0 &&
        style.barrierBlurMode == RevealBlurMode.snapshot) {
      // Now, while this route is not on the screen yet
      _behind = BehindSnapshot.capture(navigator, style.barrierBlur);
    }
    super.install();
  }

  @override
  void dispose() {
    _behind?.dispose();
    _behind = null;
    super.dispose();
  }

  @override
  Duration get transitionDuration => style.duration;

  @override
  Duration get reverseTransitionDuration => style.reverseDuration;

  @override
  Color? get barrierColor => style.barrierColor;

  @override
  Widget buildModalBarrier() {
    final barrier = super.buildModalBarrier();
    if (style.barrierBlur <= 0) return barrier;
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: BlurBehind(
            animation: animation!,
            sigma: style.barrierBlur,
            snapshot: _behind,
          ),
        ),
        barrier,
      ],
    );
  }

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
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _BackGestures(
      route: this,
      child: CircleRevealTransition(
        animation: animation,
        origin: origin,
        style: style,
        fitToContent: _fitsContent,
        absorbOutside: !_fitsContent,
        child: child,
      ),
    );
  }

  // ------------------------------------------------------------ back gestures

  bool get _swipes => switch (backGesture) {
    RevealBackGesture.always => true,
    RevealBackGesture.none => false,
    RevealBackGesture.platform =>
      _swipesLikeThePlatform &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.macOS),
  };

  bool get _canStartGesture =>
      backGesture != RevealBackGesture.none && isCurrent && popGestureEnabled;

  void _gestureStart() => navigator?.didStartUserGesture();

  /// [back] is how far the gesture has come, 0 to 1.
  void _gestureUpdate(double back) {
    if (!isCurrent) return;
    final gone = back.clamp(0.0, 1.0);
    final double value;
    if (style.color != null) {
      // First the content fades out, then the solid circle starts to close
      value = 1 - gone * 0.7;
    } else {
      // The circle follows the finger evenly. Easing curves are flat near
      // the end, so going by the animation's own value nothing would move
      // for the first half of the swipe.
      value = _whereCurveIs(style.curve, 1 - gone * 0.6);
    }
    controller?.value = value;
  }

  /// The point of [curve] where it has the value [target], for curves that
  /// only go up.
  static double _whereCurveIs(Curve curve, double target) {
    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < 20; step++) {
      final middle = (low + high) / 2;
      if (curve.transform(middle) < target) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return (low + high) / 2;
  }

  void _gestureEnd({required bool pop}) {
    final navigator = this.navigator;
    final controller = this.controller;
    if (isCurrent) {
      if (pop) {
        // Closes from where the gesture left it
        navigator?.pop();
      } else {
        controller?.forward();
      }
    }
    if (controller != null && controller.isAnimating) {
      late final AnimationStatusListener done;
      done = (status) {
        controller.removeStatusListener(done);
        navigator?.didStopUserGesture();
      };
      controller.addStatusListener(done);
    } else {
      navigator?.didStopUserGesture();
    }
  }
}

/// Listens for the gestures that close a route and moves the reveal with
/// them.
class _BackGestures extends StatefulWidget {
  const _BackGestures({required this.route, required this.child});

  final _RevealRoute<dynamic> route;
  final Widget child;

  @override
  State<_BackGestures> createState() => _BackGesturesState();
}

class _BackGesturesState extends State<_BackGestures>
    with WidgetsBindingObserver {
  bool _predicting = false;
  bool _swiping = false;
  double _swiped = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Android's predictive back

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final route = widget.route;
    if (backEvent.isButtonEvent || _swiping || !route._canStartGesture) {
      return false;
    }
    _predicting = true;
    route._gestureStart();
    route._gestureUpdate(backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_predicting) widget.route._gestureUpdate(backEvent.progress);
  }

  @override
  void handleCommitBackGesture() {
    if (!_predicting) return;
    _predicting = false;
    widget.route._gestureEnd(pop: true);
  }

  @override
  void handleCancelBackGesture() {
    if (!_predicting) return;
    _predicting = false;
    widget.route._gestureEnd(pop: false);
  }

  // The swipe from the edge

  void _swipeStart(DragStartDetails details) {
    final route = widget.route;
    if (_predicting || !route._canStartGesture) return;
    _swiping = true;
    _swiped = 0;
    route._gestureStart();
  }

  void _swipeUpdate(DragUpdateDetails details, bool rtl) {
    if (!_swiping) return;
    final width = context.size?.width ?? 0;
    if (width <= 0) return;
    _swiped += (details.primaryDelta ?? 0) * (rtl ? -1 : 1);
    widget.route._gestureUpdate(_swiped / width);
  }

  void _swipeEnd(double velocity) {
    if (!_swiping) return;
    _swiping = false;
    final width = context.size?.width ?? 0;
    final far = width > 0 && _swiped / width > 0.35;
    // A flick decides, otherwise how far it got
    final pop = velocity > 300 || (velocity > -300 && far);
    widget.route._gestureEnd(pop: pop);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.route._swipes) return widget.child;
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final padding = MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;
    final width = math.max(rtl ? padding.right : padding.left, 20.0);
    return Stack(
      alignment: Alignment.topLeft,
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned(
          left: rtl ? null : 0,
          right: rtl ? 0 : null,
          top: 0,
          bottom: 0,
          width: width,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragStart: _swipeStart,
            onHorizontalDragUpdate: (details) => _swipeUpdate(details, rtl),
            onHorizontalDragEnd: (details) =>
                _swipeEnd((details.primaryVelocity ?? 0) * (rtl ? -1 : 1)),
            onHorizontalDragCancel: () => _swipeEnd(0),
          ),
        ),
      ],
    );
  }
}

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
/// widget so tapping it opens the page. For the `Navigator.pages` API and
/// go_router there is [CircleRevealPage].
class CircleRevealRoute<T> extends PageRoute<T> with _RevealRoute<T> {
  /// A page that opens out of [origin].
  CircleRevealRoute({
    required this.builder,
    required this.origin,
    this.style = const RevealStyle(),
    this.backGesture = RevealBackGesture.platform,
    this.maintainState = true,
    super.settings,
    super.requestFocus,
    super.fullscreenDialog,
    super.allowSnapshotting,
  });

  /// Builds the page.
  final WidgetBuilder builder;

  /// Where the circle starts and ends.
  @override
  final RevealOrigin origin;

  /// How it looks and moves.
  @override
  final RevealStyle style;

  /// Which gestures close the page.
  @override
  final RevealBackGesture backGesture;

  @override
  final bool maintainState;

  @override
  String? get barrierLabel => null;

  @override
  bool get _fitsContent => false;

  @override
  bool get _swipesLikeThePlatform => !fullscreenDialog;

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
}

/// A [Page] that opens in a circle growing out of [origin], for
/// `Navigator.pages` and for routers built on it.
///
/// With go_router, hand the origin over as `extra`:
///
/// ```dart
/// GoRoute(
///   path: '/details',
///   pageBuilder: (context, state) => CircleRevealPage(
///     key: state.pageKey,
///     origin: state.extra! as RevealOrigin,
///     child: const DetailsScreen(),
///   ),
/// )
///
/// // and where you navigate
/// context.push('/details', extra: RevealOrigin.fromContext(context));
/// ```
class CircleRevealPage<T> extends Page<T> {
  /// A page that opens out of [origin].
  const CircleRevealPage({
    required this.child,
    required this.origin,
    this.style = const RevealStyle(),
    this.backGesture = RevealBackGesture.platform,
    this.haptic = RevealHaptic.none,
    this.maintainState = true,
    this.fullscreenDialog = false,
    this.allowSnapshotting = true,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  /// The page itself.
  final Widget child;

  /// Where the circle starts and ends.
  final RevealOrigin origin;

  /// How it looks and moves.
  final RevealStyle style;

  /// Which gestures close the page.
  final RevealBackGesture backGesture;

  /// The vibration when the page opens.
  final RevealHaptic haptic;

  /// Same as [ModalRoute.maintainState].
  final bool maintainState;

  /// Same as [PageRoute.fullscreenDialog].
  final bool fullscreenDialog;

  /// Same as [TransitionRoute.allowSnapshotting].
  final bool allowSnapshotting;

  @override
  Route<T> createRoute(BuildContext context) => _PagedRevealRoute<T>(this);
}

// Reads everything from its page, so a rebuilt page updates the route
class _PagedRevealRoute<T> extends CircleRevealRoute<T> {
  _PagedRevealRoute(CircleRevealPage<T> page)
    : super(
        settings: page,
        builder: (context) => page.child,
        origin: page.origin,
        allowSnapshotting: page.allowSnapshotting,
      );

  CircleRevealPage<T> get _page => settings as CircleRevealPage<T>;

  @override
  WidgetBuilder get builder =>
      (context) => _page.child;

  @override
  RevealOrigin get origin => _page.origin;

  @override
  RevealStyle get style => _page.style;

  @override
  RevealBackGesture get backGesture => _page.backGesture;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  TickerFuture didPush() {
    playRevealHaptic(_page.haptic);
    return super.didPush();
  }
}

/// A dialog, a bottom sheet or a menu that opens out of [origin] in a
/// growing circle, and goes back into it when it closes.
///
/// [builder] returns the dialog the way it would for `showDialog`: a
/// Material `AlertDialog` or `Dialog`, a Cupertino alert, or your own card.
/// The circle is sized to that card, not to the screen. [placement] says
/// where the card goes.
///
/// [showCircleRevealDialog], [showCircleRevealSheet] and
/// [showCircleRevealMenu] do the same in one call.
class CircleRevealDialogRoute<T> extends PopupRoute<T> with _RevealRoute<T> {
  /// A dialog that opens out of [origin].
  CircleRevealDialogRoute({
    required this.builder,
    required this.origin,
    this.style = const RevealStyle.dialog(),
    this.placement = RevealPlacement.dialog,
    this.backGesture = RevealBackGesture.platform,
    this.barrierDismissible = true,
    this.barrierLabel,
    this.useSafeArea = true,
    this.anchorPoint,
    super.settings,
    super.requestFocus,
    super.traversalEdgeBehavior,
  });

  /// Builds the dialog.
  final WidgetBuilder builder;

  /// Where the circle starts and ends.
  @override
  final RevealOrigin origin;

  /// How it looks and moves.
  @override
  final RevealStyle style;

  /// Where what [builder] returns is put.
  final RevealPlacement placement;

  /// Which gestures close it.
  @override
  final RevealBackGesture backGesture;

  /// Whether the dialog avoids the notch, the status bar and the like. A
  /// menu always does.
  final bool useSafeArea;

  /// On a screen with a hinge or a fold, the dialog goes on the part of the
  /// screen this point is on. The origin's center by default.
  final Offset? anchorPoint;

  @override
  final bool barrierDismissible;

  @override
  final String? barrierLabel;

  @override
  bool get _fitsContent => true;

  @override
  bool get _swipesLikeThePlatform => false;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget content = Builder(builder: builder);
    switch (placement) {
      case RevealPlacement.dialog:
        if (useSafeArea) content = SafeArea(child: content);
      case RevealPlacement.sheet:
        content = Align(alignment: Alignment.bottomCenter, child: content);
        if (useSafeArea) content = SafeArea(child: content);
      case RevealPlacement.menu:
        content = CustomSingleChildLayout(
          delegate: _MenuLayout(
            anchor: _originInNavigator,
            padding: MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero,
            rtl: Directionality.maybeOf(context) == TextDirection.rtl,
          ),
          child: content,
        );
    }
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: DisplayFeatureSubScreen(
        anchorPoint: anchorPoint ?? _anchor,
        child: content,
      ),
    );
  }
}

/// Puts a menu next to the widget it came from, inside the screen.
class _MenuLayout extends SingleChildLayoutDelegate {
  _MenuLayout({required this.anchor, required this.padding, required this.rtl});

  final Rect? anchor;
  final EdgeInsets padding;
  final bool rtl;

  // Kept free between the menu and the screen's edges, and the origin
  static const double _margin = 8;
  static const double _gap = 4;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints.loose(
      Size(
        math.max(constraints.maxWidth - padding.horizontal - _margin * 2, 0),
        math.max(constraints.maxHeight - padding.vertical - _margin * 2, 0),
      ),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final anchor =
        this.anchor ??
        Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);
    final left = padding.left + _margin;
    final top = padding.top + _margin;
    final right = size.width - padding.right - _margin - childSize.width;
    final bottom = size.height - padding.bottom - _margin - childSize.height;

    final x = rtl ? anchor.right - childSize.width : anchor.left;
    final below = anchor.bottom + _gap;
    final y = below <= bottom ? below : anchor.top - _gap - childSize.height;
    return Offset(
      x.clamp(left, math.max(left, right)),
      y.clamp(top, math.max(top, bottom)),
    );
  }

  @override
  bool shouldRelayout(_MenuLayout oldDelegate) =>
      oldDelegate.anchor != anchor ||
      oldDelegate.padding != padding ||
      oldDelegate.rtl != rtl;
}

/// The origin for something opened from code with no `from`.
///
/// The widget [context] belongs to, unless that is most of the screen or
/// can't be measured: a page's own context says nothing about where the
/// finger was. Then the last tap, and null when there was none.
RevealOrigin? _originFor(BuildContext context) {
  final tap = RevealOrigin.lastTap();
  final own = RevealOrigin.fromContext(context);
  final rect = own.measure();
  if (rect == null) return tap;
  final screen = Navigator.maybeOf(
    context,
    rootNavigator: true,
  )?.context.findRenderObject();
  if (screen is RenderBox && screen.hasSize) {
    final size = screen.size;
    if (rect.width >= size.width * 0.7 && rect.height >= size.height * 0.5) {
      return tap;
    }
  }
  return own;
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
/// When [context] is a whole screen, the circle starts at the last tap, see
/// [RevealOrigin.lastTap]. The page keeps the themes around [context].
/// Completes with the value the page is popped with.
Future<T?> pushCircleReveal<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
  RevealOrigin? from,
  RevealStyle style = const RevealStyle(),
  RevealBackGesture backGesture = RevealBackGesture.platform,
  RevealHaptic haptic = RevealHaptic.none,
  bool rootNavigator = false,
  RouteSettings? settings,
  bool fullscreenDialog = false,
  bool maintainState = true,
}) {
  final navigator = Navigator.of(context, rootNavigator: rootNavigator);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final origin =
      from ?? _originFor(context) ?? RevealOrigin.fromContext(context);
  playRevealHaptic(haptic);
  return navigator.push<T>(
    CircleRevealRoute<T>(
      builder: (context) => themes.wrap(Builder(builder: builder)),
      origin: origin,
      style: style,
      backGesture: backGesture,
      settings: settings,
      fullscreenDialog: fullscreenDialog,
      maintainState: maintainState,
    ),
  );
}

/// Shows [builder]'s dialog flying out of the widget [context] belongs to, or
/// out of [from] when given. It takes what `showDialog` takes and, like it,
/// completes with the value the dialog is popped with, or null when
/// dismissed.
///
/// With no [from], and a [context] that is a whole screen or can't be
/// measured, the dialog flies out of the last tap, see
/// [RevealOrigin.lastTap]. With no tap to go by either (a timer, a push
/// message) it opens as a plain dialog that fades in.
///
/// The dialog keeps the themes around [context], the way `showDialog` does.
/// [barrierColor] goes over the one in [style].
Future<T?> showCircleRevealDialog<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
  RevealOrigin? from,
  RevealStyle style = const RevealStyle.dialog(),
  RevealPlacement placement = RevealPlacement.dialog,
  RevealBackGesture backGesture = RevealBackGesture.platform,
  RevealHaptic haptic = RevealHaptic.none,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = true,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  TraversalEdgeBehavior? traversalEdgeBehavior,
  bool? requestFocus,
  @Deprecated('Use useRootNavigator, the name showDialog has for it.')
  bool? rootNavigator,
  @Deprecated('Use routeSettings, the name showDialog has for it.')
  RouteSettings? settings,
}) {
  final navigator = Navigator.of(
    context,
    rootNavigator: rootNavigator ?? useRootNavigator,
  );
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  Widget themed(BuildContext context) => themes.wrap(Builder(builder: builder));
  final label = barrierLabel ?? 'Dismiss';
  final look = barrierColor == null
      ? style
      : style.copyWith(barrierColor: barrierColor);
  final origin = from ?? _originFor(context);
  playRevealHaptic(haptic);
  if (origin == null) {
    return navigator.push<T>(
      RawDialogRoute<T>(
        pageBuilder: (context, animation, secondaryAnimation) {
          final content = themed(context);
          return switch (placement) {
            RevealPlacement.dialog =>
              useSafeArea ? SafeArea(child: content) : content,
            RevealPlacement.sheet => Align(
              alignment: Alignment.bottomCenter,
              child: useSafeArea ? SafeArea(child: content) : content,
            ),
            RevealPlacement.menu => SafeArea(child: Center(child: content)),
          };
        },
        barrierDismissible: barrierDismissible,
        barrierColor: look.barrierColor,
        barrierLabel: label,
        transitionDuration: look.duration,
        settings: routeSettings ?? settings,
        anchorPoint: anchorPoint,
        traversalEdgeBehavior: traversalEdgeBehavior,
        requestFocus: requestFocus,
      ),
    );
  }
  return navigator.push<T>(
    CircleRevealDialogRoute<T>(
      builder: themed,
      origin: origin,
      style: look,
      placement: placement,
      backGesture: backGesture,
      barrierDismissible: barrierDismissible,
      barrierLabel: label,
      useSafeArea: useSafeArea,
      anchorPoint: anchorPoint,
      settings: routeSettings ?? settings,
      traversalEdgeBehavior: traversalEdgeBehavior,
      requestFocus: requestFocus,
    ),
  );
}

/// Shows [builder]'s bottom sheet, opening out of the widget [context]
/// belongs to, or out of [from] when given. It can stand in for
/// `showModalBottomSheet`.
///
/// [builder] returns the sheet itself, a `Material` or a decorated box. Or
/// give a [backgroundColor] and the sheet draws its own rounded surface
/// under what [builder] returns.
///
/// The sheet stays above the keyboard, can be dragged down to close
/// ([enableDrag]), is at most 640 wide and, unless [isScrollControlled], at
/// most 9/16 of the screen tall. [showDragHandle] draws the small bar at
/// its top. All of that is a [RevealSheet] around your widget. Pass
/// `bare: true` for the widget alone along the bottom edge, with none of
/// it.
///
/// The sheet goes under the system's bottom inset, so pad its content
/// yourself or pass `useSafeArea: true`. Completes with the value the sheet
/// is popped with. An origin is found the way [showCircleRevealDialog]
/// finds it.
Future<T?> showCircleRevealSheet<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
  RevealOrigin? from,
  RevealStyle style = const RevealStyle.dialog(),
  RevealBackGesture backGesture = RevealBackGesture.platform,
  RevealHaptic haptic = RevealHaptic.none,
  bool enableDrag = true,
  bool showDragHandle = false,
  bool isScrollControlled = false,
  BoxConstraints? constraints,
  Color? backgroundColor,
  bool bare = false,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useSafeArea = false,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  Offset? anchorPoint,
  @Deprecated('Use useRootNavigator, the name showDialog has for it.')
  bool? rootNavigator,
  @Deprecated('Use routeSettings, the name showDialog has for it.')
  RouteSettings? settings,
}) {
  return showCircleRevealDialog<T>(
    context,
    builder: bare
        ? builder
        : (context) => RevealSheet(
            enableDrag: enableDrag,
            showDragHandle: showDragHandle,
            isScrollControlled: isScrollControlled,
            constraints: constraints,
            backgroundColor: backgroundColor,
            child: Builder(builder: builder),
          ),
    from: from,
    style: style,
    placement: RevealPlacement.sheet,
    backGesture: backGesture,
    haptic: haptic,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    useSafeArea: useSafeArea,
    useRootNavigator: rootNavigator ?? useRootNavigator,
    routeSettings: routeSettings ?? settings,
    anchorPoint: anchorPoint,
  );
}

/// Shows [builder]'s menu next to the widget [context] belongs to, or next
/// to [from] when given, opening out of it.
///
/// [builder] returns the menu's panel, as big as its items make it. It goes
/// below the widget when there is room and above it when there is not, and
/// stays inside the screen. Pop it with the picked value:
///
/// ```dart
/// final picked = await showCircleRevealMenu<String>(
///   context,
///   builder: (context) => Material(
///     child: IntrinsicWidth(
///       child: Column(
///         mainAxisSize: MainAxisSize.min,
///         children: [
///           for (final item in ['Edit', 'Share', 'Delete'])
///             ListTile(
///               title: Text(item),
///               onTap: () => Navigator.pop(context, item),
///             ),
///         ],
///       ),
///     ),
///   ),
/// );
/// ```
///
/// A Material `PopupMenuItem` works in it as it is, it pops the menu with
/// its value. Put a `Semantics(role: SemanticsRole.menu)` around the items,
/// they ask for one. An origin is found the way [showCircleRevealDialog] finds it.
Future<T?> showCircleRevealMenu<T extends Object?>(
  BuildContext context, {
  required WidgetBuilder builder,
  RevealOrigin? from,
  RevealStyle style = const RevealStyle.menu(),
  RevealBackGesture backGesture = RevealBackGesture.platform,
  RevealHaptic haptic = RevealHaptic.none,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool useRootNavigator = true,
  RouteSettings? routeSettings,
  @Deprecated('Use useRootNavigator, the name showDialog has for it.')
  bool? rootNavigator,
  @Deprecated('Use routeSettings, the name showDialog has for it.')
  RouteSettings? settings,
}) {
  return showCircleRevealDialog<T>(
    context,
    builder: builder,
    from: from,
    style: style,
    placement: RevealPlacement.menu,
    backGesture: backGesture,
    haptic: haptic,
    barrierDismissible: barrierDismissible,
    barrierColor: barrierColor,
    barrierLabel: barrierLabel,
    useRootNavigator: rootNavigator ?? useRootNavigator,
    routeSettings: routeSettings ?? settings,
  );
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
      Paint()..filterQuality = FilterQuality.low,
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
