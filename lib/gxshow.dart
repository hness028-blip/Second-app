// His own cars, tiger, macaw, helicopter and paper plane (26 Dec): entries and gifts that play over the whole room.
// assets/gx_<name>_c.webp = the colours, gx_<name>_a.webp = what is see-through (two small films, 86 pictures at 20 a second),
// gx_<name>.png = the still picture for the shop. The soft light behind it is drawn here.
import 'ludo/pack.dart' show packBundle;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

const _light = {
  'flame': Color(0xFFFF6A14), 'pearl': Color(0xFFFFF6E0), 'storm': Color(0xFFFFC84A), 'king': Color(0xFFFFC84A), 'volt': Color(0xFF38A8FF),
  'vintage': Color(0xFFFFC84A), 'plane': Color(0xFF38A8FF), 'tiger': Color(0xFFFF6A14), 'macaw': Color(0xFFFFC84A), 'heli': Color(0xFFFF4D4D),
};

class GxShow extends StatefulWidget {
  final String name; // flame, tiger ...
  final String label;
  final VoidCallback onDone;
  const GxShow({super.key, required this.name, this.label = '', required this.onDone});
  @override
  State<GxShow> createState() => _GxShowState();
}

class _GxShowState extends State<GxShow> with SingleTickerProviderStateMixin {
  ui.Codec? _c, _a;
  ui.Image? _ci, _ai;
  Ticker? _t;
  double _sec = 0;
  int _n = 86, _at = -1;
  bool _busy = false, _over = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      Future<ui.Codec> one(String x) async => ui.instantiateImageCodec((await packBundle.load('assets/gx_${widget.name}_$x.webp')).buffer.asUint8List());
      final c = await one('c'), a = await one('a');
      if (!mounted) {
        c.dispose();
        a.dispose();
        return;
      }
      _c = c;
      _a = a;
      _n = min(c.frameCount, a.frameCount);
      _t = createTicker(_tick)..start();
    } catch (_) {
      _end();
    }
  }

  void _end() {
    if (_over) return;
    _over = true;
    _t?.stop();
    if (mounted) widget.onDone();
  }

  void _tick(Duration d) {
    _sec = d.inMicroseconds / 1e6;
    if (_sec > _n / 20 + .1) return _end();
    _next();
    setState(() {});
  }

  /// brings both films to the picture of this moment; a slow phone leaves pictures out instead of getting late
  Future<void> _next() async {
    if (_busy) return;
    final want = min(_n - 1, (_sec * 20).floor());
    if (_at >= want) return;
    _busy = true;
    try {
      while (_at < want) {
        final f = await Future.wait([_c!.getNextFrame(), _a!.getNextFrame()]);
        _at++;
        if (!mounted) {
          f[0].image.dispose();
          f[1].image.dispose();
          return;
        }
        final x = _ci, y = _ai;
        _ci = f[0].image;
        _ai = f[1].image;
        if (x != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            x.dispose();
            y?.dispose();
          });
        }
      }
    } catch (_) {
      _end();
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _over = true;
    _t?.dispose();
    _ci?.dispose();
    _ai?.dispose();
    _c?.dispose();
    _a?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Center(
          child: LayoutBuilder(builder: (_, box) {
            final sw = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.of(context).size.width;
            final w = box.maxHeight.isFinite ? min(sw, box.maxHeight * 3 / 4) : sw;
            return SizedBox(
              width: w,
              height: w * 4 / 3,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GxPaint(_ci, _ai, _sec, widget.name)))),
                if (widget.label.isNotEmpty)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: w * .12,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                        child: Text(widget.label, style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w800, fontSize: 13)),
                      ),
                    ),
                  ),
              ]),
            );
          }),
        ),
      );
}

/// for the test: the same painter
CustomPainter gxPainter(ui.Image? c, ui.Image? a, double t, String name) => _GxPaint(c, a, t, name);

class _GxPaint extends CustomPainter {
  final ui.Image? c, a;
  final double t;
  final String name;
  _GxPaint(this.c, this.a, this.t, this.name);

  static double _s(double a, double b, double x) {
    final v = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return v * v * (3 - 2 * v);
  }

  @override
  void paint(Canvas cv, Size z) {
    final col = _light[name] ?? const Color(0xFFFFC84A);
    final hold = _s(.7, 1.1, t) * (1 - _s(3.35, 3.8, t));
    final flash = t >= .78 ? max(0.0, 1 - (t - .78) / .35) : 0.0;
    final mid = Offset(z.width / 2, z.height * .55);
    if (hold + flash > .01) {
      final r = z.width * .62;
      // turning rays
      for (var k = 0; k < 11; k++) {
        final an = k * 2 * pi / 11 + t * (k.isEven ? .16 : -.10), wd = k.isEven ? .11 : .07;
        final p = Path()
          ..moveTo(mid.dx, mid.dy)
          ..lineTo(mid.dx + cos(an - wd) * r, mid.dy + sin(an - wd) * r)
          ..lineTo(mid.dx + cos(an + wd) * r, mid.dy + sin(an + wd) * r)
          ..close();
        cv.drawPath(
            p,
            Paint()
              ..shader = ui.Gradient.radial(mid, r, [col.withValues(alpha: (.30 * hold + .25 * flash).clamp(0.0, 1.0)), col.withValues(alpha: 0)])
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
      }
      if (name == 'king') {
        // a beam of light from above
        final top = Offset(z.width / 2, 0);
        final p = Path()
          ..moveTo(z.width * .44, 0)
          ..lineTo(z.width * .56, 0)
          ..lineTo(z.width * .86, z.height * .74)
          ..lineTo(z.width * .14, z.height * .74)
          ..close();
        cv.drawPath(
            p,
            Paint()
              ..shader = ui.Gradient.linear(top, Offset(z.width / 2, z.height * .74), [col.withValues(alpha: .42 * hold), col.withValues(alpha: 0)])
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
      }
    }
    // light on the floor
    if (name != 'plane' && name != 'heli' && name != 'macaw') {
      final v = (min(1.0, t * 1.4) * (1 - _s(3.45, 4.1, t)) * (.55 + .1 * sin(t * 7))).clamp(0.0, 1.0);
      cv.save();
      cv.translate(z.width / 2, z.height * .69);
      cv.scale(1, .22);
      cv.drawCircle(Offset.zero, z.width * .52, Paint()..shader = ui.Gradient.radial(Offset.zero, z.width * .52, [col.withValues(alpha: v), col.withValues(alpha: 0)]));
      cv.restore();
    }
    final ci = c, ai = a;
    if (ci == null || ai == null) return;
    // colours, then only where the second film is bright
    final dst = Offset.zero & z;
    // The see-through film goes in a layer of its own: on phones (Impeller) a picture with a colour filter forgets its blend
    // mode, and the gift became a black shadow (26 Dec). A layer keeps it.
    cv.saveLayer(dst, Paint());
    cv.clipRect(Rect.fromLTWH(0, 0, z.width * 10 / 540, z.width * 10 / 540), clipOp: ui.ClipOp.difference); // the frame mark in the corner
    cv.drawImageRect(ci, Rect.fromLTWH(0, 0, ci.width.toDouble(), ci.height.toDouble()), dst, Paint()..filterQuality = FilterQuality.medium);
    cv.saveLayer(dst, Paint()..blendMode = BlendMode.dstIn);
    cv.drawImageRect(
        ai,
        Rect.fromLTWH(0, 0, ai.width.toDouble(), ai.height.toDouble()),
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = const ColorFilter.matrix([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0]));
    cv.restore();
    cv.restore();
  }

  @override
  bool shouldRepaint(_GxPaint o) => true;
}
