// Mic seats, safe against late and old news (owner 29 Dec: IDs did not get on the mic, old IDs came and went).
// - An ordinary write waits on the phone while the server does not take it (daily limit, no internet) and goes up hours
//   later: an old "I sit here" was then written over the person sitting there. Sitting down, leaving and moving are
//   asked and answered by the server in one step now (transaction): nothing waits, nothing arrives late.
// - The first answer of a list is the phone's own old copy: people of the last visit. See [SeatNews].
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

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

/// Empties a mic, but only while [uid] really sits there: never the mic of somebody who came after.
/// Weak net: tried again; if it never gets through, the others take the ID off after 5 minutes without a beat.
Future<bool> freeSeat(SeatRef ref, String uid, {bool Function()? still, int tries = 4}) async {
  for (var n = 0; n < tries; n++) {
    if (still != null && !still()) return false;
    try {
      await ref.firestore.runTransaction<void>((t) async {
        final v = (await t.get(ref)).data();
        if (v == null || v['uid'] != uid) return;
        final rest = seatRest(v);
        rest == null ? t.delete(ref) : t.set(ref, rest);
      }).timeout(const Duration(seconds: 10));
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
