// Ludo inside the room: 2-4 players from the room play live, everyone in the room can watch.
// Game state lives in rooms/{roomId}/game/ludo and every move is a transaction.
import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'cloud.dart';
import 'social.dart' show myPublic;
import 'ui.dart';

const _cols = [Color(0xFFE53935), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFFFDD835)];
const _names = ['Red', 'Green', 'Blue', 'Yellow'];

// 52 track cells (col, row) on a 15x15 board, starting at Red's start cell, clockwise
const _track = <List<int>>[
  [1, 6], [2, 6], [3, 6], [4, 6], [5, 6],
  [6, 5], [6, 4], [6, 3], [6, 2], [6, 1], [6, 0],
  [7, 0],
  [8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5],
  [9, 6], [10, 6], [11, 6], [12, 6], [13, 6], [14, 6],
  [14, 7],
  [14, 8], [13, 8], [12, 8], [11, 8], [10, 8], [9, 8],
  [8, 9], [8, 10], [8, 11], [8, 12], [8, 13], [8, 14],
  [7, 14],
  [6, 14], [6, 13], [6, 12], [6, 11], [6, 10], [6, 9],
  [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8],
  [0, 7],
  [0, 6],
];
const _startIdx = [0, 13, 26, 39];
const _safe = {0, 8, 13, 21, 26, 34, 39, 47};
const kDone = 56; // progress: -1 at home base, 0..50 on the track, 51..55 home column, 56 finished

// home column cells per colour (progress 51..55)
const _column = <List<List<int>>>[
  [[1, 7], [2, 7], [3, 7], [4, 7], [5, 7]],
  [[7, 1], [7, 2], [7, 3], [7, 4], [7, 5]],
  [[13, 7], [12, 7], [11, 7], [10, 7], [9, 7]],
  [[7, 13], [7, 12], [7, 11], [7, 10], [7, 9]],
];
// base corners (top-left cell of each 6x6 base)
const _base = <List<int>>[[0, 0], [9, 0], [9, 9], [0, 9]];

/// Where a token stands on the board (in cell units, centre of the cell).
Offset ludoCell(int color, int token, int p) {
  if (p < 0) {
    final b = _base[color];
    final dx = token % 2 == 0 ? 1.5 : 3.5, dy = token < 2 ? 1.5 : 3.5;
    return Offset(b[0] + dx + 0.5, b[1] + dy + 0.5);
  }
  if (p >= kDone) {
    const c = [Offset(6.9, 7.5), Offset(7.5, 6.9), Offset(8.1, 7.5), Offset(7.5, 8.1)];
    return c[color];
  }
  if (p >= 51) {
    final c = _column[color][p - 51];
    return Offset(c[0] + 0.5, c[1] + 0.5);
  }
  final c = _track[(_startIdx[color] + p) % 52];
  return Offset(c[0] + 0.5, c[1] + 0.5);
}

// ---- the 3D jewel board picture (assets/ludo_board.webp, 720x720) ----
// The art is not an even 15x15 grid, so logical cells are mapped to where the squares really are.
double _px(double v) => v < 6 ? 40 + 37 * v : (v <= 9 ? 303 + 37 * (v - 6) : 458 + 37 * (v - 9));
const _gem = <List<Offset>>[
  [Offset(142, 138), Offset(215, 138), Offset(142, 212), Offset(215, 212)],
  [Offset(505, 138), Offset(582, 138), Offset(505, 212), Offset(582, 212)],
  [Offset(505, 497), Offset(582, 497), Offset(505, 570), Offset(582, 570)],
  [Offset(143, 497), Offset(215, 497), Offset(143, 570), Offset(215, 570)],
];
/// Token centre on the picture, as a fraction 0..1 of the board side.
Offset ludoSpot(int color, int token, int p) {
  if (p < 0) return _gem[color][token] / 720;
  final o = ludoCell(color, token, p);
  return Offset(_px(o.dx), _px(o.dy)) / 720;
}

int? _trackIdx(int color, int p) => (p >= 0 && p <= 50) ? (_startIdx[color] + p) % 52 : null;

/// Can this token move by [d]? Returns the new progress or null.
int? ludoTarget(int p, int d) {
  if (p < 0) return d == 6 ? 0 : null;
  if (p >= kDone) return null;
  final n = p + d;
  return n > kDone ? null : n;
}

void openLudo(BuildContext context, DocumentReference<Map<String, dynamic>> room, {required bool roomOwner}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF15121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => SizedBox(
      height: MediaQuery.of(context).size.height * 0.86,
      child: LudoView(game: room.collection('game').doc('ludo'), roomOwner: roomOwner),
    ),
  );
}

class LudoView extends StatefulWidget {
  const LudoView({super.key, required this.game, required this.roomOwner});
  final DocumentReference<Map<String, dynamic>> game;
  final bool roomOwner;
  @override
  State<LudoView> createState() => _LudoViewState();
}

class _LudoViewState extends State<LudoView> with SingleTickerProviderStateMixin {
  Map<String, dynamic> g = {};
  StreamSubscription? sub;
  Timer? tick;
  bool rolling = false;
  int shownDice = 1;
  String err = '';
  late final AnimationController pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  String get me => Cloud.user?.uid ?? '';
  List<Map<String, dynamic>> get players =>
      ((g['players'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  int get myIdx => players.indexWhere((p) => p['uid'] == me);
  int get turn => (g['turn'] is int) ? g['turn'] as int : 0;
  bool get myTurn => g['state'] == 'play' && myIdx >= 0 && myIdx == turn;
  List<int> tokensOf(int color) {
    final t = (g['tok'] as Map?)?['$color'];
    if (t is List) return t.map((e) => (e as num).toInt()).toList();
    return [-1, -1, -1, -1];
  }

  @override
  void initState() {
    super.initState();
    sub = widget.game.snapshots().listen((s) {
      if (!mounted) return;
      setState(() {
        g = s.data() ?? {};
        if (g['dice'] is int && !rolling) shownDice = g['dice'] as int;
      });
    }, onError: (e) {
      if (mounted) setState(() => err = 'Game could not load: $e');
    });
    // a player who walks away loses the turn after 30 s (any phone in the game can pass it on)
    tick = Timer.periodic(const Duration(seconds: 5), (_) => _skipIfIdle());
  }

  @override
  void dispose() {
    sub?.cancel();
    tick?.cancel();
    pulse.dispose();
    super.dispose();
  }

  Future<void> _tx(void Function(Map<String, dynamic> d) change) async {
    try {
      await FirebaseFirestore.instance.runTransaction((t) async {
        final s = await t.get(widget.game);
        final d = Map<String, dynamic>.from(s.data() ?? {});
        change(d);
        d['at'] = FieldValue.serverTimestamp();
        t.set(widget.game, d);
      });
      if (mounted && err.isNotEmpty) setState(() => err = '');
    } catch (e) {
      if (mounted) setState(() => err = e.toString().contains('PERMISSION') ? 'Server rules block games - owner must allow rooms/*/game' : '$e');
    }
  }

  List<Map<String, dynamic>> _pl(Map<String, dynamic> d) =>
      ((d['players'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  void _join() => _tx((d) {
        if (d['state'] == 'play') return;
        final ps = _pl(d);
        if (ps.any((p) => p['uid'] == me) || ps.length >= 4) return;
        final pub = myPublic();
        final used = ps.map((p) => p['color'] as int).toSet();
        final color = [0, 2, 1, 3].firstWhere((c) => !used.contains(c));
        ps.add({'uid': me, 'name': pub['name'] ?? '', 'pic': pub['pic'] ?? '', 'color': color});
        d['players'] = ps;
        d['state'] = 'wait';
        d['host'] ??= me;
      });

  void _leave() => _tx((d) {
        final ps = _pl(d)..removeWhere((p) => p['uid'] == me);
        d['players'] = ps;
        if (ps.isEmpty) {
          d.clear();
          d['state'] = 'wait';
        } else if (d['state'] == 'play') {
          if (ps.length < 2) {
            d['state'] = 'done';
            d['winner'] = ps.first['name'];
          } else {
            d['turn'] = (d['turn'] as int? ?? 0) % ps.length;
            d['rolled'] = false;
          }
        }
        if (d['host'] == me && ps.isNotEmpty) d['host'] = ps.first['uid'];
      });

  void _start() => _tx((d) {
        final ps = _pl(d);
        if (ps.length < 2) return;
        ps.sort((a, b) => (a['color'] as int).compareTo(b['color'] as int)); // play clockwise
        d['players'] = ps;
        d['tok'] = {for (final p in ps) '${p['color']}': [-1, -1, -1, -1]};
        d['state'] = 'play';
        d['turn'] = 0;
        d['dice'] = 1;
        d['rolled'] = false;
        d['winner'] = null;
        d['log'] = 'Game started';
      });

  void _reset() => _tx((d) {
        d.clear();
        d['state'] = 'wait';
        d['players'] = [];
      });

  bool _hasMove(List<int> toks, int dice) => toks.any((p) => ludoTarget(p, dice) != null);

  Future<void> _roll() async {
    if (!myTurn || g['rolled'] == true || rolling) return;
    setState(() => rolling = true);
    final r = Random();
    for (var i = 0; i < 8; i++) {
      await Future.delayed(const Duration(milliseconds: 70));
      if (mounted) setState(() => shownDice = 1 + r.nextInt(6));
    }
    final dice = 1 + r.nextInt(6);
    await _tx((d) {
      final ps = _pl(d);
      final t = d['turn'] as int? ?? 0;
      if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != me || d['rolled'] == true) return;
      final color = ps[t]['color'] as int;
      final toks = ((d['tok'] as Map)['$color'] as List).map((e) => (e as num).toInt()).toList();
      d['dice'] = dice;
      if (_hasMove(toks, dice)) {
        d['rolled'] = true;
        d['log'] = '${ps[t]['name']} rolled $dice';
      } else {
        d['rolled'] = false;
        d['turn'] = (t + 1) % ps.length;
        d['log'] = '${ps[t]['name']} rolled $dice - no move';
      }
    });
    if (mounted) setState(() => rolling = false);
  }

  void _move(int token) => _tx((d) {
        final ps = _pl(d);
        final t = d['turn'] as int? ?? 0;
        if (d['state'] != 'play' || t >= ps.length || ps[t]['uid'] != me || d['rolled'] != true) return;
        final color = ps[t]['color'] as int;
        final tokMap = Map<String, dynamic>.from(d['tok'] as Map);
        final toks = (tokMap['$color'] as List).map((e) => (e as num).toInt()).toList();
        final dice = d['dice'] as int? ?? 1;
        final to = ludoTarget(toks[token], dice);
        if (to == null) return;
        toks[token] = to;
        tokMap['$color'] = toks;
        var extra = dice == 6 || to == kDone;
        var log = '${ps[t]['name']} moved $dice';
        // knock out other colours on the same (unsafe) track cell
        final at = _trackIdx(color, to);
        if (at != null && !_safe.contains(at)) {
          for (final p in ps) {
            final c = p['color'] as int;
            if (c == color) continue;
            final o = (tokMap['$c'] as List).map((e) => (e as num).toInt()).toList();
            var hit = false;
            for (var k = 0; k < 4; k++) {
              if (_trackIdx(c, o[k]) == at) {
                o[k] = -1;
                hit = true;
              }
            }
            if (hit) {
              tokMap['$c'] = o;
              extra = true;
              log = '${ps[t]['name']} knocked out ${p['name']}!';
            }
          }
        }
        d['tok'] = tokMap;
        d['rolled'] = false;
        if (toks.every((p) => p >= kDone)) {
          d['state'] = 'done';
          d['winner'] = ps[t]['name'];
          d['log'] = '${ps[t]['name']} won the game!';
          return;
        }
        if (!extra) d['turn'] = (t + 1) % ps.length;
        d['log'] = extra ? '$log - plays again' : log;
      });

  void _skipIfIdle() {
    if (g['state'] != 'play' || myIdx < 0 || myTurn) return;
    final at = g['at'];
    if (at is! Timestamp || DateTime.now().difference(at.toDate()).inSeconds < 30) return;
    final stuck = turn;
    _tx((d) {
      final ps = _pl(d);
      final a = d['at'];
      if (d['state'] != 'play' || d['turn'] != stuck || a is! Timestamp) return;
      if (DateTime.now().difference(a.toDate()).inSeconds < 30) return;
      d['turn'] = (stuck + 1) % ps.length;
      d['rolled'] = false;
      d['log'] = '${ps[stuck]['name']} took too long - turn passed';
    });
  }

  @override
  Widget build(BuildContext context) {
    final ps = players;
    final state = (g['state'] ?? 'wait').toString();
    final inGame = myIdx >= 0;
    final host = g['host'] == me || widget.roomOwner;
    return Column(children: [
      const SizedBox(height: 10),
      Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
      const SizedBox(height: 8),
      const GoldText('LUDO', size: 24),
      const SizedBox(height: 6),
      // players row
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < ps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: AnimatedBuilder(
                animation: pulse,
                builder: (_, __) {
                  final active = state == 'play' && i == turn;
                  final c = _cols[ps[i]['color'] as int];
                  return Column(children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [
                        if (active) BoxShadow(color: c.withOpacity(0.5 + 0.4 * pulse.value), blurRadius: 8 + 10 * pulse.value),
                      ]),
                      child: Avatar((ps[i]['name'] ?? '?').toString(), pic: (ps[i]['pic'] ?? '').toString(), size: 40, ring: false),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      width: 70,
                      child: Text((ps[i]['name'] ?? '').toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: active ? kGold : kSub, fontWeight: FontWeight.w800)),
                    ),
                  ]);
                },
              ),
            ),
          if (ps.isEmpty) const Text('No players yet - tap Join', style: TextStyle(color: kSub)),
        ]),
      ),
      const SizedBox(height: 8),
      Expanded(
        child: Center(
          child: AspectRatio(
            aspectRatio: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: LayoutBuilder(builder: (_, box) {
                final side = box.maxWidth;
                final cell = side * 37 / 720;
                final dice = g['dice'] as int? ?? 1;
                final canPick = myTurn && g['rolled'] == true;
                return Stack(children: [
                  Positioned.fill(child: Image.asset('assets/ludo_board.webp', fit: BoxFit.fill, filterQuality: FilterQuality.medium)),
                  for (final p in ps)
                    for (var k = 0; k < 4; k++)
                      () {
                        final color = p['color'] as int;
                        final pos = tokensOf(color)[k];
                        final o = ludoSpot(color, k, pos);
                        // tokens sharing a cell are nudged so all stay visible
                        final same = ps.expand((q) => List.generate(4, (j) => [q['color'] as int, j]))
                            .where((e) => ludoSpot(e[0], e[1], tokensOf(e[0])[e[1]]) == o)
                            .toList();
                        final n = same.indexWhere((e) => e[0] == color && e[1] == k);
                        final shift = same.length > 1 ? (n - (same.length - 1) / 2) * cell * 0.22 : 0.0;
                        final movable = canPick && color == ps[myIdx]['color'] && ludoTarget(pos, dice) != null;
                        final sz = cell * (same.length > 1 ? 0.8 : 1.05);
                        return AnimatedPositioned(
                          key: ValueKey('t$color$k'),
                          duration: const Duration(milliseconds: 380),
                          curve: Curves.easeOutBack,
                          left: o.dx * side - sz / 2 + shift,
                          top: o.dy * side - sz / 2,
                          width: sz,
                          height: sz,
                          child: GestureDetector(
                            onTap: movable ? () => _move(k) : null,
                            child: AnimatedBuilder(
                              animation: pulse,
                              builder: (_, __) => Transform.scale(
                                scale: movable ? 1 + 0.15 * pulse.value : 1,
                                child: _Token(_cols[color], glow: movable),
                              ),
                            ),
                          ),
                        );
                      }(),
                ]);
              }),
            ),
          ),
        ),
      ),
      if ((g['log'] ?? '').toString().isNotEmpty)
        Text((g['log']).toString(), style: const TextStyle(color: kText, fontWeight: FontWeight.w700)),
      if (state == 'done' && g['winner'] != null)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: GoldText('🏆 ${g['winner']} wins!', size: 20),
        ),
      if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(6), child: Text(err, style: const TextStyle(color: kPink, fontSize: 12))),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Row(children: [
          if (state == 'play') ...[
            GestureDetector(
              onTap: _roll,
              child: AnimatedBuilder(
                animation: pulse,
                builder: (_, __) => Transform.rotate(
                  angle: rolling ? (shownDice * 0.6) : 0,
                  child: _Dice(shownDice,
                      glow: myTurn && g['rolled'] != true,
                      color: ps.isNotEmpty && turn < ps.length ? _cols[ps[turn]['color'] as int] : kGold,
                      t: pulse.value),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                myTurn
                    ? (g['rolled'] == true ? 'Tap a shining token' : 'Your turn - tap the dice')
                    : (turn < ps.length ? '${ps[turn]['name']}\'s turn (${_names[ps[turn]['color'] as int]})' : ''),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ] else ...[
            if (!inGame && ps.length < 4)
              Expanded(child: _btn('Join game', kGold, Colors.black, _join)),
            if (inGame) Expanded(child: _btn('Leave', kCard2, kText, _leave)),
            if (inGame && host && ps.length >= 2) ...[
              const SizedBox(width: 10),
              Expanded(child: _btn(state == 'done' ? 'Play again' : 'Start', kGold, Colors.black, _start)),
            ],
          ],
          if (state == 'play' && inGame) ...[
            const SizedBox(width: 8),
            TextButton(onPressed: _leave, child: const Text('Quit', style: TextStyle(color: kSub))),
          ],
          if (widget.roomOwner && state != 'wait')
            IconButton(onPressed: _reset, icon: const Icon(Icons.restart_alt_rounded, color: kSub), tooltip: 'New game'),
        ]),
      ),
    ]);
  }

  Widget _btn(String t, Color bg, Color fg, VoidCallback onTap) => ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: fg,
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
        child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)),
      );
}

class _Token extends StatelessWidget {
  const _Token(this.c, {this.glow = false});
  final Color c;
  final bool glow;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Color.lerp(c, Colors.white, 0.55)!, c, Color.lerp(c, Colors.black, 0.35)!],
              stops: const [0, 0.55, 1], center: const Alignment(-0.3, -0.4)),
          border: Border.all(color: Colors.white, width: 1.6),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.45), blurRadius: 3, offset: const Offset(0, 2)),
            if (glow) BoxShadow(color: Colors.white.withOpacity(0.8), blurRadius: 10),
          ],
        ),
      );
}

class _Dice extends StatelessWidget {
  const _Dice(this.n, {required this.glow, required this.color, required this.t});
  final int n;
  final bool glow;
  final Color color;
  final double t;
  @override
  Widget build(BuildContext context) {
    const spots = {
      1: [[1, 1]],
      2: [[0, 0], [2, 2]],
      3: [[0, 0], [1, 1], [2, 2]],
      4: [[0, 0], [2, 0], [0, 2], [2, 2]],
      5: [[0, 0], [2, 0], [1, 1], [0, 2], [2, 2]],
      6: [[0, 0], [2, 0], [0, 1], [2, 1], [0, 2], [2, 2]],
    };
    return Container(
      width: 56,
      height: 56,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(colors: [Colors.white, Color(0xFFE3E0EA)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: color, width: 3),
        boxShadow: [if (glow) BoxShadow(color: color.withOpacity(0.5 + 0.4 * t), blurRadius: 10 + 10 * t)],
      ),
      child: Stack(children: [
        for (final s in spots[n.clamp(1, 6)]!)
          Align(
            alignment: Alignment(s[0] - 1.0, s[1] - 1.0),
            child: Container(width: 9, height: 9, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF222222))),
          ),
      ]),
    );
  }
}

class _BoardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.width / 15;
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(c * 0.4));
    canvas.drawRRect(r, Paint()..color = const Color(0xFFFBF8F2));
    canvas.save();
    canvas.clipRRect(r);
    Rect cell(int x, int y) => Rect.fromLTWH(x * c, y * c, c, c);
    // bases
    for (var i = 0; i < 4; i++) {
      final b = _base[i];
      final rect = Rect.fromLTWH(b[0] * c, b[1] * c, 6 * c, 6 * c);
      canvas.drawRect(rect, Paint()..color = _cols[i]);
      canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(c * 0.7), Radius.circular(c * 0.6)), Paint()..color = Colors.white);
      for (var k = 0; k < 4; k++) {
        final o = ludoCell(i, k, -1);
        canvas.drawCircle(Offset(o.dx * c, o.dy * c), c * 0.55, Paint()..color = _cols[i].withOpacity(0.3));
      }
    }
    final line = Paint()
      ..color = const Color(0xFF9A93AD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    // track
    for (var i = 0; i < 52; i++) {
      final t = _track[i];
      final rc = cell(t[0], t[1]);
      final st = _startIdx.indexOf(i);
      if (st >= 0) canvas.drawRect(rc, Paint()..color = _cols[st]);
      canvas.drawRect(rc, line);
      if (_safe.contains(i) && st < 0) _star(canvas, rc.center, c * 0.3, const Color(0xFFB8B2C6));
    }
    // home columns
    for (var i = 0; i < 4; i++) {
      for (final h in _column[i]) {
        final rc = cell(h[0], h[1]);
        canvas.drawRect(rc, Paint()..color = _cols[i]);
        canvas.drawRect(rc, line);
      }
    }
    // centre triangles
    final m = Offset(7.5 * c, 7.5 * c);
    final tl = Offset(6 * c, 6 * c), tr = Offset(9 * c, 6 * c), br = Offset(9 * c, 9 * c), bl = Offset(6 * c, 9 * c);
    void tri(Offset a, Offset b, Color col) =>
        canvas.drawPath(Path()..moveTo(a.dx, a.dy)..lineTo(b.dx, b.dy)..lineTo(m.dx, m.dy)..close(), Paint()..color = col);
    tri(tl, bl, _cols[0]);
    tri(tl, tr, _cols[1]);
    tri(tr, br, _cols[2]);
    tri(bl, br, _cols[3]);
    canvas.restore();
  }

  void _star(Canvas canvas, Offset o, double r, Color col) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5;
      final rr = i.isEven ? r : r * 0.45;
      final pt = o + Offset(cos(a) * rr, sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    canvas.drawPath(p..close(), Paint()..color = col);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
