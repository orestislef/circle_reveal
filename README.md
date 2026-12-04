# circle_reveal

Open a page or a dialog in a circle that grows out of the widget you tapped, and shrinks back into that widget when it closes. It works on any widget: a map marker, a card, an avatar, a button, a list row.

It only needs `package:flutter/widgets.dart`, so it runs the same in a Material app, a [material_ui](https://pub.dev/packages/material_ui) app, a Cupertino app, or one with no design library at all.

<p align="center">
  <img src="https://raw.githubusercontent.com/orestislef/circle_reveal/main/screenshots/demo.webp" width="270" alt="Pages and dialogs opening out of cards, map markers and avatars on an Android phone">
</p>

Try it in the browser: [orestislef.github.io/circle_reveal](https://orestislef.github.io/circle_reveal/)

## Features

- **One widget.** Wrap anything in `CircleReveal` and tapping it opens your page out of it.
- **Pages and dialogs.** A page grows from the widget until it fills the screen. A dialog flies out of the widget as a bubble and opens in the middle. Your `AlertDialog` works as it is.
- **Two looks.** See-through, where the page shows inside the growing circle. Or color first, where a solid circle grows and the content comes in after it, then on close the circle turns back into the widget.
- **It closes into where the widget is now.** The widget is measured on every frame, so a turned phone or a scrolled list does not send the circle to the wrong place.
- **Content entrances.** Fade, zoom, slide or blur, on top of the circle.
- **Depth.** A shadow and a ring on the circle's edge, a dimmed or blurred background, and the screen behind zooming into the widget.
- **Starts and ends as the widget's shape.** A card opens as a card that rounds off into the circle, and the page closes back into exactly that card and fades off it, so what is on the widget never pops back in. The corners are read from the widget.
- **Start under the finger.** The circle can start where the widget was touched instead of at its center.
- **Do something first.** `onBeforeReveal` runs before anything opens and the reveal waits for it, for when you want to scroll or move the widget into place.
- **Taps are safe.** A second tap while one is opening does nothing, and nothing behind a page can be tapped halfway through.
- **Reduced motion.** Fades instead when the system asks for less animation.
- **From code too.** `pushCircleReveal`, `showCircleRevealDialog`, the routes themselves, and a transition widget for go_router.

## Getting started

```yaml
dependencies:
  circle_reveal: ^0.1.0
```

Needs Flutter 3.32 or newer. It is plain Dart and widgets, no platform code, so it runs on Android, iOS, web, Windows, macOS and Linux.

## Quick start

```dart
import 'package:circle_reveal/circle_reveal.dart';

CircleReveal(
  builder: (context) => const PlaceScreen(),
  child: const PlaceMarker(),
)
```

That is all. Tap the marker and `PlaceScreen` opens out of it. `Navigator.pop` closes it back into the marker.

## Dialogs

```dart
CircleReveal.dialog(
  builder: (context) => AlertDialog(
    title: const Text('Delete it?'),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Delete'),
      ),
    ],
  ),
  onClosed: (deleted) {},
  child: const CircleAvatar(child: Icon(Icons.delete)),
)
```

`builder` returns the dialog the way it would for `showDialog`: an `AlertDialog`, `AlertDialog.adaptive` for the platform's own look, a `Dialog`, a Cupertino alert, or your own card in a `Center`. The circle is sized to the dialog's card, not to the screen.

## Buttons

A button handles taps itself, so hand it the `open` callback instead of wrapping it:

```dart
CircleReveal(
  builder: (context) => const NewNoteScreen(),
  triggerBuilder: (context, open) => FloatingActionButton(
    onPressed: open,
    child: const Icon(Icons.add),
  ),
)
```

## The two looks

See-through is the default, the page is visible inside the circle as it grows.

For color first, give the style a `color`. Use the background color of the page that opens, so the circle hands over to the page without a seam. Add the widget's own color as `originColor` and the circle blends from one to the other, so it looks like the widget itself opening up:

```dart
CircleReveal(
  style: const RevealStyle(
    color: Colors.black,           // the page's background
    originColor: Color(0xFFFFD9C7), // the button's color
  ),
  builder: (context) => const ProgressScreen(),
  child: const ProgressButton(),
)
```

### Starting from the widget's own shape

A card is not a circle. By default the reveal starts as the widget's own rounded rectangle and rounds off into the circle as it grows. On close it comes back to that same shape and fades off the widget:

```dart
CircleReveal(
  style: const RevealStyle(
    color: Color(0xFF4B4DED), // the card's color, and the page's background
  ),
  builder: (context) => const CardScreen(),
  child: const MyCard(),
)
```

The corner radius is read from the widget when it has a `BoxDecoration`, a `ClipRRect`, a `Card` or any Material surface. Set `originRadius` when it can't be told. `RevealStart.circle` starts as a circle as big as the widget instead, and `RevealStart.point` as a single point at its center.

## Styling

Everything goes through `RevealStyle`. `RevealStyle()` has the defaults for pages and `RevealStyle.dialog()` the ones for dialogs.

```dart
const RevealStyle(
  duration: Duration(milliseconds: 700),
  curve: Curves.easeInOutCubic,
  entrance: RevealEntrance.blur,
  elevation: 12,
  edgeColor: Colors.white,
  barrierColor: Color(0x55000000),
  behindScale: 1.2,
)
```

| Option | Default (page / dialog) | What it does |
|--------|-------------------------|--------------|
| `duration` | 700 ms / 550 ms | How long opening takes |
| `reverseDuration` | 500 ms / 400 ms | How long closing takes |
| `curve` | `easeInOutCubic` / `easeOutCubic` | Easing while opening |
| `reverseCurve` | `easeInCubic` | Easing while closing |
| `motion` | `expand` / `fly` | `expand` grows in place, `fly` leaves the widget and travels to the content |
| `color` | none | Solid fill of the circle, turns on the color first look |
| `originColor` | same as `color` | The circle's color while it is small |
| `start` | `shape` | What it starts as and closes into: the widget's own `shape`, a `circle` as big as the widget, or a `point` |
| `originRadius` | read from the widget | Corner radius of the widget for `RevealStart.shape` |
| `entrance` | `none` / `zoom` | How the content comes in: `none`, `fade`, `zoom`, `slide`, `blur` |
| `entranceScale` | 0.92 / 0.7 | Where `zoom` starts |
| `entranceOffset` | `Offset(0, 48)` | Where `slide` starts |
| `entranceBlur` | 12 | How blurred `blur` starts |
| `cornerRadius` | 0 / 28 | Corners of a solid dialog's fill, match your dialog's shape |
| `elevation`, `shadowColor` | 0, black | Shadow under the circle |
| `edgeColor`, `edgeWidth` | none, 2 | A ring on the circle's edge |
| `barrierColor` | none / black 54% | Color over what is behind |
| `barrierBlur` | 0 | Blur of what is behind |
| `behindScale` | 1 | Zoom of the screen behind, around the widget |

`CircleReveal` itself has a few more:

| Option | Default | What it does |
|--------|---------|--------------|
| `revealFromTap` | false | Start the circle where the finger touched |
| `pressedScale` | 0.94 | How small the widget gets while pressed, 1 for none |
| `haptic` | `selection` | `none`, `selection`, `light`, `medium`, `heavy` |
| `onBeforeReveal` | none | Runs first, the reveal waits for it |
| `onClosed` | none | Gets the value the page or dialog closed with |
| `enabled` | true | Whether a tap opens anything |
| `rootNavigator` | false / true | Which navigator gets the route |

## From code

Inside a callback, with the context of the widget to open from:

```dart
Builder(
  builder: (context) => IconButton(
    icon: const Icon(Icons.info),
    onPressed: () async {
      final result = await pushCircleReveal<String>(
        context,
        builder: (context) => const InfoScreen(),
      );
    },
  ),
)
```

`showCircleRevealDialog` is the same for dialogs. Both take a `from` when the origin is something else:

```dart
RevealOrigin.fromContext(context)          // a widget
RevealOrigin.fromKey(globalKey)            // a widget, by key
RevealOrigin.fromPoint(details.globalPosition) // a spot on the screen
RevealOrigin.fromRect(rect)                // an area on the screen
```

To open a `CircleReveal` without a tap, give it a `GlobalKey<CircleRevealState>` and call `key.currentState!.open()`.

The routes are public too, `CircleRevealRoute` and `CircleRevealDialogRoute`, for `Navigator.push` or `onGenerateRoute`.

### go_router

Use the transition on a `CustomTransitionPage`:

```dart
GoRoute(
  path: '/details',
  pageBuilder: (context, state) => CustomTransitionPage(
    child: const DetailsScreen(),
    transitionDuration: const Duration(milliseconds: 700),
    reverseTransitionDuration: const Duration(milliseconds: 500),
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        CircleRevealTransition(
          animation: animation,
          origin: state.extra! as RevealOrigin,
          child: child,
        ),
  ),
)

// and where you navigate
context.push('/details', extra: RevealOrigin.fromContext(context));
```

## Good to know

- **Map markers and list items need a key when you use `onBeforeReveal`.** If what you do there moves the map or scrolls the list, the widget that was tapped can be thrown away and built again before the reveal starts, and then nothing opens. A key on the marker or the row keeps it alive: `Marker(key: ValueKey(place.id), ...)`.
- **Color first wants the page's real background color.** If `color` is different from what the page paints, you see a jump at the end.
- **`behindScale` needs a page behind that plays along.** Material and Cupertino pages do. A route that ignores delegated transitions just stays still.
- **Blur costs.** `barrierBlur` and `RevealEntrance.blur` are fine on most phones, keep the numbers modest on low end ones.
- **A page under a nested navigator** opens inside that navigator's area. Pass `rootNavigator: true` to cover the whole screen.

## License

MIT License - see [LICENSE](LICENSE) for details.
