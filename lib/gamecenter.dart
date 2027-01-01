// Second > bottom bar > Games (owner 21 Dec, like the game center he showed): balance, today's chests, Ludo banner,
// and every game as a colourful card. Room games (Ludo, Carrom ...) open in my own room.
import 'newyear.dart';
import 'package:flutter/material.dart';

import 'flavor.dart';
import 'launchhue.dart' show launchTint;
import 'liveroom.dart' show LiveRoomPage, createRoom;
import 'me.dart' show fmt;
import 'ownerplus.dart' show AppCfg;
import 'snake.dart' show openSnake;
import 'state.dart';
import 'svga.dart' show hueShift, vibeTurn;
import 'vibe.dart' show LuckyBoxPage, QuizPage, SpinPage, TicTacToePage, WordPage, missionStep;
import 'wheelgames.dart';

class GameCenterTab extends StatefulWidget {
  final bool on; // this tab is the open one
  const GameCenterTab({super.key, required this.on});
  @override
  State<GameCenterTab> createState() => _GameCenterTabState();
}

class _GameCenterTabState extends State<GameCenterTab> {
  int tab = kVibe ? 1 : 0; // Mehfil opens with the friends' games

  Future<void> _wheel(WheelGame g) async {
    await openWheel(context, g);
    if (mounted) setState(() {});
  }

  Future<void> _go(Widget w) async {
    missionStep('game');
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    if (mounted) setState(() {});
  }

  /// opens my room and the game in it as soon as the room is loaded
  Future<void> _room(String game) async {
    LiveRoomPage.wantGame = game;
    await createRoom(context, '');
  }

  Widget _icon(String key) => Image.asset('assets/wg_g_$key.webp', width: 78, height: 78, fit: BoxFit.contain, gaplessPlayback: true);

  static const _cardTurn = [2.62, 1.05, 1.57, 0.7, 2.09]; // radians: Mehfil's card colours, none of them pink

  /// glossy card with the gold-framed picture standing out of it
  Widget _card(int i, String name, String key, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Stack(alignment: Alignment.topCenter, children: [
          if (NewYear.on)
            Positioned.fill(
              top: 12,
              child: NyCard(NyTint.at(i * 2 + i ~/ 3), radius: 18, line: 2.2),
            )
          else
            Positioned.fill(
              top: 12,
              child: kVibe
                  ? hueShift(Image.asset('assets/wg_card${i % 5}.webp', fit: BoxFit.fill, gaplessPlayback: true), _cardTurn[i % 5])
                  : Image.asset('assets/wg_card${i % 5}.webp', fit: BoxFit.fill, gaplessPlayback: true)),
          Positioned(
            left: 8,
            right: 8,
            bottom: 5,
            height: 40,
            child: Center(
              child: Text(name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.15, fontWeight: FontWeight.w800, shadows: [Shadow(color: Colors.black38, blurRadius: 3, offset: Offset(0, 1))])),
            ),
          ),
          _icon(key),
        ]),
      );

  Widget _grid(List<Widget> l) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 14, crossAxisSpacing: 22, mainAxisExtent: 128),
          delegate: SliverChildListDelegate(kVibe ? l.reversed.toList() : l), // Mehfil: its own order
        ),
      );

  Widget _pill(bool beans, int n, VoidCallback? f) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(right: 10),
          padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: NewYear.on ? Border.all(color: Colors.white, width: 1.4) : null, color: NewYear.on ? const Color(0xD928304A) : kVibe ? const Color(0x99062A20) : const Color(0x99402A10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            BeanCoin(beans: beans, size: 23),
            const SizedBox(width: 5),
            Text(fmt(n), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ]),
        ),
      );

  void _shop() => Navigator.push(context, MaterialPageRoute(builder: (_) => const BeansShopPage())).then((_) {
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return const SizedBox.shrink();
    var i = 0;
    final center = <Widget>[
      for (final g in kWheelGames)
        if (AppCfg.gameOn(wheelName(g))) _card(i++, wheelName(g), g.key, () => _wheel(g)),
      for (final (name, art, page) in <(String, String, Widget)>[
        ('Tic Tac Toe', 'tt', const TicTacToePage()),
        ('Quiz Battle', 'qz', const QuizPage()),
        ('Word Challenge', 'wd', const WordPage()),
        ('Daily Spin', 'sp', const SpinPage()),
        ('Lucky Box', 'lb', const LuckyBoxPage()),
      ])
        if (AppCfg.gameOn(name)) _card(i++, name, art, () => _go(page)),
      _card(i++, 'Snake', 'sn', () => openSnake(context)),
    ];
    final rooms = <Widget>[
      _card(0, 'Ludo', 'lu', () => _room('Ludo')),
      _card(1, 'Carrom', 'ca', () => _room('Carrom')),
      _card(2, 'Chess', 'ch', () => _room('Chess')),
      _card(3, 'Domino', 'do', () => _room('Domino')),
      _card(4, 'Colour Cards', 'cc', () => _room('Cards')),
    ];
    return DecoratedBox(
      decoration: NewYear.on ? const BoxDecoration(gradient: NewYear.page) : const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: kVibe
                  ? [Color(0xFF0B2A22), Color(0xFF07120F), Color(0xFF0E3A2D), Color(0xFF07120F), Color(0xFF0A241C)]
                  : [Color(0xFFF6FBF8), Color(0xFFDDF8E2), Color(0xFFF8FCF9), Color(0xFFD6F7DC), Color(0xFFF2FBF4)],
              stops: [0, 0.35, 0.55, 0.8, 1])),
      child: Stack(children: [
        CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Stack(children: [
            if (NewYear.on) const NyHeader() else Positioned.fill(
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, 0.6, 1]).createShader(r),
                blendMode: BlendMode.dstIn,
                child: launchTint(vibeTurn(Image.asset('assets/home_header_bg.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter, gaplessPlayback: true))),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (NewYear.on) const NyGap(),
                  Row(children: [
                    ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => _pill(false, Me.goldNow, null)),
                    ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => _pill(true, Me.beansNow, _shop)),
                    const Spacer(),
                    GestureDetector(
                        onTap: _shop,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: NewYear.on ? nyButton(16) : BoxDecoration(borderRadius: BorderRadius.circular(16), color: kVibe ? const Color(0xFF0E7A5A) : const Color(0xFFE0602A)),
                            child: const Text('Beans shop', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)))),
                  ]),
                  const SizedBox(height: 12),
                  Text('Play daily, claim rich rewards', style: TextStyle(color: NewYear.on ? NewYear.ink : Colors.white, fontSize: 21, fontWeight: FontWeight.w900, shadows: NewYear.on ? NewYear.glow : const [Shadow(color: Colors.black87, blurRadius: 6)])),
                  const SizedBox(height: 12),
                  Container(
                      padding: const EdgeInsets.fromLTRB(4, 5, 10, 5),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xE6FFFFFF), border: NewYear.on ? Border.all(color: const Color(0xFFB9C4D6), width: 1.6) : null),
                      child: WinChests(key: ValueKey(Me.beansNow), light: true)),
                ]),
              ),
            ),
          ]),
        ),
        SliverToBoxAdapter(
          child: Row(children: [
            for (final e in kVibe ? const [MapEntry(1, 'Friends'), MapEntry(0, 'Coin games')] : const ['Game center', 'Game room'].asMap().entries)
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => tab = e.key),
                  child: Container(
                    height: 48,
                    margin: NewYear.on ? const EdgeInsets.symmetric(horizontal: 6) : null,
                    alignment: Alignment.center,
                    decoration: NewYear.on
                        ? (tab == e.key ? nyButton(24) : BoxDecoration(borderRadius: BorderRadius.circular(24), color: const Color(0xE6FFFFFF), border: Border.all(color: const Color(0xFFB9C4D6), width: 1.4)))
                        : tab == e.key
                        ? const BoxDecoration(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kVibe ? [Color(0xFFE9C58E), Color(0x66A8784A), Color(0x0007120F)] : [Color(0xFFFFDF5E), Color(0xFFFFEE9E), Color(0x00FFF6D0)]))
                        : null,
                    child: Stack(alignment: Alignment.center, children: [
                      if (tab == e.key && !NewYear.on)
                        Positioned(left: 0, top: 0, bottom: 0, child: Image.asset('assets/wg_tab.webp', fit: BoxFit.contain, gaplessPlayback: true)),
                      Padding(
                        padding: EdgeInsets.only(left: tab == e.key && !NewYear.on ? 44 : 0),
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(e.value,
                                style: TextStyle(fontSize: tab == e.key ? 20 : 18, fontWeight: FontWeight.w900, color: NewYear.on ? (tab == e.key ? Colors.white : const Color(0xFF3A4460)) : tab == e.key ? (kVibe ? Colors.white : const Color(0xFF241A10)) : const Color(0xFF9AA0AA)))),
                      ),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
        SliverToBoxAdapter(
          child: GestureDetector(
            onTap: () => _room('Ludo'),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
              child: AspectRatio(
                aspectRatio: 1080 / 200,
                child: Stack(children: [
                  Positioned.fill(child: kVibe ? hueShift(Image.asset('assets/wg_banner.webp', fit: BoxFit.fill, gaplessPlayback: true), -1.05) : Image.asset('assets/wg_banner.webp', fit: BoxFit.fill, gaplessPlayback: true)),
                  Align(
                    alignment: const Alignment(0.66, 0),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 5, 8, 6),
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE98A), Color(0xFFFFC82E)]),
                          boxShadow: const [BoxShadow(color: Color(0xFFB07A00), offset: Offset(0, 3))]),
                      child: const Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Match', style: TextStyle(color: Color(0xFFA85A10), fontSize: 16, fontWeight: FontWeight.w900)),
                        SizedBox(width: 5),
                        Icon(Icons.arrow_circle_right_rounded, color: Color(0xFF8A5208), size: 20),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
        _grid(tab == 0 ? center : rooms),
        ]),
        if (!NewYear.on) Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 84 + MediaQuery.of(context).padding.bottom,
          child: const IgnorePointer(
            child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: kVibe ? [Color(0x0007120F), Color(0xAA0E5A44), Color(0xFF07120F)] : [Color(0x00E0602A), Color(0xDDE0702A), Color(0xFFB03A10)], stops: [0, 0.42, 1]))),
          ),
        ),
      ]),
    );
  }
}
