// Posts (owner 25 Dec): nobody gets a power without the owner seeing it. A person applies ("Apply to be Host / Agent / BD ..."):
// picks the post, writes the ID of the person above, and the request goes to the owner. Only his Approve puts the post on the
// ID - and with every post the ID goes on hosting (Host) too. Staff who want to give a post send the same request.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'dm.dart' show sendPmAs, sendPmTo;
import 'guard.dart' show Guard;
import 'me.dart' show myRoles, toast;
import 'owner.dart' show Owner, kStaffRoles;
import 'powers.dart' show kPowersBelow;
import 'state.dart';
import 'ui.dart';

/// posts people can apply for, the small ones first (CEO and Co-Owner only the owner gives himself)
final List<String> kApplyRoles = [for (final r in kStaffRoles.reversed) if (r != 'CEO' && r != 'Co-Owner' && r != 'Official') r]
  ..sort((a, b) => a == 'Host' ? -1 : (b == 'Host' ? 1 : 0));

class Posts {
  static CollectionReference<Map<String, dynamic>> get all => Cloud.db.collection('applies');

  /// who came in under whom through an approved request: teamapp/<ID above>.ids
  static Future<List<String>> under(String id) async {
    try {
      final d = (await Cloud.db.collection('teamapp').doc(id).get().timeout(const Duration(seconds: 8))).data();
      return [for (final e in ((d?['ids'] as Map?) ?? const {}).entries) if (e.value != null) '${e.key}'];
    } catch (_) {
      return const [];
    }
  }

  static Future<Map<String, dynamic>?> card(String id) async =>
      (await Cloud.db.collection('pub').doc(id).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10))).data();

  /// '' = sent, else the reason in clear words. [id] = who gets the post, [up] = the ID above.
  static Future<String> ask({required String id, required String role, required String up, String note = '', bool byUp = false}) async {
    if (Cloud.user == null) return 'Log in first';
    if (!RegExp(r'^\d+$').hasMatch(id) || !RegExp(r'^\d+$').hasMatch(up)) return 'Write the ID number';
    if (id == up) return 'Write the ID of the person above, not the same ID';
    try {
      final who = await card(id);
      if (who == null) return 'ID $id was not found';
      if (((who['roles'] as List?) ?? const []).contains(role)) return 'ID $id is already $role';
      final u = await card(up);
      if (u == null) return 'ID $up was not found';
      final ur = up == '143' ? const ['Owner'] : [for (final r in (u['roles'] as List?) ?? const []) '$r'];
      if (ur.isEmpty) return 'ID $up has no post - copy the ID of your agent, BD, manager or the owner';
      final ref = all.doc('${id}_${role.replaceAll(' ', '')}');
      final old = (await ref.get()).data();
      if (old?['st'] == 'wait') return 'This request is already waiting for the owner';
      await ref.set({
        'id': id, 'name': (who['name'] ?? '').toString(), 'role': role, 'up': up, 'upName': (u['name'] ?? '').toString(), 'upRoles': ur,
        'note': note, 'by': Me.shownId, 'byUp': byUp, 'st': 'wait', 'at': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 12));
      if (!Me.isOwner) {
        unawaited(sendPmAs('ALERTS', 'Alerts', '143', '',
                '${who['name'] ?? ''} (ID $id) wants to be $role\nUnder: ${u['name'] ?? ''} (ID $up, ${ur.join(', ')})\nOpen Settings > Requests for posts to approve or refuse')
            .catchError((_) {}));
      }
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
      if (yes) {
        final now = await staff();
        if (now == null) return 'Put your password in the Owner Panel first';
        final e = await put(id, [...?now[id], role]);
        if (e.isNotEmpty) return e;
        if (up != '143') await Cloud.db.collection('teamapp').doc(up).set({'ids': {id: role}}, SetOptions(merge: true));
      }
      await ref.set({'st': yes ? 'ok' : 'no', 'doneAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      unawaited(sendPmTo(id, '${d['name'] ?? ''}', '', 'text',
          yes ? '✅ Your request is approved: you are $role now${role == 'Host' ? '' : ', and your ID is on hosting too'}.' : 'Your request to be $role was not approved.'));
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
  bool busy = false, good = false;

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
    final have = myRoles();
    return Scaffold(
      appBar: AppBar(title: const Text('Apply for a post')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${Me.name}  ·  ID ${Me.shownId}${have.isEmpty ? '' : '\nYou have: ${have.join(', ')}'}', style: const TextStyle(color: kSub)),
        const SizedBox(height: 16),
        const Text('1. What do you want to be?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 2, children: [
          for (final r in kApplyRoles)
            if (!have.contains(r)) ChoiceChip(label: Text(r), selected: role == r, onSelected: (_) => setState(() => role = r)),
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
            onPressed: busy || have.contains(role) ? null : _send,
            child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : Text('Apply to be $role', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
        ),
        if (msg.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(msg, style: TextStyle(color: good ? const Color(0xFF3DDC97) : const Color(0xFFFF8A8A), fontWeight: FontWeight.w700)),
          ),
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
            final l = [...?s.data?.docs]..sort((a, b) {
                final x = a.data()['at'], y = b.data()['at'];
                return x is Timestamp && y is Timestamp ? y.compareTo(x) : 0;
              });
            return ListView(padding: const EdgeInsets.all(12), children: [
              if (s.hasError) Text('Could not load: ${s.error}', style: const TextStyle(color: kSub)),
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
                      if ('${d['note']}'.isNotEmpty) Text('"${d['note']}"', style: const TextStyle(color: kSub)),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: busy.contains(d.id) ? null : () => _do(d, false), child: const Text('Refuse'))),
                        const SizedBox(width: 10),
                        Expanded(child: FilledButton(onPressed: busy.contains(d.id) ? null : () => _do(d, true), child: Text(busy.contains(d.id) ? '...' : 'Approve'))),
                      ]),
                    ]),
                  ),
                ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: all ? null : _hostAll,
                icon: const Icon(Icons.mic_rounded, color: kGold),
                label: Text(all ? 'Working...' : 'Everybody who has a post: add hosting + lower posts'),
              ),
            ]);
          },
        ),
      );
}
