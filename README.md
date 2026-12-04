# circle_reveal

Open a page, a dialog, a bottom sheet or a menu in a circle that grows out of the widget you tapped, and shrinks back into that widget when it closes. It works on any widget: a map marker, a card, an avatar, a button, a list row.

It only needs `package:flutter/widgets.dart`, so it runs the same in a Material app, a [material_ui](https://pub.dev/packages/material_ui) app, a Cupertino app, or one with no design library at all.

<p align="center">
  <img src="https://raw.githubusercontent.com/orestislef/circle_reveal/main/screenshots/demo.webp" width="270" alt="Pages and dialogs opening out of cards, map markers and avatars on an Android phone">
</p>

Try it in the browser: [orestislef.github.io/circle_reveal](https://orestislef.github.io/circle_reveal/)

## Features

- **One widget.** Wrap anything in `CircleReveal` and tapping it opens your page out of it.
- **Pages, dialogs, sheets and menus.** A page grows from the widget until it fills the screen. A dialog flies out of the widget as a bubble and opens in the middle. A bottom sheet and a menu open the same way. Your `AlertDialog` works as it is.
- **Two looks.** See-through, where the page shows inside the growing circle. Or color first, where a solid circle grows and the content comes in after it, then on close the circle turns back into the widget.
- **It closes into where the widget is now.** The widget is measured on every frame, so a turned phone or a scrolled list does not send the circle to the wrong place.
- **Content entrances.** Fade, zoom, slide or blur, on top of the circle.
- **Depth.** A shadow and a ring on the circle's edge, a dimmed or blurred background, and the screen behind zooming into the widget.
- **Starts and ends as the widget's shape.** A card opens as a card that rounds off into the circle, and the page closes back into exactly that card and fades off it, so what is on the widget never pops back in. The corners are read from the widget. A star, a bevel or any `ShapeBorder` works too.
- **Back gestures.** Android's predictive back shrinks the circle under the finger before it lets go. On iOS and macOS a page swipes back from the edge, and the circle follows the finger.
- **Start under the finger.** The circle can start where the widget was touched instead of at its center.
- **Do something first.** `onBeforeReveal` runs before anything opens and the reveal waits for it, for when you want to scroll or move the widget into place.
- **Taps are safe.** A second tap while one is opening does nothing, and nothing behind a page can be tapped halfway through.
- **Reduced motion.** Fades instead when the system asks for less animation.
- **Smooth on cheap phones.** Blur is drawn once into a small picture and faded, not computed again on every frame, and nothing the size of the screen is drawn twice.
- **From code too.** `pushCircleReveal`, `showCircleRevealDialog`, `showCircleRevealSheet`, `showCircleRevealMenu`, the routes themselves, and `CircleRevealPage` for go_router.

## Getting started

```yaml
dependencies:
  circle_reveal: ^0.3.1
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

## Sheets and menus

```dart
CircleReveal.sheet(
  builder: (context) => const ShareSheet(),
  child: const Icon(Icons.share),
)

CircleReveal<String>.menu(
  builder: (context) => Material(
    elevation: 6,
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      width: 200,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in ['Edit', 'Share', 'Delete'])
            ListTile(
              title: Text(item),
              onTap: () => Navigator.pop(context, item),
            ),
        ],
      ),
    ),
  ),
  onClosed: (picked) {},
  child: const Icon(Icons.more_vert),
)
```

A menu goes next to the widget, below it when there is room and above it when there is not, and stays inside the screen.

A sheet is whatever `builder` returns, put along the bottom edge. It goes under the system's bottom inset, so pad it or pass `useSafeArea: true`. Around it comes what a bottom sheet needs, so it can stand in for `showModalBottomSheet`:

- it moves up when the keyboard opens
- dragging it down closes it, past half of its height or with a quick flick (`enableDrag`)
- it is at most 640 wide and 9/16 of the screen tall. `isScrollControlled: true` lets it be as tall as the screen, for a long form or a `DraggableScrollableSheet`
- `showDragHandle: true` draws the small bar at its top, over the first 24 pixels of your sheet, so leave those free
- `sheetColor` (`backgroundColor` on `showCircleRevealSheet`) draws a rounded surface for you, and the handle gets a row of its own on it

```dart
CircleReveal.sheet(
  showDragHandle: true,
  sheetColor: Colors.white,
  builder: (context) => const NoteForm(),
  child: const Icon(Icons.edit_note),
)
```

A list inside the sheet keeps its own drags, so such a sheet closes by its handle or its header. All of this is the `RevealSheet` widget, which you can put in a route of your own. `showCircleRevealSheet(bare: true)` leaves it out.

### A Material popup menu

`PopupMenuItem` pops the route it is in with its value, so the items of a `PopupMenuButton` work in a menu as they are:

```dart
import 'dart:ui' show SemanticsRole;

Future<T?> showRevealPopupMenu<T>(
  BuildContext context, {
  required List<PopupMenuEntry<T>> items,
}) {
  final theme = PopupMenuTheme.of(context);
  return showCircleRevealMenu<T>(
    context,
    builder: (context) => Material(
      color: theme.color,
      shape: theme.shape,
      elevation: theme.elevation ?? 8,
      clipBehavior: Clip.antiAlias,
      // Menu items ask for a menu around them
      child: Semantics(
        role: SemanticsRole.menu,
        child: IntrinsicWidth(
          stepWidth: 56,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ListBody(children: items),
          ),
        ),
      ),
    ),
  );
}
```

Call it from the button's `onPressed` with the button's context, and use what it returns the way you used `onSelected`.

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

A widget that is not a rounded rectangle works too. A `ShapeDecoration`, a `ClipPath` or a Material `shape` with a `StarBorder`, a `BeveledRectangleBorder` or your own `ShapeBorder` is read off the widget. The reveal starts as that shape and a circle grows out of its middle. For a widget that only draws its shape, like a `CustomPaint`, say it yourself:

```dart
const RevealStyle(
  color: Color(0xFF1F6F43),
  originShape: StarBorder(points: 5, innerRadiusRatio: 0.5),
)
```

## Styling

Everything goes through `RevealStyle`. `RevealStyle()` has the defaults for pages, `RevealStyle.dialog()` the ones for dialogs, `RevealStyle.sheet()` the ones for sheets, and `RevealStyle.menu()` the ones for menus.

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
| `originShape` | read from the widget | The widget's shape when it is not a rounded rectangle |
| `entrance` | `none` / `zoom` | How the content comes in: `none`, `fade`, `zoom`, `slide`, `blur` |
| `entranceScale` | 0.92 / 0.7 | Where `zoom` starts |
| `entranceOffset` | `Offset(0, 48)` | Where `slide` starts |
| `entranceBlur` | 12 | How blurred `blur` starts |
| `cornerRadius` | 0 / 28 | Corners of a solid dialog's fill, match your dialog's shape |
| `elevation`, `shadowColor` | 0, black | Shadow under the circle |
| `edgeColor`, `edgeWidth` | none, 2 | A ring on the circle's edge |
| `barrierColor` | none / black 54% | Color over what is behind |
| `barrierBlur` | 0 | Blur of what is behind |
| `barrierBlurMode` | `snapshot` | `snapshot` blurs a picture of what is behind once, `live` blurs on every frame |
| `behindScale` | 1 | Zoom of the screen behind, around the widget |

`CircleReveal` itself has a few more:

| Option | Default | What it does |
|--------|---------|--------------|
| `revealFromTap` | false | Start the circle where the finger touched, and close into that point |
| `startAtTap` | false | Start the circle where the finger touched, and close into the whole widget |
| `pressedScale` | 0.94 | How small the widget gets while pressed, 1 for none |
| `haptic` | `selection` | `none`, `selection`, `light`, `medium`, `heavy` |
| `onBeforeReveal` | none | Runs first, the reveal waits for it |
| `onClosed` | none | Gets the value the page or dialog closed with |
| `enabled` | true | Whether a tap opens anything |
| `rootNavigator` | false / true | Which navigator gets the route |
| `routeSettings` | none | Name and arguments of the route |
| `backGesture` | `platform` | Which gestures close it: `platform`, `always`, `none` |
| `enableDrag`, `showDragHandle`, `isScrollControlled`, `sheetColor` | true, false, false, none | Sheets only, see above |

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

`showCircleRevealDialog`, `showCircleRevealSheet` and `showCircleRevealMenu` are the same for the rest. All take a `from` when the origin is something else:

```dart
RevealOrigin.fromContext(context)          // a widget
RevealOrigin.fromKey(globalKey)            // a widget, by key
RevealOrigin.fromPoint(details.globalPosition) // a spot on the screen
RevealOrigin.fromRect(rect)                // an area on the screen
RevealOrigin.lastTap()                     // where the screen was last touched
```

`fromContext` and `fromKey` take a `startAt`, a point inside the widget. The circle then grows out of that point and closes back into the whole widget and its shape. `at` makes the point the origin both ways.

All four functions take a `haptic` too, and so does `CircleRevealPage`. It is `RevealHaptic.none` unless you set it.

### In place of showDialog

`showCircleRevealDialog` takes what `showDialog` takes: `barrierDismissible`, `barrierColor`, `barrierLabel`, `useSafeArea`, `useRootNavigator`, `routeSettings`, `anchorPoint`, `traversalEdgeBehavior` and `requestFocus`. The dialog keeps the themes around the context it was opened with, like one from `showDialog` does.

Most dialogs are shown from a method of the screen, with the screen's context and no idea which button was tapped. So when no `from` is given and the context is most of the screen, the dialog flies out of where the screen was last touched. When there was no tap in the last second and a half (a timer fired, a message came in) it opens as a plain dialog that fades in. A dialog call can be moved over by changing the name of the function:

```dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  RevealOrigin.trackTaps();
  runApp(const MyApp());
}

// anywhere, with any context
final ok = await showCircleRevealDialog<bool>(
  context,
  builder: (context) => const ConfirmDialog(),
);
```

`RevealOrigin.trackTaps()` starts remembering taps. It needs no widget. Without the call taps are remembered from the first dialog on, so only the very first one opens plain. Sheets, menus and `pushCircleReveal` find their origin the same way, and a page with no tap to go by opens from the middle of the screen.

To open a `CircleReveal` without a tap, give it a `GlobalKey<CircleRevealState>` and call `key.currentState!.open()`.

The routes are public too, `CircleRevealRoute` and `CircleRevealDialogRoute`, for `Navigator.push` or `onGenerateRoute`.

### go_router

`CircleRevealPage` is a `Page`, for `Navigator.pages` and anything built on it. Hand the origin over as `extra`:

```dart
GoRoute(
  path: '/details',
  pageBuilder: (context, state) => CircleRevealPage(
    key: state.pageKey,
    origin: state.extra! as RevealOrigin,
    child: const DetailsScreen(),
  ),
)

// and where you navigate
context.push('/details', extra: RevealOrigin.fromContext(context));
```

The page the tap came from has to stay under the new one, or there is nothing left to grow out of and to close into. With `context.go` that means nested routes. Two routes side by side replace one another: the list goes away in the same frame the details come in, and the tapped card with it.

```dart
GoRoute(
  path: '/events',
  builder: (context, state) => const EventsScreen(),
  routes: [
    // Same address as a flat '/events/:id', but the list stays below
    GoRoute(
      path: ':id',
      pageBuilder: (context, state) => CircleRevealPage(
        key: state.pageKey,
        origin: state.extra as RevealOrigin? ??
            RevealOrigin.fromPoint(Offset.zero),
        child: EventScreen(id: state.pathParameters['id']!),
      ),
    ),
  ],
)
```

`extra` is null when the address is opened directly, from a link or after a restart, so have an origin ready for that. Other flat routes that share the prefix keep working: an address that matches none of the children falls through to the next top level route.

For a route of your own there is the transition itself, `CircleRevealTransition`.

## Back gestures

`backGesture` on `CircleReveal`, the routes and the functions says which gestures close what opened.

- `RevealBackGesture.platform`, the default. On Android the predictive back gesture shrinks the circle under the finger, and letting go closes it or lets it open again. On iOS and macOS a page can be swiped back from the edge of the screen.
- `RevealBackGesture.always` adds the swipe from the edge on every platform.
- `RevealBackGesture.none` leaves only the back button and `Navigator.pop`.

Predictive back needs Android 13 or newer and this in `android/app/src/main/AndroidManifest.xml`, on the `<application>` tag:

```xml
android:enableOnBackInvokedCallback="true"
```

## Good to know

- **Map markers and list items need a key.** A map builds its markers again whenever it moves, and a list does the same with its rows. Without a key the widget that was tapped is thrown away and a new one takes its place, and the page has nothing to close back into. With `onBeforeReveal` moving the map or the list it can even happen before the reveal starts, and then nothing opens. A key on the marker or the row keeps it alive: `Marker(key: ValueKey(place.id), ...)`.
- **Judge it in profile mode.** A debug build drops most frames of a reveal on a low end phone. `flutter run --profile` shows what users get.
- **Color first wants the page's real background color.** If `color` is different from what the page paints, you see a jump at the end.
- **`behindScale` needs a page behind that plays along.** Material and Cupertino pages do. A route that ignores delegated transitions just stays still.
- **A sheet with a list inside** closes by its drag handle or header, the list keeps its own drags. Give it `isScrollControlled: true` when it should be taller than 9/16 of the screen.
- **Blur is a picture.** `barrierBlur` takes a picture of what is behind when the page or dialog opens and blurs that once, so what is behind does not update under the blur while it is open. For a video or a moving map behind it, use `barrierBlurMode: RevealBlurMode.live`, which costs more. `RevealEntrance.blur` holds the page as a picture the same way while it comes in.
- **Zoom and slide entrances hold the page as a picture** while the reveal runs, so an animation inside the page starts moving when the reveal is done.
- **A page under a nested navigator** opens inside that navigator's area. Pass `rootNavigator: true` to cover the whole screen.

## License

MIT License - see [LICENSE](LICENSE) for details.
