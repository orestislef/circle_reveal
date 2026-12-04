import 'dart:async';

import 'package:flutter/widgets.dart';

import 'circle_reveal_route.dart';
import 'reveal_haptic.dart';
import 'reveal_origin.dart';
import 'reveal_style.dart';

/// Builds the widget that opens a [CircleReveal], for widgets that handle
/// taps on their own like buttons. Call [open] from their `onPressed`.
typedef RevealTriggerBuilder =
    Widget Function(BuildContext context, VoidCallback open);

/// Makes any widget open a page, or a dialog, in a circle that grows out of
/// it.
///
/// ```dart
/// CircleReveal(
///   builder: (context) => const PlaceScreen(),
///   child: const PlaceMarker(),
/// )
/// ```
///
/// Tapping [child] opens the page, closing it shrinks the circle back into
/// [child], wherever it is by then. [CircleReveal.dialog] does the same with
/// a dialog.
///
/// For a widget that handles taps itself, like a button, use
/// [triggerBuilder] instead of [child] and call `open` from its callback.
/// To open from code, give it a `GlobalKey<CircleRevealState>` and call
/// [CircleRevealState.open].
class CircleReveal<T> extends StatefulWidget {
  /// Opens [builder]'s page when [child] is tapped.
  const CircleReveal({
    super.key,
    required this.builder,
    this.child,
    this.triggerBuilder,
    this.style = const RevealStyle(),
    this.onBeforeReveal,
    this.onClosed,
    this.revealFromTap = false,
    this.startAtTap = false,
    this.pressedScale = 0.94,
    this.haptic = RevealHaptic.selection,
    this.enabled = true,
    this.rootNavigator = false,
    this.routeSettings,
    this.backGesture = RevealBackGesture.platform,
  }) : _placement = null,
       barrierDismissible = true,
       barrierLabel = null,
       useSafeArea = true,
       enableDrag = true,
       showDragHandle = false,
       isScrollControlled = false,
       sheetColor = null,
       assert(
         (child == null) != (triggerBuilder == null),
         'Give CircleReveal a child or a triggerBuilder, one of the two.',
       );

  /// Opens [builder]'s dialog when [child] is tapped.
  ///
  /// [builder] returns the dialog the way it would for `showDialog`.
  const CircleReveal.dialog({
    super.key,
    required this.builder,
    this.child,
    this.triggerBuilder,
    this.style = const RevealStyle.dialog(),
    this.onBeforeReveal,
    this.onClosed,
    this.revealFromTap = false,
    this.startAtTap = false,
    this.pressedScale = 0.94,
    this.haptic = RevealHaptic.selection,
    this.enabled = true,
    this.rootNavigator = true,
    this.routeSettings,
    this.backGesture = RevealBackGesture.platform,
    this.barrierDismissible = true,
    this.barrierLabel,
    this.useSafeArea = true,
  }) : _placement = RevealPlacement.dialog,
       enableDrag = true,
       showDragHandle = false,
       isScrollControlled = false,
       sheetColor = null,
       assert(
         (child == null) != (triggerBuilder == null),
         'Give CircleReveal a child or a triggerBuilder, one of the two.',
       );

  /// Opens [builder]'s bottom sheet when [child] is tapped.
  ///
  /// [builder] returns the sheet itself. It is put along the bottom edge and
  /// goes under the system's bottom inset unless [useSafeArea] is true. It
  /// stays above the keyboard and can be dragged down to close, see
  /// [showCircleRevealSheet].
  const CircleReveal.sheet({
    super.key,
    required this.builder,
    this.child,
    this.triggerBuilder,
    this.style = const RevealStyle.dialog(),
    this.onBeforeReveal,
    this.onClosed,
    this.revealFromTap = false,
    this.startAtTap = false,
    this.pressedScale = 0.94,
    this.haptic = RevealHaptic.selection,
    this.enabled = true,
    this.rootNavigator = true,
    this.routeSettings,
    this.backGesture = RevealBackGesture.platform,
    this.barrierDismissible = true,
    this.barrierLabel,
    this.useSafeArea = false,
    this.enableDrag = true,
    this.showDragHandle = false,
    this.isScrollControlled = false,
    this.sheetColor,
  }) : _placement = RevealPlacement.sheet,
       assert(
         (child == null) != (triggerBuilder == null),
         'Give CircleReveal a child or a triggerBuilder, one of the two.',
       );

  /// Opens [builder]'s menu next to [child] when it is tapped.
  ///
  /// [builder] returns the menu's panel, as big as its items make it. Pop it
  /// with the picked value and [onClosed] gets it.
  const CircleReveal.menu({
    super.key,
    required this.builder,
    this.child,
    this.triggerBuilder,
    this.style = const RevealStyle.menu(),
    this.onBeforeReveal,
    this.onClosed,
    this.revealFromTap = false,
    this.startAtTap = false,
    this.pressedScale = 0.94,
    this.haptic = RevealHaptic.selection,
    this.enabled = true,
    this.rootNavigator = true,
    this.routeSettings,
    this.backGesture = RevealBackGesture.platform,
    this.barrierDismissible = true,
    this.barrierLabel,
  }) : _placement = RevealPlacement.menu,
       useSafeArea = true,
       enableDrag = true,
       showDragHandle = false,
       isScrollControlled = false,
       sheetColor = null,
       assert(
         (child == null) != (triggerBuilder == null),
         'Give CircleReveal a child or a triggerBuilder, one of the two.',
       );

  /// Builds what opens: the page, or the dialog, sheet or menu.
  final WidgetBuilder builder;

  /// The widget to tap. Tapping anywhere on it opens.
  final Widget? child;

  /// Builds the widget instead of [child], for widgets with their own tap
  /// handling like buttons.
  final RevealTriggerBuilder? triggerBuilder;

  /// How it looks and moves.
  final RevealStyle style;

  /// Runs after the tap and before anything opens, and the reveal waits for
  /// it. The widget is measured after it, so it can move first: center a map
  /// on the marker, scroll a card into view, load something.
  final FutureOr<void> Function()? onBeforeReveal;

  /// Called with the value the page or dialog was closed with.
  final ValueChanged<T?>? onClosed;

  /// Start the circle where the finger touched instead of at the widget's
  /// center. Nice on big widgets like cards. Only with [child].
  final bool revealFromTap;

  /// Start the circle where the finger touched, and close back into the
  /// whole widget and its shape. [revealFromTap] closes into the touched
  /// point instead. Only with [child].
  final bool startAtTap;

  /// How small [child] gets while pressed. 1 for no press effect.
  final double pressedScale;

  /// The vibration on tap.
  final RevealHaptic haptic;

  /// Whether tapping opens anything.
  final bool enabled;

  /// Push on the root navigator instead of the nearest one. Pages default to
  /// the nearest one, dialogs to the root one, like `showDialog`.
  final bool rootNavigator;

  /// Name and arguments of the route that opens.
  final RouteSettings? routeSettings;

  /// Which gestures close it: Android's predictive back, the swipe from the
  /// edge.
  final RevealBackGesture backGesture;

  /// Whether tapping outside the dialog closes it. Dialogs only.
  final bool barrierDismissible;

  /// Read by screen readers for the area outside the dialog. Dialogs only.
  final String? barrierLabel;

  /// Whether the dialog avoids the notch and the status bar. Dialogs only.
  final bool useSafeArea;

  /// Whether dragging the sheet down closes it. Sheets only.
  final bool enableDrag;

  /// Whether the sheet has the small bar at its top. Sheets only.
  final bool showDragHandle;

  /// Whether the sheet may be as tall as the screen. Sheets only.
  final bool isScrollControlled;

  /// When given, the sheet draws a rounded surface in this color under what
  /// [builder] returns. Sheets only.
  final Color? sheetColor;

  // Null for a page
  final RevealPlacement? _placement;

  @override
  State<CircleReveal<T>> createState() => CircleRevealState<T>();
}

/// Opens a [CircleReveal] from code, through a `GlobalKey`.
class CircleRevealState<T> extends State<CircleReveal<T>> {
  bool _open = false;
  bool _pressed = false;
  Offset? _tapPosition;

  /// Whether the page or dialog is opening, open, or closing.
  bool get isOpen => _open;

  /// Opens the page or dialog, the same as a tap. Completes with the value
  /// it was closed with. Does nothing while one is already open.
  Future<T?> open() async {
    if (_open || !mounted) return null;
    _open = true;
    final tapPosition = _tapPosition;
    _tapPosition = null;
    try {
      playRevealHaptic(widget.haptic);
      final before = widget.onBeforeReveal;
      if (before != null) await before();
      if (!mounted) return null;

      final fromTap = widget.child != null ? tapPosition : null;
      final origin = RevealOrigin.fromContext(
        context,
        at: widget.revealFromTap ? fromTap : null,
        startAt: widget.startAtTap && !widget.revealFromTap ? fromTap : null,
      );
      final T? result;
      switch (widget._placement) {
        case null:
          result = await pushCircleReveal<T>(
            context,
            builder: widget.builder,
            from: origin,
            style: widget.style,
            backGesture: widget.backGesture,
            rootNavigator: widget.rootNavigator,
            settings: widget.routeSettings,
          );
        case RevealPlacement.sheet:
          result = await showCircleRevealSheet<T>(
            context,
            builder: widget.builder,
            from: origin,
            style: widget.style,
            backGesture: widget.backGesture,
            enableDrag: widget.enableDrag,
            showDragHandle: widget.showDragHandle,
            isScrollControlled: widget.isScrollControlled,
            backgroundColor: widget.sheetColor,
            barrierDismissible: widget.barrierDismissible,
            barrierLabel: widget.barrierLabel,
            useSafeArea: widget.useSafeArea,
            useRootNavigator: widget.rootNavigator,
            routeSettings: widget.routeSettings,
          );
        case final placement:
          result = await showCircleRevealDialog<T>(
            context,
            builder: widget.builder,
            from: origin,
            style: widget.style,
            placement: placement,
            backGesture: widget.backGesture,
            barrierDismissible: widget.barrierDismissible,
            barrierLabel: widget.barrierLabel,
            useSafeArea: widget.useSafeArea,
            useRootNavigator: widget.rootNavigator,
            routeSettings: widget.routeSettings,
          );
      }
      widget.onClosed?.call(result);
      return result;
    } finally {
      _open = false;
    }
  }

  void _press(bool pressed) {
    if (_pressed == pressed || !mounted) return;
    setState(() => _pressed = pressed);
  }

  void _openFromCallback() {
    if (widget.enabled) unawaited(open());
  }

  @override
  Widget build(BuildContext context) {
    final triggerBuilder = widget.triggerBuilder;
    if (triggerBuilder != null) {
      return triggerBuilder(context, _openFromCallback);
    }
    final enabled = widget.enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled
            ? (details) {
                _tapPosition = details.localPosition;
                _press(true);
              }
            : null,
        onTapUp: enabled ? (_) => _press(false) : null,
        onTapCancel: enabled ? () => _press(false) : null,
        onTap: enabled ? _openFromCallback : null,
        child: AnimatedScale(
          scale: _pressed ? widget.pressedScale : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
