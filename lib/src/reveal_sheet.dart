import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// What a bottom sheet needs around its content: it stays above the
/// keyboard, is no taller and no wider than a sheet should be, and can be
/// dragged down to close.
///
/// [showCircleRevealSheet] and [CircleReveal.sheet] wrap what their builder
/// returns in one of these. Use it yourself in a route of your own:
///
/// ```dart
/// CircleRevealDialogRoute(
///   origin: origin,
///   placement: RevealPlacement.sheet,
///   builder: (context) => const RevealSheet(child: ShareSheet()),
/// )
/// ```
///
/// Dragging works on everything in the sheet that does not scroll itself. A
/// list or a `DraggableScrollableSheet` inside keeps its own drags, so give
/// such a sheet a drag handle, or a header to pull on, and set
/// [isScrollControlled].
class RevealSheet extends StatefulWidget {
  /// A sheet around [child].
  const RevealSheet({
    super.key,
    required this.child,
    this.enableDrag = true,
    this.showDragHandle = false,
    this.dragHandleColor,
    this.isScrollControlled = false,
    this.constraints,
    this.backgroundColor,
    this.borderRadius = const BorderRadius.vertical(top: Radius.circular(28)),
    this.avoidKeyboard = true,
    this.onClose,
  });

  /// The content of the sheet.
  final Widget child;

  /// Whether dragging the sheet down closes it. A drag past half of the
  /// sheet, or a quick flick, closes. Anything less lets it spring back.
  final bool enableDrag;

  /// Whether a small bar is drawn at the top to show the sheet can be
  /// dragged. With a [backgroundColor] it gets a row of its own above
  /// [child]. Without one it is drawn over the top 24 pixels of [child], so
  /// leave those free.
  final bool showDragHandle;

  /// The color of the drag handle. A half see-through grey by default,
  /// which shows on light and on dark sheets.
  final Color? dragHandleColor;

  /// Whether the sheet may be as tall as the screen. When false it is no
  /// taller than 9/16 of the screen, like a Material bottom sheet. Set it
  /// for a sheet with a `DraggableScrollableSheet` or a long form.
  final bool isScrollControlled;

  /// Limits for the size of the sheet. By default it is at most 640 wide.
  final BoxConstraints? constraints;

  /// When given, the sheet draws its own surface in this color with
  /// [borderRadius], as wide as the sheet may be, and [child] goes on it.
  /// When null, [child] is the surface.
  final Color? backgroundColor;

  /// The corners of the surface drawn with [backgroundColor].
  final BorderRadius borderRadius;

  /// Whether the sheet moves up when the keyboard opens.
  final bool avoidKeyboard;

  /// Called to close the sheet after a drag. Pops the route the sheet is in
  /// by default.
  final VoidCallback? onClose;

  /// The height a flick down needs, in pixels a second, to close the sheet.
  static const double _flick = 700;

  @override
  State<RevealSheet> createState() => _RevealSheetState();
}

class _RevealSheetState extends State<RevealSheet>
    with SingleTickerProviderStateMixin {
  final _sheet = GlobalKey();

  // How far the sheet is pulled down, as a part of its height
  late final AnimationController _pulled = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  bool _closing = false;

  @override
  void dispose() {
    _pulled.dispose();
    super.dispose();
  }

  double get _height => _sheet.currentContext?.size?.height ?? 0;

  void _dragUpdate(DragUpdateDetails details) {
    final height = _height;
    if (_closing || height <= 0) return;
    _pulled.value += (details.primaryDelta ?? 0) / height;
  }

  void _dragEnd(DragEndDetails details) {
    if (_closing) return;
    final velocity = details.primaryVelocity ?? 0;
    final close =
        velocity > RevealSheet._flick ||
        (velocity > -RevealSheet._flick && _pulled.value > 0.5);
    if (!close) {
      _pulled.animateBack(0, curve: Curves.easeOut);
      return;
    }
    _closing = true;
    final onClose = widget.onClose;
    if (onClose != null) {
      onClose();
    } else {
      Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final screen = media?.size.height ?? double.infinity;
    final keyboard = widget.avoidKeyboard
        ? media?.viewInsets.bottom ?? 0.0
        : 0.0;

    Widget sheet = widget.child;
    final handle = widget.showDragHandle
        ? SizedBox(
            height: 24,
            child: Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.dragHandleColor ?? const Color(0x66808080),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: const SizedBox(width: 32, height: 4),
              ),
            ),
          )
        : null;
    final background = widget.backgroundColor;
    if (background != null) {
      sheet = ClipRRect(
        borderRadius: widget.borderRadius,
        child: ColoredBox(
          color: background,
          child: handle == null
              ? SizedBox(width: double.infinity, child: sheet)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    handle,
                    Flexible(child: sheet),
                  ],
                ),
        ),
      );
    } else if (handle != null) {
      sheet = Stack(
        children: [
          sheet,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: handle),
          ),
        ],
      );
    }

    final limits = (widget.constraints ?? const BoxConstraints(maxWidth: 640))
        .enforce(
          BoxConstraints(
            maxHeight: widget.isScrollControlled || !screen.isFinite
                ? double.infinity
                : screen * 9 / 16,
          ),
        );
    sheet = ConstrainedBox(key: _sheet, constraints: limits, child: sheet);

    if (widget.enableDrag) {
      sheet = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: _dragUpdate,
        onVerticalDragEnd: _dragEnd,
        onVerticalDragCancel: () {
          if (!_closing) _pulled.animateBack(0, curve: Curves.easeOut);
        },
        excludeFromSemantics: true,
        // Pulled down, the sheet leaves through the bottom edge
        child: AnimatedBuilder(
          animation: _pulled,
          builder: (context, child) {
            final left = math.max(1 - _pulled.value, 0.0);
            if (left >= 1) return child!;
            return ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: left,
                child: child,
              ),
            );
          },
          child: sheet,
        ),
      );
    }

    if (media != null && keyboard > 0) {
      // The keyboard is dealt with here, what is inside need not know
      sheet = Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: MediaQuery.removeViewInsets(
          context: context,
          removeBottom: true,
          child: sheet,
        ),
      );
    }
    return sheet;
  }
}
