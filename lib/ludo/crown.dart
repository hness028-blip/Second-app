// AFFI Ludo: the ten crowns (real 3D, turning), each bigger than the one before, each with its own aura and its own badge on the ID.
import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';
import 'dice.dart' show Floating;
import 'sfx.dart';
import 'skins.dart';

/// 1..10
int crownLevel(String id) => max(1, kCrowns.indexWhere((c) => c.id == id) + 1);

/// the picture itself, a square, the crown stands at the bottom of it
class CrownArt extends StatelessWidget {
  const CrownArt(this.lv, {super.key, required this.size});
  final int lv;
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset('assets/ludo/cr_$lv.webp', width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium);
}

/// a crown in a box of [size]: number 1 small, number 10 fills it
class CrownPic extends StatelessWidget {
  const CrownPic(this.skin, {super.key, this.size = 40});
  final Skin1 skin;
  final double size;
  @override
  Widget build(BuildContext context) {
    final lv = crownLevel(skin.id);
    return SizedBox(
      width: size,
      height: size * .86,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        if (lv > 3) Positioned.fill(child: CrownAura(skin, face: false)),
        OverflowBox(maxWidth: size * 1.3, maxHeight: size * 1.3, child: CrownArt(lv, size: size * (.62 + .046 * lv))),
      ]),
    );
  }
}

/// the crown over a round picture of [size]; its lower edge lies on the head
Widget crownOn(String id, double size) {
  final lv = crownLevel(id), s = size * (.62 + .07 * lv);
  return Positioned(top: size * .16 - s, child: IgnorePointer(child: CrownArt(lv, size: s)));
}

/// light round the picture of somebody who wears a crown
class CrownAura extends StatefulWidget {
  const CrownAura(this.skin, {super.key, this.face = true});
  final Skin1 skin;
  final bool face;
  @override
  State<CrownAura> createState() => _CrownAuraState();
}

class _CrownAuraState extends State<CrownAura> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _AuraP(widget.skin, crownLevel(widget.skin.id), a, widget.face), child: const SizedBox.expand())));
}

class _AuraP extends CustomPainter {
  _AuraP(this.k, this.lv, this.t, this.face) : super(repaint: t);
  final Skin1 k;
  final int lv;
  final Animation<double> t;
  final bool face;

  @override
  void paint(Canvas c, Size z) {
    final o = z.center(Offset.zero), r = z.shortestSide / 2, v = t.value * 2 * pi, beat = .5 + .5 * sin(v * 4);
    final glow = Color.lerp(k.a, k.b, .35)!, out = r * (1.16 + .04 * lv + .05 * beat);
    c.drawCircle(o, out, Paint()..shader = RadialGradient(colors: [glow.withValues(alpha: .95), glow.withValues(alpha: .55), glow.withValues(alpha: 0)], stops: [0, face ? .72 : .4, 1]).createShader(Rect.fromCircle(center: o, radius: out)));
    if (lv >= 4) {
      // rays turn round it
      final n = 8 + lv, far = r * (1.18 + .055 * lv);
      final p = Path();
      for (var i = 0; i < n; i++) {
        final a = v + i * 2 * pi / n, l = far * (i.isEven ? 1 : .88);
        p
          ..moveTo(o.dx, o.dy)
          ..lineTo(o.dx + cos(a - .07) * l, o.dy + sin(a - .07) * l)
          ..lineTo(o.dx + cos(a + .07) * l, o.dy + sin(a + .07) * l)
          ..close();
      }
      c.drawPath(p, Paint()..shader = RadialGradient(colors: [k.a.withValues(alpha: .9), k.a.withValues(alpha: .5), k.a.withValues(alpha: 0)], stops: const [0, .7, 1]).createShader(Rect.fromCircle(center: o, radius: far)));
    }
    if (!face) return;
    // bright ring, from 8 on a second one that turns the other way
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .09
      ..shader = SweepGradient(colors: [k.b, k.a, Colors.white, k.a, k.b], transform: GradientRotation(v * 3)).createShader(Rect.fromCircle(center: o, radius: r));
    c.drawCircle(o, r * 1.05, ring);
    if (lv >= 8) {
      c.drawCircle(o, r * 1.17, Paint()..style = PaintingStyle.stroke..strokeWidth = r * .035..shader = SweepGradient(colors: [k.a.withValues(alpha: 0), Colors.white, k.a.withValues(alpha: 0), k.a, k.a.withValues(alpha: 0)], transform: GradientRotation(-v * 2)).createShader(Rect.fromCircle(center: o, radius: r * 1.2)));
    }
    // sparks, one more for every crown
    for (var i = 0; i < lv; i++) {
      final a = -v * 2 + i * 2 * pi / lv, s = r * (.10 + .07 * sin(v * 5 + i * 1.7).abs());
      c.drawPath(starPath(o + Offset(cos(a), sin(a)) * r * (1.13 + .012 * lv), s, 4, .22), Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_AuraP o) => o.k.id != k.id;
}

/// the mark on the ID: number and name of the crown
class CrownBadge extends StatelessWidget {
  const CrownBadge(this.id, {super.key, this.h = 26});
  final String id;
  final double h;
  @override
  Widget build(BuildContext context) {
    final k = skinOf('crown', id), lv = crownLevel(id), big = h * (1.35 + .05 * lv);
    return SizedBox(
      height: h,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.centerLeft, children: [
        Container(
          height: h * .82,
          margin: EdgeInsets.only(left: big * .3),
          padding: EdgeInsets.only(left: big * .62, right: h * .42),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(h),
            gradient: LinearGradient(colors: [Color.lerp(k.b, Colors.black, .55)!, k.b, Color.lerp(k.b, k.a, .35)!]),
            border: Border.all(color: const Color(0xFFFFD76A), width: 1.5),
            boxShadow: [BoxShadow(color: k.b.withValues(alpha: .7), blurRadius: 3.0 + lv * .8)],
          ),
          alignment: Alignment.center,
          child: Text('$lv  ${k.name.replaceAll(' Crown', '')}', maxLines: 1, style: TextStyle(fontFamily: kFont, color: Colors.white, fontSize: h * .5, height: 1, shadows: const [Shadow(color: Colors.black, blurRadius: 3)])),
        ),
        Positioned(left: 0, bottom: h * .1, child: CrownArt(lv, size: big)),
      ]),
    );
  }
}

/// the moment a crown opens
Future<void> showCrownOpened(BuildContext context, Skin1 s, String name, String pic) async {
  Sfx.play('win');
  await showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'crown',
    barrierColor: const Color(0xE6060420),
    transitionDuration: const Duration(milliseconds: 700),
    transitionBuilder: (_, a, __, c) => Transform.scale(scale: Curves.elasticOut.transform(a.value.clamp(0.0, 1.0)), child: Opacity(opacity: a.value.clamp(0.0, 1.0), child: c)),
    pageBuilder: (c, _, __) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.pop(c),
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Crown ${crownLevel(s.id)} is open', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 20)),
            GT(s.name, size: 38),
            const SizedBox(height: 130),
            Floating(child: Face(name, pic, size: 150, crown: s.id, ring: lGold)),
            const SizedBox(height: 46),
            CrownBadge(s.id, h: 38),
            const SizedBox(height: 14),
            const Text('Everybody sees this on your ID', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    ),
  );
}
