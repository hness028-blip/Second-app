// Owner's advanced pages: live dashboard, reports inbox, admin actions log (warnings included),
// reset someone's name / picture, and gift (gold) rain in a room.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'banpower.dart' show BanPage, BanPower;
import 'notes.dart';
import 'cloud.dart';
import 'ledger.dart' show Ledger;
import 'guard.dart' show Guard;
import 'feed.dart' show PostPage;
import 'social.dart' show blockedUsers, loadBlocked, unblockUser;
import 'owner.dart' show Owner;
import 'liveroom.dart' show LiveRoomPage;
import 'main.dart' show LiveViewPage;
import 'pk.dart' show liveFresh;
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
    'targetUid': (target['uid'] ?? '').toString(), // so the owner can undo it later (Unblock)
    'room': room,
    'at': FieldValue.serverTimestamp(),
  }).catchError((_) => Cloud.db.collection('modlog').doc());
}

/// anyone: report a person to the app owner
/// [post] = the id of a post or of the post a comment is under (feed.dart). true = the report is sent
Future<bool> reportUser(BuildContext context, Map<String, dynamic> d,
    {String room = '', Map<String, dynamic>? msg, String post = '', String postText = '', String postImg = ''}) async {
  const reasons = ['Child safety (someone under 18)', 'Bad / dirty picture', 'Abuse / bad words', 'Fake ID / cheating', 'Spam', 'Other'];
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
  if (pick == null) return false;
  try {
    var uid = (d['uid'] ?? '').toString();
    if (uid.isEmpty && msg != null) {
      try {
        uid = ((await Cloud.db.collection('pub').doc((d['sid'] ?? '').toString()).get().timeout(const Duration(seconds: 6))).data()?['uid'] ?? '').toString();
      } catch (_) {}
    }
    await Cloud.db.collection('reports').add({
      if (msg != null) 'msg': (msg['text'] ?? '').toString(),
      if (msg != null && msg['type'] == 'image') 'img': (msg['img'] ?? '').toString(),
      if (msg != null && msg['at'] != null) 'msgAt': msg['at'],
      'from': Me.name,
      'fromSid': Me.shownId,
      'name': (d['name'] ?? '').toString(),
      'sid': (d['sid'] ?? '').toString(),
      'uid': uid,
      'pic': (d['pic'] ?? '').toString().length > 2000 ? '' : (d['pic'] ?? '').toString(),
      'reason': pick,
      if (post.isNotEmpty) ...{'post': post, 'msg': postText, 'img': postImg},
      'room': room,
      'at': FieldValue.serverTimestamp(),
    });
    Ledger.log('Report', 'Against ${d['name'] ?? ''} (ID ${d['sid'] ?? ''}): $pick${room.isEmpty ? '' : '\nWhere: $room'}${msg == null ? '' : '\nMessage: "${(msg['text'] ?? '').toString().isEmpty ? '[picture]' : msg['text']}"'}');
    if (msg == null) {
      sendNote(Sec.complaints, '143', '', '🚩 REPORT from ${Me.name} (ID ${Me.shownId})\nAgainst: ${d['name'] ?? ''} (ID ${d['sid'] ?? ''})\n$pick${room.isEmpty ? '' : '\nRoom: $room'}${post.isEmpty ? '' : '\nPost: "$postText"\nOpen it in Complaints and reports > Reports'}');
    }
    if (msg != null) {
      sendNote(Sec.complaints, '143', '', '${Me.name} (ID ${Me.shownId}) reported a private message of ${d['name'] ?? ''} (ID ${d['sid'] ?? ''})\n$pick\n\n"${(msg['text'] ?? '').toString().isEmpty ? '[picture - see Reports inbox]' : msg['text']}"');
    }
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Report sent to the app owner')));
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: $e')));
    return false;
  }
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reports inbox')),
        body: const ReportsBody(),
      );
}

/// what people reported with the Report button (also a tab of Complaints)
class ReportsBody extends StatelessWidget {
  const ReportsBody({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('reports').orderBy('at', descending: true).limit(200).snapshots(),
          builder: (_, s) {
            final docs = s.data?.docs ?? const [];
            if (docs.isEmpty) return const Center(child: Text('No reports', style: TextStyle(color: kSub)));
            return ListView(children: [
              for (final r in [...docs.where((e) => e.data()['done'] != true), ...docs.where((e) => e.data()['done'] == true)])
                if (Me.isOwner || '${r.data()['sid']}' != Me.shownId) // nobody handles a report about himself
                Card(
                  color: r.data()['done'] == true ? Colors.white10 : kCard,
                  margin: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r['name']} (ID ${r['sid']})  -  ${r['reason']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                      Text('by ${r['from']} (ID ${r['fromSid']})  ${_when(r['at'])}', style: const TextStyle(color: kSub, fontSize: 12)),
                      if ((r.data()['msg'] ?? '').toString().isNotEmpty)
                        Padding(padding: const EdgeInsets.only(top: 4), child: SelectableText('"${r.data()['msg']}"', style: const TextStyle(color: kGold))),
                      if (picBytes((r.data()['img'] ?? '').toString()) != null)
                        Padding(padding: const EdgeInsets.only(top: 4), child: Image.memory(picBytes(r.data()['img'].toString())!, width: 180)),
                      Wrap(spacing: 6, children: [
                        if ((r.data()['post'] ?? '').toString().isNotEmpty) // there the owner can delete it
                          TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage(r.data()['post'].toString()))), child: const Text('Open post')),
                        if (Me.isOwner) TextButton(onPressed: () => ownerWarn(context, (r['uid'] ?? '').toString(), (r['name'] ?? '').toString()), child: const Text('Warn')),
                        if (Me.isOwner)
                          TextButton(onPressed: () => ownerStopSheet(context, (r['uid'] ?? '').toString(), (r['name'] ?? '').toString()), child: const Text('Owner tools'))
                        else if (BanPower.mine && '${r['sid']}'.isNotEmpty)
                          TextButton(
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BanPage(sid: '${r['sid']}', proof: 'Report of ${r['from']} (ID ${r['fromSid']}): ${r['reason']}${'${r.data()['msg'] ?? ''}'.isEmpty ? '' : '\n"${r.data()['msg']}"'}'))),
                              child: const Text('Ban / unban')),
                        TextButton(
                            onPressed: r.data()['done'] == true ? null : () => r.reference.update({'done': true}).catchError((_) {}), // never deleted: it is a proof
                            child: Text(r.data()['done'] == true ? 'DONE' : 'Done')),
                      ]),
                    ]),
                  ),
                ),
            ]);
          },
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
      // every room's own "here" list (the all-rooms search is not allowed by the server rules)
      final rq = await Cloud.db.collection('rooms').limit(400).get();
      final cut = DateTime.now().subtract(const Duration(minutes: 5));
      final per = <String, int>{};
      final out = <(String, String, int)>[];
      await Future.wait(rq.docs.map((r) async {
        try {
          final h = await r.reference.collection('here').get();
          var n = 0;
          for (final d in h.docs) {
            final at = d.data()['at'];
            if (at is Timestamp && at.toDate().isBefore(cut)) continue;
            n++;
          }
          if (n > 0) {
            per[r.id] = n;
            out.add((r.id, '${(r.data()['title'] ?? r.id)}  (ID ${r.data()['sid'] ?? ''})', n));
          }
        } catch (_) {}
      }));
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
                    subtitle: const Text('Tap to go in', style: TextStyle(color: kSub)),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: r.$1))),
                  ),
                // live video broadcasts going on right now
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 18, 16, 6),
                  child: Text('LIVE BROADCASTS NOW', style: TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                ),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: Cloud.db.collection('lives').orderBy('startedAt', descending: true).limit(40).snapshots(),
                  builder: (_, s) {
                    final l = [...?s.data?.docs].where((d) => liveFresh(d.data())).toList();
                    if (l.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('No live broadcast right now', style: TextStyle(color: kSub)));
                    return Column(children: [
                      for (final d in l)
                        ListTile(
                          leading: const Icon(Icons.videocam_rounded, color: Color(0xFFFF5A5A)),
                          title: Text('${d.data()['name'] ?? ''}  (ID ${d.data()['shortId'] ?? ''})', style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text('${d.data()['viewers'] ?? 0} watching', style: const TextStyle(color: kSub)),
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => LiveViewPage(
                                      host: (d.data()['name'] ?? '').toString(), channel: (d.data()['channel'] ?? '').toString(), liveId: d.id))),
                        ),
                    ]);
                  },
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

  Future<void> _unblock(BuildContext context, Map<String, dynamic> r) async {
    var uid = (r['targetUid'] ?? '').toString();
    final sid = (r['targetSid'] ?? '').toString();
    try {
      if (uid.isEmpty && sid.isNotEmpty) uid = ((await Cloud.db.collection('ids').doc(sid).get()).data()?['uid'] ?? '').toString();
      if (uid.isEmpty) throw 'no user';
      final ref = Cloud.db.collection(kVibe ? 'v_rooms' : 'rooms').doc((r['room'] ?? '').toString());
      await ref.update({
        'black': FieldValue.arrayRemove([uid]),
        'blackAt.$uid': FieldValue.delete(),
        'kicks.$uid': FieldValue.delete(),
        'kickNames.$uid': FieldValue.delete(),
        'mutes.$uid': FieldValue.delete(),
      });
      await Guard.post('/ban/rkick', {'room': r['room'], 'uid': uid, 'remove': true}).catchError((_) => <String, dynamic>{});
      logMod('unblocked in room', {'name': r['target'], 'sid': sid, 'uid': uid}, room: (r['room'] ?? '').toString());
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r['target']} unblocked in that room')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not unblock: $e')));
    }
  }

  static const _roomWords = ['kick', 'block', 'mic off', 'took off mic'];

  String _until(dynamic v) {
    if (v is! num) return '';
    if (v < 0) return 'permanent';
    final t = DateTime.fromMillisecondsSinceEpoch(v.toInt());
    return t.isBefore(DateTime.now()) ? 'ended' : 'until ${t.toString().substring(0, 16)}';
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('All blocks'),
            bottom: const TabBar(isScrollable: true, tabs: [Tab(text: 'Rooms'), Tab(text: 'Banned IDs + phones'), Tab(text: 'Stopped in the app'), Tab(text: 'Blocked only for me')]),
          ),
          body: TabBarView(children: [
            // every room as it is NOW: blacklisted / kicked / mic off - room name + ID, date, Unblock
            const _RoomBlocksNow(),
            const _BansNow(),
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
            const MyBlocks(),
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

  final _gone = <String>{}; // taken off just now

  /// a supervisor or admin of any room loses that post (owner 1 Jan: room owners pick them, he sees and can remove)
  Future<void> _takeOff(String name, String what, String title, String docId, String u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: Text('Take $what away from $name?'), content: Text('Room: $title'), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Remove')),
      ]),
    );
    if (ok != true || !Me.isOwner) return;
    try {
      await Cloud.db.collection(kVibe ? 'v_rooms' : 'rooms').doc(docId).update({what == 'Supervisor' ? 'sups' : 'admins': FieldValue.arrayRemove([u])}).timeout(const Duration(seconds: 12));
      logMod('removed $what', {'name': name, 'uid': u}, room: docId);
      if (mounted) setState(() => _gone.add('$docId|$what|$u'));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not removed - check the internet and try again')));
    }
  }

  List<(String, String, String, String, String, String, String)> _rows(QuerySnapshot<Map<String, dynamic>> q, int tab) {
    // (person, what, room title, room id, date)
    final out = <(String, String, String, String, String, String, String)>[]; // ..., room document, person
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final r in q.docs) {
      final m = r.data();
      final title = (m['title'] ?? m['name'] ?? r.id).toString();
      final rid = (m['sid'] ?? r.id).toString();
      Map nm(String k) => (m[k] as Map?) ?? const {};
      if (tab == 0) {
        for (final u in (m['sups'] as List?) ?? const []) {
          if (!_gone.contains('${r.id}|Supervisor|$u')) out.add(((nm('supNames')[u] ?? u).toString(), 'Supervisor', title, rid, _d(nm('supsAt')[u]), r.id, '$u'));
        }
        for (final u in (m['admins'] as List?) ?? const []) {
          if (!_gone.contains('${r.id}|Admin|$u')) out.add(((nm('adminNames')[u] ?? u).toString(), 'Admin', title, rid, _d(nm('adminsAt')[u]), r.id, '$u'));
        }
      } else {
        for (final u in (m['black'] as List?) ?? const []) {
          out.add(((nm('blackNames')[u] ?? u).toString(), 'Blacklisted', title, rid, _d(nm('blackAt')[u]), r.id, '$u'));
        }
        for (final e in nm('kicks').entries) {
          final v = e.value;
          if (v is! num || (v != 0 && v < now)) continue;
          out.add(((nm('kickNames')[e.key] ?? e.key).toString(), v == 0 ? 'Kicked forever' : 'Kicked until ${_d(v)}', title, rid, '', r.id, '${e.key}'));
        }
        for (final e in nm('mutes').entries) {
          final v = e.value;
          final un = v is Map ? (v['until'] as num?) ?? 0 : 0;
          if (un != 0 && un < now) continue;
          out.add((((v is Map ? v['name'] : null) ?? e.key).toString(), un == 0 ? 'Mic off forever' : 'Mic off until ${_d(un)}', title, rid, '', r.id, '${e.key}'));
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
                              trailing: tab == 0 && Me.isOwner ? TextButton(onPressed: () => _takeOff(x.$1, x.$2, x.$3, x.$6, x.$7), child: const Text('Remove', style: TextStyle(color: Color(0xFFFF6B6B)))) : null,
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


/// Owner: type one ID -> see EVERY place this person is blocked (each room's blacklist, kicks, mic off,
/// whole-app stops, ID / phone ban) and undo any of them right there. Every block has its unblock.
class BlockFinderPage extends StatefulWidget {
  const BlockFinderPage({super.key});
  @override
  State<BlockFinderPage> createState() => _BlockFinderPageState();
}

class _BlockFinderPageState extends State<BlockFinderPage> {
  final idCtl = TextEditingController();
  bool busy = false;
  String note = '', uid = '', name = '';
  List<(String, String, String, String, String)> rooms = []; // (roomDocId, room title, room ID, kind, detail)
  Map<String, dynamic> app = {};
  bool idBanned = false;
  List devs = [];

  String _d(dynamic v) => v is num && v > 0 ? DateTime.fromMillisecondsSinceEpoch(v.toInt()).toString().substring(0, 16) : '';

  Future<void> _find() async {
    final sid = idCtl.text.trim();
    if (sid.isEmpty) return;
    setState(() {
      busy = true;
      note = '';
      rooms = [];
      app = {};
      devs = [];
    });
    try {
      uid = ((await Cloud.db.collection('ids').doc(sid).get()).data()?['uid'] ?? '').toString();
      name = ((await Cloud.db.collection('pub').doc(sid).get()).data()?['name'] ?? '').toString();
      if (uid.isEmpty) {
        setState(() {
          busy = false;
          note = 'No user with ID $sid';
        });
        return;
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final q = await Cloud.db.collection(kVibe ? 'v_rooms' : 'rooms').limit(1000).get();
      final out = <(String, String, String, String, String)>[];
      for (final r in q.docs) {
        final m = r.data();
        final t = (m['title'] ?? r.id).toString(), rid = (m['sid'] ?? r.id).toString();
        if (((m['black'] as List?) ?? const []).contains(uid)) out.add((r.id, t, rid, 'black', 'Blacklisted ${_d(((m['blackAt'] as Map?) ?? const {})[uid])}'));
        final k = ((m['kicks'] as Map?) ?? const {})[uid];
        if (k is num && (k == 0 || k > now)) out.add((r.id, t, rid, 'kick', k == 0 ? 'Kicked forever' : 'Kicked until ${_d(k)}'));
        final mu = ((m['mutes'] as Map?) ?? const {})[uid];
        final un = mu is Map ? (mu['until'] as num?) ?? 0 : -1;
        if (mu is Map && (un == 0 || un > now)) out.add((r.id, t, rid, 'mute', un == 0 ? 'Mic off forever' : 'Mic off until ${_d(un)}'));
      }
      rooms = out;
      app = (await Cloud.db.collection('restrict').doc(uid).get()).data() ?? {};
      final b = await Guard.post('/ban/list', {'pass': Owner.pass, 'id': sid});
      idBanned = b['idBlocked'] == true;
      devs = (b['devices'] as List?) ?? const [];
    } catch (e) {
      note = 'Error: $e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _undoRoom((String, String, String, String, String) x) async {
    final ref = Cloud.db.collection(kVibe ? 'v_rooms' : 'rooms').doc(x.$1);
    try {
      if (x.$4 == 'black') await ref.update({'black': FieldValue.arrayRemove([uid]), 'blackAt.$uid': FieldValue.delete()});
      if (x.$4 == 'kick') {
        await ref.update({'kicks.$uid': FieldValue.delete(), 'kickNames.$uid': FieldValue.delete()});
        await Guard.post('/ban/rkick', {'room': x.$1, 'uid': uid, 'remove': true}).catchError((_) => <String, dynamic>{});
      }
      if (x.$4 == 'mute') await ref.update({'mutes.$uid': FieldValue.delete()});
      logMod('owner removed ${x.$4} in room ${x.$3}', {'name': name, 'sid': idCtl.text.trim()}, room: x.$3);
    } catch (_) {}
    await _find();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch;
    const keys = {'ban': 'ID closed', 'gifts': 'Gifts stopped', 'emoji': 'Emojis stopped', 'voice': 'Voice stopped', 'pics': 'Pictures stopped', 'pm': 'PM stopped', 'chat': 'Room chat stopped', 'dp': 'DP banned'};
    final appOn = [for (final e in keys.entries) if (app[e.key] is num && ((app[e.key] as num) < 0 || (app[e.key] as num) > now)) (e.key, e.value, app[e.key] as num)];
    final blockedDevs = devs.where((d) => d is Map && d['blocked'] == true).toList();
    final total = rooms.length + appOn.length + (idBanned ? 1 : 0) + blockedDevs.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Find blocks by ID')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          Expanded(child: TextField(controller: idCtl, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'User ID'), onSubmitted: (_) => _find())),
          IconButton(onPressed: busy ? null : _find, icon: const Icon(Icons.search_rounded)),
        ]),
        if (busy) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.all(8), child: Text(note, style: const TextStyle(color: Color(0xFFFF8A65)))),
        if (!busy && uid.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('${name.isEmpty ? 'ID ${idCtl.text.trim()}' : name}: blocked in $total place(s)', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const Text('ROOMS', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
          if (rooms.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Not blocked in any room', style: TextStyle(color: kSub))),
          for (final x in rooms)
            ListTile(
              dense: true,
              leading: const Icon(Icons.meeting_room_rounded, color: Color(0xFFFF6B6B)),
              title: Text('${x.$2} (Room ID ${x.$3})'),
              subtitle: Text(x.$5, style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(onPressed: () => _undoRoom(x), child: const Text('Unblock')),
            ),
          const SizedBox(height: 8),
          const Text('WHOLE APP', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
          if (appOn.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('Nothing stopped in the app', style: TextStyle(color: kSub))),
          for (final a in appOn)
            ListTile(
              dense: true,
              leading: const Icon(Icons.do_not_disturb_on_rounded, color: Color(0xFFFF6B6B)),
              title: Text(a.$2),
              subtitle: Text(a.$3 < 0 ? 'permanent' : 'until ${_d(a.$3)}', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(
                onPressed: () async {
                  await Cloud.db.collection('restrict').doc(uid).set({a.$1: FieldValue.delete()}, SetOptions(merge: true)).catchError((_) {});
                  logMod('allowed again: ${a.$2}', {'name': name, 'sid': idCtl.text.trim()});
                  await _find();
                },
                child: const Text('Unblock'),
              ),
            ),
          const SizedBox(height: 8),
          const Text('ID / PHONE BAN', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
          if (!idBanned && blockedDevs.isEmpty) const Padding(padding: EdgeInsets.all(8), child: Text('ID and phones not banned', style: TextStyle(color: kSub))),
          if (idBanned)
            ListTile(
              dense: true,
              leading: const Icon(Icons.no_accounts_rounded, color: Color(0xFFFF6B6B)),
              title: const Text('This ID is banned'),
              trailing: TextButton(
                onPressed: () async {
                  await Guard.post('/ban/set', {'pass': Owner.pass, 'id': idCtl.text.trim(), 'on': false});
                  await _find();
                },
                child: const Text('Unban'),
              ),
            ),
          for (final d in blockedDevs)
            ListTile(
              dense: true,
              leading: const Icon(Icons.phone_android_rounded, color: Color(0xFFFF6B6B)),
              title: Text('Phone blocked: ${(d as Map)['model']}'),
              subtitle: Text('IDs: ${(d['ids'] as List?)?.join(', ') ?? ''}', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(
                onPressed: () async {
                  await Guard.post('/ban/set', {'pass': Owner.pass, 'dev': d['dev'], 'on': false});
                  await _find();
                },
                child: const Text('Unblock'),
              ),
            ),
        ],
      ]),
    );
  }
}


class _RoomBlocksNow extends StatefulWidget {
  const _RoomBlocksNow();
  @override
  State<_RoomBlocksNow> createState() => _RoomBlocksNowState();
}

class _RoomBlocksNowState extends State<_RoomBlocksNow> {
  // (room doc, room name, room ID, uid, person, what, kind)
  List<(String, String, String, String, String, String, String)>? rows;

  String _d(dynamic v) => v is num && v > 0 ? DateTime.fromMillisecondsSinceEpoch(v.toInt()).toString().substring(0, 16) : '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = <(String, String, String, String, String, String, String)>[];
    try {
      final q = await Cloud.db.collection('rooms').limit(1000).get();
      final now = DateTime.now().millisecondsSinceEpoch;
      for (final r in q.docs) {
        final m = r.data();
        final t = (m['title'] ?? r.id).toString(), rid = (m['sid'] ?? '').toString();
        Map nm(String k) => (m[k] as Map?) ?? const {};
        for (final u in (m['black'] as List?) ?? const []) {
          final at = _d(nm('blackAt')[u]);
          out.add((r.id, t, rid, u.toString(), (nm('blackNames')[u] ?? u).toString(), 'Blacklisted${at.isEmpty ? '' : '  $at'}', 'black'));
        }
        for (final e in nm('kicks').entries) {
          final v = e.value;
          if (v is! num || (v != 0 && v < now)) continue;
          out.add((r.id, t, rid, e.key.toString(), (nm('kickNames')[e.key] ?? e.key).toString(), v == 0 ? 'Kicked forever' : 'Kicked until ${_d(v)}', 'kick'));
        }
        for (final e in nm('mutes').entries) {
          final v = e.value;
          final un = v is Map ? (v['until'] as num?) ?? 0 : 0;
          if (v is! Map || (un != 0 && un < now)) continue;
          out.add((r.id, t, rid, e.key.toString(), (v['name'] ?? e.key).toString(), un == 0 ? 'Mic off forever' : 'Mic off until ${_d(un)}', 'mute'));
        }
      }
    } catch (_) {}
    // a person saved without a name (older kicks): look the name + ID up from the account
    final names = <String, String>{};
    await Future.wait(out.where((x) => x.$5 == x.$4).map((x) async {
      try {
        final u = (await Cloud.db.collection('users').doc(x.$4).get()).data() ?? {};
        names[x.$4] = '${u['name'] ?? 'User'}  (ID ${u['shortId'] ?? '?'})';
      } catch (_) {}
    }));
    final fixed = [for (final x in out) names.containsKey(x.$4) ? (x.$1, x.$2, x.$3, x.$4, names[x.$4]!, x.$6, x.$7) : x];
    if (mounted) setState(() => rows = fixed);
  }

  bool _allBusy = false;
  Future<void> _undoAll(List<(String, String, String, String, String, String, String)> l) async {
    if (!await _askAll(context, 'Remove all ${l.length} blocks, kicks and mic-offs in every room?')) return;
    if (!mounted) return;
    setState(() => _allBusy = true);
    for (final x in l) {
      await _undo(x, one: false);
    }
    await _load();
    if (mounted) setState(() => _allBusy = false);
  }

  Future<void> _undo((String, String, String, String, String, String, String) x, {bool one = true}) async {
    final ref = Cloud.db.collection('rooms').doc(x.$1);
    final u = x.$4;
    try {
      if (x.$7 == 'black') await ref.update({'black': FieldValue.arrayRemove([u]), 'blackAt.$u': FieldValue.delete()});
      if (x.$7 == 'kick') {
        await ref.update({'kicks.$u': FieldValue.delete(), 'kickNames.$u': FieldValue.delete()});
        await Guard.post('/ban/rkick', {'room': x.$1, 'uid': u, 'remove': true}).catchError((_) => <String, dynamic>{});
      }
      if (x.$7 == 'mute') await ref.update({'mutes.$u': FieldValue.delete()});
      logMod('unblocked in room (${x.$7})', {'name': x.$5, 'uid': u}, room: x.$1);
      if (mounted && one) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${x.$5}: unblocked in ${x.$2}')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not unblock: $e')));
    }
    if (one) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = rows;
    if (l == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(children: [
        Padding(padding: const EdgeInsets.all(10), child: Text('${l.length} blocked in rooms right now', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
        if (l.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: FilledButton(onPressed: _allBusy ? null : () => _undoAll(l), child: Text(_allBusy ? 'Unblocking...' : 'Unblock all (${l.length})'))),
        if (l.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('Nobody is blocked in any room', style: TextStyle(color: kSub)))),
        for (final x in l)
          ListTile(
            leading: Icon(x.$7 == 'mute' ? Icons.mic_off_rounded : Icons.block_rounded, color: const Color(0xFFFF6B6B)),
            title: Text(x.$5, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('${x.$6}\nRoom: ${x.$2}${x.$3.isEmpty ? '' : ' (ID ${x.$3})'}', style: const TextStyle(color: kSub, fontSize: 12)),
            isThreeLine: true,
            trailing: TextButton(onPressed: () => _undo(x), child: const Text('Unblock')),
          ),
      ]),
    );
  }
}

/// people I blocked with "Block" on their card: only I do not see their messages, they are not out of any room
class MyBlocks extends StatefulWidget {
  const MyBlocks({super.key});
  @override
  State<MyBlocks> createState() => _MyBlocksState();
}

class _MyBlocksState extends State<MyBlocks> {
  @override
  void initState() {
    super.initState();
    loadBlocked().then((_) => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) => blockedUsers.isEmpty
      ? const Center(child: Text('Nobody', style: TextStyle(color: kSub)))
      : ListView(children: [
          for (final e in blockedUsers.entries.toList())
            ListTile(
              leading: const Icon(Icons.speaker_notes_off_rounded, color: Color(0xFFFF6B6B)),
              title: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('ID ${e.key}  -  only you do not see the messages', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(
                  onPressed: () async {
                    await unblockUser(e.key);
                    if (mounted) setState(() {});
                  },
                  child: const Text('Unblock')),
            ),
        ]);
}

/// owner: every banned ID and every blocked phone, also those banned before this list existed
class _BansNow extends StatefulWidget {
  const _BansNow();
  @override
  State<_BansNow> createState() => _BansNowState();
}

class _BansNowState extends State<_BansNow> {
  bool busy = true;
  String err = '';
  Map<String, String> ids = {}; // ID -> name
  List<Map> phones = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      err = '';
    });
    try {
      final maybe = <String, String>{};
      for (final d in (await Cloud.db.collection('bans').where('on', isEqualTo: true).limit(300).get()).docs) {
        maybe[d.id] = '';
      }
      for (final d in (await Cloud.db.collection('modlog').where('action', isEqualTo: 'banned ID + phone').limit(200).get()).docs) {
        final s = '${d.data()['targetSid'] ?? ''}';
        if (s.isNotEmpty) maybe[s] = '${d.data()['target'] ?? ''}';
      }
      final a = await Guard.post('/ban/list', {'pass': Owner.pass});
      if (a['ok'] != true) throw '${a['error'] ?? 'Open the Owner Panel once and check your password'}';
      final ph = <String, Map>{for (final d in (a['devices'] as List?) ?? const []) if (d is Map && d['blocked'] == true) '${d['dev']}': d};
      for (final d in ph.values) {
        for (final x in (d['ids'] as List?) ?? const []) {
          maybe.putIfAbsent('$x', () => '${d['name'] ?? ''}');
        }
      }
      // the server says what is really banned at this moment
      final on = <String, String>{};
      final l = maybe.keys.take(150).toList();
      for (var i = 0; i < l.length; i += 10) {
        await Future.wait(l.skip(i).take(10).map((id) async {
          final r = await Guard.post('/ban/list', {'pass': Owner.pass, 'id': id});
          if (r['idBlocked'] == true) on[id] = maybe[id]!;
          for (final d in (r['devices'] as List?) ?? const []) {
            if (d is Map && d['blocked'] == true) ph['${d['dev']}'] = d;
          }
        }));
      }
      for (final id in on.keys.where((x) => on[x]!.isEmpty).toList()) {
        on[id] = '${(await Cloud.db.collection('pub').doc(id).get()).data()?['name'] ?? ''}';
      }
      ids = on;
      phones = ph.values.toList();
    } catch (e) {
      err = e is String ? e : 'Not loaded - pull down to try again';
    }
    if (mounted) setState(() => busy = false);
  }

  /// everybody at once (owner 25 Dec)
  Future<void> _allOff() async {
    if (!await _askAll(context, 'Unblock ${ids.length} IDs and ${phones.length} phones?')) return;
    if (!mounted) return;
    setState(() => busy = true);
    var bad = 0;
    for (final w in [
      for (final id in ids.keys) {'id': id, 'devices': true},
      for (final d in phones) {'dev': d['dev']},
    ]) {
      try {
        final r = await Guard.post('/ban/set', {'pass': Owner.pass, ...w, 'on': false});
        if (r['ok'] != true) bad++;
      } catch (_) {
        bad++;
      }
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(bad == 0 ? 'All unblocked' : '$bad could not be unblocked - tap again')));
    await _load();
  }

  Future<void> _off(Map<String, dynamic> what, String name) async {
    String t;
    try {
      final r = await Guard.post('/ban/set', {'pass': Owner.pass, ...what, 'on': false});
      t = r['ok'] == true ? '$name unblocked' : 'Not done: ${r['error'] ?? 'error'}';
    } catch (_) {
      t = 'No answer from the server - try again';
    }
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
    await _load();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          if (busy) const LinearProgressIndicator(minHeight: 2),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(err, style: const TextStyle(color: kGold))),
          if (!busy && err.isEmpty && ids.isEmpty && phones.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('No ID and no phone is banned', style: TextStyle(color: kSub)))),
          if (!busy && ids.length + phones.length > 0) Padding(padding: const EdgeInsets.all(10), child: FilledButton(onPressed: _allOff, child: Text('Unblock all (${ids.length} IDs, ${phones.length} phones)'))),
          for (final e in ids.entries)
            ListTile(
              leading: const Icon(Icons.no_accounts_rounded, color: Color(0xFFFF6B6B)),
              title: Text('${e.value}  ID ${e.key}', style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: const Text('Cannot open the app', style: TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(onPressed: () => _off({'id': e.key, 'devices': true}, e.value), child: const Text('Unblock')),
            ),
          for (final d in phones)
            ListTile(
              leading: const Icon(Icons.phone_android_rounded, color: Color(0xFFFF6B6B)),
              title: Text('Phone ${d['model'] ?? ''}'),
              subtitle: Text('IDs on it: ${((d['ids'] as List?) ?? const []).join(', ')}', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(onPressed: () => _off({'dev': d['dev']}, 'Phone'), child: const Text('Unblock')),
            ),
        ]),
      );
}

Future<bool> _askAll(BuildContext context, String t) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(content: Text(t), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes, unblock all')),
      ]),
    ) ==
    true;
