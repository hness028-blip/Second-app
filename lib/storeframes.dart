/// The moving frames sold in the Store (owner 2 Jan): cut out of his own videos, rented with coins for 7, 15 or 30 days.
/// They belong to no VIP level and no post. Names and prices live here; the pictures are assets/<id>.zip (moving) and
/// assets/<id>.png (still) with a hole in kFrameHole (me.dart). One without a hole there has no picture yet and is not shown.
library;

import 'package:flutter/material.dart';

import 'me.dart' show Item, kFrameHole, toast;
import 'roomhome.dart' show RoomFrameDemo, canMoveFrame, kMoveFrameVip;
import 'state.dart';
import 'svga.dart' show ZipAnim;
import 'ui.dart';

const _rows = <(String, String, int)>[
  // prices approved by the owner
  ('v1', 'Purple Flame', 1500),
  ('v2', 'Golden Hawk', 1500),
  ('v3', 'Royal Emerald', 1500),
  ('v4', 'Emerald Wings', 1500),
  ('v5', 'Ruby Wings', 2000),
  ('v7', 'Sapphire Crown', 2000),
  ('v6', 'Golden Lion', 2500),
  ('v8', 'Red King', 2500),
  // the lion frames, first meant for SVIP 1-8 (prices: our proposal)
  ('w1', 'Ocean Gold', 2500),
  ('w2', 'Rose Gold', 2500),
  ('w3', 'Amber Gold', 2500),
  ('w4', 'Jade Gold', 2500),
  ('w5', 'Royal Sapphire', 3000),
  ('w6', 'Crimson Gold', 3000),
  ('w7', 'Violet Dragon', 3000),
  ('w8', 'Fire Lion', 3000),
  // extra frames without a post (prices: our proposal)
  ('x1', 'Red Gold Crown', 1000),
  ('x2', 'Fire Ruby', 1000),
  ('x3', 'Ice Star', 1000),
  ('x4', 'Emerald Storm', 1000),
  ('x5', 'Golden Laurel', 1000),
  ('x6', 'Blue Gem Flame', 1000),
  ('x7', 'Violet Gold', 1000),
  ('x8', 'Champagne Wings', 1000),
  ('x9', 'Red Gold Ring', 1000),
  ('x10', 'Purple Phoenix', 1000),
  ('x11', 'Bronze Wings', 1000),
  ('x12', 'Lilac Crystal', 1000),
  ('x13', 'Rose Star', 1000),
  ('x14', 'Golden Coins', 1000),
  ('x15', 'Pink Treasure', 1000),
  ('x16', 'Royal Blaze', 1000),
  ('x17', 'Turquoise Gold', 1000),
  ('x18', 'Amber Crown', 1000),
  ('x19', 'Orange Flame', 1000),
  ('x20', 'Golden Treasure', 1000),
  ('x21', 'Midnight Dragon', 1000),
  ('x22', 'Molten Gold', 1000),
  ('x23', 'Golden Music', 1000),
  ('x24', 'Diamond Wings', 1000),
  ('x25', 'Ruby Crown', 1000),
  ('x26', 'Sun Wings', 1000),
  ('x27', 'Purple Lion', 1000),
];

final List<Item> kStoreFrames = [
  for (final (id, name, price) in _rows)
    if (kFrameHole.containsKey('frame_pulse_$id')) Item('frame_pulse_$id', name, 'frame_pulse_$id', price),
];

Item? storeFrameItem(String key) {
  for (final it in kStoreFrames) {
    if (it.key == key) return it;
  }
  return null;
}

/// A moving frame on a long shelf: it moves only while it is on the screen, else the still picture stands there.
/// Forty moving ones at once would fill the memory of a small phone.
class ShelfFrame extends StatefulWidget {
  final String frame;
  final double size;
  const ShelfFrame(this.frame, {super.key, required this.size});
  @override
  State<ShelfFrame> createState() => _ShelfFrameState();
}

class _ShelfFrameState extends State<ShelfFrame> {
  ScrollPosition? _pos;
  bool _on = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // the page that scrolls up and down, not a grid inside it that cannot scroll
    final p = Scrollable.maybeOf(context, axis: Axis.vertical);
    var at = p;
    while (at != null && at.position.physics is NeverScrollableScrollPhysics) {
      at = Scrollable.maybeOf(at.context, axis: Axis.vertical);
    }
    final pos = at?.position;
    if (pos != _pos) {
      _pos?.removeListener(_look);
      _pos = pos?..addListener(_look);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void dispose() {
    _pos?.removeListener(_look);
    super.dispose();
  }

  void _look() {
    if (!mounted) return;
    final b = context.findRenderObject();
    if (b is! RenderBox || !b.attached || !b.hasSize) return;
    final y = b.localToGlobal(Offset.zero).dy;
    final on = y > -b.size.height && y < MediaQuery.sizeOf(context).height;
    if (on != _on) setState(() => _on = on);
  }

  @override
  Widget build(BuildContext context) {
    final still = Image.asset('assets/${widget.frame}.png', width: widget.size, height: widget.size, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox());
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: _on ? ZipAnim('assets/${widget.frame}.zip', size: widget.size) : still,
    );
  }
}

/// Store > Room Frame: nothing here costs coins. Three come with VIP4, VIP6 and VIP8, the numbered ones belong to the
/// three rooms with the most gifts (roomhome.dart). They are put on in the room itself.
class RoomFrameShelf extends StatelessWidget {
  const RoomFrameShelf({super.key});

  static const _names = {'star': 'Golden Star', 'emerald': 'Green Jewel', 'rose': 'Purple Rose'};

  @override
  Widget build(BuildContext context) {
    Widget head(String t, String sub) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: Row(children: [
            Expanded(child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
            Text(sub, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: kGold)),
          ]),
        );
    Widget card(String id, String name, String how, bool mine, String tell) => InkWell(
          onTap: () => toast(context, tell),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(colors: [Color(0xFF2A2236), Color(0xFF16131D)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
              border: Border.all(color: mine ? const Color(0xFF19C7B3) : Colors.white10),
            ),
            child: Column(children: [
              Expanded(child: Center(child: FittedBox(child: RoomFrameDemo(id, size: 90)))),
              const SizedBox(height: 4),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              Text(how, maxLines: 1, style: const TextStyle(fontSize: 12, color: Color(0xFF19C7B3), fontWeight: FontWeight.w800)),
            ]),
          ),
        );
    Widget grid(List<Widget> l) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.72,
        children: l);
    return Column(children: [
      head('Comes with VIP', 'for your own room'),
      grid([
        for (final e in kMoveFrameVip.entries)
          card(e.key, _names[e.key] ?? e.key, canMoveFrame(e.key) ? 'Yours' : 'Free with VIP${e.value}', canMoveFrame(e.key),
              canMoveFrame(e.key) ? 'Yours - open your room, Edit room, and pick it under Frame' : 'Free with VIP${e.value}'),
      ]),
      head('Top 3 rooms', 'not for sale'),
      grid([
        for (final s in const ['a', 'b', 'c'])
          for (var p = 1; p <= 3; p++) card('$s$p', 'Top $p', 'By gifts', false, 'Goes by itself to the Top $p room by gifts'),
      ]),
    ]);
  }
}
