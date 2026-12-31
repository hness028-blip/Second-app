// Domino (double-six) inside the room, 2-4 players live.
// Tiles are "a-b". The chain is a list of placed tiles already turned so they read left to right.
import 'dart:math';
import 'package:flutter/material.dart';
import 'gamekit.dart';
import 'ui.dart';

void openDomino(BuildContext context, GameDocRef room, {required bool roomOwner}) =>
    openRoomGame(context, () => DominoView(game: room.collection('game').doc('domino'), roomOwner: roomOwner));

List<int> _t(String s) => s.split('-').map(int.parse).toList();
int _pips(String s) => _t(s).fold(0, (a, b) => a + b);

class DominoView extends StatefulWidget {
  const DominoView({super.key, required this.game, required this.roomOwner});
  final GameDocRef game;
  final bool roomOwner;
  @override
  State<DominoView> createState() => _DominoViewState();
}

class _DominoViewState extends LiveGameState<DominoView> {
  @override
  GameDocRef get doc => widget.game;
  @override
  int get maxPlayers => 4;
  final scroll = ScrollController();

  static List<String> _list(dynamic v) => ((v as List?) ?? const []).map((e) => e.toString()).toList();
  List<String> handOf(String uid) => _list((g['hands'] as Map?)?[uid]);
  List<String> get chain => _list(g['chain']);
  int? get leftEnd => chain.isEmpty ? null : _t(chain.first)[0];
  int? get rightEnd => chain.isEmpty ? null : _t(chain.last)[1];

  bool _canPlay(String tile, List<String> ch) {
    if (ch.isEmpty) return true;
    final v = _t(tile), l = _t(ch.first)[0], r = _t(ch.last)[1];
    return v.contains(l) || v.contains(r);
  }

  void _start(Map<String, dynamic> d) {
    final ps = gamePlayers(d)..shuffle(Random());
    final all = <String>[for (var a = 0; a <= 6; a++) for (var b = a; b <= 6; b++) '$a-$b']..shuffle(Random());
    final hands = <String, dynamic>{};
    for (final p in ps) {
      hands[p['uid'] as String] = all.sublist(0, 7);
      all.removeRange(0, 7);
    }
    // whoever holds the highest double starts
    var first = 0, best = -1;
    for (var i = 0; i < ps.length; i++) {
      for (final t in _list(hands[ps[i]['uid']])) {
        final v = _t(t);
        if (v[0] == v[1] && v[0] > best) {
          best = v[0];
          first = i;
        }
      }
    }
    d['players'] = ps;
    d['hands'] = hands;
    d['yard'] = all;
    d['chain'] = <String>[];
    d['turn'] = first;
    d['passes'] = 0;
    d['state'] = 'play';
    d['winner'] = null;
    d['log'] = '${ps[first]['name']} starts${best >= 0 ? ' (has double $best)' : ''}';
  }

  Future<void> _play(String tile) async {
    if (!myTurn) return;
    final ch = chain;
    if (!_canPlay(tile, ch)) return;
    var side = 'r';
    if (ch.isNotEmpty) {
      final v = _t(tile);
      final l = leftEnd!, r = rightEnd!;
      final fitL = v.contains(l), fitR = v.contains(r);
      if (fitL && fitR && l != r) {
        final s = await showDialog<String>(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: kCard,
            title: const Text('Which end?', style: TextStyle(color: kText, fontWeight: FontWeight.w900)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, 'l'), child: Text('Left ($l)')),
              TextButton(onPressed: () => Navigator.pop(c, 'r'), child: Text('Right ($r)')),
            ],
          ),
        );
        if (s == null) return;
        side = s;
      } else {
        side = fitR ? 'r' : 'l';
      }
    }
    await tx((d) {
      final ps = gamePlayers(d);
      final t = d['turn'] as int? ?? 0;
      if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != gameMe) return;
      final hands = Map<String, dynamic>.from(d['hands'] as Map);
      final hand = _list(hands[gameMe]);
      final ch = _list(d['chain']);
      if (!hand.contains(tile) || !_canPlay(tile, ch)) return;
      final v = _t(tile);
      if (ch.isEmpty) {
        ch.add(tile);
      } else if (side == 'r') {
        final r = _t(ch.last)[1];
        if (!v.contains(r)) return;
        ch.add(v[0] == r ? '${v[0]}-${v[1]}' : '${v[1]}-${v[0]}');
      } else {
        final l = _t(ch.first)[0];
        if (!v.contains(l)) return;
        ch.insert(0, v[1] == l ? '${v[0]}-${v[1]}' : '${v[1]}-${v[0]}');
      }
      hand.remove(tile);
      hands[gameMe] = hand;
      d['hands'] = hands;
      d['chain'] = ch;
      d['passes'] = 0;
      final me = ps[t]['name'];
      if (hand.isEmpty) {
        d['state'] = 'done';
        d['winner'] = me;
        d['log'] = '$me played the last tile!';
        return;
      }
      d['turn'] = (t + 1) % ps.length;
      d['log'] = '$me played [${v[0]}|${v[1]}]${hand.length == 1 ? ' - one tile left!' : ''}';
    });
    if (scroll.hasClients) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (scroll.hasClients) {
          scroll.animateTo(side == 'r' ? scroll.position.maxScrollExtent : 0,
              duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }
      });
    }
  }

  void _drawOrPass() => tx((d) {
        final ps = gamePlayers(d);
        final t = d['turn'] as int? ?? 0;
        if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != gameMe) return;
        final hands = Map<String, dynamic>.from(d['hands'] as Map);
        final hand = _list(hands[gameMe]);
        final ch = _list(d['chain']);
        if (hand.any((x) => _canPlay(x, ch))) return;
        final yard = _list(d['yard']);
        if (yard.isNotEmpty) {
          hand.add(yard.removeLast());
          hands[gameMe] = hand;
          d['hands'] = hands;
          d['yard'] = yard;
          d['log'] = '${ps[t]['name']} took a tile';
          return;
        }
        _passTurn(d, t);
      });

  void _passTurn(Map<String, dynamic> d, int t) {
    final ps = gamePlayers(d);
    final passes = (d['passes'] as int? ?? 0) + 1;
    d['passes'] = passes;
    if (passes >= ps.length) {
      // blocked: lowest pip count wins
      final hands = (d['hands'] as Map?) ?? {};
      var w = 0, low = 1 << 30;
      for (var i = 0; i < ps.length; i++) {
        final s = _list(hands[ps[i]['uid']]).fold<int>(0, (a, x) => a + _pips(x));
        if (s < low) {
          low = s;
          w = i;
        }
      }
      d['state'] = 'done';
      d['winner'] = ps[w]['name'];
      d['log'] = 'Game blocked - ${ps[w]['name']} has the fewest dots ($low)';
      return;
    }
    d['turn'] = (t + 1) % ps.length;
    d['log'] = '${ps[t]['name']} passed';
  }

  @override
  void passIdle(Map<String, dynamic> d, int stuck) {
    final ps = gamePlayers(d);
    _passTurn(d, stuck);
    if (d['state'] == 'play') d['log'] = '${ps[stuck]['name']} took too long - turn passed';
  }

  @override
  void onLeaveDuringPlay(Map<String, dynamic> d, int idx, String uid) {
    final hands = Map<String, dynamic>.from((d['hands'] as Map?) ?? {});
    final tiles = _list(hands.remove(uid));
    d['hands'] = hands;
    d['yard'] = [..._list(d['yard']), ...tiles]..shuffle(Random());
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ps = players;
    final mine = myIdx >= 0 ? handOf(gameMe) : <String>[];
    final playing = state == 'play';
    final ch = chain;
    final stuck = myTurn && !mine.any((x) => _canPlay(x, ch));
    final yardN = _list(g['yard']).length;
    return Column(children: [
      header('DOMINO'),
      const SizedBox(height: 6),
      playersRow(sub: playing ? (i) => '${handOf(ps[i]['uid'] as String).length} tiles' : null),
      const SizedBox(height: 8),
      Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const RadialGradient(colors: [Color(0xFF1F7A4D), Color(0xFF0E4A2D)], radius: 1.1),
            border: Border.all(color: const Color(0xFF8B5A2B), width: 6),
          ),
          child: ch.isEmpty
              ? Center(
                  child: Text(playing ? 'Play the first tile' : 'Domino: match the dots on either end.\nNo match? Take a tile from the pile.\nFirst to play all tiles wins!',
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, height: 1.5)))
              : Center(
                  child: SingleChildScrollView(
                    controller: scroll,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(12),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                      for (var i = 0; i < ch.length; i++)
                        TweenAnimationBuilder<double>(
                          key: ValueKey('${ch[i]}@$i/${ch.length}'),
                          tween: Tween(begin: 0.6, end: 1),
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeOutBack,
                          builder: (_, s, child) => Transform.scale(scale: s, child: child),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 1.5),
                            child: () {
                              final v = _t(ch[i]);
                              return Tile(v[0], v[1], size: 30, vertical: v[0] == v[1]);
                            }(),
                          ),
                        ),
                    ]),
                  ),
                ),
        ),
      ),
      if (playing) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Pile: $yardN tiles', style: const TextStyle(color: kSub, fontSize: 12))),
      footerInfo(),
      if (playing && myIdx >= 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            Expanded(
              child: Text(
                myTurn ? (stuck ? 'No match - ${yardN > 0 ? 'take a tile' : 'pass'}' : 'Your turn - tap a shining tile') : (turn < ps.length ? '${ps[turn]['name']}\'s turn' : ''),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            if (stuck) SizedBox(width: 120, child: gameBtn(yardN > 0 ? 'Take tile' : 'Pass', kGold, Colors.black, _drawOrPass)),
          ]),
        ),
      if (mine.isNotEmpty)
        SizedBox(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              for (final t in mine)
                () {
                  final ok = myTurn && _canPlay(t, ch);
                  final v = _t(t);
                  return GestureDetector(
                    onTap: ok ? () => _play(t) : null,
                    child: AnimatedBuilder(
                      animation: pulse,
                      builder: (_, child) => Padding(
                        padding: EdgeInsets.fromLTRB(4, ok ? 4 - 4 * pulse.value : 12, 4, 0),
                        child: Opacity(opacity: !myTurn || ok ? 1 : 0.5, child: child),
                      ),
                      child: Tile(v[0], v[1], size: 34, vertical: true, glow: ok),
                    ),
                  );
                }(),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
        child: playing
            ? (myIdx >= 0 ? Align(alignment: Alignment.centerRight, child: TextButton(onPressed: leave, child: const Text('Quit', style: TextStyle(color: kSub)))) : const SizedBox())
            : lobbyBar(minPlayers: 2, start: _start, roomOwner: widget.roomOwner),
      ),
    ]);
  }
}

/// One domino tile, ivory with black dots.
class Tile extends StatelessWidget {
  const Tile(this.a, this.b, {super.key, this.size = 30, this.vertical = false, this.glow = false});
  final int a, b;
  final double size;
  final bool vertical, glow;
  @override
  Widget build(BuildContext context) {
    final half = SizedBox(width: size, height: size);
    final kids = <Widget>[
      Stack(children: [half, Positioned.fill(child: CustomPaint(painter: _Dots(a)))]),
      Container(width: vertical ? size * 0.8 : 1.4, height: vertical ? 1.4 : size * 0.8, color: Colors.black45),
      Stack(children: [half, Positioned.fill(child: CustomPaint(painter: _Dots(b)))]),
    ];
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.18),
        gradient: const LinearGradient(colors: [Color(0xFFFFFDF6), Color(0xFFE8E1CC)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: glow ? kGold : const Color(0xFFB9AE8F), width: glow ? 2.4 : 1),
        boxShadow: [
          const BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(1, 2)),
          if (glow) BoxShadow(color: kGold.withOpacity(0.6), blurRadius: 10),
        ],
      ),
      child: vertical
          ? Column(mainAxisSize: MainAxisSize.min, children: kids)
          : Row(mainAxisSize: MainAxisSize.min, children: kids),
    );
  }
}

class _Dots extends CustomPainter {
  _Dots(this.n);
  final int n;
  @override
  void paint(Canvas canvas, Size s) {
    const pos = {
      0: <List<int>>[],
      1: [[1, 1]],
      2: [[0, 0], [2, 2]],
      3: [[0, 0], [1, 1], [2, 2]],
      4: [[0, 0], [2, 0], [0, 2], [2, 2]],
      5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]],
      6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
    };
    final p = Paint()..color = const Color(0xFF1B1B1B);
    final r = s.width * 0.1;
    for (final q in pos[n] ?? const <List<int>>[]) {
      final o = Offset(s.width * (0.22 + 0.28 * q[0]), s.height * (0.22 + 0.28 * q[1]));
      canvas.drawCircle(o, r, p);
    }
  }

  @override
  bool shouldRepaint(covariant _Dots old) => old.n != n;
}
