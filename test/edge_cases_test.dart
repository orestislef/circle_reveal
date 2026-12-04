import 'dart:async';
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:circle_reveal/circle_reveal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _white = Color(0xFFFFFFFF);

/// Solid looks, so the reveal draws its shape on the canvas and the tests
/// can see where it is.
const _solid = RevealStyle(color: _red);
const _solidDialog = RevealStyle.dialog(
  color: _red,
  curve: Curves.easeInOutCubic,
);

final _home = ValueNotifier<Widget>(const SizedBox());

/// A bare app: one navigator, no Material and no Cupertino. Pumping it
/// again with other [data] or another [home] keeps the open routes.
Widget _app(
  Widget home, {
  MediaQueryData data = const MediaQueryData(size: Size(800, 600)),
  TextDirection direction = TextDirection.ltr,
  List<NavigatorObserver> observers = const [],
}) {
  _home.value = home;
  return Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: data,
      child: Navigator(
        observers: observers,
        onGenerateRoute: (settings) => PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) =>
              ValueListenableBuilder<Widget>(
                valueListenable: _home,
                builder: (context, home, child) => home,
              ),
        ),
      ),
    ),
  );
}

const _box = SizedBox(width: 40, height: 40, child: ColoredBox(color: _blue));

/// A full page that closes with 'done' when tapped.
Widget _page(BuildContext context, [String text = 'page']) => GestureDetector(
  onTap: () => Navigator.of(context).pop('done'),
  child: ColoredBox(
    key: ValueKey(text),
    color: _white,
    child: Center(child: Text(text)),
  ),
);

/// A 200x100 card in the middle that closes with 'closed' when tapped.
Widget _dialog(BuildContext context) => Center(
  child: Padding(
    padding: const EdgeInsets.all(8),
    child: GestureDetector(
      onTap: () => Navigator.of(context).pop('closed'),
      child: const DecoratedBox(
        key: ValueKey('card'),
        decoration: BoxDecoration(color: _white),
        child: SizedBox(width: 200, height: 100, child: Text('dialog')),
      ),
    ),
  ),
);

/// The 40x40 box at [alignment] that opens a solid page, or a solid dialog.
Widget _origin({
  AlignmentGeometry alignment = Alignment.topLeft,
  bool dialog = false,
  ValueChanged<String?>? onClosed,
  bool? rootNavigator,
}) {
  return Align(
    alignment: alignment,
    child: dialog
        ? CircleReveal<String>.dialog(
            style: _solidDialog,
            onClosed: onClosed,
            rootNavigator: rootNavigator ?? true,
            builder: _dialog,
            child: _box,
          )
        : CircleReveal<String>(
            style: _solid,
            onClosed: onClosed,
            rootNavigator: rootNavigator ?? false,
            builder: _page,
            child: _box,
          ),
  );
}

final _trigger = find.byType(CircleReveal<String>);
final _card = find.byKey(const ValueKey('card'));

Future<void> _surface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

/// Taps the origin and stops on an early frame, with the shape still on it.
Future<void> _tapOpen(WidgetTester tester) async {
  await tester.tap(_trigger);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 10));
}

/// Taps [target] to close and stops just before the end of the way back.
Future<void> _tapClose(
  WidgetTester tester,
  Finder target,
  RevealStyle style,
) async {
  await tester.tap(target);
  await tester.pump();
  await tester.pump(style.reverseDuration * 0.96);
}

RenderObject _reveal(WidgetTester tester) => tester.renderObject(
  find
      .byWidgetPredicate((widget) => widget.runtimeType.toString() == '_Reveal')
      .last,
);

/// The reveal draws its shape not much bigger than the 40x40 origin and
/// centered on [point], in the reveal's own coordinates.
PaintPattern _paintsOriginAt(Offset point) {
  return paints..something((method, arguments) {
    final Rect rect;
    if (method == #drawRRect) {
      rect = (arguments[0] as RRect).outerRect;
    } else if (method == #drawCircle) {
      rect = Rect.fromCircle(
        center: arguments[0] as Offset,
        radius: arguments[1] as double,
      );
    } else if (method == #drawPath) {
      rect = (arguments[0] as Path).getBounds();
    } else {
      return false;
    }
    return (rect.center - point).distance <= 6 && rect.longestSide <= 80;
  });
}

class _Pushes extends NavigatorObserver {
  int count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

void main() {
  group('right to left', () {
    testWidgets('a page opens out of the origin and closes with its value', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(
          _origin(
            alignment: AlignmentDirectional.topStart,
            onClosed: closed.add,
          ),
          direction: TextDirection.rtl,
        ),
      );
      expect(tester.getCenter(_trigger), const Offset(780, 20));

      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 20)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);

      await _tapClose(tester, find.text('page'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 20)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, ['done']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog opens out of the origin and closes with its value', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(
          _origin(
            alignment: AlignmentDirectional.bottomStart,
            dialog: true,
            onClosed: closed.add,
          ),
          direction: TextDirection.rtl,
        ),
      );
      expect(tester.getCenter(_trigger), const Offset(780, 580));

      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 580)));
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(400, 300));

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 580)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(closed, ['closed']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the corner radius of a directional shape is read', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(
          Align(
            alignment: AlignmentDirectional.topStart,
            child: DecoratedBox(
              key: key,
              decoration: const BoxDecoration(
                color: _blue,
                borderRadius: BorderRadiusDirectional.only(
                  topEnd: Radius.circular(16),
                ),
              ),
              child: const SizedBox(width: 100, height: 60),
            ),
          ),
          direction: TextDirection.rtl,
        ),
      );
      // The end side is the left one here
      expect(RevealOrigin.fromKey(key).measureCornerRadius(), 16);
    });
  });

  group('screen sizes', () {
    const sizes = <String, Size>{
      'tablet landscape': Size(1280, 800),
      'tablet portrait': Size(800, 1280),
      'tiny portrait': Size(320, 480),
      'tiny landscape': Size(480, 320),
    };

    for (final entry in sizes.entries) {
      final size = entry.value;
      final corner = Offset(size.width - 20, size.height - 20);

      testWidgets('page on a ${entry.key} screen', (tester) async {
        await _surface(tester, size);
        await tester.pumpWidget(
          _app(
            _origin(alignment: Alignment.bottomRight),
            data: MediaQueryData(size: size),
          ),
        );
        await _tapOpen(tester);
        expect(_reveal(tester), _paintsOriginAt(corner));
        await tester.pumpAndSettle();
        expect(
          tester.getRect(find.byKey(const ValueKey('page'))),
          Offset.zero & size,
        );

        await _tapClose(tester, find.text('page'), _solid);
        expect(_reveal(tester), _paintsOriginAt(corner));
        await tester.pumpAndSettle();
        expect(find.text('page'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('dialog on a ${entry.key} screen', (tester) async {
        await _surface(tester, size);
        await tester.pumpWidget(
          _app(
            _origin(alignment: Alignment.bottomRight, dialog: true),
            data: MediaQueryData(size: size),
          ),
        );
        await _tapOpen(tester);
        expect(_reveal(tester), _paintsOriginAt(corner));
        await tester.pumpAndSettle();
        expect(tester.getCenter(_card), size.center(Offset.zero));

        await _tapClose(tester, _card, _solidDialog);
        expect(_reveal(tester), _paintsOriginAt(corner));
        await tester.pumpAndSettle();
        expect(_card, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a page open during a rotation closes into the new place', (
      tester,
    ) async {
      const portrait = Size(400, 800);
      const landscape = Size(800, 400);
      Widget app(Size size) => _app(
        _origin(alignment: Alignment.bottomRight),
        data: MediaQueryData(size: size),
      );

      await _surface(tester, portrait);
      await tester.pumpWidget(app(portrait));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(380, 780)));
      await tester.pumpAndSettle();

      await tester.binding.setSurfaceSize(landscape);
      await tester.pumpWidget(app(landscape));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('page'))),
        Offset.zero & landscape,
      );

      await _tapClose(tester, find.text('page'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 380)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.getCenter(_trigger), const Offset(780, 380));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a rotation halfway through opening', (tester) async {
      const portrait = Size(400, 800);
      const landscape = Size(800, 400);
      Widget app(Size size) => _app(
        _origin(alignment: Alignment.bottomRight),
        data: MediaQueryData(size: size),
      );

      await _surface(tester, portrait);
      await tester.pumpWidget(app(portrait));
      await _tapOpen(tester);
      await tester.pump(const Duration(milliseconds: 150));

      await tester.binding.setSurfaceSize(landscape);
      await tester.pumpWidget(app(landscape));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog open during a rotation closes into the new place', (
      tester,
    ) async {
      const portrait = Size(400, 800);
      const landscape = Size(800, 400);
      Widget app(Size size) => _app(
        _origin(alignment: Alignment.bottomRight, dialog: true),
        data: MediaQueryData(size: size),
      );

      await _surface(tester, portrait);
      await tester.pumpWidget(app(portrait));
      await _tapOpen(tester);
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(200, 400));

      await tester.binding.setSurfaceSize(landscape);
      await tester.pumpWidget(app(landscape));
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(400, 200));

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 380)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('foldable with a vertical hinge', () {
    const folded = MediaQueryData(
      size: Size(800, 600),
      displayFeatures: [
        DisplayFeature(
          bounds: Rect.fromLTWH(390, 0, 20, 600),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ],
    );

    testWidgets('a dialog sits in the half its origin is in, left', (
      tester,
    ) async {
      await tester.pumpWidget(_app(_origin(dialog: true), data: folded));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(195, 300));
      expect(tester.getRect(_card).right, lessThanOrEqualTo(390));

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog sits in the half its origin is in, right', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _origin(alignment: Alignment.topRight, dialog: true),
          data: folded,
        ),
      );
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 20)));
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(605, 300));
      expect(tester.getRect(_card).left, greaterThanOrEqualTo(410));

      await tester.tap(_card);
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page still covers both halves', (tester) async {
      await tester.pumpWidget(_app(_origin(), data: folded));
      await _tapOpen(tester);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('page'))),
        const Rect.fromLTWH(0, 0, 800, 600),
      );
      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('keyboard open', () {
    const keyboard = MediaQueryData(
      size: Size(800, 600),
      viewInsets: EdgeInsets.only(bottom: 300),
    );

    testWidgets('a dialog opens and closes', (tester) async {
      await tester.pumpWidget(_app(_origin(dialog: true), data: keyboard));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(_card, findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(_card);
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog that makes room for it, on a tiny screen', (
      tester,
    ) async {
      const size = Size(320, 480);
      await _surface(tester, size);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>.dialog(
              style: _solidDialog,
              builder: (context) => Padding(
                padding: MediaQuery.viewInsetsOf(context),
                child: _dialog(context),
              ),
              child: _box,
            ),
          ),
          data: const MediaQueryData(
            size: size,
            viewInsets: EdgeInsets.only(bottom: 300),
          ),
        ),
      );
      await _tapOpen(tester);
      await tester.pumpAndSettle();
      // 180 are left above the keyboard, the card is in the middle of them
      expect(tester.getCenter(_card), const Offset(160, 90));
      expect(tester.takeException(), isNull);

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page that makes room for it opens and closes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>(
              style: _solid,
              builder: (context) => Padding(
                padding: MediaQuery.viewInsetsOf(context),
                child: _page(context),
              ),
              child: _box,
            ),
          ),
          data: keyboard,
        ),
      );
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('page'))),
        const Rect.fromLTWH(0, 0, 800, 300),
      );

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the keyboard closing while a dialog is open', (tester) async {
      Widget app(MediaQueryData data) => _app(
        Align(
          alignment: Alignment.topLeft,
          child: CircleReveal<String>.dialog(
            style: _solidDialog,
            builder: (context) => Padding(
              padding: MediaQuery.viewInsetsOf(context),
              child: _dialog(context),
            ),
            child: _box,
          ),
        ),
        data: data,
      );
      await tester.pumpWidget(app(keyboard));
      await _tapOpen(tester);
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(400, 150));

      await tester.pumpWidget(app(const MediaQueryData(size: Size(800, 600))));
      await tester.pumpAndSettle();
      expect(tester.getCenter(_card), const Offset(400, 300));

      await tester.tap(_card);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('text scale 2.0', () {
    const big = MediaQueryData(
      size: Size(320, 480),
      textScaler: TextScaler.linear(2),
    );

    Widget textCard(BuildContext context) => Center(
      child: GestureDetector(
        onTap: () => Navigator.of(context).pop('closed'),
        child: const DecoratedBox(
          key: ValueKey('card'),
          decoration: BoxDecoration(color: _white),
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text('a dialog with some text'),
          ),
        ),
      ),
    );

    testWidgets('a dialog grows with its text and stays on the screen', (
      tester,
    ) async {
      await _surface(tester, big.size);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>.dialog(
              style: _solidDialog,
              builder: textCard,
              child: _box,
            ),
          ),
          data: big,
        ),
      );
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.text('a dialog with some text')).height,
        greaterThan(40),
      );
      final card = tester.getRect(_card);
      expect((Offset.zero & big.size).contains(card.topLeft), isTrue);
      expect(card.right, lessThanOrEqualTo(320));
      expect(card.center, const Offset(160, 240));
      expect(tester.takeException(), isNull);

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page opens and closes', (tester) async {
      await _surface(tester, big.size);
      await tester.pumpWidget(_app(_origin(), data: big));
      await _tapOpen(tester);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.text('page')).height, greaterThan(20));

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('origin in a list', () {
    /// Thirty rows of 100, the origin is at the left of the third one, so
    /// its center starts at (20, 250).
    Widget list(
      ScrollController controller, {
      bool dialog = false,
      ValueChanged<String?>? onClosed,
    }) {
      return ListView(
        controller: controller,
        children: [
          for (var i = 0; i < 30; i++)
            SizedBox(
              height: 100,
              child: i == 2
                  ? _origin(
                      alignment: Alignment.centerLeft,
                      dialog: dialog,
                      onClosed: onClosed,
                    )
                  : Text('row $i'),
            ),
        ],
      );
    }

    testWidgets('a page closes into where the row scrolled to', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(list(controller)));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 250)));
      await tester.pumpAndSettle();

      controller.jumpTo(150);
      await tester.pump();

      await _tapClose(tester, find.text('page'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 100)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page closes cleanly when the row is scrolled away', (
      tester,
    ) async {
      final closed = <String?>[];
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(list(controller, onClosed: closed.add)));
      await _tapOpen(tester);
      await tester.pumpAndSettle();

      controller.jumpTo(1500);
      await tester.pump();

      await tester.tap(find.text('page'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(_trigger, findsNothing);
      expect(closed, ['done']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog closes into the last place of a row scrolled away', (
      tester,
    ) async {
      final closed = <String?>[];
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(list(controller, dialog: true, onClosed: closed.add)),
      );
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 250)));
      await tester.pumpAndSettle();

      // The origin is only measured while the reveal moves, so the last
      // place it knows is the one it opened from, not where the row went
      controller.jumpTo(150);
      await tester.pump();
      controller.jumpTo(1500);
      await tester.pump();
      expect(_trigger, findsNothing);

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 250)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(closed, ['closed']);
      expect(tester.takeException(), isNull);
    });
  });

  group('origin removed while open', () {
    testWidgets('a page closes into where it was', (tester) async {
      final closed = <String?>[];
      await tester.pumpWidget(_app(_origin(onClosed: closed.add)));
      await _tapOpen(tester);
      await tester.pumpAndSettle();

      await tester.pumpWidget(_app(const SizedBox()));
      await tester.pump();
      expect(_trigger, findsNothing);
      expect(find.text('page'), findsOneWidget);

      await _tapClose(tester, find.text('page'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, ['done']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog closes into where it was', (tester) async {
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(_origin(dialog: true, onClosed: closed.add)),
      );
      await _tapOpen(tester);
      await tester.pumpAndSettle();

      await tester.pumpWidget(_app(const SizedBox()));
      await tester.pump();
      expect(_trigger, findsNothing);
      expect(_card, findsOneWidget);

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(closed, ['closed']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('removed halfway through opening', (tester) async {
      await tester.pumpWidget(_app(_origin()));
      await _tapOpen(tester);
      await tester.pump(const Duration(milliseconds: 100));

      await tester.pumpWidget(_app(const SizedBox()));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('nested navigator', () {
    final inner = GlobalKey<NavigatorState>();

    /// A 400x300 navigator at (200, 100) with the origin in its top left
    /// corner, at (220, 120) on the screen.
    Widget nested({required bool dialog, required bool rootNavigator}) {
      return Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 200, top: 100),
          child: SizedBox(
            width: 400,
            height: 300,
            child: Navigator(
              key: inner,
              onGenerateRoute: (settings) => PageRouteBuilder<void>(
                settings: settings,
                pageBuilder: (context, animation, secondaryAnimation) =>
                    _origin(dialog: dialog, rootNavigator: rootNavigator),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('a page stays inside the nearest navigator', (tester) async {
      await tester.pumpWidget(
        _app(nested(dialog: false, rootNavigator: false)),
      );
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(inner), matching: find.text('page')),
        findsOneWidget,
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('page'))),
        const Rect.fromLTWH(200, 100, 400, 300),
      );
      expect(inner.currentState!.canPop(), isTrue);

      await _tapClose(tester, find.text('page'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page covers the screen with rootNavigator', (tester) async {
      await tester.pumpWidget(_app(nested(dialog: false, rootNavigator: true)));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(220, 120)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(inner), matching: find.text('page')),
        findsNothing,
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('page'))),
        const Rect.fromLTWH(0, 0, 800, 600),
      );
      expect(inner.currentState!.canPop(), isFalse);

      await _tapClose(tester, find.text('page'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(220, 120)));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog is on the root navigator by default', (tester) async {
      await tester.pumpWidget(_app(nested(dialog: true, rootNavigator: true)));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(220, 120)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(inner), matching: _card),
        findsNothing,
      );
      expect(tester.getCenter(_card), const Offset(400, 300));

      await _tapClose(tester, _card, _solidDialog);
      expect(_reveal(tester), _paintsOriginAt(const Offset(220, 120)));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog stays inside without rootNavigator', (tester) async {
      await tester.pumpWidget(_app(nested(dialog: true, rootNavigator: false)));
      await _tapOpen(tester);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byKey(inner), matching: _card),
        findsOneWidget,
      );
      expect(tester.getCenter(_card), const Offset(400, 250));

      // Outside the inner navigator there is no barrier to tap
      await tester.tapAt(const Offset(700, 550));
      await tester.pumpAndSettle();
      expect(_card, findsOneWidget);

      await tester.tapAt(const Offset(580, 380));
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('taps and timing', () {
    testWidgets('a very fast double tap opens one page', (tester) async {
      final pushes = _Pushes();
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(_origin(onClosed: closed.add), observers: [pushes]),
      );
      expect(pushes.count, 1);

      await tester.tap(_trigger);
      await tester.tap(_trigger);
      await tester.pump();
      await tester.tap(_trigger, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 30));
      await tester.tap(_trigger, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(pushes.count, 2);
      expect(find.text('page'), findsOneWidget);

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, ['done']);
    });

    testWidgets('a very fast double tap opens one dialog', (tester) async {
      final pushes = _Pushes();
      await tester.pumpWidget(_app(_origin(dialog: true), observers: [pushes]));
      await tester.tap(_trigger);
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      expect(pushes.count, 2);
      expect(_card, findsOneWidget);

      await tester.tap(_card);
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
    });

    testWidgets('it opens again after it closed', (tester) async {
      final pushes = _Pushes();
      await tester.pumpWidget(_app(_origin(), observers: [pushes]));
      for (var i = 0; i < 2; i++) {
        await tester.tap(_trigger);
        await tester.pumpAndSettle();
        await tester.tap(find.text('page'));
        await tester.pumpAndSettle();
      }
      expect(pushes.count, 3);
      expect(tester.takeException(), isNull);
    });

    for (final dialog in [false, true]) {
      final name = dialog ? 'dialog' : 'page';
      final style = dialog ? _solidDialog : _solid;

      testWidgets('popping a $name halfway through opening', (tester) async {
        final closed = <String?>[];
        await tester.pumpWidget(
          _app(_origin(dialog: dialog, onClosed: closed.add)),
        );
        await tester.tap(_trigger);
        await tester.pump();
        await tester.pump(style.duration * 0.5);

        tester.state<NavigatorState>(find.byType(Navigator)).pop('half');
        await tester.pump();
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 40));
          expect(tester.takeException(), isNull);
        }
        await tester.pumpAndSettle();
        expect(find.text(name), findsNothing);
        expect(closed, ['half']);

        // And it is ready for the next tap
        await tester.tap(_trigger);
        await tester.pumpAndSettle();
        expect(find.text(name), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('popping on the first frame', (tester) async {
      final closed = <String?>[];
      await tester.pumpWidget(_app(_origin(onClosed: closed.add)));
      await tester.tap(_trigger);
      await tester.pump();
      tester.state<NavigatorState>(find.byType(Navigator)).pop('early');
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, ['early']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a second reveal on top of the first', (tester) async {
      final closed = <String>[];
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>(
              key: const ValueKey('first'),
              style: _solid,
              onClosed: (value) => closed.add('first $value'),
              builder: (context) => Stack(
                children: [
                  Positioned.fill(child: _page(context, 'one')),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: CircleReveal<String>(
                      key: const ValueKey('second'),
                      style: _solid,
                      onClosed: (value) => closed.add('second $value'),
                      builder: (context) => _page(context, 'two'),
                      child: _box,
                    ),
                  ),
                ],
              ),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('first')));
      await tester.pumpAndSettle();
      expect(find.text('one'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('second')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 580)));
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);

      await _tapClose(tester, find.text('two'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(780, 580)));
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
      expect(find.text('one'), findsOneWidget);

      await _tapClose(tester, find.text('one'), _solid);
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 20)));
      await tester.pumpAndSettle();
      expect(find.text('one'), findsNothing);
      expect(closed, ['second done', 'first done']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a second one opened while the first still opens', (
      tester,
    ) async {
      final second = GlobalKey<CircleRevealState<String>>();
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              _origin(),
              Align(
                alignment: Alignment.bottomRight,
                child: CircleReveal<String>(
                  key: second,
                  style: _solid,
                  builder: (context) => _page(context, 'two'),
                  child: _box,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<String>).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      unawaited(second.currentState!.open());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      await tester.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      navigator.pop();
      await tester.pumpAndSettle();
      expect(find.text('two'), findsNothing);
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog on top of a page', (tester) async {
      final closed = <String>[];
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>(
              key: const ValueKey('first'),
              style: _solid,
              onClosed: (value) => closed.add('page $value'),
              builder: (context) => Stack(
                children: [
                  Positioned.fill(child: _page(context)),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: CircleReveal<String>.dialog(
                      key: const ValueKey('second'),
                      style: _solidDialog,
                      onClosed: (value) => closed.add('dialog $value'),
                      builder: _dialog,
                      child: _box,
                    ),
                  ),
                ],
              ),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('first')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('second')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      expect(_reveal(tester), _paintsOriginAt(const Offset(20, 580)));
      await tester.pumpAndSettle();
      expect(_card, findsOneWidget);
      expect(find.text('page'), findsOneWidget);

      await tester.tap(_card);
      await tester.pumpAndSettle();
      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(closed, ['dialog closed', 'page done']);
      expect(tester.takeException(), isNull);
    });
  });

  group('disableAnimations', () {
    const still = MediaQueryData(size: Size(800, 600), disableAnimations: true);
    final reveals = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_Reveal',
    );
    final fades = find.descendant(
      of: find.byType(CircleRevealTransition),
      matching: find.byType(FadeTransition),
    );

    testWidgets('a page fades in and out and closes with its value', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(_app(_origin(onClosed: closed.add), data: still));
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(reveals, findsNothing);
      expect(fades, findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);

      await tester.tap(find.text('page'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(reveals, findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, ['done']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a dialog fades in and out and closes with its value', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(_origin(dialog: true, onClosed: closed.add), data: still),
      );
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(reveals, findsNothing);
      expect(fades, findsOneWidget);
      // No flying either, the card is in its place from the start
      expect(tester.getCenter(_card), const Offset(400, 300));
      await tester.pumpAndSettle();

      await tester.tap(_card);
      await tester.pumpAndSettle();
      expect(_card, findsNothing);
      expect(closed, ['closed']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('turned on while a page is open keeps the page', (
      tester,
    ) async {
      var built = 0;
      Widget app(MediaQueryData data) => _app(
        Align(
          alignment: Alignment.topLeft,
          child: CircleReveal<String>(
            style: _solid,
            builder: (context) =>
                _Counted(onInit: () => built++, child: _page(context)),
            child: _box,
          ),
        ),
        data: data,
      );
      await tester.pumpWidget(app(const MediaQueryData(size: Size(800, 600))));
      await _tapOpen(tester);
      expect(reveals, findsOneWidget);
      await tester.pumpAndSettle();

      await tester.pumpWidget(app(still));
      await tester.pump();
      expect(reveals, findsNothing);
      expect(fades, findsOneWidget);
      expect(built, 1);

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}

class _Counted extends StatefulWidget {
  const _Counted({required this.onInit, required this.child});

  final VoidCallback onInit;
  final Widget child;

  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
