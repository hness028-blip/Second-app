// AFFI Ludo: the rules of every table game, without any screen or internet in them.
// A game is a plain map (it also travels to the server), a seat does something with act(), the computer picks with bot().
// Every state has: turn (seat), n (seats), over, rank (seats, winner first), out (seats that left), seq (goes up with each change).
import 'dart:math';

import '../carrom.dart' show Piece, simulate;

typedef J = Map<String, dynamic>;

List<int> ints(dynamic v) => ((v as List?) ?? const []).map((e) => (e as num).toInt()).toList();
List<String> strs(dynamic v) => ((v as List?) ?? const []).map((e) => '$e').toList();

abstract class Rules {
  const Rules();
  String get key;
  J start(int n, {String mode = '', int bet = 0, required Random r});

  /// false = not allowed, nothing changed
  bool act(J s, int seat, J a, Random r);
  J? bot(J s, int seat, Random r);

  static const all = <String, Rules>{
    'ludo': LudoRules(),
    'snakes': SnakeRules(),
    'domino': DominoRules(),
    'patti': PattiRules(),
    'carrom': CarromRules(),
  };

  J base(int n) => {'n': n, 'turn': 0, 'over': false, 'rank': <int>[], 'out': <int>[], 'seq': 0, 'log': ''};

  bool inGame(J s, int seat) => !ints(s['out']).contains(seat);

  int nextSeat(J s, int from) {
    final n = s['n'] as int;
    for (var i = 1; i <= n; i++) {
      final k = (from + i) % n;
      if (inGame(s, k)) return k;
    }
    return from;
  }

  void bump(J s) => s['seq'] = (s['seq'] as int? ?? 0) + 1;

  void finish(J s, List<int> rank) {
    s['over'] = true;
    s['rank'] = rank;
  }

  /// seats best first, used when a game ends
  List<int> standing(J s) => [for (var i = 0; i < (s['n'] as int); i++) if (inGame(s, i)) i, ...ints(s['out']).reversed];

  void leave(J s, int seat) {
    if (s['over'] == true || !inGame(s, seat)) return;
    s['out'] = [...ints(s['out']), seat];
    onLeave(s, seat);
    bump(s);
    final left = [for (var i = 0; i < (s['n'] as int); i++) if (inGame(s, i)) i];
    if (left.length <= 1 || teamWalk(s, left)) {
      finish(s, standing(s));
      return;
    }
    if (s['turn'] == seat) s['turn'] = nextSeat(s, seat);
  }

  void onLeave(J s, int seat) {}
  bool teamWalk(J s, List<int> left) => s['team'] == true && left.every((x) => x % 2 == left.first % 2);

  /// what every seat gets back from the pot (coins). 2 seats: the winner takes all. 3-4: first 75%, second 25%.
  List<int> pays(J s, int bet) {
    final n = s['n'] as int, out = List<int>.filled(n, 0), rank = ints(s['rank']);
    if (rank.isEmpty) return out;
    final pot = bet * n;
    if (s['team'] == true) {
      for (var i = 0; i < n; i++) {
        if (i % 2 == rank.first % 2) out[i] = pot ~/ 2;
      }
      return out;
    }
    if (n <= 2) {
      out[rank.first] = pot;
    } else {
      out[rank.first] = pot * 75 ~/ 100;
      out[rank[1]] = pot - out[rank.first];
    }
    return out;
  }

  /// who counts as a winner (points, wins)
  List<int> winners(J s) {
    final rank = ints(s['rank']);
    if (rank.isEmpty) return const [];
    if (s['team'] == true) return [for (var i = 0; i < (s['n'] as int); i++) if (i % 2 == rank.first % 2) i];
    return [rank.first];
  }
}

// ------------------------------------------------------------------ Ludo
/// 52 track cells (column, row) of a 15 x 15 board, clockwise from colour 0's start
const kTrack = <List<int>>[
  [1, 6], [2, 6], [3, 6], [4, 6], [5, 6], [6, 5], [6, 4], [6, 3], [6, 2], [6, 1], [6, 0], [7, 0], //
  [8, 0], [8, 1], [8, 2], [8, 3], [8, 4], [8, 5], [9, 6], [10, 6], [11, 6], [12, 6], [13, 6], [14, 6], [14, 7], //
  [14, 8], [13, 8], [12, 8], [11, 8], [10, 8], [9, 8], [8, 9], [8, 10], [8, 11], [8, 12], [8, 13], [8, 14], [7, 14], //
  [6, 14], [6, 13], [6, 12], [6, 11], [6, 10], [6, 9], [5, 8], [4, 8], [3, 8], [2, 8], [1, 8], [0, 8], [0, 7], [0, 6],
];
const kLane = <List<List<int>>>[
  [[1, 7], [2, 7], [3, 7], [4, 7], [5, 7]],
  [[7, 1], [7, 2], [7, 3], [7, 4], [7, 5]],
  [[13, 7], [12, 7], [11, 7], [10, 7], [9, 7]],
  [[7, 13], [7, 12], [7, 11], [7, 10], [7, 9]],
];
const kYard = <List<int>>[[0, 0], [9, 0], [9, 9], [0, 9]];
const kSafe = {0, 8, 13, 21, 26, 34, 39, 47};
const kHome = 56;

/// where on the 52 cells colour [c] stands with progress [p]; null = yard, home lane or home
int? trackAt(int c, int p) => p >= 0 && p <= 50 ? (c * 13 + p) % 52 : null;

class LudoRules extends Rules {
  const LudoRules();
  @override
  String get key => 'ludo';

  /// mode: classic / quick (one token is out already and the first token home wins) / team (2 against 2)
  @override
  J start(int n, {String mode = '', int bet = 0, required Random r}) {
    final cols = n == 2 ? [0, 2] : [for (var i = 0; i < n; i++) i];
    return {
      ...base(n),
      'cols': cols,
      'pos': {for (var i = 0; i < n; i++) '$i': mode == 'quick' ? [0, -1, -1, -1] : [-1, -1, -1, -1]},
      'dice': 0,
      'rolled': false,
      'six': 0,
      'quick': mode == 'quick',
      'team': mode == 'team',
      'turn': r.nextInt(n),
    };
  }

  static List<int> pos(J s, int seat) => ints((s['pos'] as Map)['$seat']);
  static int col(J s, int seat) => ints(s['cols'])[seat];

  static int? target(int p, int d) {
    if (p < 0) return d == 6 ? 0 : null;
    if (p >= kHome) return null;
    return p + d > kHome ? null : p + d;
  }

  static List<int> movable(J s, int seat) {
    if (s['rolled'] != true || s['over'] == true || s['turn'] != seat) return const [];
    final t = pos(s, seat), d = s['dice'] as int;
    return [for (var k = 0; k < 4; k++) if (target(t[k], d) != null) k];
  }

  bool _done(J s, int seat) => pos(s, seat).where((p) => p >= kHome).length >= (s['quick'] == true ? 1 : 4);

  @override
  List<int> standing(J s) {
    int sum(int i) => pos(s, i).fold(0, (a, b) => a + (b < 0 ? 0 : b + 1)) + (_done(s, i) ? 1000 : 0);
    final inn = [for (var i = 0; i < (s['n'] as int); i++) if (inGame(s, i)) i]..sort((a, b) => sum(b).compareTo(sum(a)));
    return [...inn, ...ints(s['out']).reversed];
  }

  @override
  void onLeave(J s, int seat) {
    final m = Map<String, dynamic>.from(s['pos'] as Map);
    m['$seat'] = [-1, -1, -1, -1];
    s['pos'] = m;
    if (s['turn'] == seat) {
      s['rolled'] = false;
      s['six'] = 0;
    }
  }

  void _pass(J s) {
    s['rolled'] = false;
    s['six'] = 0;
    var t = nextSeat(s, s['turn'] as int);
    // a partner who is home already waits
    for (var i = 0; i < 4 && _done(s, t); i++) {
      t = nextSeat(s, t);
    }
    s['turn'] = t;
  }

  @override
  bool act(J s, int seat, J a, Random r) {
    if (s['over'] == true || s['turn'] != seat) return false;
    if (a['t'] == 'roll') {
      if (s['rolled'] == true) return false;
      final d = 1 + r.nextInt(6);
      s['dice'] = d;
      s['rolled'] = true;
      s['by'] = seat;
      s['rolls'] = (s['rolls'] as int? ?? 0) + 1;
      s['hit'] = null;
      bump(s);
      if (d == 6) {
        s['six'] = (s['six'] as int? ?? 0) + 1;
        if (s['six'] == 3) {
          s['log'] = 'three';
          _pass(s);
          return true;
        }
      }
      if (movable(s, seat).isEmpty) _pass(s);
      return true;
    }
    if (a['t'] != 'move') return false;
    final k = (a['k'] as num).toInt();
    if (!movable(s, seat).contains(k)) return false;
    final d = s['dice'] as int, c = col(s, seat);
    final mine = pos(s, seat);
    final to = target(mine[k], d)!;
    mine[k] = to;
    final all = Map<String, dynamic>.from(s['pos'] as Map);
    all['$seat'] = mine;
    var again = d == 6 || to == kHome;
    s['hit'] = null;
    final at = trackAt(c, to);
    if (at != null && !kSafe.contains(at)) {
      for (var o = 0; o < (s['n'] as int); o++) {
        if (o == seat || !inGame(s, o) || (s['team'] == true && o % 2 == seat % 2)) continue;
        final t = ints(all['$o']);
        final there = [for (var j = 0; j < 4; j++) if (trackAt(col(s, o), t[j]) == at) j];
        if (there.length != 1) continue; // two together are a wall: they stay
        t[there.first] = -1;
        all['$o'] = t;
        again = true;
        s['hit'] = {'seat': o, 'k': there.first, 'by': seat};
      }
    }
    s['pos'] = all;
    s['last'] = {'seat': seat, 'k': k, 'd': d};
    s['rolled'] = false;
    bump(s);
    final won = _done(s, seat) && (s['team'] != true || _done(s, (seat + 2) % 4) || !inGame(s, (seat + 2) % 4));
    if (won) {
      finish(s, standing(s)..remove(seat)..insert(0, seat));
      return true;
    }
    if (again && !_done(s, seat)) return true;
    _pass(s);
    return true;
  }

  @override
  J? bot(J s, int seat, Random r) {
    if (s['rolled'] != true) return {'t': 'roll'};
    final can = movable(s, seat);
    if (can.isEmpty) return null;
    final c = col(s, seat), mine = pos(s, seat), d = s['dice'] as int;
    bool danger(int p) {
      final at = trackAt(c, p);
      if (at == null || kSafe.contains(at)) return false;
      for (var o = 0; o < (s['n'] as int); o++) {
        if (o == seat || !inGame(s, o) || (s['team'] == true && o % 2 == seat % 2)) continue;
        for (final q in pos(s, o)) {
          final from = trackAt(col(s, o), q);
          if (from != null && (at - from) % 52 >= 1 && (at - from) % 52 <= 6) return true;
        }
      }
      return false;
    }

    var best = can.first;
    var bs = -1e9;
    for (final k in can) {
      final to = target(mine[k], d)!;
      var v = r.nextDouble() * 6 + to * 0.12;
      final at = trackAt(c, to);
      if (at != null && !kSafe.contains(at)) {
        for (var o = 0; o < (s['n'] as int); o++) {
          if (o == seat || !inGame(s, o) || (s['team'] == true && o % 2 == seat % 2)) continue;
          final there = pos(s, o).where((q) => trackAt(col(s, o), q) == at);
          if (there.length == 1) v += 45 + there.first * 0.5;
        }
      }
      if (to == kHome) v += 38;
      if (mine[k] < 0) v += 28;
      if (at != null && kSafe.contains(at)) v += 12;
      if (to > 50 && mine[k] <= 50) v += 16;
      if (danger(mine[k])) v += 14;
      if (danger(to)) v -= 14;
      if (v > bs) {
        bs = v;
        best = k;
      }
    }
    return {'t': 'move', 'k': best};
  }
}

// ------------------------------------------------------------------ Snakes & Ladders
const kLadders = {3: 21, 8: 30, 28: 54, 36: 57, 46: 76, 51: 72, 61: 82, 70: 90};
const kSnakes = {25: 5, 34: 11, 47: 19, 65: 42, 78: 40, 87: 63, 93: 68, 98: 59};

/// centre of square 1..100 on a 10 x 10 board (0..10 units, 1 is bottom left, the rows turn round)
Point<double> snakeCell(int q) {
  if (q <= 0) return const Point(-0.35, 9.5);
  final row = (q - 1) ~/ 10, i = (q - 1) % 10;
  return Point((row.isEven ? i : 9 - i) + 0.5, 9.5 - row);
}

class SnakeRules extends Rules {
  const SnakeRules();
  @override
  String get key => 'snakes';

  @override
  J start(int n, {String mode = '', int bet = 0, required Random r}) => {
        ...base(n),
        'cols': n == 2 ? [0, 2] : [for (var i = 0; i < n; i++) i],
        'at': [for (var i = 0; i < n; i++) 0],
        'dice': 0,
        'turn': r.nextInt(n),
      };

  @override
  List<int> standing(J s) {
    final at = ints(s['at']);
    final inn = [for (var i = 0; i < (s['n'] as int); i++) if (inGame(s, i)) i]..sort((a, b) => at[b].compareTo(at[a]));
    return [...inn, ...ints(s['out']).reversed];
  }

  @override
  bool act(J s, int seat, J a, Random r) {
    if (s['over'] == true || s['turn'] != seat || a['t'] != 'roll') return false;
    final d = 1 + r.nextInt(6);
    final at = ints(s['at']);
    final from = at[seat];
    final step = from + d <= 100 ? from + d : from;
    final to = kLadders[step] ?? kSnakes[step] ?? step;
    at[seat] = to;
    s['at'] = at;
    s['dice'] = d;
    s['by'] = seat;
    s['rolls'] = (s['rolls'] as int? ?? 0) + 1;
    s['last'] = {'seat': seat, 'from': from, 'step': step, 'to': to};
    bump(s);
    if (to == 100) {
      finish(s, standing(s)..remove(seat)..insert(0, seat));
      return true;
    }
    if (d != 6) s['turn'] = nextSeat(s, seat);
    return true;
  }

  @override
  J? bot(J s, int seat, Random r) => {'t': 'roll'};
}

// ------------------------------------------------------------------ Domino (draw game, double six)
class DominoRules extends Rules {
  const DominoRules();
  @override
  String get key => 'domino';

  static List<int> two(String s) => s.split('-').map(int.parse).toList();
  static List<String> hand(J s, int seat) => strs((s['hands'] as Map)['$seat']);
  static List<String> chain(J s) => strs(s['chain']);

  static bool fits(String t, List<String> ch, [String side = '']) {
    if (ch.isEmpty) return true;
    final v = two(t), l = two(ch.first)[0], r = two(ch.last)[1];
    if (side == 'l') return v.contains(l);
    if (side == 'r') return v.contains(r);
    return v.contains(l) || v.contains(r);
  }

  @override
  J start(int n, {String mode = '', int bet = 0, required Random r}) {
    final all = <String>[for (var a = 0; a <= 6; a++) for (var b = a; b <= 6; b++) '$a-$b']..shuffle(r);
    final hands = <String, dynamic>{};
    var first = 0, best = -1;
    for (var i = 0; i < n; i++) {
      final h = all.sublist(0, 7);
      all.removeRange(0, 7);
      hands['$i'] = h;
      for (final t in h) {
        final v = two(t);
        if (v[0] == v[1] && v[0] > best) {
          best = v[0];
          first = i;
        }
      }
    }
    return {...base(n), 'hands': hands, 'yard': all, 'chain': <String>[], 'pass': 0, 'turn': first};
  }

  static int dots(J s, int seat) => hand(s, seat).fold(0, (a, t) => a + two(t)[0] + two(t)[1]);

  @override
  List<int> standing(J s) {
    final inn = [for (var i = 0; i < (s['n'] as int); i++) if (inGame(s, i)) i]..sort((a, b) => dots(s, a).compareTo(dots(s, b)));
    return [...inn, ...ints(s['out']).reversed];
  }

  @override
  void onLeave(J s, int seat) {
    final h = Map<String, dynamic>.from(s['hands'] as Map);
    s['yard'] = [...strs(s['yard']), ...strs(h['$seat'])];
    h['$seat'] = <String>[];
    s['hands'] = h;
    s['pass'] = 0;
  }

  @override
  bool act(J s, int seat, J a, Random r) {
    if (s['over'] == true || s['turn'] != seat) return false;
    final hs = Map<String, dynamic>.from(s['hands'] as Map);
    final h = strs(hs['$seat']), ch = chain(s);
    if (a['t'] == 'draw') {
      if (h.any((t) => fits(t, ch))) return false;
      final y = strs(s['yard']);
      bump(s);
      if (y.isNotEmpty) {
        h.add(y.removeLast());
        hs['$seat'] = h;
        s['hands'] = hs;
        s['yard'] = y;
        s['last'] = {'seat': seat, 'draw': true};
        return true;
      }
      s['pass'] = (s['pass'] as int) + 1;
      s['last'] = {'seat': seat, 'pass': true};
      if (s['pass'] >= (s['n'] as int) - ints(s['out']).length) {
        finish(s, standing(s)); // blocked: the fewest dots win
        return true;
      }
      s['turn'] = nextSeat(s, seat);
      return true;
    }
    if (a['t'] != 'play') return false;
    final t = '${a['x']}';
    if (!h.contains(t) || !fits(t, ch)) return false;
    final v = two(t);
    if (ch.isEmpty) {
      ch.add(t);
    } else {
      var side = '${a['side'] ?? ''}';
      if (side.isEmpty || !fits(t, ch, side)) side = fits(t, ch, 'r') ? 'r' : 'l';
      if (side == 'r') {
        final e = two(ch.last)[1];
        ch.add(v[0] == e ? '${v[0]}-${v[1]}' : '${v[1]}-${v[0]}');
      } else {
        final e = two(ch.first)[0];
        ch.insert(0, v[1] == e ? '${v[0]}-${v[1]}' : '${v[1]}-${v[0]}');
      }
    }
    h.remove(t);
    hs['$seat'] = h;
    s['hands'] = hs;
    s['chain'] = ch;
    s['pass'] = 0;
    s['last'] = {'seat': seat, 'x': t};
    bump(s);
    if (h.isEmpty) {
      finish(s, standing(s)..remove(seat)..insert(0, seat));
      return true;
    }
    s['turn'] = nextSeat(s, seat);
    return true;
  }

  @override
  J? bot(J s, int seat, Random r) {
    final ch = chain(s);
    final can = hand(s, seat).where((t) => fits(t, ch)).toList();
    if (can.isEmpty) return {'t': 'draw'};
    can.sort((a, b) {
      int v(String t) => two(t)[0] + two(t)[1] + (two(t)[0] == two(t)[1] ? 4 : 0);
      return v(b).compareTo(v(a));
    });
    return {'t': 'play', 'x': can.first};
  }
}

// ------------------------------------------------------------------ Teen Patti (one deal, coins only)
/// cards: 0..51, value = c % 13 (0 = two ... 12 = ace), suit = c ~/ 13
int pattiPower(List<int> cards) {
  final v = cards.map((c) => c % 13).toList()..sort((a, b) => b.compareTo(a));
  final flush = cards.every((c) => c ~/ 13 == cards.first ~/ 13);
  // A-K-Q is the best run, A-2-3 the second
  int run() {
    if (v[0] == 12 && v[1] == 11 && v[2] == 10) return 14;
    if (v[0] == 12 && v[1] == 1 && v[2] == 0) return 13;
    if (v[0] == v[1] + 1 && v[1] == v[2] + 1) return v[0];
    return -1;
  }

  int pack(int kind, int a, [int b = 0, int c = 0]) => kind * 100000 + a * 400 + b * 20 + c;
  if (v[0] == v[1] && v[1] == v[2]) return pack(6, v[0]);
  final q = run();
  if (q >= 0) return pack(flush ? 5 : 4, q);
  if (flush) return pack(3, v[0], v[1], v[2]);
  if (v[0] == v[1]) return pack(2, v[0], v[2]);
  if (v[1] == v[2]) return pack(2, v[1], v[0]);
  return pack(1, v[0], v[1], v[2]);
}

const kPattiNames = ['', 'High card', 'Pair', 'Colour', 'Sequence', 'Pure sequence', 'Trail'];
String pattiName(List<int> c) => kPattiNames[pattiPower(c) ~/ 100000];

class PattiRules extends Rules {
  const PattiRules();
  @override
  String get key => 'patti';

  /// everybody sits down with the bet as his chips; boot = a fiftieth of it
  @override
  J start(int n, {String mode = '', int bet = 0, required Random r}) {
    final deck = [for (var i = 0; i < 52; i++) i]..shuffle(r);
    final chips = bet > 0 ? bet : 1000;
    final boot = max(1, chips ~/ 50);
    return {
      ...base(n),
      'cards': {for (var i = 0; i < n; i++) '$i': deck.sublist(i * 3, i * 3 + 3)},
      'chips': [for (var i = 0; i < n; i++) chips - boot],
      'seen': [for (var i = 0; i < n; i++) false],
      'fold': <int>[],
      'stake': boot,
      'boot': boot,
      'pot': boot * n,
      'turn': r.nextInt(n),
      'moves': 0,
    };
  }

  static List<int> cards(J s, int seat) => ints((s['cards'] as Map)['$seat']);
  static bool seen(J s, int seat) => ((s['seen'] as List)[seat]) == true;
  bool live(J s, int seat) => inGame(s, seat) && !ints(s['fold']).contains(seat);
  List<int> alive(J s) => [for (var i = 0; i < (s['n'] as int); i++) if (live(s, i)) i];
  static int need(J s, int seat, {bool raise = false}) => (s['stake'] as int) * (seen(s, seat) ? 2 : 1) * (raise ? 2 : 1);

  @override
  int nextSeat(J s, int from) {
    final n = s['n'] as int;
    for (var i = 1; i <= n; i++) {
      final k = (from + i) % n;
      if (live(s, k)) return k;
    }
    return from;
  }

  @override
  void onLeave(J s, int seat) {}

  @override
  void leave(J s, int seat) {
    if (s['over'] == true || !inGame(s, seat)) return;
    s['out'] = [...ints(s['out']), seat];
    bump(s);
    final a = alive(s);
    if (a.length <= 1) {
      if (a.isEmpty) {
        finish(s, standing(s));
      } else {
        _win(s, a.first, false);
      }
      return;
    }
    if (s['turn'] == seat) s['turn'] = nextSeat(s, seat);
  }

  void _win(J s, int seat, bool shown) {
    final chips = ints(s['chips']);
    chips[seat] += s['pot'] as int;
    s['chips'] = chips;
    s['shown'] = shown;
    finish(s, [seat, for (var i = 0; i < (s['n'] as int); i++) if (i != seat) i]);
  }

  void _showdown(J s) {
    final a = alive(s)..sort((x, y) => pattiPower(cards(s, y)).compareTo(pattiPower(cards(s, x))));
    _win(s, a.first, true);
  }

  @override
  bool act(J s, int seat, J a, Random r) {
    if (s['over'] == true || !live(s, seat)) return false;
    if (a['t'] == 'see') {
      // looking at the own cards is always possible
      final l = [...(s['seen'] as List)];
      if (l[seat] == true) return false;
      l[seat] = true;
      s['seen'] = l;
      bump(s);
      return true;
    }
    if (s['turn'] != seat) return false;
    if (a['t'] == 'pack') {
      s['fold'] = [...ints(s['fold']), seat];
      s['last'] = {'seat': seat, 't': 'pack'};
      bump(s);
      final l = alive(s);
      if (l.length == 1) {
        _win(s, l.first, false);
      } else {
        s['turn'] = nextSeat(s, seat);
      }
      return true;
    }
    final chips = ints(s['chips']);
    final raise = a['t'] == 'raise';
    if (a['t'] != 'call' && !raise && a['t'] != 'show') return false;
    if (a['t'] == 'show' && alive(s).length != 2) return false;
    final pay = need(s, seat, raise: raise);
    if (raise && (chips[seat] < pay || (s['stake'] as int) >= (s['boot'] as int) * 16)) return false;
    final put = min(pay, chips[seat]);
    chips[seat] -= put;
    s['chips'] = chips;
    s['pot'] = (s['pot'] as int) + put;
    if (raise) s['stake'] = (s['stake'] as int) * 2;
    s['last'] = {'seat': seat, 't': a['t'], 'x': put};
    s['moves'] = (s['moves'] as int) + 1;
    bump(s);
    // a show, or nobody can go on (chips gone / a very long deal): all cards on the table
    if (a['t'] == 'show' || put < pay || chips[seat] == 0 || (s['moves'] as int) >= (s['n'] as int) * 14) {
      _showdown(s);
      return true;
    }
    s['turn'] = nextSeat(s, seat);
    return true;
  }

  @override
  List<int> pays(J s, int bet) => [for (var i = 0; i < (s['n'] as int); i++) ints(s['chips'])[i]];

  @override
  J? bot(J s, int seat, Random r) {
    final moves = s['moves'] as int, n = s['n'] as int;
    if (!seen(s, seat) && (moves >= n * 2 || r.nextDouble() < 0.3)) return {'t': 'see'};
    if (!seen(s, seat)) return {'t': r.nextDouble() < 0.2 && canRaise(s, seat) ? 'raise' : 'call'};
    final p = pattiPower(cards(s, seat)) ~/ 100000;
    final two = alive(s).length == 2;
    if (p == 1 && r.nextDouble() < 0.55) return {'t': 'pack'};
    if (p == 2 && r.nextDouble() < 0.1) return {'t': 'pack'};
    if (two && (p <= 2 || moves > n * 5)) return {'t': 'show'};
    if (p >= 4 && canRaise(s, seat) && r.nextDouble() < 0.5) return {'t': 'raise'};
    return {'t': 'call'};
  }

  static bool canRaise(J s, int seat) => ints(s['chips'])[seat] >= need(s, seat, raise: true) && (s['stake'] as int) < (s['boot'] as int) * 16;
}

// ------------------------------------------------------------------ Carrom (white against black)
const kCarBase = [0.883, 0.107]; // seat 0 shoots from the bottom line, seat 1 from the top line
const kCarMin = 0.175, kCarMax = 0.825;
const kCarCoin = 0.031, kCarStriker = 0.042, kCarSpeed = 3.2;
const _holes = [Point(0.045, 0.045), Point(0.955, 0.045), Point(0.045, 0.955), Point(0.955, 0.955)];

class CarromRules extends Rules {
  const CarromRules();
  @override
  String get key => 'carrom';

  static List<Piece> coins(dynamic v) => ((v as List?) ?? const [])
      .map((e) => Piece(((e as Map)['x'] as num).toDouble(), (e['y'] as num).toDouble(), (e['c'] as num).toInt()))
      .toList();

  static List<Map<String, dynamic>> _maps(List<Piece> l) => [for (final c in l) c.toMap()];

  @override
  J start(int n, {String mode = '', int bet = 0, required Random r}) {
    final out = <Piece>[Piece(0.5, 0.5, 2)];
    const d = kCarCoin * 2.05;
    for (var i = 0; i < 6; i++) {
      out.add(Piece(0.5 + cos(i * pi / 3) * d, 0.5 + sin(i * pi / 3) * d, i % 2));
    }
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 + pi / 12;
      out.add(Piece(0.5 + cos(a) * d * 1.95, 0.5 + sin(a) * d * 1.95, (i + 1) % 2));
    }
    return {...base(2), 'coins': _maps(out), 'score': [0, 0], 'queen': -1, 'wait': -1, 'shots': 0};
  }

  static bool free(List<Piece> cs, double x, double y) =>
      cs.every((c) => sqrt(pow(c.x - x, 2) + pow(c.y - y, 2)) > kCarCoin + kCarStriker + 0.002);

  static Piece _spot(List<Piece> cs, int colour) {
    for (var ring = 0; ring < 6; ring++) {
      for (var k = 0; k < 12; k++) {
        final x = 0.5 + cos(k * pi / 6) * ring * kCarCoin * 2.1, y = 0.5 + sin(k * pi / 6) * ring * kCarCoin * 2.1;
        if (cs.every((c) => sqrt(pow(c.x - x, 2) + pow(c.y - y, 2)) > kCarCoin * 2.05)) return Piece(x, y, colour);
        if (ring == 0) break;
      }
    }
    return Piece(0.5, 0.5, colour);
  }

  @override
  List<int> standing(J s) {
    final sc = ints(s['score']);
    final inn = [for (var i = 0; i < 2; i++) if (inGame(s, i)) i]..sort((a, b) => sc[b].compareTo(sc[a]));
    return [...inn, ...ints(s['out']).reversed];
  }

  @override
  bool act(J s, int seat, J a, Random r) {
    if (s['over'] == true || s['turn'] != seat || a['t'] != 'shot') return false;
    double g(String k) => (a[k] as num).toDouble();
    final cs = coins(s['coins']);
    final sx = g('sx').clamp(kCarMin, kCarMax).toDouble(), sy = kCarBase[seat];
    if (!free(cs, sx, sy)) return false;
    var vx = g('vx'), vy = g('vy');
    final sp = sqrt(vx * vx + vy * vy);
    if (sp > kCarSpeed) {
      vx *= kCarSpeed / sp;
      vy *= kCarSpeed / sp;
    }
    final res = simulate(cs, sx, sy, vx, vy);
    final left = [...res.left];
    final score = ints(s['score']);
    final other = 1 - seat;
    final mine = res.pocketed.where((c) => c == seat).length, theirs = res.pocketed.where((c) => c == other).length;
    final queen = res.pocketed.contains(2), foul = res.pocketed.contains(3);
    score[seat] += mine;
    score[other] += theirs;
    var again = mine > 0;
    if (queen) {
      if (mine > 0) {
        s['queen'] = seat;
      } else {
        s['wait'] = seat;
        again = true;
      }
    } else if (s['wait'] == seat) {
      s['wait'] = -1;
      if (mine > 0) {
        s['queen'] = seat;
      } else {
        left.add(_spot(left, 2));
      }
    }
    if (foul) {
      again = false;
      if (score[seat] > 0) {
        score[seat]--;
        left.add(_spot(left, seat));
      }
      if (s['wait'] == seat) {
        s['wait'] = -1;
        left.add(_spot(left, 2));
      }
    }
    s['before'] = _maps(cs);
    s['coins'] = _maps(left);
    s['shot'] = {'sx': sx, 'sy': sy, 'vx': vx, 'vy': vy};
    s['shots'] = (s['shots'] as int) + 1;
    s['score'] = score;
    s['last'] = {'seat': seat, 'mine': mine, 'theirs': theirs, 'queen': queen, 'foul': foul};
    bump(s);
    final my = left.where((c) => c.c == seat).length, his = left.where((c) => c.c == other).length;
    if (my == 0 || his == 0) {
      final w = my == 0 ? seat : other;
      finish(s, [w, 1 - w]);
      return true;
    }
    if ((s['shots'] as int) >= 120) {
      finish(s, standing(s)); // a game never goes on for ever
      return true;
    }
    if (!again) s['turn'] = nextSeat(s, seat);
    return true;
  }

  /// looks at straight shots of the own coins (and the queen) into the pockets, tries the best few and misses a little
  @override
  J? bot(J s, int seat, Random r) {
    final cs = coins(s['coins']);
    final sy = kCarBase[seat];
    final list = <(double, double, double, double)>[]; // score, sx, vx, vy
    for (final c in cs) {
      if (c.c != seat && c.c != 2) continue;
      for (final h in _holes) {
        final dx = h.x - c.x, dy = h.y - c.y, d = sqrt(dx * dx + dy * dy);
        if (d < 0.01) continue;
        final gx = c.x - dx / d * (kCarCoin + kCarStriker), gy = c.y - dy / d * (kCarCoin + kCarStriker);
        for (var k = 0; k < 5; k++) {
          final sx = kCarMin + (kCarMax - kCarMin) * k / 4;
          if (!free(cs, sx, sy)) continue;
          final ax = gx - sx, ay = gy - sy, al = sqrt(ax * ax + ay * ay);
          if (al < 0.02) continue;
          final cut = (ax * dx + ay * dy) / (al * d);
          if (cut < 0.35) continue;
          final p = min(kCarSpeed, 0.75 + (al + d / cut) * 1.05);
          list.add((cut * 2 - d - al * 0.4, sx, ax / al * p, ay / al * p));
        }
      }
    }
    list.sort((a, b) => b.$1.compareTo(a.$1));
    (double, double, double)? best;
    var bs = -99;
    for (final t in list.take(9)) {
      final res = simulate(cs, t.$2, sy, t.$3, t.$4);
      final v = res.pocketed.fold<int>(0, (a, c) => a + (c == 3 ? -6 : c == seat ? 4 : c == 2 ? 3 : -3));
      if (v > bs) {
        bs = v;
        best = (t.$2, t.$3, t.$4);
      }
    }
    if (best == null) {
      var sx = 0.5;
      for (var k = 0; k < 20 && !free(cs, sx, sy); k++) {
        sx = kCarMin + (kCarMax - kCarMin) * r.nextDouble();
      }
      final t = cs.isEmpty ? Piece(0.5, 0.5, 0) : cs[r.nextInt(cs.length)];
      final ax = t.x - sx, ay = t.y - sy, al = max(0.05, sqrt(ax * ax + ay * ay));
      best = (sx, ax / al * 2.2, ay / al * 2.2);
    }
    final miss = (r.nextDouble() - 0.5) * 0.055;
    final vx = best.$2 * cos(miss) - best.$3 * sin(miss), vy = best.$2 * sin(miss) + best.$3 * cos(miss);
    return {'t': 'shot', 'sx': best.$1, 'vx': vx, 'vy': vy};
  }
}
