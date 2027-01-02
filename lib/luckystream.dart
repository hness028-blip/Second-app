// Lucky gifts (owner 1 Jan, his video 6099, same size, motion and speed): the gifts come out of the mic of the person who
// plays them, one behind the other, grow on their way to the middle under the mics and gather there, big, in golden
// glitter; from there one row after the other goes on, one gift to every chosen mic in a straight line, quickly smaller.
// Somebody without a mic: they grow in the middle on their place.
// Who sent what to whom, how many, stands in one small line right of the All / Chat / Gifts tabs (over no seat and no
// message); the gift is never over the mics and the win is a small plate under the tabs.
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'giftsound.dart';

import 'giftfly.dart' show giftAnimPath, giftStill;
import 'me.dart' show fmt;
import 'ui.dart' show Avatar, Gift;

typedef LuckyTo = ({String name, String pic, Offset? at});

/// one gift on its way: out of the sender's mic into the middle, and from there one to every chosen mic
class _Bit {
  _Bit(this.born, this.img, this.from, this.to);
  final double born; // seconds
  final int img;
  final Offset? from; // the sender's mic
  final List<Offset> to;
  double get leave => born + LuckyStreamLayerState.stay;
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
// measured in the owner's video 6099, picture by picture (60 a second)
  static const gap = .133; // from one gift to the next
  static const come = .43; // from the sender's mic to the middle
  static const stay = 1.25; // from the sender's mic until it leaves the middle
  static const fly = .42; // from the middle to the mics
  static const maxRows = 20; // so many are on their way at most, so quick taps never pile up
  late final Ticker tick = createTicker(_go);
  final now = ValueNotifier<double>(0);
  final bits = <_Bit>[];
  final lines = <_Line>[];
  final _img = <String, int>{};
  final _lean = <int, double>{}; // long thin ones lie a little over, like the feather in his video
  final _streams = <(ImageStream, ImageStreamListener)>[];
  final _moving = <int, (ImageStream, ImageStreamListener)>{}; // the moving 3D pictures, only while the stream runs
  final frames = <ImageInfo?>[];
  final _asked = <int>{}, _noStill = <int>{};
  static const _ink = [Shadow(color: Colors.black, blurRadius: 2), Shadow(color: Colors.black87, blurRadius: 5)]; // readable over any message
  static const plateHigh = 26.0;
  /// where the win plate stands: under the tabs, and right above the typing line while the keyboard is open
  static double plateTop(double under, double h, double keep) => keep <= 0 ? under + 12 : max(0.0, h - keep - plateHigh - 6);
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
    if (const {'lk_feather', 'lk_leaf', 'lk_key'}.contains(g.pic)) _lean[n] = .6;
    // one clear still picture flies: the moving ones begin and end with empty or small pictures, the gift would be gone on its way
    if (path.contains('still_') || path.endsWith('.png')) return n;
    if (_asked.add(n)) {
      final s = AssetImage('assets/still_g_${g.pic}.webp').resolve(createLocalImageConfiguration(context));
      final l = ImageStreamListener((i, _) {
        if (!mounted || frames[n] != null) return i.dispose();
        frames[n] = i;
      }, onError: (_, __) {
        _noStill.add(n);
        if (mounted) _move(n, move);
      });
      s.addListener(l);
      _streams.add((s, l));
    }
    if (_noStill.contains(n)) _move(n, move);
    return n;
  }

  /// no still picture of it: the moving one
  void _move(int n, String? move) {
    if (move == null || _moving.containsKey(n)) return;
    final s = AssetImage(move).resolve(createLocalImageConfiguration(context));
    final l = ImageStreamListener((i, _) {
      if (!mounted) return i.dispose();
      frames[n]?.dispose();
      frames[n] = i;
    }, onError: (_, __) {});
    _moving[n] = (s, l);
    s.addListener(l);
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

  void play({required Gift gift, required String from, required String fromPic, required List<LuckyTo> to, required int count, int combo = 1, int won = 0, int times = 0, double under = 0, Offset? line, Offset? fromAt}) {
    if (!mounted) return;
    if (under > 0) this.under = under;
    place = line;
    GiftSound.play(gift, small: true);
    final t = now.value, img = _picture(gift);
    // x7 = seven gifts, one behind the other; quick taps add theirs behind them
    if (_next < t) _next = t;
    final busy = bits.where((b) => b.leave > t).length, at = [for (final p in to) if (p.at != null) p.at!];
    final rows = min(at.isEmpty ? 1 : count.clamp(1, 10), maxRows - busy);
    for (var i = 0; i < rows; i++) {
      bits.add(_Bit(_next, img, fromAt, at));
      _next += gap;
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
    bits.removeWhere((b) => t > b.leave + fly);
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
              // while one types it stands on the left, above the plate: nothing of the gifts near the Send button (owner 2 Jan)
              Positioned(left: widget.keep > 0 ? 5 : place!.dx, right: 6, top: widget.keep > 0 ? max(0, h - widget.keep - 66) : place!.dy - 14, height: 28, child: Align(alignment: Alignment.centerLeft, child: _small(w)))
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

/// the glitter: a thin star with four points in a golden glow, and a dot; drawn once, then only copied
class _Glit {
  static const n = 96.0;
  static ui.Image? _pic;
  static ui.Image get pic => _pic ??= _make();
  static ui.Image _make() {
    final rec = ui.PictureRecorder(), c = Canvas(rec);
    const o = Offset(n / 2, n / 2);
    c.drawCircle(o, n / 2, Paint()..shader = const RadialGradient(colors: [Color(0xFFFFDA50), Color(0xCCFFC928), Color(0x66FFB914), Color(0x00FFB300)], stops: [0, .34, .66, 1]).createShader(Rect.fromCircle(center: o, radius: n / 2)));
    final q = Path();
    for (var k = 0; k < 4; k++) {
      final a = k * pi / 2, m = a + pi / 4;
      final tip = o + Offset(cos(a), sin(a)) * n * .41, next = o + Offset(cos(a + pi / 2), sin(a + pi / 2)) * n * .41, c1 = o + Offset(cos(m), sin(m)) * n * .02;
      if (k == 0) q.moveTo(tip.dx, tip.dy);
      q.cubicTo(c1.dx, c1.dy, c1.dx, c1.dy, next.dx, next.dy);
    }
    c.drawPath(q..close(), Paint()..color = const Color(0xFFFFF0A0));
    c.drawCircle(o, n * .075, Paint()..color = Colors.white..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    const d = Offset(n * 1.5, n / 2);
    c.drawCircle(d, n * .34, Paint()..color = Colors.white..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    final p = rec.endRecording();
    final i = p.toImageSync((n * 2).toInt(), n.toInt());
    p.dispose();
    return i;
  }

  final _at = <RSTransform>[], _src = <Rect>[], _col = <Color>[];
  void add(Offset o, double size, double a, {bool dot = false, Color col = Colors.white}) {
    if (a <= .02 || size < .5) return;
    final k = size / n;
    _at.add(RSTransform(k, 0, o.dx - size / 2, o.dy - size / 2));
    _src.add(Rect.fromLTWH(dot ? n : 0, 0, n, n));
    _col.add(col.withValues(alpha: a.clamp(0.0, 1.0)));
  }

  void draw(Canvas c) {
    if (_at.isNotEmpty) c.drawAtlas(pic, _at, _src, _col, BlendMode.modulate, null, Paint()..filterQuality = FilterQuality.medium);
  }
}

class _StreamP extends CustomPainter {
  _StreamP(this.s) : super(repaint: s.now);
  final LuckyStreamLayerState s;
  static double _h(int i, int k) {
    final v = sin(i * 127.1 + k * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = s.now.value, top = s.under > 0 ? s.under : h * .4;
    final low = h * .93, big = LuckyStreamLayerState.bigOf(w, low - top);
    final glit = _Glit();
    // half the height a picture of this size really has
    double half(int n, double size) {
      final i = s.frames[n]?.image;
      return size / 2 * (i == null ? 1 : min(1, i.height / i.width));
    }

    void put(int n, Offset o, double size, double a, {bool flat = false, double phase = 0}) {
      final lean = s._lean[n] ?? 0;
      final img = s.frames[n]?.image;
      if (img == null || a <= 0) return;
      final r = img.width / img.height, sw = r >= 1 ? size : size * r, sh = r >= 1 ? size / r : size;
      final src = Offset.zero & Size(img.width.toDouble(), img.height.toDouble()), at = Rect.fromCenter(center: Offset.zero, width: sw, height: sh);
      final al = a.clamp(0.0, 1.0), p = Paint()..filterQuality = FilterQuality.medium..color = Colors.white.withValues(alpha: al);
      if (flat && lean == 0) return c.drawImageRect(img, src, at.shift(o), p);
      if (flat) {
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(lean);
        c.drawImageRect(img, src, at, p);
        return c.restore();
      }
      final turn = sin(t * 4.4 + phase) * (s._moving.containsKey(n) ? .08 : .42); // it swings like the feather in his video
      c.save();
      c.translate(o.dx, o.dy);
      c.transform((Matrix4.identity()
            ..setEntry(3, 2, .9 / max(size, 40))
            ..rotateX(-.12)
            ..rotateY(turn)
            ..rotateZ(lean))
          .storage);
      // its shadow, then the gift
      c.drawImageRect(img, src, at.shift(Offset(size * (.035 - turn * .06), size * .05)), Paint()..colorFilter = ColorFilter.mode(Colors.black.withValues(alpha: .38 * al), BlendMode.srcIn));
      c.drawImageRect(img, src, at, p);
      c.restore();
    }

    // the place of the big one: as far down as in his video, but always under the line of the tabs and above the buttons
    Offset hub(int n) => Offset(w * .5, max(top + half(n, big), min(h * .63, low - big * .5)));

    // fine glitter that goes with a gift on its way
    void dust(Offset o, double size, double a, int seed, int stars) {
      for (var i = 0; i < stars; i++) {
        final an = _h(i, 11) * 2 * pi, d = size * (.4 + .22 * _h(i, 12)), tw = .6 + .4 * sin(t * 14 + i * 2.3 + seed);
        glit.add(o + Offset(cos(an) * d, sin(an) * d), max(size * (i.isEven ? .17 : .06), i.isEven ? 6 : 2.5), tw * a, dot: i.isOdd, col: i.isOdd ? const Color(0xFFFFE9A0) : Colors.white);
      }
    }

    // the rows on their way: a straight line to every mic, quickly smaller
    final many = s.bits.fold(0, (int a, b) => t >= b.leave ? a + b.to.length : a), stars = many > 40 ? 3 : 6;
    for (final b in s.bits.reversed) {
      final f = (t - b.leave) / LuckyStreamLayerState.fly;
      if (f < 0 || f >= 1) continue;
      final p = f * (.82 + .18 * f), mid = hub(b.img);
      final size = big * (1 - .8 * pow(p, .4)), a = ((1 - f) / .12).clamp(0.0, 1.0).toDouble();
      // nobody of them sits on a mic here: it goes up a little and is gone
      for (final to in b.to.isEmpty ? [mid - Offset(0, big * .5)] : b.to) {
        final o = Offset.lerp(mid, to, p)!;
        put(b.img, o, size, b.to.isEmpty ? a * (1 - f) : a, flat: true);
        dust(o, size, a, to.dx.toInt(), stars);
      }
    }

    // those that have gathered in the middle lie one over the other, each swings in its own time
    final here = [for (final b in s.bits) if (t >= b.born + LuckyStreamLayerState.come && t < b.leave) b];
    for (final (i, b) in here.indexed) {
      if (i < here.length - 3) continue;
      put(b.img, hub(b.img), big * (1 + .03 * sin(t * 5 + b.born * 9)), 1, phase: b.born * 7);
    }
    if (here.isNotEmpty) {
      // the more have gathered, the more glitter
      final o = hub(here.last.img), much = ((here.length - .5) / 4).clamp(0.0, 1.0).toDouble();
      for (var i = 0; i < 9; i++) {
        // little heaps of two or three stars, as in his video
        final life = (t * .8 + _h(i, 1)) % 1, a = i / 9 * 2 * pi + _h(i, 2) * .5, d = big * (.38 + .1 * _h(i, 3) + .09 * life);
        final m = o + Offset(cos(a) * d, sin(a) * d * 1.02);
        for (var j = 0; j < 3; j++) {
          if (i * 3 + j > 26 * (.35 + .65 * much)) break;
          final tw = .55 + .45 * sin(t * 9 + i * 2.1 + j * 1.9), g = Offset(_h(i * 3 + j, 4) - .5, _h(i * 3 + j, 5) - .5) * big * .15;
          glit.add(m + g, big * (.11 + .15 * much * (.35 + .65 * _h(i * 3 + j, 6))) * (.8 + .2 * tw), min(1, sin(life * pi) * 2.2) * (.45 + .55 * much) * (.35 + .65 * tw));
        }
      }
      for (var i = 0; i < 26; i++) {
        final life = (t * .9 + _h(i, 7)) % 1, a = _h(i, 8) * 2 * pi, d = big * (.28 + .3 * life);
        glit.add(o + Offset(cos(a) * d, sin(a) * d - 6 * life), big * (.018 + .022 * _h(i, 9)), sin(life * pi) * .9, dot: true, col: i % 3 == 0 ? const Color(0xFFA9F5D0) : const Color(0xFFFFE9A0));
      }
    }

    // out of the sender's mic into the middle, bigger and bigger
    for (final b in s.bits.reversed) {
      final f = (t - b.born) / LuckyStreamLayerState.come;
      if (f < 0 || f >= 1) continue;
      final p = 1 - pow(1 - f, 1.5).toDouble(), mid = hub(b.img), size = big * (1 - .8 * pow(1 - p, .4));
      final o = Offset.lerp(b.from ?? mid, mid, p)!;
      put(b.img, o, size, min(1, f / .08), flat: true);
      dust(o, size, 1, b.born.hashCode % 7, 6);
    }
    glit.draw(c);
  }

  @override
  bool shouldRepaint(_StreamP o) => true;
}
