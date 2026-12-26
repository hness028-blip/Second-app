// The Room Info / Member panel (owner 23 Dec, from his picture, a bit richer): dark leather with a fine grain, stitched
// seams, gold rims, metal letters and a soft light that travels over it. Second is purple, Mehfil emerald.
import 'dart:math';

import 'package:flutter/material.dart';

import 'flavor.dart';
import 'lightloop.dart';

const kRoyalTop = kVibe ? Color(0xFF145A45) : Color(0xFF4A2478);
const kRoyalMid = kVibe ? Color(0xFF0B3A2D) : Color(0xFF2F1552);
const kRoyalLow = kVibe ? Color(0xFF061F18) : Color(0xFF170A2C);
const _gold = [Color(0xFFFFF3C4), Color(0xFFFFD45E), Color(0xFFB8791F), Color(0xFFFFE9A0), Color(0xFFC98A1E)];
const kRoyalGold = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: _gold, stops: [0, 0.28, 0.55, 0.78, 1]);

/// letters that look like polished gold (or silver) with a dark lower edge
class MetalText extends StatelessWidget {
  final String text;
  final double size;
  final bool silver;
  final TextAlign? align;
  const MetalText(this.text, {super.key, this.size = 18, this.silver = false, this.align});
  @override
  Widget build(BuildContext context) {
    final st = TextStyle(fontSize: size, fontWeight: FontWeight.w900, height: 1.15);
    return Stack(children: [
      Transform.translate(
          offset: Offset(0, size * 0.07),
          child: Text(text, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: st.copyWith(color: const Color(0xCC000000)))),
      ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: silver ? const [Color(0xFFFFFFFF), Color(0xFFE6E0F0), Color(0xFFB4A8C8)] : const [Color(0xFFFFF6D0), Color(0xFFFFCF55), Color(0xFFC98A1E)],
        ).createShader(r),
        child: Text(text, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: st.copyWith(color: Colors.white)),
      ),
    ]);
  }
}

/// leather card with a gold rim and a stitched seam
class RoyalBox extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;
  const RoyalBox({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.radius = 18, this.onTap});
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(2.2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            gradient: kRoyalGold,
            boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 10, offset: Offset(0, 5)), BoxShadow(color: Color(0x40FFC23A), blurRadius: 14)],
          ),
          child: CustomPaint(
            painter: _LeatherPainter(radius - 2.2, seam: true),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

/// pill button: gold metal or coloured glass, with a bright upper half
class RoyalButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final List<Color>? glass; // null = gold
  final EdgeInsets padding;
  const RoyalButton({super.key, required this.child, this.onTap, this.glass, this.padding = const EdgeInsets.symmetric(vertical: 13, horizontal: 16)});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: glass == null ? const Color(0xFFFFF1B8) : Colors.white70, width: 1.4),
            gradient: glass == null
                ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE9A0), Color(0xFFF2BC45), Color(0xFFD9952A), Color(0xFFF7CC62)], stops: [0, 0.45, 0.8, 1])
                : LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: glass!),
            boxShadow: [
              const BoxShadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 4)),
              BoxShadow(color: (glass?.first ?? const Color(0xFFFFC23A)).withValues(alpha: 0.45), blurRadius: 12),
            ],
          ),
          child: Stack(children: [
            Positioned(
              left: 12,
              right: 12,
              top: 2,
              height: 9,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.65), Colors.white.withValues(alpha: 0.0)]),
                  ),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ]),
        ),
      );
}

/// the whole sheet: leather, two tabs cut like a folder, and the travelling light
class RoyalPanel extends StatefulWidget {
  final int tab;
  final double tabH;
  final Widget child;
  const RoyalPanel({super.key, required this.tab, required this.child, this.tabH = 54});
  @override
  State<RoyalPanel> createState() => _RoyalPanelState();
}

class _RoyalPanelState extends State<RoyalPanel> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 5200))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _LeatherPainter(24, sheet: true)))),
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _TabPainter(widget.tab, widget.tabH)))),
          Positioned.fill(child: widget.child),
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: a,
                  builder: (_, __) => CustomPaint(painter: _LightPainter(a.value)),
                ),
              ),
            ),
          ),
        ]),
      );
}

class _LeatherPainter extends CustomPainter {
  final double radius;
  final bool seam, sheet;
  _LeatherPainter(this.radius, {this.seam = false, this.sheet = false});
  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(radius));
    c.save();
    c.clipRRect(r);
    c.drawRect(Offset.zero & s, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kRoyalTop, kRoyalMid, kRoyalLow]).createShader(Offset.zero & s));
    // light from the top left corner
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = RadialGradient(center: const Alignment(-0.6, -0.8), radius: 1.1, colors: [Colors.white.withValues(alpha: 0.13), Colors.white.withValues(alpha: 0.0)])
              .createShader(Offset.zero & s));
    // grain: small dark and light marks, always in the same places
    final rnd = Random(7);
    final n = min(1400, (s.width * s.height / 130).round());
    final dark = Paint()
      ..color = const Color(0x2E000000)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    final light = Paint()
      ..color = const Color(0x12FFFFFF)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final o = Offset(rnd.nextDouble() * s.width, rnd.nextDouble() * s.height);
      final d = Offset.fromDirection(rnd.nextDouble() * pi, 1.5 + rnd.nextDouble() * 3);
      c.drawLine(o, o + d, dark);
      c.drawLine(o + const Offset(0.8, 0.9), o + d + const Offset(0.8, 0.9), light);
    }
    c.restore();
    if (seam && s.width > 40 && s.height > 24) _stitch(c, Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & s).deflate(5), Radius.circular(max(4, radius - 5)))));
  }

  @override
  bool shouldRepaint(_LeatherPainter o) => o.radius != radius;
}

void _stitch(Canvas c, Path p) {
  final a = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..strokeCap = StrokeCap.round
    ..color = const Color(0x80E9C58E);
  for (final m in p.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += 7) {
      c.drawPath(m.extractPath(d, min(d + 4, m.length)), a);
    }
  }
}

/// gold line round the open tab and over the closed one
class _TabPainter extends CustomPainter {
  final int tab;
  final double h;
  _TabPainter(this.tab, this.h);
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, m = w * 0.45;
    final p = Path();
    if (tab == 0) {
      p
        ..moveTo(1.5, s.height)
        ..lineTo(1.5, 24)
        ..quadraticBezierTo(1.5, 1.5, 24, 1.5)
        ..lineTo(m - 22, 1.5)
        ..cubicTo(m + 8, 1.5, m, h, m + 34, h)
        ..lineTo(w - 14, h)
        ..quadraticBezierTo(w - 1.5, h, w - 1.5, h + 14)
        ..lineTo(w - 1.5, s.height);
    } else {
      final e = w - 58; // the coin keeps its place on the right
      p
        ..moveTo(1.5, s.height)
        ..lineTo(1.5, h + 14)
        ..quadraticBezierTo(1.5, h, 14, h)
        ..lineTo(m - 34, h)
        ..cubicTo(m, h, m - 8, 1.5, m + 22, 1.5)
        ..lineTo(e - 22, 1.5)
        ..cubicTo(e + 4, 1.5, e - 6, h, e + 24, h)
        ..lineTo(w - 14, h)
        ..quadraticBezierTo(w - 1.5, h, w - 1.5, h + 14)
        ..lineTo(w - 1.5, s.height);
    }
    // the closed part lies a little deeper
    final all = Path()..addRect(Offset.zero & s);
    final open = Path.from(p)..close();
    c.drawPath(Path.combine(PathOperation.difference, all, open), Paint()..color = const Color(0x66000000));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0x33FFC23A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    c.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..shader = kRoyalGold.createShader(Offset.zero & Size(s.width, min(s.height, 320))));
    c.save();
    c.translate(0, 6);
    final k = Matrix4.identity()
      ..translate(w * 0.012, 0.0)
      ..scale(0.976, 1.0);
    _stitch(c, p.transform(k.storage));
    c.restore();
  }

  @override
  bool shouldRepaint(_TabPainter o) => o.tab != tab;
}

/// a soft diagonal light that travels over the panel, plus a few tiny gold sparks
class _LightPainter extends CustomPainter {
  final double t;
  _LightPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final v = (t / 0.45).clamp(0.0, 1.0); // it passes, then rests
    if (v < 1) {
      final x = -s.width * 0.6 + v * s.width * 2.2;
      c.save();
      c.clipRect(Offset.zero & s);
      c.translate(x, 0);
      c.skew(-0.35, 0);
      final r = Rect.fromLTWH(0, 0, s.width * 0.34, s.height);
      c.drawRect(
          r,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x1FFFF1C4), Color(0x00FFFFFF)]).createShader(r));
      c.restore();
    }
    for (var i = 0; i < 9; i++) {
      final ph = (t * 1.5 + i * 0.137) % 1;
      final o = Offset(((i * 73) % 97) / 97 * s.width, ((i * 41 + 13) % 89) / 89 * s.height);
      final a = sin(ph * pi);
      final len = 1.5 + 3 * a;
      final p = Paint()
        ..color = const Color(0xFFFFE9A8).withValues(alpha: 0.5 * a)
        ..strokeWidth = 1;
      c.drawLine(o - Offset(len, 0), o + Offset(len, 0), p);
      c.drawLine(o - Offset(0, len), o + Offset(0, len), p);
    }
  }

  @override
  bool shouldRepaint(_LightPainter o) => o.t != t;
}
