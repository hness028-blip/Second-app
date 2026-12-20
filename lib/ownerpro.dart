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


/// Owner: EVERY block in the app in one place - room blocks / kicks / mic off from any room, and app stops (ID closed, gifts, voice ...)
class AllBlocksPage extends StatelessWidget {
  const AllBlocksPage({super.key});

  static const _roomWords = ['kick', 'block', 'mic off', 'took off mic'];

  String _until(dynamic v) {
    if (v is! num) return '';
    if (v < 0) return 'permanent';
    final t = DateTime.fromMillisecondsSinceEpoch(v.toInt());
    return t.isBefore(DateTime.now()) ? 'ended' : 'until ${t.toString().substring(0, 16)}';
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('All blocks'),
            bottom: const TabBar(tabs: [Tab(text: 'Rooms (every room)'), Tab(text: 'App (whole app)')]),
          ),
          body: TabBarView(children: [
            // every room: kicked out, blocked, mic off, taken off mic - who did it, to whom, which room, when
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: Cloud.db.collection('modlog').orderBy('at', descending: true).limit(500).snapshots(),
              builder: (_, s) {
                final docs = (s.data?.docs ?? const []).where((r) {
                  final a = (r.data()['action'] ?? '').toString().toLowerCase();
                  return _roomWords.any(a.contains);
                }).toList();
                if (s.data == null) return const Center(child: CircularProgressIndicator());
                if (docs.isEmpty) return const Center(child: Text('No room blocks yet', style: TextStyle(color: kSub)));
                return ListView(children: [
                  for (final r in docs)
                    ListTile(
                      leading: const Icon(Icons.block_rounded, color: Color(0xFFFF6B6B)),
                      title: Text('${r['target']}  (ID ${r['targetSid']})', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                          '${r['action']}  by ${r['by']} (ID ${r['bySid']})\n${(r['room'] ?? '').toString().isEmpty ? '' : 'Room ${r['room']}  '}${_when(r['at'])}',
                          style: const TextStyle(color: kSub, fontSize: 12)),
                      isThreeLine: true,
                    ),
                ]);
              },
            ),
            // whole app: every ID with something stopped (ID closed, gifts, emoji, voice, pictures, PM, chat, DP)
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: Cloud.db.collection('restrict').limit(500).snapshots(),
              builder: (_, s) {
                if (s.data == null) return const Center(child: CircularProgressIndicator());
                final now = DateTime.now().millisecondsSinceEpoch;
                const keys = ['ban', 'gifts', 'emoji', 'voice', 'pics', 'pm', 'chat', 'dp'];
                final rows = <Widget>[];
                for (final d in s.data!.docs) {
                  final m = d.data();
                  final on = [
                    for (final k in keys)
                      if (m[k] is num && ((m[k] as num) < 0 || (m[k] as num) > now)) '$k ${_until(m[k])}'
                  ];
                  if (on.isEmpty) continue;
                  rows.add(ListTile(
                    leading: Icon(m['ban'] is num ? Icons.no_accounts_rounded : Icons.do_not_disturb_on_rounded, color: const Color(0xFFFF6B6B)),
                    title: Text((m['name'] ?? '').toString().isEmpty ? 'ID ${d.id}' : '${m['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(on.join('\n'), style: const TextStyle(color: kSub, fontSize: 12)),
                    trailing: TextButton(
                      onPressed: () => ownerStopSheet(context, d.id, (m['name'] ?? '').toString()),
                      child: const Text('Change'),
                    ),
                  ));
                }
                if (rows.isEmpty) return const Center(child: Text('Nobody is stopped in the app', style: TextStyle(color: kSub)));
                return ListView(children: rows);
              },
            ),
          ]),
        ),
      );
}


/// Owner: in EVERY room - who is supervisor / admin, who is blacklisted or kicked, with date and time
class RoomPowersPage extends StatefulWidget {
  const RoomPowersPage({super.key});
  @override
  State<RoomPowersPage> createState() => _RoomPowersPageState();
}

class _RoomPowersPageState extends State<RoomPowersPage> {
  final _q = TextEditingController();
  late final Future<QuerySnapshot<Map<String, dynamic>>> _f = Cloud.db.collection(kVibe ? 'v_rooms' : 'rooms').limit(1000).get();

  String _d(dynamic v) => v is num && v > 0 ? DateTime.fromMillisecondsSinceEpoch(v.toInt()).toString().substring(0, 16) : '';

  List<(String, String, String, String, String)> _rows(QuerySnapshot<Map<String, dynamic>> q, int tab) {
    // (person, what, room title, room id, date)
    final out = <(String, String, String, String, String)>[];
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final r in q.docs) {
      final m = r.data();
      final title = (m['title'] ?? m['name'] ?? r.id).toString();
      final rid = (m['sid'] ?? r.id).toString();
      Map nm(String k) => (m[k] as Map?) ?? const {};
      if (tab == 0) {
        for (final u in (m['sups'] as List?) ?? const []) {
          out.add(((nm('supNames')[u] ?? u).toString(), 'Supervisor', title, rid, _d(nm('supsAt')[u])));
        }
        for (final u in (m['admins'] as List?) ?? const []) {
          out.add(((nm('adminNames')[u] ?? u).toString(), 'Admin', title, rid, _d(nm('adminsAt')[u])));
        }
      } else {
        for (final u in (m['black'] as List?) ?? const []) {
          out.add(((nm('blackNames')[u] ?? u).toString(), 'Blacklisted', title, rid, _d(nm('blackAt')[u])));
        }
        for (final e in nm('kicks').entries) {
          final v = e.value;
          if (v is! num || (v != 0 && v < now)) continue;
          out.add(((nm('kickNames')[e.key] ?? e.key).toString(), v == 0 ? 'Kicked forever' : 'Kicked until ${_d(v)}', title, rid, ''));
        }
        for (final e in nm('mutes').entries) {
          final v = e.value;
          final un = v is Map ? (v['until'] as num?) ?? 0 : 0;
          if (un != 0 && un < now) continue;
          out.add((((v is Map ? v['name'] : null) ?? e.key).toString(), un == 0 ? 'Mic off forever' : 'Mic off until ${_d(un)}', title, rid, ''));
        }
      }
    }
    final f = _q.text.trim().toLowerCase();
    return f.isEmpty ? out : out.where((x) => '${x.$1} ${x.$3} ${x.$4}'.toLowerCase().contains(f)).toList();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Room powers & blocks'),
            bottom: const TabBar(tabs: [Tab(text: 'Admins / Supervisors'), Tab(text: 'Blacklist / Kicks')]),
          ),
          body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
            future: _f,
            builder: (_, s) {
              if (s.data == null) return const Center(child: CircularProgressIndicator());
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: TextField(
                    controller: _q,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Name, room name or room ID'),
                  ),
                ),
                Expanded(
                  child: TabBarView(children: [
                    for (final tab in [0, 1])
                      Builder(builder: (_) {
                        final rows = _rows(s.data!, tab);
                        if (rows.isEmpty) return const Center(child: Text('Nothing here', style: TextStyle(color: kSub)));
                        return ListView(children: [
                          Padding(padding: const EdgeInsets.all(8), child: Text('${rows.length} in all', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
                          for (final x in rows)
                            ListTile(
                              dense: true,
                              leading: Icon(
                                  x.$2 == 'Supervisor' ? Icons.star_rounded : (x.$2 == 'Admin' ? Icons.shield_rounded : Icons.block_rounded),
                                  color: x.$2 == 'Supervisor' ? const Color(0xFF9C7BFF) : (x.$2 == 'Admin' ? kGold : const Color(0xFFFF6B6B))),
                              title: Text('${x.$1}  -  ${x.$2}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text('Room: ${x.$3} (ID ${x.$4})${x.$5.isEmpty ? '' : '\n${x.$5}'}', style: const TextStyle(color: kSub, fontSize: 12)),
                            ),
                        ]);
                      }),
                  ]),
                ),
              ]);
            },
          ),
        ),
      );
}
