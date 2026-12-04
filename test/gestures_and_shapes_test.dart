import 'package:circle_reveal/circle_reveal.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _red = Color(0xFFFF0000);
const _blue = Color(0xFF0000FF);
const _white = Color(0xFFFFFFFF);

final _home = ValueNotifier<Widget>(const SizedBox());

/// A bare app: a navigator on an 800x600 screen, no Material and no
/// Cupertino.
Widget _app(Widget home, {TextDirection direction = TextDirection.ltr}) {
  _home.value = home;
  return Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(800, 600)),
      child: RepaintBoundary(
        child: ColoredBox(
          color: const Color(0xFFEEEEEE),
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
      ),
    ),
  );
}

const _box = SizedBox(width: 40, height: 40, child: ColoredBox(color: _blue));

Widget _page(BuildContext context) => GestureDetector(
  onTap: () => Navigator.of(context).pop('done'),
  child: const ColoredBox(
    color: _white,
    child: Center(child: Text('page')),
  ),
);

/// A page opened from a 40x40 box in the top left corner.
Widget _opener({
  RevealStyle style = const RevealStyle(),
  RevealBackGesture backGesture = RevealBackGesture.platform,
  ValueChanged<String?>? onClosed,
}) {
  return Align(
    alignment: Alignment.topLeft,
    child: CircleReveal<String>(
      style: style,
      backGesture: backGesture,
      onClosed: onClosed,
      builder: _page,
      child: _box,
    ),
  );
}

final _trigger = find.byType(CircleReveal<String>);

double _progress(WidgetTester tester) =>
    ModalRoute.of(tester.element(find.text('page')))!.animation!.value;

/// What Android sends while a predictive back gesture runs.
Future<void> _back(
  WidgetTester tester,
  String method, [
  double? progress,
]) async {
  final call = MethodCall(
    method,
    progress == null
        ? null
        : <String, Object?>{
            'touchOffset': <double>[5, 300],
            'progress': progress,
            'swipeEdge': 0,
          },
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/backgesture',
    const StandardMethodCodec().encodeMethodCall(call),
    (_) {},
  );
  await tester.pump();
}

void main() {
  group('predictive back', () {
    testWidgets('moves the reveal with the finger and closes on commit', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(_app(_opener(onClosed: closed.add)));
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      expect(_progress(tester), 1);

      await _back(tester, 'startBackGesture', 0);
      await _back(tester, 'updateBackGestureProgress', 0.5);
      final half = _progress(tester);
      expect(half, lessThan(1));
      expect(half, greaterThan(0.5));

      await _back(tester, 'updateBackGestureProgress', 1);
      expect(_progress(tester), lessThan(half));
      expect(find.text('page'), findsOneWidget);

      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
      expect(closed, [null]);
    });

    testWidgets('opens back up when the gesture is cancelled', (tester) async {
      await tester.pumpWidget(_app(_opener()));
      await tester.tap(_trigger);
      await tester.pumpAndSettle();

      await _back(tester, 'startBackGesture', 0);
      await _back(tester, 'updateBackGestureProgress', 0.8);
      expect(_progress(tester), lessThan(1));

      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      expect(_progress(tester), 1);

      // And it can still be closed the normal way
      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('is left alone with RevealBackGesture.none', (tester) async {
      await tester.pumpWidget(
        _app(_opener(backGesture: RevealBackGesture.none)),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();

      await _back(tester, 'startBackGesture', 0);
      await _back(tester, 'updateBackGestureProgress', 0.8);
      expect(_progress(tester), 1);
      await _back(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
    });

    testWidgets('works on a dialog too', (tester) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>.dialog(
              builder: (context) => const Center(
                child: ColoredBox(
                  color: _white,
                  child: SizedBox(width: 200, height: 100, child: Text('page')),
                ),
              ),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();

      await _back(tester, 'startBackGesture', 0);
      await _back(tester, 'updateBackGestureProgress', 0.6);
      expect(_progress(tester), lessThan(1));
      await _back(tester, 'commitBackGesture');
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });
  });

  group('swipe from the edge', () {
    testWidgets('a long swipe closes the page', (tester) async {
      await tester.pumpWidget(
        _app(_opener(backGesture: RevealBackGesture.always)),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(400, 0));
      await tester.pump();
      expect(_progress(tester), lessThan(1));
      expect(find.text('page'), findsOneWidget);

      // Slowly, so it is the distance that decides
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('a short swipe lets it open again', (tester) async {
      await tester.pumpWidget(
        _app(_opener(backGesture: RevealBackGesture.always)),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(5, 300));
      await gesture.moveBy(const Offset(40, 0));
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      expect(_progress(tester), 1);
    });

    testWidgets('starts at the right edge in a right-to-left app', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          _opener(backGesture: RevealBackGesture.always),
          direction: TextDirection.rtl,
        ),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(const Offset(795, 300));
      await gesture.moveBy(const Offset(-40, 0));
      await gesture.moveBy(const Offset(-400, 0));
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('is there on iOS and not on Android by default', (
      tester,
    ) async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(_app(_opener()));
        await tester.tap(_trigger);
        await tester.pumpAndSettle();

        final gesture = await tester.startGesture(const Offset(5, 300));
        await gesture.moveBy(const Offset(40, 0));
        await gesture.moveBy(const Offset(400, 0));
        await tester.pump(const Duration(seconds: 1));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(
          find.text('page'),
          platform == TargetPlatform.iOS ? findsNothing : findsOneWidget,
          reason: '$platform',
        );
        await tester.pumpWidget(const SizedBox());
      }
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('sheet and menu', () {
    testWidgets('a sheet sits along the bottom edge', (tester) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<String>.sheet(
              builder: (context) => const ColoredBox(
                key: ValueKey('sheet'),
                color: _white,
                child: SizedBox(width: 600, height: 200),
              ),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('sheet'))),
        const Rect.fromLTWH(100, 400, 600, 200),
      );

      // Tapping above it closes it
      await tester.tapAt(const Offset(400, 100));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sheet')), findsNothing);
    });

    Widget menuAt(Alignment alignment, {ValueChanged<String?>? onClosed}) {
      return Align(
        alignment: alignment,
        child: CircleReveal<String>.menu(
          onClosed: onClosed,
          builder: (context) => GestureDetector(
            onTap: () => Navigator.of(context).pop('picked'),
            child: const ColoredBox(
              key: ValueKey('menu'),
              color: _white,
              child: SizedBox(width: 200, height: 150),
            ),
          ),
          child: _box,
        ),
      );
    }

    testWidgets('a menu opens below its widget and gives back the pick', (
      tester,
    ) async {
      final closed = <String?>[];
      await tester.pumpWidget(
        _app(menuAt(Alignment.topLeft, onClosed: closed.add)),
      );
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      final menu = tester.getRect(find.byKey(const ValueKey('menu')));
      expect(menu.top, greaterThanOrEqualTo(40));
      expect(menu.left, 8);
      expect(menu.size, const Size(200, 150));

      await tester.tap(find.byKey(const ValueKey('menu')));
      await tester.pumpAndSettle();
      expect(closed, ['picked']);
    });

    testWidgets('a menu goes above and stays on screen at the bottom right', (
      tester,
    ) async {
      await tester.pumpWidget(_app(menuAt(Alignment.bottomRight)));
      await tester.tap(_trigger);
      await tester.pumpAndSettle();
      final menu = tester.getRect(find.byKey(const ValueKey('menu')));
      expect(menu.bottom, lessThanOrEqualTo(560));
      expect(menu.right, lessThanOrEqualTo(792));
    });

    testWidgets('showCircleRevealSheet and showCircleRevealMenu', (
      tester,
    ) async {
      late BuildContext origin;
      await tester.pumpWidget(
        _app(
          Center(
            child: Builder(
              builder: (context) {
                origin = context;
                return _box;
              },
            ),
          ),
        ),
      );
      for (final show in [showCircleRevealSheet<void>, showCircleRevealMenu]) {
        show(
          origin,
          builder: (context) => const ColoredBox(
            color: _white,
            child: SizedBox(width: 100, height: 100, child: Text('open')),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('open'), findsOneWidget);
        Navigator.of(origin, rootNavigator: true).pop();
        await tester.pumpAndSettle();
        expect(find.text('open'), findsNothing);
      }
    });
  });

  group('CircleRevealPage', () {
    testWidgets('opens and closes in a Navigator with pages', (tester) async {
      final open = ValueNotifier(false);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: ValueListenableBuilder<bool>(
              valueListenable: open,
              builder: (context, isOpen, _) => Navigator(
                onDidRemovePage: (page) => open.value = false,
                pages: [
                  const CircleRevealPage<void>(
                    key: ValueKey('home'),
                    origin: RevealOrigin.fromRect(Rect.zero),
                    child: ColoredBox(color: _blue, child: Text('home')),
                  ),
                  if (isOpen)
                    CircleRevealPage<void>(
                      key: const ValueKey('details'),
                      origin: RevealOrigin.fromPoint(const Offset(100, 100)),
                      style: const RevealStyle(color: _red),
                      child: const Text('details'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('home'), findsOneWidget);

      open.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Reveal').last,
        paints..something((method, arguments) {
          if (method != #drawRRect) return false;
          final shape = arguments[0] as RRect;
          final paint = arguments[1] as Paint;
          return shape.center == const Offset(100, 100) && paint.color == _red;
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('details'), findsOneWidget);

      open.value = false;
      await tester.pumpAndSettle();
      expect(find.text('details'), findsNothing);
    });
  });

  group('shapes', () {
    testWidgets('a star opens as a star with a circle growing out of it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: CircleReveal<String>(
              style: const RevealStyle(color: _red),
              builder: _page,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  color: _blue,
                  shape: StarBorder(points: 5, innerRadiusRatio: 0.4),
                ),
                child: SizedBox(width: 100, height: 100),
              ),
            ),
          ),
        ),
      );
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final reveal = find.byWidgetPredicate(
        (w) => '${w.runtimeType}' == '_Reveal',
      );
      // The middle of the star is in, the corner of its box between two
      // points is not
      expect(
        reveal,
        paints..path(
          color: null,
          includes: const [Offset(400, 300)],
          excludes: const [Offset(352, 252), Offset(100, 100)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('originShape sets the shape by hand', (tester) async {
      await tester.pumpWidget(
        _app(
          Center(
            child: CircleReveal<String>(
              style: const RevealStyle(
                color: _red,
                originShape: BeveledRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
              ),
              builder: _page,
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(
        find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Reveal'),
        paints..path(
          includes: const [Offset(400, 300)],
          excludes: const [Offset(381, 281)],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
    });
  });

  group('blur', () {
    Widget blurred(RevealBlurMode mode) =>
        _opener(style: RevealStyle(barrierBlur: 12, barrierBlurMode: mode));

    testWidgets('behind a page is a picture taken once by default', (
      tester,
    ) async {
      await tester.pumpWidget(_app(blurred(RevealBlurMode.snapshot)));
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(BackdropFilter), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.text('page'), findsOneWidget);

      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });

    testWidgets('is a real backdrop blur with RevealBlurMode.live', (
      tester,
    ) async {
      await tester.pumpWidget(_app(blurred(RevealBlurMode.live)));
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('the blur entrance holds the page as a picture while moving', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(_opener(style: const RevealStyle(entrance: RevealEntrance.blur))),
      );
      await tester.tap(_trigger);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(SnapshotWidget), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('page'), findsOneWidget);
      await tester.tap(find.text('page'));
      await tester.pumpAndSettle();
      expect(find.text('page'), findsNothing);
    });
  });
}
