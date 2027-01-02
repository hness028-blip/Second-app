// Mic seats, safe against late and old news (owner 29 Dec: IDs did not get on the mic, old IDs came and went).
// - An ordinary write waits on the phone while the server does not take it (daily limit, no internet) and goes up hours
//   later: an old "I sit here" was then written over the person sitting there. Sitting down, leaving and moving are
//   asked and answered by the server in one step now (transaction): nothing waits, nothing arrives late.
// - The first answer of a list is the phone's own old copy: people of the last visit. See [SeatNews].
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'netfix.dart' show NetFix;
import 'pack.dart' show Pack;

typedef SeatRef = DocumentReference<Map<String, dynamic>>;

/// what stays of a mic when the person leaves it: its "permanently off"; null = nothing
Map<String, dynamic>? seatRest(Map<String, dynamic>? v) =>
    v?['micOff'] == true ? {'micOff': true, 'micOffBy': v!['micOffBy'] ?? 1} : null;

/// may [uid] sit down on a mic that the server shows as [v]? null = yes, otherwise why not
String? seatNo(Map<String, dynamic>? v, String uid, {required bool boss, required bool owner, required bool Function(Map<String, dynamic>) dead}) {
  if (v == null) return null;
  final u = v['uid'];
  if (u != null && u != uid && !dead(v)) return 'Somebody is sitting on this mic now';
  if (v['ownerLock'] == true && !owner) return 'This mic is locked by the app owner';
  if (v['locked'] == true && !boss) {
    final t = (v['lockUntil'] as num?) ?? 0;
    if (t <= 0 || t > DateTime.now().millisecondsSinceEpoch) return 'This seat is locked';
  }
  return null;
}

/// One step on the mics [ids]: [plan] sees them as the server has them now and says what to write (null = empty the mic).
/// First over the Firebase line; when that does not answer within [wait], the ordinary web way (owner 2 Jan: "the server
/// does not answer, tap again" although the internet worked). Downloads of pictures stand still meanwhile.
/// The line that was given up does nothing any more; if its answer was already on the way, [late] is told.
Future<R> seatStep<R>(CollectionReference<Map<String, dynamic>> col, List<String> ids,
    (R, Map<String, Map<String, dynamic>?>) Function(Map<String, Map<String, dynamic>?> now) plan,
    {void Function(R)? late, Duration wait = const Duration(seconds: 7)}) async {
  final go = Pack.first();
  var given = false;
  try {
    final line = col.firestore.runTransaction<R>((t) async {
      if (given) throw StateError('given up');
      final now = {for (final i in ids) i: (await t.get(col.doc(i))).data()};
      if (given) throw StateError('given up');
      final (r, w) = plan(now);
      w.forEach((k, v) => v == null ? t.delete(col.doc(k)) : t.set(col.doc(k), v));
      return r;
    });
    unawaited(line.then((r) {
      if (given) late?.call(r);
    }, onError: (_) {}));
    try {
      return await line.timeout(wait);
    } catch (e) {
      // a clear no of the server (limit used up, not logged in) is the same the web way
      if (e is! TimeoutException && !(e is FirebaseException && const ['unavailable', 'deadline-exceeded', 'aborted', 'unknown', 'internal'].contains(e.code))) rethrow;
      given = true;
      unawaited(NetFix.renew());
      try {
        return await NetFix.step(col.path, ids, plan);
      } catch (_) {
        throw e;
      }
    }
  } finally {
    go();
  }
}

/// Empties a mic, but only while [uid] really sits there: never the mic of somebody who came after.
/// Weak net: tried again; if it never gets through, the others take the ID off after 5 minutes without a beat.
Future<bool> freeSeat(SeatRef ref, String uid, {bool Function()? still, int tries = 4}) async {
  for (var n = 0; n < tries; n++) {
    if (still != null && !still()) return false;
    try {
      await seatStep<void>(ref.parent, [ref.id], (now) {
        final v = now[ref.id];
        return (null, v?['uid'] == uid ? {ref.id: seatRest(v)} : const {});
      });
      return true;
    } catch (_) {
      await Future.delayed(Duration(seconds: 2 + n * 3));
    }
  }
  return false;
}

/// plain words for a refused step, with the server's own word so it can be told what is wrong
String seatWhy(Object e) {
  if (e is FirebaseException) {
    return switch (e.code) {
      'resource-exhausted' => "Not on the mic: the server's limit for today is used up (${e.code})",
      'permission-denied' || 'unauthenticated' => 'Not on the mic: please log in again (${e.code})',
      _ => 'Not on the mic: weak internet, tap again (${e.code})',
    };
  }
  return e is TimeoutException ? 'Not on the mic: the server does not answer, tap again' : 'Not on the mic: $e';
}

/// May a list from the server line be believed? Until the server itself has answered it is only the phone's old copy.
class SeatNews {
  bool _sure = false;
  /// the line works right now
  bool live = false;
  /// the line was opened anew
  void again() => _sure = live = false;
  /// true = show it
  bool take({required bool fromCache}) {
    live = !fromCache;
    if (live) _sure = true;
    return _sure;
  }
}

/// Takes an old copy of [uid] off [ref], but only while the server shows him on [keep] too: whatever this phone still
/// believes, his only mic is never emptied (owner 2 Jan: moved to another mic, the ID fell off - his own phone had taken
/// the mic he was moved to for a left-over copy).
Future<bool> freeExtra(SeatRef ref, SeatRef keep, String uid) async {
  if (ref.path == keep.path) return false;
  try {
    return await seatStep<bool>(ref.parent, [ref.id, keep.id], (now) {
      final v = now[ref.id];
      if (v?['uid'] != uid || now[keep.id]?['uid'] != uid) return (false, const {});
      return (true, {ref.id: seatRest(v)});
    });
  } catch (_) {
    return false; // seen again with the next news of the room
  }
}

/// Everybody on ONE mic, whatever the news of the room looks like; and which mic is mine.
class SeatKeeper {
  /// the mic I sit on; null = none
  int? mine;
  /// my own mic change is on its way to the server
  bool moving = false;
  /// (mic, my seat, when): I have just sat down, the room's news may still be older than that
  (int, Map<String, dynamic>, DateTime)? sat;

  /// "a boss moved you" marks (mv) already seen. Not compared with any clock: two phones never show the same time.
  final _marks = <int>{};

  /// other people who stand on two mics at the server: (old mic, newest mic, uid). Left behind by an older app or a cut line;
  /// the old mic looks empty here, but the server says "Somebody is sitting" to whoever taps it
  List<(int, int, String)> doubles = const [];
  bool _first = true;

  /// Puts [seats] (fresh from the server, one entry a mic) in order, before they are drawn. Gives back the mics that
  /// still hold an old copy of me on the server and are to be emptied with [freeExtra].
  List<int> settle(List<Map<String, dynamic>?> seats, String me, {DateTime? now}) {
    // the others: the same ID on two mics shows only on the newest one
    int hbOf(Map<String, dynamic> v) {
      final h = v['hb'];
      return h is Timestamp ? h.millisecondsSinceEpoch : 1 << 62; // just written, no time yet = the newest
    }

    final best = <String, int>{};
    final two = <(int, String)>[];
    for (var i = 0; i < seats.length; i++) {
      final u = seats[i]?['uid']?.toString();
      if (u == null || u == me) continue;
      final b = best[u];
      if (b == null) {
        best[u] = i;
        continue;
      }
      final drop = hbOf(seats[i]!) > hbOf(seats[b]!) ? b : i;
      if (drop == b) best[u] = i;
      two.add((drop, u));
      seats[drop] = seatRest(seats[drop]);
    }
    doubles = [for (final (i, u) in two) (i, best[u]!, u)];
    if (me.isEmpty) return const [];

    // me: a boss moved me to another mic (or swapped me) when a mark is there that I have not seen yet
    final on = [for (var i = 0; i < seats.length; i++) if (seats[i]?['uid'] == me) i];
    int? moved;
    for (final i in on) {
      final mv = (seats[i]!['mv'] as num?)?.toInt() ?? 0;
      if (mv > 0 && _marks.add(mv) && !_first) moved = i;
    }
    _first = false;
    if (moved != null && moved != mine) {
      mine = moved;
      sat = null;
    }

    final s = sat;
    if (s != null) {
      if (mine != s.$1 || on.contains(s.$1) || (!moving && (now ?? DateTime.now()).difference(s.$3).inSeconds > 8)) {
        sat = null; // the server shows me there by now, or I am somewhere else
      } else if (seats[s.$1]?['uid'] == null) {
        // this news is older than my sitting down: I am on the new mic, and no longer on the old one
        for (final i in on) {
          seats[i] = seatRest(seats[i]);
        }
        seats[s.$1] = s.$2;
        return const [];
      }
    }
    if (on.isEmpty) return const [];
    var at = mine;
    if (at == null || !on.contains(at)) {
      // the mic that shows me IS my mic
      at = on.reduce((a, b) => hbOf(seats[b]!) > hbOf(seats[a]!) ? b : a);
      if (mine != null && !moving) mine = at;
    }
    final extra = [for (final i in on) if (i != at) i];
    for (final i in extra) {
      seats[i] = seatRest(seats[i]);
    }
    return moving || mine != at ? const [] : extra;
  }
}
