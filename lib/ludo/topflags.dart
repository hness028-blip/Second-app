// AFFI Ludo, page of the voice rooms: Game / CP / Family hang as cloth flags on a golden rod (owner 27 Dec).
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../cloud.dart';
import '../ui.dart' show Avatar;
import 'art.dart';

class TopFlags extends StatefulWidget {
  const TopFlags({super.key});
  @override
  State<TopFlags> createState() => _TopFlagsState();
}

typedef _F = ({String board, String title, String pic, double ratio, Color a, Color b, Color gem, List<List<double>> holes});

class _TopFlagsState extends State<TopFlags> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200))..repeat();

  static const List<_F> flags = [
    (board: 'game', title: 'Game', pic: 'tf_game', ratio: 416 / 331, a: Color(0xFFE0202C), b: Color(0xFF7E0512), gem: Color(0xFF2FE07A), holes: [[.496, .434, .303], [.27, .586, .181], [.728, .583, .175]]),
    (board: 'cp2', title: 'CP', pic: 'tf_cp', ratio: 420 / 330, a: Color(0xFF8E2BC9), b: Color(0xFF3E0A6E), gem: Color(0xFFFF5BB8), holes: [[.32, .477, .243], [.676, .479, .241]]),
    (board: 'family', title: 'Family', pic: 'tf_family', ratio: 383 / 351, a: Color(0xFF2463E8), b: Color(0xFF0A1F7A), gem: Color(0xFFFF4B4B), holes: [[.499, .412, .299], [.364, .749, .171], [.632, .749, .174]]),
  ];

  late final streams = [for (final f in flags) Cloud.user == null ? null : Cloud.db.collection('tops').doc(f.board).snapshots()];

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget _flag(int n, double w) {
    final f = flags[n], h = w * .98;
    // the picture stands on the cloth, wings nearly to the edges
    final pw = w * (f.board == 'family' ? .76 : .9), ph = pw / f.ratio;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: streams[n],
      builder: (_, snap) {
        final u = (snap.data?.data()?['u'] as Map?) ?? {};
        final list = [for (final e in u.values) Map<String, dynamic>.from(e as Map)]..sort((x, y) => ((y['v'] as num?) ?? 0).compareTo((x['v'] as num?) ?? 0));
        (String, String) who(int i) {
          if (f.board != 'cp2') return i < list.length ? ('${list[i]['name'] ?? ''}', '${list[i]['pic'] ?? ''}') : ('', '');
          if (list.isEmpty) return ('', '');
          final names = '${list[0]['name'] ?? ''}'.split(' & ');
          return (i < names.length ? names[i] : '', '${list[0][i == 0 ? 'pic' : 'pic2'] ?? ''}');
        }

        return SizedBox(
          width: w,
          height: h,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _ClothFlagP(f.a, f.b, f.gem, a, n * .12)))),
            Positioned(left: 0, right: 0, top: h * .125, child: Center(child: GT(f.title, size: w * .15))),
            Positioned(
              left: (w - pw) / 2,
              top: h * .27 + (f.board == 'family' ? -h * .005 : h * .01),
              width: pw,
              height: ph,
              child: Stack(children: [
                for (var i = 0; i < f.holes.length; i++)
                  () {
                    final o = f.holes[i], d = pw * o[2];
                    final (name, pic) = who(i);
                    return Positioned(
                      left: pw * o[0] - d / 2,
                      top: ph * o[1] - d / 2,
                      width: d,
                      height: d,
                      child: ClipOval(
                        child: name.isEmpty && pic.isEmpty
                            // nobody there yet
                            ? DecoratedBox(decoration: const BoxDecoration(gradient: RadialGradient(colors: [Color(0xFF4A3A78), Color(0xFF170E33)])), child: Icon(Icons.person_rounded, color: const Color(0x66FFE9A8), size: d * .7))
                            : Avatar(name.isEmpty ? '?' : name, pic: pic, size: d, ring: false),
                      ),
                    );
                  }(),
                Positioned.fill(child: IgnorePointer(child: Image.asset('assets/ludo/${f.pic}.webp', fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium))),
              ]),
            ),
          ]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: LayoutBuilder(builder: (_, box) {
          final w = min((box.maxWidth - 12) / 3, 190.0);
          return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < 3; i++) _flag(i, w)]);
        }),
      );
}

/// cloth with a pointed lower edge, gold hem, rod with knobs, a jewel in the middle and tassels at the sides
class _ClothFlagP extends CustomPainter {
  _ClothFlagP(this.a, this.b, this.gem, this.t, this.shift) : super(repaint: t);
  final Color a, b, gem;
  final Animation<double> t;
  final double shift;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, l = w * .045, r = w - l, top = h * .075, low = h * .87;
    const gold = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF6C2), Color(0xFFF2B632), Color(0xFF9A5A0C), Color(0xFFFFD766)], stops: [0, .4, .8, 1]);
    final cloth = Path()
      ..moveTo(l, top)
      ..lineTo(r, top)
      ..lineTo(r, low)
      ..quadraticBezierTo(w * .72, low + h * .015, w * .5, h * .985)
      ..quadraticBezierTo(w * .28, low + h * .015, l, low)
      ..close();
    final box = Offset.zero & z;
    c.drawPath(cloth.shift(Offset(0, h * .025)), Paint()..color = const Color(0x55000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .03));
    c.drawPath(cloth, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, Color.lerp(a, b, .55)!, b]).createShader(box));
    c.save();
    c.clipPath(cloth);
    // folds of the cloth
    for (var i = 0; i < 6; i++) {
      final x = l + (r - l) * (i + .5) / 6 + sin((t.value + shift) * 2 * pi + i) * w * .008;
      c.drawRect(Rect.fromCenter(center: Offset(x, h / 2), width: w * .1, height: h), Paint()..shader = LinearGradient(colors: [const Color(0x00000000), i.isEven ? const Color(0x22FFFFFF) : const Color(0x2A000000), const Color(0x00000000)]).createShader(Rect.fromCenter(center: Offset(x, h / 2), width: w * .1, height: h)));
    }
    // glow behind the picture
    c.drawCircle(Offset(w / 2, h * .55), w * .5, Paint()..shader = RadialGradient(colors: [const Color(0x77FFD76A), const Color(0x00FFD76A)]).createShader(Rect.fromCircle(center: Offset(w / 2, h * .55), radius: w * .5)));
    // a light runs over it
    final p = ((t.value + shift) % 1) * 2.6 - .6;
    c.drawRect(box, Paint()..shader = LinearGradient(begin: const Alignment(-1, -.4), end: const Alignment(1, .4), colors: const [Color(0x00FFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF)], stops: [(p - .12).clamp(0.0, 1.0), p.clamp(0.0, 1.0), (p + .12).clamp(0.0, 1.0)]).createShader(box));
    c.restore();
    // hem: gold outside, thin line inside
    c.drawPath(cloth, Paint()..style = PaintingStyle.stroke..strokeWidth = w * .032..strokeJoin = StrokeJoin.round..shader = gold.createShader(box));
    c.save();
    c.translate(w * .5, h * .5);
    c.scale(.9, .9);
    c.translate(-w * .5, -h * .5);
    c.drawPath(cloth, Paint()..style = PaintingStyle.stroke..strokeWidth = w * .008..color = const Color(0x88FFE08A));
    c.restore();
    // tassels
    for (final x in [l, r]) {
      final y = low - h * .01, tw = w * .05;
      c.drawCircle(Offset(x, y), tw * .55, Paint()..shader = gold.createShader(Rect.fromCircle(center: Offset(x, y), radius: tw * .55)));
      final q = Path()
        ..moveTo(x - tw * .3, y + tw * .4)
        ..lineTo(x + tw * .3, y + tw * .4)
        ..lineTo(x + tw * .6, y + h * .1)
        ..lineTo(x - tw * .6, y + h * .1)
        ..close();
      c.drawPath(q, Paint()..shader = gold.createShader(q.getBounds()));
      for (final d in [-.2, .1]) {
        c.drawLine(Offset(x + tw * d, y + tw * .5), Offset(x + tw * d * 1.9, y + h * .1), Paint()..strokeWidth = .8..color = const Color(0x997A4308));
      }
    }
    // the rod
    final rod = RRect.fromRectAndRadius(Rect.fromLTRB(w * .015, h * .045, w * .985, h * .105), Radius.circular(h * .03));
    c.drawRRect(rod.shift(Offset(0, h * .018)), Paint()..color = const Color(0x66000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .012));
    c.drawRRect(rod, Paint()..shader = gold.createShader(rod.outerRect));
    for (final x in [w * .025, w * .975]) {
      final o = Rect.fromCircle(center: Offset(x, h * .075), radius: w * .042);
      c.drawOval(o, Paint()..shader = const RadialGradient(center: Alignment(-.4, -.5), colors: [Color(0xFFFFFBE0), Color(0xFFF2B632), Color(0xFF8A4C06)]).createShader(o));
    }
    // leaves and the jewel
    for (final s in [-1.0, 1.0]) {
      final q = Path()
        ..moveTo(w * .5, h * .03)
        ..quadraticBezierTo(w * (.5 + s * .1), h * -.03, w * (.5 + s * .24), h * .045)
        ..quadraticBezierTo(w * (.5 + s * .12), h * .05, w * .5, h * .11)
        ..close();
      c.drawPath(q, Paint()..shader = gold.createShader(q.getBounds()));
      c.drawPath(q, Paint()..style = PaintingStyle.stroke..strokeWidth = .8..color = const Color(0xFF8A4C06));
    }
    final j = Path()
      ..moveTo(w * .5, h * .012)
      ..lineTo(w * .55, h * .07)
      ..lineTo(w * .5, h * .128)
      ..lineTo(w * .45, h * .07)
      ..close();
    c.drawPath(j, Paint()..style = PaintingStyle.stroke..strokeWidth = w * .022..strokeJoin = StrokeJoin.round..color = const Color(0xFFFFE58A));
    c.drawPath(j, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(gem, Colors.white, .75)!, gem, Color.lerp(gem, Colors.black, .45)!]).createShader(j.getBounds()));
  }

  @override
  bool shouldRepaint(_ClothFlagP o) => false;
}
