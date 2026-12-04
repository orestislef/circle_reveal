# circle_reveal example

Three tabs, every one opening things out of whatever you tap.

**Cards** opens a page out of each card with the color first look, one card
per content entrance (fade, zoom, slide, blur), and one that starts under
your finger.

**Map** opens a place out of its marker on a flutter_map, see-through, with a
ring and a shadow on the circle's edge.

**Options** has the dialogs (a plain `AlertDialog`, a solid one, a blurred
background), a bottom sheet with a drag handle and a text field, a menu, and
the page options one by one: a star that opens as a star, a page that swipes
back from the edge, plus opening from code with `pushCircleReveal` and a
dialog that opens out of the last tap.

The **Slow** switch at the top runs everything four times slower, to see
what each option really does. The floating button is a `CircleReveal` with a
`triggerBuilder`. The **Hero** switch puts a `Hero` on the icons of the cards, the map
markers and the page rows, to see a Hero fly together with the reveal.

```bash
flutter run
```

It also runs in the browser at
[orestislef.github.io/circle_reveal](https://orestislef.github.io/circle_reveal/).
