// Video live extras: colour filters everyone sees, beauty (smooth / bright / rosy) on the host
// camera, and floating hearts when people tap the screen.
import 'dart:math';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'rtc.dart';

class LiveFilter {
  final String name;
  final List<double>? m; // 4x5 colour matrix, null = normal
  final Color dot;
  const LiveFilter(this.name, this.m, this.dot);
}

const kLiveFilters = <LiveFilter>[
  LiveFilter('Normal', null, Colors.white),
  LiveFilter('Bright', [1.15, 0, 0, 0, 18, 0, 1.15, 0, 0, 18, 0, 0, 1.15, 0, 18, 0, 0, 0, 1, 0], Color(0xFFFFF59D)),
  LiveFilter('Warm', [1.12, 0, 0, 0, 12, 0, 1.03, 0, 0, 4, 0, 0, 0.88, 0, -6, 0, 0, 0, 1, 0], Color(0xFFFFB74D)),
  LiveFilter('Cool', [0.9, 0, 0, 0, -4, 0, 1.0, 0, 0, 4, 0, 0, 1.15, 0, 14, 0, 0, 0, 1, 0], Color(0xFF64B5F6)),
  LiveFilter('Pink', [1.12, 0.05, 0, 0, 14, 0, 0.96, 0, 0, 0, 0.05, 0, 1.06, 0, 12, 0, 0, 0, 1, 0], Color(0xFFF48FB1)),
  LiveFilter('Vintage', [0.62, 0.32, 0.08, 0, 14, 0.22, 0.68, 0.06, 0, 8, 0.18, 0.26, 0.48, 0, 0, 0, 0, 0, 1, 0],
      Color(0xFFBCAAA4)),
  LiveFilter('Drama', [1.35, 0, 0, 0, -30, 0, 1.35, 0, 0, -30, 0, 0, 1.35, 0, -30, 0, 0, 0, 1, 0], Color(0xFF9575CD)),
  LiveFilter('B&W', [0.33, 0.59, 0.11, 0, 0, 0.33, 0.59, 0.11, 0, 0, 0.33, 0.59, 0.11, 0, 0, 0, 0, 0, 1, 0],
      Color(0xFF9E9E9E)),
  LiveFilter('Golden', [1.2, 0.1, 0, 0, 10, 0.05, 1.05, 0, 0, 6, 0, 0, 0.7, 0, -10, 0, 0, 0, 1, 0], Color(0xFFFFD54F)),
];

Widget liveFiltered(Widget video, int f) {
  final m = kLiveFilters[f.clamp(0, kLiveFilters.length - 1)].m;
  if (m == null) return video;
  return ColorFiltered(colorFilter: ColorFilter.matrix(m), child: video);
}

/// Beauty settings for the host camera (kept while the app runs).
class Beauty {
  static bool on = true;
  static double smooth = 0.6, light = 0.5, red = 0.2;
  static bool colour = true;

  static Future<void> apply() async {
    final e = Rtc.engine;
    if (e == null) return;
    try {
      await e.setBeautyEffectOptions(
          enabled: on,
          options: BeautyOptions(
            lighteningContrastLevel: LighteningContrastLevel.lighteningContrastNormal,
            lighteningLevel: light,
            smoothnessLevel: smooth,
            rednessLevel: red,
            sharpnessLevel: 0.3,
          ));
    } catch (_) {}
    try {
      await e.setColorEnhanceOptions(
          enabled: colour, options: const ColorEnhanceOptions(strengthLevel: 0.5, skinProtectLevel: 1.0));
    } catch (_) {}
  }
}

/// Host panel: colour filters + beauty sliders. [onFilter] saves the filter for everyone.
void showLiveTools(BuildContext context, int current, ValueChanged<int> onFilter) {
  var cur = current;
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF16121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        Widget slider(String label, double v, ValueChanged<double> ch) => Row(children: [
              SizedBox(width: 70, child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700))),
              Expanded(
                child: Slider(
                    value: v,
                    activeColor: const Color(0xFFFF4FA3),
                    onChanged: Beauty.on ? (x) => set(() => ch(x)) : null,
                    onChangeEnd: (_) => Beauty.apply()),
              ),
            ]);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Filters', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            SizedBox(
              height: 74,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (var i = 0; i < kLiveFilters.length; i++)
                  GestureDetector(
                    onTap: () {
                      set(() => cur = i);
                      onFilter(i);
                    },
                    child: Container(
                      width: 62,
                      margin: const EdgeInsets.only(right: 8),
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(colors: [Colors.white, kLiveFilters[i].dot]),
                            border: Border.all(color: cur == i ? const Color(0xFFFF4FA3) : Colors.white24, width: cur == i ? 3 : 1),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(kLiveFilters[i].name,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cur == i ? const Color(0xFFFF4FA3) : Colors.white70)),
                      ]),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const Text('Beauty', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const Spacer(),
              Switch(
                  value: Beauty.on,
                  activeColor: const Color(0xFFFF4FA3),
                  onChanged: (v) {
                    set(() => Beauty.on = v);
                    Beauty.apply();
                  }),
            ]),
            slider('Smooth', Beauty.smooth, (x) => Beauty.smooth = x),
            slider('Fair', Beauty.light, (x) => Beauty.light = x),
            slider('Rosy', Beauty.red, (x) => Beauty.red = x),
            Row(children: [
              const Text('Vivid colours', style: TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Switch(
                  value: Beauty.colour,
                  activeColor: const Color(0xFFFF4FA3),
                  onChanged: (v) {
                    set(() => Beauty.colour = v);
                    Beauty.apply();
                  }),
            ]),
          ]),
        );
      },
    ),
  );
}

/// Floating hearts that rise from the bottom right and fade (TikTok style).
class HeartsLayer extends StatefulWidget {
  const HeartsLayer({super.key});
  @override
  State<HeartsLayer> createState() => HeartsLayerState();
}

class _Heart {
  final AnimationController c;
  final double drift, size;
  final Color color;
  _Heart(this.c, this.drift, this.size, this.color);
}

class HeartsLayerState extends State<HeartsLayer> with TickerProviderStateMixin {
  final _h = <_Heart>[];
  final _r = Random();
  static const _cols = [Color(0xFFFF4F8B), Color(0xFFFF7EB3), Color(0xFFFFD54F), Color(0xFFB388FF), Color(0xFF4FC3F7), Color(0xFFFF6E40)];

  void burst([int n = 3]) {
    for (var i = 0; i < n; i++) {
      final c = AnimationController(vsync: this, duration: Duration(milliseconds: 1800 + _r.nextInt(900)));
      final h = _Heart(c, (_r.nextDouble() - 0.5) * 90, 22 + _r.nextDouble() * 16, _cols[_r.nextInt(_cols.length)]);
      c.addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          setState(() => _h.remove(h));
          c.dispose();
        }
      });
      Future.delayed(Duration(milliseconds: i * 120), () {
        if (mounted) c.forward();
      });
      setState(() => _h.add(h));
    }
  }

  @override
  void dispose() {
    for (final h in _h) {
      h.c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(children: [
          for (final h in _h)
            AnimatedBuilder(
              animation: h.c,
              builder: (_, __) {
                final v = h.c.value;
                return Positioned(
                  right: 30 + h.drift * sin(v * pi * 2) * 0.5 + h.drift * v * 0.5,
                  bottom: 90 + v * 320,
                  child: Opacity(
                    opacity: (v < 0.15 ? v / 0.15 : (1 - v) * 1.15).clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: v < 0.15 ? 0.4 + v * 4 : 1.0,
                      child: Icon(Icons.favorite_rounded, size: h.size, color: h.color,
                          shadows: [Shadow(color: h.color.withValues(alpha: 0.6), blurRadius: 10)]),
                    ),
                  ),
                );
              },
            ),
        ]),
      );
}
