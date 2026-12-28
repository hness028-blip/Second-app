// AFFI Ludo: my coins, level, wins, things I own. Coins have no value: they are only for tables. Diamonds = Me.gold.
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue, SetOptions;

import '../cloud.dart';
import '../guard.dart' show Guard;
import '../ledger.dart' show Ledger;
import '../ownerplus.dart' show AppCfg;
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
      (shelf != 'crown' && kShelves[shelf]!.first.id == id) || own.contains(id) || given(id) || (openLevel(shelf, id) > 0 && level >= openLevel(shelf, id)) || (kVipOnly.contains(id) && Me.vipNow >= kVipNeed) ||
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
    if (shelf == 'dice') return 'Opens with boxes from playing';
    if (kVipOnly.contains(s.id)) return 'Only for VIP $kVipNeed and up';
    final cost = s.price;
    if (Me.gold < cost) return 'Not enough diamonds';
    Me.gold -= cost;
    give(s.id);
    m['w_$shelf'] = s.id;
    Me.save();
    Ledger.log('Store', 'Bought ${kShelfNames[shelf]} "${s.name}"', coins: -cost);
    return '';
  }

  // ---- things the owner gave me: id -> until when (0 = for ever)
  static bool given(String id) {
    final t = (m['gv'] as Map?)?[id];
    if (t is! num) return false;
    return t == 0 || t > DateTime.now().add(Guard.skew).millisecondsSinceEpoch;
  }

  /// the owner's list (he writes it from his phone): new things for my ID. Returns what to show me: (shelf, id, his words)
  static List<(String, String, String)> takeGifts() {
    final l = AppCfg.c['lgive'];
    if (l is! List) return const [];
    final done = ((m['gdone'] as List?) ?? const []).map((e) => '$e').toList();
    final out = <(String, String, String)>[];
    final g = Map<String, dynamic>.from((m['gv'] as Map?) ?? {});
    var change = false;
    for (final x in l) {
      if (x is! Map || '${x['to']}' != '${Me.shownId}' || done.contains('${x['k']}')) continue;
      final shelf = '${x['s']}', id = '${x['i']}';
      done.add('${x['k']}');
      change = true;
      if (!kShelves.containsKey(shelf) || !kShelves[shelf]!.any((e) => e.id == id)) continue;
      if (x['back'] == true) {
        g.remove(id);
        m['own'] = own.where((e) => e != id).toList();
      } else {
        g[id] = (x['t'] as num?)?.toInt() ?? 0;
        out.add((shelf, id, '${x['w'] ?? ''}'));
      }
    }
    if (change) {
      m['gv'] = g;
      m['gdone'] = done.length > 200 ? done.sublist(done.length - 200) : done;
      Me.save();
    }
    return out;
  }

  // ---- dice from boxes: kills fill the box, every box brings one side of the dice whose turn it is, 6 sides = the dice
  static const kFaces = 6;
  static int faces(String id) => own.contains(id) ? kFaces : (((m['fc'] as Map?)?[id] as num?) ?? 0).toInt();

  /// first all of Basic, one after the other, then Craft
  static Skin1? get nextDice {
    for (final d in kDice) {
      if (d.id != 'd0' && d.kind != 'event' && !own.contains(d.id)) return d;
    }
    return null;
  }

  /// how many dice of this shelf are still to finish before the turn of [s] comes (0 = now)
  static int before(Skin1 s) {
    var n = 0;
    for (final d in kDice) {
      if (d.id == s.id) return n;
      if (d.id != 'd0' && d.kind != 'event' && !own.contains(d.id)) n++;
    }
    return n;
  }

  /// tokens to kill for the next box: 5 for the very first dice, 10 in Basic, 20 in Craft (owner 27 Dec)
  static int get boxNeed {
    final d = nextDice;
    return d == null || d.kind == 'craft' ? 20 : d.id == kDice[1].id ? 5 : 10;
  }

  static bool get boxReady => _i('kc') >= boxNeed;

  /// opens the box: coins, the dice (null = I have them all), its sides now, free diamonds when it is complete
  static (int, Skin1?, int, int) openBox(Random r) {
    final need = boxNeed, d = nextDice, c = 300 + r.nextInt(8) * 100;
    m['kc'] = max(0, _i('kc') - need);
    add('c', c);
    var n = 0, gems = 0;
    if (d != null) {
      n = faces(d.id) + 1;
      final f = Map<String, dynamic>.from((m['fc'] as Map?) ?? {});
      if (n >= kFaces) {
        f.remove(d.id);
        give(d.id);
        gems = d.kind == 'craft' ? 150 : 50;
        Me.gold += gems;
        Ledger.log('Store', 'Dice ${d.name} complete', coins: gems);
      } else {
        f[d.id] = n;
      }
      m['fc'] = f;
    }
    Me.save();
    return (c, d, n, gems);
  }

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
