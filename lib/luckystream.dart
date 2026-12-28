// Lucky gifts (owner 28 Dec, from his video): the gifts come out small at the bottom, one behind the other, grow big in the
// middle of the room, gather in one place right under the last mics, and from there they fly on to everybody who gets them, getting small on
// the way (never dots of light). Until that flight the gifts stay UNDER the last row of mics (owner 28 Dec: lower, each one to be seen whole, 3D, as quick as the finger). Above them, line under line: who sent what to whom, how many. The win is a small plate on the row of All / Chat / Gifts, beside the gifts.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'giftsound.dart';

import 'flavor.dart';
import 'giftfly.dart' show giftAnimPath, giftStill;
import 'me.dart' show fmt;
import 'ui.dart' show Avatar, Gift;

typedef LuckyTo = ({String name, String pic, Offset? at});

class _Bit {
  _Bit(this.born, this.img, this.to);
  final double born; // seconds
  final int img;
  final List<Offset> to; // from the gathering place one flies to every chosen mic
}

class _Line {
  _Line(this.key, this.gift, this.from, this.fromPic, this.to, this.toPic);
  final String key, from, fromPic, to, toPic;
  final Gift gift;
  int count = 1, combo = 1, tick = 0;
  double till = 0, born = 0;
}

class LuckyStreamLayer extends StatefulWidget {
  const LuckyStreamLayer({super.key});
  @override
  State<LuckyStreamLayer> createState() => LuckyStreamLayerState();
}

class LuckyStreamLayerState extends State<LuckyStreamLayer> with SingleTickerProviderStateMixin {
  static const life = 2.3; // a gift needs so long from the bottom to the seat (owner 28 Dec, after trying 3.9: quick, like the finger)
  late final Ticker tick = createTicker(_go);
  final now = ValueNotifier<double>(0);
  final bits = <_Bit>[];
  final lines = <_Line>[];
  final _img = <String, int>{};
  final _streams = <(ImageStream, ImageStreamListener)>[];
  final _moving = <int, (ImageStream, ImageStreamListener)>{}; // the moving 3D pictures, only while the stream runs
  final frames = <ImageInfo?>[];
  static double bigOf(double w, double room) => min(min(w * .35, 170.0), room * .5); // a gift where all gather; the win plate stands beside it
  double _next = 0, under = 0; // the gifts get big below this line: under the last row of mics
  ({String name, String pic, int won, int times, double born, double till})? win;

  @override
  void dispose() {
    tick.dispose();
    _rest();
    for (final (s, l) in _streams) {
      s.removeListener(l);
    }
    for (final f in frames) {
      f?.dispose();
    }
    now.dispose();
    super.dispose();
  }

  int _picture(Gift g) {
    final path = giftStill(g), move = giftAnimPath(g);
    final n = _still(path);
    // the owner's new lucky gifts turn by themselves (real 3D videos); the first moment shows the still one
    if (move != null && !move.contains('still_') && (g.tab == 'Lucky' || move == path) && !_moving.containsKey(n)) {
      final s = AssetImage(move).resolve(createLocalImageConfiguration(context));
      final l = ImageStreamListener((i, _) {
        if (!mounted) return i.dispose();
        frames[n]?.dispose();
        frames[n] = i;
      }, onError: (_, __) {});
      _moving[n] = (s, l);
      s.addListener(l);
    }
    return n;
  }

  void _rest() {
    for (final (s, l) in _moving.values) {
      s.removeListener(l);
    }
    _moving.clear();
  }

  int _still(String path) {
    return _img.putIfAbsent(path, () {
      final n = frames.length;
      frames.add(null);
      final s = AssetImage(path).resolve(createLocalImageConfiguration(context));
      final l = ImageStreamListener((i, _) {
        if (!mounted) return i.dispose();
        frames[n]?.dispose();
        frames[n] = i;
      }, onError: (_, __) {});
      if (!path.contains('still_') && !path.endsWith('.png')) return n; // a moving one: see above
      s.addListener(l);
      _streams.add((s, l));
      return n;
    });
  }

  void play({required Gift gift, required String from, required String fromPic, required List<LuckyTo> to, required int count, int combo = 1, int won = 0, int times = 0, double under = 0}) {
    if (!mounted) return;
    if (under > 0) this.under = under;
    GiftSound.play(gift, small: true);
    final t = now.value, img = _picture(gift);
    // one tap = one gift; quick taps = one behind the other, a whole line
    if (_next < t) _next = t;
    if (bits.length < 60) {
      bits.add(_Bit(_next, img, [for (final p in to) if (p.at != null) p.at!]));
      _next += _next - t > 1 ? .12 : .16; // as quick as the finger taps; a long line closes up a little
    }
    for (final p in to.isEmpty ? const <LuckyTo>[(name: 'room', pic: '', at: null)] : to.take(4)) {
      final key = '$from|${p.name}|${gift.name}';
      var l = lines.where((x) => x.key == key).firstOrNull;
      if (l == null) {
        l = _Line(key, gift, from, fromPic, p.name, p.pic)..born = t;
        lines.add(l);
        if (lines.length > 4) lines.removeAt(0);
      } else {
        l.combo++;
      }
      l
        ..count = count
        ..combo = max(l.combo, combo)
        ..tick += 1
        ..till = t + 4;
    }
    if (won > 0) win = (name: from, pic: fromPic, won: won, times: times, born: t, till: t + 4.5);
    setState(() {});
    if (!tick.isActive) {
      _t0 = t;
      tick.start();
    }
  }

  double _t0 = 0;
  void _go(Duration e) {
    final t = _t0 + e.inMicroseconds / 1e6;
    now.value = t;
    bits.removeWhere((b) => t > b.born + life);
    final old = lines.length, hadWin = win != null;
    lines.removeWhere((l) => t > l.till);
    if (win != null && t > win!.till) win = null;
    if (lines.length != old || hadWin != (win != null)) setState(() {});
    if (bits.isEmpty && lines.isEmpty && win == null) {
      tick.stop();
      _rest();
    }
  }

  Widget _line(_Line l, double w) => TweenAnimationBuilder<double>(
        key: ValueKey(l.key),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Transform.translate(offset: Offset(-(1 - v) * w * .8, 0), child: c),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              height: 38,
              padding: const EdgeInsets.fromLTRB(3, 3, 16, 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Color(0xF2B9770E), Color(0xE67A2BD6), Color(0xB32F6BFF), Color(0x002F6BFF)], stops: [0, .45, .8, 1]),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Avatar(l.from, pic: l.fromPic, size: 32, ring: false),
                const Icon(Icons.chevron_right_rounded, color: Color(0xFFFFE68A), size: 22),
                Avatar(l.to, pic: l.toPic, size: 28, ring: false),
                const SizedBox(width: 5),
                SizedBox(width: 32, height: 32, child: Image.asset(giftStill(l.gift), width: 32, height: 32, gaplessPlayback: true)),
                const SizedBox(width: 5),
                Text('x ${l.count}', style: const TextStyle(fontSize: 24, height: 1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFFFFEE58), shadows: [Shadow(color: Color(0xFF7A3E00), offset: Offset(1.5, 2)), Shadow(color: Colors.black54, blurRadius: 4)])),
              ]),
            ),
            if (l.combo > 1)
              TweenAnimationBuilder<double>(
                key: ValueKey('c${l.tick}'),
                tween: Tween(begin: 1.8, end: 1),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                builder: (_, s, c) => Transform.scale(scale: s, child: c),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('x${l.combo}', style: const TextStyle(fontSize: 21, height: 1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFFFF8A1F), shadows: [Shadow(color: Colors.white, blurRadius: 5), Shadow(color: Color(0xFF6A1B00), offset: Offset(1, 1.5))])),
                  const Text('Combo', style: TextStyle(fontSize: 9, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Color(0xFFB23C00), blurRadius: 4), Shadow(color: Color(0xFFB23C00), blurRadius: 2)])),
                ]),
              ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (_, box) {
          final w = box.maxWidth, h = box.maxHeight, g = win;
          return Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _StreamP(this)))),
            Positioned(left: 6, top: h * .15, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in lines) _line(l, w)])),
            if (g != null)
              // the win: on the row of All / Chat / Gifts, right beside the gathering gifts, so neither hides the other (owner 28 Dec)
              Positioned(
                left: w * .5 + bigOf(w, h * .93 - (under > 0 ? under : h * .4)) / 2 + 6,
                right: 5,
                top: (under > 0 ? under : h * .4) + 5,
                child: Align(
                  alignment: Alignment.topRight,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(g.born),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (_, s, c) => Transform.scale(scale: s, alignment: Alignment.centerRight, child: c),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E8B4A), Color(0xFF0C3F20)]),
                        border: Border.all(color: const Color(0xFFFFD54F), width: 1.8),
                        boxShadow: const [BoxShadow(color: Color(0xCCFFB300), blurRadius: 12)],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Avatar(g.name, pic: g.pic, size: 28, ring: false),
                        const SizedBox(width: 6),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text('GOT ${fmt(g.won)}', style: const TextStyle(color: Color(0xFFFFE34D), fontWeight: FontWeight.w900, fontSize: 17, height: 1.1, shadows: [Shadow(color: Colors.black87, blurRadius: 4)])),
                              Text('$kCoinName${g.times > 1 ? '  x${g.times}' : ''}', style: const TextStyle(color: Color(0xFFFFF3C4), fontWeight: FontWeight.w900, fontSize: 13, height: 1.1)),
                            ]),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ]);
        }),
      );
}

class _StreamP extends CustomPainter {
  _StreamP(this.s) : super(repaint: s.now);
  final LuckyStreamLayerState s;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = s.now.value, top = s.under > 0 ? s.under : h * .4;
    final low = Offset(w * .5, h * .93), room = low.dy - top;
    final big = LuckyStreamLayerState.bigOf(w, room), mid = Offset(w * .5, top + big * .56);
    // half the height a picture of this size really has: the row hangs right under the names of the last mics
    double half(_Bit b, double size) {
      final i = s.frames[b.img]?.image;
      return size / 2 * (i == null ? 1 : min(1, i.height / i.width));
    }

    void put(_Bit b, Offset o, double size, double a) {
      final img = s.frames[b.img]?.image;
      if (img == null || a <= 0) return;
      final r = img.width / img.height, sw = r >= 1 ? size : size * r, sh = r >= 1 ? size / r : size;
      final src = Offset.zero & Size(img.width.toDouble(), img.height.toDouble()), at = Rect.fromCenter(center: Offset.zero, width: sw, height: sh);
      final turn = sin(t * 2.1 + b.born * 2) * (s._moving.containsKey(b.img) ? .1 : .4); // a still one swings more
      c.save();
      c.translate(o.dx, o.dy);
      c.transform((Matrix4.identity()
            ..setEntry(3, 2, .9 / max(size, 40))
            ..rotateX(-.12)
            ..rotateY(turn))
          .storage);
      final al = a.clamp(0.0, 1.0);
      // its shadow, then the gift
      c.drawImageRect(img, src, at.shift(Offset(size * (.035 - turn * .06), size * .05)), Paint()..colorFilter = ColorFilter.mode(Colors.black.withValues(alpha: .38 * al), BlendMode.srcIn));
      c.drawImageRect(img, src, at, Paint()..filterQuality = FilterQuality.medium..color = Colors.white.withValues(alpha: al));
      c.restore();
    }

    void draw(_Bit b, double u, double fade) {
      if (u <= 0 || u >= 1) return;
      final hub = Offset(w * .5, top + half(b, big)); // all of them gather here, right under the names of the last mics
      if (u < .62) {
        // out of the bottom, bigger and bigger, and a moment together
        final k = min(1.0, u / .55);
        put(b, Offset.lerp(low, hub, k)!, big * (.14 + .86 * pow(k, 1.25)), (k * 8).clamp(0.0, 1.0) * fade);
        return;
      }
      // from there a line of its own to every chosen mic, getting small from the very start: never big over the mics
      final f = (u - .62) / .38, k = Curves.easeIn.transform(f), size = big + (min(big, w * .12) - big) * Curves.easeOutCubic.transform(f);
      if (b.to.isEmpty) return put(b, hub, size, (1 - f) * fade);
      for (final to in b.to) {
        final up = Offset(w * .5 + (to.dx - w * .5) * .45, top - big * .1);
        put(b, Offset.lerp(Offset.lerp(hub, up, k), Offset.lerp(up, to, k), k)!, size, (1 - .15 * k) * fade);
      }
    }

    // golden light behind the middle
    final on = s.bits.where((b) => t > b.born + .2).length;
    if (on > 0) {
      final o = Offset(w * .5, mid.dy + big * .3), r = big * .95;
      c.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: .5 * min(1, on / 4)), const Color(0x00FFD54F)]).createShader(Rect.fromCircle(center: o, radius: r)));
    }
    // the older ones first, so every head stays in sight
    for (final b in s.bits) {
      final u = (t - b.born) / LuckyStreamLayerState.life;
      if (u > .7) {
        draw(b, u - .035, .22); // a soft trail while it rushes to the seat
        draw(b, u - .018, .35);
      }
      draw(b, u, 1);
      // it lands: a ring of light
      for (final to in u > .94 && u < 1 ? b.to : const <Offset>[]) {
        c.drawCircle(to, w * .05 + w * .07 * (u - .94) / .06, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFFFE082).withValues(alpha: (1 - (u - .94) / .06).clamp(0.0, 1.0)));
      }
    }
    // stars round the stream
    if (on > 0) {
      for (var i = 0; i < 14; i++) {
        final p = (t * .9 + i * .37) % 1, side = i.isEven ? 1 : -1, v = sin(p * pi);
        final o = Offset(w * .5 + side * big * (.3 + .35 * ((i * 53) % 10) / 10), low.dy - room * (.1 + .75 * ((i * 29 % 14) / 14)) - p * 30), r = 4 + 7 * v;
        final q = Path();
        for (var k = 0; k < 8; k++) {
          final a = k * pi / 4, d = k.isEven ? r : r * .22;
          k == 0 ? q.moveTo(o.dx + cos(a) * d, o.dy + sin(a) * d) : q.lineTo(o.dx + cos(a) * d, o.dy + sin(a) * d);
        }
        c.drawPath(q..close(), Paint()..color = const Color(0xFFFFF8DC).withValues(alpha: v));
      }
    }
  }

  @override
  bool shouldRepaint(_StreamP o) => true;
}
