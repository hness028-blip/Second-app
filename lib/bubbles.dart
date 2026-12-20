// Chat bubbles that get prettier with the VIP level (VIP1-8 = tier 1-8, SVIP1-8 = tier 11-18).
// All drawn by us: colours, a moving shine from VIP4, gold edge + sparkles from VIP6,
// crown/wing ornaments for SVIP.
import 'dart:math';

import 'package:flutter/material.dart';

import 'fx.dart' show vipColors;

class _Look {
  final List<Color> colors;
  final Color border;
  final double glow;
  final bool shine, sparkles, crown;
  const _Look(this.colors, this.border, this.glow, this.shine, this.sparkles, this.crown);
}

_Look _look(int tier) {
  // basic for normal users, then a clear step up with every level: VIP1-3 calm single colours,
  // VIP4-5 two-colour + moving shine, VIP6-8 rich jewel colours + gold edge + sparkles,
  // SVIP1-8 the best: deep jewel gradients, gold edge, sparkles, crown from SVIP3
  if (tier <= 0) return const _Look([Color(0x55000000), Color(0x55000000)], Colors.transparent, 0, false, false, false);
  final svip = tier > 10;
  final lv = (svip ? tier - 10 : tier).clamp(1, 8);
  const vip = [
    [Color(0xFF4B5563), Color(0xFF374151)], // VIP1 slate
    [Color(0xFF0F766E), Color(0xFF115E59)], // VIP2 teal
    [Color(0xFF1D4ED8), Color(0xFF1E3A8A)], // VIP3 blue
    [Color(0xFF6D28D9), Color(0xFF1D4ED8)], // VIP4 purple-blue
    [Color(0xFFBE185D), Color(0xFF6D28D9)], // VIP5 magenta-purple
    [Color(0xFFB91C1C), Color(0xFF7C2D12)], // VIP6 ruby
    [Color(0xFF047857), Color(0xFFB8862B)], // VIP7 emerald-gold
    [Color(0xFFB8862B), Color(0xFF7C2D12)], // VIP8 royal gold
  ];
  const sv = [
    [Color(0xFF7A2CFF), Color(0xFF2C6BFF)],
    [Color(0xFF00B7C2), Color(0xFF7A2CFF)],
    [Color(0xFFFF4FA3), Color(0xFF7A2CFF)],
    [Color(0xFFFF8A2C), Color(0xFFB0124F)],
    [Color(0xFFE9B949), Color(0xFFB0124F)],
    [Color(0xFFFFD45E), Color(0xFF7A2CFF)],
    [Color(0xFFFFE9A8), Color(0xFFE08A1E), Color(0xFF7A2CFF)],
    [Color(0xFFFFF3C4), Color(0xFFFF7A00), Color(0xFFB0124F)],
  ];
  final base = svip ? sv[lv - 1] : vip[lv - 1];
  // low levels stay softer / more see-through; higher levels get fuller colour
  final dark = svip ? 0.3 : (lv <= 3 ? 0.45 : 0.35);
  final alpha = svip ? 0.9 : (lv <= 3 ? 0.7 : 0.85);
  final cols = [for (final c in base) Color.lerp(c, Colors.black, dark)!.withValues(alpha: alpha)];
  final border = svip
      ? const Color(0xFFFFE08A)
      : (lv >= 6 ? const Color(0xFFFFD45E) : (lv >= 4 ? base.first.withValues(alpha: 0.9) : base.first.withValues(alpha: 0.5)));
  return _Look(cols, border, svip ? 12 : (lv >= 6 ? 8 : (lv >= 4 ? 4 : 0)), svip || lv >= 4, svip || lv >= 6, svip && lv >= 3);
}

/// Chat bubble skins in the Store: some free, some for gold, some only for VIP / SVIP
/// (the higher the level, the richer the bubble). id, name, colours, edge, price (0 = free), vip, svip.
class BubbleSkin {
  final String id, name;
  final List<Color> colors;
  final Color edge;
  final int price, vip, svip;
  final bool shine;
  const BubbleSkin(this.id, this.name, this.colors, this.edge, {this.price = 0, this.vip = 0, this.svip = 0, this.shine = false});
}

const kBubbleSkins = <BubbleSkin>[
  // free
  BubbleSkin('mint', 'Mint', [Color(0xCC0E6B5A), Color(0xCC0A3B33)], Color(0xFF5FE0C0)),
  BubbleSkin('sky', 'Sky', [Color(0xCC1E5AA8), Color(0xCC0D2A55)], Color(0xFF7FC4FF)),
  BubbleSkin('peach', 'Peach', [Color(0xCCB8543A), Color(0xCC5A2416)], Color(0xFFFFB38A)),
  BubbleSkin('lilac', 'Lilac', [Color(0xCC6A3FB0), Color(0xCC2E1758)], Color(0xFFC9A6FF)),
  // gold
  BubbleSkin('rose', 'Rose Gold', [Color(0xDDB0476A), Color(0xDD4A1226)], Color(0xFFFFC9B0), price: 5000, shine: true),
  BubbleSkin('ocean', 'Ocean', [Color(0xDD0077B6), Color(0xDD03045E)], Color(0xFF90E0EF), price: 8000, shine: true),
  BubbleSkin('sunset', 'Sunset', [Color(0xDDFF7A00), Color(0xDFC1121F)], Color(0xFFFFE08A), price: 12000, shine: true),
  BubbleSkin('emerald', 'Emerald', [Color(0xDD1E9E63), Color(0xDD064028)], Color(0xFFFFE08A), price: 15000, shine: true),
  BubbleSkin('galaxy', 'Galaxy', [Color(0xDD3A0CA3), Color(0xDD7209B7), Color(0xDD240046)], Color(0xFFF72585), price: 25000, shine: true),
  // purple / blue / red family
  BubbleSkin('amethyst', 'Amethyst', [Color(0xDD7C3AED), Color(0xDD2E1065)], Color(0xFFD8B4FE), price: 6000, shine: true),
  BubbleSkin('nightviolet', 'Night Violet', [Color(0xEE312E81), Color(0xEE1E1B4B), Color(0xEE0B0820)], Color(0xFFA5B4FC), price: 9000, shine: true),
  BubbleSkin('royalblue', 'Royal Blue', [Color(0xDD2563EB), Color(0xDD172554)], Color(0xFF93C5FD), price: 7000, shine: true),
  BubbleSkin('crimson', 'Crimson', [Color(0xDDDC2626), Color(0xDD450A0A)], Color(0xFFFCA5A5), price: 7000, shine: true),
  BubbleSkin('purpleblue', 'Purple Blue Mix', [Color(0xDD7C3AED), Color(0xDD2563EB)], Color(0xFFE0E7FF), price: 11000, shine: true),
  BubbleSkin('redpurple', 'Ruby Violet Mix', [Color(0xDDE11D48), Color(0xDD6D28D9)], Color(0xFFFFD1DC), price: 11000, shine: true),
  // VIP only (richer as the level goes up)
  BubbleSkin('v3', 'VIP Silver', [Color(0xDD6B7280), Color(0xDD1F2937)], Color(0xFFE5E7EB), vip: 3, shine: true),
  BubbleSkin('v5', 'VIP Sapphire', [Color(0xDD1D4ED8), Color(0xDD0B1F5C)], Color(0xFFBFDBFE), vip: 5, shine: true),
  BubbleSkin('v7', 'VIP Ruby', [Color(0xDDB91C1C), Color(0xDD450A0A)], Color(0xFFFFD45E), vip: 7, shine: true),
  BubbleSkin('v2p', 'VIP Deep Purple', [Color(0xEE5B21B6), Color(0xEE1E0B3D)], Color(0xFFC4B5FD), vip: 2, shine: true),
  BubbleSkin('v4b', 'VIP Midnight Blue', [Color(0xEE1E3A8A), Color(0xEE020617)], Color(0xFF60A5FA), vip: 4, shine: true),
  BubbleSkin('v6r', 'VIP Velvet Red', [Color(0xEE9F1239), Color(0xEE3B0414)], Color(0xFFFFD45E), vip: 6, shine: true),
  BubbleSkin('v8', 'VIP Royal Gold', [Color(0xEEB8862B), Color(0xEE5A3A06)], Color(0xFFFFF1B8), vip: 8, shine: true),
  // SVIP only
  BubbleSkin('s2', 'SVIP Aurora', [Color(0xEE00B7C2), Color(0xEE7A2CFF)], Color(0xFFE0FBFF), svip: 2, shine: true),
  BubbleSkin('s5', 'SVIP Phoenix', [Color(0xEEFF4F4F), Color(0xEEFF8A3D), Color(0xEE7A0A0A)], Color(0xFFFFE08A), svip: 5, shine: true),
  BubbleSkin('s8', 'SVIP Crystal Crown', [Color(0xEEFF3D7F), Color(0xEE9A3BE0), Color(0xEE40C4FF)], Color(0xFFFFF3C4), svip: 8, shine: true),
];

BubbleSkin? bubbleSkin(String id) {
  for (final b in kBubbleSkins) {
    if (b.id == id) return b;
  }
  return null;
}

class VipBubble extends StatefulWidget {
  final int tier;
  final Widget child;
  final String skin; // chat bubble skin from the Store ('' = the VIP look)
  const VipBubble({super.key, required this.tier, required this.child, this.skin = ''});
  @override
  State<VipBubble> createState() => _VipBubbleState();
}

class _VipBubbleState extends State<VipBubble> with SingleTickerProviderStateMixin {
  AnimationController? a;

  @override
  void initState() {
    super.initState();
    if (widget.tier > 0 || widget.skin.isNotEmpty) a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  }

  @override
  void dispose() {
    a?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sk = bubbleSkin(widget.skin);
    final l = sk == null
        ? _look(widget.tier)
        : _Look(sk.colors, sk.edge, sk.shine ? 8 : 3, sk.shine, sk.svip > 0 || sk.vip >= 7, sk.svip >= 5);
    final tier = sk == null ? widget.tier : (sk.svip > 0 ? 10 + sk.svip : (sk.vip > 0 ? sk.vip : 1));
    Widget body = Container(
      padding: EdgeInsets.fromLTRB(11, 6, l.crown ? 24 : 11, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tier > 0 ? 16 : 14),
        gradient: LinearGradient(colors: l.colors),
        border: tier > 0 ? Border.all(color: l.border, width: tier > 10 ? 1.6 : 1) : null,
        boxShadow: l.glow > 0 ? [BoxShadow(color: l.border.withValues(alpha: 0.45), blurRadius: l.glow)] : null,
      ),
      child: widget.child,
    );
    if (tier <= 0) return body;
    final ctl = a;
    final svip = tier > 10;
    final lv = svip ? tier - 10 : tier;
    // every VIP / SVIP level has its own little mark on the bubble corner
    const marks = [Icons.star_rounded, Icons.favorite_rounded, Icons.music_note_rounded, Icons.diamond_rounded,
      Icons.local_fire_department_rounded, Icons.bolt_rounded, Icons.auto_awesome_rounded, Icons.workspace_premium_rounded];
    final mark = marks[(lv - 1).clamp(0, 7)];
    return Stack(clipBehavior: Clip.none, children: [
      if (ctl != null)
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AnimatedBuilder(
                animation: ctl,
                builder: (_, __) => CustomPaint(painter: _ShinePainter(ctl.value, l.sparkles)),
              ),
            ),
          ),
        ),
      body,
      if (ctl != null && (l.shine || l.sparkles))
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AnimatedBuilder(
                animation: ctl,
                builder: (_, __) => CustomPaint(painter: _ShinePainter(ctl.value, l.sparkles, top: true)),
              ),
            ),
          ),
        ),
      // SVIP: a colour ring that keeps going round the bubble edge
      if (svip && ctl != null)
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: ctl,
              builder: (_, __) => CustomPaint(painter: _RingPainter(ctl.value, l.border, lv)),
            ),
          ),
        ),
      if (ctl != null)
        Positioned(
          left: -5,
          top: -7,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: ctl,
              builder: (_, __) {
                final p = sin(ctl.value * pi * 2);
                return Transform.scale(
                  scale: 1 + 0.15 * p,
                  child: Transform.rotate(
                    angle: lv >= 5 ? 0.25 * p : 0,
                    child: Icon(mark, size: svip ? 17 : 14, color: l.border,
                        shadows: [Shadow(color: l.border.withValues(alpha: 0.9), blurRadius: 8 + 4 * p)]),
                  ),
                );
              },
            ),
          ),
        ),
      if (l.crown)
        Positioned(
          right: 2,
          top: -6,
          child: Image.asset('assets/badge_crown.png', width: 22, height: 22, errorBuilder: (_, __, ___) => const SizedBox()),
        ),
    ]);
  }
}

class _ShinePainter extends CustomPainter {
  final double v;
  final bool sparkles;
  final bool top;
  _ShinePainter(this.v, this.sparkles, {this.top = false});

  @override
  void paint(Canvas c, Size s) {
    if (!top) return;
    // a soft white band sweeping left to right
    final x = -s.height + (s.width + s.height * 2) * v;
    final p = Path()
      ..moveTo(x, 0)
      ..lineTo(x + 18, 0)
      ..lineTo(x + 18 - s.height * 0.6, s.height)
      ..lineTo(x - s.height * 0.6, s.height)
      ..close();
    c.drawPath(p, Paint()..color = Colors.white.withValues(alpha: 0.22));
    if (sparkles) {
      for (var i = 0; i < 4; i++) {
        final t = (v * 2 + i * 0.25) % 1;
        final al = sin(t * pi);
        final sx = (i * 37.0 + 11) % max(s.width, 1);
        final sy = (i * 13.0 + 4) % max(s.height, 1);
        final r = 1.2 + 2.2 * al;
        c.drawCircle(Offset(sx, sy), r, Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: al * 0.9));
      }
    }
  }

  @override
  bool shouldRepaint(_ShinePainter o) => o.v != v;
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color c;
  final int lv;
  _RingPainter(this.v, this.c, this.lv);
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16));
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 + lv * 0.15
      ..shader = SweepGradient(
        center: Alignment.center,
        transform: GradientRotation(v * pi * 2),
        colors: [c, Colors.white, const Color(0xFFFF4FA3), const Color(0xFF4FC3F7), c],
      ).createShader(Offset.zero & s);
    canvas.drawRRect(r, p);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}
