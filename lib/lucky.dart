// Lucky gift show (owner 20 Dec, from his reference videos):
//  - a BIG shiny 3D number of how many were played (x30, 66 ...) bouncing in the middle,
//  - "N Times" multiplier tag + a win bar "+coins" when the lucky gift paid out,
//  - when many are played at once (10+), the gift piles up over the screen row by row (gift wall).
import 'dart:math';

import 'package:flutter/material.dart';

import 'ui.dart' show Gift;
import 'me.dart' show fmt;
import 'giftfly.dart' show giftPic;

class LuckyBurst extends StatefulWidget {
  final Gift gift;
  final String name;
  final int count; // how many played this time (count x combo)
  final int won; // coins won back (0 = nothing)
  final int times; // the win multiplier (x2 ... x500)
  final VoidCallback onDone;
  final List<Offset> targets; // mic centres of the people it was played to (same box as this widget)
  const LuckyBurst({super.key, required this.gift, required this.name, required this.count, required this.won, this.times = 0, this.targets = const [], required this.onDone});
  @override
  State<LuckyBurst> createState() => _LuckyBurstState();
}

class _LuckyBurstState extends State<LuckyBurst> with SingleTickerProviderStateMixin {
  late final bool pile = widget.count >= 2; // like his reference video: the gifts pile up row by row
  late final AnimationController a = AnimationController(vsync: this, duration: Duration(milliseconds: pile ? 4800 : 3000))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });

  int get times => widget.times;

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  // number colours change with how big the play is
  List<Color> get _cols => widget.count >= 99
      ? const [Color(0xFFFFF3C4), Color(0xFFFF4FA3), Color(0xFF7C4DFF)]
      : widget.count >= 30
          ? const [Color(0xFFB3F5FF), Color(0xFF29B6F6), Color(0xFF1565C0)]
          : const [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFE65100)];

  Widget _number(String s, double size) {
    final cols = _cols;
    return Stack(children: [
      // thick dark edge = the 3D side
      Transform.translate(
        offset: Offset(size * 0.04, size * 0.06),
        child: Text(s, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: cols.last.withValues(alpha: 0.9), height: 1)),
      ),
      Text(s,
          style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w900,
              height: 1,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = size * 0.08
                ..color = Colors.white)),
      ShaderMask(
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols).createShader(r),
        child: Text(s, style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: Colors.white, height: 1,
            shadows: [Shadow(color: cols[1], blurRadius: 18)])),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (_, box) {
          final w = box.maxWidth.isFinite ? box.maxWidth : 360.0;
          final h = box.maxHeight.isFinite ? box.maxHeight : 640.0;
          return AnimatedBuilder(
            animation: a,
            builder: (_, __) {
              final t = a.value;
              final out = t > 0.85 ? (1 - t) / 0.15 : 1.0;
              final pop = Curves.elasticOut.transform((t / 0.35).clamp(0.0, 1.0));
              final kids = <Widget>[];
              // gift wall: rows of the gift fill the upper screen one after another
              if (pile) {
                // his reference video: ONE big gift in the middle that gets smaller and smaller while copies of it
                // stream out of it, like shooting stars, and land on the mic of every person it was played to
                final ox = w / 2, oy = h * 0.6;
                final bigT = (t / 0.9).clamp(0.0, 1.0);
                final bigSize = w * (0.42 - 0.26 * bigT);
                kids.add(Positioned(
                  left: ox - bigSize / 2,
                  top: oy - bigSize / 2,
                  width: bigSize,
                  height: bigSize,
                  child: Opacity(opacity: out.clamp(0.0, 1.0), child: giftPic(widget.gift, bigSize)),
                ));
                final tg = widget.targets.isNotEmpty
                    ? widget.targets
                    : [for (var i = 0; i < 10; i++) Offset(w * (0.12 + 0.19 * (i % 5)), h * (0.18 + 0.14 * (i ~/ 5)))];
                final shots = min(widget.count, 48);
                for (var i = 0; i < shots; i++) {
                  // each copy leaves a little after the one before
                  final st = (t - 0.05 - i * (0.7 / max(shots, 1))) / 0.32;
                  if (st <= 0 || st >= 1.15) continue;
                  final p2 = Curves.easeInOutCubic.transform(st.clamp(0.0, 1.0));
                  final to = tg[i % tg.length];
                  final arc = sin(p2 * pi) * w * 0.08 * (i.isEven ? 1 : -1);
                  final x = ox + (to.dx - ox) * p2 + arc;
                  final y = oy + (to.dy - oy) * p2;
                  final sz = w * (0.16 - 0.08 * p2);
                  // a short glowing tail like a shooting star
                  kids.add(Positioned(
                    left: x - sz / 2,
                    top: y - sz / 2,
                    width: sz,
                    height: sz,
                    child: Opacity(
                      opacity: (st > 1 ? (1.15 - st) / 0.15 : 1.0).clamp(0.0, 1.0) * out.clamp(0.0, 1.0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                          BoxShadow(color: const Color(0xFFFFD54F).withValues(alpha: 0.55), blurRadius: sz * 0.5, spreadRadius: 1),
                        ]),
                        child: giftPic(widget.gift, sz),
                      ),
                    ),
                  ));
                }
              }
              // gold coins shower when the lucky gift paid out
              if (widget.won > 0) kids.add(Positioned.fill(child: CustomPaint(painter: _Coins(t))));
              // sparkles bursting around the number (no round circle behind it)
              kids.add(Positioned.fill(child: CustomPaint(painter: _Spark(t, _cols, pile ? 0.55 : 0.35))));
              // the big number + times tag
              kids.add(Positioned(
                left: 0,
                right: 0,
                top: h * (pile ? 0.74 : 0.3),
                child: Opacity(
                  opacity: out.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: 0.3 + 0.7 * pop,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        SizedBox(width: w * (pile ? 0.09 : 0.12), height: w * (pile ? 0.09 : 0.12), child: giftPic(widget.gift, w * (pile ? 0.09 : 0.12))),
                        const SizedBox(width: 6),
                        _number('x', w * (pile ? 0.05 : 0.07)),
                        _number('${widget.count}', w * (pile ? 0.1 : 0.16)),
                      ]),
                      if (times > 1)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(colors: [Color(0xFFFF6F00), Color(0xFFFFD54F)]),
                            boxShadow: const [BoxShadow(color: Color(0xAAFF6F00), blurRadius: 14)],
                          ),
                          child: Text('$times Times', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: Colors.white,
                              shadows: [Shadow(color: Colors.black54, blurRadius: 4)])),
                        ),
                    ]),
                  ),
                ),
              ));
              // win bar: name, gift, +coins
              if (widget.won > 0) {
                final slide = Curves.easeOutBack.transform(((t - 0.15) / 0.25).clamp(0.0, 1.0));
                // slim, centred golden win pill (smaller than before): gift pic, name, gift xN, +coins
                kids.add(Positioned(
                  left: 0,
                  right: 0,
                  top: h * 0.6,
                  child: Center(
                    child: Transform.translate(
                      offset: Offset(-(1 - slide) * w, 0),
                      child: Opacity(
                        opacity: out.clamp(0.0, 1.0),
                        child: Container(
                          constraints: BoxConstraints(maxWidth: w * 0.78),
                          padding: const EdgeInsets.fromLTRB(4, 3, 4, 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: const LinearGradient(colors: [Color(0xE63A1C00), Color(0xE67A3E00), Color(0xE63A1C00)]),
                            border: Border.all(color: const Color(0xFFFFD54F), width: 1),
                            boxShadow: const [BoxShadow(color: Color(0x88FFB300), blurRadius: 12)],
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            SizedBox(width: 26, height: 26, child: giftPic(widget.gift, 26)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text.rich(
                                TextSpan(children: [
                                  TextSpan(text: '${widget.name} ', style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w800)),
                                  TextSpan(text: 'x${widget.count}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                                ]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                gradient: const LinearGradient(colors: [Color(0xFFFFF59D), Color(0xFFFFC107), Color(0xFFFF8F00)]),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.monetization_on_rounded, size: 13, color: Color(0xFF6D3B00)),
                                const SizedBox(width: 2),
                                Text('+${fmt(widget.won)}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13, color: Color(0xFF5A2E00))),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ));
              }
              return SizedBox(width: w, height: h, child: Stack(clipBehavior: Clip.none, children: kids));
            },
          );
        }),
      );
}

class _Spark extends CustomPainter {
  final double t, y;
  final List<Color> cols;
  _Spark(this.t, this.cols, this.y);
  static final _r = List.generate(60, (i) => Random(i * 13 + 5).nextDouble());
  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, s.height * y + s.width * 0.08);
    for (var i = 0; i < 26; i++) {
      final a = _r[i] * pi * 2;
      final p = ((t * 1.3 + _r[i + 26]) % 1);
      final d = s.width * 0.12 + p * s.width * 0.3;
      final pos = o + Offset(cos(a) * d, sin(a) * d * 0.6);
      final sz = 2 + 4 * (1 - p);
      final paint = Paint()..color = cols[i % cols.length].withValues(alpha: (1 - p) * 0.9);
      // little 4-point star
      final path = Path()
        ..moveTo(pos.dx, pos.dy - sz * 1.6)
        ..lineTo(pos.dx + sz * 0.4, pos.dy - sz * 0.4)
        ..lineTo(pos.dx + sz * 1.6, pos.dy)
        ..lineTo(pos.dx + sz * 0.4, pos.dy + sz * 0.4)
        ..lineTo(pos.dx, pos.dy + sz * 1.6)
        ..lineTo(pos.dx - sz * 0.4, pos.dy + sz * 0.4)
        ..lineTo(pos.dx - sz * 1.6, pos.dy)
        ..lineTo(pos.dx - sz * 0.4, pos.dy - sz * 0.4)
        ..close();
      c.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_Spark o) => true;
}

class _Coins extends CustomPainter {
  final double t;
  _Coins(this.t);
  static final _r = List.generate(80, (i) => Random(i * 7 + 11).nextDouble());
  @override
  void paint(Canvas c, Size s) {
    for (var i = 0; i < 26; i++) {
      final p = ((t * 1.4 + _r[i]) % 1);
      final x = _r[i + 26] * s.width;
      final y = -20 + p * (s.height * 0.75);
      final w = 10 + 8 * _r[i + 52];
      final sq = (sin((t * 6 + i) * pi)).abs();
      final rect = Rect.fromCenter(center: Offset(x, y), width: w * (0.3 + 0.7 * sq), height: w);
      c.drawOval(rect, Paint()..shader = const LinearGradient(colors: [Color(0xFFFFF59D), Color(0xFFFFB300), Color(0xFFE65100)])
          .createShader(rect));
      c.drawOval(rect, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = const Color(0xFF8D5A00));
    }
  }

  @override
  bool shouldRepaint(_Coins o) => true;
}
