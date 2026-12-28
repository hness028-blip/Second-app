// Our own moving entry effects, drawn live in code (no picture files needed), owner 20 Dec:
// Golden Comet, Angel Wings, Magic Portal, Thunder King, Royal Carpet, Galaxy Storm.
// Played full-room when someone enters; the store shows a small looping preview.
import 'dart:math';

import 'package:flutter/material.dart';
import 'lightloop.dart';

/// key, store name, price per day
const kCodeEntries = [
  ['comet', 'Golden Comet Entry', 5555],
  ['wings', 'Angel Wings Entry', 6666],
  ['portal', 'Magic Portal Entry', 7777],
  ['thunder', 'Thunder King Entry', 8888],
  ['carpet', 'Royal Carpet Entry', 9999],
  ['galaxy', 'Galaxy Storm Entry', 12999],
];

class CodeEntry extends StatefulWidget {
  final String type;
  final String label;
  final VoidCallback onDone;
  final bool loop;
  const CodeEntry({super.key, required this.type, this.label = '', required this.onDone, this.loop = false});
  @override
  State<CodeEntry> createState() => _CodeEntryState();
}

class _CodeEntryState extends State<CodeEntry> with SingleTickerProviderStateMixin {
  late final AnimationController a = widget.loop
      ? LightLoop(vsync: this, duration: const Duration(milliseconds: 4600))
      : AnimationController(vsync: this, duration: const Duration(milliseconds: 4600));

  @override
  void initState() {
    super.initState();
    if (widget.loop) {
      a.repeat();
    } else {
      a.forward().whenComplete(widget.onDone);
    }
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final t = a.value;
            final fade = widget.loop ? 1.0 : (t < 0.08 ? t / 0.08 : (t > 0.88 ? (1 - t) / 0.12 : 1.0));
            return Opacity(
              opacity: fade.clamp(0.0, 1.0),
              child: Stack(fit: StackFit.expand, children: [
                CustomPaint(painter: _EntryPainter(widget.type, t)),
                if (widget.label.isNotEmpty)
                  Center(
                    child: Transform.scale(
                      scale: 0.8 + 0.2 * Curves.elasticOut.transform((t * 2.2).clamp(0.0, 1.0)),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: LinearGradient(colors: [_col(widget.type).withValues(alpha: 0.85), Colors.black87]),
                          border: Border.all(color: const Color(0xFFFFE08A), width: 1.4),
                          boxShadow: [BoxShadow(color: _col(widget.type).withValues(alpha: 0.7), blurRadius: 18)],
                        ),
                        child: Text(widget.label,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16,
                                shadows: [Shadow(color: Color(0xFFFFD45E), blurRadius: 8)])),
                      ),
                    ),
                  ),
              ]),
            );
          },
        ),
      );
}

/// 100 entries (owner 20 Dec): every style in 10 colour sets. type = 'style' or 'style~N' (N = colour set)
const kEntryPalette = <Color>[
  Color(0xFFFFB300), Color(0xFFFF4FA3), Color(0xFF7FE3FF), Color(0xFFB04CFF), Color(0xFF3DDC97),
  Color(0xFFFF5252), Color(0xFF40C4FF), Color(0xFFFFFFFF), Color(0xFFFF6E40), Color(0xFFEEFF41),
];
const kEntryPaletteNames = ['Gold', 'Pink', 'Ice', 'Violet', 'Emerald', 'Ruby', 'Ocean', 'Platinum', 'Sunset', 'Neon'];
const kEntryStyles = [
  ['comet', 'Comet'], ['wings', 'Wings'], ['portal', 'Portal'], ['thunder', 'Thunder'], ['carpet', 'Carpet'],
  ['galaxy', 'Galaxy'], ['hearts', 'Heart Storm'], ['fireworks', 'Fireworks'], ['coins', 'Gold Rain'], ['rings', 'Neon Rings'],
];
/// [key, store name, price per day] for all 100
List<List<Object>> megaEntries() => [
      for (var si = 0; si < kEntryStyles.length; si++)
        for (var pi = 0; pi < kEntryPalette.length; pi++)
          ['xe_${kEntryStyles[si][0]}~$pi', '${kEntryPaletteNames[pi]} ${kEntryStyles[si][1]} Entry', 3999 + si * 900 + pi * 333],
    ];

String _base(String type) => type.split('~').first;

Color _col(String type) {
  final parts = type.split('~');
  if (parts.length > 1) {
    final i = int.tryParse(parts[1]) ?? 0;
    return kEntryPalette[i % kEntryPalette.length];
  }
  return _col0(type);
}

Color _col0(String type) => switch (type) {
      'comet' => const Color(0xFFFFB300),
      'wings' => const Color(0xFF7FE3FF),
      'portal' => const Color(0xFFB04CFF),
      'thunder' => const Color(0xFF3DA9FF),
      'carpet' => const Color(0xFFD7263D),
      _ => const Color(0xFFFF4FA3),
    };

/// small looping preview for the store / My entries
Widget codeEntryIcon(String type, {double size = 90}) =>
    SizedBox(width: size, height: size, child: ClipRRect(borderRadius: BorderRadius.circular(12), child: CodeEntry(type: type, loop: true, onDone: () {})));

class _EntryPainter extends CustomPainter {
  final String type;
  final double t;
  _EntryPainter(this.type, this.t);

  static final _rnd = List.generate(80, (i) => Random(i * 7 + 3).nextDouble());

  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final mid = Offset(w / 2, h / 2);
    final col = _col(type);
    switch (_base(type)) {
      case 'hearts':
        // hearts rise from the bottom and swirl round the name
        for (var i = 0; i < 34; i++) {
          final x = _rnd[i] * w + sin(t * 6 + i) * 18;
          final y = h - ((t * 1.3 + _rnd[i + 34]) % 1) * h * 1.1;
          final sz = (8 + 14 * _rnd[(i + 9) % 80]) * (w / 360);
          _heart(c, Offset(x, y), sz, Color.lerp(col, Colors.white, _rnd[(i + 5) % 80] * 0.5)!.withValues(alpha: 0.9));
        }
        c.drawCircle(mid, w * 0.3, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: 0.35), Colors.transparent])
            .createShader(Rect.fromCircle(center: mid, radius: w * 0.3)));
      case 'fireworks':
        // three rockets go up and burst in the entry colour
        for (var k = 0; k < 3; k++) {
          final ph = ((t * 1.5) + k * 0.33) % 1;
          final o = Offset(w * (0.25 + 0.25 * k), h * (0.25 + 0.08 * k));
          if (ph < 0.35) {
            final y = h - (h - o.dy) * (ph / 0.35);
            c.drawCircle(Offset(o.dx, y), 3, Paint()..color = Colors.white..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4));
          } else {
            _burst(c, o, (ph - 0.35) / 0.65, w * 0.8, [col, Colors.white, Color.lerp(col, const Color(0xFFFFD45E), 0.5)!]);
          }
        }
        _sparkles(c, s, t, col);
      case 'coins':
        // gold coins / gems rain down and bounce, glow in the middle
        for (var i = 0; i < 40; i++) {
          final x = _rnd[i] * w;
          final y = ((t * 1.1 + _rnd[i + 40]) % 1) * h;
          c.save();
          c.translate(x, y);
          c.scale(cos(t * 10 + i).abs() + 0.15, 1);
          c.drawCircle(Offset.zero, 7 * (w / 360) + 3, Paint()..color = col);
          c.drawCircle(Offset.zero, 4 * (w / 360) + 2, Paint()..color = Colors.white.withValues(alpha: 0.55));
          c.restore();
        }
        c.drawCircle(mid, w * 0.35, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: 0.4), Colors.transparent])
            .createShader(Rect.fromCircle(center: mid, radius: w * 0.35)));
      case 'rings':
        // neon rings pulse out from the middle again and again
        for (var k = 0; k < 6; k++) {
          final ph = (t * 1.8 + k / 6) % 1;
          c.drawCircle(mid, w * 0.55 * ph, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4 * (1 - ph) + 1
            ..color = (k.isEven ? col : Colors.white).withValues(alpha: 1 - ph)
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 5));
        }
        _sparkles(c, s, t, col);
      case 'comet':
        // a golden comet sweeps in from the top-left with a long sparkling tail, then bursts
        final p = Curves.easeOut.transform((t / 0.55).clamp(0.0, 1.0));
        final head = Offset.lerp(Offset(-w * 0.2, h * 0.1), mid, p)!;
        for (var i = 0; i < 26; i++) {
          final k = i / 26;
          final o = head - Offset(w * 0.35 * k, h * 0.2 * k);
          c.drawCircle(o, (14 * (1 - k)).clamp(1.0, 14.0) * (w / 360),
              Paint()..color = Color.lerp(const Color(0xFFFFF3C4), col, k)!.withValues(alpha: 1 - k)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
        }
        if (t > 0.5) _burst(c, mid, (t - 0.5) / 0.5, w, const [Color(0xFFFFF3C4), Color(0xFFFFD45E), Color(0xFFFFB300)]);
      case 'wings':
        // two big glowing wings open behind the name
        final open = Curves.easeOutBack.transform((t / 0.4).clamp(0.0, 1.0));
        final flap = 0.08 * sin(t * pi * 8);
        for (final side in [-1.0, 1.0]) {
          for (var f = 0; f < 9; f++) {
            final ang = (-0.2 - f * 0.14 - flap) * open;
            final len = w * (0.42 - f * 0.025);
            final path = Path()
              ..moveTo(mid.dx, mid.dy)
              ..quadraticBezierTo(mid.dx + side * len * 0.5 * cos(ang), mid.dy + len * 0.5 * sin(ang) - 30,
                  mid.dx + side * len * cos(ang), mid.dy + len * sin(ang))
              ..quadraticBezierTo(mid.dx + side * len * 0.6 * cos(ang + 0.12), mid.dy + len * 0.6 * sin(ang + 0.12), mid.dx, mid.dy);
            c.drawPath(path, Paint()
              ..shader = RadialGradient(colors: [Colors.white, col, col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: mid, radius: len))
              ..color = Colors.white.withValues(alpha: 0.75));
          }
        }
        _sparkles(c, s, t, col);
      case 'portal':
        // a spinning magic circle opens, light pours out
        final r = w * 0.38 * Curves.easeOutCubic.transform((t / 0.35).clamp(0.0, 1.0));
        for (var ring = 0; ring < 3; ring++) {
          final rr = r * (1 - ring * 0.22);
          c.save();
          c.translate(mid.dx, mid.dy);
          c.rotate((ring.isEven ? 1 : -1) * t * pi * 3);
          c.drawCircle(Offset.zero, rr, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..shader = SweepGradient(colors: [col, Colors.white, const Color(0xFF7FE3FF), col]).createShader(Rect.fromCircle(center: Offset.zero, radius: rr))
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 4));
          for (var k = 0; k < 8; k++) {
            final a = k * pi / 4;
            c.drawCircle(Offset(rr * cos(a), rr * sin(a)), 4, Paint()..color = Colors.white);
          }
          c.restore();
        }
        c.drawCircle(mid, r * 0.6, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.8), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: mid, radius: r * 0.6)));
        _sparkles(c, s, t, col);
      case 'thunder':
        // dark sky flashes, lightning bolts strike down around the name
        final flash = (sin(t * pi * 10) > 0.85) ? 0.35 : 0.0;
        c.drawRect(Offset.zero & s, Paint()..color = const Color(0xFF0A1A3A).withValues(alpha: 0.35 + flash));
        for (var b = 0; b < 3; b++) {
          final phase = (t * 3 + b * 0.33) % 1;
          if (phase > 0.4) continue;
          final x0 = w * (0.2 + 0.3 * b);
          final path = Path()..moveTo(x0, 0);
          var x = x0;
          for (var k = 1; k <= 8; k++) {
            x += (_rnd[(b * 8 + k) % 80] - 0.5) * w * 0.12;
            path.lineTo(x, h * 0.55 * k / 8);
          }
          c.drawPath(path, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Colors.white
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 6));
          c.drawPath(path, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..color = col.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
        }
      case 'carpet':
        // a red royal carpet rolls up to the middle, gold petals fall, a crown drops in
        final roll = Curves.easeOut.transform((t / 0.5).clamp(0.0, 1.0));
        final top = h - (h * 0.5) * roll;
        final cpath = Path()
          ..moveTo(w * 0.42, top)
          ..lineTo(w * 0.58, top)
          ..lineTo(w * 0.8, h)
          ..lineTo(w * 0.2, h)
          ..close();
        c.drawPath(cpath, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0xFFFF4D6D), Color(0xFF8B0A1E)]).createShader(Offset.zero & s));
        c.drawPath(cpath, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFFFD45E));
        for (var i = 0; i < 30; i++) {
          final x = _rnd[i] * w;
          final y = ((t * 0.9 + _rnd[i + 30]) % 1) * h;
          c.save();
          c.translate(x, y);
          c.rotate(t * 6 + i);
          c.drawOval(const Rect.fromLTWH(-4, -2, 8, 4), Paint()..color = (i.isEven ? const Color(0xFFFFD45E) : const Color(0xFFFF8FA3)));
          c.restore();
        }
      default: // galaxy
        // stars rush out of the centre like warp speed, pink-blue nebula glow
        c.drawCircle(mid, w * 0.5, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: 0.45), const Color(0xFF3D5AFE).withValues(alpha: 0.25), Colors.transparent])
            .createShader(Rect.fromCircle(center: mid, radius: w * 0.5)));
        for (var i = 0; i < 60; i++) {
          final a = _rnd[i] * pi * 2;
          final d = ((t * 1.6 + _rnd[(i + 11) % 80]) % 1);
          final r1 = d * w * 0.7, r2 = (d + 0.06) * w * 0.7;
          c.drawLine(mid + Offset(cos(a) * r1, sin(a) * r1), mid + Offset(cos(a) * r2, sin(a) * r2),
              Paint()..color = Colors.white.withValues(alpha: d)..strokeWidth = 1 + 2 * d);
        }
    }
  }

  void _heart(Canvas c, Offset o, double sz, Color col) {
    final p = Path()
      ..moveTo(o.dx, o.dy + sz * 0.35)
      ..cubicTo(o.dx - sz, o.dy - sz * 0.3, o.dx - sz * 0.4, o.dy - sz, o.dx, o.dy - sz * 0.4)
      ..cubicTo(o.dx + sz * 0.4, o.dy - sz, o.dx + sz, o.dy - sz * 0.3, o.dx, o.dy + sz * 0.35);
    c.drawPath(p, Paint()..color = col);
  }

  void _burst(Canvas c, Offset o, double p, double w, List<Color> cols) {
    for (var i = 0; i < 36; i++) {
      final a = i / 36 * pi * 2;
      final d = w * 0.4 * Curves.easeOut.transform(p);
      c.drawCircle(o + Offset(cos(a) * d, sin(a) * d), 3.5 * (1 - p) + 0.5, Paint()..color = cols[i % cols.length].withValues(alpha: 1 - p));
    }
  }

  void _sparkles(Canvas c, Size s, double t, Color col) {
    for (var i = 0; i < 24; i++) {
      final x = _rnd[i] * s.width;
      final y = _rnd[i + 24] * s.height;
      final a = 0.5 + 0.5 * sin((t * 4 + _rnd[i + 48]) * pi * 2);
      c.drawCircle(Offset(x, y), 1.5 + 1.5 * a, Paint()..color = Color.lerp(Colors.white, col, 0.4)!.withValues(alpha: a));
    }
  }

  @override
  bool shouldRepaint(_EntryPainter o) => true;
}
