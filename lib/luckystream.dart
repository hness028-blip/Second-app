// Lucky gifts (owner 28 Dec, from his video): the gifts come out small at the bottom, one behind the other, grow big in the
// middle of the room and flow on to the seat. Above them, line under line: who sent what to whom, how many, and the win.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'giftsound.dart';

import 'flavor.dart';
import 'giftfly.dart' show giftStill;
import 'me.dart' show fmt;
import 'ui.dart' show Avatar, Gift;

typedef LuckyTo = ({String name, String pic, Offset? at});

class _Bit {
  _Bit(this.born, this.img, this.to);
  final double born; // seconds
  final int img;
  final List<Offset> to; // in the middle it parts: one for every chosen mic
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
  static const life = 2.3, every = .13; // a gift needs so long from the bottom to the seat; at least .13 s between two
  late final Ticker tick = createTicker(_go);
  final now = ValueNotifier<double>(0);
  final bits = <_Bit>[];
  final lines = <_Line>[];
  final _img = <String, int>{};
  final _streams = <(ImageStream, ImageStreamListener)>[];
  final frames = <ImageInfo?>[];
  double _next = 0, under = 0; // the gifts get big below this line: under the last row of mics
  ({String name, String pic, int won, int times, double born, double till})? win;

  @override
  void dispose() {
    tick.dispose();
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
    final path = giftStill(g);
    return _img.putIfAbsent(path, () {
      final n = frames.length;
      frames.add(null);
      final s = AssetImage(path).resolve(createLocalImageConfiguration(context));
      final l = ImageStreamListener((i, _) {
        if (!mounted) return i.dispose();
        frames[n]?.dispose();
        frames[n] = i;
      }, onError: (_, __) {});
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
      _next += every;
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
    if (bits.isEmpty && lines.isEmpty && win == null) tick.stop();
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
              Positioned(
                left: 0,
                right: 0,
                top: h * .055,
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(g.born),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (_, s, c) => Transform.scale(scale: s, child: c),
                    child: Container(
                      constraints: BoxConstraints(maxWidth: w * .84),
                      padding: const EdgeInsets.fromLTRB(5, 5, 20, 5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(34),
                        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2E8B4A), Color(0xFF0C3F20)]),
                        border: Border.all(color: const Color(0xFFFFD54F), width: 2.5),
                        boxShadow: const [BoxShadow(color: Color(0xCCFFB300), blurRadius: 18)],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Avatar(g.name, pic: g.pic, size: 42, ring: false),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFFFF3C4), fontWeight: FontWeight.w800, fontSize: 13)),
                            FittedBox(child: Text('GOT ${fmt(g.won)} $kCoinName${g.times > 1 ? '   x${g.times}' : ''}', style: const TextStyle(color: Color(0xFFFFE34D), fontWeight: FontWeight.w900, fontSize: 19, shadows: [Shadow(color: Colors.black87, blurRadius: 4)]))),
                          ]),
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
    final big = min(min(w * .44, 220.0), room * .55), mid = Offset(w * .5, top + big * .5);
    void put(_Bit b, Offset o, double size, double a) {
      final img = s.frames[b.img]?.image;
      if (img == null || a <= 0) return;
      final r = img.width / img.height, sw = r >= 1 ? size : size * r, sh = r >= 1 ? size / r : size;
      c.drawImageRect(img, Offset.zero & Size(img.width.toDouble(), img.height.toDouble()), Rect.fromCenter(center: o, width: sw, height: sh), Paint()..filterQuality = FilterQuality.medium..color = Colors.white.withValues(alpha: a.clamp(0.0, 1.0)));
    }

    void draw(_Bit b, double u, double fade) {
      if (u <= 0 || u >= 1) return;
      if (u < .6) {
        // out of the bottom, bigger and bigger
        final k = u / .6;
        put(b, Offset.lerp(low, mid, k)!, big * (.14 + .86 * pow(k, 1.25)), (k * 5).clamp(0.0, 1.0) * fade);
        return;
      }
      // from the middle a line of its own to every chosen mic
      final k = Curves.easeIn.transform((u - .6) / .4);
      for (final to in b.to.isEmpty ? [Offset(w * .5, h * .14)] : b.to) {
        final up = Offset(w * .5 + (to.dx - w * .5) * .45, top - big * .1);
        put(b, Offset.lerp(Offset.lerp(mid, up, k), Offset.lerp(up, to, k), k)!, big * (1 - .7 * k), (1 - .5 * k) * fade);
      }
    }

    // golden light behind the middle
    final on = s.bits.where((b) => t > b.born + .4).length;
    if (on > 0) {
      final o = Offset(w * .5, mid.dy + big * .3), r = big * .95;
      c.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: .5 * min(1, on / 4)), const Color(0x00FFD54F)]).createShader(Rect.fromCircle(center: o, radius: r)));
    }
    // the older ones first, so every head stays in sight
    for (final b in s.bits) {
      final u = (t - b.born) / LuckyStreamLayerState.life;
      if (u > .62) {
        draw(b, u - .035, .28); // a soft trail while it rushes to the seat
        draw(b, u - .018, .4);
      }
      draw(b, u, 1);
      // it lands: a ring of light
      for (final to in u > .9 && u < 1 ? b.to : const <Offset>[]) {
        c.drawCircle(to, w * .05 + w * .07 * (u - .9) * 10, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFFFE082).withValues(alpha: (1 - (u - .9) * 10).clamp(0.0, 1.0)));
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
