// Gift shows like his two reference videos (21 Dec):
//  * his own videos (rose that grows, heart that bursts) play over the whole room as they are
//  * every other gift gets the SAME kind of show in code: it appears small, a golden light line
//    spirals round it, it grows big and shines, then bursts into many small copies + sparkles that
//    fly over the whole screen.
import 'dart:math';

import 'package:flutter/material.dart';

import 'giftfly.dart' show giftPic;
import 'ui.dart';

/// his green-screen gift videos (keyed to see-through animated WebP, 10 s each)
const kVideoGift = {'ga_rosebloom', 'ga_heartburst', 'ga_firetiger', 'ga_parrot', 'ga_airplane', 'ga_sedan', 'ga_blacksuv', 'ga_helicopter', 'ga_bluesports', 'ga_vintagecar', 'ga_redsports', 'ga_crownluxury', 'ga_goldrose', 'ga_lion'};

class VideoGiftShow extends StatefulWidget {
  final Gift gift;
  final VoidCallback onDone;
  const VideoGiftShow({super.key, required this.gift, required this.onDone});
  @override
  State<VideoGiftShow> createState() => _VideoGiftShowState();
}

class _VideoGiftShowState extends State<VideoGiftShow> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 9800))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.of(context).size.width;
        final h = box.maxHeight.isFinite ? box.maxHeight : MediaQuery.of(context).size.height;
        return AnimatedBuilder(
          animation: a,
          builder: (_, child) {
            final v = a.value;
            final dim = ((v / 0.05).clamp(0.0, 1.0) * (v > 0.92 ? 1 - (v - 0.92) / 0.08 : 1.0)).clamp(0.0, 1.0);
            return IgnorePointer(
              child: Stack(children: [
                Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.35 * dim))),
                // the video is wide: shown a bit wider than the screen so the falling petals / hearts fill it
                Positioned(
                  left: -w * 0.35,
                  right: -w * 0.35,
                  top: h * 0.12,
                  height: h * 0.62,
                  child: Opacity(opacity: dim, child: child),
                ),
              ]),
            );
          },
          child: Image.asset('assets/${widget.gift.pic}.webp', fit: BoxFit.contain, gaplessPlayback: true),
        );
      });
}

class SwirlBurstShow extends StatefulWidget {
  final Gift gift;
  final VoidCallback onDone;
  const SwirlBurstShow({super.key, required this.gift, required this.onDone});
  @override
  State<SwirlBurstShow> createState() => _SwirlBurstShowState();
}

class _Bit {
  final double ang, speed, size, spin, delay;
  _Bit(this.ang, this.speed, this.size, this.spin, this.delay);
}

class _SwirlBurstShowState extends State<SwirlBurstShow> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  late final Random rnd = Random(widget.gift.name.hashCode);
  late final List<_Bit> bits = [
    for (var i = 0; i < 26; i++)
      _Bit(i / 26 * 2 * pi + rnd.nextDouble() * 0.4, 0.55 + rnd.nextDouble() * 0.6, 0.07 + rnd.nextDouble() * 0.08,
          (rnd.nextDouble() - 0.5) * 6, rnd.nextDouble() * 0.06)
  ];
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
        final cx = w / 2, cy = h * 0.42;
        final art = giftPic(widget.gift, w * 0.7); // made once, only moved / scaled below
        final small = giftPic(widget.gift, w * 0.16);
        return AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final v = a.value;
            final dim = ((v / 0.06).clamp(0.0, 1.0) * (v > 0.9 ? 1 - (v - 0.9) / 0.1 : 1.0)).clamp(0.0, 1.0);
            final grow = Curves.easeOutBack.transform(((v - 0.04) / 0.36).clamp(0.0, 1.0));
            final size = w * (0.2 + 0.45 * grow) * (1 + 0.04 * sin(v * 40));
            const burstAt = 0.6;
            final mainOp = v < burstAt ? 1.0 : (1 - (v - burstAt) / 0.14).clamp(0.0, 1.0);
            final kids = <Widget>[
              Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.38 * dim))),
              Positioned.fill(child: CustomPaint(painter: _Sparkles(sparks, v, dim))),
              Positioned.fill(child: CustomPaint(painter: _Swirl(v, Offset(cx, cy), size, dim, false))),
            ];
            // the gift itself, growing in the middle
            if (mainOp > 0) {
              kids.add(Positioned(
                left: cx - size / 2,
                top: cy - size / 2,
                width: size,
                height: size,
                child: Opacity(opacity: mainOp * dim, child: FittedBox(child: art)),
              ));
            }
            kids.add(Positioned.fill(child: CustomPaint(painter: _Swirl(v, Offset(cx, cy), size, dim, true))));
            // bright flash at the burst
            if (v > burstAt - 0.02 && v < burstAt + 0.14) {
              final t = ((v - burstAt + 0.02) / 0.16).clamp(0.0, 1.0);
              final r = w * (0.2 + 0.7 * t);
              kids.add(Positioned(
                left: cx - r,
                top: cy - r,
                width: r * 2,
                height: r * 2,
                child: Opacity(
                  opacity: (1 - t) * 0.85,
                  child: const DecoratedBox(
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [Color(0xFFFFFFFF), Color(0xAAFFD54F), Color(0x00FF80AB)]))),
                ),
              ));
            }
            // the burst: many small copies of the gift fly out over the whole screen
            if (v > burstAt) {
              for (final b in bits) {
                final t = ((v - burstAt - b.delay) / (1 - burstAt)).clamp(0.0, 1.0);
                if (t <= 0) continue;
                final d = Curves.easeOutCubic.transform(t) * max(w, h) * 0.62 * b.speed;
                final p = Offset(cx + cos(b.ang) * d, cy + sin(b.ang) * d + t * t * h * 0.12);
                final s = w * b.size * (1.2 - 0.4 * t);
                kids.add(Positioned(
                  left: p.dx - s / 2,
                  top: p.dy - s / 2,
                  width: s,
                  height: s,
                  child: Opacity(
                      opacity: ((1 - t) * 1.4).clamp(0.0, 1.0) * dim,
                      child: Transform.rotate(angle: b.spin * t, child: FittedBox(child: small))),
                ));
              }
            }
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
