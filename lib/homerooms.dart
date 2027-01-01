// The Home room list (owner 22 Dec: rooms did not show for everybody).
// Before: ONE listener on the newest 80 rooms. If it broke once (login not ready, weak net) it was dead until the app
// was opened again, and with more than 80 rooms the older ones - also the big ones - were never in the list.
// Now: a small quick list of the top rooms first, then pinned, my own, top and newest rooms; every part starts again
// by itself after an error, and a watchdog asks the server directly when nothing has arrived.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/widgets.dart';

import 'cloud.dart';
import 'movdp.dart' show MoveDp;
import 'netfix.dart' show NetFix;
import 'state.dart';
import 'lvkeep.dart' show LvSeen;

/// one room of the list (from the Firebase line or from the ordinary web way)
class RoomDoc {
  final String id;
  final Map<String, dynamic> _d;
  RoomDoc(this.id, Map<String, dynamic> d) : _d = LvSeen.room(id, d);
  Map<String, dynamic> data() => _d;
  DocumentReference<Map<String, dynamic>> get reference => Cloud.db.collection('rooms').doc(id);
}

class HomeRooms with WidgetsBindingObserver {
  HomeRooms._();
  static final HomeRooms _me = HomeRooms._();

  /// goes up whenever the list changed
  static final tick = ValueNotifier<int>(0);
  static bool loaded = false; // the server has answered at least once
  static bool _line = false; // the Firebase line itself works
  static String err = ''; // why nothing shows (empty = fine)
  static int _newest = 30; // was 80: every room brings its picture, too much for a weak net (owner 26 Dec); more on scrolling
  static bool get canMore => (_parts['new']?.length ?? 0) >= _newest;

  static final _parts = <String, List<RoomDoc>>{};
  static final _subs = <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
  static final _wait = <String, int>{}; // seconds until the next try of a part
  static String? _uid;
  static bool _watching = false;
  static int _run = 0; // a new start makes older timers useless
  static DateTime _last = DateTime(2020);
  static final _cleaned = <String>{};

  static Query<Map<String, dynamic>> _q(String k) {
    final c = Cloud.db.collection('rooms');
    return switch (k) {
      'top' => c.orderBy('giftsAll', descending: true).limit(12),
      'top2' => c.orderBy('giftsAll', descending: true).limit(30),
      'pin' => c.where('pinned', isEqualTo: true).limit(20),
      'mine' => c.where('ownerId', isEqualTo: _uid ?? '-').limit(1),
      _ => c.orderBy('createdAt', descending: true).limit(_newest),
    };
  }

  /// what the list knows about a room
  static Map<String, dynamic>? known(String id) {
    for (final l in _parts.values) {
      for (final d in l) {
        if (d.id == id) return d.data();
      }
    }
    return null;
  }

  /// 1, 2, 3 = this room (its ID) is one of the three open rooms with the most gifts ever, 0 = it is not.
  /// The list of the top rooms is kept while a room is open, so the place shows there too.
  static int place(String sid) {
    if (sid.isEmpty) return 0;
    if (_topAt != tick.value || _topIds == null) {
      _topAt = tick.value;
      _topIds = topOf([for (final d in all) d.data()]);
    }
    return _topIds!.indexOf(sid) + 1;
  }

  /// IDs of the three open rooms with the most gifts ever; a room without any gift has no place
  static List<String> topOf(List<Map<String, dynamic>> rooms) {
    int g(Map<String, dynamic> d) {
      int n(String k) => d[k] is num ? (d[k] as num).toInt() : 0;
      return n('giftsAll') > n('weekGifts') ? n('giftsAll') : n('weekGifts');
    }

    final l = rooms.where((d) => d['closed'] != true && g(d) > 0).toList()..sort((a, b) => g(b).compareTo(g(a)));
    return [for (final d in l.take(3)) (d['sid'] ?? '').toString()];
  }

  static List<String>? _topIds;
  static int _topAt = -1;

  /// while a room is open nothing is loaded for the list (each gift anywhere sent a whole room again to every phone)
  static int _held = 0;
  static void hold(bool on) {
    _held += on ? 1 : -1;
    if (_held < 0) _held = 0;
    if (on && _held == 1) {
      for (final s in _subs.values) {
        s.pause();
      }
      Future.delayed(const Duration(seconds: 6), () {
        if (_held == 0) return;
        _run++;
        for (final s in _subs.values) {
          s.cancel();
        }
        _subs.clear();
      });
    } else if (!on && _held == 0) {
      restart(); // the old list stays on the screen until the new one is here
    }
  }

  /// every room once, the newest first
  static List<RoomDoc> get all {
    final m = <String, RoomDoc>{};
    for (final k in const ['web', 'top', 'top2', 'pin', 'mine', 'new']) {
      for (final d in _parts[k] ?? const <RoomDoc>[]) {
        m[d.id] = d;
      }
    }
    int at(RoomDoc d) {
      final t = d.data()['createdAt'];
      return t is Timestamp ? t.millisecondsSinceEpoch : 0;
    }

    return m.values.toList()..sort((a, b) => at(b).compareTo(at(a)));
  }

  /// safe to call on every redraw
  static void start() {
    if (!_watching) {
      _watching = true;
      WidgetsBinding.instance.addObserver(_me);
      // another login on this phone: the old listeners are refused, begin again
      Cloud.auth.authStateChanges().listen((u) {
        if (u != null && u.uid != _uid) restart();
      });
    }
    final u = Cloud.user?.uid;
    if (u != null && u != _uid) restart();
  }

  static void restart() {
    _uid = Cloud.user?.uid;
    if (_uid == null || _held > 0) return;
    _run++;
    _line = false;
    for (final s in _subs.values) {
      s.cancel();
    }
    _subs.clear();
    _wait.clear();
    final again = (_parts['top2'] ?? const []).isNotEmpty; // the long list was here before: not the short one first and then both
    _listen(again ? 'top2' : 'top');
    _listen('pin');
    _listen('mine');
    // the big parts a moment later, so the first rooms are on the screen quickly on a slow net
    final run = _run;
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (run != _run) return;
      _listen('new');
      if (!again) _listen('top2');
    });
    _watchdog(run, 0);
  }

  static void more() {
    _newest += 40;
    _subs.remove('new')?.cancel();
    _listen('new');
  }

  static void _take(String k, QuerySnapshot<Map<String, dynamic>> q) {
    final fresh = !q.metadata.isFromCache;
    // an empty answer from the phone's own store is not an answer
    if (q.docs.isEmpty && !fresh) return;
    final docs = [for (final d in q.docs) RoomDoc(d.id, d.data())];
    _parts[k] = docs;
    _last = DateTime.now();
    if (fresh) {
      loaded = true;
      _line = true;
      _parts.remove('web');
      err = '';
      _wait.remove(k);
      if (Me.isOwner) _slim(docs);
    }
    if (k == 'top2') {
      _subs.remove('top')?.cancel(); // the longer list holds these too
      _parts.remove('top');
    }
    _show();
  }

  /// the list is drawn again at most once in 1.5 s (each gift in any room made the whole page build again)
  static Timer? _showT;
  static DateTime _shown = DateTime(2020);
  static void _show() {
    final ms = DateTime.now().difference(_shown).inMilliseconds;
    if (ms >= 1500 || ms < 0) {
      _shown = DateTime.now();
      tick.value++;
    } else {
      _showT ??= Timer(Duration(milliseconds: 1500 - ms), () {
        _showT = null;
        _shown = DateTime.now();
        tick.value++;
      });
    }
  }

  static void _listen(String k) {
    final run = _run;
    _subs[k]?.cancel();
    _subs[k] = _q(k).snapshots().listen((q) {
      if (run == _run) _take(k, q);
    }, onError: (Object e) {
      if (run != _run) return;
      _subs.remove(k)?.cancel();
      _why(e);
      final s = _wait[k] = ((_wait[k] ?? 1) * 2).clamp(2, 30);
      Future.delayed(Duration(seconds: s), () {
        if (run == _run && !_subs.containsKey(k)) _listen(k);
      });
    });
  }

  static void _why(Object e) {
    final w = e is FirebaseException ? e.code : (e is TimeoutException ? 'no answer from the server' : 'no connection');
    // refused: get a fresh pass from the login, then the next try works
    if (w == 'permission-denied' || w == 'unauthenticated') Cloud.user?.getIdToken(true).then((_) {}, onError: (_) {});
    if (err != w) {
      err = w;
      tick.value++;
    }
  }

  /// nothing from the server yet: get the rooms the ordinary web way (works on nets where the Firebase line hangs,
  /// also for a brand-new ID with nothing stored on the phone) and open the line anew
  static void _watchdog(int run, int n) {
    Future.delayed(Duration(seconds: n == 0 ? 2 : 6), () async {
      if (run != _run || _line || n > 30) return;
      if ((_parts['web'] ?? const []).isEmpty) {
        final m = await NetFix.top('rooms', 'giftsAll', 15);
        if (run != _run || _line) return;
        if (m != null && m.isNotEmpty) {
          _parts['web'] = [for (final e in m.entries) RoomDoc(e.key, e.value)];
          loaded = true;
          err = '';
          _show();
        }
      }
      if (n > 0) {
        // no new room since last time = no second answer, the line is fine: do not cut it (owner 27 Dec)
        if (Me.shownId.isNotEmpty && _parts.entries.any((e) => e.key != 'web' && e.value.isNotEmpty) && await NetFix.alive(Cloud.db.collection('pub').doc(Me.shownId))) {
          if (run == _run) _line = loaded = true;
          return;
        }
        await NetFix.renew();
      }
      if (run == _run && !_line) _watchdog(run, n + 1);
    });
  }

  /// back in the app after a while with an old list: refresh it
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s != AppLifecycleState.resumed || _uid == null) return;
    if (!loaded || _parts.isEmpty || DateTime.now().difference(_last).inMinutes >= 10) restart();
  }

  /// Rooms got very heavy because every member's picture was saved inside the room. The pictures come from the
  /// person's own profile now; the owner's phone takes the old copies out (once per room and app start).
  static Future<void> _slim(List<RoomDoc> docs) async {
    for (final d in docs) {
      if (!_cleaned.add(d.id)) continue;
      await slimRoom(d.reference, d.data());
      // big room pictures made small for everybody
      for (final f in const ['rpic', 'pic']) {
        final p = (d.data()[f] ?? '').toString();
        if (p.length < 14000) continue;
        final v = await MoveDp.light(p, px: f == 'rpic' ? 200 : 140);
        if (v.isNotEmpty && v.length < p.length * .8) await d.reference.update({f: v}).catchError((_) {});
      }
    }
  }

  static Future<void> slimRoom(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> d) async {
    final keys = <String>[
      for (final f in const ['memInfo', 'mutes'])
        for (final e in ((d[f] as Map?) ?? const {}).entries)
          if (e.value is Map && ((e.value as Map)['pic'] ?? '').toString().isNotEmpty) '$f.${e.key}.pic'
    ];
    for (var i = 0; i < keys.length; i += 200) {
      final part = keys.sublist(i, i + 200 > keys.length ? keys.length : i + 200);
      try {
        await ref.update({for (final k in part) k: FieldValue.delete()});
      } catch (_) {}
    }
  }
}
