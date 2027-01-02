// A name or picture that the app owner changes is seen by everybody at once (owner 2 Jan: "the moment I change it, it has to
// show"), whether or not the person is online, and whatever app version they have. Their own phone used to be the one that
// carried it everywhere: cards, seats and rooms kept the old one until it came online, and an old version only knows "reset"
// and then says "User200300" to everybody.
// So the owner's phone writes it itself wherever the others read it (public card, the person's room, the mic they sit on),
// and the card says in 'own' what was changed: {at, name, was: [old names], pic, pw: [marks of old pictures], done}. Whoever
// meets one of the old ones shows the new one. A name or picture that the person picks later is never touched.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'cloud.dart';
import 'famcontrol.dart' show FamCut;
import 'state.dart';

class OwnNow {
  /// goes up when something changed that is on the screen now
  static final tick = ValueNotifier<int>(0);

  static final _own = <String, Map>{}; // ID -> what the owner changed, from the newest card seen
  static final _asked = <String>{};

  static List<String> _l(Object? v) => [for (final e in v is List ? v : const []) '$e'];

  /// [d] = any copy of a person (card, seat, line of a list) -> the same with what the owner changed
  static Map<String, dynamic> put(Map<String, dynamic> d, Object? own) {
    if (own is! Map) return d;
    final sid = '${d['sid'] ?? ''}', name = '${d['name'] ?? ''}', pic = '${d['pic'] ?? ''}';
    // an app that does not know the change yet wipes the name and the picture instead; after 'done' a wiped one is their own wish
    final wiped = own['done'] != true;
    final out = {...d};
    if ('${own['name'] ?? ''}'.isNotEmpty && name != own['name'] && (_l(own['was']).contains(name) || (wiped && sid.isNotEmpty && name == 'User$sid'))) out['name'] = own['name'];
    if (own['pic'] is String && pic != own['pic'] && (pic.isEmpty ? wiped : _l(own['pw']).contains(FamCut.mark(pic)))) out['pic'] = own['pic'];
    return out;
  }

  /// a card that was just read
  static Map<String, dynamic> card(Map<String, dynamic> p, String sid) {
    final out = put({...p, 'sid': sid}, p['own']);
    if (p['own'] is! Map) return out;
    // an old copy turns into what the card says now: the person may have picked another one since
    final own = p['own'] as Map;
    out['own'] = _own[sid] = {...own, for (final k in const ['name', 'pic']) if (own[k] != null) k: '${out[k] ?? ''}'};
    return out;
  }

  /// a seat, without waiting: known already, or looked up once when it stands there as "User200300"
  static Map<String, dynamic> seen(Map<String, dynamic> d) {
    final sid = '${d['sid'] ?? ''}';
    if (sid.isEmpty || sid == Me.shownId || sid.contains('/')) return d;
    if (_own[sid] == null && d['name'] == 'User$sid' && _asked.add(sid)) {
      Cloud.db.collection('pub').doc(sid).get().then((s) {
        if (s.data()?['own'] is! Map) return;
        card(s.data()!, sid);
        tick.value++;
      }).catchError((_) {
        _asked.remove(sid);
      });
    }
    return put(d, _own[sid]);
  }

  /// what the card says after one more change of the owner. [name], [pic]: null = not changed
  static Map<String, dynamic> next(Object? before, {required int at, String? name, String? pic, List<String> oldNames = const [], List<String> oldPics = const []}) {
    final b = before is Map ? before : const {};
    List<String> add(Object? had, Iterable<String> more, String? now, int most) {
      final l = {..._l(had), ...more}.where((e) => e.isNotEmpty && e != now).toList();
      return l.length > most ? l.sublist(l.length - most) : l;
    }

    final n = name ?? b['name'], p = pic ?? b['pic'];
    return {
      'at': at,
      'done': false,
      if (n != null) ...{'name': n, 'was': add(b['was'], name == null ? const [] : [...oldNames, '${b['name'] ?? ''}'], '$n', 8)},
      if (p != null) ...{
        'pic': p,
        'pw': add(b['pw'], pic == null ? const [] : [for (final x in [...oldPics, '${b['pic'] ?? ''}']) if (x.isNotEmpty) FamCut.mark(x)], '$p'.isEmpty ? null : FamCut.mark('$p'), 6),
      },
    };
  }

  /// the owner's phone: [p] (name, pic ...) goes to every place where the others read it. The card itself is [own] + [p]
  static Future<void> spread(String uid, String sid, Map<String, dynamic> p, Map<String, dynamic> own) async {
    if (!Me.isOwner || sid.isEmpty || uid.isEmpty) return;
    final card = Cloud.db.collection('pub').doc(sid);
    _own[sid] = own;
    tick.value++;
    Future<void> step(Future<void> Function() go) async {
      try {
        await go().timeout(const Duration(seconds: 15));
      } catch (_) {}
    }

    await step(() => card.set({...p, 'own': own}, SetOptions(merge: true)));
    final np = {for (final k in const ['name', 'pic']) if (p.containsKey(k)) k: p[k]};
    await Future.wait([
      step(() async {
        for (final r in (await Cloud.db.collection('rooms').where('ownerId', isEqualTo: uid).limit(5).get()).docs) {
          await r.reference.update(np);
        }
      }),
      step(() async {
        final room = '${(await card.get()).data()?['room'] ?? ''}';
        if (room.isEmpty || room.contains('/')) return;
        for (final s in (await Cloud.db.collection('rooms').doc(room).collection('seats').where('uid', isEqualTo: uid).get()).docs) {
          await Cloud.db.runTransaction((t) async {
            if ((await t.get(s.reference)).data()?['uid'] == uid) t.update(s.reference, np); // still them on this mic
          });
        }
      }),
    ]);
    _watch(card, sid);
  }

  static final _subs = <String, StreamSubscription>{};

  /// an old app answers the change with its "reset" a moment later: put right again, for a few minutes
  static void _watch(DocumentReference<Map<String, dynamic>> card, String sid) {
    _subs.remove(sid)?.cancel();
    var left = 5;
    final sub = _subs[sid] = card.snapshots().listen((s) {
      final d = s.data();
      if (d == null || s.metadata.hasPendingWrites || s.metadata.isFromCache || left <= 0) return;
      final now = put({...d, 'sid': sid}, d['own']);
      final ch = {for (final k in const ['name', 'pic']) if (now[k] != d[k]) k: now[k]};
      if (ch.isEmpty) return;
      left--;
      card.set(ch, SetOptions(merge: true)).catchError((_) {});
    }, onError: (_) {});
    Timer(const Duration(minutes: 4), () {
      sub.cancel();
      if (_subs[sid] == sub) _subs.remove(sid);
    });
  }
}
