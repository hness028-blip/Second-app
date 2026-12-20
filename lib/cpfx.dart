import 'flavor.dart';
// CP (couple / brother / sister / best friend) effects: celebration when a CP is made,
// a beating heart between the two pictures, and a CP tag next to the name in chat.
import 'dart:math';

import 'package:flutter/material.dart';

import 'svga.dart';
import 'ui.dart';

/// type -> [main colour, second colour, svga played behind]
const kCpLook = <String, List<Object>>{
  'Couple': [Color(0xFFFF4F8B), Color(0xFFFFB3C7), 'gift_fx_hearts'],
  'Brother': [Color(0xFF3D8BFF), Color(0xFF9CC7FF), 'party_trophy'],
  'Sister': [Color(0xFFC04BE0), Color(0xFFF0B3FF), 'party_bouquet'],
  'Best Friend': [Color(0xFF2FC24A), Color(0xFFB6F5A6), 'party_confetti'],
  'Cousin': [Color(0xFFFFB13D), Color(0xFFFFE0A6), 'party_giftbox'],
  'Relative': [Color(0xFF9B6BFF), Color(0xFFD9C8FF), 'party_lantern'],
};

/// his moving emblem for each CP type between the two mics (Couple / Love = the winged ruby heart)
const kCpArt = <String, String>{
  'Relative': 'cp_relative', // rings and house
  'Best Friend': 'cp_friend', // two stars with a ribbon
  'Brother': 'cp_brother', // shield and swords
  'Sister': 'cp_sister', // butterflies and flower
  'Cousin': 'cp_cousin', // green stars
};

/// sign shown inside the CP heart (Love has the plain heart)
const kCpIcon = <String, IconData>{
  'Best Friend': Icons.handshake_rounded,
  'Brother': Icons.boy_rounded,
  'Sister': Icons.girl_rounded,
  'Cousin': Icons.diversity_3_rounded,
  'Relative': Icons.family_restroom_rounded,
};

List<Object> cpLook(String type) => kCpLook[type] ?? kCpLook['Couple']!;

/// Big CP celebration: both pictures in a glowing heart, hearts flying up, names and the CP type.
void showCpCelebration(BuildContext context, String me, String partner, String type) {
  showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (c) => GestureDetector(
      onTap: () => Navigator.pop(c),
      child: Material(color: Colors.transparent, child: _CpShow(me: me, partner: partner, type: type)),
    ),
  );
}

class _CpShow extends StatefulWidget {
  final String me, partner, type;
  const _CpShow({required this.me, required this.partner, required this.type});
  @override
  State<_CpShow> createState() => _CpShowState();
}

class _CpShowState extends State<_CpShow> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  final rnd = Random(7);
  late final hearts = List.generate(22, (i) => [rnd.nextDouble(), rnd.nextDouble(), 0.5 + rnd.nextDouble()]);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = cpLook(widget.type);
    final c1 = look[0] as Color, c2 = look[1] as Color;
    final w = MediaQuery.of(context).size.width;
    return Stack(alignment: Alignment.center, children: [
      Positioned.fill(child: IgnorePointer(child: SvgaView(look[2] as String))),
      // hearts flying up
      AnimatedBuilder(
        animation: a,
        builder: (_, __) => CustomPaint(size: Size(w, MediaQuery.of(context).size.height), painter: _Hearts(a.value, hearts, c1, c2)),
      ),
      Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final beat = 1 + 0.06 * sin(a.value * 2 * pi * 2).abs();
            return Transform.scale(
              scale: beat,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(80),
                  gradient: SweepGradient(colors: [c1, c2, c1, c2, c1], transform: GradientRotation(a.value * 2 * pi)),
                  boxShadow: [BoxShadow(color: c1.withValues(alpha: 0.6), blurRadius: 30)],
                ),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(70), color: const Color(0xEE1A1024)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Avatar(widget.me, size: 78),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(widget.type == 'Couple' ? Icons.favorite_rounded : Icons.handshake_rounded, color: c1, size: 40),
                    ),
                    Avatar(widget.partner, size: 78),
                  ]),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        ShaderMask(
          shaderCallback: (r) => LinearGradient(colors: [c2, Colors.white, c1]).createShader(r),
          child: Text('${widget.me}  &  ${widget.partner}',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [c1, c2]), borderRadius: BorderRadius.circular(20)),
          child: Text('${widget.type} CP', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
        ),
        const SizedBox(height: 14),
        const Text('Tap anywhere to close', style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
    ]);
  }
}

class _Hearts extends CustomPainter {
  final double t;
  final List<List<double>> h;
  final Color c1, c2;
  _Hearts(this.t, this.h, this.c1, this.c2);
  @override
  void paint(Canvas c, Size s) {
    for (final x in h) {
      final p = (t * x[2] + x[1]) % 1;
      final pos = Offset(s.width * x[0] + 18 * sin((p + x[1]) * 6), s.height * (1 - p));
      final r = 6 + 8 * x[2];
      final col = Color.lerp(c1, c2, x[1])!.withValues(alpha: (1 - p) * 0.9);
      final path = Path()
        ..moveTo(pos.dx, pos.dy + r)
        ..cubicTo(pos.dx - r * 2, pos.dy - r * 0.4, pos.dx - r * 0.6, pos.dy - r * 1.6, pos.dx, pos.dy - r * 0.5)
        ..cubicTo(pos.dx + r * 0.6, pos.dy - r * 1.6, pos.dx + r * 2, pos.dy - r * 0.4, pos.dx, pos.dy + r);
      c.drawPath(path, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(_Hearts o) => true;
}

/// A beating heart (or hands) between two CP pictures, in the CP's colour.
class CpHeart extends StatefulWidget {
  final String type;
  final double size;
  const CpHeart({super.key, required this.type, this.size = 22});
  @override
  State<CpHeart> createState() => _CpHeartState();
}

class _CpHeartState extends State<CpHeart> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = cpLook(widget.type)[0] as Color;
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) => Transform.scale(
        scale: 1 + 0.25 * sin(a.value * pi),
        child: Icon(widget.type == 'Couple' ? Icons.favorite_rounded : Icons.handshake_rounded,
            color: c, size: widget.size, shadows: [Shadow(color: c, blurRadius: 10)]),
      ),
    );
  }
}

/// Small shiny "CP ♥ name" tag for chat / profile.
Widget cpTag(String partner, String type, {double size = 11}) {
  final look = cpLook(type);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: [look[0] as Color, look[1] as Color]),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text('CP ${type == 'Couple' ? '\u2665' : '\u2726'} $partner',
        style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w900)),
  );
}

/// Glowing animated link between two CP partners sitting on the mic: a beating heart-line
/// (heartbeat wave) with a heart in the middle, in the CP type's colours. [pairs] holds the
/// two seat keys and the CP type; the positions are read after layout.
class CpSeatLinks extends StatefulWidget {
  final List<(GlobalKey, GlobalKey, String, int)> pairs; // seat, seat, CP type, CP level
  final GlobalKey area;
  const CpSeatLinks({super.key, required this.pairs, required this.area});
  @override
  State<CpSeatLinks> createState() => _CpSeatLinksState();
}

class _CpSeatLinksState extends State<CpSeatLinks> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Offset? _centre(GlobalKey k) {
    final box = k.currentContext?.findRenderObject() as RenderBox?;
    final area = widget.area.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || area == null || !box.attached || !area.attached) return null;
    final p = box.localToGlobal(Offset(box.size.width / 2, box.size.width * 0.42), ancestor: area);
    return p;
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final lines = <(Offset, Offset, Color, Color, String)>[];
            final hearts = <Widget>[];
            for (final p in widget.pairs) {
              final x = _centre(p.$1), y = _centre(p.$2);
              if (x == null || y == null) continue;
              final look = cpLook(p.$3);
              lines.add((x, y, look[0] as Color, look[1] as Color, p.$3));
              // his moving winged ruby heart between the two mics, bigger as the CP level grows, level under it
              final mid = (x + y) / 2;
              final lv = p.$4;
              // like his reference: a small moving emblem that sits in the gap between the two mics -
              // love = beating heart with an arrow + heartbeat line, friends / family = a glowing winged crest
              final w = 46.0 + 1.6 * lv.clamp(0, 10);
              hearts.add(Positioned(
                left: mid.dx - w * 0.65,
                top: mid.dy - w * 0.45,
                width: w * 1.3,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: w * 1.3,
                    height: w * 0.9,
                    child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                      CustomPaint(size: Size(w * 1.3, w * 0.9), painter: _CpEmblem(p.$3, a.value, cpLvColors(look[0] as Color, lv).$1, cpLvColors(look[1] as Color, lv).$2)),
                      for (var k = 0; k < 4; k++)
                        Transform.translate(
                          offset: Offset(cos(a.value * 2 * pi + k * pi / 2) * w * 0.62, sin(a.value * 2 * pi + k * pi / 2) * w * 0.4),
                          child: Opacity(
                            opacity: 0.4 + 0.6 * sin(a.value * 4 * pi + k).abs(),
                            child: Icon(k.isEven ? Icons.auto_awesome : Icons.favorite_rounded,
                                size: 7 + 2.0 * (k % 2),
                                color: k.isEven ? const Color(0xFFFFE9A8) : (look[1] as Color),
                                shadows: [Shadow(color: look[0] as Color, blurRadius: 5)]),
                          ),
                        ),
                    ]),
                  ),
                  // no 'CP Lv' label here - the CP level already shows in the chat bubble (owner 20 Dec)
                ]),
              ));
            }
            return Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: CustomPaint(painter: _CpLinkPainter(lines, a.value, heart: false))),
              ...hearts,
            ]);
          },
        ),
      );
}

class _CpLinkPainter extends CustomPainter {
  final List<(Offset, Offset, Color, Color, String)> lines;
  final double t;
  final bool heart; // false: his winged heart picture is drawn on top instead
  _CpLinkPainter(this.lines, this.t, {this.heart = true});

  @override
  void paint(Canvas canvas, Size size) {
    for (final l in lines) {
      final a = l.$1, b = l.$2, c1 = l.$3, c2 = l.$4;
      final d = b - a;
      final len = d.distance;
      if (len < 10) continue;
      final dir = d / len;
      final nrm = Offset(-dir.dy, dir.dx);
      // heartbeat wave along the line, the pulse running from one partner to the other
      final path = Path()..moveTo(a.dx, a.dy);
      const steps = 60;
      for (var i = 1; i <= steps; i++) {
        final f = i / steps;
        final dist = (f - t).abs();
        final beat = dist < 0.08 ? sin(dist / 0.08 * pi * 2) * 12 * (1 - dist / 0.08) : sin(f * pi * 6 + t * 2 * pi) * 1.5;
        final p = a + d * f + nrm * beat;
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = c1.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      canvas.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(colors: [c2, Colors.white, c1]).createShader(Rect.fromPoints(a, b))
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2);
      if (!heart) continue;
      // beating heart in the middle with sparkles
      final mid = a + d / 2 - nrm * 2;
      final s = 13 + 3 * sin(t * 2 * pi * 2).abs();
      _heart(canvas, mid, s + 6, Paint()..color = c1.withValues(alpha: 0.6)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      _heart(canvas, mid, s,
          Paint()..shader = RadialGradient(colors: [Colors.white, c2, c1], stops: const [0, 0.35, 1]).createShader(Rect.fromCircle(center: mid, radius: s)));
      // every CP type has its own sign inside the heart: friends = handshake, brother/sister = pair, etc.
      final ic = kCpIcon[l.$5];
      if (ic != null) {
        final tp = TextPainter(
            text: TextSpan(
                text: String.fromCharCode(ic.codePoint),
                style: TextStyle(fontFamily: ic.fontFamily, package: ic.fontPackage, fontSize: s * 1.05, color: Colors.white,
                    shadows: [Shadow(color: c1, blurRadius: 4)])),
            textDirection: TextDirection.ltr)
          ..layout();
        tp.paint(canvas, mid - Offset(tp.width / 2, tp.height / 2 + 1));
      }
      for (var k = 0; k < 4; k++) {
        final ang = t * 2 * pi + k * pi / 2;
        final r = s + 6 + 4 * sin(t * 2 * pi * 3 + k);
        canvas.drawCircle(mid + Offset(cos(ang), sin(ang)) * r, 1.6, Paint()..color = Colors.white.withValues(alpha: 0.9));
      }
    }
  }

  void _heart(Canvas c, Offset o, double s, Paint p) {
    final path = Path()
      ..moveTo(o.dx, o.dy + s * 0.75)
      ..cubicTo(o.dx - s * 1.3, o.dy - s * 0.1, o.dx - s * 0.6, o.dy - s * 1.0, o.dx, o.dy - s * 0.35)
      ..cubicTo(o.dx + s * 0.6, o.dy - s * 1.0, o.dx + s * 1.3, o.dy - s * 0.1, o.dx, o.dy + s * 0.75)
      ..close();
    c.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_CpLinkPainter o) => true;
}


/// CP level from the couple's CP points (gifts they send each other).
const kCpLevelAt = [0, 1000, 20000, 60000, 150000, 400000, 1000000, 3000000, 8000000, 20000000, 50000000];
int cpLevel(int points0) {
  final points = points0 ~/ kCoinX;
  var lv = 1;
  for (var i = 1; i < kCpLevelAt.length; i++) {
    if (points >= kCpLevelAt[i]) lv = i + 1;
  }
  return lv.clamp(1, 10);
}


/// Code-drawn CP emblem between two mics (owner 20 Dec, from his reference video):
/// Couple = beating heart with an arrow through it, a heartbeat line and little hearts rising;
/// every other CP = a glowing shield with two flapping wings and the CP's own sign, in the CP colour.
class _CpEmblem extends CustomPainter {
  final String type;
  final double t;
  final Color c1, c2;
  _CpEmblem(this.type, this.t, this.c1, this.c2);

  Path _heart(Offset o, double r) => Path()
    ..moveTo(o.dx, o.dy + r * 0.9)
    ..cubicTo(o.dx - r * 1.5, o.dy - r * 0.1, o.dx - r * 0.7, o.dy - r * 1.25, o.dx, o.dy - r * 0.45)
    ..cubicTo(o.dx + r * 0.7, o.dy - r * 1.25, o.dx + r * 1.5, o.dy - r * 0.1, o.dx, o.dy + r * 0.9)
    ..close();

  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, s.height * 0.48);
    final r = s.height * 0.36;
    final beat = 1 + 0.12 * pow(sin(t * 2 * pi * 2).abs(), 3);
    // no round glow circle behind it (owner: no circles)
    if (type == 'Couple' || !kCpIcon.containsKey(type)) {
      // heartbeat line across
      final line = Path();
      for (var i = 0; i <= 40; i++) {
        final x = s.width * i / 40;
        final ph = ((i / 40) - t * 2) % 1;
        final spike = (ph > 0.45 && ph < 0.55) ? sin((ph - 0.45) / 0.1 * pi * 2) * r * 0.7 : 0.0;
        final y = o.dy + r * 0.55 - spike;
        i == 0 ? line.moveTo(x, y) : line.lineTo(x, y);
      }
      c.drawPath(line, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = c2.withValues(alpha: 0.9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2));
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(beat);
      c.translate(-o.dx, -o.dy);
      final h = _heart(o, r);
      c.drawPath(h, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [c2, c1, const Color(0xFFB0145A)]).createShader(Rect.fromCircle(center: o, radius: r * 1.3)));
      c.drawPath(h, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = const Color(0xFFFFE9A8));
      // shine
      c.drawCircle(o + Offset(-r * 0.45, -r * 0.35), r * 0.16, Paint()..color = Colors.white.withValues(alpha: 0.75));
      c.restore();
      // arrow through the heart
      final a1 = o + Offset(-r * 1.6, r * 0.7), a2 = o + Offset(r * 1.6, -r * 0.7);
      final ap = Paint()..color = const Color(0xFFFFE9A8)..strokeWidth = 2..strokeCap = StrokeCap.round;
      c.drawLine(a1, a2, ap);
      final dir = (a2 - a1) / (a2 - a1).distance;
      final n = Offset(-dir.dy, dir.dx);
      c.drawPath(Path()..moveTo(a2.dx, a2.dy)..lineTo((a2 - dir * 7 + n * 4).dx, (a2 - dir * 7 + n * 4).dy)
        ..lineTo((a2 - dir * 7 - n * 4).dx, (a2 - dir * 7 - n * 4).dy)..close(), Paint()..color = const Color(0xFFFFE9A8));
      c.drawLine(a1, a1 + dir * 6 + n * 4, ap);
      c.drawLine(a1, a1 + dir * 6 - n * 4, ap);
      // little hearts rising
      for (var k = 0; k < 2; k++) {
        final ph = (t * 1.5 + k * 0.5) % 1;
        final hp = o + Offset((k == 0 ? -1 : 1) * r * 1.1, -ph * r * 1.6);
        c.drawPath(_heart(hp, r * 0.22), Paint()..color = c2.withValues(alpha: 1 - ph));
      }
    } else {
      // winged crest
      final flap = sin(t * 2 * pi * 1.5) * 0.12;
      for (final side in [-1.0, 1.0]) {
        for (var f = 0; f < 3; f++) {
          c.save();
          c.translate(o.dx + side * r * 0.55, o.dy - r * 0.1);
          c.rotate(side * (-0.35 - f * 0.32 - flap));
          final len = r * (1.25 - f * 0.22);
          final rect = Rect.fromLTWH(side > 0 ? 0 : -len, -r * 0.16, len, r * 0.32);
          c.drawOval(rect, Paint()..shader = LinearGradient(colors: side > 0 ? [c1, c2] : [c2, c1]).createShader(rect));
          c.restore();
        }
      }
      final sh = Path()
        ..moveTo(o.dx - r * 0.6, o.dy - r * 0.75)
        ..lineTo(o.dx + r * 0.6, o.dy - r * 0.75)
        ..lineTo(o.dx + r * 0.6, o.dy + r * 0.1)
        ..quadraticBezierTo(o.dx + r * 0.55, o.dy + r * 0.7, o.dx, o.dy + r * 0.95)
        ..quadraticBezierTo(o.dx - r * 0.55, o.dy + r * 0.7, o.dx - r * 0.6, o.dy + r * 0.1)
        ..close();
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(beat * 0.96);
      c.translate(-o.dx, -o.dy);
      c.drawPath(sh, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [c2, c1, c1.withValues(alpha: 0.8)]).createShader(Rect.fromCircle(center: o, radius: r)));
      c.drawPath(sh, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = const Color(0xFFFFE9A8));
      final ic = kCpIcon[type]!;
      final tp = TextPainter(
        text: TextSpan(text: String.fromCharCode(ic.codePoint),
            style: TextStyle(fontFamily: ic.fontFamily, package: ic.fontPackage, fontSize: r * 0.9, color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, o - Offset(tp.width / 2, tp.height / 2 + r * 0.05));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_CpEmblem o) => true;
}


/// CP colours get richer as the CP level goes up (owner 20 Dec):
/// Lv1-3 the CP's own colour, Lv4-6 warmer with gold, Lv7-9 royal purple-gold, Lv10 shining diamond-gold.
(Color, Color) cpLvColors(Color base, int lv) {
  if (lv >= 10) return (const Color(0xFFFFD45E), const Color(0xFFFFFFFF));
  if (lv >= 7) return (Color.lerp(base, const Color(0xFF9B30FF), 0.45)!, const Color(0xFFFFE08A));
  if (lv >= 4) return (Color.lerp(base, const Color(0xFFFFB300), 0.25)!, Color.lerp(base, const Color(0xFFFFF3C4), 0.6)!);
  return (base, Color.lerp(base, Colors.white, 0.55)!);
}
