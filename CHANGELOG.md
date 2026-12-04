## 0.3.1

* Sheets no longer zoom in after the shape has landed, which looked like the sheet opening twice. `RevealStyle.sheet()` is the new default for sheets: the dialog style with the content fading in where it stands

## 0.3.0

* `RevealOrigin.lastTap()`, where the screen was last touched, and `RevealOrigin.trackTaps()` to start remembering taps. No widget needed
* `showCircleRevealDialog` takes what `showDialog` takes: `barrierColor`, `useRootNavigator`, `routeSettings`, `anchorPoint`, `traversalEdgeBehavior`, `requestFocus`, and a barrier label by default. `rootNavigator` and `settings` still work on the dialog, sheet and menu functions and are deprecated
* With no `from` and the context of a whole screen, dialogs, sheets, menus and pages open out of the last tap. With no tap to go by, a dialog opens as a plain one that fades in. They used to open from the middle of the screen
* Dialogs, sheets, menus and pages opened with the functions keep the themes around their context, like `showDialog`
* Sheets stay above the keyboard, close when dragged down, are at most 640 wide and 9/16 of the screen tall, and take `showDragHandle`, `enableDrag`, `isScrollControlled`, `constraints` and a background color. The new `RevealSheet` widget does it. `showCircleRevealSheet(bare: true)` is the sheet as it was
* `startAt` on `RevealOrigin.fromContext` and `fromKey`, and `CircleReveal.startAtTap`: the circle starts under the finger and closes back into the whole widget
* `haptic` on `pushCircleReveal`, `showCircleRevealDialog`, `showCircleRevealSheet`, `showCircleRevealMenu` and `CircleRevealPage`
* `anchorPoint` on `CircleRevealDialogRoute`
* README: nested routes for go_router, a recipe for Material popup menu items, keys on map markers, profile mode

## 0.2.0

* Back gestures. Android's predictive back moves the circle with the finger, and pages swipe back from the edge on iOS and macOS. `RevealBackGesture` picks which ones are on
* `CircleReveal.sheet` and `CircleReveal.menu`, with `showCircleRevealSheet`, `showCircleRevealMenu` and `RevealPlacement` on the dialog route
* `CircleRevealPage`, a `Page` for `Navigator.pages` and go_router
* Any shape as the start: a `StarBorder`, a bevel or any `ShapeBorder` is read off the widget, or set with `RevealStyle.originShape`
* `barrierBlur` now blurs a picture of what is behind once and fades it in. That was most of the dropped frames on a low end phone. `RevealBlurMode.live` brings the old backdrop blur back
* `RevealEntrance.blur`, `zoom` and `slide` hold the page as a picture while they run, and nothing the size of the screen is drawn twice any more
* `RevealStyle.menu()`
* The example runs on Windows, macOS and Linux too
* More tests: right-to-left, tablets, foldables, an open keyboard, nested navigators, and pictures of single frames

## 0.1.0

* Initial release
* `CircleReveal`, wrap any widget and tapping it opens a page out of it. `CircleReveal.dialog` for dialogs, `triggerBuilder` for buttons
* `CircleRevealRoute` and `CircleRevealDialogRoute`, with `pushCircleReveal` and `showCircleRevealDialog` to open them in one call
* `CircleRevealTransition` for your own routes and for go_router
* `RevealOrigin` from a context, a key, a point or a rect. Widgets are measured on every frame, so closing goes back to where the widget is now
* `RevealStyle`: see-through or solid color, expand or fly, entrances (fade, zoom, slide, blur), shadow and ring on the edge, barrier color and blur, zoom of the screen behind
* Starts as the widget's own shape and closes back into it, fading off the widget at the end. `RevealStart.circle` and `RevealStart.point` for the other looks
* Fades instead when the system asks for reduced motion
