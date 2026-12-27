// AFFI Ludo: the 3D look of his logo - a tilted thick board, standing pawns and a dice that really turns over.
import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';
import 'rules.dart';
import 'skins.dart';

// ------------------------------------------------------------------ dice in 3D
typedef V3 = (double, double, double);

V3 _rot(V3 p, double ax, double ay, double az) {
  var (x, y, z) = p;
  var c = cos(ax), s = sin(ax);
  (y, z) = (y * c - z * s, y * s + z * c);
  c = cos(ay);
  s = sin(ay);
  (x, z) = (x * c + z * s, -x * s + z * c);
  c = cos(az);
  s = sin(az);
  (x, y) = (x * c - y * s, x * s + y * c);
  return (x, y, z);
}

/// turn that brings a number to the front
const _front = <int, (double, double)>{1: (0, 0), 2: (0, -pi / 2), 3: (pi / 2, 0), 4: (-pi / 2, 0), 5: (0, pi / 2), 6: (0, pi)};

class Dice3 extends StatefulWidget {
  const Dice3({super.key, required this.value, required this.roll, required this.skin, this.size = 60, this.glow = false});
  final int value; // 0 = its picture (nobody rolled yet)
  final int roll; // a new number = a new roll
  final Skin1 skin;
  final double size;
  final bool glow;
  @override
  State<Dice3> createState() => _Dice3State();
}

class _Dice3State extends State<Dice3> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 750), value: 1);
  double tx = 0, ty = 0;
  @override
  void didUpdateWidget(Dice3 o) {
    super.didUpdateWidget(o);
    if (o.roll != widget.roll) {
      final r = Random();
      tx = (2 + r.nextInt(2)) * 2 * pi;
      ty = (1 + r.nextInt(2)) * 2 * pi * (r.nextBool() ? 1 : -1);
      a.forward(from: 0);
    }
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final t = Curves.easeOutCubic.transform(a.value), up = sin(a.value * pi);
          final f = _front[widget.value == 0 ? 1 : widget.value] ?? (0, 0);
          return Transform.translate(
            offset: Offset(0, -up * widget.size * .45),
            child: SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: DiceP(widget.skin, f.$1 + tx * (1 - t), f.$2 + ty * (1 - t), widget.glow, up, widget.value == 0),
                  ),
                ),
                if (widget.value == 0 && a.isCompleted)
                  Center(child: Transform.translate(offset: Offset(-widget.size * .03, widget.size * .03), child: widget.skin.emoji.isEmpty ? pic3d('crown', widget.size * .42) : pic3d(widget.skin.emoji, widget.size * .5))),
              ]),
            ),
          );
        },
      );
}

class DiceP extends CustomPainter {
  DiceP(this.k, this.ax, this.ay, this.glow, this.up, this.blank);
  final Skin1 k;
  final double ax, ay, up;
  final bool glow, blank;
  // number -> centre, right, down (cube -1..1, z to the eye)
  static const _faces = <int, (V3, V3, V3)>{
    1: ((0, 0, 1), (1, 0, 0), (0, 1, 0)), 6: ((0, 0, -1), (-1, 0, 0), (0, 1, 0)), 2: ((1, 0, 0), (0, 0, -1), (0, 1, 0)), //
    5: ((-1, 0, 0), (0, 0, 1), (0, 1, 0)), 3: ((0, 1, 0), (1, 0, 0), (0, 0, -1)), 4: ((0, -1, 0), (1, 0, 0), (0, 0, 1)),
  };
  static const _dots = {
    1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]], 4: [[-1, -1], [1, -1], [-1, 1], [1, 1]], //
    5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]], 6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]],
  };

  @override
  void paint(Canvas c, Size z) {
    final s = z.width, h = s * .335, o = Offset(s / 2, s * .5);
    c.drawOval(Rect.fromCenter(center: Offset(s / 2, s * .93 + up * s * .4), width: s * (.8 - up * .25), height: s * .16), Paint()..color = const Color(0x55000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .04));
    if (glow) c.drawCircle(o, s * .52, Paint()..color = const Color(0x88FFE57F)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .12));
    // first the turn to the number, then a small tilt so that two sides show
    V3 t(V3 p) => _rot(_rot(p, 0, ay, 0), 0, 0, 0).let((q) => _rot(q, ax, 0, 0)).let((q) => _rot(q, 0, -.42, 0)).let((q) => _rot(q, .38, 0, 0));
    final list = [for (final e in _faces.entries) (e.key, t(e.value.$1), t(e.value.$2), t(e.value.$3))].where((f) => f.$2.$3 > .01).toList()
      ..sort((a, b) => a.$2.$3.compareTo(b.$2.$3));
    for (final (n, m, u, v) in list) {
      c.save();
      // the face is a square -1..1 laid on its two edges
      c.translate(o.dx + m.$1 * h, o.dy + m.$2 * h);
      c.transform(Matrix4(u.$1, u.$2, 0, 0, v.$1, v.$2, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1).storage);
      final light = (.5 + .5 * m.$3 - m.$2 * .35).clamp(0.0, 1.0);
      final r = Rect.fromLTRB(-h, -h, h, h);
      final col = Color.lerp(Color.lerp(k.b, Colors.black, .25)!, Color.lerp(k.a, Colors.white, .15)!, light)!;
      c.drawRRect(RRect.fromRectAndRadius(r.inflate(h * .03), Radius.circular(h * .3)), Paint()..color = Color.lerp(col, k.b, .5)!);
      c.drawRRect(RRect.fromRectAndRadius(r.deflate(h * .03), Radius.circular(h * .36)), Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(col, Colors.white, .3)!, col]).createShader(r));
      if (!(blank && n == 1)) {
        for (final q in _dots[n]!) {
          final d = Offset(q[0] * h * .52, q[1] * h * .52);
          c.drawCircle(d, h * .19, Paint()..color = k.ink);
          c.drawCircle(d.translate(-h * .05, -h * .06), h * .06, Paint()..color = const Color(0x66FFFFFF));
        }
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(DiceP o) => o.ax != ax || o.ay != ay || o.k.id != k.id || o.glow != glow || o.up != up || o.blank != blank;
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

// ------------------------------------------------------------------ the tilted board
/// lays a square of [side] on the table: far edge smaller, near edge as wide as the screen
Matrix4 tiltOf(double side, double angle) {
  final m = Matrix4.identity()
    ..translate(side / 2, side / 2)
    ..multiply(Matrix4.identity()..setEntry(3, 2, .75 / side))
    ..rotateX(-angle)
    ..translate(-side / 2, -side / 2);
  // widest place (the near edge) = side again
  final l = MatrixUtils.transformPoint(m, Offset(0, side)), r = MatrixUtils.transformPoint(m, Offset(side, side));
  final top = MatrixUtils.transformPoint(m, Offset.zero).dy;
  final k = side / (r.dx - l.dx);
  return Matrix4.identity()
    ..scale(k, k)
    ..translate(-l.dx, -top)
    ..multiply(m);
}

double tiltHeight(double side, double angle) => MatrixUtils.transformPoint(tiltOf(side, angle), Offset(side / 2, side)).dy;

/// one piece standing on the board, u/v = 0..1 on the board
class Piece3 {
  const Piece3({required this.id, required this.u, required this.v, required this.colour, required this.skin, this.glow = false, this.onTap, this.small = false});
  final String id;
  final double u, v;
  final Color colour;
  final Skin1 skin;
  final bool glow, small;
  final VoidCallback? onTap;
}

class Board3D extends StatelessWidget {
  const Board3D({super.key, required this.side, required this.board, required this.pieces, required this.frame, this.angle = .82, this.flat = false, this.cells = 15, this.pulse, this.hop = const {}});
  final double side; // width on the screen
  final CustomPainter board;
  final List<Piece3> pieces;
  final Color frame;
  final double angle, cells;
  final bool flat;
  final Animation<double>? pulse;
  final Map<String, double> hop; // how high a piece jumps right now (in cells)

  static double heightOf(double side, {double angle = .82, bool flat = false}) => flat ? side : tiltHeight(side, angle) + side * .055;

  @override
  Widget build(BuildContext context) {
    final m = flat ? Matrix4.identity() : tiltOf(side, angle);
    final edge = side * .026, inner = side - edge * 2;
    Offset at(double u, double v) => MatrixUtils.transformPoint(m, Offset(edge + u * inner, edge + v * inner));
    final list = [...pieces]..sort((a, b) => a.v.compareTo(b.v));
    final u = inner / cells;
    return SizedBox(
      width: side,
      height: heightOf(side, angle: angle, flat: flat),
      child: Stack(clipBehavior: Clip.none, children: [
        if (!flat) Positioned.fill(child: CustomPaint(painter: _SideP(m, side, frame))),
        Positioned(
          left: 0,
          top: 0,
          width: side,
          height: side,
          child: Transform(
            transform: m,
            child: RepaintBoundary(
              child: BoardFrame(color: frame, w: edge, child: SizedBox(width: inner, height: inner, child: CustomPaint(painter: board))),
            ),
          ),
        ),
        for (final p in list)
          () {
            final o = at(p.u, p.v);
            // nearer = bigger
            final l = at(p.u - .5 / cells, p.v), r = at(p.u + .5 / cells, p.v);
            final w = (r.dx - l.dx) * (p.small ? 1.12 : 1.42);
            final h = (hop[p.id] ?? 0) * u;
            return AnimatedPositioned(
              key: ValueKey(p.id),
              duration: const Duration(milliseconds: 150),
              left: o.dx - w / 2,
              top: o.dy - w * (flat ? .56 : .86) - h,
              width: w,
              height: w,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: p.onTap,
                child: pulse == null || !p.glow
                    ? TokenView(p.colour, p.skin, size: w)
                    : AnimatedBuilder(animation: pulse!, builder: (_, __) => Transform.translate(offset: Offset(0, -w * .14 * pulse!.value), child: TokenView(p.colour, p.skin, size: w, glow: true, t: pulse!.value))),
              ),
            );
          }(),
      ]),
    );
  }
}

/// thick side of the board and its shadow
class _SideP extends CustomPainter {
  _SideP(this.m, this.s, this.c0);
  final Matrix4 m;
  final double s;
  final Color c0;
  @override
  void paint(Canvas c, Size z) {
    final a = MatrixUtils.transformPoint(m, Offset(0, s * .97)), b = MatrixUtils.transformPoint(m, Offset(s, s * .97)), tl = MatrixUtils.transformPoint(m, Offset.zero), tr = MatrixUtils.transformPoint(m, Offset(s, 0));
    final d = s * .05;
    c.drawPath(Path()..addPolygon([tl, tr, b.translate(s * .02, d * 2), a.translate(-s * .02, d * 2)], true), Paint()..color = const Color(0x88000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .03));
    final p = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(a.dx + 1, a.dy - s * .02, b.dx - 1, a.dy + d + s * .012), Radius.circular(s * .035)));
    c.drawPath(p, Paint()..shader = LinearGradient(colors: [Color.lerp(c0, Colors.black, .5)!, Color.lerp(c0, Colors.black, .15)!, Color.lerp(c0, Colors.black, .55)!]).createShader(p.getBounds()));
    c.drawLine(Offset(a.dx + s * .03, a.dy + d + s * .004), Offset(b.dx - s * .03, a.dy + d + s * .004), Paint()..strokeWidth = 1.6..color = const Color(0xAAFFD98A));
  }

  @override
  bool shouldRepaint(_SideP o) => o.s != s || o.c0 != c0;
}

/// turns a ludo point so that my own colour is in front of me (bottom left)
Offset turnLudo(Offset p, int turns) {
  var q = p;
  for (var i = 0; i < turns; i++) {
    q = Offset(15 - q.dy, q.dx);
  }
  return q;
}

class TurnedP extends CustomPainter {
  TurnedP(this.inner, this.turns);
  final CustomPainter inner;
  final int turns;
  @override
  void paint(Canvas c, Size z) {
    c.save();
    c.translate(z.width / 2, z.height / 2);
    c.rotate(turns * pi / 2);
    c.translate(-z.width / 2, -z.height / 2);
    inner.paint(c, z);
    c.restore();
  }

  @override
  bool shouldRepaint(TurnedP o) => o.turns != turns || o.inner.shouldRepaint(inner);
}
