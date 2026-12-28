// Real 2D gift animations, drawn in code (no picture flipping):
// each gift has its own scene - blooming rose, rising hearts, rocket flight,
// coin rain, fireworks, dolphin jump, lion roar waves ... - plus animated frames.
import 'dart:math';

import 'package:flutter/material.dart';

import 'ui.dart';
import 'lightloop.dart';

/// Which scene a gift plays.
String giftStyle(Gift g) {
  final p = g.pic;
  if (p.contains('rose')) return 'rose';
  if (p.contains('heart') || p.contains('teddy')) return 'hearts';
  if (p.contains('star')) return 'stars';
  if (p.contains('kiss')) return 'kiss';
  if (p.contains('diamond')) return 'diamond';
  if (p.contains('crown')) return 'crown';
  if (p.contains('rocket')) return 'rocket';
  if (p.contains('tree') || p.contains('treasure')) return 'coins';
  if (p.contains('slide') || p.contains('castle')) return 'fireworks';
  if (p.contains('dolphin')) return 'dolphin';
  if (p.contains('lion')) return 'roar';
  if (p.contains('kitten')) return 'hop';
  if (p.contains('ring')) return 'ring';
  if (p.contains('car')) return 'drive';
  if (p.contains('cake')) return 'party';
  if (p.contains('clover') || p.contains('lucky')) return 'lucky';
  return 'burst';
}

/// Where the gift picture is and how it moves at time t (0..1) for each scene.
class SpritePose {
  final Offset off; // from the centre, in px
  final double scale;
  final double angle;
  final double opacity;
  const SpritePose(this.off, this.scale, this.angle, this.opacity);
}

double _seg(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);

SpritePose spritePose(String style, double t, Size s) {
  final inP = Curves.easeOutBack.transform(_seg(t, 0, 0.22));
  final out = _seg(t, 0.85, 1.0);
  final fade = 1 - out;
  final breathe = 1 + sin(t * pi * 8) * 0.03;
  switch (style) {
    case 'rocket':
      // flies from bottom-left, curves up and out the top-right
      final k = Curves.easeIn.transform(_seg(t, 0.05, 0.9));
      final x = -s.width * 0.45 + k * s.width * 0.95;
      final y = s.height * 0.4 - k * k * s.height * 1.0;
      final dx = s.width * 0.95, dy = -2 * k * s.height * 1.0 - 0.001;
      return SpritePose(Offset(x, y), 0.9, atan2(dy, dx) + pi / 2, 1 - _seg(t, 0.9, 1));
    case 'drive':
      final k = _seg(t, 0.05, 0.95);
      final x = -s.width * 0.7 + Curves.easeInOut.transform(k) * s.width * 1.4;
      return SpritePose(Offset(x, s.height * 0.12 + sin(t * pi * 20) * 2), 0.95, 0, 1);
    case 'dolphin':
      // jumps out of water in an arc, twice
      final k = (t * 2) % 1.0;
      final x = -s.width * 0.3 + k * s.width * 0.6;
      final y = s.height * 0.22 - sin(k * pi) * s.height * 0.45;
      return SpritePose(Offset(x, y), 0.9, -cos(k * pi) * 0.9, fade);
    case 'hop':
      final h = (sin(t * pi * 6)).abs();
      return SpritePose(Offset(0, s.height * 0.15 - h * s.height * 0.22), inP * (1 + (1 - h) * 0.08), 0, fade);
    case 'roar':
      final shake = t > 0.25 && t < 0.6 ? sin(t * 140) * 6 : 0.0;
      final punch = t > 0.25 && t < 0.35 ? 1.18 : 1.0;
      return SpritePose(Offset(shake, 0), inP * punch, 0, fade);
    case 'crown':
      // drops from the top and lands with a bounce
      final k = Curves.bounceOut.transform(_seg(t, 0, 0.4));
      return SpritePose(Offset(0, -s.height * 0.6 * (1 - k)), breathe, sin(t * pi * 4) * 0.05, fade);
    case 'diamond':
      return SpritePose(Offset(0, sin(t * pi * 3) * 8), inP * breathe, sin(t * pi * 2) * 0.12, fade);
    case 'rose':
      // grows up from below while the bloom opens
      final g = Curves.easeOutCubic.transform(_seg(t, 0, 0.35));
      return SpritePose(Offset(0, (1 - g) * s.height * 0.3), 0.4 + g * 0.6, sin(t * pi * 2) * 0.06, fade);
    case 'lucky':
      final wob = t < 0.35 ? sin(t * 90) * 0.18 : 0.0;
      final pop = t > 0.35 && t < 0.45 ? 1.25 : 1.0;
      return SpritePose(Offset.zero, inP * pop, wob, fade);
    default:
      return SpritePose(Offset(0, (1 - inP) * 120), inP * breathe, sin(t * pi * 2) * 0.05, fade);
  }
}

/// Everything around the gift picture: particles, light, water, fire, coins ...
class GiftScenePainter extends CustomPainter {
  final String style;
  final double t;
  final Color accent;
  final List<List<double>> r; // fixed random numbers for this play
  GiftScenePainter(this.style, this.t, this.accent, this.r);

  static List<List<double>> seeds(int n) {
    final x = Random();
    return List.generate(n, (_) => [x.nextDouble(), x.nextDouble(), x.nextDouble(), x.nextDouble()]);
  }

  Path _heart(Offset c, double s) {
    final p = Path();
    p.moveTo(c.dx, c.dy + s * 0.35);
    p.cubicTo(c.dx - s * 0.9, c.dy - s * 0.25, c.dx - s * 0.35, c.dy - s * 0.9, c.dx, c.dy - s * 0.35);
    p.cubicTo(c.dx + s * 0.35, c.dy - s * 0.9, c.dx + s * 0.9, c.dy - s * 0.25, c.dx, c.dy + s * 0.35);
    return p;
  }

  Path _star(Offset c, double r1, double r2, double rot) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r1 : r2;
      final a = rot + i * pi / 5 - pi / 2;
      final o = c + Offset(cos(a) * rr, sin(a) * rr);
      if (i == 0) {
        p.moveTo(o.dx, o.dy);
      } else {
        p.lineTo(o.dx, o.dy);
      }
    }
    return p..close();
  }

  void _glow(Canvas c, Offset ctr, double rad, Color col, double a) {
    c.drawCircle(
        ctr,
        rad,
        Paint()
          ..shader = RadialGradient(colors: [col.withValues(alpha: a), Colors.transparent])
              .createShader(Rect.fromCircle(center: ctr, radius: rad)));
  }

  void _rays(Canvas c, Offset ctr, double len, Color col, double a, double rot) {
    final p = Paint()..color = col.withValues(alpha: a);
    for (var i = 0; i < 12; i++) {
      final ang = rot + i * pi / 6;
      final path = Path()
        ..moveTo(ctr.dx, ctr.dy)
        ..lineTo(ctr.dx + cos(ang - 0.06) * len, ctr.dy + sin(ang - 0.06) * len)
        ..lineTo(ctr.dx + cos(ang + 0.06) * len, ctr.dy + sin(ang + 0.06) * len)
        ..close();
      c.drawPath(path, p);
    }
  }

  void _confetti(Canvas c, Size s, double k, List<Color> cols) {
    for (var i = 0; i < r.length; i++) {
      final q = r[i];
      final x = q[0] * s.width;
      final y = -20 + ((k * (0.6 + q[1]) + q[2]) % 1.2) * s.height;
      final p = Paint()..color = cols[i % cols.length].withValues(alpha: 0.9);
      c.save();
      c.translate(x + sin(k * 10 + i) * 12, y);
      c.rotate(k * 12 * (q[3] - 0.5));
      c.drawRect(const Rect.fromLTWH(-4, -2, 8, 4), p);
      c.restore();
    }
  }

  void _burst(Canvas c, Offset ctr, double k, double maxR, List<Color> cols, {int n = 28}) {
    for (var i = 0; i < n && i < r.length; i++) {
      final q = r[i];
      final a = i * 2 * pi / n + q[0] * 0.3;
      final d = Curves.easeOutCubic.transform(k) * maxR * (0.7 + q[1] * 0.3);
      final o = ctr + Offset(cos(a) * d, sin(a) * d + k * k * 30);
      c.drawCircle(o, 2.5 * (1 - k) + 1, Paint()..color = cols[i % cols.length].withValues(alpha: 1 - k));
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final ctr = Offset(s.width / 2, s.height / 2);
    final fade = 1 - _seg(t, 0.85, 1);
    switch (style) {
      case 'rose':
        _glow(c, ctr, s.width * 0.45, const Color(0xFFFF4D6D), 0.35 * fade);
        // petals drifting down
        for (var i = 0; i < r.length; i++) {
          final q = r[i];
          final y = ((t * (0.5 + q[1] * 0.6) + q[2]) % 1.0) * s.height;
          final x = q[0] * s.width + sin(t * 8 + i) * 18;
          c.save();
          c.translate(x, y);
          c.rotate(t * 6 + i);
          c.drawOval(const Rect.fromLTWH(-7, -4, 14, 8),
              Paint()..color = Color.lerp(const Color(0xFFFF3D6E), const Color(0xFFFF9EB5), q[3])!.withValues(alpha: 0.85 * fade));
          c.restore();
        }
        break;
      case 'hearts':
        _glow(c, ctr, s.width * 0.4, kPink, 0.3 * fade);
        for (var i = 0; i < r.length; i++) {
          final q = r[i];
          final k = ((t * (0.7 + q[1]) + q[2]) % 1.0);
          final x = q[0] * s.width + sin(k * 10 + i) * 20;
          final y = s.height * (1.05 - k * 1.1);
          final sz = 8 + q[3] * 14;
          c.drawPath(_heart(Offset(x, y), sz),
              Paint()..color = Color.lerp(kPink, const Color(0xFFFF8AD8), q[3])!.withValues(alpha: (1 - k) * fade));
        }
        break;
      case 'stars':
        _rays(c, ctr, s.width * 0.5, kGold, 0.12 * fade, t * 2);
        for (var i = 0; i < r.length; i++) {
          final q = r[i];
          final k = ((t * 1.3 + q[2]) % 1.0);
          final x = (q[0] - 0.2 + k * 0.6) * s.width;
          final y = (q[1] * 0.6 + k * 0.4) * s.height;
          c.drawLine(Offset(x, y), Offset(x - 30, y - 18),
              Paint()
                ..strokeWidth = 2
                ..color = Colors.white.withValues(alpha: (1 - k) * 0.6 * fade));
          c.drawPath(_star(Offset(x, y), 7 + q[3] * 6, 3, t * 5),
              Paint()..color = kGold.withValues(alpha: (1 - k) * fade));
        }
        break;
      case 'kiss':
        _glow(c, ctr, s.width * 0.42, const Color(0xFFFF2E63), 0.35 * fade);
        for (var i = 0; i < 6; i++) {
          final k = _seg(t, i * 0.1, i * 0.1 + 0.5);
          if (k <= 0 || k >= 1) continue;
          final a = i * pi / 3;
          final o = ctr + Offset(cos(a), sin(a)) * (40 + k * s.width * 0.35);
          c.drawPath(_heart(o, 10 + k * 8), Paint()..color = kPink.withValues(alpha: 1 - k));
        }
        break;
      case 'diamond':
        _rays(c, ctr, s.width * 0.55, const Color(0xFF7FE8FF), 0.18 * fade, t * 1.5);
        _glow(c, ctr, s.width * 0.35, const Color(0xFF7FE8FF), 0.45 * fade);
        for (var i = 0; i < 10; i++) {
          final q = r[i];
          final tw = (sin(t * 12 + i * 2) + 1) / 2;
          final o = Offset(q[0] * s.width, q[1] * s.height);
          c.drawPath(_star(o, 6 * tw + 2, 1.5, 0), Paint()..color = Colors.white.withValues(alpha: tw * fade));
        }
        break;
      case 'crown':
        _rays(c, ctr, s.width * 0.6, kGold, 0.15 * fade, -t);
        if (t > 0.3) _burst(c, ctr + const Offset(0, 30), _seg(t, 0.3, 0.8), s.width * 0.45, [kGold, Colors.white]);
        break;
      case 'rocket':
        // flame + smoke trail behind the rocket path
        for (var i = 0; i < 40; i++) {
          final tt = t - i * 0.012;
          if (tt < 0.05) break;
          final pose = spritePose('rocket', tt, s);
          final o = ctr + pose.off + Offset(sin(i * 1.7) * 4, 30);
          final k = i / 40;
          c.drawCircle(o, 6 + k * 16,
              Paint()..color = Color.lerp(const Color(0xFFFFE08A), const Color(0x55888888), k)!.withValues(alpha: (1 - k) * 0.8));
        }
        if (t > 0.85) _burst(c, Offset(s.width * 0.9, s.height * 0.1), _seg(t, 0.85, 1), 80, [kGold, kPink, Colors.white]);
        break;
      case 'coins':
        _glow(c, ctr, s.width * 0.4, kGold, 0.25 * fade);
        for (var i = 0; i < r.length; i++) {
          final q = r[i];
          final k = ((t * (0.8 + q[1] * 0.7) + q[2]) % 1.0);
          final x = q[0] * s.width;
          final y = -20 + k * (s.height + 40);
          final w = 14 * (cos(t * 18 + i)).abs() + 2; // spinning coin
          final rect = Rect.fromCenter(center: Offset(x, y), width: w, height: 14);
          c.drawOval(rect, Paint()..color = kGold.withValues(alpha: fade));
          c.drawOval(rect.deflate(3), Paint()..color = const Color(0xFFFFE08A).withValues(alpha: fade));
        }
        break;
      case 'fireworks':
        for (var j = 0; j < 4; j++) {
          final start = j * 0.18;
          final k = _seg(t, start, start + 0.45);
          if (k <= 0 || k >= 1) continue;
          final o = Offset(s.width * (0.2 + 0.2 * j), s.height * (0.2 + 0.1 * (j % 2)));
          _burst(c, o, k, 90, [
            [kGold, Colors.white],
            [kPink, const Color(0xFFFF8AD8)],
            [const Color(0xFF7FE8FF), Colors.white],
            [const Color(0xFF9B6BFF), kGold]
          ][j]);
        }
        break;
      case 'dolphin':
        // water line and splash drops
        final wave = Path()..moveTo(0, s.height * 0.75);
        for (var x = 0.0; x <= s.width; x += 8) {
          wave.lineTo(x, s.height * 0.75 + sin(x / 22 + t * 12) * 6);
        }
        wave
          ..lineTo(s.width, s.height)
          ..lineTo(0, s.height)
          ..close();
        c.drawPath(wave, Paint()..color = const Color(0xFF2EA8FF).withValues(alpha: 0.55 * fade));
        final k = (t * 2) % 1.0;
        for (final edge in [0.02, 0.98]) {
          final kk = (k - edge).abs() < 0.12 ? 1 - (k - edge).abs() / 0.12 : 0.0;
          if (kk <= 0) continue;
          final o = Offset(s.width / 2 + (edge < 0.5 ? -1 : 1) * s.width * 0.3, s.height * 0.75);
          for (var i = 0; i < 10; i++) {
            final a = -pi / 2 + (i - 5) * 0.2;
            c.drawCircle(o + Offset(cos(a), sin(a)) * (30 * (1 - kk) + 6), 3,
                Paint()..color = Colors.white.withValues(alpha: kk));
          }
        }
        break;
      case 'roar':
        for (var i = 0; i < 4; i++) {
          final k = _seg(t, 0.25 + i * 0.08, 0.7 + i * 0.08);
          if (k <= 0 || k >= 1) continue;
          c.drawCircle(
              ctr,
              40 + k * s.width * 0.55,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 6 * (1 - k)
                ..color = const Color(0xFFFFB13D).withValues(alpha: 1 - k));
        }
        _glow(c, ctr, s.width * 0.4, const Color(0xFFFF6A00), 0.3 * fade);
        break;
      case 'hop':
        for (var i = 0; i < 3; i++) {
          final k = ((t * 3 - i * 0.33) % 1.0);
          c.drawPath(_heart(ctr + Offset(30 + i * 10.0, -40 - k * 60), 8), Paint()..color = kPink.withValues(alpha: (1 - k) * fade));
        }
        break;
      case 'ring':
        _rays(c, ctr, s.width * 0.5, Colors.white, 0.12 * fade, t * 3);
        for (var i = 0; i < 8; i++) {
          final a = t * 4 + i * pi / 4;
          c.drawPath(_heart(ctr + Offset(cos(a), sin(a)) * s.width * 0.3, 9),
              Paint()..color = kPink.withValues(alpha: 0.9 * fade));
        }
        break;
      case 'drive':
        for (var i = 0; i < 14; i++) {
          final q = r[i];
          final y = s.height * (0.45 + q[1] * 0.3);
          final x = ((q[0] - t * 3) % 1.0) * s.width;
          c.drawLine(Offset(x, y), Offset(x + 40 + q[2] * 40, y),
              Paint()
                ..strokeWidth = 2
                ..color = Colors.white.withValues(alpha: 0.5 * fade));
        }
        break;
      case 'party':
        _confetti(c, s, t, [kGold, kPink, const Color(0xFF7FE8FF), const Color(0xFF9B6BFF), Colors.white]);
        break;
      case 'lucky':
        if (t > 0.35) {
          _rays(c, ctr, s.width * 0.6, const Color(0xFF2EC27E), 0.18 * fade, t);
          _burst(c, ctr, _seg(t, 0.35, 0.9), s.width * 0.5, [const Color(0xFF2EC27E), kGold, Colors.white]);
        }
        break;
      default:
        _glow(c, ctr, s.width * 0.4, accent, 0.35 * fade);
        _burst(c, ctr, _seg(t, 0.1, 0.8), s.width * 0.45, [accent, Colors.white, kGold]);
    }
  }

  @override
  bool shouldRepaint(covariant GiftScenePainter old) => true;
}

/// A ring around a picture that really moves: turning colour ring + orbiting sparkles.
class AnimFrame extends StatefulWidget {
  final Widget child;
  final double size;
  final List<Color> colors;
  const AnimFrame({super.key, required this.child, required this.size, required this.colors});
  @override
  State<AnimFrame> createState() => _AnimFrameState();
}

class _AnimFrameState extends State<AnimFrame> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => CustomPaint(
        foregroundPainter: _FramePainter(a.value, widget.colors),
        child: Padding(padding: EdgeInsets.all(widget.size * 0.09), child: child),
      ),
      child: widget.child,
    );
  }
}

class _FramePainter extends CustomPainter {
  final double t;
  final List<Color> cols;
  _FramePainter(this.t, this.cols);

  @override
  void paint(Canvas c, Size s) {
    final ctr = Offset(s.width / 2, s.height / 2);
    final rad = min(s.width, s.height) / 2 - 2;
    final rect = Rect.fromCircle(center: ctr, radius: rad);
    c.drawCircle(
        ctr,
        rad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = rad * 0.13
          ..shader = SweepGradient(colors: [...cols, cols.first], transform: GradientRotation(t * 2 * pi))
              .createShader(rect));
    // two sparkles going round
    for (var i = 0; i < 3; i++) {
      final a = t * 2 * pi + i * 2 * pi / 3;
      final o = ctr + Offset(cos(a), sin(a)) * rad;
      c.drawCircle(o, rad * 0.07, Paint()..color = Colors.white);
      c.drawCircle(
          o,
          rad * 0.16,
          Paint()
            ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.7), Colors.transparent])
                .createShader(Rect.fromCircle(center: o, radius: rad * 0.16)));
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => true;
}

/// Frame colours for SVIP 1..8.
List<Color> svipFrameColors(int s) {
  const sets = [
    [Color(0xFFB0BEC5), Colors.white],
    [Color(0xFF7FE8FF), Color(0xFF2E7DFF)],
    [Color(0xFF2EC27E), Color(0xFFB8FFDA)],
    [Color(0xFF9B6BFF), Color(0xFFE0C3FF)],
    [Color(0xFFFF8A3D), Color(0xFFFFE08A)],
    [Color(0xFFFF3D7F), Color(0xFFFFB3CF)],
    [Color(0xFFF5C04A), Color(0xFFFFF3C4), Color(0xFFB8862B)],
    [Color(0xFFFF3D7F), Color(0xFF9B6BFF), Color(0xFF7FE8FF), Color(0xFFF5C04A)],
  ];
  return List<Color>.from(sets[(s - 1).clamp(0, 7)]);
}
