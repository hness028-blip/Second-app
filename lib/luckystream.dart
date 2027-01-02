// Lucky gifts (owner 28 Dec): the gift appears small in the middle, right under the last row of mics, grows there on its
// place, and from there the gift itself flies on to everybody who gets it, smaller and smaller (never dots of light).
// It is never big over the mics, looks 3D and is as quick as the finger. Who sent what to whom, how many, stands in one
// small line right of the All / Chat / Gifts tabs (owner 1 Jan: over no seat and no message); the gift grows right under
// that row and the win is a small plate beside it.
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
  const LuckyStreamLayer({super.key, this.keep = 0});

  /// so much at the bottom belongs to the keyboard and the line one types in: nothing is drawn there (owner 1 Jan: the win
  /// plate stood on the send button)
  final double keep;
  @override
  State<LuckyStreamLayer> createState() => LuckyStreamLayerState();
}

class LuckyStreamLayerState extends State<LuckyStreamLayer> with SingleTickerProviderStateMixin {
  static const life = 2.0; // a gift needs so long from its first moment to the seat (owner 28 Dec, after trying 3.9: quick, like the finger)
  late final Ticker tick = createTicker(_go);
  final now = ValueNotifier<double>(0);
  final bits = <_Bit>[];
  final lines = <_Line>[];
  final _img = <String, int>{};
  final _streams = <(ImageStream, ImageStreamListener)>[];
  final _moving = <int, (ImageStream, ImageStreamListener)>{}; // the moving 3D pictures, only while the stream runs
  final frames = <ImageInfo?>[];
  final _asked = <int>{};
  static const _ink = [Shadow(color: Colors.black, blurRadius: 2), Shadow(color: Colors.black87, blurRadius: 5)]; // readable over any message
  static const plateHigh = 26.0;
  /// where the win plate stands: under the tabs, and above the typing line while the keyboard is open
  static double plateTop(double under, double h, double keep) => keep <= 0 ? under + 12 : max(0.0, min(under + 12, h - keep - plateHigh - 6));
  static double bigOf(double w, double room) => min(min(w * .44, 220.0), room * .55); // a gift where all gather; the win plate stands beside it
  Offset? place; // where the line starts: right of the tabs, in the middle of their row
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
    // a moving one that is not on this phone yet: the gift's still picture flies until it is there
    if (frames[n] == null && !path.contains('still_') && !path.endsWith('.png') && _asked.add(n)) {
      final s = AssetImage('assets/still_g_${g.pic}.webp').resolve(createLocalImageConfiguration(context));
      final l = ImageStreamListener((i, _) {
        if (!mounted || frames[n] != null) return i.dispose();
        frames[n] = i;
      }, onError: (_, __) {});
      s.addListener(l);
      _streams.add((s, l));
    }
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

  void play({required Gift gift, required String from, required String fromPic, required List<LuckyTo> to, required int count, int combo = 1, int won = 0, int times = 0, double under = 0, Offset? line}) {
    if (!mounted) return;
    if (under > 0) this.under = under;
    place = line;
    GiftSound.play(gift, small: true);
    final t = now.value, img = _picture(gift);
    // one tap = one gift; quick taps = one behind the other, a whole line
    if (_next < t) _next = t;
    if (bits.length < 60) {
      bits.add(_Bit(_next, img, [for (final p in to) if (p.at != null) p.at!]));
      _next += .13; // as quick as the finger taps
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
    _start(t);
  }

  /// only the win plate: the gift itself is switched off (roomfx.dart)
  void plate(String name, String pic, int won, int times, double under) {
    if (!mounted) return;
    if (under > 0) this.under = under;
    final t = now.value;
    win = (name: name, pic: pic, won: won, times: times, born: t, till: t + 4.5);
    _start(t);
  }

  void _start(double t) {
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

  /// the last play in one small line; played for several at once: the first one and "+3"
  Widget _small(double w) {
    final till = lines.map((l) => l.till).reduce(max), last = [for (final l in lines) if (l.till == till) l];
    return FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _line(last.first, w, small: true, more: last.length - 1));
  }

  Widget _line(_Line l, double w, {bool small = false, int more = 0}) => TweenAnimationBuilder<double>(
        key: ValueKey(l.key),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Transform.translate(offset: Offset((small ? 1 : -1) * (1 - v) * w * .8, 0), child: c),
        child: Padding(
          padding: EdgeInsets.only(bottom: small ? 0 : 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              height: small ? 28 : 38,
              padding: EdgeInsets.fromLTRB(3, small ? 2 : 3, small ? 12 : 16, small ? 2 : 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(colors: [Color(0xF2B9770E), Color(0xE67A2BD6), Color(0xB32F6BFF), Color(0x002F6BFF)], stops: [0, .45, .8, 1]),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Avatar(l.from, pic: l.fromPic, size: small ? 24 : 32, ring: false),
                Icon(Icons.chevron_right_rounded, color: const Color(0xFFFFE68A), size: small ? 17 : 22),
                Avatar(l.to, pic: l.toPic, size: small ? 22 : 28, ring: false),
                if (more > 0) Text(' +$more', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
                const SizedBox(width: 5),
                SizedBox.square(dimension: small ? 24 : 32, child: Image.asset(giftStill(l.gift), gaplessPlayback: true)),
                const SizedBox(width: 5),
                Text('x ${l.count}', style: TextStyle(fontSize: small ? 18 : 24, height: 1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: const Color(0xFFFFEE58), shadows: const [Shadow(color: Color(0xFF7A3E00), offset: Offset(1.5, 2)), Shadow(color: Colors.black54, blurRadius: 4)])),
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
                  Text('x${l.combo}', style: TextStyle(fontSize: small ? 17 : 21, height: 1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: const Color(0xFFFF8A1F), shadows: const [Shadow(color: Colors.white, blurRadius: 5), Shadow(color: Color(0xFF6A1B00), offset: Offset(1, 1.5))])),
                  Text('Combo', style: TextStyle(fontSize: small ? 8 : 9, height: 1.1, fontWeight: FontWeight.w900, color: Colors.white, shadows: const [Shadow(color: Color(0xFFB23C00), blurRadius: 4), Shadow(color: Color(0xFFB23C00), blurRadius: 2)])),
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
            Positioned(left: 0, right: 0, top: 0, bottom: widget.keep.clamp(0.0, h), child: ClipRect(clipper: _Above(w, h, widget.keep), child: OverflowBox(alignment: Alignment.topCenter, minHeight: h, maxHeight: h, child: RepaintBoundary(child: CustomPaint(size: Size(w, h), painter: _StreamP(this)))))),
            if (place != null && lines.isNotEmpty)
              Positioned(left: place!.dx, right: 6, top: widget.keep > 0 ? max(0, min(place!.dy - 14, h - widget.keep - 34)) : place!.dy - 14, height: 28, child: Align(alignment: Alignment.centerLeft, child: _small(w)))
            else
              Positioned(left: 6, top: h * .15, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final l in lines) _line(l, w)])),
            if (g != null)
              // the win: under the row of All / Chat / Gifts, on the left (owner 1 Jan), beside the gathering gifts, so neither hides the other
              Positioned(
                left: 5,
                right: w * .5 + bigOf(w, h * .93 - (under > 0 ? under : h * .4)) / 2 - 14,
                top: plateTop(under > 0 ? under : h * .4, h, widget.keep),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(g.born),
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 600),
                    curve: Curves.elasticOut,
                    builder: (_, s, c) => Transform.scale(scale: s, alignment: Alignment.centerLeft, child: c),
                    child: CustomPaint(
                      painter: _PlateP(now),
                      child: Container(
                        height: plateHigh,
                        padding: const EdgeInsets.fromLTRB(3, 3, 9, 3),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            padding: const EdgeInsets.all(1),
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFD54F)),
                            child: Avatar(g.name, pic: g.pic, size: 18, ring: false),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text('GOT ${fmt(g.won)}', style: const TextStyle(color: Color(0xFFFFE34D), fontWeight: FontWeight.w900, fontSize: 15, height: 1.1, shadows: _ink)),
                                if (g.times > 1) Text(' x${g.times}', style: const TextStyle(color: Color(0xFFFFF3C4), fontWeight: FontWeight.w900, fontSize: 12, height: 1.1, shadows: _ink)),
                              ]),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ]);
        }),
      );
}

/// the win plate, our own drawing (owner 28 Dec: like the lucky plate in his video): see-through green glass (owner 1 Jan: slim, the messages behind it can be read) with a light running
/// over it, a golden frame with leaves, a "LUCKY GIFT" ribbon on top and twinkling stars
class _PlateP extends CustomPainter {
  _PlateP(this.t) : super(repaint: t);
  final ValueNotifier<double> t;
  static final _tag = TextPainter(
      text: const TextSpan(text: 'LUCKY GIFT', style: TextStyle(fontFamily: 'Roboto', fontSize: 7, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white, shadows: [Shadow(color: Color(0xFF0B3D1A), blurRadius: 3)])),
      textDirection: TextDirection.ltr)
    ..layout();

  @override
  void paint(Canvas c, Size z) {
    final box = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(z.height / 2)), v = t.value;
    const gold = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF3B0), Color(0xFFFFC22E), Color(0xFFA86100)]);
    c.drawRRect(box.inflate(2), Paint()..color = const Color(0x66FFB300)..maskFilter = const MaskFilter.blur(BlurStyle.outer, 5));
    // leaves on the upper edge, to both sides of the ribbon
    final leaf = Paint()..shader = gold.createShader(Rect.fromLTWH(0, -10, z.width, 16));
    for (final side in [-1, 1]) {
      for (var i = 0; i < 4; i++) {
        final x = z.width / 2 + side * (z.width * .2 + i * z.width * .075), h = 7.0 - i * 1.2;
        c.drawPath(Path()..moveTo(x - 4, 3)..quadraticBezierTo(x + side * 2, -h * .7, x + side * 10, -h)..quadraticBezierTo(x + side * 8, -h * .1, x + 5, 3)..close(), leaf);
      }
    }
    c.drawRRect(box, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x807ACB2B), Color(0x802B7D1E), Color(0x800C3F20)]).createShader(Offset.zero & z));
    c.save();
    c.clipRRect(box);
    final x = (v * .7 % 1.4 - .2) * z.width;
    c.drawPath(Path()..moveTo(x, 0)..lineTo(x + 20, 0)..lineTo(x + 6, z.height)..lineTo(x - 14, z.height)..close(), Paint()..color = const Color(0x66FFFFFF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.restore();
    c.drawRRect(box, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.8..shader = gold.createShader(Offset.zero & z));
    // the ribbon
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(z.width / 2, -1), width: _tag.width + 10, height: 9), const Radius.circular(5));
    c.drawRRect(r, Paint()..shader = const LinearGradient(colors: [Color(0xFF1E7A2C), Color(0xFF46B530), Color(0xFF1E7A2C)]).createShader(r.outerRect));
    c.drawRRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = .9..color = const Color(0xFFFFD54F));
    _tag.paint(c, Offset(z.width / 2 - _tag.width / 2, -1 - _tag.height / 2));
    for (var i = 0; i < 5; i++) {
      final s = sin((v * .9 + i * .37) % 1 * pi) * 3, o = Offset(z.width * (.06 + .22 * i), i.isEven ? 0 : z.height);
      c.drawPath(Path()..moveTo(o.dx, o.dy - s)..lineTo(o.dx + s * .2, o.dy - s * .2)..lineTo(o.dx + s, o.dy)..lineTo(o.dx + s * .2, o.dy + s * .2)..lineTo(o.dx, o.dy + s)..lineTo(o.dx - s * .2, o.dy + s * .2)..lineTo(o.dx - s, o.dy)..lineTo(o.dx - s * .2, o.dy - s * .2)..close(), Paint()..color = const Color(0xFFFFFDE7));
    }
  }

  @override
  bool shouldRepaint(_PlateP o) => false;
}

/// the flying gifts may leave the picture on the sides and on top as before, only the typing line stays free
class _Above extends CustomClipper<Rect> {
  const _Above(this.w, this.h, this.keep);
  final double w, h, keep;
  @override
  Rect getClip(Size size) => Rect.fromLTRB(-w, -h, 2 * w, keep > 0 ? size.height : 2 * h);
  @override
  bool shouldReclip(_Above o) => o.keep != keep || o.h != h || o.w != w;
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
      final turn = sin(t * 2.1 + b.born * 2) * (s._moving.containsKey(b.img) ? .05 : .3); // a still one swings more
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

    // as the owner wants it (28 Dec): it does not travel up from the bottom. It appears small in the middle, right under the
    // names of the last mics, grows there on its place, and then goes to everybody it was played for, smaller and smaller.
    void draw(_Bit b, double u, double fade) {
      if (u <= 0 || u >= 1) return;
      final hub = Offset(w * .5, top + half(b, big));
      if (u < .5) {
        final k = Curves.easeOut.transform(min(1.0, u / .43));
        put(b, hub, big * (.08 + .92 * k), min(1.0, u / .06) * fade);
        return;
      }
      final f = (u - .5) / .5, k = Curves.easeIn.transform(f), size = big * (1 - .7 * f);
      if (b.to.isEmpty) return put(b, hub, size, (1 - f) * fade);
      for (final to in b.to) {
        final up = Offset(w * .5 + (to.dx - w * .5) * .45, top - big * .1);
        put(b, Offset.lerp(Offset.lerp(hub, up, k), Offset.lerp(up, to, k), k)!, size, (1 - .2 * k) * fade);
      }
    }

    // golden light behind the middle
    final on = s.bits.where((b) => t > b.born + .2).length;
    if (on > 0) {
      final o = Offset(w * .5, mid.dy), r = big * .95;
      c.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: .5 * min(1, on / 4)), const Color(0x00FFD54F)]).createShader(Rect.fromCircle(center: o, radius: r)));
    }
    // the older ones first, so every head stays in sight
    for (final b in s.bits) {
      final u = (t - b.born) / LuckyStreamLayerState.life;
      if (u > .54) {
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
        final o = Offset(w * .5 + side * big * (.35 + .45 * ((i * 53) % 10) / 10), top + big * (.1 + 1.1 * ((i * 29 % 14) / 14)) - p * 20), r = 4 + 7 * v;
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
