import 'dart:async';

import 'package:circle_reveal/circle_reveal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);

final _home = ValueNotifier<Widget>(const SizedBox());

/// A bare app: a navigator on an 800x600 screen with a status bar, no
/// Material and no Cupertino.
Widget _app(Widget home, {bool reduceMotion = false}) {
  _home.value = home;
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        size: const Size(800, 600),
        padding: const EdgeInsets.only(top: 24),
        disableAnimations: reduceMotion,
      ),
      child: Navigator(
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

/// A 40x40 box in the top left corner, so its center is at (20, 20).
Widget _corner(Widget child) =>
    Align(alignment: Alignment.topLeft, child: child);

const _box = SizedBox(width: 40, height: 40, child: ColoredBox(color: _blue));

Widget _page(String text) => ColoredBox(
  color: const Color(0xFFFFFFFF),
  child: Center(child: Text(text)),
);

/// A 200x100 card in the middle of the safe area, which starts 24 below
/// the top: (300, 262) to (500, 362).
Widget _dialog(BuildContext context) => Center(
  child: Padding(
    padding: const EdgeInsets.all(8),
    child: GestureDetector(
      onTap: () => Navigator.of(context).pop('closed'),
      child: const DecoratedBox(
        decoration: BoxDecoration(color: Color(0xFFFFFFFF)),
        child: SizedBox(width: 200, height: 100, child: Text('dialog')),
      ),
    ),
  ),
);

void main() {
  group('CircleReveal', () {
    testWidgets('opens the page on tap and reports what it closed with', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<String>(
              onClosed: closed.add,
              builder: (context) => GestureDetector(
                onTap: () => Navigator.of(context).pop('done'),
                child: _page('page'),
              ),
              child: _box,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(CircleReveal<String>));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, ['done']);
    });

    testWidgets('a second tap while opening does not open twice', (
      tester,
    ) async {
      var built = 0;
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              builder: (context) {
                built++;
                return _page('page');
              },
              child: _box,
            ),
          ),
        ),
      );
      final state = tester.state<CircleRevealState<void>>(
        find.byType(CircleReveal<void>),
      );
      unawaited(state.open());
      unawaited(state.open());
      expect(state.isOpen, isTrue);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      expect(built, 1);
    });

    testWidgets('waits for onBeforeReveal, then measures the widget', (
      tester,
    ) async {
      final gate = Completer<void>();
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              onBeforeReveal: () => gate.future,
              builder: (context) => _page('page'),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('page'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
    });

    testWidgets('does nothing when disabled', (tester) async {
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              enabled: false,
              builder: (context) => _page('page'),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('triggerBuilder hands the open callback to a button', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              builder: (context) => _page('page'),
              triggerBuilder: (context, open) =>
                  GestureDetector(onTap: open, child: const Text('button')),
            ),
          ),
        ),
      );
      await tester.tap(find.text('button'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
    });

    testWidgets('going away while waiting opens nothing', (tester) async {
      final gate = Completer<void>();
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              onBeforeReveal: () => gate.future,
              builder: (context) => _page('page'),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pumpWidget(_app(const SizedBox()));
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('dialog', () {
    testWidgets('opens, and a tap outside closes it', (tester) async {
      await tester.pumpWidget(
        _app(
          _corner(CircleReveal<String>.dialog(builder: _dialog, child: _box)),
        ),
      );
      await tester.tap(find.byType(CircleReveal<String>));
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsOneWidget);

      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsNothing);
    });

    testWidgets('stays open on an outside tap when not dismissible', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<String>.dialog(
              barrierDismissible: false,
              builder: _dialog,
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<String>));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(700, 500));
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsOneWidget);
    });

    testWidgets('the solid fill ends on the card, not on the safe area', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<String>.dialog(
              style: const RevealStyle.dialog(color: _red, cornerRadius: 0),
              builder: _dialog,
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<String>));
      await tester.pump();
      // Late enough for the circle to have landed, early enough for the
      // fill to still be there
      await tester.pump(const Duration(milliseconds: 300));

      final reveal = tester.renderObject(
        find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == '_Reveal',
        ),
      );
      expect(
        reveal,
        paints..path(
          includes: const [Offset(400, 312), Offset(310, 272)],
          excludes: const [Offset(400, 100), Offset(100, 300), Offset(5, 30)],
        ),
      );
      await tester.pumpAndSettle();
    });
  });

  group('while the circle is still growing', () {
    testWidgets('a page swallows taps outside the circle', (tester) async {
      var behind = 0;
      await tester.pumpWidget(
        _app(
          Stack(
            children: [
              Align(
                alignment: Alignment.bottomRight,
                child: GestureDetector(
                  onTap: () => behind++,
                  child: const SizedBox(
                    width: 100,
                    height: 100,
                    child: Text('behind'),
                  ),
                ),
              ),
              _corner(
                CircleReveal<void>(
                  builder: (context) => _page('page'),
                  child: _box,
                ),
              ),
            ],
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tapAt(const Offset(750, 550));
      expect(behind, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('closing halfway through goes back cleanly', (tester) async {
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              style: const RevealStyle(color: _red, originColor: _blue),
              builder: (context) => _page('page'),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('every look runs start to end without errors', () {
    final styles = <String, RevealStyle>{
      'see-through': const RevealStyle(),
      'solid': const RevealStyle(color: _red, originColor: _blue),
      'start circle': const RevealStyle(start: RevealStart.circle),
      'start shape': const RevealStyle(start: RevealStart.shape),
      'solid start shape': const RevealStyle(
        color: _red,
        start: RevealStart.shape,
        originRadius: 12,
      ),
      'fly': const RevealStyle(motion: RevealMotion.fly),
      'ring and shadow': const RevealStyle(elevation: 12, edgeColor: _blue),
      'barrier': const RevealStyle(
        barrierColor: Color(0x55000000),
        barrierBlur: 6,
      ),
      'behind': const RevealStyle(behindScale: 1.2),
      'overshoot': const RevealStyle(curve: Curves.easeOutBack),
      for (final entrance in RevealEntrance.values) ...{
        'entrance ${entrance.name}': RevealStyle(entrance: entrance),
        'solid entrance ${entrance.name}': RevealStyle(
          color: _red,
          entrance: entrance,
        ),
      },
    };

    for (final entry in styles.entries) {
      testWidgets(entry.key, (tester) async {
        await tester.pumpWidget(
          _app(
            _corner(
              CircleReveal<void>(
                style: entry.value,
                builder: (context) => _page('page'),
                child: _box,
              ),
            ),
          ),
        );
        await tester.tap(find.byType(CircleReveal<void>));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        await tester.pumpAndSettle();
        expect(find.text('page'), findsOneWidget);

        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
        await tester.pumpAndSettle();
        expect(find.text('page'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('fades instead when the platform asks for less motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _corner(
          CircleReveal<void>(builder: (context) => _page('page'), child: _box),
        ),
        reduceMotion: true,
      ),
    );
    await tester.tap(find.byType(CircleReveal<void>));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.descendant(
        of: find.byType(CircleRevealTransition),
        matching: find.byType(FadeTransition),
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(find.text('page'), findsOneWidget);
  });

  group('pushCircleReveal and showCircleRevealDialog', () {
    testWidgets('open from the context they are given', (tester) async {
      late BuildContext button;
      await tester.pumpWidget(
        _app(
          _corner(
            Builder(
              builder: (context) {
                button = context;
                return _box;
              },
            ),
          ),
        ),
      );
      unawaited(
        pushCircleReveal<void>(button, builder: (context) => _page('page')),
      );
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);

      final result = showCircleRevealDialog<String>(button, builder: _dialog);
      await tester.pumpAndSettle();
      await tester.tap(find.text('dialog'));
      await tester.pumpAndSettle();
      expect(await result, 'closed');
    });
  });

  group('RevealOrigin', () {
    testWidgets('measures a widget, and a point inside it', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(_corner(SizedBox(key: key, width: 40, height: 40))),
      );
      expect(
        RevealOrigin.fromKey(key).measure(),
        const Rect.fromLTWH(0, 0, 40, 40),
      );
      expect(
        RevealOrigin.fromContext(key.currentContext!).measure(),
        const Rect.fromLTWH(0, 0, 40, 40),
      );
      expect(
        RevealOrigin.fromKey(key, at: const Offset(10, 30)).measure()!.center,
        const Offset(10, 30),
      );
    });

    testWidgets('follows the widget when it moves', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(_corner(SizedBox(key: key, width: 40, height: 40))),
      );
      final origin = RevealOrigin.fromKey(key);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.bottomRight,
            child: SizedBox(key: key, width: 40, height: 40),
          ),
        ),
      );
      expect(origin.measure(), const Rect.fromLTWH(760, 560, 40, 40));
    });

    testWidgets('remembers the last place of a widget that is gone', (
      tester,
    ) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        _app(_corner(SizedBox(key: key, width: 40, height: 40))),
      );
      final origin = RevealOrigin.fromKey(key);
      await tester.pumpWidget(_app(const SizedBox()));
      expect(origin.measure(), const Rect.fromLTWH(0, 0, 40, 40));
    });

    testWidgets('reads the corner radius off the widget', (tester) async {
      final rounded = GlobalKey();
      final round = GlobalKey();
      final clipped = GlobalKey();
      final plain = GlobalKey();
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              Padding(
                key: rounded,
                padding: EdgeInsets.zero,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: _blue,
                    borderRadius: BorderRadius.all(Radius.circular(18)),
                  ),
                  child: SizedBox(width: 100, height: 60),
                ),
              ),
              DecoratedBox(
                key: round,
                decoration: const BoxDecoration(
                  color: _blue,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox(width: 50, height: 50),
              ),
              ClipRRect(
                key: clipped,
                borderRadius: BorderRadius.circular(9),
                child: const SizedBox(width: 100, height: 60),
              ),
              SizedBox(key: plain, width: 100, height: 60),
            ],
          ),
        ),
      );
      expect(RevealOrigin.fromKey(rounded).measureCornerRadius(), 18);
      expect(RevealOrigin.fromKey(round).measureCornerRadius(), 25);
      expect(RevealOrigin.fromKey(clipped).measureCornerRadius(), 9);
      expect(RevealOrigin.fromKey(plain).measureCornerRadius(), isNull);
      expect(RevealOrigin.fromPoint(Offset.zero).measureCornerRadius(), isNull);
    });

    testWidgets('start shape begins as the widget, corners and all', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _corner(
            CircleReveal<void>(
              pressedScale: 1,
              style: const RevealStyle(color: _red, start: RevealStart.shape),
              builder: (context) => _page('page'),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: _blue,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
                child: SizedBox(width: 200, height: 100),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final reveal = tester.renderObject(
        find.byWidgetPredicate(
          (widget) => widget.runtimeType.toString() == '_Reveal',
        ),
      );
      // A 200x100 card at the top left: inside near its edges, outside in
      // its rounded corner and beyond it
      expect(
        reveal,
        paints..something((method, arguments) {
          if (method != #drawRRect) return false;
          final shape = arguments[0] as RRect;
          return shape.contains(const Offset(100, 50)) &&
              shape.contains(const Offset(195, 50)) &&
              shape.contains(const Offset(100, 96)) &&
              !shape.contains(const Offset(2, 2)) &&
              !shape.contains(const Offset(230, 50)) &&
              !shape.contains(const Offset(100, 130));
        }),
      );
      await tester.pumpAndSettle();
    });

    test('fixed spots', () {
      expect(
        RevealOrigin.fromPoint(const Offset(5, 6)).measure()!.center,
        const Offset(5, 6),
      );
      const rect = Rect.fromLTWH(1, 2, 3, 4);
      expect(const RevealOrigin.fromRect(rect).measure(), rect);
    });

    testWidgets('a key that was never attached gives nothing', (tester) async {
      expect(RevealOrigin.fromKey(GlobalKey()).measure(), isNull);
    });
  });

  group('RevealStyle', () {
    test('equality and copyWith', () {
      const style = RevealStyle();
      expect(style, const RevealStyle());
      expect(style.hashCode, const RevealStyle().hashCode);
      expect(style == const RevealStyle.dialog(), isFalse);

      final changed = style.copyWith(
        color: _red,
        entrance: RevealEntrance.blur,
        motion: RevealMotion.fly,
      );
      expect(changed.color, _red);
      expect(changed.entrance, RevealEntrance.blur);
      expect(changed.motion, RevealMotion.fly);
      expect(changed.duration, style.duration);
      expect(changed == style, isFalse);
    });

    test('dialogs fly, pages expand', () {
      expect(const RevealStyle().motion, RevealMotion.expand);
      expect(const RevealStyle.dialog().motion, RevealMotion.fly);
      expect(const RevealStyle.dialog().barrierColor, isNotNull);
    });
  });
}
