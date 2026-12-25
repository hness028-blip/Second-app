import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'bubbles.dart';
import 'fx.dart' show vipColors, kVipPrice, plateWithName, EntryStrip, entryLevels;
import 'flavor.dart';
import 'flowfx.dart';
import 'me.dart';
import 'roomplus.dart' show playBig;
import 'state.dart';
import 'svga.dart';
import 'ui.dart';

/// One look per SVIP level, so the page, frame, name, cards, bubble, wave and entry all match
/// (AYOME-style: every level its own colours).
class SvipTheme {
  final List<Color> bg; // page background, top -> bottom
  final List<Color> card; // privilege card, top -> bottom
  final Color edge; // gold-ish trim
  final List<Color> name; // colour name gradient
  final List<Color> entry; // entry strip
  final String wave;
  const SvipTheme(this.bg, this.card, this.edge, this.name, this.entry, this.wave);
}

const kSvipThemes = <SvipTheme>[
  // 1 silver
  SvipTheme([Color(0xFF14161C), Color(0xFF2B313D), Color(0xFF14161C)], [Color(0xFF5B6476), Color(0xFF262B36)],
      Color(0xFFE3E8F2), [Color(0xFFFFFFFF), Color(0xFFB0BEC5), Color(0xFFFFFFFF)], [Color(0xFF8E9AAF), Color(0xFF3B4352)], 'wave_gold'),
  // 2 ice blue
  SvipTheme([Color(0xFF061A33), Color(0xFF0D3A66), Color(0xFF061A33)], [Color(0xFF2A7BD8), Color(0xFF0B2E5C)],
      Color(0xFFBDEBFF), [Color(0xFF7FE8FF), Color(0xFF2E7DFF), Color(0xFFE0F7FF)], [Color(0xFF39A0FF), Color(0xFF0B3D7A)], 'wave_ice'),
  // 3 emerald
  SvipTheme([Color(0xFF04190F), Color(0xFF0C3B24), Color(0xFF04190F)], [Color(0xFF1E9E63), Color(0xFF0A3A22)],
      Color(0xFFFFE08A), [Color(0xFF2EC27E), Color(0xFFB8FFDA), Color(0xFFFFE08A)], [Color(0xFF22B573), Color(0xFF0B4A2C)], 'wave_bars_neon'),
  // 4 violet
  SvipTheme([Color(0xFF120A2A), Color(0xFF2C1764), Color(0xFF120A2A)], [Color(0xFF6E3FD8), Color(0xFF24105A)],
      Color(0xFFFFD86B), [Color(0xFF9B6BFF), Color(0xFFE0C3FF), Color(0xFF7FE8FF)], [Color(0xFF8A5BFF), Color(0xFF2E1470)], 'wave_stars'),
  // 5 sunset orange
  SvipTheme([Color(0xFF1E0B04), Color(0xFF4A1C08), Color(0xFF1E0B04)], [Color(0xFFD9681F), Color(0xFF5A220A)],
      Color(0xFFFFE08A), [Color(0xFFFF8A3D), Color(0xFFFFE08A), Color(0xFFFF4F4F)], [Color(0xFFFF7A2E), Color(0xFF6B2408)], 'wave_hearts'),
  // 6 purple + gold (like AYOME SVIP6)
  SvipTheme([Color(0xFF1A0620), Color(0xFF4A0F4E), Color(0xFF2A0838)], [Color(0xFF8E3BD9), Color(0xFF3E0E7A)],
      Color(0xFFFFD45E), [Color(0xFFE040FB), Color(0xFF7C4DFF), Color(0xFF40C4FF)], [Color(0xFFB040F0), Color(0xFF4A0E8A)], 'wave_flame'),
  // 7 black + gold + wine (like AYOME SVIP7)
  SvipTheme([Color(0xFF0A0705), Color(0xFF2A1A08), Color(0xFF3A0A12)], [Color(0xFF7A5512), Color(0xFF2A1A06)],
      Color(0xFFFFD45E), [Color(0xFF40F0FF), Color(0xFFB040FF), Color(0xFFFFB300), Color(0xFFFF3D3D)], [Color(0xFFC89B2E), Color(0xFF3A2406)], 'wave_rainbow'),
  // 8 rose crystal (like AYOME SVIP8)
  SvipTheme([Color(0xFF14041C), Color(0xFF6A0A3A), Color(0xFF2A0850)], [Color(0xFF9A3BE0), Color(0xFF3A0C6E)],
      Color(0xFFFFD45E), [Color(0xFFFF3D7F), Color(0xFFFFB300), Color(0xFF40F0FF), Color(0xFFB040FF)], [Color(0xFFE040A0), Color(0xFF5A0E8A)], 'wave_galaxy'),
];

SvipTheme svipTheme(int lv) => kSvipThemes[(lv - 1).clamp(0, 7)];

const _kVipWaves = ['wave_gold', 'wave_ice', 'wave_bars_neon', 'wave_stars', 'wave_hearts', 'wave_flame', 'wave_rainbow', 'wave_galaxy'];

/// VIP levels get the same premium page, in each VIP level's own colours
SvipTheme vipTheme(int lv) {
  final c = vipColors(lv);
  Color dk(Color x, double k) => Color.lerp(x, Colors.black, k)!;
  return SvipTheme([dk(c[0], 0.88), dk(c[1], 0.62), dk(c[0], 0.9)], [dk(c[0], 0.25), dk(c[1], 0.55)], const Color(0xFFFFE08A),
      [c[0], Colors.white, const Color(0xFFFFE08A)], [c[0], dk(c[1], 0.3)], _kVipWaves[(lv - 1).clamp(0, 7)]);
}

/// a name painted in the level's colours
Widget svipName(String name, int lv, {double size = 30}) => ShaderMask(
      shaderCallback: (r) => LinearGradient(colors: svipTheme(lv).name).createShader(r),
      child: Text(name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5,
              shadows: const [Shadow(color: Colors.black54, blurRadius: 6)])),
    );

/// the SVIP entry strip: level badge + the name in a glowing pill of the level's colours
class SvipEntryStrip extends StatelessWidget {
  final int lv;
  final String name;
  final double h;
  const SvipEntryStrip({super.key, required this.lv, required this.name, this.h = 40});
  @override
  Widget build(BuildContext context) {
    final t = svipTheme(lv);
    return SizedBox(
      height: h * 1.5,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: h * 1.5, height: h * 1.5, child: _svipBadge(lv, h * 1.5)),
        Transform.translate(
          offset: Offset(-h * 0.25, 0),
          child: Container(
            height: h,
            padding: EdgeInsets.symmetric(horizontal: h * 0.4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [t.entry.first, t.entry.last, t.entry.last.withValues(alpha: 0.2)]),
              borderRadius: BorderRadius.horizontal(right: Radius.circular(h / 2)),
              border: Border(top: BorderSide(color: t.edge, width: 1.4), bottom: BorderSide(color: t.edge, width: 1.4)),
              boxShadow: [BoxShadow(color: t.entry.first.withValues(alpha: 0.5), blurRadius: 10)],
            ),
            child: Text(name,
                maxLines: 1,
                style: TextStyle(fontSize: h * 0.42, fontWeight: FontWeight.w900, color: Colors.white,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
          ),
        ),
      ]),
    );
  }
}

Widget _svipBadge(int lv, double s) => lv <= 4
    ? ZipAnim('assets/badge_svipanim$lv.zip', size: s, fps: 12)
    : SvgaView('badge_svip$lv', placeholder: pic('assets/badge_svip$lv.png', s));

class SvipPage extends StatefulWidget {
  final bool vip; // true = the VIP page (same premium design, VIP levels)
  const SvipPage({super.key, this.vip = false});
  @override
  State<SvipPage> createState() => _SvipPageState();
}

class _SvipPageState extends State<SvipPage> with SingleTickerProviderStateMixin {
  late int lv = widget.vip ? (Me.vipNow > 0 ? Me.vipNow : 1) : (Me.svipNow > 0 ? Me.svipNow : 1);
  bool get vip => widget.vip;
  String get tag => vip ? 'VIP' : 'SVIP';
  SvipTheme get th => vip ? vipTheme(lv) : svipTheme(lv);
  Widget nm(String n, double size) => ShaderMask(
        shaderCallback: (r) => LinearGradient(colors: th.name).createShader(r),
        child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.5,
                shadows: const [Shadow(color: Colors.black54, blurRadius: 6)])),
      );
  Widget badge(double sz) => vip ? ZipAnim('assets/badge_vipanim$lv.zip', key: ValueKey('vb$lv'), size: sz, fps: 14) : _svipBadge(lv, sz);
  late final AnimationController tw = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();
  final tabs = ScrollController();

  @override
  void dispose() {
    tw.dispose();
    tabs.dispose();
    super.dispose();
  }

  String get myName => Me.name.isEmpty ? 'Guest' : Me.name;
  Widget dp(double d) => Avatar(Me.name, pic: Me.thumb, size: d, ring: false);

  // ------------------------------------------------------------ privilege card
  Widget card(String label, Widget preview, VoidCallback open) {
    final t = th;
    return GestureDetector(
      onTap: open,
      child: CustomPaint(
        painter: _CardPainter(t),
        child: Stack(children: [
          Column(children: [
            Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(6, 16, 6, 2), child: Center(child: preview))),
            Container(
              height: 34,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [Colors.black.withValues(alpha: 0.55), t.card.last], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                border: Border(top: BorderSide(color: t.edge.withValues(alpha: 0.8), width: 1.2)),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(10)),
              ),
              child: Text(label,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFFFFF1CC))),
            ),
          ]),
          Positioned(
            right: 6,
            top: 6,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
              child: const Icon(Icons.open_in_full_rounded, size: 15, color: Colors.white),
            ),
          ),
        ]),
      ),
    );
  }

  /// big preview of one privilege on the level's own background
  void show(String title, Widget big) {
    final t = th;
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (c) => GestureDetector(
        onTap: () => Navigator.pop(c),
        child: Material(
          color: Colors.transparent,
          child: Center(
            child: Container(
              width: 320,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: t.bg, begin: Alignment.topCenter, end: Alignment.bottomCenter),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: t.edge, width: 1.6),
                boxShadow: [BoxShadow(color: t.card.first.withValues(alpha: 0.6), blurRadius: 30)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$title - $tag$lv', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: t.edge)),
                const SizedBox(height: 14),
                SizedBox(height: 260, child: Center(child: big)),
                const SizedBox(height: 8),
                const Text('Tap anywhere to close', style: TextStyle(color: Colors.white54, fontSize: 12)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = th;
    final w = MediaQuery.of(context).size.width;
    final fr = vip ? 'frame_pulse_vipx$lv' : 'frame_pulse_svip$lv';
    final perks = <Widget>[
      card('Color name', FittedBox(child: nm('NAME', 30)), () => show('Color name', nm(myName, 40))),
      card('Frame', ZipAnim('assets/$fr.zip', size: 96, fps: 12), () => show('Frame', HoleFrame(frame: fr, size: 250, child: dp))),
      if (vip)
        card('Nameplate', FittedBox(child: SizedBox(width: 120, height: 48, child: plateWithName(nameplateFor(lv, 0), myName))),
            () => show('Nameplate', SizedBox(width: 260, height: 100, child: plateWithName(nameplateFor(lv, 0), myName))))
      else
        card('Entry effect', FittedBox(child: SvipEntryStrip(lv: lv, name: 'Username', h: 30)),
            () => show('Entry effect', _LoopEntry(lv: lv, name: myName))),
      card('$tag badge', badge(84), () => show('$tag badge', SizedBox(width: 220, height: 220, child: badge(220)))),
      card(
          'Bubble',
          VipBubble(tier: vip ? lv : 10 + lv, child: const Text('Hello~!', style: TextStyle(fontSize: 13, color: Colors.white))),
          () => show('Bubble',
              VipBubble(tier: vip ? lv : 10 + lv, child: const Text('Hello~! Welcome to my room', style: TextStyle(fontSize: 16, color: Colors.white))))),
      card('Mic Wave', WaveRing(on: true, size: 48, wave: t.wave, child: dp(48)),
          () => show('Mic Wave', WaveRing(on: true, size: 120, wave: t.wave, child: dp(120)))),
    ];
    // more gifts for this level (dark gold cards); locked ones show the level they open at
    final car = lv >= 7 ? 'fx_jet' : (lv >= 4 ? 'fx_car_dragon' : 'car_real');
    final more = vip
        ? <List<Object?>>[
            [Icons.auto_awesome_rounded, 'Entry banner', 1, null],
            [Icons.trending_up_rounded, '+${lv * 5}% EXP', 1, null],
            [Icons.text_fields_rounded, 'Coloured name', 2, null],
            [Icons.blur_circular_rounded, 'Seat ring', 3, null],
            [Icons.celebration_rounded, 'Big entry', 4, null],
            [Icons.shield_rounded, 'Anti-kick', 5, null],
            [Icons.card_giftcard_rounded, 'VIP gifts', 6, null],
            [Icons.gif_box_rounded, 'Moving (GIF) photo', 6, null],
            [Icons.view_stream_rounded, 'Entry strip', 1, () => show('Entry strip', _stripDemo(lv, vip: true))],
            [Icons.vertical_align_top_rounded, 'Top of list', 7, null],
            [Icons.workspace_premium_rounded, 'Gold crown + 5% back', 8, null],
          ]
        : <List<Object?>>[
            [Icons.directions_car_filled_rounded, 'Exclusive car', 1, () => playBig(context, car, title: 'Car - SVIP$lv')],
            [Icons.badge_rounded, 'Nameplate', 1, () => playBig(context, nameplateFor(0, lv), title: 'Nameplate - SVIP$lv')],
            [Icons.military_tech_rounded, 'Exclusive page', 1, () => show('Exclusive page', _MiniProfile(lv: lv, small: false, dp: dp))],
            [Icons.flight_rounded, 'Wings on photo', 4, null],
            [Icons.gif_box_rounded, 'Moving (GIF) photo', 1, null], // every SVIP
            [Icons.view_stream_rounded, 'Entry strip', 1, () => show('Entry strip', _stripDemo(lv, vip: false))],
            [Icons.workspace_premium_rounded, 'Crown badge', 8, null],
          ];
    final have = more.where((m) => lv >= (m[2] as int)).length;
    return Scaffold(
      backgroundColor: t.bg.first,
      body: Stack(children: [
        // background: level colours, curtains on the sides, twinkling stars
        Positioned.fill(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            decoration: BoxDecoration(gradient: LinearGradient(colors: t.bg, begin: Alignment.topCenter, end: Alignment.bottomCenter)),
          ),
        ),
        Positioned.fill(child: AnimatedBuilder(animation: tw, builder: (_, __) => CustomPaint(painter: _StagePainter(t, tw.value)))),
        SafeArea(
          child: Column(children: [
            SizedBox(
              height: 44,
              width: double.infinity, // full width so the back button sits on the left, not over the title
              child: Stack(alignment: Alignment.center, children: [
                Text(tag, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: t.edge, letterSpacing: 1)),
                Positioned(
                  left: 8,
                  child: GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black45, border: Border.all(color: Colors.white24)),
                      child: const Icon(Icons.arrow_back_ios_new_rounded, size: 17, color: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
            // level tabs: the chosen one big, gold, glowing line under it
            SizedBox(
              height: 46,
              child: ListView.builder(
                controller: tabs,
                scrollDirection: Axis.horizontal,
                itemCount: 8,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemBuilder: (_, i) {
                  final on = lv == i + 1;
                  return GestureDetector(
                    onTap: () => setState(() => lv = i + 1),
                    child: Container(
                      width: w / 4.3,
                      alignment: Alignment.center,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 200),
                          style: TextStyle(
                              fontSize: on ? 22 : 15,
                              fontWeight: FontWeight.w900,
                              fontStyle: on ? FontStyle.italic : FontStyle.normal,
                              color: on ? const Color(0xFFFFE6A0) : const Color(0xFFD9B865),
                              shadows: on ? [const Shadow(color: Color(0xFFFFB300), blurRadius: 10)] : null),
                          child: Text('$tag${i + 1}'),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: on ? 56 : 0,
                          height: 2.5,
                          decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Colors.transparent, Colors.white, Colors.transparent]),
                              boxShadow: [if (on) const BoxShadow(color: Color(0xFFFFD45E), blurRadius: 6)]),
                        ),
                      ]),
                    ),
                  );
                },
              ),
            ),
            Expanded(
              child: ListView(padding: EdgeInsets.zero, children: [
                const SizedBox(height: 8),
                // the frame big, my picture inside, so its design shows clearly
                Center(child: HoleFrame(key: ValueKey(fr), frame: fr, size: math.min(w * 0.72, 300), child: dp)),
                const SizedBox(height: 4),
                Center(child: nm(myName, 32)),
                // my level line, like the Room Level bar: VIP = gold bought towards the next VIP, SVIP = days left
                _LevelLine(vip: vip),
                if (!vip) ...[
                  const SizedBox(height: 10),
                  const SvipLadder(),
                  // hide my SVIP badge in rooms (the level stays, only the badge is not shown)
                  SwitchListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                    title: const Text('Hide SVIP badge in room', style: TextStyle(fontWeight: FontWeight.w800)),
                    value: Me.opts['hideSvip'] == true,
                    onChanged: (x) {
                      setState(() => Me.opts['hideSvip'] = x);
                      Me.save();
                    },
                  ),
                ],
                if (vip)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                        kVibe
                            ? 'or free forever: buy \$${Me.vipSteps[lv - 1] ~/ (1400 * kCoinX)} of gold in total  ·  you bought \$${Me.bought ~/ (1400 * kCoinX)}'
                            : 'or buy ${_short(Me.vipSteps[lv - 1])} gold at once: VIP$lv opens free for ${Me.kBuyVipDays} days',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFFFFE08A), fontWeight: FontWeight.w700, fontSize: 12.5)),
                  ),
                // podium + the level's crest over a curved panel
                SizedBox(
                  height: 150,
                  child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
                    Positioned(top: 0, left: w * 0.12, right: w * 0.12, height: 46, child: CustomPaint(painter: _PodiumPainter(t))),
                    Positioned(
                      top: 60,
                      left: 0,
                      right: 0,
                      bottom: -40,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [t.card.first, t.bg.last], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                          borderRadius: const BorderRadius.vertical(top: Radius.elliptical(220, 40)),
                        ),
                      ),
                    ),
                    Positioned(top: 10, child: SizedBox(key: ValueKey('cr$tag$lv'), width: 170, height: 130, child: badge(150))),
                  ]),
                ),
                const SizedBox(height: 14),
                _title('$tag Privileges', t),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.74,
                    children: perks,
                  ),
                ),
                const SizedBox(height: 22),
                _title('$tag$lv  ($have/${more.length})', t),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.95,
                    children: [
                      for (final m in more)
                        _goldCard(m[0] as IconData, m[1] as String, lv >= (m[2] as int), m[2] as int, m[3] as VoidCallback?),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ]),
            ),
            // price + join (VIP only - SVIP opens by playing gifts, it can't be bought)
            if (!vip)
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF2B2622),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                  border: Border(top: BorderSide(color: t.edge.withValues(alpha: 0.4))),
                ),
                child: Row(children: [
                  const Icon(Icons.card_giftcard_rounded, color: kGold, size: 28),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                        Me.svipFromPlayed(Me.sent) >= lv || Me.isOwner
                            ? 'SVIP$lv is open for you'
                            : 'Play ${_short(Me.svipSteps[lv - 1])} $kCoinName in gifts in total to open SVIP$lv',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                  ),
                ]),
              )
            else
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
              decoration: BoxDecoration(
                color: const Color(0xFF2B2622),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                border: Border(top: BorderSide(color: t.edge.withValues(alpha: 0.4))),
              ),
              child: Row(children: [
                const Icon(Icons.monetization_on_rounded, color: kGold, size: 30),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(fmt(vip ? kVipPrice[lv] : kSvipPrice[lv - 1]), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: kGold)),
                    const Text('30 Days', style: TextStyle(color: kSub, letterSpacing: 1)),
                  ]),
                ),
                SizedBox(
                  width: 150,
                  child: GoldButton('JOIN $tag', onTap: () {
                    final cost = vip ? kVipPrice[lv] : kSvipPrice[lv - 1];
                    if (!Me.spend(cost)) {
                      toast(context, 'Not enough gold - open Wallet');
                      return;
                    }
                    final now = nowSec();
                    if (vip) {
                      Me.vip = lv > Me.vipNow ? lv : Me.vipNow;
                      Me.vipUntil = (Me.vipUntil > now ? Me.vipUntil : now) + 30 * kDay;
                    } else {
                      Me.svip = lv > Me.svipNow ? lv : Me.svipNow;
                      Me.svipUntil = (Me.svipUntil > now ? Me.svipUntil : now) + 30 * kDay;
                    }
                    Me.save();
                    setState(() {});
                    toast(context, vip ? 'You are VIP${Me.vip} for 30 days' : 'You are SVIP${Me.svip} for 30 days');
                  }),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _title(String s, SvipTheme t) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        _flourish(t, false),
        const SizedBox(width: 10),
        Text(s, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: t.edge,
            shadows: const [Shadow(color: Colors.black54, blurRadius: 6)])),
        const SizedBox(width: 10),
        _flourish(t, true),
      ]);

  Widget _flourish(SvipTheme t, bool flip) => Transform.flip(
      flipX: flip, child: SizedBox(width: 50, height: 14, child: CustomPaint(painter: _FlourishPainter(t.edge))));

  Widget _goldCard(IconData ic, String label, bool on, int need, VoidCallback? tap) => GestureDetector(
        onTap: on ? (tap ?? () => toast(context, '$label - you have it with $tag$lv')) : () => toast(context, '$label comes with $tag$need'),
        child: Opacity(
          opacity: on ? 1 : 0.45,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(colors: [Color(0xFF2E2A22), Color(0xFF121010)], begin: Alignment.topLeft, end: Alignment.bottomRight),
              border: Border.all(color: const Color(0x33FFD45E)),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              ShaderMask(
                  shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFFF0C2), Color(0xFFC9A05A)],
                      begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(r),
                  child: Icon(on ? ic : Icons.lock_rounded, size: 40, color: Colors.white)),
              const SizedBox(height: 6),
              Text(on ? label : '$label\n$tag$need',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFE8C98A))),
            ]),
          ),
        ),
      );
}

/// the entry strip sliding in again and again
class _LoopEntry extends StatefulWidget {
  final int lv;
  final String name;
  const _LoopEntry({required this.lv, required this.name});
  @override
  State<_LoopEntry> createState() => _LoopEntryState();
}

class _LoopEntryState extends State<_LoopEntry> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, c) {
          final v = a.value;
          final x = v < 0.25 ? 1 - Curves.easeOutBack.transform(v / 0.25) : (v > 0.85 ? -(v - 0.85) / 0.15 : 0.0);
          return ClipRect(child: FractionalTranslation(translation: Offset(x * 1.3, 0), child: c));
        },
        child: FittedBox(child: SvipEntryStrip(lv: widget.lv, name: '${widget.name} joined', h: 44)),
      );
}

/// a small profile page in the level's colours (the "Exclusive page")
class _MiniProfile extends StatelessWidget {
  final int lv;
  final bool small;
  final Widget Function(double) dp;
  const _MiniProfile({required this.lv, required this.small, required this.dp});
  @override
  Widget build(BuildContext context) {
    final t = svipTheme(lv);
    final s = small ? 1.0 : 2.4;
    final name = Me.name.isEmpty ? 'Guest' : Me.name;
    return Container(
      width: 96 * s,
      height: 74 * s,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8 * s),
        gradient: LinearGradient(colors: [t.name.first.withValues(alpha: 0.85), t.card.last], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        border: Border.all(color: t.edge, width: 0.8 * s),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        HoleFrame(frame: 'frame_pulse_svip$lv', size: 40 * s, child: dp),
        SizedBox(height: 2 * s),
        svipName(name, lv, size: 7 * s),
        SizedBox(height: 2 * s),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final c in [t.entry.first, t.edge, t.name.last])
            Container(
                margin: EdgeInsets.symmetric(horizontal: 1.5 * s),
                width: 14 * s,
                height: 4 * s,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2 * s))),
        ]),
      ]),
    );
  }
}

// ------------------------------------------------------------------ painters
class _CardPainter extends CustomPainter {
  final SvipTheme t;
  _CardPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(10));
    c.drawRRect(r.shift(const Offset(0, 4)), Paint()..color = Colors.black45..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawRRect(r, Paint()..shader = LinearGradient(colors: t.card, begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(Offset.zero & s));
    // lattice pattern
    c.save();
    c.clipRRect(r);
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const g = 22.0;
    for (double y = -g; y < s.height + g; y += g) {
      for (double x = -g; x < s.width + g; x += g) {
        final path = Path()
          ..moveTo(x, y + g / 2)
          ..lineTo(x + g / 2, y)
          ..lineTo(x + g, y + g / 2)
          ..lineTo(x + g / 2, y + g)
          ..close();
        c.drawPath(path, p);
        c.drawCircle(Offset(x + g / 2, y + g / 2), 2.5, p);
      }
    }
    // top chevron + glossy top
    final ch = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    c.drawPath(Path()..moveTo(s.width / 2 - 9, 3)..lineTo(s.width / 2, 10)..lineTo(s.width / 2 + 9, 3), ch);
    c.drawRect(Rect.fromLTWH(0, 0, s.width, s.height * 0.35),
        Paint()..shader = LinearGradient(colors: [Colors.white.withValues(alpha: 0.12), Colors.transparent],
            begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(Rect.fromLTWH(0, 0, s.width, s.height * 0.35)));
    c.restore();
    c.drawRRect(r.deflate(0.6), Paint()
      ..color = t.edge.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(_CardPainter o) => o.t != t;
}

class _StagePainter extends CustomPainter {
  final SvipTheme t;
  final double v;
  _StagePainter(this.t, this.v);
  static final _stars = List.generate(46, (i) {
    final r = math.Random(i * 7919);
    return [r.nextDouble(), r.nextDouble() * 0.55, r.nextDouble(), 0.8 + r.nextDouble() * 2.2];
  });
  @override
  void paint(Canvas c, Size s) {
    // curtains on both sides with folds
    for (final left in [true, false]) {
      final cw = s.width * 0.2;
      final x0 = left ? 0.0 : s.width - cw;
      final rect = Rect.fromLTWH(x0, 0, cw, s.height * 0.45);
      c.drawRect(rect, Paint()..shader = LinearGradient(
          colors: [Colors.black.withValues(alpha: 0.65), t.bg[1].withValues(alpha: 0.0)],
          begin: left ? Alignment.centerLeft : Alignment.centerRight,
          end: left ? Alignment.centerRight : Alignment.centerLeft).createShader(rect));
      for (var i = 0; i < 5; i++) {
        final fx = x0 + cw * (i + 0.5) / 5;
        c.drawLine(Offset(fx, 0), Offset(fx + (left ? 8 : -8), s.height * 0.42),
            Paint()..color = Colors.white.withValues(alpha: 0.05)..strokeWidth = 3);
      }
    }
    // twinkling stars
    for (final st in _stars) {
      final a = (math.sin((v + st[2]) * math.pi * 2) + 1) / 2;
      final p = Offset(st[0] * s.width, st[1] * s.height);
      c.drawCircle(p, st[3] * 2.4, Paint()..color = const Color(0xFFFFE6A0).withValues(alpha: 0.12 * a)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      c.drawCircle(p, st[3] * 0.7, Paint()..color = Colors.white.withValues(alpha: 0.3 + 0.6 * a));
    }
  }

  @override
  bool shouldRepaint(_StagePainter o) => o.v != v || o.t != t;
}

class _PodiumPainter extends CustomPainter {
  final SvipTheme t;
  _PodiumPainter(this.t);
  @override
  void paint(Canvas c, Size s) {
    final top = Rect.fromLTWH(0, 0, s.width, s.height * 0.55);
    final side = Rect.fromLTWH(0, s.height * 0.27, s.width, s.height * 0.6);
    c.drawOval(side, Paint()..shader = const LinearGradient(colors: [Color(0xFF3A2E22), Color(0xFF0E0A08)],
        begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(side));
    c.drawRect(Rect.fromLTWH(0, s.height * 0.27, s.width, s.height * 0.3),
        Paint()..shader = const LinearGradient(colors: [Color(0xFF6B5A44), Color(0xFF1A140F), Color(0xFF6B5A44)]).createShader(side));
    c.drawOval(top, Paint()..shader = RadialGradient(colors: [const Color(0xFF5A4A3A), const Color(0xFF15100C)]).createShader(top));
    c.drawOval(top.deflate(1), Paint()
      ..color = t.edge.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_PodiumPainter o) => o.t != t;
}

class _FlourishPainter extends CustomPainter {
  final Color c0;
  _FlourishPainter(this.c0);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = c0
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final y = s.height / 2;
    c.drawLine(Offset(0, y), Offset(s.width * 0.75, y), p);
    c.drawPath(Path()..moveTo(s.width * 0.4, y)..quadraticBezierTo(s.width * 0.55, 0, s.width * 0.7, y), p);
    c.drawPath(Path()..moveTo(s.width * 0.4, y)..quadraticBezierTo(s.width * 0.55, s.height, s.width * 0.7, y), p);
    c.drawPath(Path()..moveTo(s.width * 0.75, y - 4)..lineTo(s.width, y)..lineTo(s.width * 0.75, y + 4)..close(), Paint()..color = c0);
  }

  @override
  bool shouldRepaint(_FlourishPainter o) => false;
}

/// the entry strip shown in the VIP / SVIP page: plays again and again (VIP1 = first strip, SVIP = higher strips)
Widget _stripDemo(int lv, {required bool vip}) => _StripLoop(lv: lv, vip: vip);

class _StripLoop extends StatefulWidget {
  final int lv;
  final bool vip;
  const _StripLoop({required this.lv, required this.vip});
  @override
  State<_StripLoop> createState() => _StripLoopState();
}

class _StripLoopState extends State<_StripLoop> {
  int k = 0;
  @override
  Widget build(BuildContext context) {
    final ls = entryLevels();
    final i = (widget.vip ? widget.lv - 1 : widget.lv).clamp(0, ls.length - 1);
    return SizedBox(
      height: 70,
      child: EntryStrip(
        key: ValueKey(k),
        name: Me.name,
        pic: Me.thumb,
        level: ls[i],
        vip: widget.vip ? widget.lv : 10 + widget.lv,
        onDone: () {
          if (mounted) setState(() => k++);
        },
      ),
    );
  }
}

String _short(int n) => n >= 1000000
    ? '${(n / 1000000).toStringAsFixed(n >= 100000000 ? 0 : 1)}M'
    : (n >= 1000 ? '${(n / 1000).toStringAsFixed(1)}K' : '$n');

/// SVIP1..8 ladder: how much playing opens each level; reached ones glow
class SvipLadder extends StatelessWidget {
  const SvipLadder({super.key});
  @override
  Widget build(BuildContext context) {
    final cur = Me.isOwner ? 8 : Me.svipFromPlayed(Me.sent);
    return SizedBox(
      height: 78,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
        for (var i = 0; i < 8; i++)
          Container(
            width: 74,
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(colors: cur > i
                  ? const [Color(0xFF7B1FA2), Color(0xFFE0A93B)]
                  : const [Color(0xFF2A2236), Color(0xFF16131D)]),
              border: Border.all(color: cur == i + 1 ? const Color(0xFFFFE08A) : Colors.white12, width: cur == i + 1 ? 2 : 1),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('SVIP${i + 1}', style: TextStyle(fontWeight: FontWeight.w900, color: cur > i ? Colors.white : Colors.white54)),
              const SizedBox(height: 2),
              Text(_short(Me.svipSteps[i]), style: TextStyle(fontSize: 12, color: cur > i ? const Color(0xFFFFE08A) : Colors.white38)),
              Icon(cur > i ? Icons.lock_open_rounded : Icons.lock_rounded, size: 14, color: cur > i ? const Color(0xFFFFE08A) : Colors.white30),
            ]),
          ),
      ]),
    );
  }
}

/// "Lv.3 ━━━━━━━━──── Lv.4" with what is left, like the Room Level bar
class _LevelLine extends StatelessWidget {
  final bool vip;
  const _LevelLine({required this.vip});

  @override
  Widget build(BuildContext context) {
    late final int cur;
    late final double v;
    late final String left;
    if (vip) {
      cur = kVibe ? Me.vipFromBought(Me.bought) : Me.vipNow;
      final steps = Me.vipSteps;
      if (Me.isOwner || cur >= 8) {
        v = 1;
        left = 'Top level reached';
      } else if (!kVibe) {
        v = cur / 8;
        left = 'Buy ${_short(steps[cur])} gold at once to open VIP${cur + 1}';
      } else {
        final from = cur == 0 ? 0 : steps[cur - 1], to = steps[cur];
        v = ((Me.bought - from) / (to - from)).clamp(0.0, 1.0);
        final need = to - Me.bought;
        left = '${need >= 1000 ? '${(need / 1000).toStringAsFixed(1)}K' : need} gold left to VIP${cur + 1}';
      }
    } else {
      // SVIP opens by playing: gold spent on gifts towards the next SVIP
      cur = Me.svipFromPlayed(Me.sent);
      final steps = Me.svipSteps;
      if (Me.isOwner || cur >= 8) {
        v = 1;
        left = Me.isOwner ? 'Forever' : 'Top level reached';
      } else {
        final from = cur == 0 ? 0 : steps[cur - 1], to = steps[cur];
        v = ((Me.sent - from) / (to - from)).clamp(0.0, 1.0);
        left = 'Play ${_short(to - Me.sent)} more gold in gifts to open SVIP${cur + 1}';
      }
    }
    final tag = vip ? 'VIP' : 'SVIP';
    final next = cur >= 8 ? 8 : cur + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
      child: Column(children: [
        Row(children: [
          Text('$tag$cur', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFFD45E))),
          const SizedBox(width: 10),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Stack(children: [
                Container(height: 9, color: Colors.white12),
                FractionallySizedBox(
                  widthFactor: v,
                  child: Container(
                    height: 9,
                    decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFFFFB300), Color(0xFFFFE08A)])),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(width: 10),
          Text('$tag$next', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFFD45E))),
        ]),
        const SizedBox(height: 3),
        Text(left, style: const TextStyle(color: Color(0xFFFF8A65), fontSize: 12.5, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
