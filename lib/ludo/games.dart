// AFFI Ludo: the middle of the playing screen for every game.
import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../carrom.dart' show Piece, simulate;
import '../fx.dart' show vipBadge, svipBadge;
import '../ledger.dart' show Ledger;
import '../social.dart' show showUserCard;
import '../state.dart' show Me;
import 'art.dart';
import 'board3d.dart';
import 'dice.dart';
import 'frames.dart';
import 'pictable.dart';
import 'play.dart' show LudoDialog;
import 'rules.dart';
import 'sfx.dart';
import 'skins.dart';
import 'table.dart';

/// dark blue plate with a gold edge, as under the players of his pictures
class Plate3 extends StatelessWidget {
  const Plate3({super.key, required this.child, this.a = const Color(0xFF24357E), this.b = const Color(0xFF0B1240), this.pad = const EdgeInsets.symmetric(horizontal: 11, vertical: 5)});
  final Widget child;
  final Color a, b;
  final EdgeInsets pad;
  @override
  Widget build(BuildContext context) => Container(
        padding: pad,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [a, b]),
          border: Border.all(color: const Color(0xFFFFC23C), width: 2),
          boxShadow: const [BoxShadow(color: Color(0xFF6A3A06), offset: Offset(0, 3)), BoxShadow(color: Color(0x88000000), blurRadius: 6, offset: Offset(0, 5))],
        ),
        child: child,
      );
}

typedef Chip3 = Widget Function(int seat, {bool right, double size, Widget? extra});

Color kGameSeatColour(LTable t, int i) {
  final g = t.want.game;
  if (g == 'ludo' || g == 'snakes') {
    final c = ints(t.s['cols']);
    if (i < c.length) return kHouses[g == 'ludo' ? t.skin('board').look : 0][c[i]];
  }
  return const [Color(0xFF29B6F6), Color(0xFFFF7043), Color(0xFF66BB6A), Color(0xFFFFCA28), Color(0xFFAB47BC)][i % 5];
}

/// tap on a player: his card, with the real profile when he is a person
void showPlayer(BuildContext context, Map<String, dynamic> p, LTable t) {
  int n(String k) => ((p[k] as num?) ?? 0).toInt();
  showDialog(
    context: context,
    builder: (c) => LudoDialog(
      title: '${p['name']}',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 22),
        Face('${p['name']}', '${p['pic'] ?? ''}', size: 92, crown: '${p['crn'] ?? ''}', bot: p['bot'] == true, level: n('lv')),
        const SizedBox(height: 12),
        if (p['bot'] == true) const Text('Computer player', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w700)),
        if ('${p['sid'] ?? ''}'.isNotEmpty) Text('ID ${p['sid']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if ('${p['crn'] ?? ''}'.isNotEmpty) ...[CrownBadge('${p['crn']}', h: 28), const SizedBox(width: 6)],
          if (n('vip') > 0) vipBadge(n('vip')),
          if (n('sv') > 0) ...[const SizedBox(width: 6), svipBadge(n('sv'))],
        ]),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [DieCube(diceOf('${p['dice']}'), size: 54), const SizedBox(width: 10), Text(diceOf('${p['dice']}').name, style: const TextStyle(color: Colors.white, fontFamily: kFont, fontSize: 18))]),
        if (p['bot'] != true && '${p['sid'] ?? ''}'.isNotEmpty) ...[
          const SizedBox(height: 16),
          Btn3(onTap: () {
            Navigator.pop(c);
            showUserCard(context, {'uid': p['uid'], 'sid': p['sid'], 'name': p['name'], 'pic': p['pic'] ?? '', 'vip': n('vip'), 'sv': n('sv')});
          }, child: const GT.white('Profile, follow, message', size: 16, edge: Color(0xFF14480A))),
        ],
      ]),
    ),
  );
}

class GameView extends StatelessWidget {
  const GameView({super.key, required this.table, required this.pulse, required this.chip});
  final LTable table;
  final Animation<double> pulse;
  final Chip3 chip;
  @override
  Widget build(BuildContext context) => switch (table.want.game) {
        'ludo' => LudoView3(table, pulse, chip),
        'snakes' => SnakeView3(table, pulse, chip),
        'domino' => DominoView3(table, pulse, chip),
        'patti' => PattiView3(table, pulse, chip),
        'carrom' => CarromView3(table, pulse, chip),
        _ => PoolView3(table, pulse, chip),
      };
}

abstract class GView extends StatefulWidget {
  const GView(this.t, this.pulse, this.chip, {super.key});
  final LTable t;
  final Animation<double> pulse;
  final Chip3 chip;
}

abstract class GState<W extends GView> extends State<W> with TickerProviderStateMixin {
  LTable get t => widget.t;
  Map<String, dynamic> get s => t.s;
  int seq = -1;
  void onNew() {}

  @override
  void initState() {
    super.initState();
    seq = (s['seq'] as int?) ?? 0;
    t.addListener(_c);
  }

  void _c() {
    if (!mounted) return;
    final q = (s['seq'] as int?) ?? 0;
    if (q != seq) {
      seq = q;
      onNew();
    }
    setState(() {});
  }

  @override
  void dispose() {
    t.removeListener(_c);
    super.dispose();
  }

  int get meAt => max(0, t.mySeat);

  Widget turnRibbon() {
    if (t.st != 'play' || s['over'] == true) return const SizedBox(height: 34);
    final mine = t.myTurn;
    return SizedBox(
      height: 34,
      child: FittedBox(
        child: mine
            ? Ribbon(t.passPhone ? '${t.seats[t.turn]['name']}' : 'YOUR TURN')
            : Text('${t.seats[t.turn]['name']} is playing...', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, shadows: [Shadow(color: Colors.black, blurRadius: 5)])),
      ),
    );
  }
}

/// my big dice in the middle, with the ROLL button
class RollBar extends StatelessWidget {
  const RollBar({super.key, required this.value, required this.roll, required this.skin, required this.can, required this.onRoll, required this.pulse});
  final int value, roll;
  final Skin1 skin;
  final bool can;
  final VoidCallback onRoll;
  final Animation<double> pulse;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: can ? onRoll : null,
          child: AnimatedBuilder(
            animation: pulse,
            builder: (_, c) => Transform.scale(scale: can ? 1 + .07 * pulse.value : 1, child: c),
            child: Padding(padding: const EdgeInsets.all(6), child: Dice3(value: value, roll: roll, skin: skin, size: 72, glow: can)),
          ),
        ),
        const SizedBox(width: 18),
        Btn3(
          a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), edge: const Color(0xFFFFF0B0), r: 26, deep: 6, pad: const EdgeInsets.symmetric(horizontal: 30, vertical: 10),
          onTap: can ? onRoll : null,
          child: const GT.white('ROLL', size: 25, edge: Color(0xFF7A1E00)),
        ),
      ]);
}

// ================================================================== Ludo
class LudoView3 extends GView {
  const LudoView3(super.t, super.pulse, super.chip, {super.key});
  @override
  State<LudoView3> createState() => _LudoView3State();
}

class _LudoView3State extends GState<LudoView3> {
  final shown = <String, List<int>>{};
  final hop = <String, double>{};
  bool walking = false, _again = false;
  int rolls = 0;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    rolls = (s['rolls'] as int?) ?? 0;
    for (var i = 0; i < t.seats.length; i++) {
      shown['$i'] = LudoRules.pos(s, i);
    }
    _autoMove();
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  @override
  void onNew() {
    final r = (s['rolls'] as int?) ?? 0;
    if (r != rolls) {
      rolls = r;
      Sfx.play('roll');
    }
    if (walking) {
      _again = true;
    } else {
      _walk();
    }
    _autoMove();
  }

  Future<void> _walk() async {
    walking = true;
    do {
      _again = false;
      final l = s['last'];
      if (l is Map && l['seat'] is int) {
        final i = l['seat'] as int, k = l['k'] as int;
        final to = LudoRules.pos(s, i)[k], from = shown['$i']![k];
        if (to != from && to >= 0) {
          final id = '$i$k';
          final d = (l['d'] as num).toInt();
          final steps = <int>[];
          if (from < 0) {
            steps.add(0);
          } else {
            for (var q = from + 1; q <= min(to, from + d); q++) {
              steps.add(q);
            }
          }
          if (steps.isEmpty || steps.last != to) steps.add(to); // the arrow (or a lost message): slides there
          for (final q in steps) {
            if (!mounted) return;
            setState(() {
              shown['$i']![k] = q;
              hop[id] = .55;
            });
            Sfx.play('step');
            await Future.delayed(const Duration(milliseconds: 85));
            if (!mounted) return;
            setState(() => hop[id] = 0);
            await Future.delayed(const Duration(milliseconds: 75));
          }
          if (to == kHome) Sfx.play('up');
        }
      }
      if (!mounted) return;
      var hit = false;
      for (var i = 0; i < t.seats.length; i++) {
        final now = LudoRules.pos(s, i);
        for (var k = 0; k < 4; k++) {
          if (now[k] < 0 && shown['$i']![k] >= 0) hit = true;
        }
        shown['$i'] = now;
      }
      if (hit) Sfx.play('kill');
      setState(() {});
    } while (_again);
    walking = false;
    _autoMove();
  }

  /// only one way to go: the token goes by itself
  int get _used => (s['ag'] as int?) ?? 0;
  bool get _mayAgain => t.online && t.handSeat >= 0 && !walking && s['rolled'] == true && s['over'] != true && _used < kAgain.length;

  /// the number did not fit: once more for diamonds
  Future<void> _again5() async {
    final cost = kAgain[_used];
    if (!Me.isOwner && Me.gold < cost) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('You need $cost diamonds to roll again')));
      return;
    }
    _auto?.cancel();
    if (!await t.act({'t': 'again'}) || Me.isOwner) return;
    Me.gold -= cost;
    Me.save();
    Ledger.log('Ludo', 'Rolled again', coins: -cost);
  }

  void _autoMove() {
    _auto?.cancel();
    final h = t.handSeat;
    if (h < 0 || walking || s['rolled'] != true) return;
    if (s['stuck'] == true) {
      _auto = Timer(Duration(milliseconds: _used < kAgain.length ? 4200 : 1200), () => t.act({'t': 'pass'}));
      return;
    }
    final can = LudoRules.movable(s, h);
    if (can.isEmpty) return;
    final p = LudoRules.pos(s, h);
    if (can.map((k) => p[k]).toSet().length > 1) return;
    _auto = Timer(Duration(milliseconds: _mayAgain ? 3000 : 950), () => _move(can.first));
  }

  void _move(int k) {
    _auto?.cancel();
    if (walking) return;
    t.act({'t': 'move', 'k': k});
  }

  @override
  Widget build(BuildContext context) {
    final skin = t.skin('board'), n = t.seats.length, cols = ints(s['cols']);
    final turns = (3 - cols[meAt] + 4) % 4; // my colour in front, bottom left
    final h = t.handSeat;
    final can = h >= 0 && !walking ? LudoRules.movable(s, h) : const <int>[];
    final rollNow = h >= 0 && s['rolled'] != true && !walking && s['over'] != true;
    // seat -> corner: 0 bottom left, 1 top left, 2 top right, 3 bottom right
    final corner = {for (var i = 0; i < n; i++) (cols[i] - cols[meAt] + 4) % 4: i};
    final by = s['by'] as int?;
    Widget small(int i) => i == by || t.turn == i
        ? Dice3(value: i == by ? (s['dice'] as int) : 0, roll: i == by ? rolls : 0, skin: diceOf('${t.seats[i]['dice']}'), size: 46, glow: t.turn == i && s['rolled'] != true)
        : const SizedBox(width: 46);
    final mineDice = t.passPhone ? (h >= 0 ? h : meAt) : meAt;
    final myVal = by == mineDice && (t.turn == mineDice ? s['rolled'] == true : true) ? (s['dice'] as int) : 0;
    return LayoutBuilder(builder: (_, box) {
      const angle = 0.0; // straight in front of the player, like the dice (28 Dec)
      var side = min(box.maxWidth - 14, 520.0);
      while (side > 200 && Board3D.heightOf(side, angle: angle) > box.maxHeight - 346) {
        side -= 6;
      }
      final cellCount = <String, List<String>>{};
      for (var i = 0; i < n; i++) {
        if (!t.rules.inGame(s, i)) continue;
        for (var k = 0; k < 4; k++) {
          final p = shown['$i']![k];
          if (p >= 0) (cellCount['${ludoAt(cols[i], k, p)}'] ??= []).add('$i$k');
        }
      }
      final pieces = <Piece3>[];
      for (var i = 0; i < n; i++) {
        if (!t.rules.inGame(s, i)) continue;
        final tok = skinOf('token', '${t.seats[i]['tok'] ?? 't0'}');
        for (var k = 0; k < 4; k++) {
          final p = shown['$i']![k];
          var o = ludoAt(cols[i], k, p);
          final same = p >= 0 ? cellCount['$o']! : const <String>[];
          if (same.length > 1) {
            final q = same.indexOf('$i$k');
            o += Offset((q % 3 - (min(same.length, 3) - 1) / 2) * .34, (q ~/ 3) * .3);
          }
          final v = turnLudo(o, turns);
          final go = i == h && can.contains(k);
          pieces.add(Piece3(id: '$i$k', u: v.dx / 15, v: v.dy / 15, colour: kHouses[skin.look][cols[i]], skin: tok, glow: go, small: same.length > 1, onTap: go ? () => _move(k) : null));
        }
      }
      final bh = Board3D.heightOf(side, angle: angle);
      final cup = turnLudo(const Offset(7.5, 7.5), turns);
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(
          height: 134,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              if (corner[1] != null) widget.chip(corner[1]!, size: 58, extra: small(corner[1]!)),
              const Spacer(),
              if (corner[2] != null) widget.chip(corner[2]!, size: 58, right: true, extra: small(corner[2]!)),
            ]),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          width: side,
          height: bh,
          child: Stack(clipBehavior: Clip.none, children: [
            Board3D(side: side, angle: angle, frame: skin.a, board: TurnedP(LudoBoardP(skin, arrows: s['arrow'] == true), turns), pieces: pieces, pulse: widget.pulse, hop: hop),
            // the cup in the middle, while nobody stands there
            if (!shown.values.any((l) => l.any((p) => p >= kHome)))
              () {
                final m = tiltOf(side, angle);
                final e = side * .026, q = MatrixUtils.transformPoint(m, Offset(e + cup.dx / 15 * (side - 2 * e), e + cup.dy / 15 * (side - 2 * e)));
                return Positioned(left: q.dx - side * .06, top: q.dy - side * .07, child: IgnorePointer(child: pic3d('trophy', side * .12)));
              }(),
          ]),
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 134,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              widget.chip(meAt, size: 58),
              Expanded(
                child: Column(children: [
                  const SizedBox(height: 4),
                  turnRibbon(),
                  const SizedBox(height: 2),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: rollNow ? () => t.act({'t': 'roll', if (t.online) 'wait': true}) : null,
                    child: CustomPaint(
                      painter: _PadP(rollNow),
                      child: AnimatedBuilder(
                        animation: widget.pulse,
                        builder: (_, c) => Transform.scale(scale: rollNow ? 1 + .08 * widget.pulse.value : 1, child: c),
                        child: Padding(padding: const EdgeInsets.all(12), child: Dice3(value: myVal, roll: by == mineDice ? rolls : 0, skin: diceOf('${t.seats[mineDice]['dice']}'), size: 62, glow: rollNow)),
                      ),
                    ),
                  ),
                ]),
              ),
              if (corner[3] != null) widget.chip(corner[3]!, size: 58, right: true, extra: small(corner[3]!)) else const SizedBox(width: 104),
            ]),
          ),
        ),
        SizedBox(
          height: 62,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2F8BF5), Color(0xFF1A46C8)]), border: Border.all(color: const Color(0xFF8CCBFF), width: 2)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final e in const ['face_with_tears_of_joy', 'thumbs_up', 'clapping_hands', 'pouting_face', 'loudly_crying_face'])
                  GestureDetector(onTap: () => t.say('f:$e'), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: pic3d(e, 31))),
              ]),
            ),
            const SizedBox(width: 12),
            if (_mayAgain)
              Btn3(
                a: const Color(0xFFC77BFF), b: const Color(0xFF6A1FD0), edge: const Color(0xFFF0D8FF), r: 26, deep: 6, pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                onTap: _again5,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  GT.white('Roll again ${_used + 1}/5', size: 14, edge: const Color(0xFF34086B)),
                  Row(mainAxisSize: MainAxisSize.min, children: [gemIcon(22), const SizedBox(width: 4), GT(Me.isOwner ? 'Free' : '${kAgain[_used]}', size: 18)]),
                ]),
              )
            else
            Btn3(
              a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), edge: const Color(0xFFFFF0B0), r: 26, deep: 6, pad: const EdgeInsets.symmetric(horizontal: 26, vertical: 9),
              onTap: rollNow ? () => t.act({'t': 'roll', if (t.online) 'wait': true}) : null,
              child: const GT.white('ROLL', size: 24, edge: Color(0xFF7A1E00)),
            ),
          ]),
        ),
      ]);
    });
  }
}

/// the lit stand under my dice
class _PadP extends CustomPainter {
  _PadP(this.on);
  final bool on;
  @override
  void paint(Canvas c, Size z) {
    // a full round stand that faces the player, like the pictures and names (27 Dec)
    final o = Offset(z.width / 2, z.height / 2), d = z.shortestSide * 1.12;
    for (var i = 0; i < 3; i++) {
      final r = Rect.fromCenter(center: o, width: d * (1 - i * .1), height: d * (1 - i * .1));
      c.drawOval(r, Paint()..color = (on ? const Color(0xFF6FE8FF) : const Color(0xFF8C9BFF)).withValues(alpha: .16 + i * .1));
      c.drawOval(r, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = on ? const Color(0xFFB8F6FF) : const Color(0x88B9C4FF));
    }
  }

  @override
  bool shouldRepaint(_PadP o) => o.on != on;
}

// ================================================================== Snakes & Ladders
class SnakeView3 extends GView {
  const SnakeView3(super.t, super.pulse, super.chip, {super.key});
  @override
  State<SnakeView3> createState() => _SnakeView3State();
}

class _SnakeView3State extends GState<SnakeView3> {
  late List<double> shown = [for (final x in ints(s['at'])) x.toDouble()];
  final hop = <String, double>{};
  bool walking = false, _again = false;
  int rolls = 0;

  @override
  void initState() {
    super.initState();
    rolls = (s['rolls'] as int?) ?? 0;
  }

  @override
  void onNew() {
    final r = (s['rolls'] as int?) ?? 0;
    if (r != rolls) {
      rolls = r;
      Sfx.play('roll');
    }
    if (walking) {
      _again = true;
    } else {
      _walk();
    }
  }

  Future<void> _walk() async {
    walking = true;
    do {
      _again = false;
      final l = s['last'];
      if (l is Map) {
        final i = l['seat'] as int, step = l['step'] as int, to = l['to'] as int;
        await Future.delayed(const Duration(milliseconds: 750));
        for (var q = shown[i].round() + 1; q <= step; q++) {
          if (!mounted) return;
          setState(() {
            shown[i] = q.toDouble();
            hop['$i'] = .4;
          });
          Sfx.play('step');
          await Future.delayed(const Duration(milliseconds: 90));
          if (!mounted) return;
          setState(() => hop['$i'] = 0);
          await Future.delayed(const Duration(milliseconds: 80));
        }
        if (to != step) {
          Sfx.play(to > step ? 'up' : 'kill');
          await Future.delayed(const Duration(milliseconds: 160));
        }
      }
      if (!mounted) return;
      setState(() => shown = [for (final x in ints(s['at'])) x.toDouble()]);
    } while (_again);
    walking = false;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final skin = t.skin('snake'), n = t.seats.length, h = t.handSeat, by = s['by'] as int?;
    final other = [for (var i = 0; i < n; i++) if (i != meAt) i];
    final mine = t.passPhone && h >= 0 ? h : meAt;
    Widget small(int i) => i == by || t.turn == i
        ? Dice3(value: i == by ? (s['dice'] as int) : 0, roll: i == by ? rolls : 0, skin: diceOf('${t.seats[i]['dice']}'), size: 34, glow: t.turn == i)
        : const SizedBox(width: 34);
    return LayoutBuilder(builder: (_, box) {
      var side = min(box.maxWidth - 4, 520.0);
      final ratio = tableQuad('snakes', skin.look).ratio;
      while (side > 200 && side * ratio > box.maxHeight - 290) {
        side -= 6;
      }
      final pieces = [
        for (var i = 0; i < n; i++)
          if (t.rules.inGame(s, i))
            () {
              final o = snakeCell(shown[i].round());
              final same = [for (var j = 0; j < n; j++) if (shown[j] == shown[i]) j];
              final dx = same.length > 1 ? (same.indexOf(i) - (same.length - 1) / 2) * .3 : 0.0;
              return Piece3(id: '$i', u: ((shown[i] <= 0 ? .1 + i * .45 : o.x + dx) / 10), v: (shown[i] <= 0 ? 10.35 : o.y + .25) / 10, colour: kGameSeatColour(t, i), skin: skinOf('token', '${t.seats[i]['tok'] ?? 't0'}'), small: true);
            }(),
      ];
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final i in other) Flexible(child: FittedBox(child: widget.chip(i, extra: small(i), size: 46)))]),
        ),
        Board3D(side: side, game: 'snakes', step: skin.look, frame: frameMetal(skin.look), board: SnakeBoardP(skin), pieces: pieces, hop: hop, cells: 10),
        const SizedBox(height: 10),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [widget.chip(meAt), Expanded(child: Center(child: turnRibbon())), const SizedBox(width: 62)])),
        RollBar(value: by == mine ? (s['dice'] as int) : 0, roll: by == mine ? rolls : 0, skin: diceOf('${t.seats[mine]['dice']}'), can: h >= 0 && !walking, onRoll: () => t.act({'t': 'roll'}), pulse: widget.pulse),
      ]);
    });
  }
}

// ================================================================== Domino
class DominoView3 extends GView {
  const DominoView3(super.t, super.pulse, super.chip, {super.key});
  @override
  State<DominoView3> createState() => _DominoView3State();
}

class _DominoView3State extends GState<DominoView3> {
  String? pick;
  @override
  void onNew() => Sfx.play((s['last'] as Map?)?['draw'] == true ? 'card' : 'hit');

  void _tap(String x) {
    final h = t.handSeat, ch = DominoRules.chain(s);
    if (h < 0 || !DominoRules.fits(x, ch)) return;
    final both = ch.isNotEmpty && DominoRules.fits(x, ch, 'l') && DominoRules.fits(x, ch, 'r') && DominoRules.two(ch.first)[0] != DominoRules.two(ch.last)[1];
    if (both) {
      setState(() => pick = pick == x ? null : x);
      return;
    }
    _play(x, '');
  }

  void _play(String x, String side) {
    setState(() => pick = null);
    t.act({'t': 'play', 'x': x, 'side': side});
  }

  @override
  Widget build(BuildContext context) {
    final n = t.seats.length, h = t.handSeat, ch = DominoRules.chain(s);
    final view = t.passPhone && h >= 0 ? h : meAt;
    final hand = DominoRules.hand(s, view), other = [for (var i = 0; i < n; i++) if (i != view) i];
    final stuck = h >= 0 && !hand.any((x) => DominoRules.fits(x, ch));
    final yard = strs(s['yard']).length;
    final skin = skinOf('tile', '${t.seats[view]['til'] ?? 'o0'}');
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          for (final i in other)
            widget.chip(i, size: 46, extra: Column(mainAxisSize: MainAxisSize.min, children: [Transform.rotate(angle: .2, child: DominoTile(-1, -1, skinOf('tile', '${t.seats[i]['til'] ?? 'o0'}'), 15)), Text('${DominoRules.hand(s, i).length}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 16))])),
        ]),
      ),
      Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10),
          child: CustomPaint(
            painter: ClothP(t.skin('domino'), 13, 30),
            child: Stack(children: [
            Positioned.fill(child: LayoutBuilder(builder: (_, b) => _chain(ch, b.biggest, skin))),
            Positioned(right: 10, bottom: 8, child: Row(children: [DominoTile(-1, -1, skin, 14), const SizedBox(width: 5), Text('x $yard', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 15))])),
            if (pick != null)
              Positioned.fill(
                child: Row(children: [
                  for (final d in const ['l', 'r'])
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _play(pick!, d),
                        child: Container(margin: const EdgeInsets.all(8), decoration: BoxDecoration(color: const Color(0x55FFE082), borderRadius: BorderRadius.circular(18), border: Border.all(color: lGold, width: 2)), child: Center(child: GT(d == 'l' ? 'Left end  ${DominoRules.two(ch.first)[0]}' : 'Right end  ${DominoRules.two(ch.last)[1]}', size: 18, lines: 2))),
                      ),
                    ),
                ]),
              ),
          ])),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: Row(children: [
          widget.chip(view),
          Expanded(child: Center(child: turnRibbon())),
          if (stuck) Btn3(a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), onTap: () => t.act({'t': 'draw'}), child: GT.white(yard > 0 ? 'Take' : 'Pass', size: 18, edge: const Color(0xFF7A1E00))) else const SizedBox(width: 60),
        ]),
      ),
      SizedBox(
        height: 104,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          children: [
            for (final x in hand)
              () {
                final go = h >= 0 && DominoRules.fits(x, ch), v = DominoRules.two(x);
                return GestureDetector(
                  onTap: () => _tap(x),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    transform: Matrix4.translationValues(0, pick == x ? -8 : (go ? 0 : 8), 0),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Opacity(opacity: h < 0 || go ? 1 : .5, child: DominoTile(v[0], v[1], skin, 42, tall: true)),
                  ),
                );
              }(),
          ],
        ),
      ),
    ]);
  }

  /// the chain runs over the table like a snake, always complete and as big as it fits
  Widget _chain(List<String> ch, Size z, Skin1 skin) {
    if (ch.isEmpty) return Center(child: Opacity(opacity: .5, child: GT.white(t.myTurn ? 'Lay the first tile' : 'Domino', size: 22)));
    var u = 26.0; // short side
    List<(Rect, int, int, bool)>? out;
    while (out == null && u > 7) {
      out = _lay(ch, z.width - 24, z.height - 40, u);
      if (out == null) u -= 1.5;
    }
    if (out == null) return const SizedBox();
    final all = out.map((e) => e.$1).reduce((a, b) => a.expandToInclude(b));
    final off = Offset((z.width - all.width) / 2 - all.left, (z.height - 24 - all.height) / 2 - all.top);
    return Stack(children: [
      for (final e in out)
        Positioned.fromRect(rect: e.$1.shift(off), child: FittedBox(child: DominoTile(e.$2, e.$3, skin, 30, tall: e.$4))),
    ]);
  }

  static List<(Rect, int, int, bool)>? _lay(List<String> ch, double w, double h, double u) {
    final out = <(Rect, int, int, bool)>[];
    var x = 0.0, y = 0.0, dir = 1;
    final row = u * 2.5;
    for (final c in ch) {
      final v = DominoRules.two(c), dbl = v[0] == v[1];
      final len = dbl ? u : u * 2;
      if ((dir > 0 && x + len > w) || (dir < 0 && x - len < 0)) {
        y += row;
        x = dir > 0 ? w : 0;
        dir = -dir;
      }
      if (y + u * 2 > h) return null;
      final r = Rect.fromLTWH(dir > 0 ? x : x - len, y + (dbl ? 0 : u / 2), len, dbl ? u * 2 : u);
      out.add((r.deflate(.8), dir > 0 ? v[0] : v[1], dir > 0 ? v[1] : v[0], dbl));
      x += dir * len;
    }
    return out;
  }
}

class DominoTile extends StatelessWidget {
  const DominoTile(this.a, this.b, this.skin, this.u, {super.key, this.tall = true});
  final int a, b; // -1 = its back
  final Skin1 skin;
  final double u;
  final bool tall;
  @override
  Widget build(BuildContext context) => CustomPaint(size: tall ? Size(u, u * 2) : Size(u * 2, u), painter: _DomP(a, b, skin, tall));
}

class _DomP extends CustomPainter {
  _DomP(this.a, this.b, this.k, this.tall);
  final int a, b;
  final Skin1 k;
  final bool tall;
  @override
  void paint(Canvas c, Size z) {
    final u = min(z.width, z.height), r = RRect.fromRectAndRadius(Offset.zero & z, Radius.circular(u * .18));
    c.drawRRect(r.shift(Offset(u * .03, u * .09)), Paint()..color = const Color(0x77000000));
    c.drawRRect(r, Paint()..color = Color.lerp(k.b, Colors.black, .25)!);
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, z.width, z.height - u * .08), Radius.circular(u * .18)), Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [k.a, k.b]).createShader(Offset.zero & z));
    if (a < 0) {
      c.drawPath(starPath(z.center(Offset.zero), u * .3), Paint()..color = k.ink.withValues(alpha: .5));
      return;
    }
    final ln = Paint()..strokeWidth = u * .05..color = k.ink.withValues(alpha: .45);
    tall ? c.drawLine(Offset(u * .14, z.height / 2), Offset(u * .86, z.height / 2), ln) : c.drawLine(Offset(z.width / 2, u * .14), Offset(z.width / 2, u * .86), ln);
    const d = {
      0: <List<int>>[], 1: [[1, 1]], 2: [[0, 0], [2, 2]], 3: [[0, 0], [1, 1], [2, 2]], 4: [[0, 0], [2, 0], [0, 2], [2, 2]], //
      5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]], 6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
    };
    void half(int v, Offset o) {
      for (final q in d[v]!) {
        final x = tall ? q[0] : q[1], y = tall ? q[1] : q[0];
        c.drawCircle(o + Offset(u * (.26 + x * .24), u * (.25 + y * .24)), u * .085, Paint()..color = k.ink);
      }
    }

    half(a, Offset.zero);
    half(b, tall ? Offset(0, u * .96) : Offset(u, 0));
  }

  @override
  bool shouldRepaint(_DomP o) => o.a != a || o.b != b || o.k.id != k.id || o.tall != tall;
}

// ================================================================== Teen Patti
class PattiView3 extends GView {
  const PattiView3(super.t, super.pulse, super.chip, {super.key});
  @override
  State<PattiView3> createState() => _PattiView3State();
}

class _PattiView3State extends GState<PattiView3> {
  @override
  void onNew() => Sfx.play((s['last'] as Map?)?['t'] == 'pack' ? 'card' : 'coin');

  @override
  Widget build(BuildContext context) {
    const r = PattiRules();
    final n = t.seats.length, h = t.handSeat, me = t.passPhone && h >= 0 ? h : meAt;
    final other = [for (var i = 1; i < n; i++) (me + i) % n];
    final over = s['over'] == true, chips = ints(s['chips']), seen = PattiRules.seen(s, me), live = r.live(s, me);
    Widget cardsOf(int i, double w) {
      final open = (over && s['shown'] == true && r.live(s, i)) || (i == me && seen);
      final l = PattiRules.cards(s, i);
      return Opacity(
        opacity: r.live(s, i) ? 1 : .35,
        child: SizedBox(
          width: w * 2.1,
          height: w * 1.65,
          child: Stack(alignment: Alignment.center, children: [
            for (var k = 0; k < 3; k++)
              Transform.translate(offset: Offset((k - 1) * w * .5, (k - 1).abs() * w * .06), child: Transform.rotate(angle: (k - 1) * .13, child: PlayCard(open ? l[k] : null, w: w, back: skinOf('back', '${t.seats[i]['bck'] ?? 'r0'}')))),
          ]),
        ),
      );
    }

    Widget seat(int i, bool right) => Column(mainAxisSize: MainAxisSize.min, children: [
          widget.chip(i, right: right, size: 46),
          cardsOf(i, 30),
          Row(mainAxisSize: MainAxisSize.min, children: [coinIcon(14), Text(' ${short(chips[i])}', style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 14))]),
          Text(!r.live(s, i) ? 'Pack' : over && s['shown'] == true ? pattiName(PattiRules.cards(s, i)) : PattiRules.seen(s, i) ? 'Seen' : 'Blind', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
        ]);
    final need = PattiRules.need(s, me);
    return Column(children: [
      Expanded(
        child: Container(
          margin: const EdgeInsets.fromLTRB(2, 10, 2, 4),
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: tableImage('patti', t.skin('patti').look)),
            Positioned.fill(child: Padding(padding: const EdgeInsets.all(12), child: Stack(alignment: Alignment.center, children: [
            Column(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/ludo/chips.webp', width: 104, height: 76, fit: BoxFit.cover),
              Plate3(child: Row(mainAxisSize: MainAxisSize.min, children: [coinIcon(22), const SizedBox(width: 6), GT(short((s['pot'] as int?) ?? 0), size: 23)])),
              const SizedBox(height: 4),
              Plate3(a: const Color(0xFFA3142E), b: const Color(0xFF5E0618), child: Text('Chaal ${short(s['stake'] as int)}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14))),
            ]),
            for (var k = 0; k < other.length; k++)
              Align(
                alignment: switch (other.length) { 1 => const Alignment(0, -.92), 2 => Alignment(k == 0 ? -.86 : .86, -.7), 3 => [const Alignment(-.95, 0), const Alignment(0, -.95), const Alignment(.95, 0)][k], _ => [const Alignment(-.95, .5), const Alignment(-.72, -.85), const Alignment(.72, -.85), const Alignment(.95, .5)][k] },
                child: FittedBox(child: seat(other[k], other.length > 1 && k >= other.length / 2)),
              ),
            ]))),
          ]),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          widget.chip(me),
          Expanded(child: Center(child: Column(children: [turnRibbon(), const SizedBox(height: 4), cardsOf(me, 46)]))),
          SizedBox(
            width: 74,
            child: Column(children: [
              coinIcon(20),
              Text(short(chips[me]), style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 16)),
              if (seen) Text(pattiName(PattiRules.cards(s, me)), textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
        child: Row(children: [
          if (live && !seen && !over) _b('See', const Color(0xFF9C6BFF), const Color(0xFF4A1BB0), () => t.act({'t': 'see'}, seat: me)),
          _b('Pack', const Color(0xFFFF6B6B), const Color(0xFFB71C1C), h >= 0 ? () => t.act({'t': 'pack'}) : null),
          _b('${seen ? 'Chaal' : 'Blind'} ${short(need)}', const Color(0xFF6BE04B), const Color(0xFF2E9E1E), h >= 0 ? () => t.act({'t': 'call'}) : null),
          _b('Raise', const Color(0xFFFFC53D), const Color(0xFFF0591E), h >= 0 && PattiRules.canRaise(s, me) ? () => t.act({'t': 'raise'}) : null),
          if (r.alive(s).length == 2) _b('Show', const Color(0xFF4FC3F7), const Color(0xFF0D5FB5), h >= 0 ? () => t.act({'t': 'show'}) : null),
        ]),
      ),
    ]);
  }

  Widget _b(String l, Color a, Color b, VoidCallback? f) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Btn3(a: a, b: b, r: 14, deep: 5, pad: const EdgeInsets.symmetric(vertical: 11, horizontal: 2), onTap: f, child: Center(child: FittedBox(child: GT.white(l, size: 16, edge: Color.lerp(b, Colors.black, .5)!))))));
}

// ================================================================== Carrom
class CarromView3 extends GView {
  const CarromView3(super.t, super.pulse, super.chip, {super.key});
  @override
  State<CarromView3> createState() => _CarromView3State();
}

class _CarromView3State extends GState<CarromView3> {
  double sx = .5;
  Offset? aim;
  List<List<Offset?>>? film;
  List<int> cols = [];
  int frame = 0, shots = 0;
  late final Ticker tick = createTicker(_go);
  Duration? _t0;

  @override
  void initState() {
    super.initState();
    shots = (s['shots'] as int?) ?? 0;
  }

  @override
  void dispose() {
    tick.dispose();
    super.dispose();
  }

  @override
  void onNew() {
    final n = (s['shots'] as int?) ?? 0;
    if (n == shots || s['shot'] is! Map) return;
    shots = n;
    final b = CarromRules.coins(s['before']), q = s['shot'] as Map;
    double g(String k) => (q[k] as num).toDouble();
    film = simulate(b, g('sx'), g('sy'), g('vx'), g('vy')).frames;
    cols = [for (final c in b) c.c, 3];
    frame = 0;
    _t0 = null;
    Sfx.play('hit');
    if (tick.isActive) tick.stop();
    tick.start();
  }

  void _go(Duration e) {
    _t0 ??= e;
    final f = ((e - _t0!).inMicroseconds * 60 / 1e6).floor();
    if (film == null || f >= film!.length) {
      tick.stop();
      setState(() => film = null);
      return;
    }
    if (f == frame) return;
    // a coin falls
    final a = film![frame], b = film![f];
    for (var i = 0; i < a.length; i++) {
      if (a[i] != null && b[i] == null) Sfx.play('pot');
    }
    setState(() => frame = f);
  }

  @override
  Widget build(BuildContext context) {
    final h = t.handSeat, me = t.passPhone && h >= 0 ? h : meAt, other = 1 - me;
    final can = h >= 0 && film == null, score = ints(s['score']), skin = t.skin('carrom');
    final cs = CarromRules.coins(s['coins']);
    // my line is always in front of me: seat 1 sees the board turned round
    Offset turn(Offset p) => me == 0 ? p : Offset(1 - p.dx, 1 - p.dy);
    final st = Offset(sx, kCarBase[me]);
    Widget info(int i) => Plate3(
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? const Color(0xFFFFF3DC) : const Color(0xFF2A2320), border: Border.all(color: Colors.white70, width: 2))),
          const SizedBox(width: 6),
          Text('${score[i]}/9${s['queen'] == i ? '  Q' : ''}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 18)),
        ]));
    return LayoutBuilder(builder: (_, box) {
      final quad = tableQuad('carrom', skin.look);
      final w = max(220.0, min(box.maxWidth, (box.maxHeight - 312) / quad.ratio));
      Offset toB(Offset l) => turn(quad.back(l / w));
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 16, 12, 8), child: Row(children: [widget.chip(other), const Spacer(), info(other)])),
        GestureDetector(
          onPanStart: can ? (d) => setState(() => aim = toB(d.localPosition)) : null,
          onPanUpdate: can ? (d) => setState(() => aim = toB(d.localPosition)) : null,
          onPanEnd: can
              ? (_) {
                  final a = aim;
                  setState(() => aim = null);
                  if (a == null) return;
                  final p = st - a, l = p.distance;
                  if (l < .04) return;
                  if (!CarromRules.free(cs, sx, st.dy)) return;
                  final v = p / l * ((l / .4).clamp(.1, 1.0) * kCarSpeed);
                  t.act({'t': 'shot', 'sx': sx, 'vx': v.dx, 'vy': v.dy});
                  sx = .5;
                }
              : null,
          child: Stack(children: [
            tableImage('carrom', skin.look, w: w, h: w * quad.ratio),
            CustomPaint(size: Size(w, w * quad.ratio), painter: _CarP(quad: quad, turned: me == 1, coins: film == null ? cs : null, film: film?[min(frame, film!.length - 1)], cols: cols, striker: can ? st : null, aim: aim, sk: skinOf('striker', '${t.seats[film == null ? me : ((s['last'] as Map?)?['seat'] as int? ?? me)]['str'] ?? 'k0'}'), ok: CarromRules.free(cs, sx, st.dy))),
          ]),
        ),
        SizedBox(
          height: 44,
          child: can
              ? SliderTheme(
                  data: SliderThemeData(trackHeight: 12, activeTrackColor: lGold, inactiveTrackColor: const Color(0x66FFFFFF), thumbColor: Colors.white, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 15)),
                  child: Slider(value: me == 0 ? sx : 1 - sx, min: kCarMin, max: kCarMax, onChanged: (v) => setState(() => sx = me == 0 ? v : 1 - v)),
                )
              : null,
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [widget.chip(me), Expanded(child: Center(child: turnRibbon())), info(me)])),
        if (can)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Btn3(
              a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), edge: const Color(0xFFFFF0B0), r: 24, deep: 5, pad: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
              onTap: CarromRules.free(cs, sx, st.dy)
                  ? () {
                      t.act({'t': 'shot', 'sx': sx, 'vx': 0.0, 'vy': (me == 0 ? -1 : 1) * kCarSpeed * .8});
                      sx = .5;
                    }
                  : null,
              child: const GT.white('Strike', size: 22, edge: Color(0xFF7A1E00)),
            ),
          ),
        SizedBox(height: 18, child: can ? const Text('Pull back on the board to aim, or press Strike', style: TextStyle(color: Colors.white70, fontSize: 12.5)) : null),
      ]);
    });
  }
}

class _CarP extends CustomPainter {
  _CarP({required this.quad, required this.turned, this.coins, this.film, required this.cols, this.striker, this.aim, required this.sk, required this.ok});
  final Quad quad;
  final Skin1 sk;
  final bool turned, ok;
  final List<Piece>? coins;
  final List<Offset?>? film;
  final List<int> cols;
  final Offset? striker, aim;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, q = w * .8;
    Offset p(Offset o) {
      final x = turned ? Offset(1 - o.dx, 1 - o.dy) : o;
      return quad.at(x.dx, x.dy) * w;
    }

    // a coin lies on the board: seen from the front, thick at the lower edge
    void piece(Offset at, int k) {
      final x = turned ? Offset(1 - at.dx, 1 - at.dy) : at, o = p(at), sz = quad.size(x.dx, x.dy) * (w * (k == 3 ? kCarStriker : kCarCoin));
      final rx = sz.dx, ry = sz.dy * 1.04, th = rx * .2;
      Rect el(Offset c0, double f) => Rect.fromCenter(center: c0, width: rx * 2 * f, height: ry * 2 * f);
      final a = switch (k) { 0 => const Color(0xFFFFFBF0), 1 => const Color(0xFF4A464E), 2 => const Color(0xFFFF4B5C), _ => sk.a };
      final b = switch (k) { 0 => const Color(0xFFD6C8AE), 1 => const Color(0xFF131216), 2 => const Color(0xFFA30A1E), _ => sk.b };
      final top = o.translate(0, -th * .55), dark = Color.lerp(b, Colors.black, .35)!;
      c.drawOval(el(o.translate(rx * .12, th * .6), 1.06), Paint()..color = const Color(0x77000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, rx * .12));
      if (k == 3) c.drawOval(el(o, 1.35), Paint()..style = PaintingStyle.stroke..strokeWidth = rx * .14..color = const Color(0x99FFE57F)..maskFilter = MaskFilter.blur(BlurStyle.normal, rx * .12));
      final side = Path()
        ..addOval(el(top.translate(0, th), 1))
        ..addRect(Rect.fromLTRB(top.dx - rx, top.dy, top.dx + rx, top.dy + th));
      c.drawPath(side, Paint()..shader = LinearGradient(colors: [dark, b, Color.lerp(a, b, .45)!, b, dark]).createShader(el(top, 1)));
      c.drawOval(el(top, 1), Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(a, Colors.white, .5)!, a, Color.lerp(a, b, .6)!]).createShader(el(top, 1)));
      final l = Paint()..style = PaintingStyle.stroke..strokeWidth = rx * .075..color = b.withValues(alpha: .85);
      c.drawOval(el(top, .72), l);
      c.drawOval(el(top, .44), l);
      if (k == 3) {
        c.save();
        c.translate(top.dx, top.dy);
        c.scale(1, ry / rx);
        c.drawPath(starPath(Offset.zero, rx * .42, 8, .45), Paint()..color = sk.ink);
        c.restore();
      }
    }

    if (striker != null && aim != null) {
      final d = striker! - aim!, l = d.distance;
      if (l > .03) {
        final f = (l / .4).clamp(0.0, 1.0), u = d / l;
        final col = Color.lerp(const Color(0xFF69F0AE), const Color(0xFFFF1744), f)!;
        final a = p(striker!), b = p(striker! + u * (.12 + .5 * f));
        c.drawLine(a, b, Paint()..strokeWidth = w * .012..strokeCap = StrokeCap.round..color = col);
        c.drawCircle(b, w * .016, Paint()..color = col);
        c.drawCircle(p(aim!), w * .03, Paint()..color = const Color(0x55FFFFFF));
      }
    }
    if (film != null) {
      // the far ones first
      final l = [for (var i = 0; i < film!.length; i++) if (film![i] != null) (film![i]!, i < cols.length ? cols[i] : 3)]..sort((a, b) => p(a.$1).dy.compareTo(p(b.$1).dy));
      for (final x in l) {
        piece(x.$1, x.$2);
      }
    } else {
      final l = [...?coins]..sort((a, b) => p(Offset(a.x, a.y)).dy.compareTo(p(Offset(b.x, b.y)).dy));
      for (final x in l) {
        piece(Offset(x.x, x.y), x.c);
      }
      if (striker != null) {
        piece(striker!, 3);
        if (!ok) c.drawCircle(p(striker!), q * .055, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = const Color(0xFFFF1744));
      }
    }
  }

  @override
  bool shouldRepaint(_CarP o) => true;
}

// ================================================================== 8 Ball Pool
const kBallCol = [Color(0xFFFFFFFF), Color(0xFFFFC400), Color(0xFF1565FF), Color(0xFFE53935), Color(0xFF7B1FA2), Color(0xFFFF7A00), Color(0xFF1B9E3E), Color(0xFF8E1B1B), Color(0xFF111111)];
Color ballCol(int i) => kBallCol[i > 8 ? i - 8 : i];

class PoolView3 extends GView {
  const PoolView3(super.t, super.pulse, super.chip, {super.key});
  @override
  State<PoolView3> createState() => _PoolView3State();
}

class _PoolView3State extends GState<PoolView3> {
  Offset dir = const Offset(1, 0);
  Offset? white; // where I put the white ball
  bool dragBall = false;
  double power = 0, near = 0; // how far the stick is pulled back; the nearest the finger was to the ball
  final tableKey = GlobalKey();
  PoolShot? film;
  List<int> ids = [];
  int frame = 0, shots = 0;
  late final Ticker tick = createTicker(_go);
  Duration? _t0;

  @override
  void initState() {
    super.initState();
    shots = (s['shots'] as int?) ?? 0;
  }

  @override
  void dispose() {
    tick.dispose();
    super.dispose();
  }

  @override
  void onNew() {
    white = null;
    final n = (s['shots'] as int?) ?? 0;
    if (n == shots || s['shot'] is! Map) return;
    shots = n;
    final b = PoolRules.balls(s['before']), q = s['shot'] as Map;
    film = poolRun(b, (q['vx'] as num).toDouble(), (q['vy'] as num).toDouble());
    ids = [for (final x in b) x.i];
    frame = 0;
    _t0 = null;
    Sfx.play('hit');
    if (tick.isActive) tick.stop();
    tick.start();
  }

  void _go(Duration e) {
    _t0 ??= e;
    final f = ((e - _t0!).inMicroseconds * 60 / 1e6).floor(), l = film?.frames;
    if (l == null || f >= l.length) {
      tick.stop();
      setState(() => film = null);
      return;
    }
    if (f == frame) return;
    for (var i = 0; i < ids.length; i++) {
      if (l[frame][i] != null && l[f][i] == null) Sfx.play('pot');
    }
    setState(() => frame = f);
  }

  void _shoot() {
    final p = power;
    setState(() => power = 0);
    if (p < .05) return;
    final w = white;
    t.act({'t': 'shot', if (w != null && s['hand'] == true) 'x': w.dx, if (w != null && s['hand'] == true) 'y': w.dy, 'vx': dir.dx * p * kPoolSpeed, 'vy': dir.dy * p * kPoolSpeed});
  }

  @override
  Widget build(BuildContext context) {
    final h = t.handSeat, me = t.passPhone && h >= 0 ? h : meAt, other = 1 - me;
    final can = h >= 0 && film == null && s['over'] != true;
    final bs = PoolRules.balls(s['balls']);
    final w0 = bs.where((b) => b.i == 0).map((b) => Offset(b.x, b.y)).firstOrNull ?? const Offset(.5, .5);
    final w = can && s['hand'] == true && white != null ? white! : w0;
    Widget info(int i) {
      final g = PoolRules.groupOf(s, i), left = PoolRules.left(s, i);
      if (g == 0) return const Plate3(child: Text('Open table', style: TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 13)));
      return Plate3(pad: const EdgeInsets.all(6), child: Wrap(alignment: WrapAlignment.center, runSpacing: 3, children: [
        for (final b in left.isEmpty ? const [8] : left) Padding(padding: const EdgeInsets.only(right: 2), child: CustomPaint(size: const Size(17, 17), painter: _OneBall(b))),
      ]));
    }

    return LayoutBuilder(builder: (_, box) {
      final look = t.skin('cloth').look, quad = tableQuad('pool', look);
      final tw = min(box.maxWidth - 108, (box.maxHeight - 84) / quad.ratio), th = tw * quad.ratio; // the table stands upright: x runs up
      Offset scr(Offset p) => quad.at(p.dy, 1 - p.dx / 2) * tw;
      Offset tab(Offset l) {
        final q = quad.back(l / tw);
        return Offset((1 - q.dy) * 2, q.dx);
      }

      // the finger holds the stick: it lies behind the ball, the line runs the other way.
      // Pull back = power, let go = shot.
      Offset local(Offset g) => (tableKey.currentContext!.findRenderObject()! as RenderBox).globalToLocal(g);
      void hold(Offset g, bool first) {
        final l = local(g);
        if (first) dragBall = s['hand'] == true && (scr(w) - l).distance < 32;
        if (dragBall) {
          final p = tab(l);
          if (PoolRules.freeAt(bs, p.dx, p.dy)) white = p;
        } else {
          final far = (scr(w) - l).distance, d = w - tab(l);
          near = first ? far : min(near, far);
          if (far > 14 && d.distance > .01) dir = d / d.distance;
          power = ((far - near - 10) / (tw * .5)).clamp(0, 1).toDouble();
        }
        setState(() {});
      }

      // a tap shows the stick where to aim
      void point(Offset g) {
        final l = local(g);
        if (l.dx < 0 || l.dy < 0 || l.dx > tw || l.dy > th) return;
        final d = tab(l) - w;
        if (d.distance > .05) setState(() => dir = d / d.distance);
      }

      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onPanStart: can ? (d) => hold(d.globalPosition, true) : null,
        onPanUpdate: can ? (d) => hold(d.globalPosition, false) : null,
        onPanEnd: can ? (_) => dragBall ? null : _shoot() : null,
        onPanCancel: () => power = 0,
        onTapUp: can ? (d) => point(d.globalPosition) : null,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          // the players beside the table, so the table can be big
          SizedBox(
            width: 98,
            height: th,
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Column(mainAxisSize: MainAxisSize.min, children: [widget.chip(other), const SizedBox(height: 6), info(other)]),
              Column(mainAxisSize: MainAxisSize.min, children: [info(me), const SizedBox(height: 8), widget.chip(me)]),
            ]),
          ),
          const SizedBox(width: 4),
          SizedBox(
            key: tableKey,
            width: tw,
            height: th,
            child: Stack(children: [tableImage('pool', look, w: tw, h: th), CustomPaint(size: Size(tw, th), painter: _PoolP(quad: quad, cue: skinOf('cue', '${t.seats[me]['cue'] ?? 'q0'}'), balls: film == null ? bs : null, white: w, film: film?.frames[min(frame, film!.frames.length - 1)], ids: ids, aim: can ? dir : null, power: power, hand: can && s['hand'] == true))]),
        ),
        ]),
        SizedBox(height: 52, child: Center(child: turnRibbon())),
        SizedBox(height: 18, child: can ? Text(power > 0 ? 'Power ${(power * 100).round()}%' : s['hand'] == true ? 'Move the white ball, then pull back and let go' : 'Pull the stick back, aim, and let go', style: const TextStyle(color: Colors.white70, fontSize: 12.5)) : null),
      ]),
      );
    });
  }
}

void _ball(Canvas c, Offset o, double r, int i) {
  final col = ballCol(i), rect = Rect.fromCircle(center: o, radius: r);
  c.drawCircle(o.translate(r * .2, r * .35), r, Paint()..color = const Color(0x66000000));
  c.save();
  c.clipPath(Path()..addOval(rect));
  c.drawCircle(o, r, Paint()..color = i > 8 ? Colors.white : col);
  if (i > 8) c.drawRect(Rect.fromCenter(center: o, width: r * 2, height: r * 1.15), Paint()..color = col);
  if (i > 0) {
    c.drawCircle(o, r * .44, Paint()..color = Colors.white);
    final p = TextPainter(text: TextSpan(text: '$i', style: TextStyle(fontSize: r * .62, fontWeight: FontWeight.w900, color: Colors.black, height: 1)), textDirection: TextDirection.ltr)..layout();
    p.paint(c, o - Offset(p.width / 2, p.height / 2));
  }
  c.drawCircle(o, r, Paint()..shader = const RadialGradient(center: Alignment(-.45, -.55), radius: 1.15, colors: [Color(0xAAFFFFFF), Color(0x00FFFFFF), Color(0x66000000)], stops: [0, .4, 1]).createShader(rect));
  c.restore();
}

class _OneBall extends CustomPainter {
  _OneBall(this.i);
  final int i;
  @override
  void paint(Canvas c, Size z) => _ball(c, z.center(Offset.zero), z.width / 2, i);
  @override
  bool shouldRepaint(_OneBall o) => o.i != i;
}

class _PoolP extends CustomPainter {
  _PoolP({required this.quad, required this.cue, this.balls, required this.white, this.film, required this.ids, this.aim, required this.power, required this.hand});
  final Quad quad;
  final Skin1 cue;
  final List<PBall>? balls;
  final Offset white;
  final List<Point<double>?>? film;
  final List<int> ids;
  final Offset? aim;
  final double power;
  final bool hand;

  @override
  void paint(Canvas c, Size z) {
    final uy = z.width * .75;
    Offset p(double x, double y) => quad.at(y, 1 - x / 2) * z.width;
    double big(double x, double y) => quad.size(y.clamp(0.0, 1.0), (1 - x / 2).clamp(0.0, 1.0)).dx * z.width * kBall * 1.16;
    void ball(double x, double y, int i) {
      final r = big(x, y);
      _ball(c, p(x, y), r, i);
    }

    final rad = big(white.dx, white.dy);
    if (film != null) {
      for (var i = 0; i < film!.length; i++) {
        final q = film![i];
        if (q != null) ball(q.x, q.y, ids[i]);
      }
      return;
    }
    final l = balls ?? const <PBall>[];
    if (aim != null) {
      // straight on to the first ball or the cushion
      var far = 9.0;
      PBall? hit;
      for (final b in l) {
        if (b.i == 0) continue;
        final dx = b.x - white.dx, dy = b.y - white.dy, al = dx * aim!.dx + dy * aim!.dy;
        if (al <= 0) continue;
        final off2 = dx * dx + dy * dy - al * al;
        if (off2 >= 4 * kBall * kBall) continue;
        final d = al - sqrt(4 * kBall * kBall - off2);
        if (d < far) {
          far = d;
          hit = b;
        }
      }
      for (final (o, v, lo, hi) in [(white.dx, aim!.dx, kBall, 2 - kBall), (white.dy, aim!.dy, kBall, 1 - kBall)]) {
        if (v.abs() < 1e-6) continue;
        final d = ((v > 0 ? hi : lo) - o) / v;
        if (d > 0 && d < far) {
          far = d;
          hit = null;
        }
      }
      final g = white + aim! * far;
      final ln = Paint()..strokeWidth = 1.8..color = const Color(0xDDFFFFFF);
      c.drawLine(p(white.dx, white.dy), p(g.dx, g.dy), ln);
      c.drawCircle(p(g.dx, g.dy), rad, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = Colors.white);
      if (hit != null) {
        final n = Offset(hit.x - g.dx, hit.y - g.dy) / (2 * kBall);
        c.drawLine(p(hit.x, hit.y), p(hit.x + n.dx * .22, hit.y + n.dy * .22), ln);
      }
    }
    for (final b in [...l]..sort((a, b) => b.x.compareTo(a.x))) {
      if (b.i != 0) ball(b.x, b.y, b.i);
    }
    final o = p(white.dx, white.dy);
    if (hand) c.drawCircle(o, rad * 2, Paint()..color = const Color(0x55FFFFFF));
    ball(white.dx, white.dy, 0);
    if (aim != null) {
      final a = p(white.dx + aim!.dx * .1, white.dy + aim!.dy * .1) - o, u = a / a.distance;
      final s = o - u * (rad * 1.5 + power * uy * .42), t = s - u * (uy * 1.05);
      c.drawLine(s.translate(3, 5), t.translate(3, 5), Paint()..strokeWidth = 7..strokeCap = StrokeCap.round..color = const Color(0x55000000));
      c.drawLine(s, t, Paint()..strokeWidth = 6.5..strokeCap = StrokeCap.round..shader = LinearGradient(colors: [cue.a, cue.b]).createShader(Rect.fromPoints(s, t)));
      c.drawLine(s, s - u * 9, Paint()..strokeWidth = 5..color = const Color(0xFF2F6FD0));
      if (power > 0) {
        c.drawArc(Rect.fromCircle(center: o, radius: rad * 2.1), -pi / 2, 2 * pi * power, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 4..strokeCap = StrokeCap.round..color = Color.lerp(const Color(0xFF6BFF5A), const Color(0xFFFF3B2F), power)!);
      }
    }
  }

  @override
  bool shouldRepaint(_PoolP o) => true;
}
