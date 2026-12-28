// AFFI Ludo: lobby and its places - Shop, Clubs, Home, Events, AFFI Voice.
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart' show DocumentReference;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dm.dart' show InboxPage;
import '../guard.dart' show goldIn;
import '../roomhome.dart' show RoomsHome;
import '../state.dart';
import 'art.dart';
import 'club.dart';
import 'events.dart';
import 'play.dart';
import 'profile.dart';
import 'sfx.dart';
import 'shop.dart';
import 'skins.dart';
import 'table.dart';
import 'wallet.dart';

void ludoSay(BuildContext c, String t) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(t, style: const TextStyle(fontWeight: FontWeight.w700)), duration: const Duration(seconds: 2)));

class LudoHome extends StatefulWidget {
  const LudoHome({super.key});
  @override
  State<LudoHome> createState() => _LudoHomeState();
}

class _LudoHomeState extends State<LudoHome> {
  int tab = 2;
  DateTime _back = DateTime(2000);

  @override
  void initState() {
    super.initState();
    LM.begin();
    Sfx.init();
    Me.saved.addListener(_r);
    goldIn.addListener(_r);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (LM.dailyOpen && mounted) await showDialog(context: context, builder: (_) => const DailyBox());
      if (mounted) await claimWeek(context);
    });
  }

  void _r() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Me.saved.removeListener(_r);
    goldIn.removeListener(_r);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (did) return;
          if (tab != 2) {
            setState(() => tab = 2);
            return;
          }
          final n = DateTime.now();
          if (n.difference(_back).inMilliseconds < 2000) {
            const MethodChannel('second/keepalive').invokeMethod('toBack').catchError((_) {
              SystemNavigator.pop();
              return null;
            });
          } else {
            _back = n;
            ludoSay(context, 'Press back again to leave');
          }
        },
        child: Scaffold(
          extendBody: tab != 4,
          backgroundColor: const Color(0xFF241A66),
          body: switch (tab) {
            0 => const ShopPage(),
            1 => const ClubsPage(),
            3 => const EventsPage(),
            4 => const RoomsHome(),
            _ => const Lobby(),
          },
          bottomNavigationBar: NavBar3(tab, (i) {
            Sfx.play('tap');
            setState(() => tab = i);
          }),
        ),
      );
}

class NavBar3 extends StatelessWidget {
  const NavBar3(this.tab, this.go, {super.key});
  final int tab;
  final void Function(int) go;
  static const _t = [('Shop', 'shopping_cart'), ('Clubs', 'shield'), ('Home', 'house'), ('Events', 'calendar'), ('AFFI Voice', 'studio_microphone')];
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xF23A2390), Color(0xFF150B42)]),
          border: Border(top: BorderSide(color: Color(0xFFE0A93A), width: 2)),
          boxShadow: [BoxShadow(color: Color(0x99000000), blurRadius: 14)],
        ),
        child: SizedBox(
          height: 66,
          child: Row(children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => go(i),
                  child: Stack(alignment: Alignment.center, children: [
                    if (i == tab) Positioned.fill(child: Container(decoration: const BoxDecoration(gradient: RadialGradient(center: Alignment(0, .3), radius: .75, colors: [Color(0x99FFC94D), Color(0x00FFC94D)])))),
                    Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      AnimatedScale(scale: i == tab ? 1.18 : .92, duration: const Duration(milliseconds: 220), curve: Curves.easeOutBack, child: pic3d(_t[i].$2, 32)),
                      const SizedBox(height: 3),
                      Text(_t[i].$1, maxLines: 1, style: TextStyle(fontFamily: kFont, fontSize: 12.5, color: i == tab ? lGold : Colors.white70)),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      );
}

/// picture, level, coins, diamonds, mail, settings
class TopBar3 extends StatelessWidget {
  const TopBar3({super.key});
  Widget _box(Widget icon, String n, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: Container(
            height: 34,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.only(left: 2, right: 3),
            decoration: BoxDecoration(color: const Color(0xDD0E0A33), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE0A93A), width: 1.6)),
            child: Row(children: [
              icon,
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(n, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 17)))),
              Container(width: 24, height: 24, decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8CF06B), Color(0xFF2E9E1E)])), child: const Icon(Icons.add_rounded, color: Colors.white, size: 21)),
            ]),
          ),
        ),
      );
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Row(children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LudoProfile())),
            child: Padding(padding: const EdgeInsets.only(top: 10), child: Face(Me.name, Me.thumb, size: 50, crown: LM.worn('crown'), level: LM.level, ring: lGold)),
          ),
          const SizedBox(width: 8),
          _box(coinIcon(28), short(LM.coins), () => freeCoins(context)),
          _box(gemIcon(28), short(LM.diamonds), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ShopPage(alone: true)))),
          IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 38), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxPage())), icon: pic3d('envelope', 28)),
          IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 36), onPressed: () => showDialog(context: context, builder: (_) => const SettingsBox()), icon: const Icon(Icons.settings_rounded, color: Colors.white, size: 28)),
        ]),
      );
}

/// coins are always free
void freeCoins(BuildContext context) {
  if (LM.dailyOpen) {
    showDialog(context: context, builder: (_) => const DailyBox());
    return;
  }
  if (LM.takeHelp()) {
    Sfx.play('coin');
    ludoSay(context, '+1,000 free coins');
    return;
  }
  final w = LM.helpWait();
  ludoSay(context, LM.coins >= 500 ? 'Coins are only for playing. Below 500 you get 1,000 free' : 'Free coins again in ${w ~/ 60 + 1} min');
}

class DailyBox extends StatefulWidget {
  const DailyBox({super.key});
  @override
  State<DailyBox> createState() => _DailyBoxState();
}

class _DailyBoxState extends State<DailyBox> {
  int got = 0;
  @override
  Widget build(BuildContext context) => LudoDialog(
        title: 'Daily bonus',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          pic3d('wrapped_gift', 120),
          const SizedBox(height: 8),
          if (got == 0) const Text('Come every day: the bonus grows for 7 days', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)) else Row(mainAxisAlignment: MainAxisAlignment.center, children: [coinIcon(34), const SizedBox(width: 8), GT('+$got', size: 34)]),
          const SizedBox(height: 16),
          Btn3(
            pad: const EdgeInsets.symmetric(horizontal: 44, vertical: 12),
            onTap: () {
              if (got > 0) return Navigator.pop(context);
              setState(() => got = LM.takeDaily());
              Sfx.play('coin');
              if (got == 0) Navigator.pop(context);
            },
            child: GT.white(got == 0 ? 'Open' : 'OK', size: 22, edge: const Color(0xFF14480A)),
          ),
        ]),
      );
}

// ================================================================== lobby
class Lobby extends StatelessWidget {
  const Lobby({super.key});

  @override
  Widget build(BuildContext context) {
    void pick(Want w, {bool friends = false}) => showBet(context, w);
    Widget art(String f, VoidCallback go, {String? pill, Color pillC = const Color(0xFF2E9E1E)}) => _Press(
          onTap: go,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
            Image.asset('assets/ludo/$f.webp', fit: BoxFit.contain, gaplessPlayback: true),
            if (pill != null)
              Positioned(
                bottom: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: LinearGradient(colors: [Color.lerp(pillC, Colors.white, .25)!, pillC]), border: Border.all(color: Colors.white70)),
                  child: Text(pill, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 13)),
                ),
              ),
          ]),
        );
    final games = <(String, String, Color, Color, VoidCallback, bool)>[
      ('Play with Friends', 'handshake', const Color(0xFFFF8AC2), const Color(0xFFC2256F), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsPage())), true),
      ('Quick Arrow', 'rocket', const Color(0xFFB388FF), const Color(0xFF5A1FC9), () => pick(const Want(game: 'ludo', n: 2, mode: 'arrow')), false),
      ('8 Ball Pool', 'pool_8_ball', const Color(0xFF4DD0A1), const Color(0xFF0B6B4B), () => pick(const Want(game: 'pool', n: 2)), false),
      ('Carrom', 'bullseye', const Color(0xFFFFC27A), const Color(0xFFA64B12), () => pick(const Want(game: 'carrom', n: 2)), false),
      ('Snakes & Ladders', 'snake', const Color(0xFF9BE36A), const Color(0xFF2B7A1C), () => pick(const Want(game: 'snakes', n: 2)), false),
      ('Teen Patti', 'joker', const Color(0xFFFF7A8A), const Color(0xFF9A0F2C), () => pick(const Want(game: 'patti', n: 3)), false),
      ('Domino', 'domino', const Color(0xFF7FC4FF), const Color(0xFF1B57B8), () => pick(const Want(game: 'domino', n: 2)), false),
      ('Offline', 'desert_island', const Color(0xFF80DEEA), const Color(0xFF0D6E86), () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OfflinePage())), false),
    ];
    return ThemeBg(
      'home',
      child: SafeArea(
        bottom: false,
        child: ListView(padding: EdgeInsets.only(bottom: 92 + MediaQuery.of(context).padding.bottom), children: [
          const TopBar3(),
          const _Logo(),
          Center(
            child: _Press(
              onTap: () => pick(const Want(game: 'ludo', n: 4, mode: 'classic')),
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
                Image.asset('assets/ludo/play.webp', width: min(290, MediaQuery.of(context).size.width * .72), gaplessPlayback: true),
                Positioned(
                  bottom: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 5),
                    decoration: BoxDecoration(color: const Color(0xFF1B1248), borderRadius: BorderRadius.circular(16), border: Border.all(color: lGold, width: 2)),
                    child: const Text('Find players online', style: TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14)),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Expanded(child: art('card_classic', () => pick(const Want(game: 'ludo', n: 4, mode: 'classic')), pill: 'Most Popular')),
              const SizedBox(width: 12),
              Expanded(child: art('card_quick', () => pick(const Want(game: 'ludo', n: 2, mode: 'quick')))),
            ]),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Expanded(child: art('card_team', () => pick(const Want(game: 'ludo', n: 4, mode: 'team')))),
              const SizedBox(width: 12),
              Expanded(child: art('card_cup', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaguePage())))),
            ]),
          ),
          const SizedBox(height: 14),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: _SideRow()),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.36,
              children: [for (final g in games) GameCard(g.$1, g.$2, g.$3, g.$4, g.$5, mic: g.$6)],
            ),
          ),
        ]),
      ),
    );
  }
}

class _Logo extends StatefulWidget {
  const _Logo();
  @override
  State<_Logo> createState() => _LogoState();
}

class _LogoState extends State<_Logo> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(reverse: true);
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, c) => Transform.translate(offset: Offset(0, -4 * Curves.easeInOut.transform(a.value)), child: c),
        child: Center(child: Image.asset('assets/ludo/name.webp', height: min(180, MediaQuery.of(context).size.width * .44), gaplessPlayback: true)),
      );
}

class _Press extends StatefulWidget {
  const _Press({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback onTap;
  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool d = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => d = true),
        onTapCancel: () => setState(() => d = false),
        onTapUp: (_) => setState(() => d = false),
        onTap: () {
          Sfx.play('tap');
          widget.onTap();
        },
        child: AnimatedScale(scale: d ? .95 : 1, duration: const Duration(milliseconds: 90), child: widget.child),
      );
}

class GameCard extends StatelessWidget {
  const GameCard(this.name, this.icon, this.a, this.b, this.go, {super.key, this.mic = false});
  final String name, icon;
  final Color a, b;
  final VoidCallback go;
  final bool mic;
  @override
  Widget build(BuildContext context) => _Press(
        onTap: go,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]),
            border: Border.all(color: Color.lerp(a, Colors.white, .5)!, width: 2.4),
            boxShadow: [BoxShadow(color: Color.lerp(b, Colors.black, .45)!, offset: const Offset(0, 6)), const BoxShadow(color: Color(0x66000000), blurRadius: 10, offset: Offset(0, 10))],
          ),
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: CustomPaint(painter: _RaysP())),
            Positioned(
              top: 6,
              child: icon == 'domino'
                  ? const SizedBox(width: 84, height: 72, child: _DominoPic())
                  : icon == 'bullseye'
                      ? CustomPaint(size: const Size(74, 74), painter: _CarromPic())
                      : pic3d(icon, 74),
            ),
            Positioned(left: 6, right: 6, bottom: 8, child: FittedBox(fit: BoxFit.scaleDown, child: GT.white(name, size: 21, edge: Color.lerp(b, Colors.black, .55)!))),
            if (mic) Positioned(right: 6, top: 6, child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF29B6F6), border: Border.all(color: Colors.white, width: 2)), child: const Icon(Icons.mic_rounded, color: Colors.white, size: 16))),
          ]),
        ),
      );
}

class _RaysP extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final o = Offset(z.width / 2, z.height * .4), r = z.width;
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      c.drawPath(Path()..addPolygon([o, o + Offset(cos(a) * r, sin(a) * r), o + Offset(cos(a + .22) * r, sin(a + .22) * r)], true), Paint()..color = const Color(0x18FFFFFF));
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _DominoPic extends StatelessWidget {
  const _DominoPic();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DomPic());
}

class _DomPic extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    void one(double x, double y, double a, List<List<double>> dots) {
      c.save();
      c.translate(x, y);
      c.rotate(a);
      final r = RRect.fromRectAndRadius(const Rect.fromLTWH(-15, -30, 30, 60), const Radius.circular(6));
      c.drawRRect(r.shift(const Offset(2, 5)), Paint()..color = const Color(0x66000000));
      c.drawRRect(r, Paint()..color = const Color(0xFFFFFDF5));
      c.drawLine(const Offset(-10, 0), const Offset(10, 0), Paint()..strokeWidth = 2..color = const Color(0x661B1B2A));
      for (final d in dots) {
        c.drawCircle(Offset(d[0], d[1]), 3.2, Paint()..color = const Color(0xFF1B1B2A));
      }
      c.restore();
    }

    one(z.width * .32, z.height * .52, -.3, const [[-7, -22], [7, -8], [0, -15], [-7, 9], [7, 9], [-7, 22], [7, 22]]);
    one(z.width * .68, z.height * .5, .28, const [[-7, -22], [7, -22], [-7, -8], [7, -8], [-7, 9], [7, 22]]);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _CarromPic extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    final s = z.width, r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(s * .12));
    c.drawRRect(r.shift(const Offset(0, 4)), Paint()..color = const Color(0x66000000));
    c.drawRRect(r, Paint()..color = const Color(0xFF5B2B0F));
    c.drawRRect(r.deflate(s * .09), Paint()..color = const Color(0xFFF0CD94));
    for (final o in const [Offset(.15, .15), Offset(.85, .15), Offset(.15, .85), Offset(.85, .85)]) {
      c.drawCircle(o * s, s * .07, Paint()..color = Colors.black);
    }
    c.drawCircle(Offset(s / 2, s / 2), s * .2, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = const Color(0xFF8A2B12));
    var i = 0;
    for (final o in const [Offset(.5, .5), Offset(.38, .44), Offset(.6, .4), Offset(.42, .6), Offset(.62, .58), Offset(.5, .34)]) {
      c.drawCircle(o * s + const Offset(1, 2), s * .07, Paint()..color = const Color(0x55000000));
      c.drawCircle(o * s, s * .07, Paint()..color = i == 0 ? const Color(0xFFE53935) : i.isOdd ? const Color(0xFFFFF6E4) : const Color(0xFF2A2320));
      i++;
    }
    c.drawCircle(Offset(s * .5, s * .78), s * .095, Paint()..color = const Color(0xFF29B6F6));
  }

  @override
  bool shouldRepaint(_) => false;
}

/// chest of kills, event, style: small doors between the big cards
class _SideRow extends StatelessWidget {
  const _SideRow();
  @override
  Widget build(BuildContext context) {
    final k = LM.stat('kc');
    Widget b(String icon, String t, VoidCallback f, {double? part}) => Expanded(
          child: _Press(
            onTap: f,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(color: const Color(0xAA150B42), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x99E0A93A), width: 1.6)),
              child: Column(children: [
                pic3d(icon, 38),
                const SizedBox(height: 3),
                Text(t, maxLines: 1, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 12.5)),
                if (part != null) Padding(padding: const EdgeInsets.fromLTRB(12, 3, 12, 0), child: ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: part, minHeight: 6, color: const Color(0xFF69F0AE), backgroundColor: Colors.white24))),
              ]),
            ),
          ),
        );
    return Row(children: [
      b('package', k >= LM.kChestKills ? 'Open chest!' : 'Kills $k/${LM.kChestKills}', () {
        if (k < LM.kChestKills) return ludoSay(context, 'Kill ${LM.kChestKills - k} more tokens in Ludo to open the chest');
        LM.add('kc', -LM.kChestKills);
        final (c, got) = LM.openChest(Random.secure());
        Sfx.play('open');
        showDialog(context: context, builder: (_) => ChestBox(c, got));
      }, part: min(1, k / LM.kChestKills)),
      b('game_die', 'My style', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StylePage()))),
      b('trophy', 'League', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaguePage()))),
    ]);
  }
}

class ChestBox extends StatelessWidget {
  const ChestBox(this.coins, this.got, {super.key});
  final int coins;
  final List<Skin1> got;
  @override
  Widget build(BuildContext context) => LudoDialog(
        title: 'Chest',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [coinIcon(30), const SizedBox(width: 8), GT('+$coins', size: 28)]),
          const SizedBox(height: 14),
          Wrap(spacing: 14, runSpacing: 10, alignment: WrapAlignment.center, children: [
            for (final g in got)
              Column(children: [
                DieCube(g, size: 74),
                Text(g.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                Text(LM.own.contains(g.id) ? 'Complete!' : '${LM.pieces(g.id)}/${LM.piecesNeed(g)} pieces', style: const TextStyle(color: lGold, fontSize: 12, fontWeight: FontWeight.w800)),
              ]),
          ]),
          const SizedBox(height: 16),
          Btn3(onTap: () => Navigator.pop(context), child: const GT.white('OK', edge: Color(0xFF14480A))),
        ]),
      );
}

// ================================================================== choosing a table
void showBet(BuildContext context, Want w) => showDialog(context: context, builder: (_) => _BetBox(w));

class _BetBox extends StatefulWidget {
  const _BetBox(this.w);
  final Want w;
  @override
  State<_BetBox> createState() => _BetBoxState();
}

class _BetBoxState extends State<_BetBox> {
  late int n = widget.w.n;
  late String mode = widget.w.mode;
  int bet = 1;
  @override
  void initState() {
    super.initState();
    // the biggest table that is comfortable for my coins
    bet = max(0, kBets.lastIndexWhere((b) => b * 5 <= LM.coins));
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.w.game, b = kBets[bet];
    final counts = switch (g) { 'ludo' => mode == 'team' ? const [4] : const [2, 4], 'snakes' || 'domino' => const [2, 3, 4], 'patti' => const [2, 3, 4, 5], _ => const [2] };
    if (!counts.contains(n)) n = counts.last;
    Widget chip(String t, bool on, VoidCallback f) => GestureDetector(
          onTap: () => setState(f),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: on ? const Color(0xFFFFB300) : const Color(0x55000000), border: Border.all(color: on ? Colors.white : Colors.white24, width: 2)),
            child: Text(t, style: TextStyle(fontFamily: kFont, color: on ? const Color(0xFF4A2300) : Colors.white, fontSize: 15)),
          ),
        );
    final prize = g == 'patti' ? null : b * n;
    return LudoDialog(
      title: kGameNames[g]!,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (g == 'ludo') Padding(padding: const EdgeInsets.only(bottom: 12), child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [for (final m in const ['classic', 'quick', 'arrow', 'team']) chip(kModeNames[m]!, mode == m, () => mode = m)])),
        if (counts.length > 1) Padding(padding: const EdgeInsets.only(bottom: 14), child: Wrap(spacing: 8, children: [for (final c in counts) chip('$c players', n == c, () => n = c)])),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Btn3(a: const Color(0xFF7B9BFF), b: const Color(0xFF2B3F9E), pad: const EdgeInsets.all(10), onTap: bet > 0 ? () => setState(() => bet--) : null, child: const Icon(Icons.remove_rounded, color: Colors.white, size: 26)),
          SizedBox(width: 150, child: Column(children: [Row(mainAxisAlignment: MainAxisAlignment.center, children: [coinIcon(32), const SizedBox(width: 8), GT(short(b), size: 30)]), const Text('Table', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700))])),
          Btn3(a: const Color(0xFF7B9BFF), b: const Color(0xFF2B3F9E), pad: const EdgeInsets.all(10), onTap: bet < kBets.length - 1 && kBets[bet + 1] <= LM.coins ? () => setState(() => bet++) : null, child: const Icon(Icons.add_rounded, color: Colors.white, size: 26)),
        ]),
        const SizedBox(height: 10),
        if (prize != null) Text(mode == 'team' && g == 'ludo' ? 'Each winner gets ${short(prize ~/ 2)} coins' : n > 2 ? '1st ${short(prize * 75 ~/ 100)}   2nd ${short(prize - prize * 75 ~/ 100)}' : 'Winner gets ${short(prize)} coins', style: const TextStyle(color: lGold, fontWeight: FontWeight.w900, fontSize: 15)),
        const SizedBox(height: 16),
        Btn3(
          pad: const EdgeInsets.symmetric(horizontal: 52, vertical: 13),
          onTap: () {
            if (LM.coins < b) {
              Navigator.pop(context);
              return freeCoins(context);
            }
            Navigator.pop(context);
            Navigator.push(context, MaterialPageRoute(builder: (_) => FindPage(Want(game: g, n: n, mode: g == 'ludo' ? mode : '', bet: b))));
          },
          child: const GT.white('PLAY', size: 27, edge: Color(0xFF14480A)),
        ),
        const SizedBox(height: 8),
        const Text('Coins have no value and cannot be changed into money', style: TextStyle(color: Colors.white54, fontSize: 11)),
      ]),
    );
  }
}

/// looking for players; after 12 seconds the free seats go to the computer
class FindPage extends StatefulWidget {
  const FindPage(this.want, {super.key});
  final Want want;
  @override
  State<FindPage> createState() => _FindPageState();
}

class _FindPageState extends State<FindPage> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  LTable? t;
  int secs = 0;
  Timer? _s;
  bool gone = false;

  @override
  void initState() {
    super.initState();
    _find();
    _s = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => secs++);
      // the server did not start the table in time
      if (secs >= 26 && (t == null || t!.st == 'wait')) return _computers();
      final x = t;
      if (x != null && x.st == 'wait' && secs >= 12 && (x.host == x.myUid || secs >= 20) && secs % 4 == 0) x.startNow(fill: true);
    });
  }

  Future<void> _find() async {
    try {
      final ref = await Tables.find(widget.want);
      if (!mounted) return;
      final x = LTable.live(widget.want, ref);
      x.addListener(_c);
      setState(() => t = x);
      _c();
    } catch (_) {
      _computers();
    }
  }

  /// nobody can be reached (server full, no internet): the same table with computers, at once
  void _computers() {
    if (!mounted || gone) return;
    gone = true;
    t?.removeListener(_c);
    t?.leave();
    ludoSay(context, 'No players online right now - you play with computers');
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PlayPage(LTable.local(widget.want))));
  }

  void _c() {
    final x = t;
    if (!mounted || gone || x == null) return;
    if (x.st == 'gone') {
      // the host went away: look again
      x.removeListener(_c);
      x.close();
      t = null;
      secs = 0;
      _find();
      return;
    }
    if (x.st == 'play' && x.s.isNotEmpty) {
      gone = true;
      x.removeListener(_c);
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => PlayPage(x)));
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _s?.cancel();
    a.dispose();
    if (!gone) t?.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = t?.seats ?? [meAtTable()];
    return Scaffold(
      body: ThemeBg(
        'home',
        child: SafeArea(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            GT(kGameNames[widget.want.game]!, size: 34),
            const SizedBox(height: 6),
            Text('${kModeNames[widget.want.mode] ?? ''}  -  ${short(widget.want.bet)} coins', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 44),
            Wrap(spacing: 22, runSpacing: 34, alignment: WrapAlignment.center, children: [
              for (var i = 0; i < widget.want.n; i++)
                SizedBox(
                  width: 96,
                  child: Column(children: [
                    if (i < l.length)
                      Face('${l[i]['name']}', '${l[i]['pic'] ?? ''}', size: 82, crown: '${l[i]['crn'] ?? ''}', level: ((l[i]['lv'] as num?) ?? 0).toInt(), bot: l[i]['bot'] == true, ring: lGold)
                    else
                      AnimatedBuilder(
                        animation: a,
                        builder: (_, __) => Container(width: 82, height: 82, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x55000000), border: Border.all(color: Color.lerp(Colors.white24, Colors.white, .5 + .5 * sin(a.value * 2 * pi + i))!, width: 3)), child: Center(child: Transform.rotate(angle: a.value * 2 * pi, child: pic3d('game_die', 40)))),
                      ),
                    const SizedBox(height: 8),
                    Text(i < l.length ? '${l[i]['name']}' : '...', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                  ]),
                ),
            ]),
            const SizedBox(height: 40),
            Text(secs < 12 ? 'Looking for players... $secs' : 'Starting with computer players...', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 26),
            Btn3(a: const Color(0xFFFF7A7A), b: const Color(0xFFC62828), pad: const EdgeInsets.symmetric(horizontal: 34, vertical: 11), onTap: () => Navigator.pop(context), child: const GT.white('Cancel', size: 20, edge: Color(0xFF5C0A0A))),
          ]),
        ),
      ),
    );
  }
}

// ================================================================== friends
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});
  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final code = TextEditingController();
  String g = 'ludo', mode = 'classic';
  int n = 4;
  bool busy = false;

  Future<void> _make() async {
    setState(() => busy = true);
    try {
      final w = Want(game: g, n: g == 'carrom' || g == 'pool' ? 2 : (mode == 'team' && g == 'ludo' ? 4 : n), mode: g == 'ludo' ? mode : '', bet: g == 'patti' ? 100 : 0);
      if (w.bet > LM.coins) throw Exception();
      final (ref, _) = await Tables.friends(w);
      if (mounted) _open(w, ref);
    } catch (_) {
      if (mounted) ludoSay(context, 'Could not make the table - try again');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _join() async {
    if (code.text.trim().length != 6) return ludoSay(context, 'Write the 6 numbers of the code');
    setState(() => busy = true);
    final (why, w, ref) = await Tables.byCode(code.text);
    if (!mounted) return;
    setState(() => busy = false);
    if (w == null) return ludoSay(context, why);
    _open(w, ref!);
  }

  void _open(Want w, DocumentReference<Map<String, dynamic>> ref) => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => WaitPage(w, ref)));

  @override
  Widget build(BuildContext context) => Page3(
        'Play with Friends',
        ListView(padding: const EdgeInsets.all(16), children: [
          Panel3(
            child: Column(children: [
              const GT('Join a table', size: 22),
              const SizedBox(height: 10),
              TextField(
                controller: code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 30, letterSpacing: 8),
                decoration: InputDecoration(counterText: '', hintText: '000000', hintStyle: const TextStyle(color: Colors.white24), filled: true, fillColor: const Color(0x66000000), border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none)),
              ),
              const SizedBox(height: 12),
              Btn3(onTap: busy ? null : _join, pad: const EdgeInsets.symmetric(horizontal: 44, vertical: 11), child: const GT.white('Join', size: 21, edge: Color(0xFF14480A))),
            ]),
          ),
          const SizedBox(height: 16),
          Panel3(
            child: Column(children: [
              const GT('Make a table', size: 22),
              const SizedBox(height: 12),
              Pick3([for (final e in kGameNames.entries) (e.key, e.value)], g, (v) => setState(() => g = v)),
              if (g == 'ludo') ...[const SizedBox(height: 12), Pick3(const [('classic', 'Classic'), ('quick', 'Quick'), ('arrow', 'Quick Arrow'), ('team', 'Team up')], mode, (v) => setState(() => mode = v))],
              if (g != 'carrom' && g != 'pool' && !(g == 'ludo' && mode == 'team')) ...[const SizedBox(height: 12), Pick3(const [('2', '2 players'), ('3', '3'), ('4', '4')], '$n', (v) => setState(() => n = int.parse(v)))],
              const SizedBox(height: 16),
              Btn3(a: const Color(0xFFFF8AC2), b: const Color(0xFFC2256F), onTap: busy ? null : _make, pad: const EdgeInsets.symmetric(horizontal: 44, vertical: 11), child: const GT.white('Make table', size: 21, edge: Color(0xFF5C0A32))),
            ]),
          ),
        ]),
      );
}

/// friends come in with the code; talk while waiting
class WaitPage extends StatefulWidget {
  const WaitPage(this.want, this.ref, {super.key});
  final Want want;
  final DocumentReference<Map<String, dynamic>> ref;
  @override
  State<WaitPage> createState() => _WaitPageState();
}

class _WaitPageState extends State<WaitPage> {
  late final LTable t = LTable.live(widget.want, widget.ref);
  bool gone = false;
  @override
  void initState() {
    super.initState();
    t.addListener(_c);
  }

  void _c() {
    if (!mounted || gone) return;
    if (t.st == 'gone') {
      ludoSay(context, 'The table was closed');
      gone = true;
      Navigator.pop(context);
      return;
    }
    if (t.st == 'play' && t.s.isNotEmpty) {
      gone = true;
      t.removeListener(_c);
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PlayPage(t, friends: true)));
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    if (!gone) t.leave();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final host = t.host == t.myUid, full = t.seats.length >= widget.want.n;
    return Page3(
      kGameNames[widget.want.game]!,
      ListView(padding: const EdgeInsets.all(18), children: [
        Panel3(
          child: Column(children: [
            const Text('Send this code to your friends', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            GT(t.code.isEmpty ? '......' : t.code, size: 46),
            const SizedBox(height: 10),
            Btn3(
              a: const Color(0xFF7B9BFF), b: const Color(0xFF2B3F9E),
              onTap: t.code.isEmpty
                  ? null
                  : () {
                      Clipboard.setData(ClipboardData(text: 'AFFI Ludo - ${kGameNames[widget.want.game]}. Table code: ${t.code}'));
                      ludoSay(context, 'Copied - paste it to your friends');
                    },
              child: const GT.white('Copy', size: 18),
            ),
          ]),
        ),
        const SizedBox(height: 26),
        Wrap(alignment: WrapAlignment.center, spacing: 20, runSpacing: 26, children: [
          for (var i = 0; i < widget.want.n; i++)
            SizedBox(
              width: 92,
              child: Column(children: [
                if (i < t.seats.length) Face('${t.seats[i]['name']}', '${t.seats[i]['pic'] ?? ''}', size: 74, crown: '${t.seats[i]['crn'] ?? ''}', ring: lGold) else Container(width: 74, height: 74, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x55000000), border: Border.all(color: Colors.white38, width: 3)), child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white54, size: 32)),
                const SizedBox(height: 6),
                Text(i < t.seats.length ? '${t.seats[i]['name']}' : 'Free', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
        ]),
        const SizedBox(height: 30),
        if (host) Center(child: Btn3(pad: const EdgeInsets.symmetric(horizontal: 44, vertical: 13), onTap: () => t.startNow(fill: true), child: GT.white(full ? 'Start' : 'Start with computers', size: 21, edge: const Color(0xFF14480A)))) else const Text('Waiting for the host to start...', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
      ]),
    );
  }
}

// ================================================================== offline
class OfflinePage extends StatefulWidget {
  const OfflinePage({super.key});
  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  String g = 'ludo', mode = 'classic', who = 'bot';
  int n = 2;
  @override
  Widget build(BuildContext context) => Page3(
        'Offline',
        ListView(padding: const EdgeInsets.all(16), children: [
          Center(child: pic3d('desert_island', 120)),
          Panel3(
            child: Column(children: [
              Pick3([for (final e in kGameNames.entries) (e.key, e.value)], g, (v) => setState(() => g = v)),
              if (g == 'ludo') ...[const SizedBox(height: 12), Pick3(const [('classic', 'Classic'), ('quick', 'Quick'), ('arrow', 'Quick Arrow'), ('team', 'Team up')], mode, (v) => setState(() => mode = v))],
              if (g != 'carrom' && g != 'pool' && !(g == 'ludo' && mode == 'team')) ...[const SizedBox(height: 12), Pick3(const [('2', '2 players'), ('3', '3'), ('4', '4')], '$n', (v) => setState(() => n = int.parse(v)))],
              const SizedBox(height: 12),
              Pick3(const [('bot', 'Against the computer'), ('all', 'Friends on this phone')], who, (v) => setState(() => who = v)),
              const SizedBox(height: 18),
              Btn3(
                pad: const EdgeInsets.symmetric(horizontal: 50, vertical: 13),
                onTap: () {
                  final k = g == 'carrom' || g == 'pool' ? 2 : (g == 'ludo' && mode == 'team' ? 4 : n);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => PlayPage(LTable.local(Want(game: g, n: k, mode: g == 'ludo' ? mode : ''), people: who == 'all' ? k : 1))));
                },
                child: const GT.white('Play', size: 25, edge: Color(0xFF14480A)),
              ),
            ]),
          ),
        ]),
      );
}

// ================================================================== small parts used by many pages
class Page3 extends StatelessWidget {
  const Page3(this.title, this.child, {super.key, this.bg = 'home'});
  final String title, bg;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: ThemeBg(
          bg,
          child: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(children: [
                  Btn3(a: const Color(0xFF9C6BFF), b: const Color(0xFF4A1BB0), r: 14, deep: 4, pad: const EdgeInsets.all(8), onTap: () => Navigator.maybePop(context), child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22)),
                  Expanded(child: Center(child: FittedBox(child: GT(title, size: 27)))),
                  const SizedBox(width: 40),
                ]),
              ),
              Expanded(child: child),
            ]),
          ),
        ),
      );
}

class Panel3 extends StatelessWidget {
  const Panel3({super.key, required this.child, this.pad = const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsets pad;
  @override
  Widget build(BuildContext context) => Container(
        padding: pad,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xDD4A2CB0), Color(0xDD1F1260)]),
          border: Border.all(color: const Color(0xFFE0A93A), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: child,
      );
}

class Pick3 extends StatelessWidget {
  const Pick3(this.list, this.value, this.go, {super.key});
  final List<(String, String)> list;
  final String value;
  final void Function(String) go;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
        for (final e in list)
          GestureDetector(
            onTap: () => go(e.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: e.$1 == value ? const Color(0xFFFFB300) : const Color(0x55000000), border: Border.all(color: e.$1 == value ? Colors.white : Colors.white24, width: 2)),
              child: Text(e.$2, style: TextStyle(fontFamily: kFont, color: e.$1 == value ? const Color(0xFF4A2300) : Colors.white, fontSize: 15)),
            ),
          ),
      ]);
}


/// the games button of a voice room: the voice of the room goes on while playing (the table then has no mic of its own)
void openLudoGames(BuildContext context) => showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF241A66),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
            for (final (k, icon, col) in const [('ludo', 'game_die', Color(0xFF7C4DFF)), ('carrom', 'bullseye', Color(0xFFC96A1E)), ('pool', 'pool_8_ball', Color(0xFF159C68)), ('snakes', 'snake', Color(0xFF4CAF50)), ('domino', 'domino', Color(0xFF2F7DE0)), ('patti', 'joker', Color(0xFFC2185B))])
              SizedBox(
                width: 104,
                height: 112,
                child: GameCard(kGameNames[k]!, icon, Color.lerp(col, Colors.white, .3)!, Color.lerp(col, Colors.black, .35)!, () {
                  Navigator.pop(c);
                  showBet(context, Want(game: k, n: k == 'patti' ? 3 : 2, mode: k == 'ludo' ? 'classic' : ''));
                }),
              ),
          ]),
        ),
      ),
    );
