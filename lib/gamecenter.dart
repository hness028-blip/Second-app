// Second > bottom bar > Games (owner 21 Dec, like the game center he showed): balance, today's chests, Ludo banner,
// and every game as a colourful card. Room games (Ludo, Carrom ...) open in my own room.
import 'package:flutter/material.dart';

import 'launchhue.dart' show launchTint;
import 'liveroom.dart' show LiveRoomPage, createRoom;
import 'me.dart' show fmt;
import 'ownerplus.dart' show AppCfg;
import 'snake.dart' show openSnake;
import 'state.dart';
import 'vibe.dart' show LuckyBoxPage, QuizPage, SpinPage, TicTacToePage, WordPage, missionStep;
import 'wheelgames.dart';

class GameCenterTab extends StatefulWidget {
  final bool on; // this tab is the open one
  const GameCenterTab({super.key, required this.on});
  @override
  State<GameCenterTab> createState() => _GameCenterTabState();
}

class _GameCenterTabState extends State<GameCenterTab> {
  int tab = 0;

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

  /// glossy card with the gold-framed picture standing out of it
  Widget _card(int i, String name, String key, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned.fill(top: 12, child: Image.asset('assets/wg_card${i % 5}.webp', fit: BoxFit.fill, gaplessPlayback: true)),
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
          delegate: SliverChildListDelegate(l),
        ),
      );

  Widget _pill(bool beans, int n, VoidCallback? f) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(right: 10),
          padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0x99402A10)),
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
      decoration: const BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF6FBF8), Color(0xFFDDF8E2), Color(0xFFF8FCF9), Color(0xFFD6F7DC), Color(0xFFF2FBF4)],
              stops: [0, 0.35, 0.55, 0.8, 1])),
      child: Stack(children: [
        CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Stack(children: [
            Positioned.fill(
              child: ShaderMask(
                shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Colors.white, Colors.transparent], stops: [0, 0.6, 1]).createShader(r),
                blendMode: BlendMode.dstIn,
                child: launchTint(Image.asset('assets/home_header_bg.jpg', fit: BoxFit.cover, alignment: Alignment.topCenter, gaplessPlayback: true)),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    _pill(false, Me.gold, null),
                    _pill(true, Me.beans, _shop),
                    const Spacer(),
                    GestureDetector(
                        onTap: _shop,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFFE0602A)),
                            child: const Text('Beans shop', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)))),
                  ]),
                  const SizedBox(height: 12),
                  const Text('Play daily, claim rich rewards', style: TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])),
                  const SizedBox(height: 12),
                  Container(
                      padding: const EdgeInsets.fromLTRB(4, 5, 10, 5),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xE6FFFFFF)),
                      child: WinChests(key: ValueKey(Me.beans), light: true)),
                ]),
              ),
            ),
          ]),
        ),
        SliverToBoxAdapter(
          child: Row(children: [
            for (final e in const ['Game center', 'Game room'].asMap().entries)
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => tab = e.key),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: tab == e.key
                        ? const BoxDecoration(
                            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFDF5E), Color(0xFFFFEE9E), Color(0x00FFF6D0)]))
                        : null,
                    child: Stack(alignment: Alignment.center, children: [
                      if (tab == e.key)
                        Positioned(left: 0, top: 0, bottom: 0, child: Image.asset('assets/wg_tab.webp', fit: BoxFit.contain, gaplessPlayback: true)),
                      Padding(
                        padding: EdgeInsets.only(left: tab == e.key ? 44 : 0),
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(e.value,
                                style: TextStyle(fontSize: tab == e.key ? 20 : 18, fontWeight: FontWeight.w900, color: tab == e.key ? const Color(0xFF241A10) : const Color(0xFF9AA0AA)))),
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
                  Positioned.fill(child: Image.asset('assets/wg_banner.webp', fit: BoxFit.fill, gaplessPlayback: true)),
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
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 84 + MediaQuery.of(context).padding.bottom,
          child: const IgnorePointer(
            child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00E0602A), Color(0xDDE0702A), Color(0xFFB03A10)], stops: [0, 0.42, 1]))),
          ),
        ),
      ]),
    );
  }
}
