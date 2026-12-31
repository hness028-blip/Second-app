// Games never stay stuck (owner 31 Dec): what to do with a game somebody walked away from, and where the lights of a
// coin game stand while the server's answer is still on its way. Plain functions, tested in ci/gamesafe_test.dart.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/animation.dart' show Curves;

List<Map<String, dynamic>> gamePlayers(Map<String, dynamic> d) =>
    ((d['players'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

/// Nobody is there any more: a running game without a move for 10 minutes, a full or finished table for 3 minutes, a
/// table that waits for people for 30 minutes. It counts as an empty table, so the next person can join.
/// [now] = server time, a phone with a wrong clock must not throw a live game away.
bool gameDead(Map<String, dynamic> d, int max, DateTime now) {
  final at = d['at'];
  if (at is! Timestamp) return false;
  final s = now.difference(at.toDate()).inSeconds;
  if (d['state'] == 'play') return s > 600;
  if (d['state'] == 'done' || gamePlayers(d).length >= max) return s > 180;
  return s > 1800;
}

/// Takes [uid] out of the game (left, or away too long). [cleanUp] puts his cards / tiles back.
void gameRemove(Map<String, dynamic> d, String uid, [void Function(int i)? cleanUp]) {
  final ps = gamePlayers(d);
  final i = ps.indexWhere((p) => p['uid'] == uid);
  if (i < 0) return;
  final name = ps[i]['name'];
  ps.removeAt(i);
  d['players'] = ps;
  if (d['miss'] is Map) d['miss'] = Map<String, dynamic>.from(d['miss'] as Map)..remove(uid);
  if (ps.isEmpty) {
    d.clear();
    d['state'] = 'wait';
    d['players'] = [];
    return;
  }
  if (d['state'] == 'play') {
    if (ps.length < 2) {
      d['state'] = 'done';
      d['winner'] = ps.first['name'];
      d['log'] = '${ps.first['name']} wins - the other player left';
    } else {
      cleanUp?.call(i);
      final t = d['turn'] as int? ?? 0;
      d['turn'] = (t > i ? t - 1 : t) % ps.length;
      d['log'] = '$name left the game';
    }
  }
  if (d['host'] == uid) d['host'] = ps.first['uid'];
}

/// The player whose turn it is does not play: the first times the turn is passed on ([pass]), the [max]th time in a row
/// he is out. Before, a game waited for somebody who had gone in every round, chess even for ever.
void gameIdle(Map<String, dynamic> d, int max, void Function(int stuck) pass, void Function(int i, String uid)? cleanUp) {
  final ps = gamePlayers(d), t = d['turn'] as int? ?? 0;
  if (ps.isEmpty) return;
  if (t >= ps.length) {
    d['turn'] = 0;
    return;
  }
  final uid = '${ps[t]['uid']}';
  final miss = Map<String, dynamic>.from((d['miss'] as Map?) ?? const {});
  final n = ((miss[uid] as num?) ?? 0).toInt() + 1;
  if (n >= max) {
    gameRemove(d, uid, cleanUp == null ? null : (i) => cleanUp(i, uid));
    return;
  }
  miss[uid] = n;
  d['miss'] = miss;
  pass(t);
}

/// What the player reads when a move did not reach the server.
String gameErr(Object e) {
  final s = '$e';
  if (s.contains('PERMISSION') || s.contains('permission-denied')) return 'Server rules block games - owner must allow rooms/*/game';
  if (s.contains('RESOURCE_EXHAUSTED') || s.contains('resource-exhausted')) return 'The server is full for today - please try again later';
  return 'No connection - please tap again';
}

// ---- coin games: the running light / turning wheel, in places of a ring of [n]

/// While the result is not there yet the light simply keeps running (before, it stood still until the answer came).
double spinWait(double t, double open, int n) => (t - open) * n * 15 / 7;

/// From place [from] (reached at time [at]) onto place [end], standing still at [stop].
double spinTo(double t, double at, double stop, double from, double end, int n) {
  if (stop <= at) return end;
  final way = n * 15 / 7 * (stop - at) / 3; // so that it slows down softly from the speed it has
  final laps = ((from + way - end) / n).ceil();
  final to = end + laps * n;
  return from + (to - from) * Curves.easeOutCubic.transform(((t - at) / (stop - at)).clamp(0.0, 1.0));
}

/// the round to show: small corrections of the clock never jump back into the round before
int roundOf(double now, double cycle, int shown) {
  final r = now ~/ cycle;
  return shown >= 0 && r == shown - 1 ? shown : r;
}
