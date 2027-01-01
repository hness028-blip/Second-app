// Official (owner 23 Dec): anyone writes a complaint or anything else, and can write straight to the officials.
// complaints/{auto}: from, fromSid, kind, about, text, status open / solved, by, at.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'newyear.dart';

import 'cloud.dart';
import 'dm.dart' show openDm, sendPmAs, sendPmTo;
import 'flavor.dart';
import 'ledger.dart' show Ledger;
import 'ownerpro.dart' show ReportsBody;
import 'me.dart' show toast;
import 'posts.dart' show Posts;
import 'state.dart';
import 'teamshare.dart' show shareTitle;
import 'ui.dart';

const kOfficialRoles = ['Co-Owner', 'CEO', 'Super Admin', 'Admin', 'Super Manager', 'Manager', 'Supervisor', 'Moderator', 'CS', 'Official'];
bool isOfficial(Iterable roles) => roles.any((r) => kOfficialRoles.contains(r.toString()));
bool get iAmOfficial => Me.isOwner || isOfficial(Me.roles);

String _when(Object? at) {
  if (at is! Timestamp) return '';
  final d = at.toDate();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day}/${d.month} ${two(d.hour)}:${two(d.minute)}';
}

class OfficialPage extends StatefulWidget {
  const OfficialPage({super.key});
  @override
  State<OfficialPage> createState() => _OfficialPageState();
}

class _OfficialPageState extends State<OfficialPage> {
  static const kinds = ['Coins / recharge', 'A person', 'Room', 'My ID / login', 'App problem', 'Something else'];
  String kind = kinds.first;
  final text = TextEditingController(), about = TextEditingController();
  bool busy = false;
  List<Map<String, dynamic>> team = [];
  bool loading = true;
  late final mine = Cloud.db.collection('complaints').where('fromSid', isEqualTo: Me.shownId).limit(50).snapshots();

  @override
  void initState() {
    super.initState();
    if (Cloud.user != null) {
      _team();
    } else {
      loading = false;
    }
  }

  @override
  void dispose() {
    text.dispose();
    about.dispose();
    super.dispose();
  }

  Future<void> _team() async {
    final out = <Map<String, dynamic>>[];
    try {
      final o = await Cloud.db.collection('pub').doc('143').get();
      out.add({...?o.data(), 'sid': '143', 'roles': ['Owner']});
    } catch (_) {
      out.add({'name': 'Owner', 'sid': '143', 'roles': ['Owner']});
    }
    try {
      final q = await Cloud.db.collection('pub').where('roles', arrayContainsAny: kOfficialRoles).limit(60).get();
      for (final d in q.docs) {
        if (d.id != '143' && d.id != Me.shownId) out.add({...d.data(), 'sid': d.id});
      }
    } catch (_) {}
    // I stand in a team: of the leaders only those of my own line; owner, admins and CS stay for everybody (owner 27 Dec)
    try {
      final up = await Posts.line(Me.shownId);
      if (up.isNotEmpty) {
        out.removeWhere((d) => d['sid'] != '143' && !up.contains('${d['sid']}') && shareTitle([for (final r in (d['roles'] as List?) ?? const []) '$r']).isNotEmpty);
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        team = out;
        loading = false;
      });
    }
  }

  Future<void> _sendIt() async {
    final t = text.text.trim();
    if (t.isEmpty) {
      toast(context, 'Write your complaint first');
      return;
    }
    setState(() => busy = true);
    try {
      // from which line it comes: agency > BD > manager > CEO, so the owner knows at once whose team it is
      final who = about.text.trim();
      final my = await Posts.lineText(Me.shownId), its = RegExp(r'^\d+$').hasMatch(who) && who != '143' ? await Posts.lineText(who) : (const <String>[], '');
      await Cloud.db.collection('complaints').add({
        'line': my.$1, 'lineText': my.$2, 'aboutLine': its.$2,
        'from': Me.name,
        'fromSid': Me.shownId,
        'kind': kind,
        'about': about.text.trim(),
        'text': t.length > 1500 ? t.substring(0, 1500) : t,
        'status': 'open',
        'at': FieldValue.serverTimestamp(),
      });
      final a = about.text.trim(), body = t.length > 1500 ? t.substring(0, 1500) : t;
      final no = Ledger.log('Complaint', '$kind${a.isEmpty ? '' : '\nAbout ID $a'}\n$body');
      // the owner gets it as a message at once (owner 25 Dec: his test complaints were only in a list he had to open)
      sendPmAs('COMPLAINTS', 'Complaints', '143', '', '📩 COMPLAINT: $kind\nFrom: ${Me.name} (ID ${Me.shownId})\nTeam: ${my.$2}${a.isEmpty ? '' : '\nAbout ID: $a${its.$2.isEmpty ? '' : '\nIts team: ${its.$2}'}'}\nReceipt: $no\n\n$body').catchError((_) {});
      text.clear();
      about.clear();
      if (mounted) toast(context, 'Sent to the officials. Receipt $no');
    } catch (e) {
      if (mounted) toast(context, 'Not sent - check your internet and try again');
    }
    if (mounted) setState(() => busy = false);
  }

  Widget _head(String t) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 8), child: Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)));
  InputDecoration _dec(String h) => InputDecoration(
      hintText: h, filled: true, fillColor: kCard2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Official', style: TextStyle(fontWeight: FontWeight.w900)), actions: [
          if (iAmOfficial)
            TextButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ComplaintsPage())),
                icon: const Icon(Icons.inbox_rounded),
                label: const Text('Complaints')),
        ]),
        body: Cloud.user == null
            ? const Center(child: Text('Log in first', style: TextStyle(color: kSub)))
            : ListView(padding: const EdgeInsets.all(14), children: [
                _head('Write a complaint'),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  for (final k in kinds) ChoiceChip(label: Text(k), selected: kind == k, onSelected: (_) => setState(() => kind = k)),
                ]),
                const SizedBox(height: 8),
                TextField(controller: about, decoration: _dec('ID of the person or room (if any)')),
                const SizedBox(height: 8),
                TextField(controller: text, minLines: 3, maxLines: 8, decoration: _dec('What happened? Any language')),
                const SizedBox(height: 10),
                FilledButton.icon(onPressed: busy ? null : _sendIt, icon: const Icon(Icons.send_rounded), label: Text(busy ? 'Sending...' : 'Send to the officials')),
                _head('Talk to an official'),
                if (loading) const Center(child: CircularProgressIndicator()),
                for (final p in team)
                  if (p['sid'] != Me.shownId)
                    Card(
                      color: kCard2,
                      child: ListTile(
                        leading: Avatar((p['name'] ?? '?').toString(), pic: (p['pic'] ?? '').toString(), size: 44),
                        title: Text((p['name'] ?? 'Official').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
                        subtitle: Text('${((p['roles'] as List?) ?? const []).where((r) => r == 'Owner' || kOfficialRoles.contains(r)).take(2).join(', ')}  -  ID ${p['sid']}',
                            style: const TextStyle(color: kSub, fontSize: 12)),
                        trailing: const Icon(Icons.chat_bubble_rounded, color: kGold),
                        onTap: () => openDm(context, id: p['sid'].toString(), name: (p['name'] ?? 'Official').toString(), pic: (p['pic'] ?? '').toString()),
                      ),
                    ),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: mine,
                  builder: (_, s) {
                    final docs = [...?s.data?.docs]..sort((a, b) {
                        final x = a.data()['at'], y = b.data()['at'];
                        if (x is! Timestamp) return -1;
                        if (y is! Timestamp) return 1;
                        return y.compareTo(x);
                      });
                    if (docs.isEmpty) return const SizedBox.shrink();
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      _head('My complaints'),
                      for (final d in docs) _ComplaintCard(d.reference, d.data(), team: false),
                    ]);
                  },
                ),
              ]),
      );
}

class _ComplaintCard extends StatelessWidget {
  final DocumentReference<Map<String, dynamic>> ref;
  final Map<String, dynamic> d;
  final bool team;
  const _ComplaintCard(this.ref, this.d, {required this.team});

  @override
  Widget build(BuildContext context) {
    final solved = d['status'] == 'solved';
    final sid = (d['fromSid'] ?? '').toString(), from = (d['from'] ?? '').toString(), about = (d['about'] ?? '').toString();
    return Card(
      color: kCard2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${d['kind'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w900, color: kGold))),
            Text(solved ? 'SOLVED' : 'OPEN', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: solved ? const Color(0xFF35D07F) : const Color(0xFFFF8A3C))),
          ]),
          if (team) Text('$from (ID $sid)', style: const TextStyle(fontWeight: FontWeight.w800)),
          if (team && '${d['lineText'] ?? ''}'.isNotEmpty) Text('Team: ${d['lineText']}', style: const TextStyle(color: kGold, fontSize: 12.5)),
          if (about.isNotEmpty) Text('About ID $about', style: const TextStyle(color: kSub)),
          if (team && '${d['aboutLine'] ?? ''}'.isNotEmpty) Text('Its team: ${d['aboutLine']}', style: const TextStyle(color: kGold, fontSize: 12.5)),
          const SizedBox(height: 4),
          SelectableText('${d['text'] ?? ''}'),
          Text('${_when(d['at'])}${solved && '${d['by'] ?? ''}'.isNotEmpty ? '   solved by ${d['by']}' : ''}', style: const TextStyle(color: kSub, fontSize: 11)),
          if (team)
            Wrap(spacing: 6, children: [
              TextButton.icon(onPressed: () => openDm(context, id: sid, name: from), icon: const Icon(Icons.reply_rounded, size: 18), label: const Text('Answer')),
              if (!solved)
                TextButton.icon(
                    onPressed: () async {
                      try {
                        await ref.update({'status': 'solved', 'by': Me.name});
                        await sendPmTo(sid, from, '', 'text', '✅ Your complaint (${d['kind']}) is solved. If not, write to us again in Official.');
                      } catch (_) {
                        if (context.mounted) toast(context, 'Not done - try again');
                      }
                    },
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: const Text('Solved')),
            ]),
        ]),
      ),
    );
  }
}

/// officials only: everything people wrote, open ones first
class ComplaintsPage extends StatefulWidget {
  const ComplaintsPage({super.key});
  @override
  State<ComplaintsPage> createState() => _ComplaintsPageState();
}

class _ComplaintsPageState extends State<ComplaintsPage> {
  final all = Cloud.db.collection('complaints').orderBy('at', descending: true).limit(200).snapshots();
  @override
  Widget build(BuildContext context) => DefaultTabController(length: Me.isOwner ? 2 : 1, child: Scaffold(
        appBar: AppBar(
            title: Text(Me.isOwner ? 'Complaints and reports' : 'Complaints'),
            bottom: Me.isOwner ? const TabBar(tabs: [Tab(text: 'Complaints'), Tab(text: 'Reports')]) : null),
        body: TabBarView(children: [StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: all,
          builder: (_, s) {
            if (s.hasError) return Center(child: Text('Could not load: ${s.error}', style: const TextStyle(color: kSub)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            // a CEO, manager, BD ... sees only the complaints of his own line, and never one about himself
            final leader = !Me.isOwner && shareTitle([for (final r in Me.roles) '$r']).isNotEmpty;
            final docs = [
              for (final d in s.data!.docs)
                if (Me.isOwner || ('${d.data()['about']}' != Me.shownId && (!leader || ((d.data()['line'] as List?) ?? const []).contains(Me.shownId)))) d
            ];
            if (docs.isEmpty) return const Center(child: Text('No complaints', style: TextStyle(color: kSub)));
            final open = docs.where((d) => d.data()['status'] != 'solved'), done = docs.where((d) => d.data()['status'] == 'solved');
            return ListView(padding: const EdgeInsets.all(10), children: [
              for (final d in [...open, ...done]) _ComplaintCard(d.reference, d.data(), team: true),
            ]);
          },
        ), if (Me.isOwner) const ReportsBody()]),
      ));
}

/// the row on top of Messages that opens the Official page
class OfficialRow extends StatelessWidget {
  const OfficialRow({super.key});
  @override
  Widget build(BuildContext context) => Me.isOwner && !kVibe ? const _OwnerComplaints() : ListTile(
        leading: const CircleAvatar(radius: 24, backgroundColor: Color(0xFF2476E0), child: Icon(Icons.verified_user_rounded, color: Colors.white)),
        title: const Text('Official', style: TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text('Complaints, or talk to an official', style: TextStyle(color: nySub)),
        trailing: Icon(Icons.chevron_right_rounded, color: nySub),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OfficialPage())),
      );
}

/// owner, on top of Messages: complaints and how many are open
class _OwnerComplaints extends StatefulWidget {
  const _OwnerComplaints();
  @override
  State<_OwnerComplaints> createState() => _OwnerComplaintsState();
}

class _OwnerComplaintsState extends State<_OwnerComplaints> {
  final open = Cloud.db.collection('complaints').where('status', isEqualTo: 'open').limit(50).snapshots();
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: open,
        builder: (_, s) {
          final n = s.data?.docs.length ?? 0;
          return ListTile(
            leading: const CircleAvatar(radius: 24, backgroundColor: Color(0xFF2476E0), child: Icon(Icons.inbox_rounded, color: Colors.white)),
            title: const Text('Complaints and reports', style: TextStyle(fontWeight: FontWeight.w900)),
            subtitle: Text(s.hasError ? 'Not loaded: ${s.error}' : n == 0 ? 'No open complaint' : '$n open', style: TextStyle(color: n == 0 ? nySub : NewYear.on ? const Color(0xFFB4123C) : kGold)),
            trailing: n == 0
                ? Icon(Icons.chevron_right_rounded, color: nySub)
                : CircleAvatar(radius: 13, backgroundColor: Colors.red, child: Text('$n', style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w900))),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ComplaintsPage())),
          );
        },
      );
}
