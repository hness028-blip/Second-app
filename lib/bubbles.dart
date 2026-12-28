// Chat bubbles that get prettier with the VIP level (VIP1-8 = tier 1-8, SVIP1-8 = tier 11-18).
// All drawn by us: colours, a moving shine from VIP4, gold edge + sparkles from VIP6,
// crown/wing ornaments for SVIP.
import 'dart:math';

import 'package:flutter/material.dart';

import 'fx.dart' show vipColors;
import 'lightloop.dart';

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
  // VIP and SVIP bubbles are purple (like the VIP card / SVIP badge); SVIP deeper + gold crown; every level a little richer and brighter, gold edge like the cards
  final t = (lv - 1) / 7; // 0 at level 1 .. 1 at level 8
  final cols = svip
      ? [
          // SVIP: the purple of the SVIP badge, deeper and richer than VIP, with gold edge + crown
          Color.lerp(const Color(0xFF3A1270), const Color(0xFF6A1FC0), t)!,
          Color.lerp(const Color(0xFF5B1F9E), const Color(0xFF9A3BE0), t)!,
          Color.lerp(const Color(0xFF1E0838), const Color(0xFF3A0E6E), t)!,
        ].map((c) => c.withValues(alpha: 0.93)).toList()
      : [
          Color.lerp(const Color(0xFF2A1450), const Color(0xFF5B23B0), t)!,
          Color.lerp(const Color(0xFF4A2490), const Color(0xFF7B3AE0), t)!,
          Color.lerp(const Color(0xFF1A0C33), const Color(0xFF2E1166), t)!,
        ].map((c) => c.withValues(alpha: 0.9)).toList();
  final border = svip || lv >= 6
      ? const Color(0xFFE0B354)
      : (lv >= 4 ? const Color(0xCCE0B354) : const Color(0x88B79CFF));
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
  final String fx; // unique moving effect: rainbow, neon, hearts, fire, snow, stars, royal
  const BubbleSkin(this.id, this.name, this.colors, this.edge, {this.price = 0, this.vip = 0, this.svip = 0, this.shine = false, this.fx = ''});
}

/// 100 more bubbles (owner 20 Dec 9 pm): 20 colours x 5 looks (shine, hearts, stars, snow, neon)
List<BubbleSkin> _megaBubbles() {
  const names = ['Ruby', 'Coral', 'Amber', 'Honey', 'Lemon', 'Lime', 'Jade', 'Mint', 'Teal', 'Aqua',
    'Sky', 'Cobalt', 'Indigo', 'Violet', 'Orchid', 'Magenta', 'Berry', 'Wine', 'Cocoa', 'Steel'];
  const looks = [['', 'Shine'], ['hearts', 'Hearts'], ['stars', 'Stars'], ['snow', 'Frost'], ['neon', 'Neon']];
  final out = <BubbleSkin>[];
  for (var i = 0; i < names.length; i++) {
    final hue = i == 18 ? 20.0 : (i == 19 ? 210.0 : i * 360 / 18);
    final sat = i == 19 ? 0.25 : (i == 18 ? 0.55 : 0.85);
    final a = HSVColor.fromAHSV(0.9, hue, sat, 0.72).toColor();
    final b = HSVColor.fromAHSV(0.9, (hue + 25) % 360, sat, 0.28).toColor();
    final edge = HSVColor.fromAHSV(1, hue, 0.35, 1).toColor();
    for (var k = 0; k < looks.length; k++) {
      out.add(BubbleSkin('m_${i}_$k', '${names[i]} ${looks[k][1]}', [a, b], edge,
          price: 3000 + k * 2500 + i * 150, shine: true, fx: looks[k][0]));
    }
  }
  return out;
}

/// 60 more (owner 23 Dec): 10 colour pairs x 6 new moving looks
List<BubbleSkin> _newBubbles() {
  const cols = [
    ['Royal Violet', 0xE67A2CFF, 0xE62A0E66, 0xFFE0C8FF], ['Deep Sea', 0xE60A8DFF, 0xE6052A5C, 0xFFAEE3FF], ['Jade Night', 0xE600A884, 0xE6033B30, 0xFF9CF5DC],
    ['Golden Hour', 0xE6E0982A, 0xE65A2E06, 0xFFFFF0B8], ['Red Velvet', 0xE6D0203A, 0xE64A0612, 0xFFFFC4C4], ['Black Gold', 0xF0282018, 0xF0080605, 0xFFFFD45E],
    ['Ice White', 0xE67FA8D8, 0xE62A4468, 0xFFFFFFFF], ['Lava', 0xE6FF5A1F, 0xE65A0A05, 0xFFFFD08A], ['Forest', 0xE64C9A2A, 0xE6123A10, 0xFFD6FFA8], ['Midnight', 0xF02A3CA8, 0xF00A0F33, 0xFFB8C6FF],
  ];
  const looks = [['music', 'Music'], ['diamond', 'Diamonds'], ['thunder', 'Thunder'], ['petals', 'Petals'], ['water', 'Water'], ['aurora', 'Aurora']];
  return [
    for (var i = 0; i < cols.length; i++)
      for (var k = 0; k < looks.length; k++)
        BubbleSkin('n_${i}_$k', '${cols[i][0]} ${looks[k][1]}', [Color(cols[i][1] as int), Color(cols[i][2] as int)], Color(cols[i][3] as int),
            price: 9000 + k * 3000 + i * 500, shine: true, fx: looks[k][0]),
  ];
}

final kBubbleSkins = <BubbleSkin>[..._kBubbleSkins0, ..._megaBubbles(), ..._newBubbles()];

const _kBubbleSkins0 = <BubbleSkin>[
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
  // UNIQUE moving bubbles (owner 20 Dec): each has its own live effect, nothing like the others
  BubbleSkin('u_rainbow', 'Rainbow Flow', [Color(0xEE1A1033), Color(0xEE0B0618)], Color(0xFFFFFFFF), price: 30000, shine: true, fx: 'rainbow'),
  BubbleSkin('u_neon', 'Neon Pulse', [Color(0xEE07121F), Color(0xEE1A0420)], Color(0xFF00F0FF), price: 20000, fx: 'neon'),
  BubbleSkin('u_hearts', 'Floating Hearts', [Color(0xEEFF5C93), Color(0xEE8E1B4F)], Color(0xFFFFD1E0), price: 18000, shine: true, fx: 'hearts'),
  BubbleSkin('u_fire', 'Fire Storm', [Color(0xEEB71C1C), Color(0xEE3E0A00)], Color(0xFFFFB300), price: 35000, shine: true, fx: 'fire'),
  BubbleSkin('u_snow', 'Ice Crystal', [Color(0xEE4FC3F7), Color(0xEE0D3B66)], Color(0xFFE1F5FE), price: 22000, shine: true, fx: 'snow'),
  BubbleSkin('u_stars', 'Starry Night', [Color(0xEE0B1140), Color(0xEE000010)], Color(0xFFFFE08A), price: 28000, fx: 'stars'),
  BubbleSkin('u_royal', 'Dragon Royal Gold', [Color(0xEE3B2200), Color(0xEE120800)], Color(0xFFFFD45E), svip: 8, shine: true, fx: 'royal'),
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
    if (widget.tier > 0 || widget.skin.isNotEmpty) a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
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
        // a little see-through so the room background shows through every bubble (owner asked)
        gradient: LinearGradient(colors: [for (final c in l.colors) c.withValues(alpha: c.a * 0.72)]),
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
      if (ctl != null && sk != null && sk.fx.isNotEmpty)
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: ctl,
              builder: (_, __) => CustomPaint(painter: _FxPainter(ctl.value, sk.fx, l.border)),
            ),
          ),
        ),
      if (l.crown)
        Positioned(
          right: 2,
          top: -6,
          // owner 20 Dec: the round corner medal is NOT the same for everyone - its own colour + sign per VIP / SVIP level
          child: _tierMedal(svip, lv),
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


/// The live effect of a unique bubble: a rainbow edge running round, a pulsing neon double edge,
/// hearts / flames / snowflakes / stars floating up, or a gold sweep with little crowns.
class _FxPainter extends CustomPainter {
  final double t;
  final String fx;
  final Color edge;
  _FxPainter(this.t, this.fx, this.edge);

  void _icon(Canvas c, IconData i, Offset o, double size, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: String.fromCharCode(i.codePoint),
          style: TextStyle(fontFamily: i.fontFamily, package: i.fontPackage, fontSize: size, color: col,
              shadows: [Shadow(color: col, blurRadius: 6)])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, o - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16));
    switch (fx) {
      case 'rainbow':
      case 'royal':
        final cols = fx == 'rainbow'
            ? const [Color(0xFFFF3D3D), Color(0xFFFFD43D), Color(0xFF3DFF7A), Color(0xFF3DC8FF), Color(0xFFB03DFF), Color(0xFFFF3D3D)]
            : const [Color(0xFFFFF3C4), Color(0xFFFFB300), Color(0xFF7A4A00), Color(0xFFFFD45E), Color(0xFFFFF3C4)];
        c.drawRRect(r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..shader = SweepGradient(colors: cols, transform: GradientRotation(t * 2 * pi)).createShader(Offset.zero & s));
        if (fx == 'royal') {
          for (var k = 0; k < 2; k++) {
            final x = ((t + k * 0.5) % 1) * s.width;
            _icon(c, Icons.workspace_premium_rounded, Offset(x, -4), 11, const Color(0xFFFFD45E));
          }
        }
      case 'neon':
        final p = 0.5 + 0.5 * sin(t * 2 * pi * 2);
        c.drawRRect(r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFF00F0FF)
          ..maskFilter = MaskFilter.blur(BlurStyle.solid, 2 + 4 * p));
        c.drawRRect(r.deflate(3), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFFFF2BD6).withValues(alpha: 0.5 + 0.5 * (1 - p)));
      case 'thunder':
        // lightning that jumps along the edge
        for (var k = 0; k < 2; k++) {
          final x0 = ((t * 1.3 + k * 0.5) % 1) * s.width;
          final y = k == 0 ? 0.0 : s.height;
          final path = Path()..moveTo(x0, y);
          for (var j = 1; j <= 5; j++) {
            path.lineTo(min(s.width, x0 + j * 7.0), y + (j.isEven ? -3.5 : 3.5) * (0.5 + 0.5 * sin(t * 40 + j)));
          }
          c.drawPath(path, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = Colors.white
            ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 3));
        }
        c.drawRRect(r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = edge.withValues(alpha: 0.5 + 0.5 * sin(t * 2 * pi * 3).abs()));
      case 'water':
        // waves at the bottom and air bubbles going up
        c.save();
        c.clipRRect(r);
        for (var k = 0; k < 2; k++) {
          final path = Path()..moveTo(0, s.height);
          for (var x = 0.0; x <= s.width + 4; x += 4) {
            path.lineTo(x, s.height - 4 - 2.2 * sin(x / 11 + t * 2 * pi * (k == 0 ? 1 : -1) + k * 2));
          }
          path
            ..lineTo(s.width + 4, s.height)
            ..close();
          c.drawPath(path, Paint()..color = edge.withValues(alpha: 0.28));
        }
        for (var k = 0; k < 6; k++) {
          final ph = (t + k / 6) % 1;
          c.drawCircle(Offset(s.width * (0.1 + 0.16 * k), s.height * (1 - ph)), 1.4 + (k % 3) * 0.7, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Colors.white.withValues(alpha: 0.7 * (1 - ph)));
        }
        c.restore();
      case 'aurora':
        // soft coloured light that flows through the bubble
        c.save();
        c.clipRRect(r);
        final rect = Offset.zero & s;
        c.drawRect(rect, Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
              begin: Alignment(-1 + 2 * sin(t * 2 * pi), -1), end: Alignment(1 + 2 * sin(t * 2 * pi), 1),
              colors: const [Color(0x0063FFB4), Color(0x4463FFB4), Color(0x446A9CFF), Color(0x44B06CFF), Color(0x00B06CFF)]).createShader(rect));
        c.restore();
        c.drawRRect(r, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..shader = SweepGradient(colors: const [Color(0xFF63FFB4), Color(0xFF6A9CFF), Color(0xFFB06CFF), Color(0xFF63FFB4)], transform: GradientRotation(t * 2 * pi)).createShader(rect));
      default:
        final icon = switch (fx) {
          'music' => Icons.music_note_rounded,
          'diamond' => Icons.diamond_rounded,
          'petals' => Icons.local_florist_rounded,
          'hearts' => Icons.favorite_rounded,
          'fire' => Icons.local_fire_department_rounded,
          'snow' => Icons.ac_unit_rounded,
          _ => Icons.star_rounded,
        };
        final col = switch (fx) {
          'music' || 'diamond' || 'petals' => edge,
          'hearts' => const Color(0xFFFFB3CF),
          'fire' => const Color(0xFFFFB300),
          'snow' => Colors.white,
          _ => const Color(0xFFFFE08A),
        };
        for (var k = 0; k < 5; k++) {
          final ph = (t + k / 5) % 1;
          final x = s.width * (0.12 + 0.19 * k);
          final y = fx == 'stars' ? s.height * (0.2 + 0.6 * ((k * 37) % 10) / 10) : s.height - ph * (s.height + 10);
          final a = fx == 'stars' ? (0.3 + 0.7 * (0.5 + 0.5 * sin((t + k * 0.2) * 2 * pi))) : (1 - ph);
          _icon(c, icon, Offset(x + (fx == 'stars' ? 0 : 3 * sin(ph * 6)), y), fx == 'stars' ? 7 : 9, col.withValues(alpha: a.clamp(0.0, 1.0)));
        }
    }
  }

  @override
  bool shouldRepaint(_FxPainter o) => true;
}


/// round corner medal of a chat bubble: same size for all, own colours + sign for each VIP / SVIP level
Widget _tierMedal(bool svip, int lv) {
  const vipCols = [
    [Color(0xFFB0BEC5), Color(0xFF546E7A)], [Color(0xFF80DEEA), Color(0xFF00838F)], [Color(0xFFA5D6A7), Color(0xFF2E7D32)],
    [Color(0xFF90CAF9), Color(0xFF1565C0)], [Color(0xFFCE93D8), Color(0xFF6A1B9A)], [Color(0xFFFFAB91), Color(0xFFD84315)],
    [Color(0xFFF48FB1), Color(0xFFAD1457)], [Color(0xFFFFE082), Color(0xFFFF8F00)],
  ];
  const svipCols = [
    [Color(0xFFE1BEE7), Color(0xFF4A148C)], [Color(0xFFB3E5FC), Color(0xFF311B92)], [Color(0xFFC8E6C9), Color(0xFF1B5E20)],
    [Color(0xFFFFCDD2), Color(0xFF880E4F)], [Color(0xFFFFE0B2), Color(0xFFBF360C)], [Color(0xFFFFF59D), Color(0xFF6A1B9A)],
    [Color(0xFFFFD54F), Color(0xFF3E2723)], [Color(0xFFFFFFFF), Color(0xFFFF4081)],
  ];
  const signs = [Icons.star_rounded, Icons.favorite_rounded, Icons.local_florist_rounded, Icons.diamond_rounded,
    Icons.local_fire_department_rounded, Icons.bolt_rounded, Icons.auto_awesome_rounded, Icons.workspace_premium_rounded];
  final i = (lv - 1).clamp(0, 7);
  final c = (svip ? svipCols : vipCols)[i];
  return Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [c[0], c[1]]),
      border: Border.all(color: svip ? const Color(0xFFFFD45E) : Colors.white70, width: svip ? 1.6 : 1),
      boxShadow: [BoxShadow(color: c[0].withValues(alpha: 0.7), blurRadius: svip ? 8 : 4)],
    ),
    alignment: Alignment.center,
    child: Icon(signs[i], size: 13, color: Colors.white, shadows: const [Shadow(color: Colors.black54, blurRadius: 2)]),
  );
}
