// AFFI Ludo: buying diamonds, and "My style" - every shelf of things to wear.
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';

import '../guard.dart' show Guard;
import '../me.dart' show StorePage, kPacks;
import '../playbill.dart' show PlayBill;
import '../updater.dart' show kPlayBuild;
import '../state.dart';
import '../svippage.dart' show SvipPage;
import 'art.dart';
import 'dice.dart';
import 'dicepage.dart' show DicePage;
import 'frames.dart';
import 'games.dart' show CarromPic, DominoTile;
import 'home.dart';
import 'owner3.dart' show packBonus;
import 'play.dart' show LudoDialog;
import 'sfx.dart';
import 'skins.dart';
import 'wallet.dart';

class ShopPage extends StatefulWidget {
  const ShopPage({super.key, this.alone = false});
  final bool alone; // opened over another page
  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  bool busy = false;
  @override
  void initState() {
    super.initState();
    Guard.check().then((_) => _r()); // diamonds that were just sent to me
    PlayBill.note.addListener(_note);
    PlayBill.products.addListener(_r);
    if (kPlayBuild && PlayBill.products.value.isEmpty) PlayBill.load();
  }

  void _r() {
    if (mounted) setState(() {});
  }

  void _note() {
    if (mounted && PlayBill.note.value.isNotEmpty) ludoSay(context, PlayBill.note.value);
    _r();
  }

  @override
  void dispose() {
    PlayBill.note.removeListener(_note);
    PlayBill.products.removeListener(_r);
    super.dispose();
  }

  Future<void> _buy(int n) async {
    if (kPlayBuild && !Me.isOwner) {
      if (busy) return;
      busy = true;
      final why = await PlayBill.buy(n);
      busy = false;
      if (why.isNotEmpty && mounted) ludoSay(context, why);
      return;
    }
    if (Me.isOwner) {
      Me.gold += n + (packBonus(n)?.$1 ?? 0);
      await Me.save();
      Sfx.play('coin');
      _r();
      return;
    }
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Diamonds'),
        content: Text('Get diamonds from the official team (owner ID 143 or an official seller). Your ID: ${Me.shownId}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
          FilledButton(
            onPressed: () async {
              Navigator.pop(c);
              final ok = await launchUrl(Uri.parse('https://wa.me/12269712554'), mode: LaunchMode.externalApplication).catchError((_) => false);
              if (!ok) await Clipboard.setData(const ClipboardData(text: '+1 226 971 2554'));
            },
            child: const Text('WhatsApp'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = ListView(padding: EdgeInsets.fromLTRB(14, 8, 14, 100 + MediaQuery.of(context).padding.bottom), children: [
      Row(children: [
        for (final (i, f, w) in [
          (0, 's_vip', () => const SvipPage() as Widget), (1, 's_style', () => const StylePage(shelf: 'token')), (2, 's_frames', () => const StorePage()), //
        ]) ...[
          if (i > 0) const SizedBox(width: 9),
          Expanded(child: GestureDetector(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => w())), child: SizedBox(height: 92, child: Image.asset('assets/ludo/$f.webp', fit: BoxFit.contain, alignment: Alignment.bottomCenter)))),
        ],
      ]),
      const SizedBox(height: 18),
      const Center(child: Ribbon('DIAMONDS', size: 22)),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 14,
        crossAxisSpacing: 12,
        childAspectRatio: .82,
        children: [
          for (var i = 0; i < kPacks.length; i++)
            () {
              final n = (kPacks[i][0] as num).toInt(), more = packBonus(n), hot = more != null || i == 3;
              final price = kPlayBuild ? (PlayBill.products.value[PlayBill.idOf(n)]?.price ?? '\$${kPacks[i][1]}') : '\$${kPacks[i][1]}';
              return GestureDetector(
                onTap: () => _buy(n),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 7, 4, 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: RadialGradient(center: const Alignment(0, -.1), radius: .95, colors: hot ? const [Color(0xFFFFE27A), Color(0xFFF7A81E), Color(0xFFC46A06)] : const [Color(0xFF2F62F0), Color(0xFF1634A8), Color(0xFF0A1A66)]),
                        border: Border.all(color: hot ? const Color(0xFFFFF3B8) : const Color(0xFF8CC4FF), width: 2.4),
                        boxShadow: [BoxShadow(color: hot ? const Color(0xFF7A3E00) : const Color(0xFF060E3E), offset: const Offset(0, 5)), const BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 8))],
                      ),
                      child: Column(children: [
                        FittedBox(child: GT(short(n + (more?.$1 ?? 0)), size: 24)),
                        if (more != null) Text(short(n), style: const TextStyle(color: Color(0xFF5A2A00), fontWeight: FontWeight.w900, fontSize: 12, decoration: TextDecoration.lineThrough)),
                        Expanded(child: Center(child: Floating(by: 1.6, turn: .012, ms: 2600 + i * 240, child: Image.asset('assets/ludo/p_$i.webp', fit: BoxFit.contain, gaplessPlayback: true)))),
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFF59A12)]), border: Border.all(color: const Color(0xFFFFF3B8), width: 1.6), boxShadow: const [BoxShadow(color: Color(0xFF7A3E00), offset: Offset(0, 3))]),
                          child: Center(child: FittedBox(child: GT.white(price, size: 18, edge: const Color(0xFF4A2300)))),
                        ),
                      ]),
                    ),
                  ),
                  if (hot)
                    Positioned(
                      left: -6,
                      top: -9,
                      child: Transform.rotate(
                        angle: -.12,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 118),
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: const LinearGradient(colors: [Color(0xFFFF4A4A), Color(0xFFB50E1E)]), border: Border.all(color: Colors.white70), boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 4, offset: Offset(0, 2))]),
                          child: FittedBox(child: Text(more == null ? 'POPULAR' : '${more.$2} +${short(more.$1)}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 12.5))),
                        ),
                      ),
                    ),
                ]),
              );
            }(),
        ],
      ),
      for (final m in [for (final p in kPacks) packBonus((p[0] as num).toInt())].whereType<(int, String, DateTime)>().take(1))
        Padding(padding: const EdgeInsets.only(top: 16), child: Center(child: Text('${m.$2}: ends in ${leftText(m.$3.difference(DateTime.now()))}', style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 16)))),
      const SizedBox(height: 22),
      const Center(child: Ribbon('COINS', size: 22, a: Color(0xFFFFB300), b: Color(0xFFB5520A))),
      const SizedBox(height: 12),
      Panel3(
        child: Row(children: [
          coinIcon(54),
          const SizedBox(width: 14),
          const Expanded(child: Text('Coins are free: daily bonus, chests and winning games. They are only for playing.', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          Btn3(onTap: () => freeCoins(context), pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 9), child: const GT.white('Free', size: 18, edge: Color(0xFF14480A))),
        ]),
      ),
    ]);
    if (widget.alone) return Page3('Shop', Column(children: [_have(), Expanded(child: list)]));
    return ThemeBg('home', child: SafeArea(bottom: false, child: Column(children: [const TopBar3(), Expanded(child: list)])));
  }

  Widget _have() => Row(mainAxisAlignment: MainAxisAlignment.center, children: [gemIcon(26), const SizedBox(width: 6), GT(short(LM.diamonds), size: 24)]);
}

/// one shelf after the other: dice, tokens, boards ... with a big preview
class StylePage extends StatefulWidget {
  const StylePage({super.key, this.shelf = 'token'});
  final String shelf;
  @override
  State<StylePage> createState() => _StylePageState();
}

class _StylePageState extends State<StylePage> {
  late String sh = widget.shelf;

  Widget _pic(Skin1 s, double z) {
    const c = Color(0xFFE5232B);
    final Widget w = switch (sh) {
      'dice' => DieCube(s, size: z),
      'token' => Row(mainAxisSize: MainAxisSize.min, children: [TokenView(c, s, size: z * .55), TokenView(const Color(0xFF1470E0), s, size: z * .55)]),
      'board' => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/ludo/th_${s.id}.webp', width: z * 1.1, height: z, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => SizedBox(width: z, height: z, child: CustomPaint(painter: LudoBoardP(s)))),
        ),
      'snake' => SizedBox(width: z, height: z, child: CustomPaint(painter: FrameP(s.look, z * .06), child: Padding(padding: EdgeInsets.all(z * .06), child: CustomPaint(painter: SnakeBoardP(s))))),
      'carrom' => SizedBox(width: z, height: z, child: CustomPaint(painter: CarromPic(s))),
      'cloth' => SizedBox(width: z * .62, height: z, child: CustomPaint(painter: ClothP(s, z * .08, z * .1))),
      'patti' => SizedBox(width: z * 1.1, height: z * .8, child: CustomPaint(painter: ClothP(s, z * .08, z * .4))),
      'domino' => SizedBox(width: z * 1.05, height: z * .85, child: CustomPaint(painter: ClothP(s, z * .08, z * .16))),
      'cue' => Transform.rotate(angle: -.8, child: Container(width: z * 1.15, height: z * .12, decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), gradient: LinearGradient(colors: [s.b, s.a]), border: Border.all(color: Colors.white54)))),
      'striker' => Container(width: z * .8, height: z * .8, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(center: const Alignment(-.4, -.5), colors: [Color.lerp(s.a, Colors.white, .5)!, s.a, s.b]), border: Border.all(color: s.b, width: 3), boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 4))]), child: Center(child: s.emoji.isEmpty ? null : pic3d(s.emoji, z * .45))),
      'tile' => DominoTile(3, 5, s, z * .5),
      'back' => PlayCard(null, w: z * .62, back: s),
      _ => CrownPic(s, size: z),
    };
    return SizedBox(height: z, child: Center(child: w));
  }

  void _open(Skin1 s) {
    final have = LM.has(sh, s.id), on = LM.worn(sh) == s.id, vip = kVipOnly.contains(s.id), lv = openLevel(sh, s.id);
    showDialog(
      context: context,
      builder: (c) => LudoDialog(
        title: s.name,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          _pic(s, 150),
          if (!have && lv > 0) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Opens by itself at level $lv. You are level ${LM.level}.\nOr open it now:', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          const SizedBox(height: 18),
          if (have)
            Btn3(
              onTap: () {
                LM.wear(sh, on && sh == 'crown' ? '' : s.id);
                Navigator.pop(c);
                setState(() {});
                Sfx.play('tap');
              },
              pad: const EdgeInsets.symmetric(horizontal: 40, vertical: 12),
              child: GT.white(on ? (sh == 'crown' ? 'Take off' : 'In use') : 'Use', size: 21, edge: const Color(0xFF14480A)),
            )
          else if (vip)
            const Text('Free for VIP $kVipNeed and up', style: TextStyle(color: lGold, fontWeight: FontWeight.w900, fontSize: 17))
          else if (s.kind == 'event')
            const Text('Only in its event week', style: TextStyle(color: lGold, fontWeight: FontWeight.w900, fontSize: 17))
          else
            Btn3(
              a: const Color(0xFFD98BFF), b: const Color(0xFF7A1FC4),
              pad: const EdgeInsets.symmetric(horizontal: 34, vertical: 11),
              onTap: () {
                final why = LM.buy(sh, s);
                Navigator.pop(c);
                if (why.isEmpty) {
                  Sfx.play('open');
                  ludoSay(context, '${s.name} is yours');
                } else {
                  ludoSay(context, why);
                  if (why.startsWith('Not enough')) Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopPage(alone: true)));
                }
                setState(() {});
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [gemIcon(28), const SizedBox(width: 8), GT.white(short(s.price), size: 23, edge: const Color(0xFF34086B))]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = kShelves[sh]!;
    final mine = l.where((s) => LM.has(sh, s.id)).length;
    return Page3(
      'My style',
      Column(children: [
        SizedBox(
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final e in kShelfNames.entries)
              GestureDetector(
                onTap: () => e.key == 'dice' ? Navigator.push(context, MaterialPageRoute(builder: (_) => const DicePage())) : setState(() => sh = e.key),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: sh == e.key ? const Color(0xFFFFB300) : const Color(0x88150B42), border: Border.all(color: sh == e.key ? Colors.white : Colors.white24, width: 2)),
                  child: Text(e.value, style: TextStyle(fontFamily: kFont, fontSize: 15, color: sh == e.key ? const Color(0xFF4A2300) : Colors.white)),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text('$mine of ${l.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)), const SizedBox(width: 18), gemIcon(20), const SizedBox(width: 4), Text(short(LM.diamonds), style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 17))]),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 20),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .76),
            itemCount: l.length,
            itemBuilder: (_, i) {
              final s = l[i], have = LM.has(sh, s.id), on = LM.worn(sh) == s.id, vip = kVipOnly.contains(s.id);
              return GestureDetector(
                onTap: () => _open(s),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? const [Color(0xFFFFC94D), Color(0xFFB5520A)] : have ? const [Color(0xFF6B8BFF), Color(0xFF2A3FA6)] : const [Color(0xCC4A3A8C), Color(0xCC1E1450)]),
                    border: Border.all(color: on ? Colors.white : const Color(0x55FFFFFF), width: 2),
                  ),
                  child: Column(children: [
                    FittedBox(child: Text(s.name, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14))),
                    Expanded(child: FittedBox(child: Padding(padding: const EdgeInsets.all(5), child: _pic(s, 84)))),
                    if (on)
                      const Text('In use', style: TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 13))
                    else if (have)
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF69F0AE), size: 19)
                    else if (vip)
                      const Text('VIP $kVipNeed+', style: TextStyle(fontFamily: kFont, color: lGold, fontSize: 14))
                    else if (s.kind == 'event')
                      const Text('Event', style: TextStyle(fontFamily: kFont, color: lGold, fontSize: 14))
                    else
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [gemIcon(15), const SizedBox(width: 3), Text(short(s.price), style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14))]),
                    if (!have && openLevel(sh, s.id) > 0) Text('Level ${openLevel(sh, s.id)}', style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800)),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

