// Colour Cards: UNO-style card game inside the room, 2-6 players live.
// Card codes: colour letter r/g/b/y/w + value: 0-9, S (skip), R (reverse), D (+2), W (wild), F (wild +4).
import 'dart:math';
import 'package:flutter/material.dart';
import 'gamekit.dart';
import 'ui.dart';

const _colOf = {
  'r': Color(0xFFE53935),
  'g': Color(0xFF2EAD4B),
  'b': Color(0xFF1E6FE0),
  'y': Color(0xFFF2B705),
  'w': Color(0xFF222222),
};
const _colName = {'r': 'Red', 'g': 'Green', 'b': 'Blue', 'y': 'Yellow'};

void openCards(BuildContext context, GameDocRef room, {required bool roomOwner}) =>
    openRoomGame(context, () => CardsView(game: room.collection('game').doc('cards'), roomOwner: roomOwner));

List<String> _newDeck() {
  final d = <String>[];
  for (final c in ['r', 'g', 'b', 'y']) {
    d.add('${c}0');
    for (var n = 1; n <= 9; n++) {
      d..add('$c$n')..add('$c$n');
    }
    for (final s in ['S', 'R', 'D']) {
      d..add('$c$s')..add('$c$s');
    }
  }
  for (var i = 0; i < 4; i++) {
    d..add('wW')..add('wF');
  }
  return d..shuffle(Random());
}

String _val(String card) => card.substring(1);

bool _fits(String card, String top, String colour) {
  if (card[0] == 'w') return true;
  return card[0] == colour || _val(card) == _val(top);
}

class CardsView extends StatefulWidget {
  const CardsView({super.key, required this.game, required this.roomOwner});
  final GameDocRef game;
  final bool roomOwner;
  @override
  State<CardsView> createState() => _CardsViewState();
}

class _CardsViewState extends LiveGameState<CardsView> {
  @override
  GameDocRef get doc => widget.game;
  @override
  int get maxPlayers => 6;

  List<String> handOf(String uid) => (((g['hands'] as Map?)?[uid] as List?) ?? const []).map((e) => e.toString()).toList();
  String get top => (g['top'] ?? 'r0').toString();
  String get colour => (g['colour'] ?? top[0]).toString();

  static List<String> _list(dynamic v) => ((v as List?) ?? const []).map((e) => e.toString()).toList();

  /// Takes [n] cards from the deck, turning the played pile back into a deck when it runs out.
  static List<String> _take(Map<String, dynamic> d, int n) {
    var deck = _list(d['deck']);
    final out = <String>[];
    for (var i = 0; i < n; i++) {
      if (deck.isEmpty) {
        deck = _list(d['pile'])..shuffle(Random());
        d['pile'] = <String>[];
      }
      if (deck.isEmpty) break;
      out.add(deck.removeLast());
    }
    d['deck'] = deck;
    return out;
  }

  void _start(Map<String, dynamic> d) {
    final ps = gamePlayers(d)..shuffle(Random());
    d['players'] = ps;
    d['deck'] = _newDeck();
    d['pile'] = <String>[];
    final hands = <String, dynamic>{};
    for (final p in ps) {
      hands[p['uid'] as String] = _take(d, 7);
    }
    // first top card must be a number
    var first = _take(d, 1).first;
    while (!RegExp(r'^[rgby][0-9]$').hasMatch(first)) {
      d['deck'] = [first, ..._list(d['deck'])]..shuffle(Random());
      first = _take(d, 1).first;
    }
    d['hands'] = hands;
    d['top'] = first;
    d['colour'] = first[0];
    d['dir'] = 1;
    d['turn'] = 0;
    d['drew'] = false;
    d['state'] = 'play';
    d['winner'] = null;
    d['log'] = 'Cards dealt - ${ps.first['name']} starts';
  }

  int _next(Map<String, dynamic> d, int from, [int steps = 1]) {
    final n = gamePlayers(d).length;
    final dir = d['dir'] as int? ?? 1;
    return ((from + dir * steps) % n + n) % n;
  }

  Future<void> _play(String card) async {
    if (!myTurn) return;
    String? pick;
    if (card[0] == 'w') {
      pick = await _pickColour();
      if (pick == null) return;
    }
    await tx((d) {
      final ps = gamePlayers(d);
      final t = d['turn'] as int? ?? 0;
      if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != gameMe) return;
      final hands = Map<String, dynamic>.from(d['hands'] as Map);
      final hand = _list(hands[gameMe]);
      final top = (d['top'] ?? '').toString();
      final colour = (d['colour'] ?? top[0]).toString();
      if (!hand.contains(card) || !_fits(card, top, colour)) return;
      hand.remove(card);
      hands[gameMe] = hand;
      d['pile'] = [..._list(d['pile']), top];
      d['top'] = card;
      d['colour'] = pick ?? card[0];
      d['drew'] = false;
      final me = ps[t]['name'];
      var log = '$me played ${_label(card)}';
      var next = _next(d, t);
      switch (_val(card)) {
        case 'S':
          log += ' - ${ps[next]['name']} skipped';
          next = _next(d, t, 2);
          break;
        case 'R':
          d['dir'] = -(d['dir'] as int? ?? 1);
          next = ps.length == 2 ? t : _next(d, t);
          log += ' - direction changed';
          break;
        case 'D':
        case 'F':
          final n = _val(card) == 'D' ? 2 : 4;
          final victim = ps[next]['uid'] as String;
          hands[victim] = [..._list(hands[victim]), ..._take(d, n)];
          log += ' - ${ps[next]['name']} draws $n';
          next = _next(d, t, 2);
          break;
      }
      if (pick != null) log += ' (${_colName[pick]})';
      d['hands'] = hands;
      if (hand.isEmpty) {
        d['state'] = 'done';
        d['winner'] = me;
        d['log'] = '$me played the last card!';
        return;
      }
      if (hand.length == 1) log += ' - LAST CARD!';
      d['turn'] = next;
      d['log'] = log;
    });
  }

  void _draw() => tx((d) {
        final ps = gamePlayers(d);
        final t = d['turn'] as int? ?? 0;
        if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != gameMe || d['drew'] == true) return;
        final hands = Map<String, dynamic>.from(d['hands'] as Map);
        final got = _take(d, 1);
        hands[gameMe] = [..._list(hands[gameMe]), ...got];
        d['hands'] = hands;
        d['drew'] = true;
        d['log'] = '${ps[t]['name']} drew a card';
      });

  void _pass() => tx((d) {
        final ps = gamePlayers(d);
        final t = d['turn'] as int? ?? 0;
        if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != gameMe || d['drew'] != true) return;
        d['drew'] = false;
        d['turn'] = _next(d, t);
        d['log'] = '${ps[t]['name']} passed';
      });

  @override
  void passIdle(Map<String, dynamic> d, int stuck) {
    final ps = gamePlayers(d);
    final uid = ps[stuck]['uid'] as String;
    final hands = Map<String, dynamic>.from(d['hands'] as Map);
    hands[uid] = [..._list(hands[uid]), ..._take(d, 1)];
    d['hands'] = hands;
    d['drew'] = false;
    d['turn'] = _next(d, stuck);
    d['log'] = '${ps[stuck]['name']} took too long - drew 1, turn passed';
  }

  @override
  void onLeaveDuringPlay(Map<String, dynamic> d, int idx, String uid) {
    final hands = Map<String, dynamic>.from((d['hands'] as Map?) ?? {});
    final cards = _list(hands.remove(uid));
    d['hands'] = hands;
    d['deck'] = [..._list(d['deck']), ...cards]..shuffle(Random());
    d['drew'] = false;
  }

  Future<String?> _pickColour() => showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: kCard,
          title: const Text('Pick a colour', style: TextStyle(color: kText, fontWeight: FontWeight.w900)),
          content: Wrap(spacing: 12, runSpacing: 12, children: [
            for (final k in ['r', 'g', 'b', 'y'])
              GestureDetector(
                onTap: () => Navigator.pop(c, k),
                child: Container(
                  width: 96,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _colOf[k], borderRadius: BorderRadius.circular(14)),
                  child: Text(_colName[k]!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
              ),
          ]),
        ),
      );

  static String _label(String c) {
    final v = _val(c);
    final name = c[0] == 'w' ? '' : '${_colName[c[0]]} ';
    switch (v) {
      case 'S':
        return '${name}Skip';
      case 'R':
        return '${name}Reverse';
      case 'D':
        return '$name+2';
      case 'W':
        return 'Wild';
      case 'F':
        return 'Wild +4';
    }
    return '$name$v';
  }

  @override
  Widget build(BuildContext context) {
    final ps = players;
    final mine = myIdx >= 0 ? handOf(gameMe) : <String>[];
    final playing = state == 'play';
    return Column(children: [
      header('COLOUR CARDS'),
      const SizedBox(height: 6),
      playersRow(
        colorOf: (_) => _colOf[colour] ?? kGold,
        sub: playing ? (i) => '${handOf(ps[i]['uid'] as String).length} cards' : null,
      ),
      Expanded(
        child: Center(
          child: playing || state == 'done'
              ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  // deck
                  GestureDetector(
                    onTap: myTurn && g['drew'] != true ? _draw : null,
                    child: AnimatedBuilder(
                      animation: pulse,
                      builder: (_, __) => Transform.scale(
                        scale: myTurn && g['drew'] != true ? 1 + 0.05 * pulse.value : 1,
                        child: const CardFace('', back: true, w: 84),
                      ),
                    ),
                  ),
                  const SizedBox(width: 26),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
                    child: Column(key: ValueKey(top + colour), mainAxisSize: MainAxisSize.min, children: [
                      CardFace(top, w: 96),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(color: _colOf[colour], borderRadius: BorderRadius.circular(12)),
                        child: Text(_colName[colour] ?? '', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                      ),
                    ]),
                  ),
                ])
              : const Text('Colour Cards: match the colour or number.\nSkip, Reverse, +2, Wild and Wild +4.\nFirst to empty the hand wins!',
                  textAlign: TextAlign.center, style: TextStyle(color: kSub, height: 1.5)),
        ),
      ),
      footerInfo(),
      if (playing && myIdx >= 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            Expanded(
              child: Text(
                myTurn
                    ? (g['drew'] == true ? 'Play a card or pass' : 'Your turn - play a card or tap the deck')
                    : (turn < ps.length ? '${ps[turn]['name']}\'s turn' : ''),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            if (myTurn && g['drew'] == true) SizedBox(width: 100, child: gameBtn('Pass', kCard2, kText, _pass)),
          ]),
        ),
      if (mine.isNotEmpty)
        SizedBox(
          height: 128,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            children: [
              for (final c in mine)
                () {
                  final ok = myTurn && _fits(c, top, colour);
                  return GestureDetector(
                    onTap: ok ? () => _play(c) : null,
                    child: AnimatedPadding(
                      duration: const Duration(milliseconds: 200),
                      padding: EdgeInsets.only(right: 4, top: ok ? 0 : 16),
                      child: Opacity(opacity: !myTurn || ok ? 1 : 0.55, child: CardFace(c, w: 72)),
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

class CardFace extends StatelessWidget {
  const CardFace(this.card, {super.key, this.back = false, this.w = 72});
  final String card;
  final bool back;
  final double w;
  @override
  Widget build(BuildContext context) {
    final h = w * 1.45;
    if (back || card.length < 2) {
      return Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(w * 0.14),
          gradient: const LinearGradient(colors: [Color(0xFF2B1B4A), Color(0xFF120B22)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3))],
        ),
        alignment: Alignment.center,
        child: Transform.rotate(angle: -0.35, child: GoldText('CARDS', size: w * 0.2)),
      );
    }
    final c = _colOf[card[0]]!;
    final v = card.substring(1);
    final sym = {'S': '⊘', 'R': '⇄', 'D': '+2', 'W': '★', 'F': '+4'}[v] ?? v;
    final wild = card[0] == 'w';
    return Container(
      width: w,
      height: h,
      padding: EdgeInsets.all(w * 0.07),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(w * 0.14),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 3))],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(w * 0.1),
          color: wild ? null : c,
          gradient: wild
              ? const SweepGradient(colors: [Color(0xFFE53935), Color(0xFFF2B705), Color(0xFF2EAD4B), Color(0xFF1E6FE0), Color(0xFFE53935)])
              : LinearGradient(colors: [Color.lerp(c, Colors.white, 0.18)!, c, Color.lerp(c, Colors.black, 0.2)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Stack(children: [
          Positioned(left: 4, top: 2, child: Text(sym, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: w * 0.16))),
          Center(
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: w * 0.62,
                height: h * 0.55,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.all(Radius.elliptical(w * 0.31, h * 0.28))),
                alignment: Alignment.center,
                child: Transform.rotate(
                  angle: 0.5,
                  child: Text(sym,
                      style: TextStyle(
                          color: wild ? const Color(0xFF222222) : c,
                          fontWeight: FontWeight.w900,
                          fontSize: w * (sym.length > 1 ? 0.3 : 0.4),
                          shadows: const [Shadow(color: Colors.black26, blurRadius: 2, offset: Offset(1, 1))])),
                ),
              ),
            ),
          ),
          Positioned(
              right: 4,
              bottom: 2,
              child: Transform.rotate(
                  angle: pi, child: Text(sym, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: w * 0.16)))),
        ]),
      ),
    );
  }
}
