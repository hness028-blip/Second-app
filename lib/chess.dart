// Chess inside the room: 2 players live (white = first to join), real rules (check, checkmate, stalemate,
// castling, pawn to queen). Others in the room can watch. Pieces drawn glossy with depth (3D look).
import 'package:flutter/material.dart';

import 'gamekit.dart';
import 'ui.dart';

void openChess(BuildContext context, GameDocRef room, {required bool roomOwner}) =>
    openRoomGame(context, () => ChessView(game: room.collection('game').doc('chess'), roomOwner: roomOwner));

// board: 64 chars, index = row*8+col, row 0 = black's back rank (top). Upper = white, lower = black, '.' empty.
const _kBoard0 = 'rnbqkbnrpppppppp................................PPPPPPPPRNBQKBNR';
const _glyph = {'k': '♚', 'q': '♛', 'r': '♜', 'b': '♝', 'n': '♞', 'p': '♟'};

bool _white(String p) => p != '.' && p == p.toUpperCase();
bool _onBoard(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

/// all moves of side (white?) ignoring own-king safety; castling handled separately
List<List<int>> _pseudo(String b, bool white) {
  final out = <List<int>>[];
  for (var i = 0; i < 64; i++) {
    final p = b[i];
    if (p == '.' || _white(p) != white) continue;
    final r = i ~/ 8, c = i % 8, t = p.toLowerCase();
    void add(int rr, int cc) {
      if (!_onBoard(rr, cc)) return;
      final q = b[rr * 8 + cc];
      if (q == '.' || _white(q) != white) out.add([i, rr * 8 + cc]);
    }

    void slide(List<List<int>> dirs) {
      for (final d in dirs) {
        var rr = r + d[0], cc = c + d[1];
        while (_onBoard(rr, cc)) {
          final q = b[rr * 8 + cc];
          if (q == '.') {
            out.add([i, rr * 8 + cc]);
          } else {
            if (_white(q) != white) out.add([i, rr * 8 + cc]);
            break;
          }
          rr += d[0];
          cc += d[1];
        }
      }
    }

    switch (t) {
      case 'p':
        final dir = white ? -1 : 1, home = white ? 6 : 1;
        if (_onBoard(r + dir, c) && b[(r + dir) * 8 + c] == '.') {
          out.add([i, (r + dir) * 8 + c]);
          if (r == home && b[(r + 2 * dir) * 8 + c] == '.') out.add([i, (r + 2 * dir) * 8 + c]);
        }
        for (final dc in [-1, 1]) {
          if (_onBoard(r + dir, c + dc)) {
            final q = b[(r + dir) * 8 + c + dc];
            if (q != '.' && _white(q) != white) out.add([i, (r + dir) * 8 + c + dc]);
          }
        }
        break;
      case 'n':
        for (final d in const [[1, 2], [2, 1], [-1, 2], [-2, 1], [1, -2], [2, -1], [-1, -2], [-2, -1]]) {
          add(r + d[0], c + d[1]);
        }
        break;
      case 'b':
        slide(const [[1, 1], [1, -1], [-1, 1], [-1, -1]]);
        break;
      case 'r':
        slide(const [[1, 0], [-1, 0], [0, 1], [0, -1]]);
        break;
      case 'q':
        slide(const [[1, 1], [1, -1], [-1, 1], [-1, -1], [1, 0], [-1, 0], [0, 1], [0, -1]]);
        break;
      case 'k':
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr != 0 || dc != 0) add(r + dr, c + dc);
          }
        }
        break;
    }
  }
  return out;
}

bool _attacked(String b, int sq, bool byWhite) => _pseudo(b, byWhite).any((m) => m[1] == sq);
bool _inCheck(String b, bool white) {
  final k = b.indexOf(white ? 'K' : 'k');
  return k >= 0 && _attacked(b, k, !white);
}

String _apply(String b, int from, int to) {
  final s = b.split('');
  var p = s[from];
  // pawn reaching the last row becomes a queen
  if (p == 'P' && to < 8) p = 'Q';
  if (p == 'p' && to >= 56) p = 'q';
  // castling: the king moves two squares, the rook jumps over
  if ((p == 'K' || p == 'k') && (to - from).abs() == 2) {
    final row = from ~/ 8;
    if (to > from) {
      s[row * 8 + 5] = s[row * 8 + 7];
      s[row * 8 + 7] = '.';
    } else {
      s[row * 8 + 3] = s[row * 8 + 0];
      s[row * 8 + 0] = '.';
    }
  }
  s[to] = p;
  s[from] = '.';
  return s.join();
}

/// legal moves for [white]; [rights] = castling rights like 'KQkq'
List<List<int>> legalMoves(String b, bool white, String rights) {
  final out = _pseudo(b, white).where((m) => !_inCheck(_apply(b, m[0], m[1]), white)).toList();
  // castling
  final row = white ? 7 : 0, k = row * 8 + 4;
  if (b[k] == (white ? 'K' : 'k') && !_inCheck(b, white)) {
    final ks = white ? 'K' : 'k', qs = white ? 'Q' : 'q', rook = white ? 'R' : 'r';
    if (rights.contains(ks) && b[row * 8 + 7] == rook && b[k + 1] == '.' && b[k + 2] == '.' &&
        !_attacked(b, k + 1, !white) && !_attacked(b, k + 2, !white)) {
      out.add([k, k + 2]);
    }
    if (rights.contains(qs) && b[row * 8] == rook && b[k - 1] == '.' && b[k - 2] == '.' && b[k - 3] == '.' &&
        !_attacked(b, k - 1, !white) && !_attacked(b, k - 2, !white)) {
      out.add([k, k - 2]);
    }
  }
  return out;
}

class ChessView extends StatefulWidget {
  const ChessView({super.key, required this.game, required this.roomOwner});
  final GameDocRef game;
  final bool roomOwner;
  @override
  State<ChessView> createState() => _ChessViewState();
}

class _ChessViewState extends LiveGameState<ChessView> {
  @override
  GameDocRef get doc => widget.game;
  @override
  int get maxPlayers => 2;
  int? sel;

  String get board => (g['board'] ?? _kBoard0).toString();
  String get rights => (g['rights'] ?? 'KQkq').toString();
  bool get whiteTurn => turn == 0;
  bool get iAmWhite => myIdx == 0;

  // chess: no turn skipping; 3 minutes without a move = he is gone and the other one wins (before, it hung for ever)
  @override
  int get idleSec => 180;
  @override
  int get idleMax => 1;

  void _start(Map<String, dynamic> d) {
    final ps = gamePlayers(d);
    d['players'] = ps.take(2).toList();
    d['board'] = _kBoard0;
    d['rights'] = 'KQkq';
    d['turn'] = 0;
    d['state'] = 'play';
    d['winner'] = '';
    d['last'] = [];
    d['log'] = '${ps[0]['name']} is White - White moves first';
  }

  void _tap(int sq) {
    if (!myTurn) return;
    final b = board;
    final mine = b[sq] != '.' && _white(b[sq]) == iAmWhite;
    if (mine) {
      setState(() => sel = sel == sq ? null : sq);
      return;
    }
    final from = sel;
    if (from == null) return;
    final ok = legalMoves(b, iAmWhite, rights).any((m) => m[0] == from && m[1] == sq);
    setState(() => sel = null);
    if (!ok) return;
    tx((d) {
      if (d['state'] != 'play' || (d['turn'] ?? 0) != myIdx) return;
      final cur = (d['board'] ?? _kBoard0).toString();
      var rt = (d['rights'] ?? 'KQkq').toString();
      if (!legalMoves(cur, iAmWhite, rt).any((m) => m[0] == from && m[1] == sq)) return;
      final nb = _apply(cur, from, sq);
      // moving a king or rook (or a rook being taken) loses castling
      for (final e in const {0: 'q', 7: 'k', 4: 'kq', 56: 'Q', 63: 'K', 60: 'KQ'}.entries) {
        if (from == e.key || sq == e.key) {
          for (final ch in e.value.split('')) {
            rt = rt.replaceAll(ch, '');
          }
        }
      }
      d['board'] = nb;
      d['rights'] = rt;
      d['last'] = [from, sq];
      final other = !iAmWhite;
      final ps = gamePlayers(d);
      if (legalMoves(nb, other, rt).isEmpty) {
        d['state'] = 'done';
        if (_inCheck(nb, other)) {
          d['winner'] = ps[myIdx]['name'];
          d['log'] = 'Checkmate! ${ps[myIdx]['name']} wins';
        } else {
          d['winner'] = '';
          d['log'] = 'Stalemate - draw';
        }
      } else {
        d['turn'] = 1 - myIdx;
        d['log'] = _inCheck(nb, other) ? 'Check!' : '${ps[1 - myIdx]['name']} to move';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final b = board;
    final flip = myIdx == 1; // black sees the board from his side
    final targets = <int>{};
    if (sel != null && myTurn) {
      for (final m in legalMoves(b, iAmWhite, rights)) {
        if (m[0] == sel) targets.add(m[1]);
      }
    }
    final last = ((g['last'] as List?) ?? const []).map((e) => e as int).toSet();
    final w = MediaQuery.of(context).size.width - 24;
    return Column(children: [
      const SizedBox(height: 10),
      const Text('Chess', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kGold)),
      const SizedBox(height: 6),
      playersRow(colorOf: (i) => i == 0 ? Colors.white : Colors.black87, sub: (i) => i == 0 ? 'White' : 'Black'),
      const SizedBox(height: 6),
      Text((g['log'] ?? (state == 'play' ? '' : '2 players: Join, then Start')).toString(),
          style: const TextStyle(color: kText, fontWeight: FontWeight.w700)),
      if (err.isNotEmpty) Text(err, style: const TextStyle(color: Colors.redAccent, fontSize: 11)),
      const SizedBox(height: 8),
      // the board: a wooden frame with depth
      Container(
        width: w,
        height: w,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: const LinearGradient(colors: [Color(0xFF6B3E1E), Color(0xFF3A1F0C)]),
          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8),
          itemCount: 64,
          itemBuilder: (_, k) {
            final sq = flip ? 63 - k : k;
            final r = sq ~/ 8, c = sq % 8;
            final light = (r + c) % 2 == 0;
            final p = b[sq];
            return GestureDetector(
              onTap: () => _tap(sq),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: light ? const [Color(0xFFF3DDB5), Color(0xFFE0C08E)] : const [Color(0xFFB07A48), Color(0xFF8A5A30)],
                  ),
                  border: sel == sq ? Border.all(color: kGold, width: 2.5) : null,
                ),
                foregroundDecoration: last.contains(sq) ? BoxDecoration(color: Colors.yellow.withValues(alpha: 0.22)) : null,
                child: Stack(alignment: Alignment.center, children: [
                  if (p != '.') _piece(p, w / 8),
                  if (targets.contains(sq))
                    Container(
                      width: w / 8 * (p == '.' ? 0.3 : 0.9),
                      height: w / 8 * (p == '.' ? 0.3 : 0.9),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p == '.' ? Colors.black26 : null,
                        border: p == '.' ? null : Border.all(color: Colors.redAccent, width: 2.5),
                      ),
                    ),
                ]),
              ),
            );
          },
        ),
      ),
      const Spacer(),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: state == 'play'
            ? Row(children: [
                if (myIdx >= 0) Expanded(child: gameBtn('Resign', kCard2, kText, leave)),
                if (widget.roomOwner) ...[
                  const SizedBox(width: 10),
                  Expanded(child: gameBtn('Reset', kCard2, kText, reset)),
                ],
              ])
            : lobbyBar(minPlayers: 2, start: _start, roomOwner: widget.roomOwner),
      ),
    ]);
  }

  /// glossy piece with a shadow under it, so it stands up from the board
  Widget _piece(String p, double s) {
    final white = _white(p);
    final gl = _glyph[p.toLowerCase()]!;
    return Stack(alignment: Alignment.center, children: [
      Transform.translate(
        offset: Offset(s * 0.04, s * 0.06),
        child: Text(gl, style: TextStyle(fontSize: s * 0.78, color: Colors.black.withValues(alpha: 0.45), height: 1)),
      ),
      ShaderMask(
        shaderCallback: (r) => LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: white
              ? const [Color(0xFFFFFFFF), Color(0xFFF2E6CF), Color(0xFFC9B48E)]
              : const [Color(0xFF6A6A78), Color(0xFF26262E), Color(0xFF050507)],
        ).createShader(r),
        child: Text(gl,
            style: TextStyle(
                fontSize: s * 0.78,
                color: Colors.white,
                height: 1,
                shadows: [Shadow(color: white ? const Color(0xFF8A6A3A) : Colors.white24, blurRadius: 1.5)])),
      ),
    ]);
  }
}
