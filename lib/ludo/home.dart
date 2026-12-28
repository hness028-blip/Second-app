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
import 'dice.dart';
import 'dicepage.dart';
import 'events.dart';
import 'play.dart';
import 'profile.dart';
import 'sfx.dart';
import 'shop.dart';
import 'skins.dart' show diceOf;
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
      if (mounted) await showOwnerGifts(context);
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
  static const _t = [('Shop', 'n_shop'), ('Clubs', 'n_clubs'), ('Home', 'n_home'), ('Events', 'n_events'), ('AFFI Voice', 'n_voice')];
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom),
        margin: const EdgeInsets.fromLTRB(4, 0, 4, 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1B2C86), Color(0xFF0A1040)]),
          border: Border.all(color: const Color(0xFFFFC23C), width: 2.6),
          boxShadow: const [BoxShadow(color: Color(0xBB000000), blurRadius: 14, offset: Offset(0, 4)), BoxShadow(color: Color(0x66FFB52E), blurRadius: 10)],
        ),
        child: SizedBox(
          height: 66,
          child: Row(children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => go(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutBack,
                    margin: EdgeInsets.fromLTRB(2, i == tab ? 0 : 4, 2, 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: i == tab ? const RadialGradient(center: Alignment(0, .9), radius: 1.1, colors: [Color(0xFFFFB02E), Color(0xFF8A4A08), Color(0xFF3A1C06)]) : null,
                      border: i == tab ? Border.all(color: const Color(0xFFFFE08A), width: 1.8) : null,
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      SizedBox(height: 40, child: OverflowBox(maxHeight: 60, maxWidth: 60, child: NavPic(_t[i].$2, i, on: i == tab))),
                      const SizedBox(height: 1),
                      FittedBox(child: Text(_t[i].$1, maxLines: 1, style: TextStyle(fontFamily: kFont, fontSize: 12.5, color: i == tab ? const Color(0xFFFFF1C0) : Colors.white, shadows: const [Shadow(color: Colors.black, blurRadius: 3)]))),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// a picture of the lower bar; the chosen one moves in its own way: the cart rolls, the shield shines, the house hops, the calendar rings, the mic sends waves
class NavPic extends StatefulWidget {
  const NavPic(this.pic, this.kind, {super.key, this.on = false});
  final String pic;
  final int kind;
  final bool on;
  @override
  State<NavPic> createState() => _NavPicState();
}

class _NavPicState extends State<NavPic> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  @override
  void initState() {
    super.initState();
    if (widget.on) a.repeat();
  }

  @override
  void didUpdateWidget(NavPic o) {
    super.didUpdateWidget(o);
    if (widget.on && !a.isAnimating) a.repeat();
    if (!widget.on && a.isAnimating) a.stop();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final z = widget.on ? 46.0 : 34.0;
    final im = Image.asset('assets/ludo/${widget.pic}.webp', width: z, height: z, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium);
    if (!widget.on) return im;
    return AnimatedBuilder(
      animation: a,
      builder: (_, c) {
        final t = a.value * 2 * pi, s = sin(t);
        return switch (widget.kind) {
          0 => Transform.translate(offset: Offset(s * 4, 0), child: Transform.rotate(angle: s * .07, child: c)),
          1 => ShaderMask(blendMode: BlendMode.srcATop, shaderCallback: (r) => LinearGradient(begin: Alignment(-3 + a.value * 5, -1), end: Alignment(-2 + a.value * 5, 1), colors: const [Color(0x00FFFFFF), Color(0xBBFFFFFF), Color(0x00FFFFFF)]).createShader(r), child: c),
          2 => Transform.translate(offset: Offset(0, -s.abs() * 5), child: Transform.scale(scaleY: 1 - .05 * cos(t * 2), child: c)),
          3 => Transform.rotate(angle: a.value < .5 ? sin(a.value * 12 * pi) * .16 : 0, child: c),
          _ => Stack(alignment: Alignment.center, children: [
              for (final k in const [0.0, .5]) Opacity(opacity: 1 - (a.value + k) % 1, child: Container(width: 24 + 34 * ((a.value + k) % 1), height: 24 + 34 * ((a.value + k) % 1), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFF8CE8FF), width: 2)))),
              c!,
            ]),
        };
      },
      child: im,
    );
  }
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
    Widget art(String f, VoidCallback go, {String name = ''}) => _Press(
          onTap: go,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
            Image.asset('assets/ludo/$f.webp', fit: BoxFit.contain, gaplessPlayback: true),
            if (name.isNotEmpty) Positioned(bottom: 7, child: NamePlate(name)),
          ]),
        );
    final games = <(String, String, VoidCallback)>[
      ('h_friends', '', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FriendsPage()))),
      ('h_arrow', '', () => pick(const Want(game: 'ludo', n: 2, mode: 'arrow'))),
      ('h_pool', '', () => pick(const Want(game: 'pool', n: 2))),
      ('h_carrom', '', () => pick(const Want(game: 'carrom', n: 2))),
      ('h_snakes', '', () => pick(const Want(game: 'snakes', n: 2))),
      ('h_patti', '', () => pick(const Want(game: 'patti', n: 3))),
      ('h_domino', 'Domino', () => pick(const Want(game: 'domino', n: 2))),
      ('h_offline', '', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OfflinePage()))),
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
              Expanded(child: art('h_four', () => pick(const Want(game: 'ludo', n: 4, mode: 'classic')))),
              const SizedBox(width: 12),
              Expanded(child: art('h_quick', () => pick(const Want(game: 'ludo', n: 2, mode: 'quick')))),
            ]),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Expanded(child: art('h_team', () => pick(const Want(game: 'ludo', n: 4, mode: 'team')))),
              const SizedBox(width: 12),
              Expanded(child: art('h_cup', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaguePage())))),
            ]),
          ),
          const SizedBox(height: 14),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: _SideRow()),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Column(children: [
              for (var i = 0; i < games.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(children: [
                    for (final g in [games[i], games[i + 1]]) ...[if (g == games[i + 1]) const SizedBox(width: 12), Expanded(child: art(g.$1, g.$3, name: g.$2))],
                  ]),
                ),
            ]),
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

/// dark plate with a gold edge and a name, as on his cards
class NamePlate extends StatelessWidget {
  const NamePlate(this.t, {super.key});
  final String t;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(10, 3, 14, 4),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2A1A), Color(0xFF0E0A08)]), border: Border.all(color: const Color(0xFFFFC23C), width: 1.8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.play_arrow_rounded, color: Color(0xFFFFD23C), size: 19), Text(t, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14.5))]),
      );
}

/// box of kills, my dice, league: three doors that move
class _SideRow extends StatefulWidget {
  const _SideRow();
  @override
  State<_SideRow> createState() => _SideRowState();
}

class _SideRowState extends State<_SideRow> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = LM.stat('kc'), need = LM.boxNeed, full = k >= need;
    Widget door(Widget pic, String t, List<Color> c, VoidCallback f, {double? part}) => Expanded(
          child: _Press(
            onTap: f,
            child: Container(
              height: 108,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: RadialGradient(center: const Alignment(0, -.3), radius: 1, colors: c),
                border: Border.all(color: const Color(0xFFFFC23C), width: 2.4),
                boxShadow: const [BoxShadow(color: Color(0xFF5A2E04), offset: Offset(0, 4)), BoxShadow(color: Color(0x77000000), blurRadius: 8, offset: Offset(0, 7))],
              ),
              child: Column(children: [
                Expanded(child: Center(child: pic)),
                if (part != null) Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 3), child: ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: part, minHeight: 7, color: const Color(0xFFFFC23C), backgroundColor: const Color(0x99000000)))),
                FittedBox(child: Text(t, maxLines: 1, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14, shadows: [Shadow(color: Colors.black, blurRadius: 3)]))),
              ]),
            ),
          ),
        );
    return Row(children: [
      door(
        AnimatedBuilder(
          animation: a,
          builder: (_, c) => Transform.translate(offset: Offset(0, full ? -7 * sin(a.value * 4 * pi).abs() : 0), child: Transform.rotate(angle: full ? sin(a.value * 12 * pi) * .06 : sin(a.value * 2 * pi) * .02, child: c)),
          child: Image.asset('assets/ludo/chest_big.webp', height: 62, gaplessPlayback: true),
        ),
        full ? 'Open!' : 'Kills $k/$need', const [Color(0xFF7A3AE8), Color(0xFF2A0E7A)], () => openKillBox(context), part: min(1, k / need)),
      door(
        SizedBox(
          width: 90,
          height: 72,
          child: Stack(alignment: Alignment.center, children: [
            AnimatedBuilder(animation: a, builder: (_, __) => CustomPaint(size: const Size(90, 72), painter: _OrbitP(a.value))),
            Floating(by: 3, child: DieCube(diceOf('emperor'), size: 64)),
          ]),
        ),
        'Dice', const [Color(0xFF2F8BF5), Color(0xFF0E2E8E)], () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DicePage()))),
      door(
        AnimatedBuilder(
          animation: a,
          builder: (_, c) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(begin: Alignment(-4 + a.value * 7, -1), end: Alignment(-3 + a.value * 7, 1), colors: const [Color(0x00FFFFFF), Color(0x77FFFFFF), Color(0x00FFFFFF)]).createShader(r),
            child: Transform.scale(scale: 1 + .04 * sin(a.value * 2 * pi), child: c),
          ),
          child: Image.asset('assets/ludo/cup.webp', height: 66, gaplessPlayback: true),
        ),
        'League  ${LM.weekPoints}', const [Color(0xFFE0489A), Color(0xFF6A0E4E)], () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaguePage()))),
    ]);
  }
}

/// ring of light that turns round the dice
class _OrbitP extends CustomPainter {
  _OrbitP(this.t);
  final double t;
  @override
  void paint(Canvas c, Size z) {
    final r = Rect.fromCenter(center: Offset(z.width / 2, z.height * .62), width: z.width * .96, height: z.height * .42);
    c.drawArc(r, t * 2 * pi, 4.4, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..strokeCap = StrokeCap.round..color = const Color(0xFFFFD76A));
    c.drawArc(r.inflate(3), t * 2 * pi, 4.4, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 7..color = const Color(0x44FFB52E)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
  }

  @override
  bool shouldRepaint(_OrbitP o) => o.t != t;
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

  Widget _chip(String t, bool on, VoidCallback f) => GestureDetector(
        onTap: () {
          Sfx.play('tap');
          setState(f);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(17, 9, 17, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: on ? const [Color(0xFFFFE27A), Color(0xFFFFB31E), Color(0xFFF08A00)] : const [Color(0xFF24307E), Color(0xFF0E1448)]),
            border: Border.all(color: on ? const Color(0xFFFFF3B8) : const Color(0xFFB8955A), width: 2),
            boxShadow: [BoxShadow(color: on ? const Color(0xFF9A4E00) : const Color(0xFF05082A), offset: const Offset(0, 4))],
          ),
          child: Text(t, style: TextStyle(fontFamily: kFont, fontSize: 16.5, color: on ? const Color(0xFF2A1400) : Colors.white)),
        ),
      );
  Widget _row(List<Widget> l) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Wrap(spacing: 9, runSpacing: 12, alignment: WrapAlignment.center, children: l));

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final counts = switch (g) { 'carrom' || 'pool' => const [2], 'ludo' when mode == 'team' => const [4], 'ludo' => const [2, 3, 4], 'patti' => const [2, 3, 4, 5], _ => const [2, 3, 4] };
    if (!counts.contains(n)) n = counts.first;
    return Scaffold(
      body: ThemeBg(
        'offline',
        child: SafeArea(
          child: ListView(padding: EdgeInsets.zero, children: [
            SizedBox(
              height: w * .47,
              child: Stack(children: [
                Positioned.fill(child: Image.asset('assets/ludo/isle.webp', fit: BoxFit.cover, alignment: Alignment.topCenter, gaplessPlayback: true)),
                Positioned(left: 12, top: 10, child: Btn3(a: const Color(0xFF9C6BFF), b: const Color(0xFF4A1BB0), r: 16, deep: 4, pad: const EdgeInsets.all(9), onTap: () => Navigator.maybePop(context), child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24))),
              ]),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 24),
              padding: const EdgeInsets.fromLTRB(12, 20, 12, 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                gradient: const RadialGradient(center: Alignment(0, -.2), radius: 1.1, colors: [Color(0xFF5A35C8), Color(0xFF351A92), Color(0xFF220E68)]),
                border: Border.all(color: const Color(0xFFFFC23C), width: 3),
                boxShadow: const [BoxShadow(color: Color(0xFF6A3A06), offset: Offset(0, 6)), BoxShadow(color: Color(0x99000000), blurRadius: 16, offset: Offset(0, 12))],
              ),
              child: Column(children: [
                _row([for (final e in kGameNames.entries) _chip(e.value, g == e.key, () => g = e.key)]),
                if (g == 'ludo') _row([for (final m in const ['classic', 'quick', 'arrow', 'team']) _chip(kModeNames[m]!, mode == m, () => mode = m)]),
                if (counts.length > 1) _row([for (final c in counts) _chip(c == counts.first ? '$c players' : '$c', n == c, () => n = c)]),
                _row([_chip('Against the computer', who == 'bot', () => who = 'bot')]),
                _row([_chip('Friends on this phone', who == 'all', () => who = 'all')]),
                const SizedBox(height: 2),
                Btn3(
                  r: 26, deep: 7, edge: const Color(0xFFFFE08A), pad: const EdgeInsets.symmetric(horizontal: 74, vertical: 12),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PlayPage(LTable.local(Want(game: g, n: n, mode: g == 'ludo' ? mode : ''), people: who == 'all' ? n : 1)))),
                  child: const GT.white('Play', size: 34, edge: Color(0xFF14480A)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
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

/// dark glass with light round it, as on his Clubs and neon Profile pages
class NeonBox extends StatelessWidget {
  const NeonBox({super.key, required this.child, this.pad = const EdgeInsets.all(14)});
  final Widget child;
  final EdgeInsets pad;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(2.4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF35D6FF), Color(0xFF6A5CFF), Color(0xFFE03AFF), Color(0xFF35B6FF)]),
          boxShadow: const [BoxShadow(color: Color(0x995A4CFF), blurRadius: 16)],
        ),
        child: Container(
          padding: pad,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(21.6), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0E1748), Color(0xFF060920)])),
          child: child,
        ),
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
          child: Wrap(spacing: 12, runSpacing: 14, alignment: WrapAlignment.center, children: [
            for (final (k, pic) in const [('ludo', 'h_four'), ('carrom', 'h_carrom'), ('pool', 'h_pool'), ('snakes', 'h_snakes'), ('domino', 'h_domino'), ('patti', 'h_patti')])
              SizedBox(
                width: 156,
                child: _Press(
                  onTap: () {
                    Navigator.pop(c);
                    showBet(context, Want(game: k, n: k == 'patti' ? 3 : 2, mode: k == 'ludo' ? 'classic' : ''));
                  },
                  child: Stack(alignment: Alignment.bottomCenter, children: [Image.asset('assets/ludo/$pic.webp', fit: BoxFit.contain), if (k == 'domino') const Positioned(bottom: 5, child: NamePlate('Domino'))]),
                ),
              ),
          ]),
        ),
      ),
    );
