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
    (board: 'game', title: 'Game', pic: 'tf_game', ratio: 718 / 653, a: Color(0xFFFF2E3C), b: Color(0xFF9A0616), gem: Color(0xFF2FE07A), holes: [[.5, .5421, .3384], [.1657, .8178, .1797], [.8343, .8178, .1797]]),
    (board: 'cp2', title: 'CP', pic: 'tf_cp', ratio: 864 / 477, a: Color(0xFFB53BF5), b: Color(0xFF560E9C), gem: Color(0xFFFF5BB8), holes: [[.3264, .5618, .2396], [.6736, .5618, .2396]]),
    (board: 'family', title: 'Family', pic: 'tf_family', ratio: 746 / 727, a: Color(0xFF2F80FF), b: Color(0xFF0B2AA8), gem: Color(0xFFFF4B4B), holes: [[.5, .4897, .3257], [.2909, .8281, .189], [.7091, .8281, .189]]),
  ];

  late final streams = [for (final f in flags) Cloud.user == null ? null : Cloud.db.collection('tops').doc(f.board).snapshots()];

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget _flag(int n, double w) {
    final f = flags[n], h = w * 1.05;
    // the picture stands on the cloth, wings nearly to the edges
    final pw = w * const [.74, .87, .67][n], ph = pw / f.ratio;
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
            Positioned(left: 0, right: 0, top: h * .125, child: Center(child: _Shine(a, shift: n * .12, child: GT(f.title, size: w * .165, a: const Color(0xFFFFFBD6), b: const Color(0xFFFFC21F), edge: const Color(0xFF5A2300))))),
            Positioned(
              left: (w - pw) / 2,
              top: h * .6 - ph / 2,
              width: pw,
              height: ph,
              child: Stack(clipBehavior: Clip.none, children: [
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
                Positioned.fill(child: IgnorePointer(child: _Shine(a, shift: n * .12 + .08, child: Image.asset('assets/ludo/${f.pic}.webp', fit: BoxFit.fill, gaplessPlayback: true, filterQuality: FilterQuality.medium)))),
                // places 2 and 3
                if (f.holes.length == 3)
                  for (var i = 1; i < 3; i++)
                    Positioned(
                      left: pw * f.holes[i][0] - w * .045,
                      top: ph * f.holes[i][1] + pw * f.holes[i][2] * .36,
                      child: Container(
                        width: w * .09,
                        height: w * .09,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFB00020), border: Border.all(color: const Color(0xFFFFE58A), width: 1)),
                        child: Text('${i + 1}', style: TextStyle(fontFamily: kFont, color: Colors.white, fontSize: w * .055, height: 1)),
                      ),
                    ),
              ]),
            ),
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _TwinkleP(a, n)))),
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

/// a bright light runs over the gold, again and again
class _Shine extends StatelessWidget {
  const _Shine(this.a, {required this.child, this.shift = 0});
  final Animation<double> a;
  final Widget child;
  final double shift;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        child: child,
        builder: (_, c) {
          final p = ((a.value * 2 + shift) % 1) * 1.8 - .4;
          return ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(
              begin: const Alignment(-1, -.35),
              end: const Alignment(1, .35),
              colors: const [Color(0x00FFFFFF), Color(0xD9FFFFFF), Color(0x00FFFFFF)],
              stops: [(p - .13).clamp(0.0, 1.0), p.clamp(0.0, 1.0), (p + .13).clamp(0.0, 1.0)],
            ).createShader(r),
            child: c,
          );
        },
      );
}

/// stars that come and go on the flag
class _TwinkleP extends CustomPainter {
  _TwinkleP(this.t, this.n) : super(repaint: t);
  final Animation<double> t;
  final int n;
  static const at = [[.5, .06, .11], [.13, .3, .08], [.88, .36, .09], [.3, .56, .07], [.72, .5, .08], [.5, .93, .09], [.04, .07, .08], [.96, .07, .08], [.18, .8, .07], [.83, .78, .07]];
  @override
  void paint(Canvas c, Size z) {
    for (var i = 0; i < at.length; i++) {
      final v = sin(((t.value * 2 + i * .37 + n * .21) % 1) * pi * 2);
      if (v <= 0) continue;
      final o = Offset(z.width * at[i][0], z.height * at[i][1]), s = z.width * at[i][2] * v;
      c.drawCircle(o, s * .55, Paint()..color = const Color(0x88FFF3B0)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .3));
      c.drawPath(starPath(o, s, 4, .14), Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_TwinkleP o) => false;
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
    c.drawPath(cloth, Paint()..style = PaintingStyle.stroke..strokeWidth = w * .05..color = const Color(0xFFFFC83A).withValues(alpha: .35 + .3 * sin((t.value * 2 + shift) * 2 * pi).abs())..maskFilter = MaskFilter.blur(BlurStyle.normal, w * .035));
    c.drawPath(cloth, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, Color.lerp(a, b, .55)!, b]).createShader(box));
    c.save();
    c.clipPath(cloth);
    // folds of the cloth
    for (var i = 0; i < 6; i++) {
      final x = l + (r - l) * (i + .5) / 6 + sin((t.value + shift) * 2 * pi + i) * w * .008;
      c.drawRect(Rect.fromCenter(center: Offset(x, h / 2), width: w * .1, height: h), Paint()..shader = LinearGradient(colors: [const Color(0x00000000), i.isEven ? const Color(0x3DFFFFFF) : const Color(0x24000000), const Color(0x00000000)]).createShader(Rect.fromCenter(center: Offset(x, h / 2), width: w * .1, height: h)));
    }
    // glow behind the picture
    c.drawCircle(Offset(w / 2, h * .55), w * .5, Paint()..shader = RadialGradient(colors: [const Color(0xAAFFE28A), const Color(0x00FFD76A)]).createShader(Rect.fromCircle(center: Offset(w / 2, h * .55), radius: w * .5)));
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
