// MEGA STORE (owner 20 Dec 9 pm: "1000+ items"): 100 entries, 60 mic waves, 100 badges, 60 frames,
// 100 chat bubbles and 40 colour names - all drawn live in code (no picture files, nothing to download).
import 'dart:math';

import 'package:flutter/material.dart';

// ------------------------------------------------------------------ colour sets used by everything
const kMegaPal = <List<Color>>[
  [Color(0xFFFFD45E), Color(0xFFFF8A00)], // gold
  [Color(0xFFFF4F8B), Color(0xFFFFB3C7)], // rose
  [Color(0xFF40C4FF), Color(0xFF7C4DFF)], // ice violet
  [Color(0xFF3DDC97), Color(0xFF0F8A5F)], // emerald
  [Color(0xFFB388FF), Color(0xFFFF80AB)], // amethyst
  [Color(0xFFFF5252), Color(0xFFFFD740)], // fire
  [Color(0xFF00E5FF), Color(0xFF1DE9B6)], // ocean
  [Color(0xFFFFFFFF), Color(0xFF90CAF9)], // platinum
  [Color(0xFFFF6E40), Color(0xFF6A1B9A)], // sunset
  [Color(0xFFEEFF41), Color(0xFF00C853)], // neon lime
];
const kMegaPalNames = ['Gold', 'Rose', 'Ice', 'Emerald', 'Amethyst', 'Fire', 'Ocean', 'Platinum', 'Sunset', 'Neon'];

// ------------------------------------------------------------------ mic waves (6 new styles x 10 colours)
const kMegaWaveStyles = [
  ['dots', 'Dancing Dots'], ['petals', 'Petal Bloom'], ['spiral', 'Spiral Light'], ['zigzag', 'Lightning Ring'],
  ['sparkle', 'Sparkle Halo'], ['notes', 'Music Notes'],
  // owner 23 Dec: 8 more (80 waves)
  ['comet', 'Comet Chase'], ['equal', 'Sound Crown'], ['fireworks', 'Fireworks'], ['lotus', 'Lotus Light'],
  ['butterfly', 'Butterflies'], ['bubbles', 'Water Bubbles'], ['hexa', 'Crystal Pulse'], ['aurora', 'Aurora Ribbon'],
];
const kMegaWaveOld = 6; // the first styles; what comes after is the new set (shown first in the Store)

Map<String, List<Object>> megaWaveStyleMap() => {
      for (final s in kMegaWaveStyles)
        for (var i = 0; i < kMegaPal.length; i++) 'mw_${s[0]}_$i': [s[0], kMegaPal[i][0], kMegaPal[i][1]],
    };

/// [key, name, price per day]
List<List<Object>> megaWaveItems([int from = 0, int? to]) => [
      for (var si = from; si < (to ?? kMegaWaveStyles.length); si++)
        for (var i = 0; i < kMegaPal.length; i++)
          ['mw_${kMegaWaveStyles[si][0]}_$i', '${kMegaPalNames[i]} ${kMegaWaveStyles[si][1]}', 699 + si * 150 + i * 60],
    ];

/// draws the new wave styles (called from flowfx _WaveP)
bool paintMegaWave(Canvas c, Offset o, double r, double t, String style, Color c1, Color c2) {
  final p = Paint();
  switch (style) {
    case 'dots':
      for (var i = 0; i < 16; i++) {
        final ang = i / 16 * 2 * pi + t * 2 * pi * 0.25;
        final bump = 4 + 6 * (0.5 + 0.5 * sin(t * 2 * pi * 2 + i));
        c.drawCircle(o + Offset(cos(ang), sin(ang)) * (r + bump), 2.6, p..color = Color.lerp(c1, c2, i / 16)!);
      }
      return true;
    case 'petals':
      for (var i = 0; i < 10; i++) {
        final ang = i / 10 * 2 * pi + t * pi;
        final len = 8 + 5 * sin(t * 2 * pi + i);
        c.save();
        c.translate(o.dx + cos(ang) * (r + 4), o.dy + sin(ang) * (r + 4));
        c.rotate(ang);
        c.drawOval(Rect.fromCenter(center: Offset(len / 2, 0), width: len, height: 5),
            p..color = (i.isEven ? c1 : c2).withValues(alpha: 0.85));
        c.restore();
      }
      return true;
    case 'spiral':
      for (var k = 0; k < 3; k++) {
        final path = Path();
        for (var j = 0; j <= 40; j++) {
          final a = j / 40 * 2 * pi + t * 2 * pi + k * 2 * pi / 3;
          final rr = r + 3 + 8 * (j / 40);
          final pt = o + Offset(cos(a), sin(a)) * rr;
          j == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
        }
        c.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Color.lerp(c1, c2, k / 2)!.withValues(alpha: 0.9));
      }
      return true;
    case 'zigzag':
      final path = Path();
      const n = 36;
      for (var i = 0; i <= n; i++) {
        final a = i / n * 2 * pi;
        final rr = r + 5 + (i.isEven ? 5 : -1) * (0.6 + 0.4 * sin(t * 2 * pi * 3 + i));
        final pt = o + Offset(cos(a), sin(a)) * rr;
        i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
      }
      c.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = SweepGradient(colors: [c1, c2, c1], transform: GradientRotation(t * 2 * pi))
            .createShader(Rect.fromCircle(center: o, radius: r + 12))
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3));
      return true;
    case 'sparkle':
      c.drawCircle(o, r + 3, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = c1.withValues(alpha: 0.6));
      for (var i = 0; i < 12; i++) {
        final ph = (t * 1.5 + i / 12) % 1;
        final a = i / 12 * 2 * pi + i * 0.7;
        final pt = o + Offset(cos(a), sin(a)) * (r + 4 + ph * 12);
        final s = 3.5 * (1 - ph) + 1;
        final col = Color.lerp(c1, Colors.white, 0.4)!.withValues(alpha: 1 - ph);
        c.drawLine(pt - Offset(s, 0), pt + Offset(s, 0), Paint()..color = col..strokeWidth = 1.6);
        c.drawLine(pt - Offset(0, s), pt + Offset(0, s), Paint()..color = col..strokeWidth = 1.6);
      }
      return true;
    case 'comet':
      // three comets with long tails chasing each other
      for (var k = 0; k < 3; k++) {
        final head = t * 2 * pi + k * 2 * pi / 3;
        for (var j = 0; j < 16; j++) {
          final a = head - j * 0.085;
          final f = 1 - j / 16;
          c.drawCircle(o + Offset(cos(a), sin(a)) * (r + 6), 0.8 + 3.2 * f, p..color = Color.lerp(c2, c1, f)!.withValues(alpha: 0.9 * f));
        }
        final h = o + Offset(cos(head), sin(head)) * (r + 6);
        c.drawCircle(h, 2.2, p..color = Colors.white);
      }
      return true;
    case 'equal':
      // sound bars standing round the picture like a crown
      for (var i = 0; i < 40; i++) {
        final a = i / 40 * 2 * pi;
        final len = 3 + 9 * (0.5 + 0.5 * sin(t * 2 * pi * 2 + i * 1.7)) * (0.55 + 0.45 * sin(i * 2.3 + t * 2 * pi));
        final d = Offset(cos(a), sin(a));
        c.drawLine(o + d * (r + 2), o + d * (r + 2 + len.abs()), Paint()
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..color = Color.lerp(c1, c2, (len.abs() / 12).clamp(0.0, 1.0))!);
      }
      return true;
    case 'fireworks':
      // small bursts, one after another, round the picture
      for (var k = 0; k < 5; k++) {
        final ph = (t + k / 5) % 1;
        final a = k * 2.51 + 0.4;
        final m = o + Offset(cos(a), sin(a)) * (r + 5);
        for (var j = 0; j < 8; j++) {
          final b = j / 8 * 2 * pi;
          final q = m + Offset(cos(b), sin(b)) * (1 + 9 * ph);
          c.drawCircle(q, 1.9 * (1 - ph) + 0.3, p..color = (j.isEven ? c1 : c2).withValues(alpha: 1 - ph));
        }
      }
      c.drawCircle(o, r + 2, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = c1.withValues(alpha: 0.7));
      return true;
    case 'lotus':
      // two layers of petals opening and closing
      for (var l = 0; l < 2; l++) {
        final open = 0.6 + 0.4 * sin(t * 2 * pi + l * pi);
        for (var i = 0; i < 12; i++) {
          final a = (i + l * 0.5) / 12 * 2 * pi;
          final d = Offset(cos(a), sin(a)), n = Offset(-sin(a), cos(a));
          final b = o + d * (r + 1), e = o + d * (r + 5 + 8 * open);
          final path = Path()
            ..moveTo(b.dx, b.dy)
            ..quadraticBezierTo((b + d * 5 + n * 5).dx, (b + d * 5 + n * 5).dy, e.dx, e.dy)
            ..quadraticBezierTo((b + d * 5 - n * 5).dx, (b + d * 5 - n * 5).dy, b.dx, b.dy);
          c.drawPath(path, Paint()..color = (l == 0 ? c2 : c1).withValues(alpha: l == 0 ? 0.55 : 0.8));
        }
      }
      return true;
    case 'butterfly':
      for (var i = 0; i < 5; i++) {
        final a = i / 5 * 2 * pi + t * 2 * pi * (i.isEven ? 0.5 : -0.5);
        final m = o + Offset(cos(a), sin(a)) * (r + 6 + 2 * sin(t * 2 * pi * 2 + i));
        final flap = 0.35 + 0.65 * sin(t * 2 * pi * 4 + i).abs();
        c.save();
        c.translate(m.dx, m.dy);
        c.rotate(a + pi / 2);
        for (final sd in const [-1.0, 1.0]) {
          c.drawOval(Rect.fromCenter(center: Offset(sd * 3.4 * flap, -1.6), width: 6.4 * flap, height: 6), p..color = c1.withValues(alpha: 0.95));
          c.drawOval(Rect.fromCenter(center: Offset(sd * 2.6 * flap, 2.6), width: 4.6 * flap, height: 4.4), p..color = c2.withValues(alpha: 0.95));
        }
        c.drawLine(const Offset(0, -3.4), const Offset(0, 3.6), Paint()..color = Colors.white..strokeWidth = 1.2);
        c.restore();
      }
      return true;
    case 'bubbles':
      for (var i = 0; i < 14; i++) {
        final ph = (t + i * 0.37) % 1;
        final a = i * 2.4;
        final m = o + Offset(cos(a), sin(a)) * (r + 2 + ph * 11) - Offset(0, ph * 3);
        final rr = 1.4 + (i % 4) * 0.8;
        c.drawCircle(m, rr, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = (i.isEven ? c1 : c2).withValues(alpha: 1 - ph));
        c.drawCircle(m - Offset(rr * 0.35, rr * 0.35), rr * 0.3, p..color = Colors.white.withValues(alpha: 1 - ph));
      }
      c.drawCircle(o, r + 2, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = c1.withValues(alpha: 0.55));
      return true;
    case 'hexa':
      // crystal rings that grow out and turn
      for (var k = 0; k < 3; k++) {
        final ph = (t + k / 3) % 1;
        final path = Path();
        for (var i = 0; i <= 8; i++) {
          final a = i / 8 * 2 * pi + t * pi * (k.isEven ? 1 : -1);
          final q = o + Offset(cos(a), sin(a)) * (r + 2 + ph * 11);
          i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
        }
        c.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 * (1 - ph) + 0.6
          ..color = Color.lerp(c1, c2, ph)!.withValues(alpha: 1 - ph));
      }
      return true;
    case 'aurora':
      // soft ribbons that float round the picture
      for (var k = 0; k < 3; k++) {
        final path = Path();
        for (var j = 0; j <= 60; j++) {
          final a = j / 60 * 2 * pi;
          final q = o + Offset(cos(a), sin(a)) * (r + 5 + 3.4 * sin(a * 3 + t * 2 * pi + k * 2.1));
          j == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
        }
        c.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4 - k * 0.8
          ..color = Color.lerp(c1, c2, k / 2)!.withValues(alpha: 0.75)
          ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 2.5));
      }
      return true;
    case 'notes':
      for (var i = 0; i < 6; i++) {
        final ph = (t + i / 6) % 1;
        final a = i / 6 * 2 * pi - pi / 2;
        final pt = o + Offset(cos(a), sin(a)) * (r + 3 + ph * 14);
        final col = (i.isEven ? c1 : c2).withValues(alpha: 1 - ph);
        c.drawOval(Rect.fromCenter(center: pt, width: 6, height: 4.5), Paint()..color = col);
        c.drawLine(pt + const Offset(2.8, 0), pt + const Offset(2.8, -9), Paint()..color = col..strokeWidth = 1.4);
      }
      c.drawCircle(o, r + 2 + 2 * sin(t * 2 * pi).abs(), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = c1.withValues(alpha: 0.7));
      return true;
  }
  return false;
}

// ------------------------------------------------------------------ badges (10 shapes x 10 colours)
const kMegaBadgeShapes = [
  ['shield', 'Shield'], ['star', 'Star'], ['crown', 'Crown'], ['hex', 'Hexagon'], ['heart', 'Heart'],
  ['diamond', 'Diamond'], ['wing', 'Wings'], ['flame', 'Flame'], ['moon', 'Moon'], ['medal', 'Medal'],
];

/// [key, name, picture ('mb_shape_colour'), price]
List<List<Object>> megaBadgeItems() => [
      for (var si = 0; si < kMegaBadgeShapes.length; si++)
        for (var i = 0; i < kMegaPal.length; i++)
          ['bdg_mb_${kMegaBadgeShapes[si][0]}_$i', '${kMegaPalNames[i]} ${kMegaBadgeShapes[si][1]} Badge',
            'mb_${kMegaBadgeShapes[si][0]}_$i', 1200 + si * 200 + i * 90],
    ];

class MegaBadge extends StatefulWidget {
  final String pic; // mb_<shape>_<colour>
  final double size;
  const MegaBadge(this.pic, {super.key, this.size = 90});
  @override
  State<MegaBadge> createState() => _MegaBadgeState();
}

class _MegaBadgeState extends State<MegaBadge> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.pic.split('_');
    final shape = parts.length > 1 ? parts[1] : 'shield';
    final ci = parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) % kMegaPal.length : 0;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, __) => CustomPaint(painter: _BadgeP(shape, kMegaPal[ci], a.value)),
      ),
    );
  }
}

class _BadgeP extends CustomPainter {
  final String shape;
  final List<Color> col;
  final double t;
  _BadgeP(this.shape, this.col, this.t);

  Path _shape(Size s) {
    final w = s.width, h = s.height;
    final o = Offset(w / 2, h / 2);
    final r = min(w, h) * 0.42;
    final p = Path();
    switch (shape) {
      case 'star':
        for (var i = 0; i < 10; i++) {
          final rr = i.isEven ? r : r * 0.48;
          final a = -pi / 2 + i * pi / 5;
          final pt = o + Offset(cos(a), sin(a)) * rr;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        return p..close();
      case 'crown':
        return p
          ..moveTo(o.dx - r, o.dy + r * 0.6)
          ..lineTo(o.dx - r, o.dy - r * 0.5)
          ..lineTo(o.dx - r * 0.5, o.dy)
          ..lineTo(o.dx, o.dy - r * 0.85)
          ..lineTo(o.dx + r * 0.5, o.dy)
          ..lineTo(o.dx + r, o.dy - r * 0.5)
          ..lineTo(o.dx + r, o.dy + r * 0.6)
          ..close();
      case 'hex':
        for (var i = 0; i < 6; i++) {
          final a = -pi / 2 + i * pi / 3;
          final pt = o + Offset(cos(a), sin(a)) * r;
          i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
        }
        return p..close();
      case 'heart':
        return p
          ..moveTo(o.dx, o.dy + r * 0.85)
          ..cubicTo(o.dx - r * 1.5, o.dy - r * 0.1, o.dx - r * 0.6, o.dy - r * 1.2, o.dx, o.dy - r * 0.35)
          ..cubicTo(o.dx + r * 0.6, o.dy - r * 1.2, o.dx + r * 1.5, o.dy - r * 0.1, o.dx, o.dy + r * 0.85);
      case 'diamond':
        return p
          ..moveTo(o.dx, o.dy + r)
          ..lineTo(o.dx - r, o.dy - r * 0.25)
          ..lineTo(o.dx - r * 0.55, o.dy - r * 0.75)
          ..lineTo(o.dx + r * 0.55, o.dy - r * 0.75)
          ..lineTo(o.dx + r, o.dy - r * 0.25)
          ..close();
      case 'wing':
        p.addOval(Rect.fromCircle(center: o, radius: r * 0.5));
        for (final sd in [-1.0, 1.0]) {
          p.moveTo(o.dx + sd * r * 0.3, o.dy);
          p.quadraticBezierTo(o.dx + sd * r * 1.3, o.dy - r * 0.9, o.dx + sd * r * 1.15, o.dy + r * 0.2);
          p.quadraticBezierTo(o.dx + sd * r * 0.8, o.dy + r * 0.2, o.dx + sd * r * 0.3, o.dy + r * 0.25);
        }
        return p;
      case 'flame':
        return p
          ..moveTo(o.dx, o.dy - r)
          ..cubicTo(o.dx + r * 0.9, o.dy - r * 0.2, o.dx + r * 0.8, o.dy + r, o.dx, o.dy + r)
          ..cubicTo(o.dx - r * 0.8, o.dy + r, o.dx - r * 0.9, o.dy - r * 0.2, o.dx, o.dy - r);
      case 'moon':
        final outer = Path()..addOval(Rect.fromCircle(center: o, radius: r));
        final inner = Path()..addOval(Rect.fromCircle(center: o + Offset(r * 0.45, -r * 0.2), radius: r * 0.8));
        return Path.combine(PathOperation.difference, outer, inner);
      case 'medal':
        p.addOval(Rect.fromCircle(center: o + Offset(0, r * 0.2), radius: r * 0.75));
        p.addPolygon([o + Offset(-r * 0.5, -r), o + Offset(-r * 0.1, -r), o + Offset(0, -r * 0.4), o + Offset(-r * 0.3, -r * 0.4)], true);
        p.addPolygon([o + Offset(r * 0.5, -r), o + Offset(r * 0.1, -r), o + Offset(0, -r * 0.4), o + Offset(r * 0.3, -r * 0.4)], true);
        return p;
      default: // shield
        return p
          ..moveTo(o.dx, o.dy - r)
          ..lineTo(o.dx + r * 0.85, o.dy - r * 0.6)
          ..lineTo(o.dx + r * 0.75, o.dy + r * 0.3)
          ..quadraticBezierTo(o.dx + r * 0.5, o.dy + r * 0.8, o.dx, o.dy + r)
          ..quadraticBezierTo(o.dx - r * 0.5, o.dy + r * 0.8, o.dx - r * 0.75, o.dy + r * 0.3)
          ..lineTo(o.dx - r * 0.85, o.dy - r * 0.6)
          ..close();
    }
  }

  @override
  void paint(Canvas c, Size s) {
    final path = _shape(s);
    final rect = Offset.zero & s;
    final glow = 0.5 + 0.5 * sin(t * 2 * pi);
    c.drawPath(path, Paint()
      ..color = col[0].withValues(alpha: 0.35 + 0.25 * glow)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.06));
    c.drawPath(path, Paint()
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color.lerp(col[0], Colors.white, 0.35)!, col[0], col[1], Color.lerp(col[1], Colors.black, 0.45)!])
          .createShader(rect));
    c.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.035
      ..color = const Color(0xFFFFE9A8));
    // shine passing across
    c.save();
    c.clipPath(path);
    final x = (t * 2.2 - 0.6) * s.width;
    c.drawRect(Rect.fromLTWH(x, 0, s.width * 0.18, s.height),
        Paint()..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)])
            .createShader(Rect.fromLTWH(x, 0, s.width * 0.18, s.height)));
    c.restore();
    // a little star in the middle
    final o = Offset(s.width / 2, s.height / 2 + (shape == 'medal' ? s.height * 0.08 : 0));
    final sr = s.width * 0.1;
    final st = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? sr : sr * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final pt = o + Offset(cos(a), sin(a)) * rr;
      i == 0 ? st.moveTo(pt.dx, pt.dy) : st.lineTo(pt.dx, pt.dy);
    }
    c.drawPath(st..close(), Paint()..color = Colors.white.withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(_BadgeP o) => o.t != t;
}

// ------------------------------------------------------------------ frames (6 styles x 10 colours)
const kMegaFrameStyles = [
  ['ring', 'Glow Ring'], ['gems', 'Jewel'], ['crown', 'Royal Crown'], ['wings', 'Angel Wings'], ['petals', 'Flower'], ['flame', 'Flame'],
];

/// [key, name, picture ('mf_style_colour'), price]
List<List<Object>> megaFrameItems() => [
      for (var si = 0; si < kMegaFrameStyles.length; si++)
        for (var i = 0; i < kMegaPal.length; i++)
          ['fr_mf_${kMegaFrameStyles[si][0]}_$i', '${kMegaPalNames[i]} ${kMegaFrameStyles[si][1]} Frame',
            'mf_${kMegaFrameStyles[si][0]}_$i', 700 + si * 150 + i * 50],
    ];

/// is this frame picture one of ours (drawn in code)
bool isMegaFrame(String pic) => pic.contains('mf_');

class MegaFrame extends StatefulWidget {
  final String pic; // .../mf_<style>_<colour>(.png)
  final double size;
  const MegaFrame(this.pic, {super.key, required this.size});
  @override
  State<MegaFrame> createState() => _MegaFrameState();
}

class _MegaFrameState extends State<MegaFrame> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.pic.split('/').last.replaceAll('.png', '');
    final parts = name.split('_');
    final style = parts.length > 1 ? parts[1] : 'ring';
    final ci = parts.length > 2 ? (int.tryParse(parts[2]) ?? 0) % kMegaPal.length : 0;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, __) => CustomPaint(painter: _FrameP(style, kMegaPal[ci], a.value)),
      ),
    );
  }
}

class _FrameP extends CustomPainter {
  final String style;
  final List<Color> col;
  final double t;
  _FrameP(this.style, this.col, this.t);

  @override
  void paint(Canvas c, Size s) {
    final o = Offset(s.width / 2, s.height / 2);
    final r = s.width * 0.31; // the photo hole is ~0.6 of the box
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.045
      ..shader = SweepGradient(colors: [col[0], Colors.white, col[1], col[0]], transform: GradientRotation(t * 2 * pi))
          .createShader(Rect.fromCircle(center: o, radius: r + 6));
    c.drawCircle(o, r + s.width * 0.02, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.07
      ..color = col[0].withValues(alpha: 0.35)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.width * 0.03));
    c.drawCircle(o, r + s.width * 0.02, ring);
    switch (style) {
      case 'gems':
        for (var i = 0; i < 12; i++) {
          final a = i / 12 * 2 * pi;
          final pt = o + Offset(cos(a), sin(a)) * (r + s.width * 0.02);
          final tw = 0.5 + 0.5 * sin(t * 2 * pi * 2 + i);
          c.drawCircle(pt, s.width * (0.022 + 0.008 * tw), Paint()..color = i.isEven ? col[1] : Colors.white);
        }
      case 'crown':
        final top = o - Offset(0, r + s.width * 0.05);
        final cw = s.width * 0.28, ch = s.width * 0.15;
        final p = Path()
          ..moveTo(top.dx - cw / 2, top.dy)
          ..lineTo(top.dx - cw / 2, top.dy - ch * 0.7)
          ..lineTo(top.dx - cw / 4, top.dy - ch * 0.3)
          ..lineTo(top.dx, top.dy - ch)
          ..lineTo(top.dx + cw / 4, top.dy - ch * 0.3)
          ..lineTo(top.dx + cw / 2, top.dy - ch * 0.7)
          ..lineTo(top.dx + cw / 2, top.dy)
          ..close();
        c.drawPath(p, Paint()..shader = LinearGradient(colors: [Colors.white, col[0], col[1]], begin: Alignment.topCenter, end: Alignment.bottomCenter)
            .createShader(p.getBounds()));
        c.drawCircle(top - Offset(0, ch * 0.35), s.width * 0.02, Paint()..color = Colors.white);
      case 'wings':
        final flap = 0.06 * sin(t * 2 * pi * 2);
        for (final sd in [-1.0, 1.0]) {
          for (var f = 0; f < 4; f++) {
            final base = o + Offset(sd * r * 0.95, -r * 0.1);
            final len = s.width * (0.2 - f * 0.03);
            final ang = -0.5 - f * 0.25 - flap;
            final tip = base + Offset(sd * len * cos(ang), len * sin(ang));
            final path = Path()
              ..moveTo(base.dx, base.dy)
              ..quadraticBezierTo((base.dx + tip.dx) / 2 + sd * 6, (base.dy + tip.dy) / 2 - 8, tip.dx, tip.dy)
              ..quadraticBezierTo((base.dx + tip.dx) / 2, (base.dy + tip.dy) / 2 + 6, base.dx, base.dy + 6);
            c.drawPath(path, Paint()..color = Color.lerp(Colors.white, col[0], f / 4)!.withValues(alpha: 0.9));
          }
        }
      case 'petals':
        for (var i = 0; i < 14; i++) {
          final a = i / 14 * 2 * pi + t * 0.6;
          c.save();
          c.translate(o.dx + cos(a) * (r + s.width * 0.05), o.dy + sin(a) * (r + s.width * 0.05));
          c.rotate(a);
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: s.width * 0.09, height: s.width * 0.045),
              Paint()..color = (i.isEven ? col[0] : col[1]).withValues(alpha: 0.95));
          c.restore();
        }
      case 'flame':
        for (var i = 0; i < 26; i++) {
          final a = i / 26 * 2 * pi;
          final h = s.width * (0.04 + 0.05 * (0.5 + 0.5 * sin(t * 2 * pi * 3 + i * 2.1)));
          final dir = Offset(cos(a), sin(a));
          final b = o + dir * (r + s.width * 0.03);
          final side = Offset(-dir.dy, dir.dx) * s.width * 0.018;
          c.drawPath(Path()
            ..moveTo(b.dx + side.dx, b.dy + side.dy)
            ..lineTo(b.dx + dir.dx * h, b.dy + dir.dy * h)
            ..lineTo(b.dx - side.dx, b.dy - side.dy)
            ..close(), Paint()..color = Color.lerp(col[0], col[1], (i % 3) / 2)!.withValues(alpha: 0.9));
        }
      default:
        // ring: two running lights
        for (var k = 0; k < 2; k++) {
          final a = t * 2 * pi + k * pi;
          c.drawCircle(o + Offset(cos(a), sin(a)) * (r + s.width * 0.02), s.width * 0.03,
              Paint()..color = Colors.white..maskFilter = MaskFilter.blur(BlurStyle.solid, s.width * 0.02));
        }
    }
  }

  @override
  bool shouldRepaint(_FrameP o) => o.t != t;
}

// ------------------------------------------------------------------ colour names (paid, owner 20 Dec)
/// id -> [name, colours]; one dark colour, or many colours flowing
final kNameColors = <String, (String, List<Color>)>{
  'nc_red': ('Dark Red', const [Color(0xFF8B0000), Color(0xFFD50000), Color(0xFF8B0000)]),
  'nc_green': ('Dark Green', const [Color(0xFF00512A), Color(0xFF00C853), Color(0xFF00512A)]),
  'nc_blue': ('Royal Blue', const [Color(0xFF0D2A8A), Color(0xFF2979FF), Color(0xFF0D2A8A)]),
  'nc_purple': ('Deep Purple', const [Color(0xFF3B0A72), Color(0xFFAA00FF), Color(0xFF3B0A72)]),
  'nc_pink': ('Hot Pink', const [Color(0xFF8A0F4B), Color(0xFFFF4081), Color(0xFF8A0F4B)]),
  'nc_orange': ('Burnt Orange', const [Color(0xFF8A3300), Color(0xFFFF6D00), Color(0xFF8A3300)]),
  'nc_gold': ('Dark Gold', const [Color(0xFF7A5A00), Color(0xFFFFD600), Color(0xFF7A5A00)]),
  'nc_teal': ('Dark Teal', const [Color(0xFF004D40), Color(0xFF1DE9B6), Color(0xFF004D40)]),
  'nc_cyan': ('Ice Cyan', const [Color(0xFF006064), Color(0xFF18FFFF), Color(0xFF006064)]),
  'nc_black': ('Black Shadow', const [Color(0xFF111111), Color(0xFF616161), Color(0xFF111111)]),
  'nc_silver': ('Silver', const [Color(0xFF616161), Color(0xFFFFFFFF), Color(0xFF616161)]),
  'nc_brown': ('Chocolate', const [Color(0xFF3E2723), Color(0xFFA1887F), Color(0xFF3E2723)]),
  'nc_maroon': ('Maroon', const [Color(0xFF4A0010), Color(0xFFB71C1C), Color(0xFF4A0010)]),
  'nc_navy': ('Navy', const [Color(0xFF0A1440), Color(0xFF3D5AFE), Color(0xFF0A1440)]),
  'nc_lime': ('Neon Lime', const [Color(0xFF33691E), Color(0xFFC6FF00), Color(0xFF33691E)]),
  'nc_violet': ('Violet', const [Color(0xFF4A148C), Color(0xFFE040FB), Color(0xFF4A148C)]),
  'nc_rose': ('Rose', const [Color(0xFF880E4F), Color(0xFFFF80AB), Color(0xFF880E4F)]),
  'nc_ruby': ('Ruby', const [Color(0xFF6A0010), Color(0xFFFF1744), Color(0xFF6A0010)]),
  'nc_emerald': ('Emerald', const [Color(0xFF00381F), Color(0xFF00E676), Color(0xFF00381F)]),
  'nc_sapphire': ('Sapphire', const [Color(0xFF001A57), Color(0xFF448AFF), Color(0xFF001A57)]),
  // many colours
  'nc_rainbow': ('Rainbow', const [Colors.red, Colors.orange, Colors.yellow, Colors.green, Colors.cyan, Colors.blue, Colors.purple, Colors.red]),
  'nc_fire': ('Fire Mix', const [Color(0xFF8B0000), Color(0xFFFF3D00), Color(0xFFFFD600), Color(0xFFFF3D00), Color(0xFF8B0000)]),
  'nc_ocean': ('Ocean Mix', const [Color(0xFF002F6C), Color(0xFF00B0FF), Color(0xFF1DE9B6), Color(0xFF00B0FF), Color(0xFF002F6C)]),
  'nc_candy': ('Candy Mix', const [Color(0xFFFF4081), Color(0xFFE040FB), Color(0xFF40C4FF), Color(0xFFE040FB), Color(0xFFFF4081)]),
  'nc_forest': ('Forest Mix', const [Color(0xFF1B5E20), Color(0xFF76FF03), Color(0xFFFFEB3B), Color(0xFF76FF03), Color(0xFF1B5E20)]),
  'nc_galaxy': ('Galaxy Mix', const [Color(0xFF1A0040), Color(0xFF7C4DFF), Color(0xFFFF4081), Color(0xFF00E5FF), Color(0xFF1A0040)]),
  'nc_sunset': ('Sunset Mix', const [Color(0xFF6A1B9A), Color(0xFFFF6E40), Color(0xFFFFD740), Color(0xFFFF6E40), Color(0xFF6A1B9A)]),
  'nc_royal': ('Royal Mix', const [Color(0xFF4A148C), Color(0xFFFFD54F), Color(0xFFB71C1C), Color(0xFFFFD54F), Color(0xFF4A148C)]),
  'nc_ice': ('Ice Mix', const [Color(0xFF01579B), Color(0xFFFFFFFF), Color(0xFF80D8FF), Color(0xFFFFFFFF), Color(0xFF01579B)]),
  'nc_toxic': ('Toxic Mix', const [Color(0xFF00290F), Color(0xFF39FF7A), Color(0xFFEEFF41), Color(0xFF39FF7A), Color(0xFF00290F)]),
  'nc_lava': ('Lava Mix', const [Color(0xFF210000), Color(0xFFD50000), Color(0xFFFF6D00), Color(0xFFD50000), Color(0xFF210000)]),
  'nc_peacock': ('Peacock Mix', const [Color(0xFF004D40), Color(0xFF00B8D4), Color(0xFF6200EA), Color(0xFF00B8D4), Color(0xFF004D40)]),
  'nc_cherry': ('Cherry Mix', const [Color(0xFF880E4F), Color(0xFFFF1744), Color(0xFFFFCDD2), Color(0xFFFF1744), Color(0xFF880E4F)]),
  'nc_gold_black': ('Black Gold', const [Color(0xFF000000), Color(0xFFFFD54F), Color(0xFF000000), Color(0xFFFFD54F), Color(0xFF000000)]),
  'nc_red_black': ('Black Red', const [Color(0xFF000000), Color(0xFFFF1744), Color(0xFF000000), Color(0xFFFF1744), Color(0xFF000000)]),
  'nc_green_black': ('Black Green', const [Color(0xFF000000), Color(0xFF00E676), Color(0xFF000000), Color(0xFF00E676), Color(0xFF000000)]),
  'nc_blue_black': ('Black Blue', const [Color(0xFF000000), Color(0xFF2979FF), Color(0xFF000000), Color(0xFF2979FF), Color(0xFF000000)]),
  'nc_pink_purple': ('Pink Purple', const [Color(0xFFFF4081), Color(0xFF7C4DFF), Color(0xFFFF4081), Color(0xFF7C4DFF)]),
  'nc_aurora': ('Aurora Mix', const [Color(0xFF00E676), Color(0xFF00B0FF), Color(0xFFD500F9), Color(0xFF00B0FF), Color(0xFF00E676)]),
  'nc_diamond': ('Diamond Mix', const [Color(0xFFB3E5FC), Color(0xFFFFFFFF), Color(0xFFE1BEE7), Color(0xFFFFFFFF), Color(0xFFB3E5FC)]),
};

/// [key, name, picture (the same key), price per day]; many colours cost more
List<List<Object>> nameColorItems() => [
      for (final e in kNameColors.entries)
        [e.key, '${e.value.$1} Name', e.key, e.value.$2.length > 3 ? 2999 : 1499],
    ];

/// the name font field carries the colour too: '<font>|nc_xxx' (so every place that shows a name gets it)
(String, List<Color>?) splitNameFont(String nf) {
  final i = nf.indexOf('|');
  if (i < 0) return (nf, null);
  final id = nf.substring(i + 1);
  return (nf.substring(0, i), kNameColors[id]?.$2);
}

/// store preview of a colour name
class NameColorPreview extends StatefulWidget {
  final String id;
  final String text;
  final double size;
  const NameColorPreview(this.id, this.text, {super.key, this.size = 16});
  @override
  State<NameColorPreview> createState() => _NameColorPreviewState();
}

class _NameColorPreviewState extends State<NameColorPreview> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cols = kNameColors[widget.id]?.$2 ?? const [Colors.white, Colors.white];
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment(-1 + (a.value * 2 - 0.5) * 2, 0),
          end: Alignment(1 + (a.value * 2 - 0.5) * 2, 0),
          colors: cols,
          tileMode: TileMode.mirror,
        ).createShader(r),
        child: child,
      ),
      child: Text(widget.text, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: widget.size)),
    );
  }
}
