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
    final h = sw0 * 194 / 520;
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
                final sh = sw * 194 / 520;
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
                          child: Stack(clipBehavior: Clip.none, children: [
                          // gold WIN banner art (WIN crown on the left, DP ring, plaque, round icon on the right)
                          Positioned.fill(child: Image.asset('assets/win_banner.png', fit: BoxFit.fill, gaplessPlayback: true)),
                          // the art says WIN: for a gift it is covered with PLAY (WIN only for game wins)
                          if (it.game.isEmpty)
                            Positioned(
                              left: sw * 0.035,
                              width: sw * 0.215,
                              top: sh * 0.33,
                              height: sh * 0.34,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(sh * 0.12),
                                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                                      colors: [Color(0xFFB0121E), Color(0xFF5A0610)]),
                                  border: Border.all(color: const Color(0xFFFFD36A), width: 1.2),
                                ),
                                padding: EdgeInsets.symmetric(horizontal: sh * 0.04),
                                // the whole word always fits (it was cut to "PLA")
                                child: FittedBox(fit: BoxFit.scaleDown, child: ShaderMask(
                                  shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                                      colors: [Color(0xFFFFF1A8), Color(0xFFFFA31E)]).createShader(r),
                                  child: Text('PLAY',
                                      style: TextStyle(fontSize: sh * 0.22, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic,
                                          color: Colors.white, shadows: const [Shadow(color: Color(0xFF5A2A00), blurRadius: 3, offset: Offset(0, 1))])),
                                )),
                              ),
                            ),
                          // sender's DP in the round ring
                          Positioned(
                            left: sw * (165 / 520) - sw * 0.075,
                            top: sh * (90 / 194) - sw * 0.075,
                            child: ClipOval(child: Avatar(it.name, pic: it.pic, size: sw * 0.15, ring: false)),
                          ),
                          // name + what happened on the plaque
                          Positioned(
                            left: sw * (222 / 520),
                            width: sw * (168 / 520),
                            top: sh * 0.3,
                            bottom: sh * 0.3,
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(it.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: sh * 0.13, color: Colors.white, fontWeight: FontWeight.w900,
                                      fontStyle: FontStyle.italic, shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
                              const SizedBox(height: 2),
                              it.won > 0 && it.game.isNotEmpty
                                  ? Text('Got ${fmtWin(it.won)}',
                                      maxLines: 1,
                                      style: TextStyle(fontSize: sh * 0.15, fontWeight: FontWeight.w900, color: const Color(0xFFFFE08A),
                                          shadows: const [Shadow(color: Color(0xFFFF8A00), blurRadius: 8)]))
                                  : Text(it.note.isNotEmpty ? it.note : 'played ${it.gift.name}${it.count > 1 ? ' x${it.count}' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: sh * 0.11, color: const Color(0xFFFFE08A), fontWeight: FontWeight.w800,
                                          shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
                            ]),
                          ),
                          // right round: the gift (or a trophy for a game win) over the ball
                          Positioned(
                            left: sw * (440 / 520) - sw * 0.07,
                            top: sh * (88 / 194) - sw * 0.07,
                            child: ClipOval(
                              child: Container(
                                width: sw * 0.14,
                                height: sw * 0.14,
                                color: const Color(0xFF2A1240),
                                alignment: Alignment.center,
                                child: it.game.isNotEmpty
                                    ? Icon(Icons.emoji_events_rounded, size: sw * 0.09, color: const Color(0xFFFFD45E))
                                    : giftPic(it.gift, sw * 0.11),
                              ),
                            ),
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
