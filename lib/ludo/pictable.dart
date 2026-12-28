// AFFI Ludo: his own tables (28 Dec). The picture shows the table from the front; this file knows where its field lies,
// so coins, balls and tokens stand on the right place and a finger finds it again.
import 'package:flutter/material.dart';

import 'art.dart' show SnakeBoardP;
import 'skins.dart';

/// a square seen from the front: 0..1 / 0..1 on the field <-> place on the picture (in widths of the picture)
class Quad {
  Quad(this.ratio, List<double> p) {
    final x0 = p[0], y0 = p[1], x1 = p[2], y1 = p[3], x2 = p[4], y2 = p[5], x3 = p[6], y3 = p[7];
    final dx1 = x1 - x2, dx2 = x3 - x2, sx = x0 - x1 + x2 - x3, dy1 = y1 - y2, dy2 = y3 - y2, sy = y0 - y1 + y2 - y3;
    final den = dx1 * dy2 - dx2 * dy1;
    g = (sx * dy2 - dx2 * sy) / den;
    h = (dx1 * sy - sx * dy1) / den;
    a = x1 - x0 + g * x1;
    b = x3 - x0 + h * x3;
    c = x0;
    d = y1 - y0 + g * y1;
    e = y3 - y0 + h * y3;
    f = y0;
  }
  final double ratio; // height of the picture / width
  late final double a, b, c, d, e, f, g, h;

  Offset at(double u, double v) {
    final w = g * u + h * v + 1;
    return Offset((a * u + b * v + c) / w, (d * u + e * v + f) / w);
  }

  Offset back(Offset p) {
    // the 3x3 turned round
    final x = p.dx, y = p.dy;
    final u = (e - f * h) * x + (c * h - b) * y + (b * f - c * e);
    final v = (f * g - d) * x + (a - c * g) * y + (c * d - a * f);
    final w = (d * h - e * g) * x + (b * g - a * h) * y + (a * e - b * d);
    return Offset(u / w, v / w);
  }

  /// how big one unit is there: sideways and towards the player
  Offset size(double u, double v) => Offset((at(u + .01, v).dx - at(u - .01, v).dx) * 50, (at(u, v + .01).dy - at(u, v - .01).dy) * 50);

  /// lays a drawing of [s] x [s] on the field of a picture that is [w] wide
  Matrix4 lay(double s, double w) => Matrix4(a * w / s, d * w / s, 0, g / s, b * w / s, e * w / s, 0, h / s, 0, 0, 1, 0, c * w, f * w, 0, 1);
}

const _ks = 1.14; // snakes a little taller: the squares are easier to read
final _q = <String, Quad>{
  'carrom': Quad(.786, const [.1567, .0346, .8429, .0346, .9673, .705, .0445, .705]),
  'carrom1': Quad(.768, const [.1885, .0252, .8132, .0252, .955, .667, .0518, .667]),
  'pool': Quad(1.238, const [.1951, .0956, .8089, .0956, .8963, 1.079, .1016, 1.079]),
  'snakes0': Quad(.802 * _ks, const [.1392, .0216 * _ks, .832, .0216 * _ks, .9526, .732 * _ks, .0474, .732 * _ks]),
  'snakes1': Quad(.81 * _ks, const [.148, .034 * _ks, .839, .034 * _ks, .947, .756 * _ks, .055, .756 * _ks]),
  'snakes': Quad(.832 * _ks, const [.1439, .0493 * _ks, .8441, .0493 * _ks, .9698, .7525 * _ks, .0342, .7525 * _ks]),
};
Quad tableQuad(String game, int step) => _q['$game$step'] ?? _q[game]!;

Widget tableImage(String game, int step, {double? w, double? h}) =>
    Image.asset('assets/ludo/tb_${game}_$step.webp', width: w, height: h, fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium);

/// a table for the shelf
class TablePic extends StatelessWidget {
  const TablePic(this.shelf, this.skin, this.box, {super.key});
  final String shelf;
  final Skin1 skin;
  final double box;
  @override
  Widget build(BuildContext context) {
    final game = const {'snake': 'snakes', 'cloth': 'pool'}[shelf] ?? shelf;
    final r = game == 'patti' ? 1.228 : tableQuad(game, skin.look).ratio;
    final w = r > 1 ? box / r : box, h = w * r;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(children: [
        tableImage(game, skin.look, w: w, h: h),
        if (game == 'snakes') Positioned(left: 0, top: 0, width: 200, height: 200, child: Transform(transform: tableQuad(game, skin.look).lay(200, w), child: CustomPaint(size: const Size(200, 200), painter: SnakeBoardP(skin)))),
      ]),
    );
  }
}
