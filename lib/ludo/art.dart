// AFFI Ludo: how everything looks - gold letters, 3D buttons, dice, tokens, crowns, boards.
import 'dart:math';

import 'package:flutter/material.dart';

import '../ui.dart' show Avatar;
import 'rules.dart';
import 'skins.dart';

const kFont = 'Lilita';
const lNavy = Color(0xFF14205A), lDeep = Color(0xFF0B0F33), lBlue = Color(0xFF2E6BE6), lSky = Color(0xFF2FA8F5), lGold = Color(0xFFFFD54F), lGem = Color(0xFFD94BFF);

String short(int n) {
  if (n.abs() >= 1000000) return '${(n / 1000000).toStringAsFixed(n % 1000000 == 0 ? 0 : 1)}M';
  if (n.abs() >= 10000) return '${(n / 1000).toStringAsFixed(n % 1000 == 0 ? 0 : 1)}K';
  return '$n';
}

/// a 3D picture that comes with the build
Widget pic3d(String name, double size, {Color? tint}) {
  final im = Image.asset('assets/f3d/$name.png', width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));
  return tint == null ? im : ColorFiltered(colorFilter: ColorFilter.mode(tint, BlendMode.hue), child: im);
}

Widget gemIcon(double s) => CustomPaint(size: Size(s, s), painter: _GemP());
Widget coinIcon(double s) => CustomPaint(size: Size(s, s), painter: _CoinP());

class _GemP extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final s = z.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    void face(List<Offset> l, Color a) => c.drawPath(Path()..addPolygon(l, true), Paint()..color = a);
    final o = Path()..addPolygon([p(.26, .16), p(.74, .16), p(.95, .42), p(.5, .92), p(.05, .42)], true);
    c.drawPath(o.shift(Offset(0, s * .035)), Paint()..color = const Color(0x66000000));
    face([p(.26, .16), p(.38, .42), p(.05, .42)], const Color(0xFFF7B4FF));
    face([p(.26, .16), p(.5, .16), p(.38, .42)], const Color(0xFFEE82FF));
    face([p(.5, .16), p(.62, .42), p(.38, .42)], const Color(0xFFFFD9FF));
    face([p(.5, .16), p(.74, .16), p(.62, .42)], const Color(0xFFDD5CFF));
    face([p(.74, .16), p(.95, .42), p(.62, .42)], const Color(0xFFB82BE8));
    face([p(.05, .42), p(.38, .42), p(.5, .92)], const Color(0xFFD94BFF));
    face([p(.38, .42), p(.62, .42), p(.5, .92)], const Color(0xFFC032F2));
    face([p(.62, .42), p(.95, .42), p(.5, .92)], const Color(0xFF8E14C4));
    c.drawPath(o, Paint()..style = PaintingStyle.stroke..strokeWidth = s * .03..color = const Color(0xFF5E0A8A));
    c.drawCircle(p(.33, .27), s * .035, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _CoinP extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final s = z.width, o = Offset(s / 2, s / 2);
    c.drawCircle(o.translate(0, s * .05), s * .44, Paint()..color = const Color(0xFF9A5B00));
    c.drawCircle(o, s * .44, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.5), colors: [Color(0xFFFFF3B0), Color(0xFFFFCC33), Color(0xFFEE9A00)]).createShader(Offset.zero & z));
    c.drawCircle(o, s * .32, Paint()..style = PaintingStyle.stroke..strokeWidth = s * .05..color = const Color(0xFFC77700));
    final st = starPath(o, s * .2);
    c.drawPath(st, Paint()..color = const Color(0xFFFFF7D0));
    c.drawPath(st, Paint()..style = PaintingStyle.stroke..strokeWidth = s * .03..color = const Color(0xFFC77700));
  }

  @override
  bool shouldRepaint(_) => false;
}

Path starPath(Offset o, double r, [int n = 5, double inner = .46]) {
  final p = Path();
  for (var i = 0; i < n * 2; i++) {
    final a = -pi / 2 + i * pi / n, rr = i.isEven ? r : r * inner;
    final q = o + Offset(cos(a) * rr, sin(a) * rr);
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

/// chunky game letters: gold (or any two colours) with a dark edge
class GT extends StatelessWidget {
  const GT(this.t, {super.key, this.size = 22, this.a = const Color(0xFFFFF1A8), this.b = const Color(0xFFFFA51E), this.edge = const Color(0xFF3A1A00), this.lines = 1, this.align = TextAlign.center});
  const GT.white(this.t, {super.key, this.size = 18, this.lines = 1, this.align = TextAlign.center, this.edge = const Color(0xFF10205A)}) : a = Colors.white, b = const Color(0xFFD9E6FF);
  final String t;
  final double size;
  final Color a, b, edge;
  final int lines;
  final TextAlign align;
  @override
  Widget build(BuildContext context) {
    TextStyle st(Paint p) => TextStyle(fontFamily: kFont, fontSize: size, height: 1.05, letterSpacing: .3, foreground: p);
    Widget w(Paint p) => Text(t, maxLines: lines, overflow: TextOverflow.ellipsis, textAlign: align, style: st(p));
    return Stack(alignment: align == TextAlign.center ? Alignment.center : Alignment.centerLeft, children: [
      Transform.translate(offset: Offset(0, size * .07), child: w(Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = size * .2..color = edge)),
      w(Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = size * .16..color = edge),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(r),
        child: Text(t, maxLines: lines, overflow: TextOverflow.ellipsis, textAlign: align, style: TextStyle(fontFamily: kFont, fontSize: size, height: 1.05, letterSpacing: .3, color: Colors.white)),
      ),
    ]);
  }
}

/// a thick 3D button / card that goes down when it is pressed
class Btn3 extends StatefulWidget {
  const Btn3({super.key, required this.child, this.onTap, this.a = const Color(0xFF6BE04B), this.b = const Color(0xFF2E9E1E), this.r = 18, this.deep = 6, this.pad = const EdgeInsets.symmetric(horizontal: 18, vertical: 10), this.edge});
  final Widget child;
  final VoidCallback? onTap;
  final Color a, b;
  final Color? edge;
  final double r, deep;
  final EdgeInsets pad;
  @override
  State<Btn3> createState() => _Btn3State();
}

class _Btn3State extends State<Btn3> {
  bool down = false;
  @override
  Widget build(BuildContext context) {
    final off = widget.onTap == null;
    final a = off ? const Color(0xFF9AA3B8) : widget.a, b = off ? const Color(0xFF6B7488) : widget.b;
    final d = down ? widget.deep * .3 : widget.deep;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: off ? null : (_) => setState(() => down = true),
      onTapCancel: () => setState(() => down = false),
      onTapUp: (_) => setState(() => down = false),
      onTap: widget.onTap,
      child: Padding(
        padding: EdgeInsets.only(top: widget.deep - d),
        child: Container(
          padding: EdgeInsets.only(bottom: d),
          decoration: BoxDecoration(
            color: Color.lerp(b, Colors.black, .42),
            borderRadius: BorderRadius.circular(widget.r),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 8, offset: Offset(0, 5))],
          ),
          child: Container(
            padding: widget.pad,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.r),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]),
              border: Border.all(color: widget.edge ?? Color.lerp(a, Colors.white, .45)!, width: 1.6),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// the night-blue background with faint dice
class LudoBg extends StatelessWidget {
  const LudoBg({super.key, required this.child, this.a = const Color(0xFF24449E), this.b = lDeep});
  final Widget child;
  final Color a, b;
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(child: CustomPaint(painter: _BgP(a, b))),
        child,
      ]);
}

class _BgP extends CustomPainter {
  _BgP(this.a, this.b);
  final Color a, b;
  @override
  void paint(Canvas c, Size z) {
    c.drawRect(Offset.zero & z, Paint()..shader = RadialGradient(center: const Alignment(0, -.1), radius: 1.1, colors: [a, Color.lerp(a, b, .6)!, b]).createShader(Offset.zero & z));
    final p = Paint()..color = const Color(0x0DFFFFFF);
    final r = Random(7);
    for (var i = 0; i < 11; i++) {
      final s = 40.0 + r.nextInt(70);
      c.save();
      c.translate(r.nextDouble() * z.width, r.nextDouble() * z.height);
      c.rotate(r.nextDouble() * 2 - 1);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s, height: s), Radius.circular(s * .22)), p);
      for (final q in _pips[1 + r.nextInt(6)]!) {
        c.drawCircle(Offset((q[0] - 1) * s * .26, (q[1] - 1) * s * .26), s * .08, p);
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_BgP o) => o.a != a || o.b != b;
}

// ------------------------------------------------------------------ dice
const _pips = {
  1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]], //
  5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
};

/// the flat face while playing
class DieFace extends StatelessWidget {
  const DieFace(this.n, this.skin, {super.key, this.size = 56});
  final int n; // 0 = its picture
  final Skin1 skin;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _FaceP(n, skin),
          child: Center(child: n == 0 ? (skin.emoji.isEmpty ? pic3d('crown', size * .58) : pic3d(skin.emoji, size * .66)) : null),
        ),
      );
}

class _FaceP extends CustomPainter {
  _FaceP(this.n, this.k);
  final int n;
  final Skin1 k;
  @override
  void paint(Canvas c, Size z) {
    final s = z.width;
    final rr = RRect.fromRectAndRadius(Offset.zero & Size(s, s * .95), Radius.circular(s * .24));
    c.drawRRect(rr.shift(Offset(0, s * .06)), Paint()..color = Color.lerp(k.b, Colors.black, .45)!);
    c.drawRRect(rr, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k.a, Color.lerp(k.a, k.b, .55)!, k.b]).createShader(Offset.zero & z));
    c.drawOval(Rect.fromLTWH(s * .1, s * .08, s * .8, s * .79), Paint()..color = const Color(0x1FFFFFFF));
    c.drawRRect(rr.deflate(s * .03), Paint()..style = PaintingStyle.stroke..strokeWidth = s * .03..color = const Color(0x88FFFFFF));
    if (n < 1) return;
    for (final q in _pips[n]!) {
      final o = Offset(s * (.27 + q[0] * .23), s * (.245 + q[1] * .23));
      c.drawCircle(o.translate(0, s * .012), s * .088, Paint()..color = k.ink == Colors.white ? const Color(0x66000000) : const Color(0x66FFFFFF));
      c.drawCircle(o, s * .08, Paint()..color = k.ink);
    }
  }

  @override
  bool shouldRepaint(_FaceP o) => o.n != n || o.k.id != k.id;
}

/// the whole 3D cube for the shelves
class DieCube extends StatelessWidget {
  const DieCube(this.skin, {super.key, this.size = 80, this.grey = false});
  final Skin1 skin;
  final double size;
  final bool grey;
  @override
  Widget build(BuildContext context) {
    final w = SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _CubeP(skin))),
        Positioned(left: size * .2, top: size * .04, width: size * .6, height: size * .5, child: Center(child: skin.emoji.isEmpty ? pic3d('crown', size * .38) : pic3d(skin.emoji, size * .5))),
      ]),
    );
    if (!grey) return w;
    return ColorFiltered(colorFilter: const ColorFilter.matrix(<double>[.3, .5, .15, 0, 25, .3, .5, .15, 0, 25, .3, .5, .15, 0, 25, 0, 0, 0, 1, 0]), child: w);
  }
}

class _CubeP extends CustomPainter {
  _CubeP(this.k);
  final Skin1 k;
  @override
  void paint(Canvas c, Size z) {
    final s = z.width;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final top = [p(.5, .04), p(.95, .27), p(.5, .52), p(.05, .27)];
    final l = [p(.05, .27), p(.5, .52), p(.5, .98), p(.09, .74)], r = [p(.5, .52), p(.95, .27), p(.91, .74), p(.5, .98)];
    c.drawOval(Rect.fromLTWH(s * .12, s * .82, s * .8, s * .17), Paint()..color = const Color(0x44000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .04));
    Paint f(Color a, Color b) => Paint()
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]).createShader(Offset.zero & z)
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = s * .05;
    void face(List<Offset> q, Paint f) {
      final h = Path()..addPolygon(q, true);
      c.drawPath(h, f..style = PaintingStyle.fill);
      c.drawPath(h, f..style = PaintingStyle.stroke);
    }

    face(l, f(Color.lerp(k.a, k.b, .55)!, k.b));
    face(r, f(Color.lerp(k.b, Colors.black, .12)!, Color.lerp(k.b, Colors.black, .4)!));
    face(top, f(Color.lerp(k.a, Colors.white, .35)!, k.a));
    c.drawPath(Path()..addPolygon([p(.05, .27), p(.5, .52), p(.95, .27)], false), Paint()..style = PaintingStyle.stroke..strokeWidth = s * .018..strokeCap = StrokeCap.round..color = const Color(0x99FFFFFF));
    c.drawLine(p(.5, .53), p(.5, .96), Paint()..strokeWidth = s * .018..color = const Color(0x66FFFFFF));
    final ink = Paint()..color = k.ink;
    void dot(List<Offset> q, double u, double v) {
      final a = Offset.lerp(q[0], q[1], u)!, b = Offset.lerp(q[3], q[2], u)!;
      final o = Offset.lerp(a, b, v)!;
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(q == l ? .45 : -.45);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: s * .085, height: s * .1), ink);
      c.restore();
    }

    for (final q in const [[.27, .27], [.73, .27], [.27, .73], [.73, .73]]) {
      dot(l, q[0], q[1]);
    }
    for (final q in const [[.24, .76], [.5, .5], [.76, .24]]) {
      dot(r, q[0], q[1]);
    }
  }

  @override
  bool shouldRepaint(_CubeP o) => o.k.id != k.id;
}

// ------------------------------------------------------------------ tokens
void paintToken(Canvas c, Offset o, double s, Color col, Skin1 k, {bool glow = false, double t = 0}) {
  final gold = k.a != Colors.white;
  final a = gold ? k.a : Color.lerp(col, Colors.white, .5)!, b = gold ? k.b : Color.lerp(col, Colors.black, .35)!;
  c.drawOval(Rect.fromCenter(center: o.translate(0, s * .36), width: s * .8, height: s * .26), Paint()..color = const Color(0x55000000));
  if (glow) {
    c.drawCircle(o, s * (.56 + .08 * t), Paint()..style = PaintingStyle.stroke..strokeWidth = s * .09..color = Colors.white.withValues(alpha: .55 + .4 * t));
  }
  Paint body(Rect r) => Paint()..shader = RadialGradient(center: const Alignment(-.4, -.5), radius: 1.1, colors: [a, gold ? Color.lerp(k.a, k.b, .5)! : col, b]).createShader(r);
  final line = Paint()..style = PaintingStyle.stroke..strokeWidth = s * .05..color = gold ? col : Color.lerp(col, Colors.black, .55)!;
  final R = Rect.fromCenter(center: o, width: s, height: s);
  void coin(Path? mark, Color m) {
    c.drawCircle(o.translate(0, s * .07), s * .44, Paint()..color = b);
    c.drawCircle(o, s * .44, body(R));
    c.drawCircle(o, s * .3, Paint()..color = Colors.white);
    if (mark != null) c.drawPath(mark, Paint()..color = m);
    c.drawCircle(o, s * .44, line);
  }

  switch (k.look) {
    case 1:
      coin(starPath(o, s * .2, 4, .5), gold ? k.b : col);
    case 7:
      final p = starPath(o, s * .52, 5, .58);
      c.drawPath(p.shift(Offset(0, s * .07)), Paint()..color = b);
      c.drawPath(p, body(R)..strokeJoin = StrokeJoin.round);
      c.drawPath(p, line);
      c.drawCircle(o, s * .13, Paint()..color = Colors.white);
    case 6:
      coin(null, col);
      final e = Paint()..color = const Color(0xFF26304F);
      c.drawCircle(o.translate(-s * .11, -s * .06), s * .04, e);
      c.drawCircle(o.translate(s * .11, -s * .06), s * .04, e);
      c.drawArc(Rect.fromCenter(center: o.translate(0, s * .02), width: s * .28, height: s * .24), .25, pi - .5, false, e..style = PaintingStyle.stroke..strokeWidth = s * .05..strokeCap = StrokeCap.round);
    case 2:
      final p = Path()
        ..moveTo(o.dx, o.dy - s * .5)
        ..quadraticBezierTo(o.dx + s * .28, o.dy - s * .34, o.dx + s * .43, o.dy - s * .36)
        ..quadraticBezierTo(o.dx + s * .46, o.dy + s * .24, o.dx, o.dy + s * .5)
        ..quadraticBezierTo(o.dx - s * .46, o.dy + s * .24, o.dx - s * .43, o.dy - s * .36)
        ..quadraticBezierTo(o.dx - s * .28, o.dy - s * .34, o.dx, o.dy - s * .5);
      c.drawPath(p, body(R));
      c.drawPath(p, line);
      c.drawPath(starPath(o, s * .22), Paint()..color = Colors.white);
    case 3:
      final q = [for (var i = 0; i < 6; i++) o + Offset(cos(-pi / 2 + i * pi / 3) * s * .5, sin(-pi / 2 + i * pi / 3) * s * .5)];
      final m = [for (var i = 0; i < 6; i++) Offset.lerp(o, q[i], .55)!];
      for (var i = 0; i < 6; i++) {
        c.drawPath(Path()..addPolygon([q[i], q[(i + 1) % 6], m[(i + 1) % 6], m[i]], true), Paint()..color = Color.lerp(a, b, const [.25, .55, .95, .8, .45, .05][i])!);
      }
      c.drawPath(Path()..addPolygon(m, true), Paint()..color = Color.lerp(a, gold ? k.b : col, .35)!);
      c.drawPath(Path()..addPolygon(q, true), line);
      c.drawPath(starPath(m[5].translate(s * .06, s * .06), s * .1, 4, .25), Paint()..color = Colors.white);
    case 4:
      final p = Path()
        ..moveTo(o.dx - s * .4, o.dy + s * .32)
        ..lineTo(o.dx - s * .48, o.dy - s * .28)
        ..lineTo(o.dx - s * .2, o.dy - s * .02)
        ..lineTo(o.dx, o.dy - s * .5)
        ..lineTo(o.dx + s * .2, o.dy - s * .02)
        ..lineTo(o.dx + s * .48, o.dy - s * .28)
        ..lineTo(o.dx + s * .4, o.dy + s * .32)
        ..close();
      c.drawPath(p.shift(Offset(0, s * .07)), Paint()..color = b);
      c.drawPath(p, body(R));
      c.drawPath(p, line..strokeJoin = StrokeJoin.round);
      for (final x in const [-.2, 0.0, .2]) {
        c.drawCircle(o.translate(s * x, s * .18), s * .05, Paint()..color = Colors.white);
      }
    case 5:
      c.drawCircle(o, s * .46, body(R));
      c.drawCircle(o, s * .46, line);
      c.drawOval(Rect.fromCenter(center: o.translate(-s * .14, -s * .2), width: s * .24, height: s * .15), Paint()..color = const Color(0xBBFFFFFF));
    default:
      // a pawn like on his logo
      final base = Path()
        ..addOval(Rect.fromCenter(center: o.translate(0, s * .3), width: s * .74, height: s * .32));
      c.drawPath(base.shift(Offset(0, s * .05)), Paint()..color = b);
      c.drawPath(base, body(R));
      final bodyP = Path()
        ..moveTo(o.dx - s * .26, o.dy + s * .28)
        ..quadraticBezierTo(o.dx - s * .08, o.dy + s * .05, o.dx - s * .12, o.dy - s * .22)
        ..lineTo(o.dx + s * .12, o.dy - s * .22)
        ..quadraticBezierTo(o.dx + s * .08, o.dy + s * .05, o.dx + s * .26, o.dy + s * .28)
        ..close();
      c.drawPath(bodyP, body(R));
      final neck = Rect.fromCenter(center: o.translate(0, -s * .18), width: s * .42, height: s * .14);
      c.drawOval(neck, body(neck));
      final head = o.translate(0, -s * .42);
      c.drawCircle(head, s * .21, body(Rect.fromCircle(center: head, radius: s * .21)));
      c.drawCircle(head.translate(-s * .07, -s * .07), s * .055, Paint()..color = const Color(0xDDFFFFFF));
      if (gold) c.drawCircle(o.translate(0, s * .3), s * .1, Paint()..color = col);
  }
}

class TokenView extends StatelessWidget {
  const TokenView(this.col, this.skin, {super.key, this.size = 40, this.glow = false, this.t = 0});
  final Color col;
  final Skin1 skin;
  final double size, t;
  final bool glow;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _TokP(col, skin, glow, t));
}

class _TokP extends CustomPainter {
  _TokP(this.c0, this.k, this.glow, this.t);
  final Color c0;
  final Skin1 k;
  final bool glow;
  final double t;
  @override
  void paint(Canvas c, Size z) => paintToken(c, Offset(z.width / 2, z.height * .54), z.width * .86, c0, k, glow: glow, t: t);
  @override
  bool shouldRepaint(_TokP o) => o.c0 != c0 || o.k.id != k.id || o.glow != glow || o.t != t;
}

// ------------------------------------------------------------------ crowns
class CrownPic extends StatefulWidget {
  const CrownPic(this.skin, {super.key, this.size = 40});
  final Skin1 skin;
  final double size;
  @override
  State<CrownPic> createState() => _CrownPicState();
}

class _CrownPicState extends State<CrownPic> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size(widget.size, widget.size * .8), painter: _CrownP(widget.skin, a)));
}

class _CrownP extends CustomPainter {
  _CrownP(this.k, this.a) : super(repaint: a);
  final Skin1 k;
  final Animation<double> a;
  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = a.value;
    if (k.look == 1) {
      c.drawCircle(Offset(w / 2, h * .55), w * (.38 + .05 * sin(t * 2 * pi)), Paint()..color = k.b.withValues(alpha: .55)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .13));
    }
    final p = Path()
      ..moveTo(w * .14, h * .86)
      ..lineTo(w * .04, h * .3)
      ..quadraticBezierTo(w * .2, h * .52, w * .3, h * .5)
      ..quadraticBezierTo(w * .42, h * .36, w * .5, h * .08)
      ..quadraticBezierTo(w * .58, h * .36, w * .7, h * .5)
      ..quadraticBezierTo(w * .8, h * .52, w * .96, h * .3)
      ..lineTo(w * .86, h * .86)
      ..quadraticBezierTo(w * .5, h * 1.02, w * .14, h * .86)
      ..close();
    final r = Offset.zero & z;
    c.drawPath(p.shift(Offset(0, h * .05)), Paint()..color = Color.lerp(k.b, Colors.black, .5)!);
    c.drawPath(p, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k.a, Color.lerp(k.a, k.b, .5)!, k.b, k.a], stops: const [0, .45, .8, 1]).createShader(r));
    // light running over it
    c.save();
    c.clipPath(p);
    final x = -w * .4 + t * w * 1.8;
    c.drawPath(Path()..addPolygon([Offset(x, 0), Offset(x + w * .16, 0), Offset(x - w * .1, h), Offset(x - w * .26, h)], true), Paint()..color = const Color(0x99FFFFFF));
    c.restore();
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = w * .03..strokeJoin = StrokeJoin.round..color = Color.lerp(k.b, Colors.black, .35)!);
    for (final q in const [[.04, .27], [.5, .07], [.96, .27]]) {
      final o = Offset(w * q[0], h * q[1]);
      c.drawCircle(o, w * .055, Paint()..color = k.a);
      c.drawCircle(o.translate(-w * .012, -w * .012), w * .02, Paint()..color = Colors.white);
    }
    for (final q in const [[.3, .7, .035], [.5, .68, .055], [.7, .7, .035]]) {
      final o = Offset(w * q[0], h * q[1]);
      c.drawCircle(o, w * q[2] * 1.35, Paint()..color = Colors.white70);
      c.drawCircle(o, w * q[2], Paint()..color = const [Color(0xFFFF1744), Color(0xFF2979FF), Color(0xFF00E676)][(q[0] * 5).round() % 3]);
    }
    final sp = (t * 3) % 1.0, si = (t * 3).floor() % 3;
    final so = Offset(w * const [.2, .62, .86][si], h * const [.45, .3, .5][si]);
    c.drawPath(starPath(so, w * .1 * sin(sp * pi), 4, .2), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_CrownP o) => o.k.id != k.id;
}

/// a picture with its crown sitting on top
class Face extends StatelessWidget {
  const Face(this.name, this.pic, {super.key, this.size = 48, this.crown = '', this.level = 0, this.ring = const Color(0xFF9CC4FF), this.bot = false});
  final String name, pic, crown;
  final double size;
  final int level;
  final Color ring;
  final bool bot;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Container(
            width: size,
            height: size,
            padding: EdgeInsets.all(size * .05),
            decoration: BoxDecoration(shape: BoxShape.circle, color: ring),
            child: ClipOval(child: bot ? ColoredBox(color: const Color(0xFF26356F), child: Center(child: pic3d('robot', size * .62))) : Avatar(name, pic: pic, size: size * .9, ring: false)),
          ),
          if (crown.isNotEmpty) Positioned(top: -size * .42, child: IgnorePointer(child: CrownPic(skinOf('crown', crown), size: size * .74))),
          if (level > 0) Positioned(left: -size * .16, bottom: -size * .08, child: LevelStar(level, size: size * .46)),
        ]),
      );
}

class LevelStar extends StatelessWidget {
  const LevelStar(this.n, {super.key, this.size = 30});
  final int n;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StarP(),
          child: Center(child: Padding(padding: EdgeInsets.only(top: size * .06), child: Text('$n', style: TextStyle(fontFamily: kFont, fontSize: size * (n > 9 ? .34 : .42), color: const Color(0xFF6B3A00), height: 1)))),
        ),
      );
}

class _StarP extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final o = Offset(z.width / 2, z.height * .54), p = starPath(o, z.width * .54, 5, .62);
    c.drawPath(p.shift(Offset(0, z.width * .06)), Paint()..color = const Color(0xFF9A5B00)..strokeJoin = StrokeJoin.round);
    c.drawPath(p, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF59D), Color(0xFFFFB300)]).createShader(Offset.zero & z));
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = z.width * .05..strokeJoin = StrokeJoin.round..color = const Color(0xFFB36A00));
  }

  @override
  bool shouldRepaint(_) => false;
}

// ------------------------------------------------------------------ ludo board
/// centre of a token in cells (0..15)
Offset ludoAt(int colour, int k, int p) {
  if (p < 0) {
    final b = kYard[colour];
    return Offset(b[0] + (k % 2 == 0 ? 2.1 : 3.9), b[1] + (k < 2 ? 2.1 : 3.9));
  }
  if (p >= kHome) return const [Offset(6.75, 7.5), Offset(7.5, 6.75), Offset(8.25, 7.5), Offset(7.5, 8.25)][colour];
  if (p > 50) {
    final c = kLane[colour][p - 51];
    return Offset(c[0] + .5, c[1] + .5);
  }
  final c = kTrack[(colour * 13 + p) % 52];
  return Offset(c[0] + .5, c[1] + .5);
}

class LudoBoardP extends CustomPainter {
  LudoBoardP(this.k, {this.arrows = false});
  final Skin1 k;
  final bool arrows;
  @override
  void paint(Canvas c, Size z) {
    final u = z.width / 15, h = kHouses[k.look % kHouses.length], dark = k.b.computeLuminance() < .3;
    final all = Offset.zero & z;
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(all, Radius.circular(u * .5)));
    c.drawRect(all, Paint()..color = Color.lerp(k.ink, Colors.black, dark ? .3 : .12)!);
    for (var i = 0; i < 4; i++) {
      final r = Rect.fromLTWH(kYard[i][0] * u, kYard[i][1] * u, 6 * u, 6 * u);
      c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(h[i], Colors.white, .16)!, h[i], Color.lerp(h[i], Colors.black, .1)!]).createShader(r));
      c.drawRect(r.deflate(u * .04), Paint()..style = PaintingStyle.stroke..strokeWidth = u * .07..color = const Color(0x55FFFFFF));
      final y = RRect.fromRectAndRadius(r.deflate(u * .85), Radius.circular(u * .75));
      c.drawRRect(y.shift(Offset(0, u * .09)), Paint()..color = Color.lerp(h[i], Colors.black, .42)!);
      c.drawRRect(y, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? const [Color(0xFF39407A), Color(0xFF242A58)] : const [Colors.white, Color(0xFFECEFF6)]).createShader(r));
      for (var t = 0; t < 4; t++) {
        final o = ludoAt(i, t, -1) * u;
        c.drawCircle(o.translate(0, u * .05), u * .72, Paint()..color = const Color(0xDDFFFFFF));
        c.drawCircle(o, u * .69, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? const [Color(0xFF14183A), Color(0xFF2C3264)] : const [Color(0xFFA9AFBB), Color(0xFFDDE1E9)]).createShader(Rect.fromCircle(center: o, radius: u * .69)));
      }
    }
    // tiles with a soft edge, a little apart like real ones
    void tile(List<int> q, Color col) {
      final r = Rect.fromLTWH(q[0] * u, q[1] * u, u, u);
      c.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(col, Colors.white, .12)!, col]).createShader(r));
      c.drawRect(r, Paint()..style = PaintingStyle.stroke..strokeWidth = max(.8, u * .035)..color = dark ? const Color(0x55FFFFFF) : const Color(0xFFC3C9D6));
    }

    Offset mid(List<int> q) => Offset((q[0] + .5) * u, (q[1] + .5) * u);
    for (var i = 0; i < 52; i++) {
      final st = i % 13 == 0 ? i ~/ 13 : -1;
      tile(kTrack[i], st >= 0 ? h[st] : k.b);
      final o = mid(kTrack[i]);
      if (kSafe.contains(i)) {
        c.drawPath(starPath(o, u * .36), Paint()..color = st >= 0 ? Colors.white : dark ? const Color(0xAAFFFFFF) : Color.lerp(h[(i ~/ 13 + 1) % 4], Colors.white, .15)!);
      }
      if (arrows && kArrows.contains(i)) {
        final b = mid(kTrack[(i + 1) % 52]);
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(atan2(b.dy - o.dy, b.dx - o.dx));
        c.drawCircle(Offset.zero, u * .4, Paint()..color = const Color(0xFF7C4DFF));
        c.drawPath(Path()..addPolygon([Offset(-u * .2, -u * .1), Offset(u * .02, -u * .1), Offset(u * .02, -u * .25), Offset(u * .28, 0), Offset(u * .02, u * .25), Offset(u * .02, u * .1), Offset(-u * .2, u * .1)], true), Paint()..color = Colors.white);
        c.restore();
      }
    }
    for (var i = 0; i < 4; i++) {
      for (final q in kLane[i]) {
        tile(q, h[i]);
      }
    }
    // the middle: four plain colours; a white arrow shows the way in
    final m = Offset(7.5 * u, 7.5 * u);
    for (var i = 0; i < 4; i++) {
      final o = mid(kLane[i][4]);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(atan2(m.dy - o.dy, m.dx - o.dx));
      c.drawPath(Path()..addPolygon([Offset(-u * .3, -u * .1), Offset(u * .02, -u * .1), Offset(u * .02, -u * .28), Offset(u * .32, 0), Offset(u * .02, u * .28), Offset(u * .02, u * .1), Offset(-u * .3, u * .1)], true), Paint()..color = Colors.white);
      c.restore();
    }
    final q = [Offset(6 * u, 6 * u), Offset(9 * u, 6 * u), Offset(9 * u, 9 * u), Offset(6 * u, 9 * u)];
    void tri(Offset a, Offset b, Color col) {
      c.drawPath(Path()..addPolygon([a, b, m], true), Paint()..color = col);
      c.drawPath(Path()..addPolygon([a, b, m], true), Paint()..style = PaintingStyle.stroke..strokeWidth = u * .05..color = const Color(0xCCFFFFFF));
    }

    tri(q[3], q[0], h[0]);
    tri(q[0], q[1], h[1]);
    tri(q[1], q[2], h[2]);
    tri(q[2], q[3], h[3]);
    c.restore();
  }

  @override
  bool shouldRepaint(LudoBoardP o) => o.k.id != k.id || o.arrows != arrows;
}

/// the background of a theme (his picture, out of focus)
class ThemeBg extends StatelessWidget {
  const ThemeBg(this.name, {super.key, required this.child});
  final String name;
  final Widget child;
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        const ColoredBox(color: Color(0xFF2A3BC4)),
        // his blue sky with bubbles for the lobby and the first board, the other boards bring their own colours
        if (name == 'home' || name == 'b0')
          Image.asset('assets/ludo/sky.webp', fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox())
        else ...[
          Image.asset('assets/ludo/bg_$name.webp', fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox()),
          Opacity(opacity: .3, child: Image.asset('assets/ludo/sky.webp', fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox())),
        ],
        child,
      ]);
}

/// ribbon with words, like YOUR TURN on his picture
class Ribbon extends StatelessWidget {
  const Ribbon(this.t, {super.key, this.a = const Color(0xFFB24BFF), this.b = const Color(0xFF6418C4), this.size = 20});
  final String t;
  final Color a, b;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RibP(a, b),
        child: Padding(padding: EdgeInsets.symmetric(horizontal: size * 2.1, vertical: size * .36), child: GT.white(t, size: size, edge: Color.lerp(b, Colors.black, .5)!)),
      );
}

class _RibP extends CustomPainter {
  _RibP(this.a, this.b);
  final Color a, b;
  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = h * .85;
    final gold = Paint()..style = PaintingStyle.stroke..strokeWidth = 2..strokeJoin = StrokeJoin.round..color = lGold;
    for (final s in [1.0, -1.0]) {
      double x(double v) => s > 0 ? v : w - v;
      final p = Path()..addPolygon([Offset(x(0), h * .28), Offset(x(t), h * .28), Offset(x(t), h * 1.2), Offset(x(0), h * 1.2), Offset(x(t * .35), h * .74)], true);
      c.drawPath(p, Paint()..color = Color.lerp(b, Colors.black, .3)!);
      c.drawPath(p, gold);
    }
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(t * .55, 0, w - t * 1.1, h), Radius.circular(h * .25));
    c.drawRRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]).createShader(Offset.zero & z));
    c.drawRRect(r, gold);
  }

  @override
  bool shouldRepaint(_RibP o) => o.a != a || o.b != b;
}

/// thick frame around any board
class BoardFrame extends StatelessWidget {
  const BoardFrame({super.key, required this.color, required this.child, this.w = 9});
  final Color color;
  final Widget child;
  final double w;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(w * 1.9),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(color, Colors.white, .4)!, color, Color.lerp(color, Colors.black, .45)!]),
          boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 10))],
        ),
        child: child,
      );
}

// ------------------------------------------------------------------ snakes board
class SnakeBoardP extends CustomPainter {
  SnakeBoardP(this.k);
  final Skin1 k;
  @override
  void paint(Canvas c, Size z) {
    final u = z.width / 10;
    c.save();
    c.clipRRect(RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(u * .3)));
    for (var q = 1; q <= 100; q++) {
      final o = snakeCell(q);
      final r = Rect.fromLTWH((o.x - .5) * u, (o.y - .5) * u, u, u);
      c.drawRect(r, Paint()..color = ((o.x - .5).round() + (o.y - .5).round()).isEven ? k.a : k.b);
      final tp = TextPainter(text: TextSpan(text: '$q', style: TextStyle(fontFamily: kFont, fontSize: u * .27, color: k.ink.withValues(alpha: .85))), textDirection: TextDirection.ltr)..layout();
      tp.paint(c, r.topLeft + Offset(u * .07, u * .05));
    }
    Offset p(int q) => Offset(snakeCell(q).x * u, snakeCell(q).y * u);
    c.drawPath(starPath(p(100).translate(0, u * .08), u * .3), Paint()..color = const Color(0xFFFFB300));
    kLadders.forEach((a, b) {
      final s = p(a), e = p(b), d = e - s, n = Offset(-d.dy, d.dx) / d.distance * u * .17;
      for (final sh in [true, false]) {
        final o = sh ? Offset(u * .05, u * .07) : Offset.zero;
        final w = Paint()..strokeCap = StrokeCap.round..strokeWidth = u * .1..color = sh ? const Color(0x44000000) : const Color(0xFF8A4B1E);
        c.drawLine(s + n + o, e + n + o, w);
        c.drawLine(s - n + o, e - n + o, w);
        final st = (d.distance / (u * .42)).floor();
        for (var i = 1; i < st; i++) {
          final m = s + d * (i / st);
          c.drawLine(m + n + o, m - n + o, Paint()..strokeWidth = u * .075..color = sh ? const Color(0x33000000) : const Color(0xFFD08A45));
        }
      }
    });
    const cols = [Color(0xFF43A047), Color(0xFFE53935), Color(0xFF8E24AA), Color(0xFF1E88E5), Color(0xFFFB8C00), Color(0xFF00897B), Color(0xFFD81B60), Color(0xFF6D8B1E)];
    var i = 0;
    kSnakes.forEach((a, b) {
      final s = p(a), e = p(b), d = e - s, n = Offset(-d.dy, d.dx) / d.distance;
      final col = cols[i++ % cols.length];
      final waves = max(2, (d.distance / (u * 1.5)).round());
      final path = Path()..moveTo(s.dx, s.dy);
      for (var t = 1; t <= 60; t++) {
        final f = t / 60;
        final q = s + d * f + n * (sin(f * waves * pi) * u * .32 * (1 - f * .5));
        path.lineTo(q.dx, q.dy);
      }
      Paint st(Color x, double w) => Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..strokeWidth = u * w..color = x;
      c.drawPath(path.shift(Offset(u * .05, u * .08)), st(const Color(0x44000000), .26));
      c.drawPath(path, st(Color.lerp(col, Colors.black, .35)!, .27));
      c.drawPath(path, st(col, .2));
      c.drawPath(path, st(Color.lerp(col, Colors.white, .55)!, .05));
      c.drawCircle(s, u * .23, Paint()..color = Color.lerp(col, Colors.black, .35)!);
      c.drawCircle(s, u * .2, Paint()..color = col);
      for (final x in const [-1.0, 1.0]) {
        final o = s + n * (x * u * .09) - d / d.distance * u * .04;
        c.drawCircle(o, u * .065, Paint()..color = Colors.white);
        c.drawCircle(o, u * .03, Paint()..color = Colors.black);
      }
    });
    c.restore();
  }

  @override
  bool shouldRepaint(SnakeBoardP o) => o.k.id != k.id;
}

/// a card of Teen Patti (0..51), null = its back
class PlayCard extends StatelessWidget {
  const PlayCard(this.c, {super.key, this.w = 44, this.back});
  final int? c;
  final double w;
  final Skin1? back;
  @override
  Widget build(BuildContext context) {
    final k = back ?? kBacks.first;
    final box = BoxDecoration(
      borderRadius: BorderRadius.circular(w * .14),
      color: Colors.white,
      gradient: c == null ? LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k.a, k.b]) : null,
      border: Border.all(color: c == null ? Colors.white : const Color(0xFFCFD6E4), width: c == null ? 2 : 1),
      boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 5, offset: Offset(1, 3))],
    );
    if (c == null) {
      return Container(width: w, height: w * 1.42, decoration: box, child: Center(child: CustomPaint(size: Size(w * .5, w * .5), painter: _MarkP(k.ink))));
    }
    const names = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
    final s = c! ~/ 13, red = s == 1 || s == 2;
    final col = red ? const Color(0xFFD50000) : const Color(0xFF1B1B2A);
    const suit = ['♠', '♥', '♦', '♣'];
    return Container(
      width: w,
      height: w * 1.42,
      decoration: box,
      padding: EdgeInsets.fromLTRB(w * .1, w * .03, 0, 0),
      child: Stack(children: [
        Text('${names[c! % 13]}\n${suit[s]}', style: TextStyle(fontFamily: kFont, fontSize: w * .32, height: .95, color: col)),
        Positioned(right: w * .06, bottom: 0, child: Text(suit[s], style: TextStyle(fontSize: w * .56, height: 1.15, color: col))),
      ]),
    );
  }
}

class _MarkP extends CustomPainter {
  _MarkP(this.c);
  final Color c;
  @override
  void paint(Canvas k, Size z) {
    k.drawPath(starPath(z.center(Offset.zero), z.width * .5), Paint()..color = c.withValues(alpha: .85));
    k.drawCircle(z.center(Offset.zero), z.width * .62, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = c.withValues(alpha: .6));
  }

  @override
  bool shouldRepaint(_MarkP o) => o.c != c;
}
