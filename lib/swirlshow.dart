// Gift shows like his two reference videos (21 Dec):
//  * his own videos (rose that grows, heart that bursts) play over the whole room as they are
//  * every other gift gets the SAME kind of show in code: it appears small, a golden light line
//    spirals round it, it grows big over the whole room and shines to the end.
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import 'giftfly.dart' show giftPic, giftSvga, giftIsLuxury, giftAnimPath;
import 'giftsound.dart';
import 'pack.dart' show Pack;
import 'svga.dart' show SvgaView;
import 'ui.dart';

/// his green-screen gift videos (keyed to see-through animated WebP, 10 s each) and the place of the gift itself in the
/// wide picture (left, right, top, bottom, as parts of it, then the picture's width / height): the show is sized by the gift, not by the empty air round it
const kVideoGift = <String, List<double>>{
  'ga_heartburst': [0.137, 0.867, 0.085, 0.948, 1.780],
  'ga_rosebloom': [0.200, 0.817, 0.152, 1.000, 1.777],
  'ga_goldrose': [0.283, 0.717, 0.148, 0.752, 1.778],
  'ga_firetiger': [0.118, 0.920, 0.079, 0.933, 1.000],
  'ga_lion': [0.190, 0.796, 0.030, 0.978, 1.778],
  'ga_helicopter': [0.106, 0.870, 0.179, 0.918, 1.221],
  'ga_crownluxury': [0.067, 0.825, 0.167, 0.822, 1.778],
  'ga_bluesports': [0.092, 0.902, 0.304, 0.741, 1.778],
  'ga_sedan': [0.210, 0.992, 0.059, 0.976, 2.527],
  'ga_blacksuv': [0.075, 0.815, 0.204, 0.837, 1.778],
  'ga_redsports': [0.010, 0.923, 0.330, 0.696, 1.015],
  'ga_vintagecar': [0.085, 0.915, 0.278, 0.826, 1.778],
  'ga_parrot': [0.092, 0.899, 0.104, 0.950, 1.032],
  'ga_airplane': [0.100, 0.936, 0.074, 0.728, 1.188],
};

/// his lion video (28 Dec): 9:16, over the whole screen, 8 s
const kWholeScreenGift = 'ga_roarlion';

/// these play for everybody in the app, in every room (owner 28 Dec), and carry the small "Worldwide" sign in the gift list
const kWorldGifts = {kWholeScreenGift, 'ga_crownluxury', 'ga_helicopter', 'ga_lion', 'ga_goldrocket', 'ga_goldjet', 'ga_royaljet'};

/// upright films that fill the screen by themselves, and how long one round is
const kTallGift = {kWholeScreenGift: 7900, 'ga_lionrun': 4000, 'ga_goldrocket': 7950, 'ga_goldjet': 9550, 'ga_royaljet': 11950, 'ga_rosecar': 8950,
  // the 11 films of 29 Dec
  'ga_redkiss': 7450, 'ga_loveheart': 7950, 'ga_loveballoon': 8450, 'ga_lovelock': 7950, 'ga_loveswans': 8450, 'ga_diamondring': 7950, 'ga_treasurechest': 7950, 'ga_royalcrown': 7950, 'ga_royalship': 8450, 'ga_dreamcastle': 8450, 'ga_firephoenix': 7950,
};

/// the flights of the four Treasure Rocket boxes (rocketbox.dart), no gifts: small, bigger, bigger still, the king
const kBoxFilm = {'boxrkt1': 5950, 'boxrkt2': 6550, 'boxrkt3': 7250, 'boxrkt4': 7950};

/// owner 28 Dec: the big gifts stand a little higher, their feet above the button bar of the room. So much place stays free below them.
double giftFloor(BuildContext c) => max(86, 62 + MediaQuery.viewPaddingOf(c).bottom);

class VideoGiftShow extends StatefulWidget {
  final Gift gift;
  final VoidCallback onDone;
  const VideoGiftShow({super.key, required this.gift, required this.onDone});
  @override
  State<VideoGiftShow> createState() => _VideoGiftShowState();
}

class _VideoGiftShowState extends State<VideoGiftShow> with SingleTickerProviderStateMixin {
  late final bool whole = kTallGift.containsKey(widget.gift.pic) || kBoxFilm.containsKey(widget.gift.pic);
  late final AnimationController a = AnimationController(vsync: this, duration: Duration(milliseconds: kTallGift[widget.gift.pic] ?? kBoxFilm[widget.gift.pic] ?? 9800));
  late final AssetImage img = AssetImage('assets/${widget.gift.pic}.webp');
  bool _asked = false, _ready = false, _still = false, _over = false;
  Timer? _end, _snd;

  // owner 1 Jan: a gift is on the screen the moment it is played. When its film is not on this phone yet, the gift's own picture
  // plays its show at once and the film takes over as soon as it is there; when it does not come in time it is there the next time.
  static const _wait = Duration(seconds: 8);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    _start();
  }

  Future<void> _start() async {
    unawaited(img.evict()); // from its first picture, not from where the last show stopped
    final key = 'assets/${widget.gift.pic}.webp';
    if (!await Pack.here(key)) {
      if (!mounted) return;
      _picture();
      if (!await Pack.rush(key)) return; // the picture plays to its end
    }
    if (!mounted || _over) return;
    var ok = true;
    try {
      await precacheImage(img, context, onError: (_, __) => ok = false).timeout(const Duration(seconds: 8));
    } catch (_) {
      ok = false;
    }
    if (!mounted || _over) return;
    if (!ok) return _picture();
    _end?.cancel();
    _snd?.cancel();
    if (_still) GiftSound.cut(); // the sound starts again together with the film
    setState(() => _ready = true);
    GiftSound.play(widget.gift);
    a.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  void _picture() {
    if (_still) return;
    setState(() => _still = true);
    _snd = Timer(const Duration(milliseconds: 600), () => GiftSound.play(widget.gift)); // a film that is nearly there brings its sound itself
    _end = Timer(_wait, () {
      _over = true;
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _end?.cancel();
    _snd?.cancel();
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        if (!_ready) {
          return _still && !kBoxFilm.containsKey(widget.gift.pic)
              ? SwirlBurstShow(gift: widget.gift, still: true, ms: _wait.inMilliseconds, onDone: () {})
              : const SizedBox();
        }
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.of(context).size.width;
        final h = box.maxHeight.isFinite ? box.maxHeight : MediaQuery.of(context).size.height;
        var at = Rect.fromLTWH(0, 0, w, h);
        final c = kVideoGift[widget.gift.pic];
        if (!whole && c != null) {
          // owner 28 Dec: every big gift like the roaring lion - over the whole room, heavy, the gift itself from edge to edge
          // [c] is the place of the gift in its picture, the last number the picture's width / height
          final cw = c[1] - c[0], ch = c[3] - c[2], asp = c[4];
          final long = (cw * asp / ch / 1.5).clamp(1.0, 1.2); // cars are long and low: a little over the edges, so they are heavy too
          final fw = min(w * 1.06 * long / cw, h * .8 * asp / ch), fh = fw / asp;
          at = Rect.fromLTWH(w / 2 - (c[0] + cw / 2) * fw, h * .52 - (c[2] + ch / 2) * fh, fw, fh);
        }
        return AnimatedBuilder(
          animation: a,
          builder: (_, child) {
            final v = a.value;
            final dim = ((_still ? 1.0 : (v / 0.05).clamp(0.0, 1.0)) * (v > 0.92 ? 1 - (v - 0.92) / 0.08 : 1.0)).clamp(0.0, 1.0);
            return IgnorePointer(
              child: Stack(children: [
                Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.6 * dim))),
                Positioned.fromRect(rect: at, child: Opacity(opacity: dim, child: whole ? child : Transform.scale(scale: .72 + .28 * Curves.easeOutCubic.transform(min(1, v * 4)), child: child))), // comes towards you
              ]),
            );
          },
          child: Image(image: img, fit: whole ? BoxFit.cover : BoxFit.contain, alignment: whole ? Alignment.bottomCenter : Alignment.center,
              filterQuality: FilterQuality.medium, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox()),
        );
      });
}

class SwirlBurstShow extends StatefulWidget {
  final Gift gift;
  final VoidCallback onDone;
  final bool still; // only the gift's picture, its film is not here yet
  final int ms;
  const SwirlBurstShow({super.key, required this.gift, required this.onDone, this.still = false, this.ms = 5200});
  @override
  State<SwirlBurstShow> createState() => _SwirlBurstShowState();
}

class _SwirlBurstShowState extends State<SwirlBurstShow> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  late final Random rnd = Random(widget.gift.name.hashCode);
  late final List<List<double>> sparks = [
    for (var i = 0; i < 80; i++) [rnd.nextDouble(), rnd.nextDouble(), rnd.nextDouble() * 6.28, 0.6 + rnd.nextDouble()]
  ];

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.of(context).size.width;
        final h = box.maxHeight.isFinite ? box.maxHeight : MediaQuery.of(context).size.height;
        final free = h * .86, cx = w / 2, cy = h * .5; // the middle of the whole room, like the lion
        final moves = giftAnimPath(widget.gift) == null && giftIsLuxury(widget.gift); // yachts, hearts: their own film, not its picture
        final art = widget.still ? pic(widget.gift.path, w * 0.86) : moves ? SizedBox.square(dimension: w * 0.86, child: SvgaView(giftSvga(widget.gift), placeholder: giftPic(widget.gift, w * 0.86))) : giftPic(widget.gift, w * 0.86); // made once, only moved / scaled below
        return AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final v = a.value;
            final dim = ((v / 0.06).clamp(0.0, 1.0) * (v > 0.9 ? 1 - (v - 0.9) / 0.1 : 1.0)).clamp(0.0, 1.0);
            final grow = Curves.easeOutBack.transform(((v * widget.ms / 5200 - 0.04) / 0.36).clamp(0.0, 1.0));
            final size = min(w, free * 1.2) * (0.24 + 0.86 * grow) * (1 + 0.04 * sin(v * 40));
            // whole to the end: nothing breaks into small pieces (owner 28 Dec)
            final kids = <Widget>[
              Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: 0.6 * dim))),
              Positioned.fill(child: CustomPaint(painter: _Sparkles(sparks, v, dim))),
              Positioned.fill(child: CustomPaint(painter: _Swirl(v, Offset(cx, cy), size, dim, false))),
            ];
            // the gift itself, growing in the middle
            kids.add(Positioned(
                left: cx - size / 2,
                top: cy - size / 2,
                width: size,
                height: size,
                child: Opacity(opacity: dim, child: FittedBox(child: art)),
              ));
            kids.add(Positioned.fill(child: CustomPaint(painter: _Swirl(v, Offset(cx, cy), size, dim, true))));
            return IgnorePointer(child: Stack(clipBehavior: Clip.hardEdge, children: kids));
          },
        );
      });
}

/// golden light line spiralling round the gift (back half drawn behind it, front half over it)
class _Swirl extends CustomPainter {
  final double v, size, dim;
  final Offset c;
  final bool front;
  _Swirl(this.v, this.c, this.size, this.dim, this.front);

  @override
  void paint(Canvas canvas, Size _) {
    if (dim <= 0) return;
    final head = (v / 0.5).clamp(0.0, 1.0); // the line draws itself in, then keeps turning
    final tail = v < 0.5 ? 0.0 : ((v - 0.5) / 0.45).clamp(0.0, 1.0);
    final turn = v * 9;
    final rx = size * 0.62, ry = size * 0.17;
    const n = 140;
    final glow = Paint()
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    final line = Paint()..strokeCap = StrokeCap.round;
    Offset at(double s) {
      final th = s * 4 * pi + turn;
      return Offset(c.dx + rx * cos(th) * (0.75 + 0.35 * s), c.dy + size * 0.42 - s * size * 0.95 + ry * sin(th));
    }

    bool isFront(double s) => sin(s * 4 * pi + turn) > 0;
    for (var i = 0; i < n; i++) {
      final s0 = i / n, s1 = (i + 1) / n;
      if (s1 > head || s0 < tail) continue;
      if (isFront(s0) != front) continue;
      final k = ((s0 - tail) / max(0.001, head - tail)).clamp(0.0, 1.0); // brighter towards the head
      final o = (0.25 + 0.75 * k) * dim;
      final col = Color.lerp(const Color(0xFFFF8AC8), const Color(0xFFFFE58A), k)!;
      glow
        ..color = col.withValues(alpha: 0.55 * o)
        ..strokeWidth = 9;
      line
        ..color = Colors.white.withValues(alpha: 0.9 * o)
        ..strokeWidth = 2.6;
      canvas.drawLine(at(s0), at(s1), glow);
      canvas.drawLine(at(s0), at(s1), line);
    }
    // the shining star at the head of the line
    if (head > tail && isFront(head) == front) {
      final p = at(head);
      canvas.drawCircle(p, 12, Paint()
        ..color = const Color(0xFFFFE58A).withValues(alpha: 0.8 * dim)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawCircle(p, 4, Paint()..color = Colors.white.withValues(alpha: dim));
    }
  }

  @override
  bool shouldRepaint(covariant _Swirl o) => true;
}

/// gold sparkles twinkling over the whole room
class _Sparkles extends CustomPainter {
  final List<List<double>> s;
  final double v, dim;
  _Sparkles(this.s, this.v, this.dim);
  @override
  void paint(Canvas canvas, Size size) {
    if (dim <= 0) return;
    final p = Paint();
    final g = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    for (final e in s) {
      final tw = 0.5 + 0.5 * sin(v * 30 * e[3] + e[2]);
      final o = (tw * dim * (v < 0.55 ? 0.6 : 1.0)).clamp(0.0, 1.0);
      final pt = Offset(e[0] * size.width, (e[1] - v * 0.08 * e[3]) % 1.0 * size.height);
      g.color = const Color(0xFFFFD54F).withValues(alpha: 0.6 * o);
      canvas.drawCircle(pt, 3.5 * e[3], g);
      p.color = Colors.white.withValues(alpha: o);
      canvas.drawCircle(pt, 1.3 * e[3], p);
    }
  }

  @override
  bool shouldRepaint(covariant _Sparkles o) => true;
}
