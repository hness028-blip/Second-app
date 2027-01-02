// Posts (owner 25 Dec): nobody gets a power without the owner seeing it. A person applies ("Apply to be Host / Agent / BD ..."):
// picks the post, writes the ID of the person above, and the request goes to the owner. Only his Approve puts the post on the
// ID - and with every post the ID goes on hosting (Host) too. Staff who want to give a post send the same request.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:shared_preferences/shared_preferences.dart';

import 'banpower.dart' show BanPower, serverApproves;
import 'cloud.dart';
import 'notes.dart';
import 'ledger.dart' show Ledger;
import 'guard.dart' show Guard;
import 'me.dart' show myRoles, toast;
import 'owner.dart' show Owner, kStaffRoles;
import 'powers.dart' show mayGive, kPowersBelow, postsBelow;
import 'state.dart';
import 'teamshare.dart' show kTeamShare, shareTitle;
import 'ui.dart';

/// posts people can apply for, the small ones first (CEO and Co-Owner only the owner gives himself)
final List<String> kApplyRoles = [for (final r in kStaffRoles.reversed) if (r != 'CEO' && r != 'Co-Owner' && r != 'Official') r]
  ..sort((a, b) => a == 'Host' ? -1 : (b == 'Host' ? 1 : 0));

class Posts {
  static CollectionReference<Map<String, dynamic>> get all => Cloud.db.collection('applies');

  /// who came in under whom through an approved request: teamapp/<ID above>.ids
  static Future<List<String>> under(String id) async => (await link(id)).$1;

  /// (came in through a request, left the team)
  static Future<(List<String>, Set<String>)> link(String id) async {
    try {
      final d = (await Cloud.db.collection('teamapp').doc(id).get().timeout(const Duration(seconds: 8))).data();
      final gone = {for (final e in ((d?['gone'] as Map?) ?? const {}).entries) if (e.value == true) '${e.key}', ...await _due('up', id)};
      return ([for (final e in ((d?['ids'] as Map?) ?? const {}).entries) if (e.value != null && !gone.contains('${e.key}')) '${e.key}'], gone);
    } catch (_) {
      return (const <String>[], const <String>{});
    }
  }

  // ---- leave (owner 25 Dec): a host asks to leave. The ID stays a host and can apply under somebody else.
  // Owner 1 Jan: only he lets somebody go. An agency that wants somebody out asks him too (askLeave with an ID).
  static CollectionReference<Map<String, dynamic>> get leaves => Cloud.db.collection('leaves');

  /// in whose teams this ID is
  static Future<List<String>> above(String id) async {
    final db = Cloud.db;
    final a = await db.collection('teamapp').where('ids.$id', isGreaterThan: '').get().timeout(const Duration(seconds: 10));
    final b = await db.collection('teams').where('ids', arrayContains: id).get().timeout(const Duration(seconds: 10));
    final out = <String>[];
    for (final u in {for (final d in a.docs) d.id, for (final d in b.docs) d.id}) {
      if (!(await link(u)).$2.contains(id)) out.add(u);
    }
    return out;
  }

  /// everybody above this ID, up to the top of its line
  static Future<Set<String>> line(String id) async {
    final out = <String>{};
    var step = [id];
    for (var n = 0; n < 8 && step.isNotEmpty; n++) {
      final next = <String>[];
      for (final x in step) {
        for (final u in await above(x)) {
          if (u != id && out.add(u)) next.add(u);
        }
      }
      step = next;
    }
    return out;
  }

  /// the line in words, from the ID up to its CEO: (IDs, 'Agency Ali (ID 1) > BD Sara (ID 2) > ...'). For complaints
  static Future<(List<String>, String)> lineText(String id) async {
    try {
      final got = <(int, String, String)>[];
      const order = ['Agent', 'Agency', 'BD', 'Super BD', 'Manager', 'Super Manager', 'CEO'];
      for (final u in await line(id)) {
        final d = await card(u);
        final t = shareTitle([for (final r in (d?['roles'] as List?) ?? const []) '$r']);
        got.add((order.indexOf(t), u, '${t.isEmpty ? 'Staff' : t} ${d?['name'] ?? ''} (ID $u)'));
      }
      got.sort((a, b) => a.$1.compareTo(b.$1));
      return ([for (final g in got) g.$2], got.isEmpty ? 'in no team' : [for (final g in got) g.$3].join(' > '));
    } catch (_) {
      return (const <String>[], 'team not loaded');
    }
  }

  /// nobody answered for 8 days: the leave happens by itself (owner 25 Dec). There is no clock on the server, so the first
  /// phone that looks - the host's, the agency's or the owner's - does it. Returns the IDs that are out.
  static const leaveDays = 8;
  static Future<Set<String>> _due(String field, String id) async {
    final out = <String>{};
    try {
      final q = await leaves.where(field, isEqualTo: id).get().timeout(const Duration(seconds: 8));
      for (final d in q.docs) {
        final m = d.data(), at = m['at'];
        if (m['st'] != 'wait' || at is! Timestamp || DateTime.now().difference(at.toDate()).inDays < leaveDays) continue;
        out.add('${m['id']}');
        unawaited(release('${m['id']}', '${m['up']}', name: '${m['name'] ?? ''}'));
      }
    } catch (_) {}
    return out;
  }

  /// at app start: my own leave that is due
  static Future<void> myDue() async => Me.shownId.isEmpty ? null : await _due('id', Me.shownId);

  /// I want to leave the team of [up]; with [id]: I am that agency and want this person out. '' = sent
  static Future<String> askLeave(String up, String why, {String id = '', String name = ''}) async {
    final other = id.isNotEmpty && id != Me.shownId, who = other ? id : Me.shownId, whoName = other ? name : Me.name;
    try {
      final w = Cloud.db.batch();
      w.set(leaves.doc('${who}_$up'), {
        'id': who, 'name': whoName, 'by': Me.shownId, 'up': up, 'why': why, 'st': 'wait', 'at': FieldValue.serverTimestamp(),
      });
      final t = '$whoName (ID $who) ${other ? 'should' : 'wants to'} leave the team of ID $up${other ? '\nAsked by: ${Me.name} (ID ${Me.shownId}), not by the person' : ''}${why.isEmpty ? '' : '\n"$why"'}';
      putNote(w, Sec.posts, up, '', '$t\nThe app owner decides. Without an answer it happens by itself after $leaveDays days');
      if (up != '143') putNote(w, Sec.posts, '143', '', t);
      await w.commit().timeout(const Duration(seconds: 12));
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  /// out of the team of [up] right now. '' = done
  static Future<String> release(String id, String up, {String name = ''}) async {
    try {
      final w = Cloud.db.batch();
      w.set(Cloud.db.collection('teamapp').doc(up), {'gone': {id: true}, 'ids': {id: FieldValue.delete()}}, SetOptions(merge: true));
      w.set(leaves.doc('${id}_$up'), {'id': id, 'name': name, 'up': up, 'st': 'ok', 'doneBy': Me.shownId, 'doneAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      await w.commit().timeout(const Duration(seconds: 12));
      Ledger.log('Post', '$name (ID $id) left the team of ID $up', who: [id, up]);
      unawaited(sendNote(Sec.posts, id, name, '✅ You left the team of ID $up. You can apply under somebody else now (Me > Host, Agency, BD: apply).'));
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  static Future<String> refuseLeave(Map<String, dynamic> d) async {
    try {
      await leaves.doc('${d['id']}_${d['up']}').set({'st': 'no', 'doneBy': Me.shownId, 'doneAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      unawaited(sendNote(Sec.posts, '${d['id']}', '${d['name'] ?? ''}', 'Your request to leave the team of ID ${d['up']} was not approved.'));
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  static Future<Map<String, dynamic>?> card(String id) async =>
      (await Cloud.db.collection('pub').doc(id).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10))).data();

  /// the posts I have, from the server too: right after a login or an update this phone does not know them yet, and an ID
  /// "without a post" would see the whole list (owner 31 Dec). null = no answer, so nobody can say what is below me.
  static Future<Set<String>?> mine() async {
    final out = {...myRoles()};
    if (Me.isOwner) return out;
    var known = out.isNotEmpty;
    try {
      final r = await Guard.post('/ban/team', {'dev': Guard.dev, 'id': Me.uid, 'sid': Me.shownId}).timeout(const Duration(seconds: 12));
      if (r['ok'] == true) {
        known = true;
        out.addAll([for (final x in (r['roles'] as List?) ?? const []) '$x']);
      }
    } catch (_) {}
    return known ? out : null;
  }

  /// what the owner reads: who, which post, under whom, and who asked for it (notes.dart askOf knows the first line)
  static String askText({required String name, required String id, required String role, required String up, required String upName, required List<String> upRoles,
          required String by, required String byName, String note = ''}) =>
      '$name (ID $id) wants to be $role\nUnder: $upName (ID $up, ${upRoles.join(', ')})\n'
      '${by == id ? 'Asked by himself / herself' : 'Asked by: $byName (ID $by), not by the person'}${note.isEmpty ? '' : '\n"$note"'}';

  /// '' = sent, else the reason in clear words. [id] = who gets the post, [up] = the ID above.
  static Future<String> ask({required String id, required String role, required String up, String note = '', bool byUp = false}) async {
    if (Cloud.user == null) return 'Log in first';
    if (!RegExp(r'^\d+$').hasMatch(id) || !RegExp(r'^\d+$').hasMatch(up)) return 'Write the ID number';
    if (id == up) return 'Write the ID of the person above, not the same ID';
    final have = Me.isOwner ? const <String>{} : await mine() ?? const {'Host'};
    if (!Me.isOwner && !postsBelow(have).contains(role)) return '$role: only the owner gives it';
    try {
      final who = await card(id);
      if (who == null) return 'ID $id was not found';
      if (!Me.isOwner && id != Me.shownId) {
        final no = mayGive(have, role, [for (final r in (who['roles'] as List?) ?? const []) '$r']);
        if (no.isNotEmpty) return 'Not sent: $no';
      }
      // already a host (or another post), but in nobody's team: may come in under somebody
      if (((who['roles'] as List?) ?? const []).contains(role)) {
        final a = await above(id);
        if (a.isNotEmpty) return 'ID $id is already $role in the team of ID ${a.first} - leave there first';
      }
      // every line is separate (owner 27 Dec): a manager can do nothing with the hosts, agencies and BDs of another manager
      final team = up == '143' ? const <String>[] : await above(id);
      if (team.isNotEmpty && !team.contains(up) && !(await line(id)).contains(up)) {
        return 'ID $id is in the team of ID ${team.first}. Another team can not do anything with this ID - it has to leave there first';
      }
      final u = await card(up);
      if (u == null) return 'ID $up was not found';
      final ur = up == '143' ? const ['Owner'] : [for (final r in (u['roles'] as List?) ?? const []) '$r'];
      if (ur.isEmpty) return 'ID $up has no post - copy the ID of your agent, BD, manager or the owner';
      // like a tree: only a higher post can have a lower one under it, never the same post or a higher one
      final top = shareTitle(ur);
      if (up != '143' && top.isNotEmpty && kTeamShare.containsKey(role)) {
        final rank = kTeamShare.keys.toList(); // CEO first
        if (role == top || rank.indexOf(role) < rank.indexOf(top)) return 'A $role can not stand under a $top - take the ID of a higher post';
      }
      final ref = all.doc('${id}_${role.replaceAll(' ', '')}');
      final old = (await ref.get()).data();
      if (old?['st'] == 'wait') return 'This request is already waiting for the owner';
      // the request and the owner's message are one step: he never misses one (owner 1 Jan: everything anybody applies for comes to me)
      final w = Cloud.db.batch();
      w.set(ref, {
        'id': id, 'name': (who['name'] ?? '').toString(), 'role': role, 'up': up, 'upName': (u['name'] ?? '').toString(), 'upRoles': ur,
        'note': note, 'by': Me.shownId, 'byName': Me.name, 'byUp': byUp, 'st': 'wait', 'at': FieldValue.serverTimestamp(),
      });
      putNote(w, Sec.posts, '143', '', askText(name: '${who['name'] ?? ''}', id: id, role: role, up: up, upName: '${u['name'] ?? ''}', upRoles: ur, by: Me.shownId, byName: Me.name, note: note));
      await w.commit().timeout(const Duration(seconds: 12));
      Ledger.log('Post', '${who['name'] ?? ''} (ID $id) asked to be $role under ${u['name'] ?? ''} (ID $up)', who: [id, up]);
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }

  static Future<String> _pass() async => Owner.pass.isNotEmpty ? Owner.pass : ((await SharedPreferences.getInstance()).getString('banPass') ?? '');

  /// owner: the posts all IDs have now (server list). null = no answer
  static Future<Map<String, List<String>>?> staff() async {
    final r = await Guard.post('/ban/staff', {'pass': await _pass()}).timeout(const Duration(seconds: 15));
    if (r['ok'] != true) return null;
    return {for (final e in ((r['staff'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'.split(', ').where((x) => x.isNotEmpty).toList()};
  }

  /// a post with everything under it (owner 25 Dec: whoever has a big post gets the smaller ones - and their centers - by
  /// themselves). Selling posts only come with another selling post: those need stock and a PIN from the owner.
  static Set<String> full(Iterable<String> roles) => {
        for (final r in roles) ...[
          r,
          for (final b in kPowersBelow[r] ?? const <String>[])
            if (b != 'CEO' && b != 'Co-Owner' && b != 'Official' && (!b.contains('Reseller') || r.contains('Reseller'))) b
        ],
        'Host',
      };

  /// owner: puts these posts on an ID, always together with Host. '' = done
  static Future<String> put(String id, Iterable<String> roles) async {
    final s = full(roles);
    final list = [for (final r in kStaffRoles) if (s.contains(r)) r];
    final r = await Guard.post('/ban/role', {'pass': await _pass(), 'id': id, 'roles': list}).timeout(const Duration(seconds: 15));
    if (r['ok'] != true) return (r['error'] ?? 'error').toString();
    try {
      await Cloud.db.collection('pub').doc(id).set({'roles': list}, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
    } catch (_) {}
    return '';
  }

  /// owner: yes or no
  static Future<String> answer(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> d, bool yes) async {
    final id = '${d['id']}', role = '${d['role']}', up = '${d['up']}';
    try {
      if (!Me.isOwner) {
        // somebody the owner lent this to (banpower.dart). The server looks again whether it is ticked for him
        final no = await BanPower.check('ok:$role', id);
        if (no.isNotEmpty) return no;
      }
      if (yes && !Me.isOwner) {
        if (d['byUp'] == true && '${d['by']}' != '143') {
          final no = mayGive([for (final r in ((await card('${d['by']}'))?['roles'] as List?) ?? const []) '$r'], role, const []);
          if (no.isNotEmpty) return 'ID ${d['by']} may not give this: $no';
        }
        final r = await Guard.post('/ban/approve', {'tok': await Cloud.user?.getIdToken().timeout(const Duration(seconds: 8)) ?? '', 'give': id, 'role': role}).timeout(const Duration(seconds: 15));
        if (r['ok'] != true) return '${r['error'] ?? 'error'}';
        if (r['roles'] is List) {
          try {
            await Cloud.db.collection('pub').doc(id).set({'roles': r['roles']}, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
          } catch (_) {}
        }
      }
      if (yes && Me.isOwner) {
        final now = await staff();
        if (now == null) return 'Put your password in the Owner Panel first';
        // sent by somebody for another ID, maybe from an old app: only a post below his own (server list)
        final by = '${d['by']}';
        if (d['byUp'] == true && by != '143') {
          final no = mayGive(now[by] ?? [for (final r in (d['upRoles'] as List?) ?? const []) '$r'], role, now[id] ?? const []);
          if (no.isNotEmpty) return 'ID $by may not give this: $no. If you want it yourself: Owner Panel > powers';
        }
        final e = await put(id, [...?now[id], role]);
        if (e.isNotEmpty) return e;
      }
      if (yes) {
        // one ID = one team: with the new place the old one ends
        if (up != '143') {
          for (final o in await above(id)) {
            if (o != up) await Cloud.db.collection('teamapp').doc(o).set({'ids': {id: FieldValue.delete()}, 'gone': {id: true}}, SetOptions(merge: true));
          }
        }
        if (up != '143') await Cloud.db.collection('teamapp').doc(up).set({'ids': {id: role}, 'gone': {id: FieldValue.delete()}}, SetOptions(merge: true));
      }
      await ref.set({'st': yes ? 'ok' : 'no', 'doneAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      Ledger.log('Post', '${d['name'] ?? ''} (ID $id): $role ${yes ? 'APPROVED' : 'refused'}, under ID $up', who: [id, up]);
      unawaited(sendNote(Sec.posts, id, '${d['name'] ?? ''}',
          yes ? '✅ Your request is approved: you are $role now${role == 'Host' ? '' : ', and your ID is on hosting too'}.' : 'Your request to be $role was not approved.'));
      if (!Me.isOwner) unawaited(sendNote(Sec.posts, '143', '', '${yes ? '✅' : '✖️'} ${Me.name} (ID ${Me.shownId}) ${yes ? 'approved' : 'refused'} ${d['name'] ?? ''} (ID $id) as $role, under ID $up'));
      // who asked for somebody else hears it too
      if (d['by'] != null && '${d['by']}' != id) {
        unawaited(sendNote(Sec.posts, '${d['by']}', '${d['byName'] ?? ''}',
            yes ? '✅ Approved: ${d['name'] ?? ''} (ID $id) is $role now, as you asked.' : 'Not approved: ${d['name'] ?? ''} (ID $id) as $role.'));
      }
      return '';
    } catch (_) {
      return 'No answer from the server - try again';
    }
  }
}

/// everybody: apply for a post
class ApplyPage extends StatefulWidget {
  final String role;
  const ApplyPage({super.key, this.role = 'Host'});
  @override
  State<ApplyPage> createState() => _ApplyPageState();
}

class _ApplyPageState extends State<ApplyPage> {
  late String role = widget.role;
  final up = TextEditingController(), note = TextEditingController();
  String msg = '';
  bool busy = false, good = false, asked = Me.isOwner;
  Set<String>? _srv;

  @override
  void initState() {
    super.initState();
    if (asked) return;
    Posts.mine().then((v) {
      if (!mounted) return;
      setState(() {
        asked = true;
        _srv = v ?? const {'Host'}; // no answer: only the smallest post, never the whole list
      });
    });
  }

  @override
  void dispose() {
    up.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      busy = true;
      msg = '';
    });
    final e = await Posts.ask(id: Me.shownId, role: role, up: up.text.trim(), note: note.text.trim());
    if (!mounted) return;
    setState(() {
      busy = false;
      good = e.isEmpty;
      msg = e.isEmpty ? 'Sent. The owner looks at it - you get a message when it is decided.' : e;
    });
  }

  @override
  Widget build(BuildContext context) {
    final have = myRoles(), may = !asked ? const <String>{} : (Me.isOwner ? null : postsBelow(_srv ?? have));
    return Scaffold(
      appBar: AppBar(title: const Text('Apply for a post')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${Me.name}  ·  ID ${Me.shownId}${have.isEmpty ? '' : '\nYou have: ${have.join(', ')}'}', style: const TextStyle(color: kSub)),
        const SizedBox(height: 16),
        const Text('1. What do you want to be?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        if (!asked) const LinearProgressIndicator(minHeight: 2),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final r in kApplyRoles)
            if (may == null || may.contains(r)) ChoiceChip(label: Text(r), selected: role == r, onSelected: (_) => setState(() => role = r)),
        ]),
        const SizedBox(height: 18),
        const Text('2. ID of the person above you', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 4),
        const Text('Copy the ID of your agent, BD, manager or the owner and paste it here.', style: TextStyle(color: kSub, fontSize: 13)),
        const SizedBox(height: 8),
        TextField(
          controller: up,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: 'ID number',
            filled: true,
            fillColor: kCard2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            suffixIcon: IconButton(
              icon: const Icon(Icons.content_paste_rounded, color: kGold),
              onPressed: () async {
                final t = (await Clipboard.getData('text/plain'))?.text ?? '';
                final n = RegExp(r'\d+').firstMatch(t)?[0] ?? '';
                if (n.isNotEmpty) up.text = n;
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: note,
          maxLines: 2,
          maxLength: 200,
          decoration: InputDecoration(
            hintText: 'About you (if you want): country, language, when you come',
            filled: true,
            fillColor: kCard2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 50,
          child: FilledButton(
            onPressed: busy || !asked ? null : _send,
            child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text('Apply to be $role', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
        ),
        if (msg.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(msg, style: TextStyle(color: good ? const Color(0xFF3DDC97) : const Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
          ),
        const LeaveBox(),
        const SizedBox(height: 22),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Posts.all.where('id', isEqualTo: Me.shownId).snapshots(),
          builder: (_, s) {
            final l = s.data?.docs ?? const [];
            if (l.isEmpty) return const SizedBox.shrink();
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('My requests', style: TextStyle(fontWeight: FontWeight.w900)),
              for (final d in l)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${d['role']}'),
                  subtitle: Text('Under ID ${d['up']}', style: const TextStyle(color: kSub)),
                  trailing: Text(d['st'] == 'wait' ? 'Waiting' : (d['st'] == 'ok' ? 'Approved' : 'Not approved'),
                      style: TextStyle(fontWeight: FontWeight.w800, color: d['st'] == 'ok' ? const Color(0xFF3DDC97) : (d['st'] == 'wait' ? kGold : kSub))),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}

/// owner: every request for a post, Approve or Refuse
class PostRequestsPage extends StatefulWidget {
  const PostRequestsPage({super.key});
  @override
  State<PostRequestsPage> createState() => _PostRequestsPageState();
}

class _PostRequestsPageState extends State<PostRequestsPage> {
  final busy = <String>{};
  late final _s = Posts.all.where('st', isEqualTo: 'wait').snapshots();
  bool all = false;

  Future<void> _do(QueryDocumentSnapshot<Map<String, dynamic>> d, bool yes) async {
    if (!busy.add(d.id)) return;
    setState(() {});
    final e = await Posts.answer(d.reference, d.data(), yes);
    if (!mounted) return;
    setState(() => busy.remove(d.id));
    toast(context, e.isEmpty ? (yes ? '${d['name']} is ${d['role']} now' : 'Refused') : 'Not done: $e');
  }

  /// a request that somebody sent for another ID, for a post that is not below his own (old apps still let him)
  static String _over(Map<String, dynamic> d) =>
      d['byUp'] == true && '${d['by']}' != '143' ? mayGive([for (final r in (d['upRoles'] as List?) ?? const []) '$r'], '${d['role']}', const []) : '';

  /// people who got their post before: on hosting too
  Future<void> _hostAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Hosting and lower posts for everybody?'),
        content: const Text('Every ID that already has a post (Manager, BD, Agent ...) gets Host and the smaller posts under it too, with their centers. They get targets and a salary for them.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => all = true);
    var n = 0, bad = 0;
    try {
      final s = await Posts.staff();
      if (s == null) throw 'password';
      for (final e in s.entries) {
        if (e.key == '143' || e.value.isEmpty || e.value.toSet().containsAll(Posts.full(e.value))) continue;
        (await Posts.put(e.key, e.value)).isEmpty ? n++ : bad++;
      }
      if (mounted) toast(context, 'Done: $n IDs${bad > 0 ? ', $bad not - try again' : ''}');
    } catch (_) {
      if (mounted) toast(context, n == 0 ? 'Not done - open the Owner Panel once and check your password' : '$n done, then no answer - tap again');
    }
    if (mounted) setState(() => all = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Requests for posts')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _s,
          builder: (_, s) {
            // who got only some approvals from the owner sees only those, and never the own request
            final l = [for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) if (Me.isOwner || (serverApproves && BanPower.has('ok:${d['role']}') && '${d['id']}' != Me.shownId)) d]..sort((a, b) {
                final x = a.data()['at'], y = b.data()['at'];
                return x is Timestamp && y is Timestamp ? y.compareTo(x) : 0;
              });
            return ListView(padding: const EdgeInsets.all(12), children: [
              if (s.hasError) Text('Could not load: ${s.error}', style: const TextStyle(color: kSub)),
              if (Me.isOwner) const _OwnerLeave(),
              if (BanPower.has('leave')) const LeaveList(all: true),
              if (s.hasData && l.isEmpty) const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('No requests', style: TextStyle(color: kSub)))),
              for (final d in l)
                Card(
                  color: kCard2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${d['name']}  (ID ${d['id']})', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                      Text('wants to be ${d['role']}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800, fontSize: 15)),
                      Text('Approve gives: ${Posts.full(['${d['role']}']).join(', ')}', style: const TextStyle(color: kSub, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text('Under: ${d['upName']} (ID ${d['up']}) - ${((d['upRoles'] as List?) ?? const []).join(', ')}', style: const TextStyle(color: kSub)),
                      if (d['byUp'] == true) Text('Sent by ID ${d['by']}, not by the person', style: const TextStyle(color: kSub)),
                      if (_over(d.data()).isNotEmpty) Text('Not allowed: ${_over(d.data())}', style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w800)),
                      if ('${d['note']}'.isNotEmpty) Text('"${d['note']}"', style: const TextStyle(color: kSub)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: busy.contains(d.id) ? null : () => _do(d, false), child: const Text('Refuse'))),
                        const SizedBox(width: 10),
                        Expanded(child: FilledButton(onPressed: busy.contains(d.id) || _over(d.data()).isNotEmpty ? null : () => _do(d, true), child: Text(busy.contains(d.id) ? '...' : 'Approve'))),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 20),
              if (Me.isOwner) OutlinedButton.icon(
                onPressed: all ? null : _hostAll,
                icon: const Icon(Icons.mic_rounded, color: kGold),
                label: Text(all ? 'Working...' : 'Everybody who has a post: add hosting + lower posts'),
              ),
            ]);
          },
        ),
      );
}

/// host: in whose team am I, and a button to ask for leave
class LeaveBox extends StatefulWidget {
  const LeaveBox({super.key});
  @override
  State<LeaveBox> createState() => _LeaveBoxState();
}

class _LeaveBoxState extends State<LeaveBox> {
  List<String> up = [];
  final sent = <String>{};

  @override
  void initState() {
    super.initState();
    Posts.above(Me.shownId).then((v) {
      if (mounted) setState(() => up = v);
    }).catchError((_) {});
  }

  Future<void> _ask(String u) async {
    final why = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Ask for leave?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('You leave the team of ID $u as soon as the app owner says yes - and by yourself after ${Posts.leaveDays} days. You stay a host.'),
          TextField(controller: why, maxLength: 150, decoration: const InputDecoration(hintText: 'Why (if you want)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true) return;
    final e = await Posts.askLeave(u, why.text.trim());
    if (!mounted) return;
    if (e.isEmpty) setState(() => sent.add(u));
    toast(context, e.isEmpty ? 'Sent' : e);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final u in up)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.groups_rounded, color: kGold),
            title: Text('You are in the team of ID $u'),
            trailing: sent.contains(u) ? const Text('Waiting', style: TextStyle(color: kGold)) : OutlinedButton(onPressed: () => _ask(u), child: const Text('Leave')),
          ),
      ]);
}

/// people who asked for leave. The app owner sees everybody and decides, the agency owner sees his own team
class LeaveList extends StatefulWidget {
  /// every request, to be answered: the app owner, or somebody he lent it to
  final bool all;
  const LeaveList({super.key, this.all = false});
  @override
  State<LeaveList> createState() => _LeaveListState();
}

class _LeaveListState extends State<LeaveList> {
  late final bool all = Me.isOwner || (widget.all && BanPower.has('leave'));
  late final _s = (all ? Posts.leaves.where('st', isEqualTo: 'wait') : Posts.leaves.where('up', isEqualTo: Me.shownId)).snapshots();
  final busy = <String>{};

  Future<void> _do(String key, Map<String, dynamic> d, bool yes) async {
    if (!busy.add(key)) return;
    setState(() {});
    var e = '';
    try {
      e = await BanPower.check('leave', '${d['id']}');
    } catch (_) {
      e = 'No answer from the server - try again';
    }
    if (e.isEmpty) {
      e = yes ? await Posts.release('${d['id']}', '${d['up']}', name: '${d['name'] ?? ''}') : await Posts.refuseLeave(d);
      if (e.isEmpty && !Me.isOwner) {
        unawaited(sendNote(Sec.posts, '143', '', '${yes ? '✅' : '✖️'} ${Me.name} (ID ${Me.shownId}) ${yes ? 'let' : 'did not let'} ${d['name'] ?? ''} (ID ${d['id']}) leave the team of ID ${d['up']}'));
      }
    }
    if (!mounted) return;
    setState(() => busy.remove(key));
    toast(context, e.isNotEmpty ? e : (yes ? '${d['name']} left the team' : 'Refused'));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _s,
        builder: (_, s) => Column(children: [
          for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[])
            if (d.data()['st'] == 'wait')
              Card(
                color: kCard2,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${d.data()['name']}  (ID ${d.data()['id']})', style: const TextStyle(fontWeight: FontWeight.w900)),
                    Text('wants to leave the team of ID ${d.data()['up']}', style: const TextStyle(color: kGold)),
                    if ('${d.data()['why'] ?? ''}'.isNotEmpty) Text('"${d.data()['why']}"', style: const TextStyle(color: kSub)),
                    if (d.data()['at'] is Timestamp)
                      Text(() {
                        final t = (d.data()['at'] as Timestamp).toDate().add(const Duration(days: Posts.leaveDays));
                        return 'Without an answer: leaves by itself on ${t.day}/${t.month}/${t.year}';
                      }(), style: const TextStyle(color: kSub, fontSize: 12)),
                    if (!all) const Text('The app owner decides', style: TextStyle(color: kSub, fontSize: 12)) else Row(children: [
                      ...[
                        Expanded(child: OutlinedButton(onPressed: busy.contains(d.id) ? null : () => _do(d.id, d.data(), false), child: const Text('Refuse'))),
                        const SizedBox(width: 10),
                      ],
                      Expanded(child: FilledButton(onPressed: busy.contains(d.id) ? null : () => _do(d.id, d.data(), true), child: const Text('Let go now'))),
                    ]),
                  ]),
                ),
              ),
        ]),
      );
}

/// asks once. The app owner lets this ID go right away, everybody else sends him the request. true = done
Future<bool> letGo(BuildContext context, String id, String name, {String up = ''}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: const Text('Give leave?'),
      content: Text('$name (ID $id) is out of the team ${Me.isOwner ? 'at once' : 'when the app owner says yes'}. The ID stays a host and can apply under somebody else.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Give leave')),
      ],
    ),
  );
  if (ok != true) return false;
  var e = '';
  try {
    final from = up.isNotEmpty ? [up] : await Posts.above(id);
    if (from.isEmpty) e = 'This ID is in nobody\'s team';
    for (final u in from) {
      final x = Me.isOwner ? await Posts.release(id, u, name: name) : await Posts.askLeave(u, '', id: id, name: name);
      if (x.isNotEmpty) e = x;
    }
  } catch (_) {
    e = 'No answer from the server - try again';
  }
  if (context.mounted) toast(context, e.isNotEmpty ? e : (Me.isOwner ? '$name left the team' : 'Sent. The app owner decides'));
  return e.isEmpty;
}

/// app owner: any ID out of any team, right now
class _OwnerLeave extends StatefulWidget {
  const _OwnerLeave();
  @override
  State<_OwnerLeave> createState() => _OwnerLeaveState();
}

class _OwnerLeaveState extends State<_OwnerLeave> {
  final id = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    id.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final i = id.text.trim();
    if (!RegExp(r'^\d+$').hasMatch(i)) return toast(context, 'Write the ID number');
    setState(() => busy = true);
    var name = 'ID $i';
    try {
      name = ((await Posts.card(i))?['name'] ?? name).toString();
    } catch (_) {}
    if (!mounted) return;
    if (await letGo(context, i, name)) id.clear();
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: id,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'ID to give leave from its agency / team', filled: true, fillColor: kCard2, isDense: true),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: busy ? null : _go, child: const Text('Give leave')),
        ]),
      );
}
