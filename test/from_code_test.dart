import 'package:circle_reveal/circle_reveal.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _blue = Color(0xFF0000FF);
const _white = Color(0xFFFFFFFF);
const _green = Color(0xFF00AA00);

final _home = ValueNotifier<Widget>(const SizedBox());

/// A bare app: a navigator on an 800x600 screen, no Material and no
/// Cupertino.
Widget _app(Widget home, {double keyboard = 0, NavigatorObserver? observer}) {
  _home.value = home;
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: MediaQueryData(
        size: const Size(800, 600),
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),
      child: ColoredBox(
        color: const Color(0xFFEEEEEE),
        child: Navigator(
          observers: [?observer],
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
  );
}

const _box = SizedBox(width: 40, height: 40, child: ColoredBox(color: _blue));

Widget _card(String text, {double width = 200, double height = 100}) {
  return ColoredBox(
    color: _white,
    child: SizedBox(width: width, height: height, child: Text(text)),
  );
}

/// A screen that hands out its own context, which is as big as the screen.
Widget _screen(void Function(BuildContext context) got) {
  return Builder(
    builder: (context) {
      got(context);
      return const SizedBox.expand();
    },
  );
}

class _Routes extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      pushed.add(route);
}

RenderObject _reveal(WidgetTester tester) => tester.renderObject(
  find
      .byWidgetPredicate((widget) => widget.runtimeType.toString() == '_Reveal')
      .last,
);

/// The reveal draws a shape whose middle is [point], no bigger than [size].
PaintPattern _paintsShapeAt(Offset point, {double size = 80}) {
  return paints..something((method, arguments) {
    if (method != #drawRRect) return false;
    final rect = (arguments[0] as RRect).outerRect;
    return (rect.center - point).distance <= 8 && rect.longestSide <= size;
  });
}

void main() {
  setUp(RevealOrigin.debugForgetLastTap);

  group('last tap', () {
    testWidgets('is where the screen was touched', (tester) async {
      await tester.pumpWidget(_app(const SizedBox.expand()));
      RevealOrigin.trackTaps();
      expect(RevealOrigin.lastTap(), isNull);

      await tester.tapAt(const Offset(123, 234));
      final origin = RevealOrigin.lastTap();
      expect(origin, isNotNull);
      expect(origin!.measure()!.center, const Offset(123, 234));
      expect(origin.measure()!.size, Size.zero);
    });

    testWidgets('is null once it is older than maxAge', (tester) async {
      await tester.pumpWidget(_app(const SizedBox.expand()));
      RevealOrigin.trackTaps();
      await tester.tapAt(const Offset(10, 10));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      expect(
        RevealOrigin.lastTap(maxAge: const Duration(milliseconds: 5)),
        isNull,
      );
      expect(
        RevealOrigin.lastTap(maxAge: const Duration(minutes: 1)),
        isNotNull,
      );
    });
  });

  group('showCircleRevealDialog', () {
    testWidgets('from a whole screen opens out of the last tap', (
      tester,
    ) async {
      late BuildContext screen;
      final routes = _Routes();
      await tester.pumpWidget(
        _app(_screen((context) => screen = context), observer: routes),
      );
      RevealOrigin.trackTaps();
      await tester.tapAt(const Offset(700, 80));

      showCircleRevealDialog<void>(
        screen,
        builder: (context) => Center(child: _card('dialog')),
      );
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsOneWidget);
      final route = routes.pushed.last;
      expect(route, isA<CircleRevealDialogRoute<void>>());
      expect(
        (route as CircleRevealDialogRoute<void>).origin.measure()!.center,
        const Offset(700, 80),
      );
    });

    testWidgets('with nothing to open from is a plain dialog', (tester) async {
      late BuildContext screen;
      final routes = _Routes();
      await tester.pumpWidget(
        _app(_screen((context) => screen = context), observer: routes),
      );

      final result = showCircleRevealDialog<String>(
        screen,
        builder: (context) => Center(
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop('ok'),
            child: _card('dialog'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsOneWidget);
      expect(routes.pushed.last, isNot(isA<CircleRevealDialogRoute<String>>()));
      expect(routes.pushed.last, isA<RawDialogRoute<String>>());

      await tester.tap(find.text('dialog'));
      await tester.pumpAndSettle();
      expect(await result, 'ok');
    });

    testWidgets('from a small widget opens out of that widget', (tester) async {
      late BuildContext button;
      final routes = _Routes();
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: Builder(
              builder: (context) {
                button = context;
                return _box;
              },
            ),
          ),
          observer: routes,
        ),
      );
      RevealOrigin.trackTaps();
      // A tap somewhere else does not take over
      await tester.tapAt(const Offset(700, 500));

      showCircleRevealDialog<void>(
        button,
        builder: (context) => Center(child: _card('dialog')),
      );
      await tester.pumpAndSettle();
      final route = routes.pushed.last as CircleRevealDialogRoute<void>;
      expect(route.origin.measure(), const Rect.fromLTWH(0, 0, 40, 40));
    });

    testWidgets('takes what showDialog takes', (tester) async {
      late BuildContext screen;
      final routes = _Routes();
      await tester.pumpWidget(
        _app(_screen((context) => screen = context), observer: routes),
      );
      RevealOrigin.trackTaps();
      await tester.tapAt(const Offset(400, 300));

      showCircleRevealDialog<void>(
        screen,
        builder: (context) => Center(child: _card('dialog')),
        barrierColor: _green,
        barrierDismissible: false,
        useSafeArea: false,
        useRootNavigator: false,
        routeSettings: const RouteSettings(name: 'confirm'),
        anchorPoint: const Offset(1, 2),
        traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
        requestFocus: false,
      );
      await tester.pumpAndSettle();
      final route = routes.pushed.last as CircleRevealDialogRoute<void>;
      expect(route.barrierColor, _green);
      expect(route.barrierDismissible, isFalse);
      expect(route.barrierLabel, 'Dismiss');
      expect(route.useSafeArea, isFalse);
      expect(route.settings.name, 'confirm');
      expect(route.anchorPoint, const Offset(1, 2));
      expect(route.traversalEdgeBehavior, TraversalEdgeBehavior.closedLoop);
      expect(route.requestFocus, isFalse);
    });
  });

  group('themes', () {
    for (final kind in ['dialog', 'sheet', 'menu', 'page', 'plain']) {
      testWidgets('a $kind keeps the themes around its context', (
        tester,
      ) async {
        late BuildContext inside;
        double? seen;
        await tester.pumpWidget(
          _app(
            Align(
              alignment: Alignment.topLeft,
              child: IconTheme(
                data: const IconThemeData(size: 77),
                child: Builder(
                  builder: (context) {
                    inside = context;
                    return kind == 'plain' ? const SizedBox.expand() : _box;
                  },
                ),
              ),
            ),
          ),
        );
        Widget build(BuildContext context) {
          seen = IconTheme.of(context).size;
          return _card('open');
        }

        switch (kind) {
          case 'sheet':
            showCircleRevealSheet<void>(inside, builder: build);
          case 'menu':
            showCircleRevealMenu<void>(inside, builder: build);
          case 'page':
            pushCircleReveal<void>(inside, builder: build);
          default:
            showCircleRevealDialog<void>(inside, builder: build);
        }
        await tester.pumpAndSettle();
        expect(find.text('open'), findsOneWidget);
        expect(seen, 77);
      });
    }
  });

  group('sheet', () {
    late BuildContext origin;
    Widget opener() => Align(
      alignment: Alignment.topLeft,
      child: Builder(
        builder: (context) {
          origin = context;
          return _box;
        },
      ),
    );
    final sheet = find.byKey(const ValueKey('sheet'));
    Widget content({double width = 400, double height = 200}) => ColoredBox(
      key: const ValueKey('sheet'),
      color: _white,
      child: SizedBox(width: width, height: height),
    );

    testWidgets('stays above the keyboard', (tester) async {
      await tester.pumpWidget(_app(opener(), keyboard: 250));
      showCircleRevealSheet<void>(origin, builder: (context) => content());
      await tester.pumpAndSettle();
      expect(tester.getRect(sheet).bottom, 350);
    });

    testWidgets('is at most 9/16 of the screen tall and 640 wide', (
      tester,
    ) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(
        origin,
        builder: (context) => content(width: 800, height: 580),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(sheet), const Size(640, 600 * 9 / 16));
      expect(tester.getRect(sheet).bottom, 600);
    });

    testWidgets('isScrollControlled lets it be as tall as it wants', (
      tester,
    ) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(
        origin,
        isScrollControlled: true,
        constraints: const BoxConstraints(),
        builder: (context) => content(width: 800, height: 580),
      );
      await tester.pumpAndSettle();
      expect(tester.getSize(sheet), const Size(800, 580));
    });

    testWidgets('bare puts the widget along the bottom and nothing else', (
      tester,
    ) async {
      await tester.pumpWidget(_app(opener(), keyboard: 250));
      showCircleRevealSheet<void>(
        origin,
        bare: true,
        builder: (context) => content(width: 800, height: 580),
      );
      await tester.pumpAndSettle();
      expect(find.byType(RevealSheet), findsNothing);
      expect(tester.getRect(sheet), const Rect.fromLTWH(0, 20, 800, 580));
    });

    testWidgets('a drag far down closes it', (tester) async {
      await tester.pumpWidget(_app(opener()));
      final result = showCircleRevealSheet<void>(
        origin,
        builder: (context) => content(),
      );
      await tester.pumpAndSettle();
      await tester.drag(sheet, const Offset(0, 150));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await result;
    });

    testWidgets('a quick flick down closes it', (tester) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(origin, builder: (context) => content());
      await tester.pumpAndSettle();
      await tester.fling(sheet, const Offset(0, 60), 2000);
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
    });

    testWidgets('a short drag lets it spring back', (tester) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(origin, builder: (context) => content());
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(sheet));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      // Leaving through the bottom edge
      expect(tester.getRect(sheet).top, greaterThan(400));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getRect(sheet), const Rect.fromLTWH(200, 400, 400, 200));
    });

    testWidgets('enableDrag false keeps it open', (tester) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(
        origin,
        enableDrag: false,
        builder: (context) => content(),
      );
      await tester.pumpAndSettle();
      await tester.drag(sheet, const Offset(0, 180));
      await tester.pumpAndSettle();
      expect(tester.getRect(sheet), const Rect.fromLTWH(200, 400, 400, 200));
    });

    testWidgets('a drag handle and a surface of its own', (tester) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(
        origin,
        showDragHandle: true,
        backgroundColor: _green,
        builder: (context) =>
            const SizedBox(key: ValueKey('sheet'), width: 400, height: 200),
      );
      await tester.pumpAndSettle();
      // The handle has a row of its own above the content
      expect(tester.getRect(sheet), const Rect.fromLTWH(80, 400, 640, 200));
      final surface = tester.getRect(
        find.descendant(
          of: find.byType(RevealSheet),
          matching: find.byType(ClipRRect),
        ),
      );
      expect(surface, const Rect.fromLTWH(80, 376, 640, 224));
    });

    testWidgets('holds a DraggableScrollableSheet', (tester) async {
      await tester.pumpWidget(_app(opener()));
      showCircleRevealSheet<void>(
        origin,
        isScrollControlled: true,
        builder: (context) => DraggableScrollableSheet(
          expand: false,
          builder: (context, controller) => ColoredBox(
            color: _white,
            child: ListView.builder(
              controller: controller,
              itemCount: 40,
              itemBuilder: (context, index) =>
                  SizedBox(height: 40, child: Text('row $index')),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('row 0'), findsOneWidget);
      final before = tester.getTopLeft(find.text('row 0')).dy;
      // Its own drag makes it taller, the sheet around it stays open
      await tester.drag(find.text('row 2'), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('row 0')).dy, lessThan(before));
      expect(find.byType(RevealSheet), findsOneWidget);
    });

    testWidgets('CircleReveal.sheet takes the same options', (tester) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<void>.sheet(
              showDragHandle: true,
              isScrollControlled: true,
              enableDrag: false,
              sheetColor: _green,
              builder: (context) => content(),
              child: _box,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(CircleReveal<void>));
      await tester.pumpAndSettle();
      final chrome = tester.widget<RevealSheet>(find.byType(RevealSheet));
      expect(chrome.showDragHandle, isTrue);
      expect(chrome.isScrollControlled, isTrue);
      expect(chrome.enableDrag, isFalse);
      expect(chrome.backgroundColor, _green);
    });
  });

  group('startAt', () {
    testWidgets('an origin keeps both the point and the widget', (
      tester,
    ) async {
      late BuildContext card;
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(100),
              child: Builder(
                builder: (context) {
                  card = context;
                  return _card('card');
                },
              ),
            ),
          ),
        ),
      );
      final origin = RevealOrigin.fromContext(
        card,
        startAt: const Offset(10, 20),
      );
      expect(origin.measure(), const Rect.fromLTWH(100, 100, 200, 100));
      expect(origin.measureStart(), const Offset(110, 120));
      expect(RevealOrigin.fromContext(card).measureStart(), isNull);
    });

    testWidgets('opens under the finger and closes into the widget', (
      tester,
    ) async {
      const style = RevealStyle(color: _green);
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: CircleReveal<void>(
              startAtTap: true,
              style: style,
              builder: (context) => GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: const ColoredBox(
                  color: _white,
                  child: Center(child: Text('page')),
                ),
              ),
              child: _card('card'),
            ),
          ),
        ),
      );
      // Near the card's right edge, far from its middle
      await tester.tapAt(const Offset(180, 80));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      expect(_reveal(tester), _paintsShapeAt(const Offset(180, 80), size: 40));
      await tester.pumpAndSettle();

      await tester.tap(find.text('page'));
      await tester.pump();
      await tester.pump(style.reverseDuration * 0.98);
      // Back to the whole 200x100 card
      expect(
        _reveal(tester),
        paints..something((method, arguments) {
          if (method != #drawRRect) return false;
          final rect = (arguments[0] as RRect).outerRect;
          return (rect.center - const Offset(100, 50)).distance <= 12 &&
              rect.width > rect.height * 1.5;
        }),
      );
      await tester.pumpAndSettle();
    });
  });

  group('haptic', () {
    final calls = <String>[];
    setUp(() {
      calls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              calls.add(call.arguments as String);
            }
            return null;
          });
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    late BuildContext origin;
    Widget opener() => Align(
      alignment: Alignment.topLeft,
      child: Builder(
        builder: (context) {
          origin = context;
          return _box;
        },
      ),
    );

    testWidgets('the functions vibrate when asked to', (tester) async {
      await tester.pumpWidget(_app(opener()));
      Widget build(BuildContext context) => _card('open');

      showCircleRevealDialog<void>(origin, builder: build);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      Navigator.of(origin).pop();
      await tester.pumpAndSettle();

      showCircleRevealDialog<void>(
        origin,
        builder: build,
        haptic: RevealHaptic.light,
      );
      showCircleRevealSheet<void>(
        origin,
        builder: build,
        haptic: RevealHaptic.medium,
      );
      showCircleRevealMenu<void>(
        origin,
        builder: build,
        haptic: RevealHaptic.heavy,
      );
      pushCircleReveal<void>(
        origin,
        builder: build,
        haptic: RevealHaptic.selection,
      );
      await tester.pumpAndSettle();
      expect(calls, [
        'HapticFeedbackType.lightImpact',
        'HapticFeedbackType.mediumImpact',
        'HapticFeedbackType.heavyImpact',
        'HapticFeedbackType.selectionClick',
      ]);
    });

    testWidgets('a CircleRevealPage vibrates when it is pushed', (
      tester,
    ) async {
      final pages = ValueNotifier<List<Page<void>>>([
        const _PlainPage(child: SizedBox.expand()),
      ]);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: ValueListenableBuilder(
              valueListenable: pages,
              builder: (context, value, child) =>
                  Navigator(pages: value, onDidRemovePage: (page) {}),
            ),
          ),
        ),
      );
      expect(calls, isEmpty);
      pages.value = [
        ...pages.value,
        CircleRevealPage<void>(
          origin: RevealOrigin.fromPoint(const Offset(50, 50)),
          haptic: RevealHaptic.light,
          child: _card('details'),
        ),
      ];
      await tester.pumpAndSettle();
      expect(find.text('details'), findsOneWidget);
      expect(calls, ['HapticFeedbackType.lightImpact']);
    });
  });
}

class _PlainPage extends Page<void> {
  const _PlainPage({required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    pageBuilder: (context, animation, secondaryAnimation) => child,
  );
}
