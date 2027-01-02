// The app owner's name belongs to him alone (owner 23 Dec): whatever name he sets, nobody else can take it - and when
// he changes it, the old one is free again. He himself can always take any name. "SHUT UP" stays reserved for good.
// And one name = one ID in the whole app (owner 23 Dec): names/<key> holds who has it. Names that two people already had
// before stay as they are; nobody new can take them.
import 'package:cloud_firestore/cloud_firestore.dart';

import 'words.dart';
import 'cloud.dart';
import 'ownold.dart' show Old;
import 'state.dart';

class OwnerName {
  static String _now = '';

  /// letters of every alphabet only: spaces, dots, numbers, emojis and big / small letters make no difference
  /// (and no "fancy font" either, owner 2 Jan)
  static String _key(String n) => Plain(n).text.toLowerCase().replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');

  static bool _same(String n) {
    if (Words.hasMine(n)) return true; // "Shut Up" in any spelling, and the ID 143
    final k = _key(n);
    if (k.isEmpty) return false;
    return k.replaceAll(RegExp(r'[^a-z]'), '').contains('shutup') || (_now.isNotEmpty && k == _key(_now));
  }

  /// asks for the owner's newest name first; without internet the last known one counts
  static Future<bool> taken(String n) async {
    if (Me.isOwner) return false;
    try {
      final d = await Cloud.db.collection('pub').doc('143').get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 6));
      final v = (d.data()?['name'] ?? '').toString();
      if (v.isNotEmpty) _now = v;
    } catch (_) {}
    return _same(n);
  }
}

class Names {
  static CollectionReference<Map<String, dynamic>> get _all => Cloud.db.collection('names');

  /// big / small letters, spaces, dots and emojis make no difference; other letters or a number do (Ali, Ali 7)
  static String _key(String n) {
    final k = n.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
    return k.isNotEmpty ? k : 'x_${n.trim().runes.map((r) => r.toRadixString(16)).join('_')}'; // only emojis
  }

  /// takes the name for me. '' = it is mine now, else the reason in clear words.
  /// strict = without an answer from the server say so; else let the person go on (making a new ID must never get stuck)
  /// [ask] = a name that the owner closed or took off me goes to him as a request
  static Future<String> take(String n, {bool strict = true, String old = '', bool ask = false}) async {
    final u = Cloud.user?.uid ?? '';
    if (u.isEmpty || Me.isOwner) return '';
    if (n != old && Words.hasOfficial(n)) Words.tell(n, where: 'As the new name of the ID (now: ${Me.name})', what: 'the word "official"');
    if (await OwnerName.taken(n)) return 'This name belongs to the owner - choose another';
    const no = 'Somebody already has this name - choose another';
    try {
      // people whose app has not written its name into the list yet
      final q = await Cloud.db.collection('pub').where('name', isEqualTo: n.trim()).limit(5).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
      if (q.docs.any((d) => (d.data()['uid'] ?? '').toString() != u && d.id != Me.shownId)) return no;
      final ref = _all.doc(_key(n));
      var closed = Old.hasName(n);
      final ok = await Cloud.db.runTransaction<bool>((t) async {
        final d = (await t.get(ref)).data();
        if (d != null && d['uid'] == _closed) closed = true;
        if (closed || (d != null && (d['uid'] ?? '').toString() != u)) return false;
        t.set(ref, {'uid': u, 'name': n.trim(), 'at': FieldValue.serverTimestamp()});
        return true;
      }).timeout(const Duration(seconds: 10));
      if (!ok && closed) return ask ? await Old.ask('name', n.trim()) : 'This name is closed - choose another';
      if (!ok) return no;
      if (old.trim().isNotEmpty && _key(old) != _key(n)) await free(old); // my old name is open for others again
      return '';
    } catch (_) {
      return strict ? 'Could not check the name - look at your internet and try again' : '';
    }
  }

  static Future<void> free(String n) async {
    final u = Cloud.user?.uid ?? '';
    if (u.isEmpty || n.trim().isEmpty) return;
    try {
      final ref = _all.doc(_key(n));
      await Cloud.db.runTransaction<void>((t) async {
        final d = (await t.get(ref)).data();
        if (d != null && d['uid'] == u) t.delete(ref);
      }).timeout(const Duration(seconds: 6));
    } catch (_) {}
  }

  /// app owner: this name for another ID. '' = it is theirs now
  static Future<String> give(String uid, String sid, String n) async {
    if (!Me.isOwner) return 'Only the app owner can do this';
    if (Words.hasMine(n)) return 'This name is yours alone';
    try {
      final q = await Cloud.db.collection('pub').where('name', isEqualTo: n).limit(5).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10));
      if (q.docs.any((d) => '${d.data()['uid'] ?? ''}' != uid && d.id != sid)) return 'Somebody already has the name "$n"';
      final ref = _all.doc(_key(n));
      final ok = await Cloud.db.runTransaction<bool>((t) async {
        final d = (await t.get(ref)).data();
        if (d != null && d['uid'] != uid && d['uid'] != _closed) return false;
        t.set(ref, {'uid': uid, 'name': n, 'at': FieldValue.serverTimestamp()});
        return true;
      }).timeout(const Duration(seconds: 12));
      return ok ? '' : 'Somebody already has the name "$n"';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  static const _closed = 'closed by the owner';

  /// app owner: [uid] has the name [now] and no longer [old]. [close] = nobody can take the old one again
  static Future<void> leave(String uid, String old, String now, {bool close = false}) async {
    if (!Me.isOwner || old.trim().isEmpty || _key(old) == _key(now)) return;
    try {
      final ref = _all.doc(_key(old));
      await Cloud.db.runTransaction<void>((t) async {
        final d = (await t.get(ref)).data();
        if (d != null && d['uid'] != uid) return; // somebody else's
        if (close) {
          t.set(ref, {'uid': _closed, 'name': old.trim(), 'at': FieldValue.serverTimestamp()});
        } else if (d != null) {
          t.delete(ref);
        }
      }).timeout(const Duration(seconds: 12));
    } catch (_) {}
  }

  static String _kept = '';

  /// at the start of the app: the name I already have goes into the list when nobody holds it
  static Future<void> keep() async {
    final u = Cloud.user?.uid ?? '', n = Me.name.trim();
    if (u.isEmpty || n.length < 2 || _kept == '$u$n') return;
    _kept = '$u$n';
    try {
      final ref = _all.doc(_key(n));
      await Cloud.db.runTransaction<void>((t) async {
        if (!(await t.get(ref)).exists) t.set(ref, {'uid': u, 'name': n, 'at': FieldValue.serverTimestamp()});
      }).timeout(const Duration(seconds: 10));
    } catch (_) {
      _kept = '';
    }
  }
}
