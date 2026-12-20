// Owner's advanced pages: live dashboard, reports inbox, admin actions log (warnings included),
// reset someone's name / picture, and gift (gold) rain in a room.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart' show Guard;
import 'ownertools.dart' show ownerStopSheet, ownerWarn;
import 'state.dart';
import 'flavor.dart';
import 'ui.dart';

String _when(Object? at) {
  if (at is! Timestamp) return '';
  final d = at.toDate();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day}/${d.month} ${two(d.hour)}:${two(d.minute)}';
}

/// write one line to the admin actions log (who did what to whom, where)
void logMod(String action, Map<String, dynamic> target, {String room = ''}) {
  Cloud.db.collection('modlog').add({
    'by': Me.name,
    'bySid': Me.shownId,
    'action': action,
    'target': (target['name'] ?? '').toString(),
    'targetSid': (target['sid'] ?? '').toString(),
    'room': room,
    'at': FieldValue.serverTimestamp(),
  }).catchError((_) => Cloud.db.collection('modlog').doc());
}

/// anyone: report a person to the app owner
Future<void> reportUser(BuildContext context, Map<String, dynamic> d, {String room = ''}) async {
  const reasons = ['Bad / dirty picture', 'Abuse / bad words', 'Fake ID / cheating', 'Spam', 'Other'];
  final pick = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: kCard,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(12), child: Text('Report ${d['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
        for (final r in reasons) ListTile(title: Text(r), onTap: () => Navigator.pop(c, r)),
      ]),
    ),
  );
  if (pick == null) return;
  try {
    await Cloud.db.collection('reports').add({
      'from': Me.name,
      'fromSid': Me.shownId,
      'name': (d['name'] ?? '').toString(),
      'sid': (d['sid'] ?? '').toString(),
      'uid': (d['uid'] ?? '').toString(),
      'pic': (d['pic'] ?? '').toString().length > 2000 ? '' : (d['pic'] ?? '').toString(),
      'reason': pick,
      'room': room,
      'at': FieldValue.serverTimestamp(),
    });
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report sent to the app owner')));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: $e')));
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reports inbox')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('reports').orderBy('at', descending: true).limit(200).snapshots(),
          builder: (_, s) {
            final docs = s.data?.docs ?? const [];
            if (docs.isEmpty) return const Center(child: Text('No reports', style: TextStyle(color: kSub)));
            return ListView(children: [
              for (final r in docs)
                Card(
                  color: kCard,
                  margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['name']} (ID ${r['sid']})  -  ${r['reason']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                      Text('by ${r['from']} (ID ${r['fromSid']})  ${_when(r['at'])}', style: const TextStyle(color: kSub, fontSize: 12)),
                      Wrap(spacing: 6, children: [
                        TextButton(onPressed: () => ownerWarn(context, (r['uid'] ?? '').toString(), (r['name'] ?? '').toString()), child: const Text('Warn')),
                        TextButton(onPressed: () => ownerStopSheet(context, (r['uid'] ?? '').toString(), (r['name'] ?? '').toString()), child: const Text('Owner tools')),
                        TextButton(onPressed: () => r.reference.delete(), child: const Text('Done / delete')),
                      ]),
                    ]),
                  ),
                ),
            ]);
          },
        ),
      );
}

class ModLogPage extends StatelessWidget {
  const ModLogPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Admin actions log')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('modlog').orderBy('at', descending: true).limit(300).snapshots(),
          builder: (_, s) {
            final docs = s.data?.docs ?? const [];
            if (docs.isEmpty) return const Center(child: Text('Nothing yet', style: TextStyle(color: kSub)));
            return ListView(children: [
              for (final r in docs)
                ListTile(
                  dense: true,
                  title: Text('${r['by']} (ID ${r['bySid']}): ${r['action']} ${r['target']} (ID ${r['targetSid']})'),
                  subtitle: Text('${(r['room'] ?? '').toString().isEmpty ? '' : 'room ${r['room']}  '}${_when(r['at'])}', style: const TextStyle(color: kSub)),
                ),
            ]);
          },
        ),
      );
}

/// who is in which room right now (people marked "here" in the last few minutes)
class LiveDashboardPage extends StatefulWidget {
  const LiveDashboardPage({super.key});
  @override
  State<LiveDashboardPage> createState() => _LiveDashboardPageState();
}

class _LiveDashboardPageState extends State<LiveDashboardPage> {
  List<(String, String, int)> rooms = [];
  int people = 0;
  bool busy = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => busy = true);
    try {
      final q = await FirebaseFirestore.instance.collectionGroup('here').get();
      final cut = DateTime.now().subtract(const Duration(minutes: 5));
      final per = <String, int>{};
      final ref = <String, DocumentReference>{};
      for (final d in q.docs) {
        final at = d.data()['at'];
        if (at is Timestamp && at.toDate().isBefore(cut)) continue;
        final r = d.reference.parent.parent;
        if (r == null || r.parent.id != (kVibe ? 'v_rooms' : 'rooms')) continue;
        per[r.id] = (per[r.id] ?? 0) + 1;
        ref[r.id] = r;
      }
      final out = <(String, String, int)>[];
      for (final e in per.entries) {
        var title = e.key;
        try {
          final s = await ref[e.key]!.get();
          title = ((s.data() as Map?)?['title'] ?? e.key).toString();
        } catch (_) {}
        out.add((e.key, title, e.value));
      }
      out.sort((a, b) => b.$3.compareTo(a.$3));
      setState(() {
        rooms = out;
        people = per.values.fold(0, (a, b) => a + b);
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not load: $e')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Live dashboard'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))]),
        body: busy
            ? const Center(child: CircularProgressIndicator())
            : ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('$people people in ${rooms.length} rooms right now', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kGold)),
                ),
                for (final r in rooms)
                  ListTile(
                    leading: CircleAvatar(backgroundColor: kGold, child: Text('${r.$3}', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900))),
                    title: Text(r.$2),
                    subtitle: Text('Room ${r.$1}', style: const TextStyle(color: kSub)),
                  ),
              ]),
      );
}

/// owner: gold rain - every person in the room right now gets the same amount of gold (real coins)
Future<void> goldRain(BuildContext context, DocumentReference<Map<String, dynamic>> room) async {
  final p = await SharedPreferences.getInstance();
  final pass = p.getString('banPass') ?? p.getString('ownerPass') ?? '';
  if (pass.isEmpty) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Open Owner Panel once and put your password')));
    return;
  }
  if (!context.mounted) return;
  final amt = await showModalBottomSheet<int>(
    context: context,
    backgroundColor: kCard,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(padding: EdgeInsets.all(12), child: Text('Gold rain - each person in this room gets', style: TextStyle(fontWeight: FontWeight.w900))),
        for (final a in const [1000, 5000, 10000, 50000, 100000]) ListTile(title: Text('$a gold each'), onTap: () => Navigator.pop(c, a)),
      ]),
    ),
  );
  if (amt == null) return;
  final here = await room.collection('here').get();
  var n = 0;
  for (final d in here.docs) {
    final sid = (d.data()['sid'] ?? '').toString();
    if (sid.isEmpty || sid == Me.shownId) continue;
    final r = await Guard.post('/ban/gold', {'pass': pass, 'id': sid, 'gold': amt});
    if (r['ok'] == true) n++;
  }
  room.collection('messages').add({
    'type': 'text',
    'name': Me.name,
    'sid': Me.shownId,
    'uid': Cloud.user?.uid ?? '',
    'text': 'made it rain $amt gold on everyone in the room!',
    'at': FieldValue.serverTimestamp(),
  }).catchError((_) => room.collection('messages').doc());
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gold rain: $amt gold sent to $n people')));
}
