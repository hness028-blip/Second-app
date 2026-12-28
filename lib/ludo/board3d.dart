// AFFI Ludo: the 3D look of his logo - a tilted thick board, standing pawns and a dice that really turns over.
import 'dart:math';

import 'package:flutter/material.dart';

import 'art.dart';
import 'frames.dart';
import 'pictable.dart';
import 'skins.dart';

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
  const Board3D({super.key, required this.side, required this.board, required this.pieces, required this.frame, this.angle = .82, this.flat = false, this.cells = 15, this.step, this.game, this.pulse, this.hop = const {}});
  final double side; // width on the screen
  final CustomPainter board;
  final List<Piece3> pieces;
  final Color frame;
  final double angle, cells;
  final bool flat;
  final String? game; // lies on the table picture of this game
  final int? step; // a table with its own frame
  final Animation<double>? pulse;
  final Map<String, double> hop; // how high a piece jumps right now (in cells)

  static double heightOf(double side, {double angle = .82, bool flat = false}) => flat ? side : tiltHeight(side, angle) + side * .055;

  @override
  Widget build(BuildContext context) {
    if (game != null) return _onPicture();
    final m = flat ? Matrix4.identity() : tiltOf(side, angle);
    final edge = side * (step == null ? .026 : .042), inner = side - edge * 2;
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
              child: step == null
                  ? BoardFrame(color: frame, w: edge, child: SizedBox(width: inner, height: inner, child: CustomPaint(painter: board)))
                  : CustomPaint(painter: FrameP(step!, edge), child: Padding(padding: EdgeInsets.all(edge), child: CustomPaint(painter: board))),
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
              top: o.dy - w * (flat || angle < .05 ? .62 : .86) - h,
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

extension on Board3D {
  Widget _onPicture() {
    final q = tableQuad(game!, step ?? 0), list = [...pieces]..sort((a, b) => a.v.compareTo(b.v));
    return SizedBox(
      width: side,
      height: side * q.ratio,
      child: Stack(clipBehavior: Clip.none, children: [
        tableImage(game!, step ?? 0, w: side, h: side * q.ratio),
        Positioned(left: 0, top: 0, width: side, height: side, child: Transform(transform: q.lay(side, side), child: RepaintBoundary(child: CustomPaint(size: Size(side, side), painter: board)))),
        for (final p in list)
          () {
            final o = q.at(p.u, p.v) * side, z = q.size(p.u.clamp(0.0, 1.0), p.v.clamp(0.0, 1.0)), w = z.dx * side / cells * (p.small ? .98 : 1.2);
            final h = (hop[p.id] ?? 0) * z.dx * side / cells;
            return AnimatedPositioned(
              key: ValueKey(p.id),
              duration: const Duration(milliseconds: 150),
              left: o.dx - w / 2,
              top: o.dy - w * .66 - h,
              width: w,
              height: w,
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: p.onTap, child: TokenView(p.colour, p.skin, size: w, glow: p.glow)),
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
