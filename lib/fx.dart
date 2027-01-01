// Looks and motion: themes, VIP/SVIP/level badges, shine, pulse rings,
// our own drawn emoji set and live gift effects (3D flip, bounce, sparkles).
import 'giftfly.dart';
import 'dart:math';

import 'svga.dart';
import 'package:flutter/material.dart';
import 'flavor.dart';
import 'svippage.dart' show SvipEntryStrip, SvipPage;
import 'sheetfx.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'state.dart';
import 'lvkeep.dart' show LvSeen;
import 'giftanim.dart';
import 'ui.dart';
import 'flowfx.dart';
import 'roomplus.dart' show playBig;
import 'social.dart' show ShinyName;
import 'me.dart' show kFrames, kSeats, badgeSvga, platePic;
import 'vibe.dart' show myFamLevel;
import 'lightloop.dart';

// ------------------------------------------------------------------ themes
class AppSkin {
  final String name;
  final Color bg;
  final Color card;
  final Color accent;
  final List<Color> grad;
  const AppSkin(this.name, this.bg, this.card, this.accent, this.grad);
}

const kSkins = [
  AppSkin('Night Gold', Color(0xFF0B0A12), Color(0xFF17151F), Color(0xFFF5C04A),
      [Color(0xFF2B1D45), Color(0xFF0B0A12)]),
  AppSkin('Royal Purple', Color(0xFF120824), Color(0xFF1E1236), Color(0xFFB57BFF),
      [Color(0xFF4A1C8C), Color(0xFF120824)]),
  AppSkin('Ocean Blue', Color(0xFF06121F), Color(0xFF0E2236), Color(0xFF3FC3FF),
      [Color(0xFF0D4C7A), Color(0xFF06121F)]),
  if (kVibe)
    AppSkin('Royal Sapphire', Color(0xFF061026), Color(0xFF0E1D3C), Color(0xFF5AA9FF), [Color(0xFF17408C), Color(0xFF061026)])
  else
  AppSkin('Rose Pink', Color(0xFF1A0811), Color(0xFF2A1220), Color(0xFFFF5C9A),
      [Color(0xFF7A1446), Color(0xFF1A0811)]),
  AppSkin('Emerald', Color(0xFF051510), Color(0xFF0E241C), Color(0xFF2EE6A6),
      [Color(0xFF0D5C43), Color(0xFF051510)]),
  AppSkin('Sunset', Color(0xFF1A0C05), Color(0xFF2A160C), Color(0xFFFF8A3D),
      [Color(0xFF8A3210), Color(0xFF1A0C05)]),
  // VIBE WORLD's own look: smooth shiny dark teal with gold (like the Yumi reference)
  AppSkin('Vibe Teal', Color(0xFF071F1D), Color(0xFF103632), Color(0xFFF5C04A),
      [Color(0xFF16564F), Color(0xFF071F1D)]),
];

class Skin {
  static final now = ValueNotifier<int>(0);
  static AppSkin get s => kSkins[now.value.clamp(0, kSkins.length - 1)];

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    now.value = p.getInt('skin') ?? (kVibe ? 6 : 0);
  }

  static Future<void> set(int i) async {
    now.value = i;
    final p = await SharedPreferences.getInstance();
    await p.setInt('skin', i);
  }
}

/// Moving glow background in the current theme.
class SkinBg extends StatefulWidget {
  final Widget child;
  const SkinBg({super.key, required this.child});
  @override
  State<SkinBg> createState() => _SkinBgState();
}

class _SkinBgState extends State<SkinBg> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(seconds: 9))
    ..repeat(reverse: true);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Skin.s;
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.8 + a.value * 1.6, -0.9 + a.value * 0.5),
            radius: 1.3,
            colors: s.grad,
          ),
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Themes')),
      body: ValueListenableBuilder<int>(
        valueListenable: Skin.now,
        builder: (_, cur, __) => GridView.count(
          crossAxisCount: 2,
          padding: const EdgeInsets.all(14),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.1,
          children: [
            for (var i = 0; i < kSkins.length; i++)
              GestureDetector(
                onTap: () => Skin.set(i),
                child: Glossy(
                  colors: [kSkins[i].grad.first, kSkins[i].bg],
                  border: i == cur ? kSkins[i].accent : Colors.white12,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(i == cur ? Icons.check_circle_rounded : Icons.palette_rounded,
                        color: kSkins[i].accent, size: 40),
                    const SizedBox(height: 8),
                    Text(kSkins[i].name, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ glossy 3D card + shine
class Glossy extends StatelessWidget {
  final Widget child;
  final List<Color> colors;
  final Color border;
  final double radius;
  final EdgeInsets padding;
  const Glossy(
      {super.key,
      required this.child,
      required this.colors,
      this.border = Colors.white12,
      this.radius = 20,
      this.padding = const EdgeInsets.all(12)});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: border, width: 1.4),
        boxShadow: [
          BoxShadow(color: colors.first.withValues(alpha: 0.45), blurRadius: 16, offset: const Offset(0, 8)),
          const BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(children: [
          // top gloss
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 30,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.white.withValues(alpha: 0.22), Colors.white.withValues(alpha: 0.0)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Padding(padding: padding, child: Shine(child: child)),
        ]),
      ),
    );
  }
}

/// A light streak that keeps sliding over the child.
class Shine extends StatefulWidget {
  final Widget child;
  final Duration every;
  const Shine({super.key, required this.child, this.every = const Duration(milliseconds: 2600)});
  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: widget.every)..repeat();

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (r) {
          final x = -1.5 + a.value * 3.0;
          return LinearGradient(
            begin: Alignment(x - 0.4, -1),
            end: Alignment(x + 0.4, 1),
            colors: [Colors.transparent, Colors.white.withValues(alpha: 0.35), Colors.transparent],
            stops: const [0.35, 0.5, 0.65],
          ).createShader(r);
        },
        child: child,
      ),
    );
  }
}

/// Glowing ring that pulses while [on] (someone speaking).
class PulseRing extends StatefulWidget {
  final bool on;
  final double size;
  final Color color;
  final Widget child;
  const PulseRing({super.key, required this.on, required this.size, required this.child, this.color = kGold});
  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      LightLoop(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size + 22,
      height: widget.size + 22,
      child: Stack(alignment: Alignment.center, children: [
        if (widget.on)
          AnimatedBuilder(
            animation: a,
            builder: (_, __) => Container(
              width: widget.size + 4 + a.value * 18,
              height: widget.size + 4 + a.value * 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: widget.color.withValues(alpha: 1 - a.value), width: 3),
              ),
            ),
          ),
        widget.child,
      ]),
    );
  }
}

/// Only the running light of a badge picture, exactly in the shape of that picture: lies on top of the picture itself.
class GleamPic extends StatelessWidget {
  final String asset;
  final Animation<double> a;
  final double strength;
  const GleamPic(this.asset, this.a, {super.key, this.strength = 0.6});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, child) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(-2.2 + a.value * 4.4, -0.4),
            end: Alignment(-1.6 + a.value * 4.4, 0.4),
            colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: strength), Colors.white.withValues(alpha: 0)],
          ).createShader(r),
          child: child,
        ),
        child: Image.asset(asset, fit: BoxFit.fill, gaplessPlayback: true),
      );
}

/// The owner's dragon slides 1..9. In 7 (top) and 9 (top, left, bottom) the dragon runs out of its own picture and ended
/// in a hard straight edge (owner's screenshot, 1 Jan): there it fades out softly.
Widget entrySlideArt(int t) {
  Widget w = Image.asset('assets/entry_slide_$t.webp', fit: BoxFit.fill, gaplessPlayback: true);
  Widget fade(Widget c, Alignment from, Alignment to, double a, double b) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (r) => LinearGradient(begin: from, end: to, colors: const [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)], stops: [0, a, 1 - b, 1]).createShader(r),
        child: c,
      );
  if (t == 7) w = fade(w, Alignment.topCenter, Alignment.bottomCenter, .12, .01);
  if (t == 9) w = fade(fade(w, Alignment.topCenter, Alignment.bottomCenter, .12, .24), Alignment.centerLeft, Alignment.centerRight, .13, .005);
  return w;
}

// ------------------------------------------------------------------ VIP / SVIP / level badges
const kVipPrice = [0 * kCoinX, 3000 * kCoinX, 8000 * kCoinX, 15000 * kCoinX, 30000 * kCoinX, 60000 * kCoinX, 120000 * kCoinX, 250000 * kCoinX, 500000 * kCoinX];

List<Color> vipColors(int v) => const [
      [Color(0xFF8D99AE), Color(0xFF4A5568)],
      [Color(0xFF8D99AE), Color(0xFF4A5568)],
      [Color(0xFF48BB78), Color(0xFF276749)],
      [Color(0xFF4299E1), Color(0xFF2B6CB0)],
      [Color(0xFF9F7AEA), Color(0xFF553C9A)],
      [Color(0xFFED64A6), Color(0xFF97266D)],
      [Color(0xFFF6AD55), Color(0xFFC05621)],
      [Color(0xFFF56565), Color(0xFF9B2C2C)],
      [Color(0xFFFFE08A), Color(0xFFB8862B)],
    ][v.clamp(0, 8)];

Widget tierBadge(String text, List<Color> colors, {IconData icon = Icons.diamond_rounded}) => Container(
      padding: const EdgeInsets.fromLTRB(5, 2, 7, 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(colors: colors, begin: Alignment.topCenter, end: Alignment.bottomCenter),
        border: Border.all(color: Colors.white38, width: 0.8),
        boxShadow: [BoxShadow(color: colors.first.withValues(alpha: 0.5), blurRadius: 6)],
      ),
      child: Shine(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 2),
          Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
        ]),
      ),
    );

Widget vipBadge(int v) {
  final k = v.clamp(1, 8);
  // Mehfil has its OWN VIP badges (the moving crown-and-wings set, tinted), never Second's
  if (kVibe) return SizedBox(height: 22, width: 44, child: hueShift(ZipAnim('assets/badge_vipanim$k.zip', size: 44, fps: 12), 2.88));
  final still = Image.asset('assets/badge_vip$k.png', height: 18,
      errorBuilder: (_, __, ___) => tierBadge('VIP$v', vipColors(v), icon: Icons.diamond_rounded));
  // VIP a little smaller than SVIP (SVIP is the higher rank)
  return SizedBox(height: 20, width: 60, child: SvgaView('badge_vip$k', placeholder: still));
}
Widget svipBadge(int s) {
  final k = s.clamp(1, 8);
  final still = Image.asset('assets/badge_svip$k.png', height: 20,
      errorBuilder: (_, __, ___) =>
          tierBadge('SVIP$s', const [Color(0xFFFF4FA3), Color(0xFF7B1FA2)], icon: Icons.workspace_premium_rounded));
  // Mehfil: its own SVIP look (moving crown badges for 1-4, recoloured set for 5-8)
  if (kVibe) {
    return k <= 4
        ? SizedBox(height: 26, width: 52, child: hueShift(ZipAnim('assets/badge_svipanim$k.zip', size: 52, fps: 12), 2.88))
        : SizedBox(height: 24, width: 72, child: hueShift(SvgaView('badge_svip$k', placeholder: still), 2.88));
  }
  return SizedBox(height: 24, width: 72, child: SvgaView('badge_svip$k', placeholder: still));
}
Widget lvBadge(int lv, {bool charm = false}) => tierBadge(
    'Lv$lv',
    charm ? const [Color(0xFFFF7EB3), Color(0xFFD6336C)] : const [Color(0xFF5EC8FF), Color(0xFF2563EB)],
    icon: charm ? Icons.favorite_rounded : Icons.star_rounded);

int _n(Object? v, [int def = 0]) => v is int ? v : (v is num ? v.toInt() : def);

/// Badges for someone: from their data (seat / chat / comment docs).
Widget tagsOf(Map<String, dynamic> d) {
  final vip = _n(d['vip']);
  final sv = _n(d['sv']);
  final wl = LvSeen.of(d, 'wl');
  return Wrap(spacing: 3, runSpacing: 2, children: [
    if (sv > 0) svipBadge(sv),
    if (vip > 0) vipBadge(vip),
    lvBadge(wl),
  ]);
}

/// My badge data to put into seat / chat docs.
Map<String, dynamic> myTags() => {
      // the owner can hide any of these from others (-1 level = hidden)
      'vip': Me.isOwner && Me.ownerHide.contains('vip') ? 0 : Me.vipNow,
      'sv': (Me.isOwner && Me.ownerHide.contains('sv')) || Me.opts['hideSvip'] == true ? 0 : Me.svipNow, // 'Hide SVIP badge in room'
      'wl': Me.isOwner && Me.ownerHide.contains('wl') ? -1 : levelOf(Me.wealth),
      'cl': Me.isOwner && Me.ownerHide.contains('cl') ? -1 : levelOf(Me.charm),
      'nf': Me.nameFontPub, // my name font (+ colour name)
      'sent': Me.wealth, // total gold sent / received (shown on the full profile)
      'recv': Me.charm,
      'fam': Me.isOwner && Me.ownerHide.contains('fam') ? '' : Me.family,
      'wave': Me.wave,
      'fr': _myFramePic(),
      'ss': _mySeatSkin(), // my bought seat frame (armchair / throne) shows on my mic seat
      'bdg': badgeSvga(Me.badge),
      'np': platePic(Me.plate),
      'bb': Me.bubble, // my chat bubble skin
      'flv': myFamLevel(),
      'cp': Me.cps.isEmpty ? '' : '${Me.cps.keys.first}|${Me.cps.values.first}',
      'cps': [for (final e in Me.cps.entries) '${e.key}|${e.value}'], // every CP (brother, sister ... too)
      'cpOff': [for (final e in Me.cps.entries) if (Me.opts['cpOff_${e.key}'] == true) e.key], // CPs switched OFF for the mics
    };

String _mySeatSkin() {
  if (Me.seat.isEmpty || !Me.owned(Me.seat)) return '';
  for (final it in kSeats) {
    if (it.key == Me.seat) return it.pic;
  }
  return '';
}

String _myFramePic() {
  if (Me.frame == 'none') return 'none'; // took the frame off
  if (Me.frame.startsWith('frame_pulse_')) return Me.frame; // a VIP / SVIP frame picked in the Store
  for (final f in kFrames) {
    if (f.key == Me.frame) return f.pic;
  }
  return '';
}

int tierOf(Map<String, dynamic> d) {
  final vip = _n(d['vip']);
  final sv = _n(d['sv']);
  return sv > 0 ? 10 + sv : vip;
}

// ------------------------------------------------------------------ VIP page
class VipPage extends StatefulWidget {
  const VipPage({super.key});
  @override
  State<VipPage> createState() => _VipPageState();
}

class _VipPageState extends State<VipPage> {
  // same premium page as SVIP (profile card, frame, badge, privileges, price bar) in VIP colours
  @override
  Widget build(BuildContext context) => const SvipPage(vip: true);
}

/// Keeps turning the child around like a 3D coin.
class Spin3D extends StatefulWidget {
  final Widget child;
  const Spin3D({super.key, required this.child});
  @override
  State<Spin3D> createState() => _Spin3DState();
}

class _Spin3DState extends State<Spin3D> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(seconds: 4))
    ..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        child: widget.child,
        builder: (_, child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY(a.value * 2 * pi),
          child: child,
        ),
      );
}

// ------------------------------------------------------------------ our own emoji set (drawn, not text)
const kEmo = ['smile', 'laugh', 'love', 'cool', 'wow', 'sad', 'angry', 'kiss', 'wink', 'heart', 'star', 'fire'];

class Emo extends StatelessWidget {
  final String id;
  final double size;
  const Emo(this.id, {super.key, this.size = 36});
  @override
  Widget build(BuildContext context) =>
      SizedBox(width: size, height: size, child: CustomPaint(painter: _EmoPainter(id)));
}

class _EmoPainter extends CustomPainter {
  final String id;
  _EmoPainter(this.id);

  @override
  void paint(Canvas c, Size s) {
    final w = s.width;
    final ctr = Offset(w / 2, w / 2);
    final r = w * 0.46;
    if (id == 'heart') return _heart(c, ctr, r, const [Color(0xFFFF6FA8), Color(0xFFD10A4E)]);
    if (id == 'star') return _star(c, ctr, r);
    if (id == 'fire') return _fire(c, ctr, r);

    // face: mint-to-violet glossy ball (our own style)
    final face = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        colors: id == 'angry'
            ? const [Color(0xFFFF9A7A), Color(0xFFD7263D)]
            : const [Color(0xFFFFF3A6), Color(0xFFFFB627)],
      ).createShader(Rect.fromCircle(center: ctr, radius: r));
    c.drawCircle(ctr.translate(0, r * 0.06), r, Paint()..color = Colors.black26);
    c.drawCircle(ctr, r, face);
    c.drawCircle(ctr, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03
      ..color = const Color(0xFF7A3E00).withValues(alpha: 0.5));
    // gloss
    c.drawOval(Rect.fromCenter(center: ctr.translate(-r * 0.3, -r * 0.5), width: r * 0.8, height: r * 0.4),
        Paint()..color = Colors.white.withValues(alpha: 0.45));

    final ink = Paint()
      ..color = const Color(0xFF3B1F0A)
      ..strokeWidth = w * 0.06
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final dot = Paint()..color = const Color(0xFF3B1F0A);
    final le = ctr.translate(-r * 0.38, -r * 0.12), re = ctr.translate(r * 0.38, -r * 0.12);

    // eyes
    switch (id) {
      case 'love':
        _heart(c, le, r * 0.24, const [Color(0xFFFF6FA8), Color(0xFFE0115F)]);
        _heart(c, re, r * 0.24, const [Color(0xFFFF6FA8), Color(0xFFE0115F)]);
        break;
      case 'cool':
        final g = Paint()..color = const Color(0xFF1B1B2F);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: le, width: r * 0.62, height: r * 0.36),
            Radius.circular(r * 0.12)), g);
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: re, width: r * 0.62, height: r * 0.36),
            Radius.circular(r * 0.12)), g);
        c.drawLine(le, re, ink..strokeWidth = w * 0.04);
        break;
      case 'laugh':
        c.drawArc(Rect.fromCenter(center: le, width: r * 0.36, height: r * 0.3), pi, pi, false, ink);
        c.drawArc(Rect.fromCenter(center: re, width: r * 0.36, height: r * 0.3), pi, pi, false, ink);
        break;
      case 'wink':
        c.drawCircle(le, r * 0.1, dot);
        c.drawLine(re.translate(-r * 0.15, 0), re.translate(r * 0.15, 0), ink);
        break;
      case 'angry':
        c.drawCircle(le, r * 0.09, dot);
        c.drawCircle(re, r * 0.09, dot);
        c.drawLine(le.translate(-r * 0.2, -r * 0.24), le.translate(r * 0.15, -r * 0.1), ink);
        c.drawLine(re.translate(r * 0.2, -r * 0.24), re.translate(-r * 0.15, -r * 0.1), ink);
        break;
      default:
        c.drawCircle(le, r * (id == 'wow' ? 0.13 : 0.1), dot);
        c.drawCircle(re, r * (id == 'wow' ? 0.13 : 0.1), dot);
    }

    // mouth
    final m = ctr.translate(0, r * 0.35);
    switch (id) {
      case 'laugh':
        final p = Path()
          ..moveTo(m.dx - r * 0.42, m.dy - r * 0.12)
          ..quadraticBezierTo(m.dx, m.dy + r * 0.55, m.dx + r * 0.42, m.dy - r * 0.12)
          ..close();
        c.drawPath(p, Paint()..color = const Color(0xFF7A1F1F));
        break;
      case 'wow':
        c.drawOval(Rect.fromCenter(center: m, width: r * 0.3, height: r * 0.38), dot);
        break;
      case 'sad':
        c.drawArc(Rect.fromCenter(center: m.translate(0, r * 0.12), width: r * 0.6, height: r * 0.35), pi, pi,
            false, ink);
        // tear
        final t = Path()
          ..moveTo(le.dx, le.dy + r * 0.12)
          ..quadraticBezierTo(le.dx - r * 0.14, le.dy + r * 0.38, le.dx, le.dy + r * 0.42)
          ..quadraticBezierTo(le.dx + r * 0.14, le.dy + r * 0.38, le.dx, le.dy + r * 0.12);
        c.drawPath(t, Paint()..color = const Color(0xFF4FC3F7));
        break;
      case 'angry':
        c.drawArc(Rect.fromCenter(center: m.translate(0, r * 0.1), width: r * 0.5, height: r * 0.25), pi, pi,
            false, ink);
        break;
      case 'kiss':
        _heart(c, m.translate(r * 0.05, 0), r * 0.16, const [Color(0xFFFF4D8D), Color(0xFFC2185B)]);
        _heart(c, ctr.translate(r * 0.62, -r * 0.55), r * 0.2, const [Color(0xFFFF6FA8), Color(0xFFE0115F)]);
        break;
      default:
        c.drawArc(Rect.fromCenter(center: m.translate(0, -r * 0.1), width: r * 0.7, height: r * 0.45), 0.15,
            pi - 0.3, false, ink);
    }
  }

  void _heart(Canvas c, Offset o, double r, List<Color> cols) {
    final p = Path()
      ..moveTo(o.dx, o.dy + r * 0.85)
      ..cubicTo(o.dx - r * 1.4, o.dy - r * 0.1, o.dx - r * 0.6, o.dy - r * 1.1, o.dx, o.dy - r * 0.35)
      ..cubicTo(o.dx + r * 0.6, o.dy - r * 1.1, o.dx + r * 1.4, o.dy - r * 0.1, o.dx, o.dy + r * 0.85)
      ..close();
    c.drawPath(
        p,
        Paint()
          ..shader = LinearGradient(colors: cols, begin: Alignment.topLeft, end: Alignment.bottomRight)
              .createShader(Rect.fromCircle(center: o, radius: r)));
    c.drawCircle(o.translate(-r * 0.4, -r * 0.35), r * 0.18, Paint()..color = Colors.white54);
  }

  void _star(Canvas c, Offset o, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final rr = i.isEven ? r : r * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final pt = Offset(o.dx + rr * cos(a), o.dy + rr * sin(a));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    c.drawPath(
        p,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0xFFFFF59D), Color(0xFFFFA000)])
              .createShader(Rect.fromCircle(center: o, radius: r)));
    c.drawCircle(o.translate(-r * 0.2, -r * 0.25), r * 0.15, Paint()..color = Colors.white70);
  }

  void _fire(Canvas c, Offset o, double r) {
    Path flame(double k) => Path()
      ..moveTo(o.dx, o.dy - r * k)
      ..cubicTo(o.dx + r * 0.9 * k, o.dy - r * 0.2 * k, o.dx + r * 0.8 * k, o.dy + r * 0.9 * k, o.dx,
          o.dy + r * 0.95 * k)
      ..cubicTo(o.dx - r * 0.8 * k, o.dy + r * 0.9 * k, o.dx - r * 0.9 * k, o.dy - r * 0.1 * k, o.dx,
          o.dy - r * k)
      ..close();
    c.drawPath(
        flame(1),
        Paint()
          ..shader = const LinearGradient(
                  colors: [Color(0xFFFFE082), Color(0xFFFF5722)], begin: Alignment.bottomCenter, end: Alignment.topCenter)
              .createShader(Rect.fromCircle(center: o, radius: r)));
    c.drawPath(flame(0.5).shift(Offset(0, r * 0.35)), Paint()..color = const Color(0xFFFFF8E1));
  }

  @override
  bool shouldRepaint(covariant _EmoPainter old) => old.id != id;
}

/// Bouncy 3D pop for an emoji on a seat or in chat.
class EmoPop extends StatefulWidget {
  final String id;
  final double size;
  const EmoPop(this.id, {super.key, this.size = 40});
  @override
  State<EmoPop> createState() => _EmoPopState();
}

class _EmoPopState extends State<EmoPop> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      LightLoop(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final v = a.value;
          final bounce = sin(v * pi * 2).abs();
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.003)
              ..translate(0.0, -bounce * widget.size * 0.25)
              ..rotateY(sin(v * pi * 2) * 0.6)
              ..scale(0.9 + bounce * 0.25),
            child: Emo(widget.id, size: widget.size),
          );
        },
      );
}

// ------------------------------------------------------------------ live gift effect
/// Plays one gift: flies up, 3D flips, bounces, sparkles, then fades.
class GiftFx extends StatefulWidget {
  final Gift gift;
  final String from;
  final String to;
  final int count;
  final VoidCallback onDone;
  const GiftFx(
      {super.key, required this.gift, required this.from, this.to = '', this.count = 1, required this.onDone});
  @override
  State<GiftFx> createState() => _GiftFxState();
}

class _GiftFxState extends State<GiftFx> with SingleTickerProviderStateMixin {
  late final AnimationController a;
  late final String style = giftStyle(widget.gift);
  final seeds = GiftScenePainter.seeds(36);

  @override
  void initState() {
    super.initState();
    final big = widget.gift.price >= 2999;
    a = AnimationController(vsync: this, duration: Duration(milliseconds: big ? 4200 : 3000));
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // every gift is a real SVGA animation now
    return LayoutBuilder(builder: (_, box) {
      final area = Size(box.maxWidth.isFinite ? box.maxWidth : 360, box.maxHeight.isFinite ? box.maxHeight : 420);
      return SizedBox(
        width: area.width,
        height: area.height,
        child: GiftFly(
          gift: widget.gift,
          label: '${widget.from} → ${widget.to.isEmpty ? 'room' : widget.to}  ${widget.gift.name} x${widget.count}',
          show: Offset(area.width / 2, area.height / 2),
          targets: const [],
          onDone: widget.onDone,
        ),
      );
    });
  }

  Widget oldBuild(BuildContext context) {
    final sheet = sheetForPic(widget.gift.pic);
    if (sheet != null) {
      return SheetFx(name: sheet, label: '${widget.from} sent ${widget.gift.name}', onDone: widget.onDone);
    }
    final big = widget.gift.price >= 2999;
    final size = big ? 190.0 : 130.0;
    return IgnorePointer(
      child: LayoutBuilder(builder: (_, box) {
        final area = Size(box.maxWidth.isFinite ? box.maxWidth : 360, box.maxHeight.isFinite ? box.maxHeight : 360);
        return SizedBox(
          width: area.width,
          height: area.height,
          child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final v = a.value;
            final pose = spritePose(style, v, area);
            final label = Curves.easeOutBack.transform(((v - 0.1) / 0.2).clamp(0.0, 1.0));
            final out = ((v - 0.85) / 0.15).clamp(0.0, 1.0);
            return Stack(alignment: Alignment.center, children: [
              // the scene: petals, hearts, coins, fireworks, water, flames ...
              Positioned.fill(
                  child: CustomPaint(painter: GiftScenePainter(style, v, Skin.s.accent, seeds))),
              // the gift itself moving along its own path (no flipping)
              Transform.translate(
                offset: pose.off,
                child: Transform.rotate(
                  angle: pose.angle,
                  child: Transform.scale(
                    scale: pose.scale,
                    child: Opacity(opacity: pose.opacity.clamp(0.0, 1.0), child: pic(widget.gift.path, size)),
                  ),
                ),
              ),
              Positioned(
                bottom: 8,
                child: Opacity(
                  opacity: 1 - out,
                  child: Transform.scale(
                    scale: 0.6 + label * 0.4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(colors: [Skin.s.accent, Skin.s.grad.first]),
                        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8)],
                      ),
                      child: Text(
                        '${widget.from} → ${widget.to.isEmpty ? 'room' : widget.to}  ${widget.gift.name} x${widget.count}',
                        style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ));
      }),
    );
  }
}

class _Sparks extends CustomPainter {
  final List<List<double>> parts;
  final double v;
  final Color color;
  _Sparks(this.parts, this.v, this.color);

  @override
  void paint(Canvas c, Size s) {
    final ctr = Offset(s.width / 2, s.height / 2);
    for (final p in parts) {
      final t = ((v - p[2] * 0.3) / 0.7).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final d = t * s.width * 0.45 * p[1];
      final o = ctr + Offset(cos(p[0]) * d, sin(p[0]) * d);
      final paint = Paint()..color = (p[2] > 0.5 ? color : Colors.white).withValues(alpha: (1 - t));
      c.drawCircle(o, 2 + 3 * (1 - t), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _Sparks old) => true;
}

/// Slides a "X joined" banner in from the right, styled by VIP/SVIP tier.
class EntryBanner extends StatefulWidget {
  final String name;
  final int tier; // 0 normal, 1..8 VIP, 11..18 SVIP
  final VoidCallback onDone;
  const EntryBanner({super.key, required this.name, required this.tier, required this.onDone});
  @override
  State<EntryBanner> createState() => _EntryBannerState();
}

class _EntryBannerState extends State<EntryBanner> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..forward().whenComplete(widget.onDone);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tier;
    final cols = t > 10
        ? const [Color(0xFFFF4FA3), Color(0xFF7B1FA2)]
        : (t > 0 ? vipColors(t) : [Skin.s.card, Skin.s.grad.first]);
    final label = t > 10 ? 'SVIP${t - 10}' : (t > 0 ? 'VIP$t' : '');
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value;
          final x = v < 0.2 ? (1 - Curves.easeOutCubic.transform(v / 0.2)) : (v > 0.85 ? -(v - 0.85) / 0.15 : 0.0);
          return FractionalTranslation(translation: Offset(x * 1.2, 0), child: child);
        },
        child: t > 10
            ? SvipEntryStrip(lv: t - 10, name: '${widget.name} joined', h: 38)
            : Glossy(
          colors: cols,
          radius: 30,
          padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            // VIP: his moving crown-and-wings badge of that exact VIP level leads the slide
            if (t > 0)
              SizedBox(width: 64, height: 32, child: ZipAnim('assets/badge_vipanim${t.clamp(1, 8)}.zip', size: 64, height: 32, fps: 12))
            else
              const Icon(Icons.login_rounded, color: Colors.white),
            const SizedBox(width: 6),
            if (label.isNotEmpty) ...[tierBadge(label, cols), const SizedBox(width: 6)],
            Text('${widget.name} joined', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          ]),
        ),
      ),
    );
  }
}

Gift giftByName(String n) => kGifts.firstWhere((g) => g.name == n, orElse: () => kCustomGift[n] ?? kGifts.first);


/// A nameplate with its empty middle filled (no background showing through) and the name written in it.
Widget plateWithName(String plate, String name) => Stack(alignment: Alignment.center, children: [
      FractionallySizedBox(
        widthFactor: 0.62,
        heightFactor: 0.42,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(40),
            gradient: const LinearGradient(
                colors: [Color(0xFF2B1A3D), Color(0xFF120A1C)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          ),
        ),
      ),
      Positioned.fill(child: SvgaView(plate)),
      FractionallySizedBox(
        widthFactor: 0.58,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(name.isEmpty ? 'Your name' : name,
              maxLines: 1,
              style: const TextStyle(color: Color(0xFFFFE9A8), fontWeight: FontWeight.w900, fontSize: 14,
                  shadows: [Shadow(color: Colors.black, blurRadius: 4)])),
        ),
      ),
    ]);


Widget _getCard(String label, Widget preview, VoidCallback onTap) => GestureDetector(
      onTap: onTap,
      child: Container(
        width: 104,
        height: 96,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(colors: [Color(0xFF2A2236), Color(0xFF16131D)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(children: [
          Expanded(child: Center(child: preview)),
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        ]),
      ),
    );

// ------------------------------------------------------------------ level entry strip
/// The levels where the entry strip changes: starts at 18, a new strip every 10 levels up to 100
/// owner's levels: 18, 28, 38, 48, 58, 68, 75, 90, 100. The owner can change them with config 'entryLevels'.
List<int> entryLevels() {
  final l = AppCfgLevels.levels;
  return l.isNotEmpty ? l : const [18, 28, 38, 48, 58, 68, 75, 90, 100]; // owner's levels
}

/// set from the owner's config on app start (kept here so fx.dart needs no ownerplus import)
class AppCfgLevels {
  static List<int> levels = const [];
}

/// which strip (0 = none, 1..6) a wealth level gets
int entryTierFor(int lv) {
  final ls = entryLevels();
  var t = 0;
  for (var i = 0; i < ls.length; i++) {
    if (lv >= ls[i]) t = i + 1;
  }
  return t.clamp(0, 9);
}

/// A straight strip that slides in when someone enters: DP inside the strip (nothing sticks out),
/// name, level and "entered". Calm colours at the first level, darker and fiercer higher up.
class EntryStrip extends StatefulWidget {
  final String name, pic;
  final int level, vip;
  final VoidCallback onDone;
  const EntryStrip({super.key, required this.name, this.pic = '', required this.level, this.vip = 0, required this.onDone});
  @override
  State<EntryStrip> createState() => _EntryStripState();
}

class _EntryStripState extends State<EntryStrip> with TickerProviderStateMixin {
  // higher level = stays a little longer
  late final int _tier = entryTierFor(widget.level).clamp(1, 9);
  late final AnimationController a =
      AnimationController(vsync: this, duration: Duration(milliseconds: 4200 + _tier * 150));
  // "someone is coming" teaser first: 0.5 s at Lv18 up to 2.5 s at Lv100
  late final AnimationController pre = AnimationController(vsync: this, duration: Duration(milliseconds: 300 + _tier * 250));
  bool teasing = true;

  @override
  void initState() {
    super.initState();
    pre.repeat();
    Future.delayed(pre.duration!, () {
      if (!mounted) return;
      setState(() => teasing = false);
      pre.stop();
      a.forward().whenComplete(widget.onDone);
    });
  }

  // tier 1 calm -> tier 9 dark and dangerous: [start, middle, end, edge, glow]
  static const _cols = [
    [Color(0xFF4DB6E8), Color(0xFF2E7FB0), Color(0x332E7FB0), Color(0xFFCDEEFF), Color(0xFF4DB6E8)], // Lv18 soft sky
    [Color(0xFF26A69A), Color(0xFF00695C), Color(0x3300695C), Color(0xFFB2F5EA), Color(0xFF26A69A)], // Lv28 teal
    [Color(0xFF7B5CFF), Color(0xFF4527A0), Color(0x334527A0), Color(0xFFD6C8FF), Color(0xFF7B5CFF)], // Lv38 purple
    [Color(0xFF5E35B1), Color(0xFF1A0F4D), Color(0x331A0F4D), Color(0xFFB39DDB), Color(0xFF7C4DFF)], // Lv48 deep violet
    [Color(0xFFC2185B), Color(0xFF5A0D36), Color(0x335A0D36), Color(0xFFFFB3D1), Color(0xFFFF3D7F)], // Lv58 crimson
    [Color(0xFFB71C1C), Color(0xFF3E0808), Color(0x333E0808), Color(0xFFFF8A65), Color(0xFFFF3D00)], // Lv68 blood red
    [Color(0xFF5A0F0F), Color(0xFF160303), Color(0x55160303), Color(0xFFFF6D00), Color(0xFFFF3D00)], // Lv75 dark fire
    [Color(0xFF1E0606), Color(0xFF080101), Color(0x66080101), Color(0xFFFF9100), Color(0xFFFF1744)], // Lv90 black fire
    [Color(0xFF0A0A0A), Color(0xFF1A0505), Color(0x770A0A0A), Color(0xFFFFC400), Color(0xFFFF1744)], // Lv100 black gold, fiercest
  ];

  @override
  void dispose() {
    a.dispose();
    pre.dispose();
    super.dispose();
  }

  /// the small glowing "Someone is coming..." line before the strip
  Widget _teaser(List<Color> c, int t) => IgnorePointer(
        child: AnimatedBuilder(
          animation: pre,
          builder: (_, __) {
            final p = pre.value;
            final dots = '.' * (1 + (p * 6).floor() % 3);
            return Align(
              alignment: Alignment.centerLeft,
              child: Opacity(
                opacity: (0.55 + 0.45 * sin(p * pi * 2)).abs().clamp(0.4, 1.0),
                child: Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(colors: [c[1].withValues(alpha: 0.9), c[2]]),
                    border: Border.all(color: c[3].withValues(alpha: 0.8)),
                    boxShadow: [BoxShadow(color: c[4].withValues(alpha: 0.5), blurRadius: 6.0 + t * 1.5)],
                  ),
                  child: Text('\u2726 Lv${widget.level} - someone is coming$dots',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c[3], letterSpacing: 0.4)),
                ),
              ),
            );
          },
        ),
      );

  @override
  // his 9 dragon slide videos (assets/entry_slide_1..9.webp, Lv18 .. Lv100): DP in the round hole, name + level on the black panel
  static const _holes = [
    [0.140, 0.342, 0.211, 0.820],
    [0.180, 0.358, 0.256, 0.782],
    [0.180, 0.358, 0.256, 0.789],
    [0.182, 0.358, 0.256, 0.782],
    [0.185, 0.358, 0.256, 0.782],
    [0.182, 0.358, 0.256, 0.782],
    [0.185, 0.358, 0.263, 0.789],
    [0.180, 0.352, 0.256, 0.789],
    [0.180, 0.358, 0.256, 0.782],
  ];
  Widget _slide(BuildContext context, int t) {
    // a slim strip: shorter and a little flatter than the 3:1 art (owner asked for a thinner entry strip)
    // thin: about two name badges tall (owner: "as wide as two badges together, at most")
    final w = MediaQuery.of(context).size.width * 0.66;
    const h = 44.0;
    final o = _holes[t - 1];
    final dw = (o[1] - o[0]) * w, dh = (o[3] - o[2]) * h;
    final d = (dw < dh ? dw : dh) * 1.04;
    final cx = (o[0] + o[1]) / 2 * w, cy = (o[2] + o[3]) / 2 * h;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value;
          final x = v < 0.14 ? (1 - Curves.easeOutCubic.transform(v / 0.14)) : (v > 0.88 ? -(v - 0.88) / 0.12 : 0.0);
          return FractionalTranslation(translation: Offset(x * 1.2, 0), child: child);
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(clipBehavior: Clip.none, children: [
              // picture first, the slide art on top (the art's round hole shows the picture)
              Positioned(
                left: cx - d / 2,
                top: cy - d / 2,
                child: ClipOval(child: SizedBox(width: d, height: d, child: Avatar(widget.name, pic: widget.pic, size: d, ring: false))),
              ),
              Positioned.fill(child: vibeTurn(entrySlideArt(t))),
              Positioned(
                left: w * 0.40,
                right: w * 0.09,
                top: h * 0.30,
                bottom: h * 0.30,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(widget.name,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0xCCB71C1C), border: Border.all(color: const Color(0xFFFFC93C))),
                      child: Text('Lv.${widget.level}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8))),
                    ),
                    const SizedBox(width: 8),
                    const Text('entered', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFFFFC93C))),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget build(BuildContext context) {
    final t = _tier;
    final c = _cols[t - 1];
    if (teasing) return _teaser(c, t);
    if (!kVibe) return _slide(context, t);
    final h = 44.0 + t * 1.2; // a little taller higher up
    final w = MediaQuery.of(context).size.width * 0.96; // long strip, almost the full width
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value;
          final x = v < 0.14 ? (1 - Curves.easeOutCubic.transform(v / 0.14)) : (v > 0.88 ? -(v - 0.88) / 0.12 : 0.0);
          return FractionalTranslation(translation: Offset(x * 1.2, 0), child: child);
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: w,
            height: h,
            child: AnimatedBuilder(
              animation: a,
              builder: (_, __) => CustomPaint(
                painter: _StripPainter(c, t, a.value),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(10, 4, 18, 4),
                  child: Row(children: [
                    // DP sits inside the strip, square with soft corners (no round piece sticking out)
                    Container(
                      padding: const EdgeInsets.all(1.6),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: c[3]),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: SizedBox(width: h - 12, height: h - 12, child: Avatar(widget.name, pic: widget.pic, size: h - 12, ring: false)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(6), border: Border.all(color: c[3].withValues(alpha: 0.7))),
                      child: Text('Lv${widget.level}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: c[3])),
                    ),
                    if (widget.vip > 0) ...[
                      const SizedBox(width: 4),
                      Text(widget.vip > 10 ? 'SVIP${widget.vip - 10}' : 'VIP${widget.vip}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFFFFD54F))),
                    ],
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: widget.name, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                          TextSpan(text: '  entered', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
                        ]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, shadows: [Shadow(color: c[4], blurRadius: 6)]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  final List<Color> c;
  final int t;
  final double v;
  _StripPainter(this.c, this.t, this.v);

  @override
  void paint(Canvas canvas, Size s) {
    // straight strip with a cut point on the right end
    final p = Path()
      ..moveTo(4, 0)
      ..lineTo(s.width - s.height * 0.45, 0)
      ..lineTo(s.width, s.height / 2)
      ..lineTo(s.width - s.height * 0.45, s.height)
      ..lineTo(4, s.height)
      ..quadraticBezierTo(0, s.height, 0, s.height - 4)
      ..lineTo(0, 4)
      ..quadraticBezierTo(0, 0, 4, 0)
      ..close();
    final r = Offset.zero & s;
    // glow behind (stronger higher up)
    canvas.drawPath(p, Paint()
      ..color = c[4].withValues(alpha: t <= 2 ? 0.12 : ((0.2 + t * 0.06) * (0.75 + 0.25 * sin(v * pi * 2 * (1 + t * 0.6)))).clamp(0.0, 1.0))
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3.0 + t * 1.8));
    canvas.drawPath(p, Paint()..shader = LinearGradient(colors: [c[0], c[1], c[2]], stops: const [0, 0.55, 1]).createShader(r));
    canvas.save();
    canvas.clipPath(p);
    // dark tiers: moving flames / embers along the strip
    if (t >= 6) {
      final rnd = Random(7);
      for (var i = 0; i < t * 4; i++) {
        final fx = (rnd.nextDouble() + v * (0.6 + rnd.nextDouble())) % 1.0;
        final fy = rnd.nextDouble();
        final rr = 1.0 + rnd.nextDouble() * (t >= 8 ? 2.6 : 1.8);
        canvas.drawCircle(Offset(fx * s.width, s.height * (0.15 + fy * 0.8) - (v * 30 * rnd.nextDouble()) % (s.height * 0.6)), rr,
            Paint()..color = Color.lerp(c[4], const Color(0xFFFFE082), rnd.nextDouble())!.withValues(alpha: 0.8));
      }
      // fire tongue along the bottom
      final fire = Path()..moveTo(0, s.height);
      for (var x = 0.0; x <= s.width; x += 8) {
        fire.lineTo(x, s.height - 3 - 5 * (0.5 + 0.5 * sin(x / 9 + v * 40)) * (t / 9));
      }
      fire
        ..lineTo(s.width, s.height)
        ..close();
      canvas.drawPath(fire, Paint()..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [c[4], c[4].withValues(alpha: 0)]).createShader(r));
    }
    // light sweeping across: higher level = more sweeps, faster and brighter
    final sweeps = t <= 2 ? 1.0 : 1.5 + t * 0.9; // first strips: basic, one slow light
    final sx = (v * sweeps % 1.0 * 1.4 - 0.2) * s.width;
    final bright = t <= 2 ? 0.14 : (0.22 + t * 0.05).clamp(0.0, 0.7);
    canvas.drawRect(r, Paint()
      ..shader = LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: bright), Colors.white.withValues(alpha: 0)])
          .createShader(Rect.fromLTWH(sx - 30 - t * 4, 0, 60 + t * 8, s.height)));
    // twinkling stars on the strip from the 3rd strip up (more and faster higher up)
    if (t >= 3) {
      final rnd = Random(11);
      for (var i = 0; i < t * 2; i++) {
        final px = rnd.nextDouble() * s.width, py = 4 + rnd.nextDouble() * (s.height - 8);
        final tw = (sin((v * (6 + t * 2) + rnd.nextDouble()) * pi * 2) + 1) / 2;
        final sz = (1.5 + t * 0.35) * tw;
        final paint = Paint()..color = Colors.white.withValues(alpha: 0.9 * tw);
        canvas.drawLine(Offset(px - sz * 2, py), Offset(px + sz * 2, py), paint..strokeWidth = 1);
        canvas.drawLine(Offset(px, py - sz * 2), Offset(px, py + sz * 2), paint);
        canvas.drawCircle(Offset(px, py), sz * 0.6, paint);
      }
    }
    canvas.restore();
    // edge line (gold for the top tiers)
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0 + t * 0.18
      ..color = c[3].withValues(alpha: 0.9));
  }

  @override
  bool shouldRepaint(_StripPainter o) => o.v != v;
}

// ------------------------------------------------------------------ my level line (gift panel)
/// "Lv.12 ━━━━━━──── Lv.13" with the gold left - plain for low levels, shinier and faster as the level grows
class MyLevelLine extends StatefulWidget {
  const MyLevelLine({super.key});
  @override
  State<MyLevelLine> createState() => _MyLevelLineState();
}

class _MyLevelLineState extends State<MyLevelLine> with SingleTickerProviderStateMixin {
  late final int lv = levelOf(Me.wealth);
  // shine tier like the entry strip: 0 plain (under 18) .. 9
  late final int t = entryTierFor(lv);
  late final AnimationController a =
      LightLoop(vsync: this, duration: Duration(milliseconds: (3200 - t * 250).clamp(900, 3200)))..repeat();

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lo = needFor(lv) * kCoinX, hi = needFor(lv >= 100 ? 100 : lv + 1) * kCoinX;
    final v = lv >= 100 ? 1.0 : ((Me.wealth - lo) / (hi - lo)).clamp(0.0, 1.0);
    final left = hi - Me.wealth;
    // colours: calm at low levels, hotter higher up
    const cols = [
      [Color(0xFF9AA4B8), Color(0xFFCBD3E1)], // plain
      [Color(0xFF4DB6E8), Color(0xFFBDE7FF)],
      [Color(0xFF26A69A), Color(0xFFB2F5EA)],
      [Color(0xFF7B5CFF), Color(0xFFD6C8FF)],
      [Color(0xFF7C4DFF), Color(0xFFE1D5FF)],
      [Color(0xFFFF3D7F), Color(0xFFFFB3D1)],
      [Color(0xFFFF3D00), Color(0xFFFF8A65)],
      [Color(0xFFFF6D00), Color(0xFFFFD180)],
      [Color(0xFFFF1744), Color(0xFFFF9100)],
      [Color(0xFFFFB300), Color(0xFFFFF59D)],
    ];
    final c = cols[t.clamp(0, 9)];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(children: [
        Row(children: [
          Text('Lv.$lv', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: c[1])),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedBuilder(
              animation: a,
              builder: (_, __) => ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 11,
                  child: Stack(children: [
                    Container(color: Colors.white12),
                    FractionallySizedBox(
                      widthFactor: v,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [c[0], c[1]]),
                          boxShadow: [BoxShadow(color: c[0].withValues(alpha: 0.6), blurRadius: 4.0 + t)], // always shiny (owner 20 Dec)
                        ),
                        // the light running along the bar (none for low levels)
                        child: LayoutBuilder(builder: (_, bc) {
                                final x = (a.value * 1.4 - 0.2) * bc.maxWidth;
                                return Stack(children: [
                                  Positioned(
                                    left: x - 20,
                                    top: 0,
                                    bottom: 0,
                                    width: 40,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(colors: [
                                          Colors.white.withValues(alpha: 0),
                                          Colors.white.withValues(alpha: (0.3 + t * 0.06).clamp(0.0, 0.85)),
                                          Colors.white.withValues(alpha: 0),
                                        ]),
                                      ),
                                    ),
                                  ),
                                ]);
                              }),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(lv >= 100 ? 'MAX' : 'Lv.${lv + 1}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: c[1])),
        ]),
        const SizedBox(height: 2),
        Text(lv >= 100 ? 'Top level' : '${left >= 1000 ? '${(left / 1000).toStringAsFixed(1)}K' : left} gold left - play more to reach Lv.${lv + 1}',
            style: const TextStyle(fontSize: 13, color: Color(0xFFFF8A65), fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Room level bar that gets brighter with the level: colour by level band, a light line
/// sliding through the filled part, and more glow at high levels.
class ShinyLevelBar extends StatefulWidget {
  final double value; // 0..1
  final int level;
  final double height;
  const ShinyLevelBar({super.key, required this.value, required this.level, this.height = 10});
  @override
  State<ShinyLevelBar> createState() => _ShinyLevelBarState();
}

class _ShinyLevelBarState extends State<ShinyLevelBar> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  static const _bands = [
    [Color(0xFF9CA3AF), Color(0xFF6B7280)], // 1-9
    [Color(0xFF6BCB77), Color(0xFF2E7D32)], // 10-19
    [Color(0xFF4FC3F7), Color(0xFF1565C0)], // 20-29
    [Color(0xFFB388FF), Color(0xFF5E35B1)], // 30-39
    [Color(0xFFFF8A65), Color(0xFFD84315)], // 40-49
    [Color(0xFFFF4FA3), Color(0xFFAD1457)], // 50-59
    [Color(0xFFFFD45E), Color(0xFFE08A1E)], // 60-69
    [Color(0xFFFFE08A), Color(0xFFFF4FA3), Color(0xFF7A2CFF)], // 70-79
    [Color(0xFFFFF3C4), Color(0xFFFFB300), Color(0xFFFF2D55)], // 80-89
    [Color(0xFFFFFFFF), Color(0xFFFFE08A), Color(0xFFFF4FA3), Color(0xFF7FE3FF)], // 90-100
  ];

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final band = (widget.level ~/ 10).clamp(0, 9);
    final cols = _bands[band];
    final v = widget.value.clamp(0.0, 1.0);
    final h = widget.height;
    return SizedBox(
      height: h,
      child: LayoutBuilder(builder: (_, c) {
        final w = c.maxWidth;
        final fill = (w * v).clamp(h, w);
        return Stack(children: [
          Container(decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(h))),
          Container(
            width: fill,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(h),
              gradient: LinearGradient(colors: cols),
              boxShadow: [BoxShadow(color: cols.first.withValues(alpha: 0.15 + band * 0.06), blurRadius: 2.0 + band * 1.2)],
            ),
          ),
          // a bright line sliding through the filled part (faster and brighter at higher levels)
          ClipRRect(
            borderRadius: BorderRadius.circular(h),
            child: SizedBox(
              width: fill,
              child: AnimatedBuilder(
                animation: a,
                builder: (_, __) => Align(
                  alignment: Alignment(-1.4 + 2.8 * a.value, 0),
                  child: Container(
                    width: h * 2.2,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0.35 + band * 0.05),
                        Colors.white.withValues(alpha: 0),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // thin light line along the middle of the bar
          Positioned(
            left: h / 2,
            width: (fill - h).clamp(0.0, w),
            top: h / 2 - 0.5,
            height: 1,
            child: Container(color: Colors.white.withValues(alpha: 0.25 + band * 0.04)),
          ),
        ]);
      }),
    );
  }
}
