// Which lines of a room's chat somebody may see (owner 29 Dec: cleared chat came back after Minimize).
// The rules live here in one place, outside the room page, because that page is thrown away on Minimize:
//  1. who comes in (or leaves and comes in again) sees nothing from before
//  2. back from the bubble = still the same stay: the chat of that stay, also what was said meanwhile
//  3. a cleared line never comes back, whatever way the person returns
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class ChatRule {
  ChatRule._();

  /// the app owner (ID 143) goes on seeing everything, also what was cleared. false = cleared is cleared for him too.
  static const ownerKeepsCleared = true;

  /// goes up when a room was cleared (the small card at the bubble listens)
  static final tick = ValueNotifier<int>(0);

  /// a moment later: a clear can be noted while a page is just being built
  static void _tell() => scheduleMicrotask(() => tick.value++);

  static final _clear = <String, DateTime>{}; // room -> newest clear known (server time)
  static final _wiped = <String, Set<String>>{}; // room -> lines I cleared myself, until the server's time is there
  static final _came = <String, DateTime>{}; // room -> start of my stay

  static void enter(String room, DateTime at) => _came[room] = at;

  /// chatClear of a room, from wherever it came (list, server, web way). An older one never takes a newer one back.
  /// true = it is news
  static bool note(String room, Object? chatClear) {
    if (chatClear is! Timestamp) return false;
    final t = chatClear.toDate(), old = _clear[room];
    if (old != null && !t.isAfter(old)) return false;
    _clear[room] = t;
    _tell();
    return true;
  }

  /// I cleared: exactly these lines go at once (by name, so a wrong phone clock does not matter)
  static void wipe(String room, Iterable<String> ids) {
    (_wiped[room] ??= {}).addAll(ids);
    _tell();
  }

  /// the server said no: they are back
  static void unwipe(String room, Iterable<String> ids) {
    _wiped[room]?.removeAll(ids.toSet());
    _tell();
  }

  static bool cleared(String room, String id, Object? at) {
    if (_wiped[room]?.contains(id) ?? false) return true;
    final c = _clear[room];
    return c != null && at is Timestamp && !at.toDate().isAfter(c);
  }

  /// may this line be shown? [old] = it was there already when I came in
  static bool shows(String room, String id, Object? at, {required bool owner, bool old = false}) {
    if (!(owner && ownerKeepsCleared) && cleared(room, id, at)) return false;
    if (owner) return true;
    if (old) return false;
    final came = _came[room];
    return came == null || at is! Timestamp || !at.toDate().isBefore(came);
  }
}
