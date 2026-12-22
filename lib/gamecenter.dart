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

  Widget _icon(Widget child, List<Color> c) => Container(
        width: 74,
        height: 74,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c),
          border: Border.all(color: const Color(0xFFFFC94A), width: 3),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 6, offset: Offset(0, 3))],
        ),
        child: child,
      );

  static const _cols = [
    [Color(0xFFE07BF0), Color(0xFF7A5CF0)],
    [Color(0xFF8FF0DC), Color(0xFF4FD88A)],
    [Color(0xFFFFB06A), Color(0xFFF8708A)],
    [Color(0xFF8CC8F0), Color(0xFF5A7CF8)],
    [Color(0xFFE0C06A), Color(0xFFB8925A)],
  ];

  Widget _card(int i, String name, Widget icon, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned.fill(
            top: 14,
            child: Container(
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _cols[i % _cols.length]),
                boxShadow: [BoxShadow(color: _cols[i % _cols.length].last.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 4))],
              ),
              child: Text(name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800, shadows: [Shadow(color: Colors.black38, blurRadius: 3)])),
            ),
          ),
          icon,
        ]),
      );

  Widget _grid(List<Widget> l) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
        sliver: SliverGrid(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 14, crossAxisSpacing: 20, mainAxisExtent: 118),
          delegate: SliverChildListDelegate(l),
        ),
      );

  Widget _pill(IconData i, Color c, int n, VoidCallback? f) => GestureDetector(
        onTap: f,
        child: Container(
          margin: const EdgeInsets.only(right: 10),
          padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0x99402A10)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(i, size: 19, color: c),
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
    Widget img(String a) => Image.asset(a, width: 62, height: 62, fit: BoxFit.contain, gaplessPlayback: true, errorBuilder: (_, __, ___) => const Icon(Icons.casino_rounded, size: 44, color: Colors.white));
    var i = 0;
    final center = <Widget>[
      for (final g in kWheelGames)
        if (AppCfg.gameOn(wheelName(g))) _card(i++, wheelName(g), WheelIcon(g, size: 74), () => _wheel(g)),
      for (final (name, art, page) in <(String, String, Widget)>[
        ('Tic Tac Toe', 'puzzle_piece', const TicTacToePage()),
        ('Quiz Battle', 'light_bulb', const QuizPage()),
        ('Word Challenge', 'books', const WordPage()),
        ('Daily Spin', 'ferris_wheel', const SpinPage()),
        ('Lucky Box', 'wrapped_gift', const LuckyBoxPage()),
      ])
        if (AppCfg.gameOn(name)) _card(i++, name, _icon(img('assets/f3d/$art.png'), const [Color(0xFF5A6BFF), Color(0xFF2A1A8A)]), () => _go(page)),
      _card(i++, 'Snake', _icon(img('assets/game_snake.webp'), const [Color(0xFF3DDC97), Color(0xFF0F6B3A)]), () => openSnake(context)),
    ];
    final rooms = <Widget>[
      _card(0, 'Ludo', _icon(img('assets/game_ludo.webp'), const [Color(0xFFFF6FB0), Color(0xFFB0145A)]), () => _room('Ludo')),
      _card(1, 'Carrom', _icon(img('assets/game_carrom.webp'), const [Color(0xFFFFD45E), Color(0xFFB0700A)]), () => _room('Carrom')),
      _card(2, 'Chess', _icon(img('assets/game_chess.webp'), const [Color(0xFF9AA3B5), Color(0xFF2A2F3D)]), () => _room('Chess')),
      _card(3, 'Domino', _icon(const Icon(Icons.view_agenda_rounded, size: 40, color: Colors.white), const [Color(0xFF4FA3FF), Color(0xFF1B4FB0)]), () => _room('Domino')),
      _card(4, 'Colour Cards', _icon(img('assets/f3d/joker.png'), const [Color(0xFFFF8A3D), Color(0xFFB0300F)]), () => _room('Cards')),
    ];
    return ColoredBox(
      color: const Color(0xFFF5F7FB),
      child: CustomScrollView(slivers: [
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
                    _pill(Icons.monetization_on_rounded, const Color(0xFFFFC21A), Me.gold, null),
                    _pill(Icons.spa_rounded, const Color(0xFFFF9A5A), Me.beans, _shop),
                    const Spacer(),
                    GestureDetector(
                        onTap: _shop,
                        child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFFE0602A)),
                            child: const Text('Beans shop', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)))),
                  ]),
                  const SizedBox(height: 12),
                  const Text('Play daily, open the chests',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])),
                  const SizedBox(height: 12),
                  Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xDDFFFFFF)),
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
                            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFF5F7FB)]))
                        : null,
                    child: Text(e.value, style: TextStyle(fontSize: tab == e.key ? 20 : 17, fontWeight: FontWeight.w900, color: tab == e.key ? const Color(0xFF241A10) : const Color(0xFF9AA0AA))),
                  ),
                ),
              ),
          ]),
        ),
        SliverToBoxAdapter(
          child: GestureDetector(
            onTap: () => _room('Ludo'),
            child: Container(
              height: 76,
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(38),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4FE0F0), Color(0xFF2A8AE8)]),
                border: Border.all(color: const Color(0xFFFFD36A), width: 3),
              ),
              child: Row(children: [
                Image.asset('assets/game_ludo.webp', width: 62, height: 62, gaplessPlayback: true),
                const SizedBox(width: 8),
                const Text('LUDO', style: TextStyle(color: Colors.white, fontSize: 29, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xFFC01A3A), offset: Offset(0, 3), blurRadius: 1)])),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFFFFD040), boxShadow: const [BoxShadow(color: Color(0xFFB07A00), offset: Offset(0, 3))]),
                  child: const Row(children: [
                    Text('Play', style: TextStyle(color: Color(0xFF9A4A00), fontSize: 17, fontWeight: FontWeight.w900)),
                    Icon(Icons.chevron_right_rounded, color: Color(0xFF9A4A00)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
        _grid(tab == 0 ? center : rooms),
      ]),
    );
  }
}
