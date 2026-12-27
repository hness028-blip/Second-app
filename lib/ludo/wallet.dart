// AFFI Ludo: my coins, level, wins, things I own. Coins have no value: they are only for tables. Diamonds = Me.gold.
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue, SetOptions;

import '../cloud.dart';
import '../guard.dart' show Guard;
import '../ledger.dart' show Ledger;
import '../state.dart';
import 'skins.dart';

const kLevelNames = ['Trainee', 'Rookie', 'Player', 'Skilled', 'Pro', 'Expert', 'Master', 'Grand Master', 'Legend', 'Badshah'];

/// week from Monday to Sunday, Pakistan time, the same on every phone
DateTime pkClock() => DateTime.now().add(Guard.skew).toUtc().add(const Duration(hours: 5));
DateTime weekStart([int back = 0]) {
  final d = pkClock().subtract(Duration(days: 7 * back));
  final m = DateTime.utc(d.year, d.month, d.day).subtract(Duration(days: d.weekday - 1));
  return m;
}

String weekKey([int back = 0]) {
  final m = weekStart(back);
  return '${m.year}${'${m.month}'.padLeft(2, '0')}${'${m.day}'.padLeft(2, '0')}';
}

Duration weekLeft() => weekStart().add(const Duration(days: 7)).difference(pkClock());
String leftText(Duration d) => d.inDays > 0 ? '${d.inDays}d ${d.inHours % 24}h' : '${d.inHours}h ${d.inMinutes % 60}m';
int weekNo() => weekStart().difference(DateTime.utc(2024)).inDays ~/ 7;

class LM {
  static Map<String, dynamic> get m => Me.lg;
  static int _i(String k) => ((m[k] as num?) ?? 0).toInt();
  static int get coins => _i('c');
  static int get xp => _i('xp');
  static int get stones => _i('st');
  static int get diamonds => Me.gold;
  static int stat(String k) => _i(k);
  static void add(String k, int n) => m[k] = max(0, _i(k) + n);

  static int levelFor(int x) {
    var l = 1;
    while (l < 100 && 25 * (l + 1) * l <= x) {
      l++;
    }
    return l;
  }

  static int get level => levelFor(xp);
  static double get levelPart {
    final l = level;
    final a = 25 * l * (l - 1), b = 25 * (l + 1) * l;
    return ((xp - a) / (b - a)).clamp(0.0, 1.0);
  }

  static String get title => kLevelNames[((level - 1) ~/ 5).clamp(0, kLevelNames.length - 1)];

  /// first time on this ID: coins to play with
  static void begin() {
    if (m['v'] != null) return;
    m['v'] = 1;
    m['c'] = 5000;
    Me.save();
  }

  static bool opt(String k) => m['o_$k'] != false;
  static void setOpt(String k, bool v) {
    m['o_$k'] = v;
    Me.save();
  }

  // ---- things I own and wear
  static List<String> get own => ((m['own'] as List?) ?? const []).map((e) => '$e').toList();
  static bool has(String shelf, String id) =>
      (shelf != 'crown' && kShelves[shelf]!.first.id == id) || own.contains(id) || (kVipOnly.contains(id) && Me.vipNow >= kVipNeed) ||
      (Me.isOwner && kShelves[shelf]!.any((x) => x.id == id)); // the owner has everything for free
  static String worn(String shelf) {
    final v = '${m['w_$shelf'] ?? ''}';
    if (shelf == 'crown') return v.isNotEmpty && has(shelf, v) ? v : '';
    return v.isNotEmpty && has(shelf, v) ? v : kShelves[shelf]!.first.id;
  }

  static Skin1 skin(String shelf) => skinOf(shelf, worn(shelf));
  static void wear(String shelf, String id) {
    m['w_$shelf'] = id;
    Me.save();
  }

  static void give(String id) {
    if (!own.contains(id)) m['own'] = [...own, id];
  }

  /// '' = bought, else why not
  static String buy(String shelf, Skin1 s) {
    if (has(shelf, s.id)) return 'You have it already';
    if (s.kind == 'event') return 'Opens only in its event';
    if (kVipOnly.contains(s.id)) return 'Only for VIP $kVipNeed and up';
    final cost = priceOf(s);
    if (Me.gold < cost) return 'Not enough diamonds';
    Me.gold -= cost;
    give(s.id);
    m['w_$shelf'] = s.id;
    Me.save();
    Ledger.log('Store', 'Bought ${kShelfNames[shelf]} "${s.name}"', coins: -cost);
    return '';
  }

  // ---- dice pieces: the more pieces I have, the fewer diamonds it costs
  static int piecesNeed(Skin1 s) => s.kind == 'craft' ? 12 : 6;
  static int pieces(String id) => (((m['pc'] as Map?)?[id] as num?) ?? 0).toInt();
  static int priceOf(Skin1 s) {
    if (s.price == 0 || !kDice.contains(s)) return s.price;
    final n = piecesNeed(s);
    return (s.price * (n - pieces(s.id).clamp(0, n)) / n).ceil();
  }

  static void addPiece(String id, [int n = 1]) {
    final p = Map<String, dynamic>.from((m['pc'] as Map?) ?? {});
    p[id] = pieces(id) + n;
    m['pc'] = p;
    final s = diceOf(id);
    if (pieces(id) >= piecesNeed(s)) give(id);
  }

  /// a free chest (kills, daily): coins and pieces of dice I don't have yet
  static (int, List<Skin1>) openChest(Random r, {int n = 3}) {
    final open = kDice.where((d) => d.kind != 'event' && d.price > 0 && !kVipOnly.contains(d.id) && !own.contains(d.id)).toList();
    final got = <Skin1>[];
    for (var i = 0; i < n && open.isNotEmpty; i++) {
      final basic = open.where((d) => d.kind == 'basic').toList();
      final from = basic.isNotEmpty && r.nextInt(10) < 7 ? basic : open;
      final d = from[r.nextInt(from.length)];
      got.add(d);
      addPiece(d.id);
    }
    final c = 300 + r.nextInt(8) * 100;
    add('c', c);
    Me.save();
    return (c, got);
  }

  static const kChestKills = 15;

  // ---- free coins
  static String get _today {
    final d = pkClock();
    return '${d.year}-${d.month}-${d.day}';
  }

  static bool get dailyOpen => m['day'] != _today;
  static int get dailyRow => _i('row');
  static int takeDaily() {
    if (!dailyOpen) return 0;
    final y = pkClock().subtract(const Duration(days: 1));
    final kept = m['day'] == '${y.year}-${y.month}-${y.day}';
    m['row'] = kept ? min(7, dailyRow + 1) : 1;
    m['day'] = _today;
    final c = 1000 + 500 * dailyRow;
    add('c', c);
    Me.save();
    return c;
  }

  /// out of coins: 1,000 for free, every 20 minutes
  static int helpWait() => max(0, _i('help') + 1200 - pkClock().millisecondsSinceEpoch ~/ 1000);
  static bool takeHelp() {
    if (coins >= 500 || helpWait() > 0) return false;
    m['help'] = pkClock().millisecondsSinceEpoch ~/ 1000;
    add('c', 1000);
    Me.save();
    return true;
  }

  // ---- a game is over: [pay] coins back, points for level, league, club, event stones
  static void result({required String game, required bool won, required int pay, required int bet, required int kills, required int seats, required String mode, required bool online}) {
    add('g', 1);
    add('c', pay);
    add('kills', kills);
    add('kc', kills);
    if (won) {
      add('w', 1);
      add(mode == 'team' ? 'wt' : mode == 'friends' ? 'wp' : seats == 2 ? 'w2' : 'w4', 1);
      add('streak', 1);
      if (_i('streak') > _i('best')) m['best'] = _i('streak');
    } else {
      m['streak'] = 0;
    }
    add('xp', (won ? 40 : 15) ~/ (online ? 1 : 2));
    if (level >= 5) add('st', (won ? 150 : 60) ~/ (online ? 1 : 3));
    if (pay > _i('big')) m['big'] = pay;
    if (online) {
      final int p = won ? 10 + min<int>(20, bet ~/ 1000) : 2;
      _week(p);
    }
    Me.save();
  }

  static int get weekPoints => m['wk'] == weekKey() ? _i('pts') : 0;
  static void _week(int p) {
    if (m['wk'] != weekKey()) {
      m['wk'] = weekKey();
      m['pts'] = 0;
    }
    add('pts', p);
    final u = Cloud.user?.uid ?? '';
    if (u.isEmpty) return;
    final db = Cloud.db;
    db.collection('league_${weekKey()}').doc(u).set({
      'wk': weekKey(), 'uid': u, 'sid': Me.shownId, 'name': Me.name, 'pic': Me.pic, 'crn': worn('crown'), 'lv': level, 'pts': weekPoints, //
    }).catchError((_) {});
    final c = '${m['club'] ?? ''}';
    if (c.isEmpty) return;
    db.collection('clubweek_${weekKey()}').doc(c).set({'wk': weekKey(), 'club': c, 'pts': FieldValue.increment(p)}, SetOptions(merge: true)).catchError((_) {});
    final wk = m['cwk'] == '${weekKey()}|$c' ? _i('cpts') + p : p;
    m['cwk'] = '${weekKey()}|$c';
    m['cpts'] = wk;
    db.collection('clubs').doc(c).collection('m').doc(u).set({'name': Me.name, 'sid': Me.shownId, 'pic': Me.pic, 'crn': worn('crown'), 'lv': level, 'wk': weekKey(), 'pts': wk}, SetOptions(merge: true)).catchError((_) {});
  }
}

/// weekly prizes in diamonds, place 1, 2, 3, 4-10
const kClubPrize = [1000, 600, 400, 150]; // every member of the club who played that week
const kLeaguePrize = [1500, 900, 600, 200];
int prizeAt(List<int> l, int place) => place < 0 ? 0 : place < 3 ? l[place] : place < 10 ? l[3] : 0;
