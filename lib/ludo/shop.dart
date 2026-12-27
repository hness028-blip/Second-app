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
import 'games.dart' show DominoTile;
import 'home.dart';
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
      Me.gold += n;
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
        Expanded(child: GameCard('VIP & SVIP', 'crown', const Color(0xFFFFD36A), const Color(0xFFB5650A), () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const SvipPage()));
            })),
        const SizedBox(width: 12),
        Expanded(child: GameCard('My style', 'game_die', const Color(0xFF9C8BFF), const Color(0xFF4A22C4), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StylePage())))),
        const SizedBox(width: 12),
        Expanded(child: GameCard('Frames, entries', 'wrapped_gift', const Color(0xFFFF8AC2), const Color(0xFFB01E68), () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const StorePage()));
            })),
      ].map((w) => w is Expanded ? Expanded(child: SizedBox(height: 118, child: w.child)) : w).toList()),
      const SizedBox(height: 18),
      const Center(child: Ribbon('DIAMONDS', size: 22)),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 14,
        crossAxisSpacing: 12,
        childAspectRatio: .72,
        children: [
          for (var i = 0; i < kPacks.length; i++)
            () {
              final n = (kPacks[i][0] as num).toInt(), hot = i == 3;
              return Btn3(
                a: hot ? const Color(0xFFFFE57F) : const Color(0xFF5AC8FF), b: hot ? const Color(0xFFE09A12) : const Color(0xFF1558C9), r: 18, pad: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                onTap: () => _buy(n),
                child: Column(children: [
                  FittedBox(child: GT(short(n), size: 23)),
                  Expanded(child: Center(child: SizedBox(width: 78, height: 60, child: Stack(alignment: Alignment.center, children: [for (var k = 0; k < 1 + (i ~/ 2).clamp(0, 4); k++) Transform.translate(offset: Offset((k.isEven ? 1 : -1) * (k * 8.0), (k % 3) * 6.0 - 4), child: gemIcon(46 - k * 3.0))])))),
                  FittedBox(child: GT.white(kPlayBuild ? (PlayBill.products.value[PlayBill.idOf(n)]?.price ?? '\$${kPacks[i][1]}') : '\$${kPacks[i][1]}', size: 18)),
                ]),
              );
            }(),
        ],
      ),
      const SizedBox(height: 16),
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
  const StylePage({super.key, this.shelf = 'dice'});
  final String shelf;
  @override
  State<StylePage> createState() => _StylePageState();
}

class _StylePageState extends State<StylePage> {
  late String sh = widget.shelf;
  String part = 'basic';

  Widget _pic(Skin1 s, double z, {bool grey = false}) {
    const c = Color(0xFFE5232B);
    final Widget w = switch (sh) {
      'dice' => DieCube(s, size: z, grey: grey),
      'token' => Row(mainAxisSize: MainAxisSize.min, children: [TokenView(c, s, size: z * .55), TokenView(const Color(0xFF1470E0), s, size: z * .55)]),
      'board' => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.asset('assets/ludo/th_${s.id}.webp', width: z * 1.1, height: z, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => SizedBox(width: z, height: z, child: CustomPaint(painter: LudoBoardP(s)))),
        ),
      'snake' => SizedBox(width: z, height: z, child: CustomPaint(painter: SnakeBoardP(s))),
      'carrom' => _swatch(s, z, s.a, s.b, Icons.circle_outlined),
      'cloth' => _swatch(s, z, s.a, s.ink, Icons.sports_baseball_rounded),
      'cue' => Transform.rotate(angle: -.8, child: Container(width: z * 1.15, height: z * .12, decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), gradient: LinearGradient(colors: [s.b, s.a]), border: Border.all(color: Colors.white54)))),
      'striker' => Container(width: z * .8, height: z * .8, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(center: const Alignment(-.4, -.5), colors: [Color.lerp(s.a, Colors.white, .5)!, s.a, s.b]), border: Border.all(color: s.b, width: 3), boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6, offset: Offset(0, 4))]), child: Center(child: s.emoji.isEmpty ? null : pic3d(s.emoji, z * .45))),
      'tile' => DominoTile(3, 5, s, z * .5),
      'back' => PlayCard(null, w: z * .62, back: s),
      _ => CrownPic(s, size: z),
    };
    return SizedBox(height: z, child: Center(child: w));
  }

  Widget _swatch(Skin1 s, double z, Color a, Color b, IconData i) => Container(
        width: z,
        height: z,
        padding: EdgeInsets.all(z * .1),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(z * .16), color: b, border: Border.all(color: Colors.white38)),
        child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: RadialGradient(colors: [Color.lerp(a, Colors.white, .2)!, a])), child: Icon(i, color: s.ink, size: z * .4)),
      );

  void _open(Skin1 s) {
    final have = LM.has(sh, s.id), on = LM.worn(sh) == s.id, vip = kVipOnly.contains(s.id), piece = sh == 'dice' && s.kind != 'event' && s.price > 0 && !vip;
    showDialog(
      context: context,
      builder: (c) => LudoDialog(
        title: s.name,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          _pic(s, 150),
          if (sh == 'dice') Padding(padding: const EdgeInsets.only(top: 12), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [for (final n in const [0, 1, 5, 6]) Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: DieFace(n, s, size: 46))])),
          if (piece && !have) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Pieces ${LM.pieces(s.id)}/${LM.piecesNeed(s)} - every piece makes it cheaper', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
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
              child: Row(mainAxisSize: MainAxisSize.min, children: [gemIcon(28), const SizedBox(width: 8), GT.white(short(LM.priceOf(s)), size: 23, edge: const Color(0xFF34086B))]),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var l = kShelves[sh]!;
    if (sh == 'dice') l = l.where((d) => part == 'basic' ? d.kind == 'basic' : d.kind == part).toList();
    final mine = l.where((s) => LM.has(sh, s.id)).length;
    return Page3(
      'My style',
      Column(children: [
        SizedBox(
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final e in kShelfNames.entries)
              GestureDetector(
                onTap: () => setState(() => sh = e.key),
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
        if (sh == 'dice') Padding(padding: const EdgeInsets.only(top: 8), child: Pick3(const [('basic', 'Basic'), ('craft', 'Special'), ('event', 'Event')], part, (v) => setState(() => part = v))),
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
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [gemIcon(15), const SizedBox(width: 3), Text(short(LM.priceOf(s)), style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14))]),
                    if (!have && sh == 'dice' && s.kind != 'event' && !vip && LM.pieces(s.id) > 0) Text('${LM.pieces(s.id)}/${LM.piecesNeed(s)}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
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

