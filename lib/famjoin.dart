// Joining somebody's family (owner 1 Jan: "the family owner approves it himself, it does not come to me, but I see it").
// famjoin/<ID>_<ID of the family's maker>: {id, name, up, upName, fam, exp, st, at}; st = wait | ok | no | left.
// A family had no place on the server: it was only the name on its maker's phone. The maker is still the family; who
// joined is in these documents, and 'fam' in them is the name that counts for the people who joined.
// VStore 'famUp' = ID of the maker when I joined ('' = my own family); everybody sees it as pub/<ID>.famUp.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'famcontrol.dart' show FamCut;
import 'lvkeep.dart' show LvKeep;
import 'me.dart' show toast;
import 'notes.dart';
import 'roomplus.dart' show navKey;
import 'state.dart';
import 'ui.dart';
import 'vibe.dart' show VStore, famExpNow;

/// what the documents say about me: the family I am in (null = none that I joined)
Map<String, dynamic>? famOf(Iterable<Map<String, dynamic>> mine) {
  for (final d in mine) {
    if (d['st'] == 'ok') return d;
  }
  return null;
}

class FamJoin {
  static CollectionReference<Map<String, dynamic>> get all => Cloud.db.collection('famjoin');
  static String get up => '${VStore.d['famUp'] ?? ''}';

  static StreamSubscription? _sub;
  static String _for = '';

  /// my own requests, from any page: a yes puts the family on me, and when I am taken out it goes away
  static void start() {
    final me = Me.shownId;
    if (me.isEmpty || Cloud.user == null || _for == me) return;
    _for = me;
    _sub?.cancel();
    _sub = all.where('id', isEqualTo: me).snapshots().listen((q) async {
      await VStore.load();
      if (Me.shownId != me) return;
      final d = famOf([for (final x in q.docs) x.data()]);
      final fam = FamCut.shown('${d?['fam'] ?? ''}'); // the app owner may have removed it or changed its name
      if (d == null || (fam.isEmpty && '${d['fam'] ?? ''}'.isNotEmpty)) {
        // not from the phone's own store: without internet it can be empty
        if (up.isEmpty || q.metadata.isFromCache) return;
        await _clear();
        _say('You are not in that family any more');
        return;
      }
      final u = '${d['up']}';
      if (fam.isEmpty || (Me.family == fam && up == u)) return;
      final joined = up != u;
      Me.family = fam;
      VStore.d['famUp'] = u;
      if (joined) VStore.d['famExp'] = (d['exp'] as num?)?.toInt() ?? 0;
      LvKeep.family(fam, famExpNow(), fresh: joined);
      await Me.save();
      await VStore.save();
      if (joined) _say('You are in the family $fam now');
    }, onError: (_) => _for = '');
  }

  static Future<void> _clear() async {
    Me.family = '';
    VStore.d.removeWhere((k, _) => k.startsWith('fam'));
    await Me.save();
    await VStore.save();
  }

  static void _say(String t) {
    final c = navKey.currentContext;
    if (c != null) toast(c, t);
  }

  /// '' = sent
  static Future<String> ask(String up, String fam) async {
    if (Cloud.user == null) return 'Log in first';
    if (Me.family.isNotEmpty) return 'You are in the family ${Me.family}. Leave it first';
    if (up.isEmpty || up == Me.shownId) return 'This is your own family';
    if (FamCut.hidden(fam)) return 'This family was removed by the app owner';
    try {
      final old = [for (final d in (await all.where('id', isEqualTo: Me.shownId).get().timeout(const Duration(seconds: 10))).docs) d.data()];
      for (final d in old) {
        if (d['st'] == 'wait') return 'You already asked the family ${d['fam']}. Cancel that in Me > Family first';
      }
      final w = Cloud.db.batch();
      w.set(all.doc('${Me.shownId}_$up'), {'id': Me.shownId, 'name': Me.name, 'up': up, 'fam': fam, 'st': 'wait', 'at': FieldValue.serverTimestamp()});
      putNote(w, Sec.family, up, '', '${Me.name} (ID ${Me.shownId}) wants to join your family $fam');
      if (up != '143') {
        putNote(w, Sec.family, '143', '', '${Me.name} (ID ${Me.shownId}) asked to join the family $fam\nFamily owner: ID $up\nThe family owner answers, you only see it', quiet: true);
      }
      await w.commit().timeout(const Duration(seconds: 12));
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  /// the family's maker: yes or no
  static Future<String> answer(Map<String, dynamic> d, bool yes) async {
    final id = '${d['id']}', name = '${d['name'] ?? ''}';
    if ('${d['up']}' != Me.shownId) return 'Only the family owner answers';
    await VStore.load();
    if (yes && (Me.family.isEmpty || up.isNotEmpty)) return 'You have no family of your own now';
    if (yes && FamCut.hidden(Me.family)) return 'The app owner removed this family name';
    final fam = yes ? Me.family : '${d['fam']}';
    try {
      final ref = all.doc('${id}_${Me.shownId}');
      await Cloud.db.runTransaction((t) async {
        if ((await t.get(ref)).data()?['st'] != 'wait') throw 'This request is closed already';
        t.update(ref, {'st': yes ? 'ok' : 'no', 'fam': fam, if (yes) 'exp': famExpNow(), 'doneAt': FieldValue.serverTimestamp()});
      }).timeout(const Duration(seconds: 15));
      unawaited(sendNote(Sec.family, id, name, yes ? '✅ You are in the family $fam now.' : 'Your request to join the family $fam was not approved.'));
      if (Me.shownId != '143') {
        unawaited(sendNote(Sec.family, '143', '', '$name (ID $id) ${yes ? 'is in the family $fam now' : 'was not taken into the family $fam'}\nAnswered by: ${Me.name} (ID ${Me.shownId})', quiet: true));
      }
      return '';
    } catch (e) {
      return e is String ? e : 'No answer from the server - try again';
    }
  }

  /// somebody is out: he left, or the family's maker took him out; also takes a waiting request back. '' = done
  static Future<String> out(String id, String up) async {
    try {
      await all.doc('${id}_$up').set({'st': 'left', 'doneAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      if (id == Me.shownId && FamJoin.up == up) await _clear();
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  /// I make a family of my own: my waiting requests end first, or a late yes would replace it
  static Future<String> cancelMine() async {
    try {
      final q = await all.where('id', isEqualTo: Me.shownId).get().timeout(const Duration(seconds: 10));
      for (final d in q.docs) {
        if (d.data()['st'] == 'wait') await d.reference.set({'st': 'left'}, SetOptions(merge: true)).timeout(const Duration(seconds: 10));
      }
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  /// my family got a new name ([fam]), or there is none any more (''): everybody who joined follows
  static Future<void> changed(String fam) async {
    final q = await all.where('up', isEqualTo: Me.shownId).get().timeout(const Duration(seconds: 12));
    for (final d in q.docs) {
      final st = d.data()['st'];
      if (st != 'ok' && st != 'wait') continue;
      await d.reference.set(fam.isEmpty ? {'st': 'left'} : {'fam': fam}, SetOptions(merge: true));
    }
  }
}

/// on the profile of somebody with a family: ask to join it
class FamApply extends StatefulWidget {
  final String up, fam;
  const FamApply({super.key, required this.up, required this.fam});
  @override
  State<FamApply> createState() => _FamApplyState();
}

class _FamApplyState extends State<FamApply> {
  bool busy = false, sent = false;

  Future<void> _go() async {
    setState(() => busy = true);
    final e = await FamJoin.ask(widget.up, widget.fam);
    if (!mounted) return;
    setState(() {
      busy = false;
      sent = e.isEmpty;
    });
    toast(context, e.isEmpty ? 'Sent. The family owner answers' : e);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: SizedBox(width: double.infinity, child: FilledButton(onPressed: busy || sent ? null : _go, child: Text(sent ? 'Waiting for the family owner' : 'Apply to join'))),
      );
}

/// Family page of the maker: who wants in, and who joined (out with one press)
class FamPeople extends StatefulWidget {
  const FamPeople({super.key});
  @override
  State<FamPeople> createState() => _FamPeopleState();
}

class _FamPeopleState extends State<FamPeople> {
  late final _s = FamJoin.all.where('up', isEqualTo: FamJoin.up.isEmpty ? Me.shownId : FamJoin.up).snapshots();
  final busy = <String>{};

  Future<void> _do(String key, Future<String> Function() f) async {
    if (!busy.add(key)) return;
    setState(() {});
    final e = await f();
    if (!mounted) return;
    setState(() => busy.remove(key));
    if (e.isNotEmpty) toast(context, 'Not done: $e');
  }

  Future<void> _out(String key, Map<String, dynamic> d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Take out of the family?'),
        content: Text('${d['name']} (ID ${d['id']})'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Take out')),
        ],
      ),
    );
    if (ok == true && mounted) await _do(key, () => FamJoin.out('${d['id']}', '${d['up']}'));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _s,
        builder: (_, s) {
          final mine = FamJoin.up.isEmpty;
          final l = [for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) (d.id, d.data())];
          return Column(children: [
            if (mine)
              for (final (k, d) in l)
                if (d['st'] == 'wait')
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Avatar('${d['name']}', size: 40, ring: false),
                    title: Text('${d['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text('ID ${d['id']} wants to join', style: const TextStyle(color: kGold)),
                    trailing: Wrap(spacing: 4, children: [
                      TextButton(onPressed: busy.contains(k) ? null : () => _do(k, () => FamJoin.answer(d, false)), child: const Text('Refuse')),
                      FilledButton(onPressed: busy.contains(k) ? null : () => _do(k, () => FamJoin.answer(d, true)), child: const Text('Approve')),
                    ]),
                  ),
            for (final (k, d) in l)
              if (d['st'] == 'ok')
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Avatar('${d['name']}', size: 40, ring: false),
                  title: Text('${d['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('ID ${d['id']}', style: const TextStyle(color: kSub)),
                  trailing: mine ? IconButton(tooltip: 'Take out', onPressed: busy.contains(k) ? null : () => _out(k, d), icon: const Icon(Icons.close_rounded, color: kSub)) : const Pill('Member', kCard2),
                ),
          ]);
        },
      );
}

/// no family yet: my request that waits, with a way to take it back
class FamWaiting extends StatefulWidget {
  const FamWaiting({super.key});
  @override
  State<FamWaiting> createState() => _FamWaitingState();
}

class _FamWaitingState extends State<FamWaiting> {
  late final _s = FamJoin.all.where('id', isEqualTo: Me.shownId).snapshots();
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _s,
        builder: (_, s) => Column(children: [
          for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
            if (d.data()['st'] == 'wait')
              ListTile(
                leading: const Icon(Icons.hourglass_top_rounded, color: kGold),
                title: Text('You asked to join ${d.data()['fam']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('The family owner answers', style: TextStyle(color: kSub)),
                trailing: TextButton(
                    onPressed: () async {
                      final e = await FamJoin.out(Me.shownId, '${d.data()['up']}');
                      if (e.isNotEmpty && context.mounted) toast(context, e);
                    },
                    child: const Text('Cancel')),
              ),
        ]),
      );
}
