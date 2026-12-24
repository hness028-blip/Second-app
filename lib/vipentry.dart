// VIP / SVIP entry strips from his art (21 Dec): each VIP1..8 and SVIP1..8 level has its own banner
// (assets/vipent_<t>.webp, t = 1..8 VIP, 11..18 SVIP). DP in the round frame, the name on the plate.
import 'package:flutter/material.dart';

import 'flavor.dart';
import 'ui.dart';

class _Lay {
  final double aspect, cx, cy, r, l, t, rr, b;
  final bool cover; // the art has "NAME" / "Your Name" written there: paint over it
  const _Lay(this.aspect, this.cx, this.cy, this.r, this.l, this.t, this.rr, this.b, [this.cover = false]);
}

/// tier -> where the picture hole and the name plate are (fractions of the art)
const Map<int, _Lay> _kLay = {
  1: _Lay(618 / 150, 0.165, 0.49, 0.34, 0.31, 0.33, 0.85, 0.78), // Bronze Star
  2: _Lay(1099 / 150, 0.146, 0.50, 0.31, 0.30, 0.20, 0.57, 0.53, true), // Ice Crystal
  3: _Lay(1189 / 150, 0.118, 0.50, 0.34, 0.40, 0.20, 0.73, 0.67), // Royal (green)
  4: _Lay(1082 / 150, 0.148, 0.53, 0.30, 0.31, 0.27, 0.57, 0.58, true), // Queen Rose
  5: _Lay(557 / 150, 0.174, 0.52, 0.31, 0.31, 0.37, 0.83, 0.77), // Gold Crown
  6: _Lay(1139 / 150, 0.123, 0.50, 0.38, 0.34, 0.61, 0.61, 0.87, true), // Unicorn
  7: _Lay(1151 / 150, 0.117, 0.50, 0.38, 0.33, 0.59, 0.60, 0.87, true), // Tiger
  8: _Lay(1167 / 150, 0.116, 0.53, 0.33, 0.40, 0.23, 0.72, 0.63), // Lion King
  11: _Lay(580 / 150, 0.19, 0.56, 0.32, 0.31, 0.40, 0.81, 0.83), // Royal Diamond
  12: _Lay(1208 / 150, 0.116, 0.53, 0.34, 0.39, 0.23, 0.73, 0.63), // Galaxy Queen
  13: _Lay(502 / 150, 0.14, 0.43, 0.34, 0.30, 0.75, 0.57, 0.91, true), // Pink Crystal Princess
  14: _Lay(482 / 150, 0.135, 0.50, 0.33, 0.29, 0.75, 0.57, 0.91, true), // Blue Dragon Ice King
  15: _Lay(499 / 150, 0.13, 0.47, 0.36, 0.29, 0.75, 0.56, 0.91, true), // Red Ruby Queen
  16: _Lay(1075 / 150, 0.153, 0.50, 0.31, 0.32, 0.27, 0.58, 0.57, true), // Fire Dragon
  17: _Lay(525 / 150, 0.19, 0.53, 0.29, 0.32, 0.40, 0.82, 0.80), // Dragon King
  18: _Lay(440 / 150, 0.125, 0.50, 0.33, 0.27, 0.72, 0.59, 0.87, true), // Rainbow Phoenix
};

/// VIP 1..8 -> 1..8, SVIP 1..8 -> 11..18 (tierOf), or 0 when there is no art for it
/// Mehfil: another strip per level, and the two pink ones (Queen Rose, Pink Crystal) are never used
const _vibeArt = {1: 1, 2: 1, 3: 3, 4: 2, 5: 5, 6: 7, 7: 6, 8: 8, 11: 11, 12: 11, 13: 12, 14: 15, 15: 14, 16: 16, 17: 17, 18: 18};
int vipEntryArt(int tier) {
  final t = _artOf(tier);
  return kVibe ? (_vibeArt[t] ?? t) : t;
}

int _artOf(int tier) => _kLay.containsKey(tier) ? tier : (tier > 18 ? 18 : (tier > 8 && tier < 11 ? 8 : 0));

class VipEntryStrip extends StatefulWidget {
  final String name, pic;
  final int tier;
  final VoidCallback onDone;
  const VipEntryStrip({super.key, required this.name, this.pic = '', required this.tier, required this.onDone});
  @override
  State<VipEntryStrip> createState() => _VipEntryStripState();
}

class _VipEntryStripState extends State<VipEntryStrip> with SingleTickerProviderStateMixin {
  late final int art = vipEntryArt(widget.tier);
  late final AnimationController a = AnimationController(
      vsync: this, duration: Duration(milliseconds: widget.tier > 10 ? 5600 : 4800))
    ..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = _kLay[art]!;
    final sw = MediaQuery.of(context).size.width;
    var h = 58.0;
    var w = h * o.aspect;
    if (w > sw * 0.96) {
      w = sw * 0.96;
      h = w / o.aspect;
    }
    final d = o.r * 2 * h;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value;
          // slides in from the right, waits, slides out to the left; a soft shine runs over it
          final x = v < 0.12 ? (1 - Curves.easeOutCubic.transform(v / 0.12)) : (v > 0.9 ? -(v - 0.9) / 0.1 : 0.0);
          return FractionalTranslation(translation: Offset(x * 1.1, 0), child: child);
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned.fill(child: Image.asset('assets/vipent_$art.webp', fit: BoxFit.fill, gaplessPlayback: true)),
              // the picture inside the round frame
              Positioned(
                left: o.cx * w - d / 2,
                top: o.cy * h - d / 2,
                child: ClipOval(child: SizedBox(width: d, height: d, child: Avatar(widget.name, pic: widget.pic, size: d, ring: false))),
              ),
              // the name on the plate
              Positioned(
                left: o.l * w,
                top: o.t * h,
                width: (o.rr - o.l) * w,
                height: (o.b - o.t) * h,
                child: Container(
                  alignment: Alignment.center,
                  padding: EdgeInsets.symmetric(horizontal: h * 0.12),
                  decoration: o.cover
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(h),
                          gradient: const LinearGradient(colors: [Color(0xEE16081F), Color(0xEE2A0F3A), Color(0xEE16081F)]))
                      : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('${widget.name}  entered',
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            shadows: [Shadow(color: Colors.black, blurRadius: 6), Shadow(color: Color(0xAAFFD54F), blurRadius: 10)])),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
