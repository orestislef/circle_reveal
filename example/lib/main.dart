import 'package:circle_reveal/circle_reveal.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // For the dialog that opens out of the last tap, see the Options tab
  RevealOrigin.trackTaps();
  runApp(const DemoApp());
}

const _ink = Color(0xFF0B0B12);
const _indigo = Color(0xFF4B4DED);
const _peach = Color(0xFFFFD9C7);

/// Whether the cards put a Hero on their icon, to see how a Hero flies
/// together with the reveal.
final _heroTags = ValueNotifier<bool>(false);

class DemoApp extends StatelessWidget {
  const DemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'circle_reveal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _indigo),
        scaffoldBackgroundColor: const Color(0xFFF4F3FB),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;
  bool _slow = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('circle_reveal'),
        actions: [
          const Center(child: Text('Hero')),
          ValueListenableBuilder<bool>(
            valueListenable: _heroTags,
            builder: (context, value, _) => Switch(
              value: value,
              onChanged: (value) => _heroTags.value = value,
            ),
          ),
          const Center(child: Text('Slow')),
          Switch(
            value: _slow,
            onChanged: (value) {
              setState(() => _slow = value);
              timeDilation = value ? 4 : 1;
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: const [CardsTab(), MapTab(), OptionsTab()],
      ),
      floatingActionButton: CircleReveal<void>(
        style: const RevealStyle(
          color: _ink,
          originColor: _indigo,
          start: RevealStart.circle,
          entrance: RevealEntrance.slide,
        ),
        builder: (context) => const DetailScreen(
          title: 'From a FAB',
          subtitle: 'The button itself opens up into the page.',
          icon: Icons.add,
          color: _ink,
        ),
        triggerBuilder: (context, open) => FloatingActionButton(
          backgroundColor: _indigo,
          foregroundColor: Colors.white,
          shape: const CircleBorder(),
          onPressed: open,
          child: const Icon(Icons.add),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view), label: 'Cards'),
          NavigationDestination(icon: Icon(Icons.map), label: 'Map'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Options'),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------- cards

class _Item {
  const _Item(this.title, this.subtitle, this.icon, this.color);

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
}

const _items = [
  _Item('Progress', 'The card itself opens up', Icons.show_chart, _ink),
  _Item('Running', 'Starts where you touch', Icons.directions_run, _indigo),
  _Item('Water', 'Blurs into focus', Icons.water_drop, Color(0xFF0E7C86)),
  _Item('Sleep', 'Zooms in', Icons.bedtime, Color(0xFF5B2A86)),
  _Item('Food', 'Slides up', Icons.restaurant, Color(0xFFB3401E)),
  _Item('Focus', 'Fades in', Icons.center_focus_strong, Color(0xFF1F6F43)),
];

const _entrances = [
  RevealEntrance.none,
  RevealEntrance.none,
  RevealEntrance.blur,
  RevealEntrance.zoom,
  RevealEntrance.slide,
  RevealEntrance.fade,
];

class CardsTab extends StatelessWidget {
  const CardsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.95,
      ),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        return CircleReveal<void>(
          // The second card starts under the finger, the rest at the center
          // Starts under the finger, closes back into the whole card
          startAtTap: index == 1,
          style: RevealStyle(
            color: item.color,
            // The card's own rounded shape grows into the circle
            start: index == 1 ? RevealStart.point : RevealStart.shape,
            entrance: _entrances[index],
          ),
          builder: (context) => DetailScreen(
            title: item.title,
            subtitle: item.subtitle,
            icon: item.icon,
            color: item.color,
            heroTag: _heroTags.value ? item.title : null,
          ),
          child: _Card(item: item),
        );
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.item});

  final _Item item;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: item.color,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox.square(
              dimension: 40,
              child: ValueListenableBuilder<bool>(
                valueListenable: _heroTags,
                builder: (context, hero, _) {
                  final badge = _Badge(icon: item.icon, color: item.color);
                  return hero ? Hero(tag: item.title, child: badge) : badge;
                },
              ),
            ),
            const Spacer(),
            Text(
              item.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              item.subtitle,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round badge with an icon that scales with it, so a Hero can fly it
/// from the small one on a card to the big one on the page.
class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: _peach, shape: BoxShape.circle),
      child: FractionallySizedBox(
        widthFactor: 0.6,
        heightFactor: 0.6,
        child: FittedBox(child: Icon(icon, color: color)),
      ),
    );
  }
}

// ------------------------------------------------------------------------ map

class _Place {
  const _Place(this.name, this.about, this.point, this.icon, this.color);

  final String name;
  final String about;
  final LatLng point;
  final IconData icon;
  final Color color;
}

const _places = [
  _Place(
    'Acropolis',
    'The hill above the city.',
    LatLng(37.9715, 23.7267),
    Icons.account_balance,
    Color(0xFF0E7C86),
  ),
  _Place(
    'Lycabettus',
    'The best view at sunset.',
    LatLng(37.9819, 23.7433),
    Icons.landscape,
    Color(0xFF1F6F43),
  ),
  _Place(
    'Syntagma',
    'The main square.',
    LatLng(37.9755, 23.7348),
    Icons.location_city,
    Color(0xFF5B2A86),
  ),
  _Place(
    'National Garden',
    'Shade in the middle of town.',
    LatLng(37.9726, 23.7375),
    Icons.park,
    Color(0xFFB3401E),
  ),
  _Place(
    'Panathenaic Stadium',
    'All marble, built for the 1896 games.',
    LatLng(37.9683, 23.7411),
    Icons.stadium,
    Color(0xFF1565C0),
  ),
];

class MapTab extends StatelessWidget {
  const MapTab({super.key});

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: const MapOptions(
        initialCenter: LatLng(37.9752, 23.7355),
        initialZoom: 14.3,
        interactionOptions: InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'gr.orestislef.circle_reveal_example',
        ),
        MarkerLayer(
          markers: [
            for (final place in _places)
              Marker(
                key: ValueKey(place.name),
                point: place.point,
                width: 52,
                height: 52,
                child: CircleReveal<void>(
                  style: const RevealStyle(
                    elevation: 12,
                    edgeColor: Colors.white,
                    edgeWidth: 3,
                  ),
                  builder: (context) => DetailScreen(
                    title: place.name,
                    subtitle: place.about,
                    icon: place.icon,
                    color: place.color,
                    heroTag: _heroTags.value ? place.name : null,
                  ),
                  child: _Pin(place: place),
                ),
              ),
          ],
        ),
        const Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: EdgeInsets.all(6),
            child: Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 11, color: Colors.black87),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.place});

  final _Place place;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: place.color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: ValueListenableBuilder<bool>(
        valueListenable: _heroTags,
        builder: (context, hero, _) => hero
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: Hero(
                  tag: place.name,
                  child: _Badge(icon: place.icon, color: place.color),
                ),
              )
            : Icon(place.icon, color: Colors.white, size: 24),
      ),
    );
  }
}

// -------------------------------------------------------------------- options

class OptionsTab extends StatelessWidget {
  const OptionsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const _Header('Dialogs'),
        _Row(
          title: 'Dialog',
          subtitle: 'A bubble flies out of the avatar',
          leading: (color) => CircleReveal<void>.dialog(
            builder: (context) => const _DemoDialog(),
            child: _Dot(Icons.chat_bubble, color),
          ),
        ),
        _Row(
          title: 'Solid dialog',
          subtitle: 'The avatar grows into the dialog',
          leading: (color) => CircleReveal<void>.dialog(
            style: RevealStyle.dialog(
              color: Colors.white,
              originColor: color,
              entrance: RevealEntrance.fade,
            ),
            builder: (context) => const _DemoDialog(),
            child: _Dot(Icons.circle, color),
          ),
        ),
        _Row(
          title: 'Blurred background',
          subtitle: 'barrierBlur',
          leading: (color) => CircleReveal<void>.dialog(
            style: const RevealStyle.dialog(
              barrierBlur: 8,
              barrierColor: Color(0x55000000),
            ),
            builder: (context) => const _DemoDialog(),
            child: _Dot(Icons.blur_on, color),
          ),
        ),
        _Row(
          title: 'Bottom sheet',
          subtitle: 'CircleReveal.sheet, drag it down, type in it',
          leading: (color) => CircleReveal<void>.sheet(
            style: RevealStyle.dialog(color: Colors.white, originColor: color),
            showDragHandle: true,
            builder: (context) => const _DemoSheet(),
            child: _Dot(Icons.vertical_align_bottom, color),
          ),
        ),
        _Row(
          title: 'Menu',
          subtitle: 'CircleReveal.menu, opens next to the avatar',
          leading: (color) => CircleReveal<String>.menu(
            builder: (context) => const _DemoMenu(),
            child: _Dot(Icons.more_horiz, color),
          ),
        ),
        const _Header('Pages'),
        _Row(
          title: 'See-through',
          subtitle: 'The page shows inside the circle',
          leading: (color) => CircleReveal<void>(
            builder: (context) => _page('See-through', color, Icons.visibility),
            child: _Dot(Icons.visibility, color, heroTag: 'See-through'),
          ),
        ),
        _Row(
          title: 'Ring and shadow',
          subtitle: 'edgeColor, elevation',
          leading: (color) => CircleReveal<void>(
            style: const RevealStyle(
              elevation: 16,
              edgeColor: _peach,
              edgeWidth: 4,
            ),
            builder: (context) =>
                _page('Ring and shadow', color, Icons.trip_origin),
            child: _Dot(Icons.trip_origin, color, heroTag: 'Ring and shadow'),
          ),
        ),
        _Row(
          title: 'Zoom into it',
          subtitle: 'behindScale, the screen behind moves too',
          leading: (color) => CircleReveal<void>(
            style: const RevealStyle(behindScale: 1.25),
            builder: (context) => _page('Zoom into it', color, Icons.zoom_in),
            child: _Dot(Icons.zoom_in, color, heroTag: 'Zoom into it'),
          ),
        ),
        _Row(
          title: 'Fly',
          subtitle: 'RevealMotion.fly on a page',
          leading: (color) => CircleReveal<void>(
            style: const RevealStyle(
              motion: RevealMotion.fly,
              start: RevealStart.circle,
              entrance: RevealEntrance.zoom,
              entranceScale: 0.6,
            ),
            builder: (context) => _page('Fly', color, Icons.flight_takeoff),
            child: _Dot(Icons.flight_takeoff, color, heroTag: 'Fly'),
          ),
        ),
        _Row(
          title: 'Bouncy',
          subtitle: 'Any curve, any duration',
          leading: (color) => CircleReveal<void>(
            style: RevealStyle(
              color: color,
              start: RevealStart.circle,
              curve: Curves.easeOutBack,
              duration: const Duration(milliseconds: 900),
              entrance: RevealEntrance.zoom,
            ),
            builder: (context) =>
                _page('Bouncy', color, Icons.sports_basketball),
            child: _Dot(Icons.sports_basketball, color, heroTag: 'Bouncy'),
          ),
        ),
        _Row(
          title: 'Any shape',
          subtitle: 'A star opens as a star',
          leading: (color) => CircleReveal<void>(
            style: RevealStyle(color: color),
            builder: (context) => _page('Any shape', color),
            child: SizedBox.square(
              dimension: 52,
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: color,
                  shape: const StarBorder(
                    points: 5,
                    innerRadiusRatio: 0.5,
                    pointRounding: 0.3,
                  ),
                ),
              ),
            ),
          ),
        ),
        _Row(
          title: 'Swipe back',
          subtitle: 'RevealBackGesture.always, drag from the left edge',
          leading: (color) => CircleReveal<void>(
            backGesture: RevealBackGesture.always,
            builder: (context) => _page('Swipe back', color),
            child: _Dot(Icons.swipe_right, color),
          ),
        ),
        const _Header('From code'),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            Builder(
              builder: (context) => FilledButton.icon(
                icon: const Icon(Icons.bolt),
                label: const Text('pushCircleReveal'),
                onPressed: () => pushCircleReveal<void>(
                  context,
                  style: const RevealStyle(color: _ink, originColor: _indigo),
                  builder: (context) => _page('From a button', _ink),
                ),
              ),
            ),
            // The context here is the whole tab, not the button, so the
            // dialog opens out of where the finger last touched
            FilledButton.tonalIcon(
              icon: const Icon(Icons.touch_app),
              label: const Text('Last tap'),
              onPressed: () => showCircleRevealDialog<void>(
                context,
                builder: (context) => const _DemoDialog(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static Widget _page(
    String title,
    Color color, [
    IconData icon = Icons.auto_awesome,
  ]) => DetailScreen(
    title: title,
    subtitle: 'Go back and the circle closes into where it came from.',
    icon: icon,
    color: color,
    heroTag: _heroTags.value && icon != Icons.auto_awesome ? title : null,
  );
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w700,
          color: Colors.black54,
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.subtitle,
    required this.leading,
  });

  final String title;
  final String subtitle;
  final Widget Function(Color color) leading;

  static const _colors = [
    _indigo,
    Color(0xFF0E7C86),
    Color(0xFFB3401E),
    Color(0xFF5B2A86),
    Color(0xFF1F6F43),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _colors[title.length % _colors.length];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          leading(color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(subtitle, style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.icon, this.color, {this.heroTag});

  final IconData icon;
  final Color color;

  /// Set on the rows that open a page, for the Hero switch.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final heroTag = this.heroTag;
    return CircleAvatar(
      radius: 26,
      backgroundColor: color,
      foregroundColor: Colors.white,
      child: ValueListenableBuilder<bool>(
        valueListenable: _heroTags,
        builder: (context, hero, _) => hero && heroTag != null
            ? Padding(
                padding: const EdgeInsets.all(9),
                child: Hero(
                  tag: heroTag,
                  child: _Badge(icon: icon, color: color),
                ),
              )
            : Icon(icon),
      ),
    );
  }
}

class _DemoSheet extends StatelessWidget {
  const _DemoSheet();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: Padding(
          // The top 24 are for the drag handle
          padding: const EdgeInsets.only(top: 24, bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  decoration: InputDecoration(
                    labelText: 'Add a note',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              for (final (icon, text) in const [
                (Icons.share, 'Share'),
                (Icons.link, 'Copy link'),
                (Icons.bookmark_add, 'Save for later'),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(text),
                  onTap: () => Navigator.pop(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoMenu extends StatelessWidget {
  const _DemoMenu();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 200,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final text in const ['Edit', 'Duplicate', 'Delete'])
              ListTile(
                title: Text(text),
                onTap: () => Navigator.pop(context, text),
              ),
          ],
        ),
      ),
    );
  }
}

class _DemoDialog extends StatelessWidget {
  const _DemoDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('Hello'),
      content: const Text(
        'This is a plain AlertDialog. It came out of the circle you tapped '
        'and goes back into it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

// --------------------------------------------------------------------- detail

class DetailScreen extends StatelessWidget {
  const DetailScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.heroTag,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;

  /// When set, the icon is the other end of a Hero with this tag.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: color,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.arrow_back),
              ),
              const SizedBox(height: 28),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 34,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                style: const TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 28),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white12,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Center(
                    child: heroTag == null
                        ? Icon(icon, size: 120, color: _peach)
                        : SizedBox.square(
                            dimension: 140,
                            child: Hero(
                              tag: heroTag!,
                              child: _Badge(icon: icon, color: color),
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              for (final width in const [1.0, 0.8, 0.55])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FractionallySizedBox(
                    widthFactor: width,
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                      ),
                      child: SizedBox(height: 14),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
