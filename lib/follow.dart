// Real follow / followers / friends / visitors, kept online (Firestore), so everyone sees the true numbers.
// follows/{fromId}_{toId}  and  visits/{fromId}_{toId}   (ids = the shown ID, e.g. 143)
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dm.dart' show addChatFor;
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'social.dart' show myPublic, showUserCard;
import 'state.dart';
import 'ui.dart';

class Follow {
  static CollectionReference<Map<String, dynamic>> get _f => Cloud.db.collection('follows');
  static CollectionReference<Map<String, dynamic>> get _v => Cloud.db.collection('visits');
  static String get me => Me.shownId;

  static Map<String, dynamic> _mine() {
    final p = myPublic();
    return {'fromName': Me.name, 'fromPic': p['pic'] ?? '', 'from': me};
  }

  static Stream<bool> iFollow(String id) => _f.doc('${me}_$id').snapshots().map((s) => s.exists);
  static Stream<bool> followsMe(String id) => _f.doc('${id}_$me').snapshots().map((s) => s.exists);

  static Future<void> toggle(Map<String, dynamic> d) async {
    final id = (d['sid'] ?? '').toString();
    if (id.isEmpty || id == me) return;
    final ref = _f.doc('${me}_$id');
    final s = await ref.get();
    if (s.exists) {
      await ref.delete();
    } else {
      await ref.set({
        ..._mine(),
        'to': id,
        'toName': (d['name'] ?? '').toString(),
        'toPic': (d['pic'] ?? '').toString(),
        'at': FieldValue.serverTimestamp(),
      });
      // followed: their chat shows up in my Chats list at once
      addChatFor(id, (d['name'] ?? '').toString(), (d['pic'] ?? '').toString());
    }
  }

  /// someone opened this person's profile
  static Future<void> visit(Map<String, dynamic> d) async {
    final id = (d['sid'] ?? '').toString();
    if (id.isEmpty || id == me || Me.hidden) return; // invisible owner leaves no visitor mark
    try {
      await _v.doc('${me}_$id').set({..._mine(), 'to': id, 'at': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  static Future<int> _count(Query<Map<String, dynamic>> q) async {
    try {
      final r = await q.count().get();
      return r.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<Map<String, int>> counts(String id) async {
    final following = await _f.where('from', isEqualTo: id).get();
    final followers = await _f.where('to', isEqualTo: id).get();
    final a = following.docs.map((e) => e['to'].toString()).toSet();
    final b = followers.docs.map((e) => e['from'].toString()).toSet();
    return {
      'following': a.length,
      'followers': b.length,
      'friends': a.intersection(b).length,
      'visitors': await _count(_v.where('to', isEqualTo: id)),
    };
  }

  /// list of people: kind = following / followers / friends / visitors
  static Future<List<Map<String, dynamic>>> list(String id, String kind) async {
    Map<String, dynamic> from(QueryDocumentSnapshot<Map<String, dynamic>> e) =>
        {'sid': e['from'], 'name': e['fromName'] ?? '', 'pic': e['fromPic'] ?? ''};
    Map<String, dynamic> to(QueryDocumentSnapshot<Map<String, dynamic>> e) =>
        {'sid': e['to'], 'name': e['toName'] ?? '', 'pic': e['toPic'] ?? ''};
    if (kind == 'visitors') {
      // newest visitor first, each person once
      final q = await _v.where('to', isEqualTo: id).limit(300).get();
      final docs = [...q.docs]..sort((a, b) {
          final x = a.data()['at'], y = b.data()['at'];
          return (y is Timestamp ? y.millisecondsSinceEpoch : 0).compareTo(x is Timestamp ? x.millisecondsSinceEpoch : 0);
        });
      final seen = <String>{};
      return [
        for (final e in docs)
          if (seen.add(e['from'].toString())) {...from(e), 'at': e.data()['at']}
      ];
    }
    final following = await _f.where('from', isEqualTo: id).limit(500).get();
    if (kind == 'following') return following.docs.map(to).toList();
    final followers = await _f.where('to', isEqualTo: id).limit(500).get();
    if (kind == 'followers') return followers.docs.map(from).toList();
    final a = following.docs.map((e) => e['to'].toString()).toSet();
    return followers.docs.where((e) => a.contains(e['from'].toString())).map(from).toList();
  }
}

/// Following / Followers / Friends / Visitors numbers; tap one to see the people.
class FollowCounts extends StatefulWidget {
  final String id;
  final Color color;
  final bool showFriends;
  const FollowCounts({super.key, required this.id, this.color = Colors.white, this.showFriends = true});
  @override
  State<FollowCounts> createState() => _FollowCountsState();
}

class _FollowCountsState extends State<FollowCounts> {
  Map<String, int> c = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    Follow.counts(widget.id).then((v) {
      if (mounted) setState(() => c = v);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    Widget stat(String k, String t) => Expanded(
          child: InkWell(
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => FollowListPage(id: widget.id, kind: k, title: t)));
              _load(); // fresh numbers after following / unfollowing from the list
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                Text('${c[k] ?? 0}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: widget.color)),
                // one line, never broken like "Followin g"
                FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, softWrap: false, style: TextStyle(color: widget.color.withValues(alpha: 0.6), fontSize: 13))),
              ]),
            ),
          ),
        );
    return Row(children: [
      if (widget.showFriends) stat('friends', 'Friends'),
      stat('following', 'Following'),
      stat('followers', 'Followers'),
      stat('visitors', 'Visitors'),
    ]);
  }
}

class FollowListPage extends StatelessWidget {
  final String id, kind, title;
  const FollowListPage({super.key, required this.id, required this.kind, required this.title});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: Follow.list(id, kind),
          builder: (_, s) {
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final l = s.data!;
            if (l.isEmpty) return const Center(child: Text('Nobody yet', style: TextStyle(color: kSub)));
            return ListView.builder(
              itemCount: l.length,
              itemBuilder: (_, i) {
                final d = l[i];
                return ListTile(
                  leading: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 44),
                  title: Text((d['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('ID ${d['sid']}${d['at'] is Timestamp ? '  ·  ${_ago(d['at'] as Timestamp)}' : ''}', style: const TextStyle(color: kSub)),
                  // Follow / Follow back / Following on every list
                  trailing: SizedBox(width: 112, child: FollowButton(data: d, small: true)),
                  onTap: () => showUserCard(context, d),
                );
              },
            );
          },
        ),
      );
}

/// Follow / Following / Follow back / Friends button
class FollowButton extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool small;
  const FollowButton({super.key, required this.data, this.small = false});

  @override
  Widget build(BuildContext context) {
    final id = (data['sid'] ?? '').toString();
    if (id.isEmpty || id == Me.shownId) return const SizedBox.shrink();
    return StreamBuilder<bool>(
      stream: Follow.iFollow(id),
      builder: (_, a) => StreamBuilder<bool>(
        stream: Follow.followsMe(id),
        builder: (_, b) {
          final iF = a.data ?? false, theyF = b.data ?? false;
          final label = iF ? (theyF ? 'Friends' : 'Following') : (theyF ? 'Follow back' : 'Follow');
          return GestureDetector(
            onTap: () => Follow.toggle(data),
            child: Container(
              height: small ? 32 : 44,
              padding: EdgeInsets.symmetric(horizontal: small ? 14 : 0),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: iF ? null : const LinearGradient(colors: [Color(0xFFFF5FA2), Color(0xFF8A4DFF)]),
                color: iF ? kCard2 : null,
              ),
              child: Text(label, style: TextStyle(fontWeight: FontWeight.w900, fontSize: small ? 13 : 15)),
            ),
          );
        },
      ),
    );
  }
}


String _ago(Timestamp t) {
  final m = DateTime.now().difference(t.toDate()).inMinutes;
  if (m < 1) return 'just now';
  if (m < 60) return '$m min ago';
  if (m < 1440) return '${m ~/ 60} h ago';
  return '${m ~/ 1440} d ago';
}
