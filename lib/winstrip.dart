// Winnings / gift strip above the mics: shows who played which gift (and lucky wins) one after another.
// The banner glows brighter and softer like a light on a dimmer. When his own banner art arrives it goes
// in assets/win_banner.webp and is used behind the text automatically.
import 'dart:math';
import 'package:flutter/material.dart';
import 'giftfly.dart' show giftPic;
import 'ui.dart';

class WinItem {
  WinItem({required this.name, required this.pic, required this.gift, required this.count, this.won = 0, this.game = '', this.note = ''});
  final String note; // own line instead of 'played gift' (worldwide gifts from other rooms)
  final String name, pic, game; // game: which game it was won in (empty = a gift)
  final Gift gift;
  final int count, won;
}

class WinStrip extends StatefulWidget {
  final int level; // room level: the strip shines more as the room grows
  const WinStrip({super.key, this.level = 0});
  @override
  State<WinStrip> createState() => WinStripState();
}

class WinStripState extends State<WinStrip> with TickerProviderStateMixin {
  final _queue = <WinItem>[];
  WinItem? cur;
  int mode = 0; // how this item comes in: 0 blink, 1 grow, 2 from right, 3 from left, 4 from top
  final _rnd = Random();
  late final AnimationController dim = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat(reverse: true);
  late final AnimationController slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));

  void add(WinItem it) {
    if (it.name.isEmpty) return;
    _queue.add(it);
    if (_queue.length > 12) _queue.removeAt(0);
    if (cur == null) _next();
  }

  Future<void> _next() async {
    if (!mounted) return;
    if (_queue.isEmpty) {
      setState(() => cur = null);
      return;
    }
    setState(() {
      cur = _queue.removeAt(0);
      mode = _rnd.nextInt(5);
    });
    await slide.forward(from: 0);
    await Future.delayed(Duration(milliseconds: _queue.isEmpty ? 4000 : 2200));
    if (!mounted) return;
    await slide.reverse();
    _next();
  }

  @override
  void dispose() {
    dim.dispose();
    slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final it = cur;
    final w = MediaQuery.of(context).size.width;
    // narrower strip: from under the end of the room name to the power button (not side to side)
    // big gold WIN banner like his reference app: about 4/5 of the screen wide, over the top of the room
    final sw0 = w * 0.6; // smaller strip (it was too big over the room top)
    final h = sw0 / 3;
    // no fixed banner: for every gift a strip comes with the sender's name and the gift; the strip
    // itself breathes from see-through to dark and back (like a dimmer); the space stays so mics never jump
    // only half its height is kept free; the strip grows up over the trophy row, never down onto the mics
    return SizedBox(
      height: h * 0.12, // nearly all of it rises over the trophy row: no big gap above the mics
      child: OverflowBox(
        alignment: Alignment.bottomCenter,
        maxHeight: h,
        minHeight: h,
        // no gift / game win right now: no strip at all (it only comes when someone plays)
        child: it == null
          ? const SizedBox.shrink()
          : AnimatedBuilder(
              animation: Listenable.merge([dim, slide]),
              builder: (_, __) {
                final k = Curves.easeInOut.transform(dim.value); // 0 = see-through, 1 = dark
                final show = Curves.easeOut.transform(slide.value);
                final sw = sw0;
                final sh = sw / 3; // his dragon slide art is 3:1
                // always ends in the same place; only the way it comes in changes each time
                var x = 0.0, y = 0.0, sc = 1.0, op = show;
                switch (mode) {
                  case 0: // blink a few times, then stay
                    op = show < 1 ? ((show * 6).floor().isEven ? show : 0.25 * show) : 1.0;
                  case 1: // small to big
                    sc = 0.4 + 0.6 * Curves.easeOutBack.transform(slide.value);
                  case 2:
                    x = (1 - show) * w;
                  case 3:
                    x = -(1 - show) * w;
                  default:
                    y = -(1 - show) * sh * 2.5;
                }
                // his blue-gold WIN strip art (wheel taken out); sender DP in the round hole, gift + name on the ribbon;
                // the strip breathes softer/brighter like a dimmer
                return Transform.translate(
                  offset: Offset(x, y),
                  child: Align(
                    alignment: Alignment.center,
                    child: SizedBox(
                      width: sw,
                      height: sh,
                      child: Opacity(
                        opacity: ((0.55 + 0.45 * k) * op).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: sc,
                          child: Builder(builder: (_) {
                          // his dragon slide (same art as the entry slides), stronger as the room level grows
                          final t = (widget.level / 11).ceil().clamp(1, 9);
                          const holes = [
                            [0.140, 0.342, 0.211, 0.820], [0.180, 0.358, 0.256, 0.782], [0.180, 0.358, 0.256, 0.789],
                            [0.182, 0.358, 0.256, 0.782], [0.185, 0.358, 0.256, 0.782], [0.182, 0.358, 0.256, 0.782],
                            [0.185, 0.358, 0.263, 0.789], [0.180, 0.352, 0.256, 0.789], [0.180, 0.358, 0.256, 0.782],
                          ];
                          final o = holes[t - 1];
                          final d = (o[3] - o[2]) * sh * 1.02;
                          final cx = (o[0] + o[1]) / 2 * sw, cy = (o[2] + o[3]) / 2 * sh;
                          return Stack(clipBehavior: Clip.none, children: [
                          Positioned(left: cx - d / 2, top: cy - d / 2, child: ClipOval(child: Avatar(it.name, pic: it.pic, size: d, ring: false))),
                          Positioned.fill(child: Image.asset('assets/entry_slide_$t.webp', fit: BoxFit.fill, gaplessPlayback: true)),
                          // name + what happened on the black panel
                          Positioned(
                            left: sw * 0.40,
                            right: sw * 0.20,
                            top: sh * 0.28,
                            bottom: sh * 0.28,
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(it.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: sh * 0.15, color: Colors.white, fontWeight: FontWeight.w900,
                                      shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
                              it.won > 0 && it.game.isNotEmpty
                                  ? Text('WIN ${fmtWin(it.won)}',
                                      maxLines: 1,
                                      style: TextStyle(fontSize: sh * 0.15, fontWeight: FontWeight.w900, color: const Color(0xFFFFE08A),
                                          shadows: const [Shadow(color: Color(0xFFFF8A00), blurRadius: 8)]))
                                  : Text(it.note.isNotEmpty ? it.note : 'played ${it.gift.name}${it.count > 1 ? ' x${it.count}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: sh * 0.12, color: const Color(0xFFFFE08A), fontWeight: FontWeight.w800,
                                          shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
                            ]),
                          ),
                          // the gift (or a trophy for a game win) at the right end of the panel
                          Positioned(
                            right: sw * 0.10,
                            top: sh * 0.5 - sh * 0.2,
                            child: SizedBox(
                              width: sh * 0.4,
                              height: sh * 0.4,
                              child: it.game.isNotEmpty
                                  ? Icon(Icons.emoji_events_rounded, size: sh * 0.34, color: const Color(0xFFFFD45E))
                                  : giftPic(it.gift, sh * 0.36),
                            ),
                          ),
                          ]);
                          }),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
      )
    );
  }
}

String fmtWin(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
