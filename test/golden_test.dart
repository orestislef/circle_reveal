// Pictures of single frames, so a change to the drawing code that moves a
// pixel shows up. They are made on one machine and one Flutter version.
// After a Flutter upgrade or a wanted change, look at the failures and run
// `flutter test --update-goldens --tags golden`.
@Tags(['golden'])
library;

import 'package:circle_reveal/circle_reveal.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _ink = Color(0xFF14142B);
const _indigo = Color(0xFF4B4DED);
const _peach = Color(0xFFFFD9C7);
const _paper = Color(0xFFF4F3FB);

final _trigger = find.byKey(const ValueKey('trigger'));
final _screen = find.byKey(const ValueKey('screen'));

/// A 400x600 screen with a few blocks on it and [trigger] at [alignment].
Widget _app(Widget trigger, {Alignment alignment = Alignment.center}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(400, 600)),
      child: RepaintBoundary(
        key: const ValueKey('screen'),
        child: Navigator(
          onGenerateRoute: (settings) => PageRouteBuilder<void>(
            settings: settings,
            pageBuilder: (context, animation, secondaryAnimation) => ColoredBox(
              color: _paper,
              child: Stack(
                children: [
                  for (var row = 0; row < 6; row++)
                    Positioned(
                      left: 24,
                      right: row.isEven ? 24 : 120,
                      top: 24.0 + row * 96,
                      height: 72,
                      child: const ColoredBox(color: Color(0xFFDAD8EE)),
                    ),
                  Align(
                    alignment: alignment,
                    child: KeyedSubtree(
                      key: const ValueKey('trigger'),
                      child: trigger,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// What opens: a colored page with a lighter panel on it.
Widget _page(BuildContext context) => const ColoredBox(
  color: _ink,
  child: Padding(
    padding: EdgeInsets.all(32),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      child: SizedBox.expand(),
    ),
  ),
);

Widget _card(BuildContext context) => const Center(
  child: DecoratedBox(
    decoration: BoxDecoration(
      color: _peach,
      borderRadius: BorderRadius.all(Radius.circular(28)),
    ),
    child: SizedBox(width: 260, height: 180),
  ),
);

const _button = DecoratedBox(
  decoration: BoxDecoration(
    color: _indigo,
    borderRadius: BorderRadius.all(Radius.circular(20)),
  ),
  child: SizedBox(width: 120, height: 80),
);

Future<void> _frames(
  WidgetTester tester,
  String name,
  Widget app,
  List<int> milliseconds,
) async {
  await tester.binding.setSurfaceSize(const Size(400, 600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(app);
  await tester.tap(_trigger);
  await tester.pump();
  var at = 0;
  for (final time in milliseconds) {
    await tester.pump(Duration(milliseconds: time - at));
    at = time;
    await expectLater(_screen, matchesGoldenFile('goldens/${name}_$time.png'));
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('see-through page', (tester) async {
    await _frames(
      tester,
      'see_through',
      _app(const CircleReveal<void>(builder: _page, child: _button)),
      [150, 350],
    );
  });

  testWidgets('color first page from a card', (tester) async {
    await _frames(
      tester,
      'color_first',
      _app(
        const CircleReveal<void>(
          style: RevealStyle(color: _ink, originColor: _indigo),
          builder: _page,
          child: _button,
        ),
      ),
      [40, 200, 500],
    );
  });

  testWidgets('from a point with a ring and a shadow', (tester) async {
    await _frames(
      tester,
      'ring',
      _app(
        const CircleReveal<void>(
          style: RevealStyle(
            start: RevealStart.point,
            elevation: 12,
            edgeColor: _peach,
            edgeWidth: 4,
          ),
          builder: _page,
          child: _button,
        ),
        alignment: Alignment.bottomRight,
      ),
      [300],
    );
  });

  testWidgets('star', (tester) async {
    await _frames(
      tester,
      'star',
      _app(
        const CircleReveal<void>(
          style: RevealStyle(color: _ink, originColor: _indigo),
          builder: _page,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: _indigo,
              shape: StarBorder(points: 5, innerRadiusRatio: 0.45),
            ),
            child: SizedBox(width: 120, height: 120),
          ),
        ),
      ),
      [60, 160],
    );
  });

  testWidgets('dialog', (tester) async {
    await _frames(
      tester,
      'dialog',
      _app(
        const CircleReveal<void>.dialog(
          style: RevealStyle.dialog(color: _indigo),
          builder: _card,
          child: _button,
        ),
        alignment: Alignment.topLeft,
      ),
      [120, 300, 550],
    );
  });

  testWidgets('menu', (tester) async {
    await _frames(
      tester,
      'menu',
      _app(
        CircleReveal<void>.menu(
          builder: (context) => const ColoredBox(
            color: _ink,
            child: SizedBox(width: 200, height: 220),
          ),
          child: _button,
        ),
        alignment: Alignment.topRight,
      ),
      [120, 320],
    );
  });

  testWidgets('sheet', (tester) async {
    await _frames(
      tester,
      'sheet',
      _app(
        CircleReveal<void>.sheet(
          style: const RevealStyle.dialog(color: _indigo, cornerRadius: 0),
          builder: (context) => const ColoredBox(
            color: _peach,
            child: SizedBox(width: 400, height: 240),
          ),
          child: _button,
        ),
      ),
      [150, 550],
    );
  });
}
