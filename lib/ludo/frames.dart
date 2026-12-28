// AFFI Ludo: the frame round every table, in six steps - wood, silver, gold, royal, diamond, legend.
import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';
import 'skins.dart';

class _F {
  const _F(this.wood, this.metal, this.gem);
  final Color wood, metal, gem;
}

const _fs = [
  _F(Color(0xFF7A431B), Color(0xFF9A5C28), Color(0xFF5B2E10)),
  _F(Color(0xFF5E3A26), Color(0xFFD5DEE8), Color(0xFF8CC7FF)),
  _F(Color(0xFF7B2F12), Color(0xFFFFC93C), Color(0xFFFF4055)),
  _F(Color(0xFF4A1690), Color(0xFFFFCF4A), Color(0xFFE45CFF)),
  _F(Color(0xFF0F47A8), Color(0xFFCFF3FF), Color(0xFF45D9FF)),
  _F(Color(0xFF17121E), Color(0xFFFFB52E), Color(0xFFFF5A1E)),
];

Color frameMetal(int step) => _fs[step.clamp(0, 5)].metal;

void _gem(Canvas c, Offset o, double r, Color col) {
  final p = Path()..addPolygon([o.translate(0, -r), o.translate(r * .8, 0), o.translate(0, r), o.translate(-r * .8, 0)], true);
  c.drawPath(p.shift(Offset(0, r * .18)), Paint()..color = const Color(0x88000000));
  c.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(col, Colors.white, .75)!, col, Color.lerp(col, Colors.black, .4)!]).createShader(p.getBounds()));
  c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = max(.8, r * .14)..color = const Color(0xCCFFFFFF));
}

/// [out] = outer edge, [e] = how wide the frame is, [r] = roundness of the outer corner
void paintFrame(Canvas c, Rect out, double e, int step, {double? r}) {
  final f = _fs[step.clamp(0, 5)], rad = r ?? e * 1.25;
  final rr = RRect.fromRectAndRadius(out, Radius.circular(rad)), inn = RRect.fromRectAndRadius(out.deflate(e), Radius.circular(max(2, rad - e)));
  c.drawRRect(rr.shift(Offset(0, e * .42)), Paint()..color = const Color(0xAA000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, e * .35));
  if (step >= 4) c.drawRRect(rr.inflate(e * .1), Paint()..color = f.gem.withValues(alpha: .7)..maskFilter = MaskFilter.blur(BlurStyle.normal, e * .5));
  // thick lower side
  c.drawRRect(rr.shift(Offset(0, e * .22)), Paint()..color = Color.lerp(f.wood, Colors.black, .6)!);
  c.drawRRect(rr, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(f.wood, Colors.white, .38)!, f.wood, Color.lerp(f.wood, Colors.black, .35)!, Color.lerp(f.wood, Colors.white, .12)!], stops: const [0, .35, .8, 1]).createShader(out));
  // grain
  final g = Random(step * 7 + 3);
  c.save();
  c.clipRRect(rr);
  for (var i = 0; i < 26; i++) {
    final v = i.isEven, d = e * (.12 + .76 * g.nextDouble()), far = g.nextBool();
    final a = Paint()..strokeWidth = e * .035..color = (g.nextBool() ? Colors.black : Colors.white).withValues(alpha: .09);
    if (v) {
      final y = far ? out.bottom - d : out.top + d;
      c.drawLine(Offset(out.left, y), Offset(out.right, y + e * .06), a);
    } else {
      final x = far ? out.right - d : out.left + d;
      c.drawLine(Offset(x, out.top), Offset(x + e * .06, out.bottom), a);
    }
  }
  c.restore();
  Paint metal(double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(f.metal, Colors.white, .75)!, f.metal, Color.lerp(f.metal, Colors.black, .45)!, f.metal, Color.lerp(f.metal, Colors.white, .5)!]).createShader(out);
  c.drawRRect(rr.deflate(e * .07), metal(e * (step == 0 ? .07 : .15)));
  c.drawRRect(inn.inflate(e * .1), metal(e * (step == 0 ? .1 : .2)));
  c.drawRRect(inn, Paint()..style = PaintingStyle.stroke..strokeWidth = e * .09..color = const Color(0x99000000));
  if (step == 0) return;
  // metal corners (a round table has none: stones on its bends instead)
  final round = rad > e * 3;
  if (round && step >= 2) {
    final q = rad - (rad - e * .5) * .7071;
    for (final x in [out.left + q, out.right - q]) {
      for (final y in [out.top + q, out.bottom - q]) {
        _gem(c, Offset(x, y), e * .3, f.gem);
      }
    }
  }
  final k = e * (step >= 3 ? 2.1 : 1.75);
  for (var i = 0; i < (round ? 0 : 4); i++) {
    c.save();
    c.translate(i % 2 == 0 ? out.left : out.right, i < 2 ? out.top : out.bottom);
    c.scale(i % 2 == 0 ? 1 : -1, i < 2 ? 1 : -1);
    final p = Path()
      ..moveTo(0, rad)
      ..arcToPoint(Offset(rad, 0), radius: Radius.circular(rad))
      ..lineTo(k, 0)
      ..lineTo(k * .86, e * .96)
      ..quadraticBezierTo(e * .98, e * .98, e * .96, k * .86)
      ..lineTo(0, k)
      ..close();
    c.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(f.metal, Colors.white, .7)!, f.metal, Color.lerp(f.metal, Colors.black, .4)!]).createShader(Rect.fromLTWH(0, 0, k, k)));
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = e * .05..color = Color.lerp(f.metal, Colors.black, .6)!);
    if (step >= 2) _gem(c, Offset(e * .56, e * .56), e * .24, f.gem);
    c.restore();
  }
  if (step < 3) return;
  // stones along the sides, a crown stone in the middle of every side
  for (final v in [.25, .5, .75]) {
    final big = v == .5, q = e * (big ? .3 : .17);
    _gem(c, Offset(out.left + out.width * v, out.top + e * .5), q, f.gem);
    _gem(c, Offset(out.left + out.width * v, out.bottom - e * .5), q, f.gem);
    _gem(c, Offset(out.left + e * .5, out.top + out.height * v), q, f.gem);
    _gem(c, Offset(out.right - e * .5, out.top + out.height * v), q, f.gem);
  }
}

/// a table of cloth with its frame (teen patti, domino)
class ClothP extends CustomPainter {
  ClothP(this.k, this.e, this.r);
  final Skin1 k;
  final double e, r;
  @override
  void paint(Canvas c, Size z) {
    final out = Offset.zero & z, inn = out.deflate(e * .95), rad = min(r, z.shortestSide / 2);
    paintFrame(c, out, e, k.look, r: rad);
    final ir = RRect.fromRectAndRadius(inn, Radius.circular(max(4, rad - e)));
    c.drawRRect(ir, Paint()..shader = RadialGradient(radius: .95, colors: [Color.lerp(k.a, Colors.white, .14)!, k.a, k.b]).createShader(inn));
    c.save();
    c.clipRRect(ir);
    final o = inn.center, m = frameMetal(k.look);
    if (k.look > 0) {
      for (var i = 1; i <= min(3, k.look); i++) {
        c.drawRRect(ir.deflate(e * (.35 + i * .28)), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.3..color = m.withValues(alpha: .5 - i * .1));
      }
      c.drawPath(starPath(o, z.shortestSide * .3, 8, .5), Paint()..color = m.withValues(alpha: .1));
      c.drawCircle(o, z.shortestSide * .34, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = m.withValues(alpha: .22));
    }
    // light from the lamp above and shade under the rim
    c.drawOval(Rect.fromCenter(center: o.translate(0, -inn.height * .12), width: inn.width * .8, height: inn.height * .5), Paint()..color = const Color(0x18FFFFFF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26));
    c.drawRRect(ir, Paint()..style = PaintingStyle.stroke..strokeWidth = e * .5..color = const Color(0x55000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, e * .25));
    c.restore();
  }

  @override
  bool shouldRepaint(ClothP o) => o.k.id != k.id;
}

class FrameP extends CustomPainter {
  FrameP(this.step, this.e);
  final int step;
  final double e;
  @override
  void paint(Canvas c, Size z) => paintFrame(c, Offset.zero & z, e, step);
  @override
  bool shouldRepaint(FrameP o) => o.step != step || o.e != e;
}
