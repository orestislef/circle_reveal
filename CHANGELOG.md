## 0.1.0

* Initial release
* `CircleReveal`, wrap any widget and tapping it opens a page out of it. `CircleReveal.dialog` for dialogs, `triggerBuilder` for buttons
* `CircleRevealRoute` and `CircleRevealDialogRoute`, with `pushCircleReveal` and `showCircleRevealDialog` to open them in one call
* `CircleRevealTransition` for your own routes and for go_router
* `RevealOrigin` from a context, a key, a point or a rect. Widgets are measured on every frame, so closing goes back to where the widget is now
* `RevealStyle`: see-through or solid color, expand or fly, entrances (fade, zoom, slide, blur), shadow and ring on the edge, barrier color and blur, zoom of the screen behind
* Starts as the widget's own shape and closes back into it, fading off the widget at the end. `RevealStart.circle` and `RevealStart.point` for the other looks
* Fades instead when the system asks for reduced motion
