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
    final sw0 = w * 0.5; // a little smaller
    final h = sw0 * 150 / 958 + 8; // its own fixed space above the mics
    // no fixed banner: for every gift a strip comes with the sender's name and the gift; the strip
    // itself breathes from see-through to dark and back (like a dimmer); the space stays so mics never jump
    // only half its height is kept free; the strip grows up over the trophy row, never down onto the mics
    return SizedBox(
      height: h * 0.45, // sits higher: most of it rises over the row above, not down onto the mics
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
                final sh = sw * 150 / 958;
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
                    alignment: const Alignment(0.35, 0),
                    child: SizedBox(
                      width: sw,
                      height: sh,
                      child: Opacity(
                        opacity: ((0.55 + 0.45 * k) * op).clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: sc,
                          child: Stack(clipBehavior: Clip.none, children: [
                          Positioned.fill(
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(sh * 0.45),
                                  child: Image.asset('assets/win_strip2.webp', fit: BoxFit.fill, gaplessPlayback: true))),
                          // the strip art says WIN: for a gift it is covered with PLAY (WIN only for game wins)
                          if (it.game.isEmpty)
                            Positioned(
                              left: sw * 0.205,
                              width: sw * 0.215,
                              top: sh * 0.17,
                              bottom: sh * 0.17,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(sh * 0.2),
                                  gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0xFF1B3F9E), Color(0xFF0E1F5C)]),
                                ),
                                child: ShaderMask(
                                  shaderCallback: (r) => const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [Color(0xFFFFE27A), Color(0xFFFF8A1E)]).createShader(r),
                                  child: Text('PLAY',
                                      style: TextStyle(
                                          fontSize: sh * 0.46,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                          letterSpacing: 1,
                                          shadows: const [Shadow(color: Color(0xFF7A3B00), blurRadius: 3, offset: Offset(0, 1))])),
                                ),
                              ),
                            ),
                          Positioned(
                            left: sw * 0.1221 - sw * 0.0939 * 0.55,
                            top: sh * 0.517 - sw * 0.0939 * 0.55,
                            child: ClipOval(child: Avatar(it.name, pic: it.pic, size: sw * 0.0939 * 1.1, ring: false)),
                          ),
                          Positioned(
                            left: sw * 0.555,
                            width: sw * 0.36,
                            top: 0,
                            bottom: 0,
                            child: Row(children: [
                              it.game.isNotEmpty
                                  ? Icon(Icons.emoji_events_rounded, size: sh * 0.55, color: const Color(0xFFFFD45E))
                                  : giftPic(it.gift, sh * 0.62),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(it.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
                                  Text(it.note.isNotEmpty ? it.note : it.game.isNotEmpty ? 'won in ${it.game}' : 'played ${it.gift.name}${it.count > 1 ? ' x${it.count}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 8, color: Color(0xFFFFE08A), fontWeight: FontWeight.w800, shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
                                ]),
                              ),
                              // WIN only for game wins; gifts just show who played which gift
                              if (it.won > 0 && it.game.isNotEmpty)
                                Text('WIN ${fmtWin(it.won)}',
                                    style: TextStyle(fontSize: sh * 0.26, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic,
                                        color: const Color(0xFFFFE08A), shadows: const [Shadow(color: Color(0xFFFF8A00), blurRadius: 8)])),
                            ]),
                          ),
                        ]),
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
