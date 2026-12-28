// AFFI Ludo: one table - on this phone only (computer, friends passing the phone) or live on the server.
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../cloud.dart';
import '../errlog.dart';
import '../guard.dart' show Guard;
import '../state.dart';
import 'rules.dart';
import 'skins.dart';
import 'wallet.dart';

/// what kind of table somebody wants
class Want {
  const Want({required this.game, required this.n, this.mode = '', this.bet = 0});
  final String game, mode;
  final int n, bet;
  String get key => '$game|$n|$mode|$bet';
}

const kGameNames = {'ludo': 'Ludo', 'snakes': 'Snakes & Ladders', 'domino': 'Domino', 'patti': 'Teen Patti', 'carrom': 'Carrom', 'pool': '8 Ball Pool'};
const kModeNames = {'': 'Classic', 'classic': 'Classic', 'quick': 'Quick', 'arrow': 'Quick Arrow', 'team': 'Team up'};
const kBets = [100, 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000];

Map<String, dynamic> meAtTable() => {
      'uid': Cloud.user?.uid ?? 'me',
      'sid': Me.shownId,
      'name': Me.name.isEmpty ? 'Me' : Me.name,
      'pic': Me.pic.length < 16000 ? Me.pic : '', // small ones only: it travels with every move
      'lv': LM.level,
      'c': LM.coins,
      'vip': Me.vipNow,
      'sv': Me.svipNow,
      'crn': LM.worn('crown'),
      'dice': LM.worn('dice'),
      'tok': LM.worn('token'),
      'str': LM.worn('striker'),
      'cue': LM.worn('cue'),
      'til': LM.worn('tile'),
      'bck': LM.worn('back'),
      'tb': {for (final k in kTableShelves) k: LM.worn(k)},
      if (Me.isOwner) 'own': true,
    };

const _botNames = ['Computer A', 'Computer B', 'Computer C', 'Computer D', 'Computer E'];
Map<String, dynamic> _bot(int i, Random r) => {
      'uid': 'bot$i', 'sid': '', 'name': _botNames[i % 5], 'pic': '', 'bot': true, 'lv': 1 + r.nextInt(20), 'crn': '', 'dice': kDice[r.nextInt(12)].id, //
      'tok': 't0', 'str': 'k${r.nextInt(4)}', 'cue': 'q${r.nextInt(4)}', 'til': 'o0', 'bck': 'r0',
    };

class LTable extends ChangeNotifier {
  LTable.local(this.want, {int people = 1})
      : ref = null,
        _people = people {
    final r = Random();
    seats = [
      for (var i = 0; i < want.n; i++)
        i == 0 ? meAtTable() : i < people ? {...meAtTable(), 'uid': 'p$i', 'name': 'Player ${i + 1}', 'pic': '', 'crn': ''} : _bot(i - people, r),
    ];
    s = rules.start(want.n, mode: want.mode, bet: want.bet, r: _r);
    st = 'play';
    _later();
  }

  LTable.live(this.want, DocumentReference<Map<String, dynamic>> this.ref) : _people = 1 {
    _sub = ref!.snapshots().listen(_onDoc, onError: (Object e) {
      err = 'No connection to the table';
      notifyListeners();
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _watch());
  }

  final Want want;
  final DocumentReference<Map<String, dynamic>>? ref;
  final int _people;
  final _r = Random.secure();
  StreamSubscription? _sub;
  Timer? _tick, _botT;
  Rules get rules => Rules.all[want.game]!;

  String st = 'wait'; // wait, play, done, gone
  Map<String, dynamic> s = {};
  List<Map<String, dynamic>> seats = [];
  Map<String, dynamic> says = {}; // seat -> {x, n}
  String err = '', host = '', code = '';
  bool closed = false, _busy = false;
  DateTime turnAt = DateTime.now();
  static const turnSecs = 20;

  bool get online => ref != null;
  String get myUid => Cloud.user?.uid ?? 'me';
  int get mySeat => online ? seats.indexWhere((p) => p['uid'] == myUid) : 0;
  int get turn => (s['turn'] as int?) ?? 0;
  bool isBot(int i) => i >= 0 && i < seats.length && seats[i]['bot'] == true;

  /// the seat that this phone may play for right now, or -1
  int get handSeat {
    if (st != 'play' || s['over'] == true) return -1;
    if (online) return mySeat == turn ? turn : -1;
    return turn < _people ? turn : -1;
  }

  static bool allTables = false; // only for the test pictures

  /// the table everybody sees: the owner's when he plays, else the best one that somebody at the table wears
  Skin1 skin(String shelf) {
    var best = -1;
    final l = kShelves[shelf]!;
    if (!online && !allTables) return l.first; // offline: one good table for everybody, the first one of online
    for (final p in seats) {
      if (p['bot'] == true) continue;
      final i = l.indexWhere((x) => x.id == '${(p['tb'] as Map?)?[shelf]}');
      if (p['own'] == true && i >= 0) return l[i];
      if (i > best) best = i;
    }
    return best < 0 ? LM.skin(shelf) : l[best];
  }

  bool get myTurn => handSeat >= 0;
  bool get passPhone => !online && _people > 1;
  int get left => max(0, turnSecs - DateTime.now().difference(turnAt).inSeconds);

  void _onDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data();
    if (m == null) {
      if (!d.metadata.isFromCache && st != 'done') {
        st = 'gone';
        notifyListeners();
      }
      return;
    }
    err = '';
    st = '${m['st'] ?? 'wait'}';
    host = '${m['host'] ?? ''}';
    code = '${m['code'] ?? ''}';
    seats = [for (final p in (m['seats'] as List?) ?? const []) Map<String, dynamic>.from(p as Map)];
    final n = Map<String, dynamic>.from((m['s'] as Map?) ?? {});
    if (n['seq'] != s['seq'] || s.isEmpty) turnAt = DateTime.now();
    s = n;
    says = Map<String, dynamic>.from((m['says'] as Map?) ?? {});
    notifyListeners();
    _later();
  }

  /// the first person who is still here plays for the computers
  bool get _iRunBots {
    if (!online) return true;
    for (var i = 0; i < seats.length; i++) {
      if (!isBot(i) && rules.inGame(s, i)) return i == mySeat;
    }
    return false;
  }

  void _later() {
    _botT?.cancel();
    if (closed || st != 'play' || s['over'] == true) return;
    if (!isBot(turn) || !_iRunBots) return;
    final slow = want.game == 'carrom' || want.game == 'pool';
    final ms = slow ? 3200 : want.game == 'patti' || want.game == 'domino' ? 1300 : (s['rolled'] == true ? 850 : 900);
    _botT = Timer(Duration(milliseconds: ms + _r.nextInt(500)), () => _play(turn, null));
  }

  /// somebody does not answer: after his time (and a little more for every seat, so that not all phones do it at once) the
  /// computer plays that turn for him
  void _watch() {
    if (closed || st != 'play' || s['over'] == true || !online || mySeat < 0) return;
    final late = DateTime.now().difference(turnAt).inSeconds - turnSecs;
    final wait = mySeat == turn ? 0 : 3 + ((mySeat - turn) % seats.length) * 2;
    if (late >= wait) _play(turn, null, idle: true);
  }

  Future<bool> act(Map<String, dynamic> a, {int? seat}) => _play(seat ?? handSeat, a);

  /// [a] null = the computer thinks for that seat
  Future<bool> _play(int seat, Map<String, dynamic>? a, {bool idle = false}) async {
    if (seat < 0 || closed || _busy) return false;
    if (!online) {
      final x = a ?? rules.bot(s, seat, _r);
      if (x == null || !rules.act(s, seat, x, _r)) return false;
      turnAt = DateTime.now();
      if (s['over'] == true) st = 'done';
      notifyListeners();
      _later();
      return true;
    }
    _busy = true;
    var ok = false;
    final seq = s['seq'];
    try {
      await FirebaseFirestore.instance.runTransaction((t) async {
        ok = false;
        final m = (await t.get(ref!)).data();
        if (m == null || m['st'] != 'play') return;
        final q = Map<String, dynamic>.from(m['s'] as Map);
        if (a == null && q['seq'] != seq) return; // somebody else was faster
        final x = a ?? rules.bot(q, seat, _r);
        if (x == null || !rules.act(q, seat, x, _r)) return;
        ok = true;
        if (idle) {
          final id = Map<String, dynamic>.from((m['idle'] as Map?) ?? {});
          id['$seat'] = ((id['$seat'] as num?) ?? 0).toInt() + 1;
          // asleep for four turns: he is out, the others go on
          if (id['$seat'] >= 4 && q['over'] != true) rules.leave(q, seat);
          t.update(ref!, {'idle': id});
        } else if (a != null && (m['idle'] as Map?)?['$seat'] != null) {
          t.update(ref!, {'idle.$seat': 0});
        }
        t.update(ref!, {'s': q, 'st': q['over'] == true ? 'done' : 'play', 'at': FieldValue.serverTimestamp()});
      }).timeout(const Duration(seconds: 12));
    } catch (e) {
      ErrLog.add('ludo table', '$e');
      err = 'Slow internet...';
      notifyListeners();
    } finally {
      _busy = false;
    }
    if (ok && !idle) turnAt = DateTime.now();
    return ok;
  }

  /// words or an emoji over my picture
  void say(String x) {
    final i = online ? mySeat : 0;
    if (i < 0) return;
    final v = {'x': x, 'n': DateTime.now().millisecondsSinceEpoch};
    if (!online) {
      says = {...says, '$i': v};
      notifyListeners();
      return;
    }
    ref!.update({'says.$i': v}).catchError((_) {});
  }

  /// friends' table: everybody is there (free seats go to the computer when [fill])
  Future<void> startNow({bool fill = false}) async {
    try {
      await FirebaseFirestore.instance.runTransaction((t) async {
        final m = (await t.get(ref!)).data();
        if (m == null || m['st'] != 'wait') return;
        final l = [for (final p in (m['seats'] as List?) ?? const []) Map<String, dynamic>.from(p as Map)];
        if (l.length < want.n) {
          if (!fill) return;
          while (l.length < want.n) {
            l.add(_bot(l.length - 1, _r));
          }
        }
        t.update(ref!, {'seats': l, 'st': 'play', 's': rules.start(want.n, mode: want.mode, bet: want.bet, r: _r), 'at': FieldValue.serverTimestamp()});
      }).timeout(const Duration(seconds: 12));
    } catch (e) {
      err = 'Could not start - try again';
      notifyListeners();
    }
  }

  Future<void> leave() async {
    if (closed) return;
    close();
    if (!online) return;
    try {
      await FirebaseFirestore.instance.runTransaction((t) async {
        final m = (await t.get(ref!)).data();
        if (m == null) return;
        final l = [for (final p in (m['seats'] as List?) ?? const []) Map<String, dynamic>.from(p as Map)];
        final i = l.indexWhere((p) => p['uid'] == myUid);
        if (i < 0) return;
        if (m['st'] == 'wait') {
          l.removeAt(i);
          if (l.isEmpty || m['host'] == myUid) {
            t.delete(ref!);
          } else {
            t.update(ref!, {'seats': l});
          }
        } else if (m['st'] == 'play') {
          final q = Map<String, dynamic>.from(m['s'] as Map);
          rules.leave(q, i);
          // only computers left: the game is over
          final people = [for (var k = 0; k < l.length; k++) if (l[k]['bot'] != true && rules.inGame(q, k)) k];
          if (people.isEmpty && q['over'] != true) rules.finish(q, rules.standing(q));
          t.update(ref!, {'s': q, 'st': q['over'] == true ? 'done' : 'play', 'at': FieldValue.serverTimestamp()});
        }
      }).timeout(const Duration(seconds: 10));
    } catch (_) {}
  }

  void close() {
    closed = true;
    _sub?.cancel();
    _tick?.cancel();
    _botT?.cancel();
  }

  @override
  void dispose() {
    close();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!closed) super.notifyListeners();
  }
}

class Tables {
  static CollectionReference<Map<String, dynamic>> get col => Cloud.db.collection('tables');

  static bool _fresh(Object? at) => at is Timestamp && DateTime.now().add(Guard.skew).difference(at.toDate()).inSeconds < 40;

  /// a free seat at a table of the same kind, or a new table
  static Future<DocumentReference<Map<String, dynamic>>> find(Want w) async {
    final me = Cloud.user!.uid;
    final q = await col.where('key', isEqualTo: w.key).where('st', isEqualTo: 'wait').limit(12).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 12));
    final l = q.docs.where((d) => _fresh(d.data()['at']) && d.data()['host'] != me && '${d.data()['code'] ?? ''}'.isEmpty).toList()..shuffle();
    for (final d in l) {
      if (await join(d.reference, w)) return d.reference;
    }
    final ref = col.doc();
    await ref.set({'key': w.key, 'game': w.game, 'n': w.n, 'mode': w.mode, 'bet': w.bet, 'st': 'wait', 'host': me, 'seats': [meAtTable()], 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 12));
    return ref;
  }

  static Future<bool> join(DocumentReference<Map<String, dynamic>> ref, Want w) async {
    final r = Random.secure();
    try {
      return await FirebaseFirestore.instance.runTransaction<bool>((t) async {
        final m = (await t.get(ref)).data();
        if (m == null || m['st'] != 'wait') return false;
        final l = [for (final p in (m['seats'] as List?) ?? const []) Map<String, dynamic>.from(p as Map)];
        if (l.any((p) => p['uid'] == Cloud.user!.uid)) return true;
        if (l.length >= w.n) return false;
        l.add(meAtTable());
        final full = l.length >= w.n && '${m['code'] ?? ''}'.isEmpty; // friends wait for the host
        t.update(ref, {
          'seats': l,
          if (full) 'st': 'play',
          if (full) 's': Rules.all[w.game]!.start(w.n, mode: w.mode, bet: w.bet, r: r),
          'at': FieldValue.serverTimestamp(),
        });
        return true;
      }).timeout(const Duration(seconds: 12));
    } catch (_) {
      return false;
    }
  }

  static Future<(DocumentReference<Map<String, dynamic>>, String)> friends(Want w) async {
    final r = Random.secure();
    for (var i = 0; i < 6; i++) {
      final code = '${100000 + r.nextInt(900000)}';
      final ref = col.doc('f$code');
      final old = (await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10))).data();
      if (old != null && old['at'] is Timestamp && DateTime.now().add(Guard.skew).difference((old['at'] as Timestamp).toDate()).inHours < 12) continue;
      await ref.set({'key': 'friends', 'code': code, 'game': w.game, 'n': w.n, 'mode': w.mode, 'bet': w.bet, 'st': 'wait', 'host': Cloud.user!.uid, 'seats': [meAtTable()], 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 12));
      return (ref, code);
    }
    throw Exception('Try again');
  }

  /// '' + table, or why not
  static Future<(String, Want?, DocumentReference<Map<String, dynamic>>?)> byCode(String code) async {
    final ref = col.doc('f${code.trim()}');
    try {
      final m = (await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 12))).data();
      if (m == null) return ('No table with this code', null, null);
      final w = Want(game: '${m['game']}', n: (m['n'] as num).toInt(), mode: '${m['mode'] ?? ''}', bet: ((m['bet'] as num?) ?? 0).toInt());
      if (LM.coins < w.bet) return ('You need ${w.bet} coins for this table', null, null);
      if (!await join(ref, w)) return ('This table is full or already playing', null, null);
      return ('', w, ref);
    } catch (_) {
      return ('No answer from the server - try again', null, null);
    }
  }
}
