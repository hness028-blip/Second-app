// Plays the real effects made from the owner's SVGA / MP4 files.
// Each effect is a sprite sheet (assets/fx_*.png) + frame info (assets/fx_*.json).
import 'ludo/pack.dart' show packBundle;
import 'dart:convert';
import 'dart:ui' as ui;

import 'codeentry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'gxshow.dart' show GxShow;
import 'svga.dart';

class _Sheet {
  final ui.Image img;
  final int n, cols, w, h, fps;
  _Sheet(this.img, this.n, this.cols, this.w, this.h, this.fps);
}

final Map<String, Future<_Sheet>> _cache = {};

Future<_Sheet> _load(String name) => _cache.putIfAbsent(name, () async {
      final info = jsonDecode(await packBundle.loadString('assets/$name.json'));
      final data = await packBundle.load('assets/$name.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final fr = await codec.getNextFrame();
      return _Sheet(fr.image, info['n'], info['cols'], info['w'], info['h'], info['fps']);
    });

/// gift picture / car key -> effect sheet
const kFxCars = {
  // every car plays its OWN real frame-by-frame animation
  'car1': 'svga:car_real', 'car2': 'svga:gift_fx_car_ruby', 'car3': 'svga:gift_car', 'car4': 'fx_car_pink',
  'xcar_gold': 'fx_car_gold', 'xcar_ruby': 'fx_car_ruby', 'xcar_sapphire': 'fx_car_sapphire',
  'xcar_emerald': 'fx_car_emerald', 'xcar_pink': 'fx_car_pink', 'xcar_black': 'fx_car_black',
  'xcar_silver': 'fx_car_silver',
  'car_jet': 'webp:ga_jet', 'car_yacht': 'webp:ga_yacht_l',
  'ride_lioncub': 'webp:ga_lion_s', 'ride_lion': 'webp:ga_lion_m', 'ride_lionrun': 'webp:ga_lionrun',
  'ride_lionking': 'webp:ga_lion_l', 'ride_babydragon': 'webp:ga_dragon_s', 'ride_firedragon': 'webp:ga_dragon_m',
  'ride_dragonking': 'webp:ga_dragon_l', 'ride_yacht_s': 'webp:ga_yacht_s', 'ride_yacht_m': 'webp:ga_yacht_m',
  'ride_rocket': 'webp:ga_rkt_l', 'ride_rocket_s': 'webp:ga_rkt_s', 'ride_rocket_m': 'webp:ga_rkt_m',
  'ride_rocket_b': 'webp:ga_rkt_b',
  'syacht_gold': 'svga:yacht_real', 'syacht_rose': 'svga:yacht_rose',
  'xchariot_gold': 'fx_chariot_gold', 'xchariot_silver': 'fx_chariot_silver',
  'xchariot_rose': 'fx_chariot_rose', 'xchariot_sapphire': 'fx_chariot_sapphire',
  // our own live-drawn entries (lib/codeentry.dart)
  // his own pictures (26 Dec), lib/gxshow.dart
  'gxe_flame': 'gx:flame',
  'gxe_pearl': 'gx:pearl',
  'gxe_storm': 'gx:storm',
  'gxe_king': 'gx:king',
  'gxe_volt': 'gx:volt',
  'gxe_vintage': 'gx:vintage',
  'gxe_plane': 'gx:plane',
  'gxe_tiger': 'gx:tiger',
  'gxe_macaw': 'gx:macaw',
  'gxe_heli': 'gx:heli',
  'xe_comet': 'code:comet', 'xe_wings': 'code:wings', 'xe_portal': 'code:portal',
  'xe_thunder': 'code:thunder', 'xe_carpet': 'code:carpet', 'xe_galaxy': 'code:galaxy',
};

String? sheetForPic(String pic) {
  if (!pic.endsWith('_icon')) return null;
  if (pic.startsWith('svga_')) return 'svga:${pic.substring(5, pic.length - 5)}';
  // luxury effects are bundled SVGA files (assets/svga/gift_fx_*.svga)
  if (pic == 'fx_lion_icon') return 'svga:lion_real';
  if (pic == 'fx_lion_ice_icon') return 'svga:lion_ice';
  if (pic.startsWith('fx_car_')) return 'svga:car_real';
  if (pic == 'gift_car_icon' || pic == 'car_icon') return 'svga:car_real';
  if (pic.startsWith('fx_')) return 'svga:gift_${pic.substring(0, pic.length - 5)}';
  return null;
}

class SheetFx extends StatefulWidget {
  final String name;
  final String label;
  final VoidCallback onDone;
  const SheetFx({super.key, required this.name, this.label = '', required this.onDone});
  @override
  State<SheetFx> createState() => _SheetFxState();
}

class _SheetFxState extends State<SheetFx> with SingleTickerProviderStateMixin {
  _Sheet? s;
  AnimationController? a;

  @override
  void initState() {
    super.initState();
    if (widget.name.startsWith('svga:') || widget.name.startsWith('code:') || widget.name.startsWith('gx:')) return;
    if (widget.name.startsWith('webp:')) {
      // moving picture (animated webp): plays a few seconds, then done
      Future.delayed(const Duration(milliseconds: 5200), () {
        if (mounted) widget.onDone();
      });
      return;
    }
    // every fx_ sheet also exists as a smooth 30 fps SVGA (svga/fx_*.svga)
    loadSvga(widget.name).then((m) {
      if (!mounted) return;
      if (m != null) {
        setState(() => useSvga = true);
      } else {
        _sheet();
      }
    }).catchError((_) => _sheet());
  }

  bool useSvga = false;

  void _sheet() {
    _load(widget.name).then((v) {
      if (!mounted) return;
      a = AnimationController(vsync: this, duration: Duration(milliseconds: v.n * 1000 ~/ v.fps))
        ..addListener(() => setState(() {}))
        ..forward().whenComplete(widget.onDone);
      setState(() => s = v);
    }).catchError((_) => widget.onDone());
  }

  @override
  void dispose() {
    a?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => vibeTurn(_fx(context)); // Mehfil: same animation, its own colours

  Widget _fx(BuildContext context) {
    if (widget.name.startsWith('gx:')) return GxShow(name: widget.name.substring(3), label: widget.label, onDone: widget.onDone);
    if (widget.name.startsWith('code:')) {
      return CodeEntry(type: widget.name.substring(5), label: widget.label, onDone: widget.onDone);
    }
    if (widget.name.startsWith('svga:')) {
      return SvgaFx(name: widget.name.substring(5), label: widget.label, onDone: widget.onDone);
    }
    if (widget.name.startsWith('webp:')) {
      return IgnorePointer(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Image.asset('assets/${widget.name.substring(5)}.webp', gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
            if (widget.label.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                child: Text(widget.label,
                    style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w800, fontSize: 13)),
              ),
          ]),
        ),
      );
    }
    if (useSvga) return SvgaFx(name: widget.name, label: widget.label, onDone: widget.onDone);
    final v = s;
    if (v == null || a == null) return const SizedBox.shrink();
    final i = (a!.value * (v.n - 1)).round();
    final fade = a!.value > 0.9 ? (1 - a!.value) * 10 : 1.0;
    return IgnorePointer(
      child: Center(
        child: Opacity(
          opacity: fade.clamp(0.0, 1.0),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            LayoutBuilder(builder: (_, box) {
              final w = box.maxWidth.isFinite ? box.maxWidth : 360.0;
              return CustomPaint(size: Size(w, w * v.h / v.w), painter: _P(v, i));
            }),
            if (widget.label.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(14)),
                child: Text(widget.label,
                    style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w800, fontSize: 13)),
              ),
          ]),
        ),
      ),
    );
  }
}

class _P extends CustomPainter {
  final _Sheet s;
  final int i;
  _P(this.s, this.i);
  @override
  void paint(Canvas c, Size size) {
    final r = i ~/ s.cols, col = i % s.cols;
    final src = Rect.fromLTWH((col * s.w).toDouble(), (r * s.h).toDouble(), s.w.toDouble(), s.h.toDouble());
    c.drawImageRect(s.img, src, Offset.zero & size, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(_P o) => o.i != i;
}

/// Entry effect: an owned moving car / chariot, else SVIP7+ chariot, SVIP4+ gold supercar.
String? entrySheet(String car, int svip, {int vip = 0}) {
  final c = kFxCars[car];
  if (c != null) return c;
  if (car.startsWith('xe_') && car.contains('~')) return 'code:${car.substring(3)}'; // the 100 new entries
  if (car.isNotEmpty) return null; // an old picture car, or 'none' (entry turned off): no effect
  // nothing picked: the entry that comes with VIP / SVIP plays by itself
  if (svip >= 7) return 'fx_chariot_gold';
  if (svip >= 4) return 'svga:car_real';
  if (svip >= 1) return 'fx_chariot_sapphire';
  if (vip >= 8) return 'fx_car_gold';
  if (vip >= 6) return 'fx_car_sapphire';
  if (vip >= 4) return 'fx_car_silver';
  return null;
}
