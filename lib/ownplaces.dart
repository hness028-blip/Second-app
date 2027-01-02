// The same rule as in ownold.dart for rooms and families (owner 2 Jan): a room name, room picture, family name or family
// picture that the app owner changed or removed, or one much like it, goes to him first when they take it again.
// What he took off a room is in roomold/<uid of the room's owner>: {t: [names], p: [small copies of pictures]}. It is read only
// when somebody edits the room, so the rooms themselves stay light. Family names are in his settings (famcontrol.dart).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'famcontrol.dart' show Fam, FamCut;
import 'notes.dart' show Sec, sendNote;
import 'owner.dart' show Owner;
import 'ownedit.dart' show OwnEdit;
import 'ownerplus.dart' show AppCfg;
import 'ownerpro.dart' show logMod;
import 'ownold.dart';
import 'state.dart';
import 'ui.dart' show kCard;

typedef DocRef = DocumentReference<Map<String, dynamic>>;

class OldRoom {
  static DocRef _doc(String roomId, Map room) =>
      Cloud.db.collection('roomold').doc('${room['ownerId'] ?? ''}'.isEmpty ? roomId : '${room['ownerId']}');
  static List<String> _l(Object? v) => [for (final e in v is List ? v : const []) '$e'];
  static List<String> _last(List<String> l, int n) => l.length > n ? l.sublist(l.length - n) : l;

  /// what is remembered after the app owner puts [title] / [pic] (null = not touched) on a room that had [had]
  static Map<String, dynamic> next(Map<String, dynamic>? old, Map had, {String? title, String? pic}) {
    var t = _l(old?['t']), p = _l(old?['p']);
    final wasT = '${had['title'] ?? ''}'.trim(), wasP = '${had['rpic'] ?? ''}';
    if (title != null && Old.nameKey(title) != Old.nameKey(wasT)) {
      if (wasT.isNotEmpty && !Old.plain(wasT, place: true)) t = [...t.where((e) => e != wasT), wasT];
      t = [for (final e in t) if (Old.nameKey(e) != Old.nameKey(title)) e];
    }
    if (pic != null && pic != wasP) {
      final k = Old.picKey(wasP), now = Old.picKey(pic);
      if (k.isNotEmpty) p = [...p.where((e) => e != k), k];
      if (now.isNotEmpty) p = [for (final e in p) if (!Old.same(e, now)) e];
    }
    return {'t': _last(t, 20), 'p': _last(p, 3)};
  }

  /// every change of a room's name or picture goes through here, by the app owner and by the room's own people.
  /// '' = all saved; else what to tell the person (the rest is saved). An error is thrown as with update().
  static Future<String> save(DocRef room, Map info, Map<String, dynamic> v) async {
    final ch = {...v};
    // what the person did not touch is not written again: the app owner may have changed it meanwhile
    for (final k in const ['title', 'rpic']) {
      if (ch.containsKey(k) && ch[k] == info[k]) ch.remove(k);
    }
    if (!ch.containsKey('title') && !ch.containsKey('rpic')) {
      if (ch.isNotEmpty) await room.update(ch);
      return '';
    }
    final now = (await room.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 12))).data();
    if (now == null) throw 'this room is not there any more';
    final ref = _doc(room.id, now);
    final old = (await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 12))).data();
    if (Me.isOwner) {
      final b = Cloud.db.batch()..update(room, ch);
      if ('${now['ownerId']}' != Cloud.user?.uid) b.set(ref, next(old, now, title: ch['title'] as String?, pic: ch['rpic'] as String?));
      await b.commit();
      return '';
    }
    final says = <String>[];
    final t = '${ch['title'] ?? ''}', p = '${ch['rpic'] ?? ''}';
    if (t.isNotEmpty && _l(old?['t']).any((e) => Old.near(e, t, place: true))) {
      ch.remove('title');
      says.add('Room name: ${await Old.ask('rname', t, room: room.id, about: '${now['title'] ?? ''}')}');
    }
    if (p.isNotEmpty && Old.samePic(Old.picKey(p), _l(old?['p']))) {
      ch.remove('rpic');
      says.add('Room picture: ${await Old.ask('rpic', p, room: room.id, about: '${now['title'] ?? ''}')}');
    }
    if (ch.isNotEmpty) await room.update(ch);
    return says.isEmpty ? '' : [if (ch.isNotEmpty) 'Everything else is saved.', ...says].join('\n');
  }

  /// the app owner says yes: it is on the room at once. '' = done
  static Future<String> allow(Map<String, dynamic> d) async {
    final room = Cloud.db.collection('rooms').doc('${d['room']}'), name = d['kind'] == 'rname', want = '${d['want']}';
    final now = (await room.get().timeout(const Duration(seconds: 12))).data();
    if (now == null) return 'This room is not there any more';
    if (now['ownerId'] != d['uid'] && !_l(now['sups']).contains(d['uid'])) return 'This person does not run that room any more';
    final ref = _doc(room.id, now), old = (await ref.get().timeout(const Duration(seconds: 12))).data();
    final k = name ? '' : Old.picKey(want);
    final b = Cloud.db.batch()
      ..update(room, {name ? 'title' : 'rpic': want})
      ..set(ref, {
        't': [for (final e in _l(old?['t'])) if (!name || !Old.near(e, want, place: true)) e],
        'p': [for (final e in _l(old?['p'])) if (name || !Old.same(e, k)) e],
      });
    await b.commit().timeout(const Duration(seconds: 15));
    logMod(name ? 'allowed the old room name "$want" again for' : 'allowed the old room picture again for', {'name': '${d['name']}', 'sid': '${d['sid']}'}, room: room.id);
    return '';
  }
}

class OldFam {
  static String key(String n) => 'f_${FamCut.norm(n)}';

  /// this name, or one much like it, was taken off my family (exactly this one: off anybody's)
  static bool has(String n) {
    if (FamCut.hidden(n)) return true;
    for (final k in Me.oldOnes) {
      if (k.startsWith('f_') && FamCut.hidden(k.substring(2)) && Old.near(k.substring(2), n, place: true)) return true;
    }
    return Me.shownId.isNotEmpty && FamCut.all.values.any((e) => e is Map && e['a'] != null && '${e['id'] ?? ''}' == Me.shownId && Old.near('${e['n'] ?? ''}', n, place: true));
  }

  /// before a family name is put on. '' = go on, else what to tell the person
  static Future<String> name(String n) async {
    if (Me.isOwner || !has(n)) return '';
    final e = await Old.ask('fname', n);
    if (e.isNotEmpty || !FamCut.hidden(n)) return e;
    await AppCfg.pull(); // he allowed it: his settings say so too
    return FamCut.hidden(n) ? Old.soon : '';
  }

  /// before a family picture is put on; [small] = the way others see it
  static Future<String> pic(String small) async {
    if (Me.isOwner) return '';
    final k = Old.picKey(small).replaceFirst('p_', 'q_');
    if (!FamCut.noPic(Me.family, small) && !Old.samePic(k, Me.oldOnes, of: 'q_')) return '';
    final e = await Old.ask('fpic', small, about: Me.family);
    if (e.isNotEmpty) return e;
    await AppCfg.pull();
    if (FamCut.noPic(Me.family, small)) return Old.soon;
    Me.oldOnes.removeWhere((x) => x.startsWith('q_') && Old.same(x, k));
    await Me.save();
    return '';
  }

  /// the app owner says yes: they can put it on now. '' = done
  static Future<String> allow(Map<String, dynamic> d) async {
    final want = '${d['want']}', sid = '${d['sid']}';
    if (Owner.pass.isEmpty) Owner.pass = await OwnEdit.pass(); // kept on his phone; the server checks it
    await AppCfg.pull();
    if (d['kind'] == 'fname') return FamCut.hidden(want) ? await FamCut.doIt(Fam(want, maker: sid), 'free') : '';
    final fam = '${d['about']}';
    return FamCut.noPic(fam, want) ? await FamCut.doIt(Fam(fam, maker: sid, pic: want), 'picok') : '';
  }
}

/// too long for a line at the bottom: a box that stays until it is read
Future<void> tellAsked(BuildContext context, String title, String t) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text(title),
        content: Text(t),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );

/// the yes of the owner, told to the person
Future<void> tellAllowed(Map<String, dynamic> d) {
  final k = '${d['kind']}', w = '${d['want']}';
  return sendNote(Sec.alerts, '${d['sid']}', '${d['name'] ?? ''}', {
    'rname': '✅ The app owner allowed the room name "$w". It is on your room now.',
    'rpic': '✅ The app owner allowed your room picture. It is on your room now.',
    'fname': '✅ The app owner allowed the family name "$w". Write it again in Me > Family and press Save.',
    'fpic': '✅ The app owner allowed your family picture. Choose it again in Me > Family.',
  }[k]!);
}
