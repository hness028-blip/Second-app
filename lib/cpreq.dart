// CP requests (owner 20 Dec): a CP card is a REQUEST. The other person gets an Accept / Reject box
// wherever they are in the app (even if they left the room), and in the private chat when it was sent there (owner 2 Jan).
// Accept = both get the CP; Reject = the sender gets the card back. Firestore 'cpreq' docs: {from, fromName, to, toName,
// type, card, st: wait|yes|no, why, seen, at}.
// ONE Love CP for a person, any number of the others. A CP ends only with its own Separation card: the phone of the one who
// ends it takes it off both public cards at once and leaves a note (cpend) that the other phone hears at once.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'cpfx.dart' show showCpCelebration;
import 'cplevel.dart' show CpPts;
import 'cplist.dart';
import 'notes.dart' show Sec, sendNote;
import 'social.dart' show publishNow;
import 'state.dart';
import 'roomplus.dart' show navKey;
import 'ui.dart' show Avatar;

/// 'Love CP', 'Brother CP' ...
String cpTitle(String type) => '${type == 'Couple' ? 'Love' : type} CP';

class CpReq {
  static final _subs = <StreamSubscription>[];
  static String _for = '';
  static final Set<String> _shown = {}, _taken = {};
  static CollectionReference<Map<String, dynamic>> get _all => Cloud.db.collection('cpreq');
  static CollectionReference<Map<String, dynamic>> get _ends => Cloud.db.collection('cpend');

  // ---- asking

  static Cp? get myLove => Me.cpl.where((x) => x.love).firstOrNull;
  static Cp? have(String uid, String name, String type) => Me.cpl.where((x) => x.type == type && x.isWith(uid, name)).firstOrNull;

  /// why I cannot offer this kind to the person of this card; '' = I can. Costs nothing.
  static String whyNot(String type, Map<String, dynamic> d) {
    final uid = '${d['uid'] ?? ''}', name = '${d['name'] ?? ''}', me = Cloud.user?.uid ?? '';
    if (uid.isEmpty) return 'This person was not found';
    if (uid == me) return 'You cannot have a CP with yourself';
    if (have(uid, name, type) != null) return 'You already have a ${cpTitle(type)} with $name';
    if (type != 'Couple') return '';
    final l = myLove;
    if (l != null) return 'You already have a Love CP with ${l.name}. Only one is allowed - end it with a Love Separation Card first';
    return loveOfOther(d, me, Me.name) ? '$name already has a Love CP with somebody else. Only one is allowed' : '';
  }

  /// this person has a Love CP, and not with me
  static bool loveOfOther(Map<String, dynamic> d, String uid, String name) => cpsIn(d).any((x) => x.love && !x.isWith(uid, name));

  /// my request of this kind to this person still has no answer
  static Future<bool> waits(String toUid, String type) async {
    try {
      final q = await _all.where('from', isEqualTo: Cloud.user!.uid).where('st', isEqualTo: 'wait').get().timeout(const Duration(seconds: 6));
      return q.docs.any((d) => d.data()['to'] == toUid && d.data()['type'] == type);
    } catch (_) {
      return false;
    }
  }

  /// the name of the new request; '' = not signed in
  static Future<String> send({required String toUid, required String toName, required String type, required String card, String toId = ''}) async {
    final me = Cloud.user?.uid ?? '';
    if (me.isEmpty || toUid.isEmpty) return '';
    final ref = _all.doc();
    await ref.set({
      'from': me, 'fromName': Me.name, 'fromPic': Me.pic, 'to': toUid, 'toName': toName,
      'type': type, 'card': card, 'st': 'wait', 'seen': false, 'at': FieldValue.serverTimestamp(),
    });
    unawaited(tellOwner(toName, toId, type, '$toName says yes or no'));
    return ref.id;
  }

  /// the owner sees every CP (1 Jan: who applied for what, with whom)
  static Future<void> tellOwner(String toName, String toId, String type, String more) =>
      sendNote(Sec.cp, '143', '', '${Me.name} (ID ${Me.shownId}) wants a $type CP with $toName${toId.isEmpty ? '' : ' (ID $toId)'}\n$more', quiet: true);

  // ---- my list

  static int _ms(Object? at) => at is Timestamp ? at.millisecondsSinceEpoch : 0;

  static void _add(Cp x) {
    final old = have(x.uid, x.name, x.type);
    x.fresh = old == null || x.at > old.at;
    cpAdd(Me.cpl, x);
    unawaited(_zero());
    Me.cpx.removeWhere((e) => e.startsWith('${x.uid}|${x.type}|')); // together again
    Me.save();
    unawaited(publishNow());
  }

  /// every new CP begins at level 0, also with somebody I had one with before (owner 2 Jan)
  static Future<void> _zero() async {
    final me = Cloud.user?.uid ?? '';
    for (final x in [...Me.cpl]) {
      if (me.isEmpty || !x.fresh || x.uid.isEmpty) continue;
      final at = x.at > 0 ? x.at : DateTime.now().millisecondsSinceEpoch;
      if (!await CpPts.begin(me, x.uid, x.type, at) || Cloud.user?.uid != me) continue;
      if (x.at <= at) x.fresh = false; // without internet: again at the next start
      await Me.save();
    }
  }

  /// This CP ends, for both, now. Paying is the caller's work (cpflow.dart).
  static Future<void> end(Cp x) async {
    Me.cpl.removeWhere((e) => e.type == x.type && e.isWith(x.uid, x.name));
    final now = DateTime.now().millisecondsSinceEpoch;
    if (x.uid.isNotEmpty) {
      Me.cpx = [
        '${x.uid}|${x.type}|$now',
        for (final e in Me.cpx)
          if (!e.startsWith('${x.uid}|${x.type}|') && now - (int.tryParse(e.split('|').last) ?? 0) < 30 * 86400000) e,
      ].take(20).toList();
    }
    await Me.save(); // my mic and my lines say it within a second
    try {
      // an older app ends EVERYTHING with a name it finds in 'from': it gets that only when nothing else is left between us
      final last = !Me.cpl.any((e) => e.isWith(x.uid, x.name));
      await _ends.add({
        if (last) 'to': x.name,
        if (last) 'from': Me.name,
        'fromName': Me.name,
        'toUid': x.uid,
        'fromUid': Cloud.user?.uid ?? '',
        'type': x.type,
        'at': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 8));
    } catch (_) {} // without internet it goes by itself later
    await cutCard(x.uid, x.name, Cloud.user?.uid ?? '', Me.name, x.type);
    await publishNow();
  }

  /// takes a CP off somebody's public card: their profile and card show it at once, also while their phone is off
  static Future<void> cutCard(String uid, String name, String withUid, String withName, String type) async {
    try {
      final d = await person(uid: uid, name: name);
      final sid = '${d?['sid'] ?? ''}';
      if (d == null || sid.isEmpty) return;
      await Cloud.db.collection('pub').doc(sid).update(cpCut(d, withUid, withName, type)).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  /// the newest public card, by uid, else by name; null = not found or no internet
  static Future<Map<String, dynamic>?> person({String uid = '', String name = ''}) async {
    if (uid.isEmpty && name.isEmpty) return null;
    final q = await Cloud.db.collection('pub').where(uid.isEmpty ? 'name' : 'uid', isEqualTo: uid.isEmpty ? name : uid).limit(1).get().timeout(const Duration(seconds: 8));
    return q.docs.isEmpty ? null : {...q.docs.first.data(), 'sid': q.docs.first.id};
  }

  /// Somebody ended a CP with me: every CP the note means goes, now.
  static void _ended(DocumentSnapshot<Map<String, dynamic>> s) {
    final m = s.data(), me = Cloud.user?.uid ?? '', to = '${m?['toUid'] ?? ''}';
    if (m == null || (to.isNotEmpty && to != me) || !_taken.add(s.id)) return; // for somebody else with my name
    final gone = cpEnded(Me.cpl, m, _ms(m['at']));
    if (gone.isNotEmpty) {
      Me.cpl.removeWhere(gone.contains);
      Me.save();
      unawaited(publishNow());
      final g = gone.first;
      _toast(gone.length == 1 ? 'Your ${cpTitle(g.type)} with ${g.name} has ended' : 'Your CPs with ${g.name} have ended');
    }
    s.reference.delete().catchError((_) {});
  }

  /// Who my partners are now: uid for the CPs of older apps, and new names. Once a day, and again while one is not known.
  static String _looked = '';
  static Future<void> lookUp() async {
    final me = Cloud.user?.uid ?? '', d = DateTime.now(), day = '$me/${d.year}-${d.month}-${d.day}';
    if (me.isEmpty || Me.cpl.isEmpty || _looked == day) return;
    _looked = day;
    var changed = false;
    for (final x in [...Me.cpl].take(40)) {
      try {
        var p = await person(uid: x.uid, name: x.name);
        // the old CP page also took an ID and kept it as the name
        if (p == null && x.uid.isEmpty && RegExp(r'^\d+$').hasMatch(x.name)) {
          final s = await Cloud.db.collection('pub').doc(x.name).get().timeout(const Duration(seconds: 8));
          if (s.exists) p = {...s.data()!, 'sid': s.id};
        }
        final u = '${p?['uid'] ?? ''}', n = '${p?['name'] ?? ''}';
        if (u.isEmpty || n.isEmpty || u == me || (x.uid == u && x.name == n)) continue;
        x.uid = u;
        x.rename(n);
        changed = true;
      } catch (_) {}
    }
    if (!changed || Cloud.user?.uid != me) return;
    final l = [...Me.cpl];
    Me.cpl.clear();
    for (final x in l) {
      cpAdd(Me.cpl, x);
    }
    await Me.save();
  }

  // ---- hearing

  /// start listening (safe to call again and again; it only starts once per signed-in user and name)
  static void start() {
    final me = Cloud.user?.uid ?? '', who = '$me/${Me.shownId}/${Me.name}';
    if (me.isEmpty) return;
    unawaited(lookUp());
    unawaited(_zero());
    if (_for == who) return;
    _for = who;
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    // requests sent to me
    _subs.add(_all.where('to', isEqualTo: me).where('st', isEqualTo: 'wait').snapshots().listen((q) {
      for (final d in q.docs) {
        if (_shown.add(d.id)) _ask(d.reference, d.data());
      }
    }, onError: (_) {}));
    // answers to my requests
    _subs.add(_all.where('from', isEqualTo: me).where('seen', isEqualTo: false).snapshots().listen((q) {
      for (final d in q.docs) {
        final m = d.data();
        if (m['st'] != 'wait' && _taken.add(d.id)) _answered(d.reference, m);
      }
    }, onError: (_) {}));
    // CPs that somebody ended: for my uid, and from older apps for my name (or my ID)
    void hear(Query<Map<String, dynamic>> q) => _subs.add(q.snapshots().listen((q) => q.docs.forEach(_ended), onError: (_) {}));
    hear(_ends.where('toUid', isEqualTo: me));
    hear(_ends.where('to', whereIn: {Me.name, Me.shownId}.toList()));
  }

  static void _answered(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> m) {
    final name = '${m['toName'] ?? ''}', uid = '${m['to'] ?? ''}', type = '${m['type'] ?? 'Couple'}', card = '${m['card'] ?? ''}';
    void back() {
      if (card.isNotEmpty) Me.bag[card] = Me.cards(card) + 1;
      Me.save();
    }

    final l = myLove;
    if (m['st'] == 'yes' && type == 'Couple' && l != null && !l.isWith(uid, name)) {
      // two people said yes to my Love card, one on an older app: the first one stays
      back();
      unawaited(end(Cp(uid: uid, name: name, type: type)));
      _toast('You already have a Love CP with ${l.name} - your card is back in your Bag');
    } else if (m['st'] == 'yes') {
      _add(Cp(uid: uid, name: name, type: type, at: _ms(m['at'])));
      _toast('$name accepted - you are now $type CP!');
    } else {
      back();
      _toast(m['why'] == 'love' ? '$name already has a Love CP - your card is back in your Bag' : '$name did not accept the CP card - your card is back in your Bag');
    }
    ref.update({'seen': true}).catchError((_) {});
  }

  static void _toast(String t) {
    final c = navKey.currentContext;
    if (c == null) return;
    ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(content: Text(t)));
  }

  /// My yes or no, from the box or from the private chat, counts once. '' = done, else the reason in clear words.
  static Future<String> answer(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> m, bool yes) async {
    final from = '${m['from'] ?? ''}', name = '${m['fromName'] ?? ''}', type = '${m['type'] ?? 'Couple'}', me = Cloud.user?.uid ?? '';
    if (me.isEmpty || m['to'] != me) return 'This request is not for you';
    var say = '', ok = yes;
    if (yes && type == 'Couple') {
      final l = myLove;
      if (l != null && !l.isWith(from, name)) {
        ok = false;
        say = 'You already have a Love CP with ${l.name}. Only one is allowed, so the card went back';
      } else {
        try {
          final d = await person(uid: from);
          if (d != null && loveOfOther(d, me, Me.name)) {
            ok = false;
            say = '$name already has a Love CP with somebody else, so the card went back';
          }
        } catch (_) {
          return 'No internet - try again';
        }
      }
    }
    try {
      final step = Cloud.db.runTransaction<bool>((t) async {
        if ((await t.get(ref)).data()?['st'] != 'wait') return false;
        t.update(ref, {'st': ok ? 'yes' : 'no', if (yes && !ok) 'why': 'love'});
        return true;
      });
      final first = await step.timeout(const Duration(seconds: 10), onTimeout: () {
        // it may still arrive: then the sender has the CP, and so must I
        step.then((v) {
          if (v && ok) _add(Cp(uid: from, name: name, type: type, at: _ms(m['at'])));
        }).catchError((_) {});
        throw TimeoutException('');
      });
      if (!first) return 'This request was already answered';
    } catch (_) {
      return 'No internet - try again';
    }
    if (!ok) return say;
    _add(Cp(uid: from, name: name, type: type, at: _ms(m['at'])));
    final c = navKey.currentContext;
    if (onAccepted != null) {
      onAccepted!(m); // the room shows it to everybody
    } else if (c != null && c.mounted) {
      showCpCelebration(c, name, Me.name, type);
    }
    return '';
  }

  static void _ask(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> m) {
    final c = navKey.currentContext;
    if (c == null) return;
    final from = (m['fromName'] ?? '').toString();
    final type = (m['type'] ?? 'Couple').toString();
    Future<void> say(BuildContext x, bool yes) async {
      Navigator.pop(x);
      final e = await answer(ref, m, yes);
      if (e.startsWith('No internet')) _shown.remove(ref.id); // it can still be answered in the private chat or at the next start
      if (e.isNotEmpty) _toast(e);
    }

    showDialog(
      context: c,
      barrierDismissible: false,
      builder: (x) => AlertDialog(
        backgroundColor: const Color(0xFF2A0F2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFFF7EB6))),
        title: const Text('CP request', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFFB3D1), fontWeight: FontWeight.w900)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.favorite_rounded, color: Color(0xFFFF3D7F), size: 56),
          const SizedBox(height: 8),
          Text('$from sent you a $type CP card.\nDo you accept?',
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
        actions: [
          TextButton(onPressed: () => say(x, false), child: const Text('Reject', style: TextStyle(color: Colors.white60))),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF3D7F)), onPressed: () => say(x, true), child: const Text('Accept')),
        ],
      ),
    );
  }

  /// the room I am in can show the CP celebration + chat line when I accept
  static void Function(Map<String, dynamic> req)? onAccepted;
}

/// The love card that shows on everyone's screen in the room when a CP card is played
/// (both pictures, hearts, "waiting for an answer").
class CpLoveCard extends StatefulWidget {
  final String fromName, fromPic, toName, toPic, type;
  final VoidCallback onDone;
  const CpLoveCard({super.key, required this.fromName, required this.fromPic, required this.toName, required this.toPic,
      required this.type, required this.onDone});
  @override
  State<CpLoveCard> createState() => _CpLoveCardState();
}

class _CpLoveCardState extends State<CpLoveCard> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget _dp(String name, String pic) => Container(
        padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFFE9A8), Color(0xFFFF7EB6)])),
        child: Avatar(name, pic: pic, size: 68, ring: false),
      );

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final t = a.value;
            final pop = Curves.elasticOut.transform((t / 0.2).clamp(0.0, 1.0));
            final out = t > 0.88 ? (1 - t) / 0.12 : 1.0;
            final beat = 1 + 0.12 * (0.5 + 0.5 * (t * 30 % 2 < 1 ? (t * 30 % 1) : 1 - (t * 30 % 1)));
            return Center(
              child: Opacity(
                opacity: out.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.3 + 0.7 * pop,
                  child: Container(
                    width: 300,
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color(0xFFFF7EB6), Color(0xFFB0145A), Color(0xFF4A0B2C)]),
                      border: Border.all(color: const Color(0xFFFFE9A8), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0xAAFF3D7F), blurRadius: 30, spreadRadius: 2)],
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${widget.type} CP Card', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8),
                          shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                      const SizedBox(height: 12),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _dp(widget.fromName, widget.fromPic),
                        Transform.scale(scale: beat, child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 44,
                            shadows: [Shadow(color: Color(0xFFFF3D7F), blurRadius: 18)])),
                        _dp(widget.toName, widget.toPic),
                      ]),
                      const SizedBox(height: 10),
                      Text('${widget.fromName}  ❤  ${widget.toName}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 15)),
                      const SizedBox(height: 4),
                      const Text('waiting for the answer...', style: TextStyle(color: Color(0xFFFFE9A8), fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

/// CP level-up show for the whole room: "A & B reached CP Lv.5" with a beating heart and sparkles
class CpLevelUp extends StatefulWidget {
  final String couple;
  final int level;
  final VoidCallback onDone;
  const CpLevelUp({super.key, required this.couple, required this.level, required this.onDone});
  @override
  State<CpLevelUp> createState() => _CpLevelUpState();
}

class _CpLevelUpState extends State<CpLevelUp> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 5000))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final t = a.value;
            final pop = Curves.elasticOut.transform((t / 0.25).clamp(0.0, 1.0));
            final out = t > 0.85 ? (1 - t) / 0.15 : 1.0;
            return Align(
              alignment: const Alignment(0, -0.15),
              child: Opacity(
                opacity: out.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.3 + 0.7 * pop,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Transform.scale(
                      scale: 1 + 0.15 * (0.5 + 0.5 * (t * 12 % 1)),
                      child: const Icon(Icons.favorite_rounded, size: 96, color: Color(0xFFFF3D7F),
                          shadows: [Shadow(color: Color(0xFFFF7EB6), blurRadius: 30)]),
                    ),
                    Text('CP Lv.${widget.level}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8),
                        shadows: [Shadow(color: Color(0xFFB0145A), blurRadius: 14), Shadow(color: Colors.black, blurRadius: 4)])),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(colors: [Color(0xEEFF7EB6), Color(0xEEB0145A)]),
                        border: Border.all(color: const Color(0xFFFFE9A8)),
                      ),
                      child: Text('${widget.couple} reached CP Lv.${widget.level}!',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 15)),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      );
}
