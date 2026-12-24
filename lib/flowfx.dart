import 'flavor.dart';
import 'mega.dart';
import 'svga.dart' show vibeTurn;
// Real moving looks for frames and mic waves (no more still pictures that only shake).
import 'dart:math';

import 'package:flutter/material.dart';

/// Mic wave styles: key -> [style, main colour, second colour]
final kWaveStyles = <String, List<Object>>{
  ...megaWaveStyleMap(), // 60 new waves (lib/mega.dart)
  'wave_gold': ['ripple', Color(0xFFFFD54A), Color(0xFFFF8F00)],
  'wave_purple': ['orbit', Color(0xFFA07BFF), Color(0xFFFF6EC7)],
  'wave_peach': ['ripple', Color(0xFFFF9E6B), Color(0xFFFFE0B2)],
  'wave_bars_neon': ['bars', Color(0xFF00E5FF), Color(0xFF7C4DFF)],
  'wave_bars_fire': ['bars', Color(0xFFFF5722), Color(0xFFFFD54A)],
  'wave_hearts': ['hearts', Color(0xFFFF4F8B), Color(0xFFFFB3C7)],
  'wave_stars': ['orbit', Color(0xFFFFE082), Color(0xFF80D8FF)],
  'wave_flame': ['flame', Color(0xFFFF6D00), Color(0xFFFFEA00)],
  'wave_rainbow': ['rainbow', Color(0xFFFF4081), Color(0xFF40C4FF)],
  'wave_ice': ['bars', Color(0xFFB3E5FC), Color(0xFF4FC3F7)],
  'wave_emerald': ['orbit', Color(0xFF00E676), Color(0xFFB9F6CA)],
  'wave_galaxy': ['rainbow', Color(0xFF7C4DFF), Color(0xFF18FFFF)],
};

/// Ring around a talking seat. Shows the seated user's own wave style.
class WaveRing extends StatefulWidget {
  final bool on;
  final double size;
  final String wave; // key from kWaveStyles, '' = plain
  final Color color;
  final Widget child;
  final bool music; // this person is playing music: no picked wave = a soft light glow, so people see who plays it
  const WaveRing(
      {super.key, required this.on, required this.size, required this.child, this.wave = '', this.color = const Color(0xFFFFD54A), this.music = false});
  @override
  State<WaveRing> createState() => _WaveRingState();
}

class _WaveRingState extends State<WaveRing> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    if (widget.on) a.repeat();
  }

  @override
  void didUpdateWidget(WaveRing o) {
    super.didUpdateWidget(o);
    if (widget.on && !a.isAnimating) a.repeat();
    if (!widget.on && a.isAnimating) a.stop();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = kWaveStyles[widget.wave];
    final box = widget.size + 26;
    return SizedBox(
      width: box,
      height: box,
      child: Stack(alignment: Alignment.center, children: [
        // RULE: nothing shows by itself - only a mic wave the person picked plays while they speak
        // music playing and no wave picked: a soft light ring pulses (owner 20 Dec)
        // no wave picked: a soft light ring blinks round the mic while they speak (owner 20 Dec 2:44 pm:
        // so everyone sees who is talking), a little brighter while they play music
        if (widget.on && st == null)
          AnimatedBuilder(
            animation: a,
            builder: (_, __) => CustomPaint(
              size: Size(box, box),
              painter: _WaveP(
                t: a.value,
                r: widget.size / 2,
                style: 'ripple',
                c1: Colors.white.withValues(alpha: widget.music ? 0.55 : 0.38),
                c2: const Color(0xFFFFE9A8).withValues(alpha: widget.music ? 0.45 : 0.3),
              ),
            ),
          ),
        if (widget.on && st != null)
          AnimatedBuilder(
            animation: a,
            builder: (_, __) => CustomPaint(
              size: Size(box, box),
              painter: _WaveP(
                t: a.value,
                r: widget.size / 2,
                style: (st?[0] ?? 'ripple') as String,
                c1: (st?[1] ?? widget.color) as Color,
                c2: (st?[2] ?? widget.color) as Color,
              ),
            ),
          ),
        widget.child,
      ]),
    );
  }
}

class _WaveP extends CustomPainter {
  final double t, r;
  final String style;
  final Color c1, c2;
  _WaveP({required this.t, required this.r, required this.style, required this.c1, required this.c2});

  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero);
    if (paintMegaWave(c, o, r, t, style, c1, c2)) return; // the 60 new waves
    final p = Paint()..style = PaintingStyle.stroke;
    switch (style) {
      case 'bars':
        // sound bars standing around the photo, jumping like an equalizer
        const n = 28;
        for (var i = 0; i < n; i++) {
          final ang = i / n * 2 * pi;
          final h = 3 + 9 * (0.5 + 0.5 * sin(t * 2 * pi * 2 + i * 1.7)).abs();
          final a = Offset(cos(ang), sin(ang));
          p
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round
            ..color = Color.lerp(c1, c2, i / n)!;
          c.drawLine(o + a * (r + 2), o + a * (r + 2 + h), p);
        }
        break;
      case 'orbit':
        // glowing ring + stars running around it
        p
          ..strokeWidth = 2.5
          ..shader = SweepGradient(colors: [c1, c2, c1], transform: GradientRotation(t * 2 * pi))
              .createShader(Rect.fromCircle(center: o, radius: r + 4));
        c.drawCircle(o, r + 4, p);
        for (var k = 0; k < 3; k++) {
          final ang = t * 2 * pi + k * 2 * pi / 3;
          final pos = o + Offset(cos(ang), sin(ang)) * (r + 5);
          _star(c, pos, 5.5, Color.lerp(c1, Colors.white, 0.4)!);
        }
        break;
      case 'hearts':
        for (var k = 0; k < 6; k++) {
          final tt = (t + k / 6) % 1;
          final ang = k * pi / 3 + 0.4;
          final pos = o + Offset(cos(ang), sin(ang)) * (r + 2 + tt * 12);
          _heart(c, pos, 4 + 3 * (1 - tt), Color.lerp(c1, c2, tt)!.withValues(alpha: 1 - tt));
        }
        p
          ..strokeWidth = 2.5
          ..color = c1.withValues(alpha: 0.8);
        c.drawCircle(o, r + 2 + 3 * sin(t * 2 * pi).abs(), p);
        break;
      case 'flame':
        const n = 22;
        for (var i = 0; i < n; i++) {
          final ang = i / n * 2 * pi;
          final h = 5 + 8 * (0.5 + 0.5 * sin(t * 2 * pi * 3 + i * 2.3));
          final a = Offset(cos(ang), sin(ang));
          final base = o + a * (r + 1);
          final tip = o + a * (r + 1 + h);
          p
            ..style = PaintingStyle.fill
            ..shader = LinearGradient(colors: [c1, c2.withValues(alpha: 0)]).createShader(Rect.fromPoints(base, tip));
          final side = Offset(-a.dy, a.dx) * 3;
          c.drawPath(
              Path()
                ..moveTo(base.dx + side.dx, base.dy + side.dy)
                ..lineTo(tip.dx, tip.dy)
                ..lineTo(base.dx - side.dx, base.dy - side.dy)
                ..close(),
              p);
        }
        break;
      case 'rainbow':
        for (var k = 0; k < 3; k++) {
          final tt = (t + k / 3) % 1;
          p
            ..strokeWidth = 3 * (1 - tt) + 0.5
            ..shader = SweepGradient(
                    colors: const [Colors.red, Colors.orange, Colors.yellow, Colors.green, Colors.cyan, Colors.blue, Colors.purple, Colors.red],
                    transform: GradientRotation(t * 4 * pi))
                .createShader(Rect.fromCircle(center: o, radius: r + 14));
          c.drawCircle(o, r + 2 + tt * 12, p..color = Colors.white.withValues(alpha: 1 - tt));
        }
        break;
      default:
        // ripple: three soft rings going out one after another
        for (var k = 0; k < 3; k++) {
          final tt = (t + k / 3) % 1;
          p
            ..strokeWidth = 3 * (1 - tt) + 0.6
            ..color = Color.lerp(c1, c2, tt)!.withValues(alpha: (1 - tt) * 0.9);
          c.drawCircle(o, r + 2 + tt * 12, p);
        }
    }
  }

  void _star(Canvas c, Offset o, double r, Color col) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final rr = i.isEven ? r : r * 0.35;
      final a = i * pi / 4;
      final pt = o + Offset(cos(a), sin(a)) * rr;
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    c.drawCircle(o, r * 0.9, Paint()..color = col.withValues(alpha: 0.35)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    c.drawPath(path, Paint()..color = col);
  }

  void _heart(Canvas c, Offset o, double r, Color col) {
    final p = Path()
      ..moveTo(o.dx, o.dy + r)
      ..cubicTo(o.dx - r * 2, o.dy - r * 0.4, o.dx - r * 0.6, o.dy - r * 1.6, o.dx, o.dy - r * 0.5)
      ..cubicTo(o.dx + r * 0.6, o.dy - r * 1.6, o.dx + r * 2, o.dy - r * 0.4, o.dx, o.dy + r);
    c.drawPath(p, Paint()..color = col);
  }

  @override
  bool shouldRepaint(_WaveP o) => true;
}

/// A frame picture that really flows: a light runs along the frame, a shine
/// sweeps across it and sparkles circle around. The picture itself stays still.
class FlowFrame extends StatefulWidget {
  final String pic; // asset path
  final double size;
  final Color glow;
  const FlowFrame({super.key, required this.pic, required this.size, this.glow = const Color(0xFFFFE082)});
  @override
  State<FlowFrame> createState() => _FlowFrameState();
}

class _FlowFrameState extends State<FlowFrame> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  // these three would turn pink
  static const _asIs = ['frame_blackdragon', 'frame_g_emerald', 'frame_pulse_ice'];

  @override
  Widget build(BuildContext context) => _asIs.any(widget.pic.contains) ? _frame(context) : vibeTurn(_frame(context));

  Widget _frame(BuildContext context) {
    final s = widget.size;
    if (isMegaFrame(widget.pic)) return MegaFrame(widget.pic, size: s); // the 60 new frames, drawn in code
    final img = Image.asset(widget.pic, width: s, height: s, fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => SizedBox(width: s, height: s));
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) {
        final t = a.value;
        return SizedBox(
          width: s,
          height: s,
          child: Stack(alignment: Alignment.center, children: [
            img,
            // flowing light that runs round and round the frame (only on the frame's own pixels)
            ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) => SweepGradient(
                colors: [
                  Colors.transparent,
                  widget.glow.withValues(alpha: 0.0),
                  Colors.white.withValues(alpha: 0.85),
                  widget.glow.withValues(alpha: 0.0),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.08, 0.14, 0.2, 1.0],
                transform: GradientRotation(t * 2 * pi),
              ).createShader(r),
              child: img,
            ),
            // diagonal shine sweeping across once per loop
            ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(-1.0 + t * 4 - 1.5, -1),
                end: Alignment(-0.6 + t * 4 - 1.5, 1),
                colors: [Colors.transparent, Colors.white.withValues(alpha: 0.7), Colors.transparent],
              ).createShader(r),
              child: img,
            ),
            IgnorePointer(child: CustomPaint(size: Size(s, s), painter: _Sparkle(t, widget.glow))),
          ]),
        );
      },
    );
  }
}

class _Sparkle extends CustomPainter {
  final double t;
  final Color c;
  _Sparkle(this.t, this.c);
  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero);
    final r = s.width * 0.44;
    for (var k = 0; k < 5; k++) {
      final ang = -t * 2 * pi + k * 2 * pi / 5;
      final tw = 0.5 + 0.5 * sin(t * 2 * pi * 3 + k);
      final pos = o + Offset(cos(ang), sin(ang)) * r;
      final rr = s.width * 0.025 * (0.6 + tw);
      final p = Paint()..color = Color.lerp(c, Colors.white, 0.5)!.withValues(alpha: 0.4 + 0.6 * tw);
      canvas.drawCircle(pos, rr * 1.8, Paint()..color = c.withValues(alpha: 0.25 * tw)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      final path = Path()
        ..moveTo(pos.dx, pos.dy - rr * 2)
        ..lineTo(pos.dx + rr * 0.4, pos.dy)
        ..lineTo(pos.dx, pos.dy + rr * 2)
        ..lineTo(pos.dx - rr * 0.4, pos.dy)
        ..close()
        ..moveTo(pos.dx - rr * 2, pos.dy)
        ..lineTo(pos.dx, pos.dy + rr * 0.4)
        ..lineTo(pos.dx + rr * 2, pos.dy)
        ..lineTo(pos.dx, pos.dy - rr * 0.4)
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_Sparkle o) => true;
}

/// A glossy glass mic ball for an empty seat, with a slow light sweep.
class ShineSeat extends StatefulWidget {
  final double size;
  final bool locked;
  final Color accent;
  const ShineSeat({super.key, required this.size, this.locked = false, this.accent = const Color(0xFFFFD54A)});
  @override
  State<ShineSeat> createState() => _ShineSeatState();
}

class _ShineSeatState extends State<ShineSeat> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sz = widget.size;
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => Container(
        width: sz,
        height: sz,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(
            colors: [
              widget.accent.withValues(alpha: 0.9),
              Colors.white24,
              widget.accent.withValues(alpha: 0.25),
              Colors.white24,
              widget.accent.withValues(alpha: 0.9),
            ],
            transform: GradientRotation(a.value * 2 * pi),
          ),
          boxShadow: [BoxShadow(color: widget.accent.withValues(alpha: 0.25), blurRadius: 10)],
        ),
        padding: const EdgeInsets.all(1.8),
        child: child,
      ),
      child: Container(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
              center: Alignment(-0.35, -0.45),
              colors: [Color(0x88FFFFFF), Color(0x33FFFFFF), Color(0x55000000)],
              stops: [0.0, 0.45, 1.0]),
        ),
        child: Icon(widget.locked ? Icons.lock_rounded : Icons.mic_rounded,
            color: Colors.white.withValues(alpha: 0.92), size: sz * 0.42),
      ),
    );
  }
}
