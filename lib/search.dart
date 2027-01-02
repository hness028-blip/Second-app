// Search by ID: finds the person (their newest public card) and the room with that ID. A person whose public card was
// never saved (weak internet, daily limit) is found by the account itself.
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'cloud.dart';
import 'liveroom.dart' show LiveRoomPage;
import 'social.dart' show showUserCard, ShinyName, isSpecialId;
import 'fx.dart' show tierOf;
import 'ownnow.dart' show OwnNow;
import 'ui.dart';

/// a card made from the account (users/<uid>), for a person without a saved public card
Map<String, dynamic> cardOfAccount(String id, String uid, Map<String, dynamic> d) {
  final w = d['wallet'] is Map ? d['wallet'] as Map : const {};
  final own = (d['owner'] == true ? '143' : w['prettyId'] ?? '').toString();
  final light = (w['light'] ?? '').toString(), thumb = (w['thumb'] ?? '').toString();
  return {
    'uid': uid,
    'sid': own.isNotEmpty ? own : id,
    'pretty': own.isNotEmpty,
    'name': (d['name'] ?? 'User').toString(),
    'nf': (d['nf'] ?? '').toString(),
    'pic': light.isNotEmpty ? light : (thumb.length < 90000 ? thumb : ''),
    'roles': const <String>[],
  };
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final q = TextEditingController();
  bool busy = false;
  Map<String, dynamic>? user;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> rooms = [];
  DocumentSnapshot<Map<String, dynamic>>? nowIn; // the room this person is sitting in right now
  String msg = 'Type an ID and tap search';

  @override
  void dispose() {
    q.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final id = q.text.trim();
    if (id.isEmpty) return;
    setState(() {
      busy = true;
      user = null;
      rooms = [];
      nowIn = null;
      msg = '';
    });
    try {
      const wait = Duration(seconds: 12);
      final u = await Cloud.db.collection('pub').doc(id).get().timeout(wait);
      final r = await Cloud.db.collection('rooms').where('sid', isEqualTo: id.toUpperCase()).limit(5).get().timeout(wait);
      final who = u.data()?['name'] == null ? await byAccount(id).timeout(wait) ?? u.data() : OwnNow.card(u.data()!, id);
      // the room they are in right now (their public card keeps it)
      final cur = (who?['room'] ?? '').toString();
      DocumentSnapshot<Map<String, dynamic>>? ni;
      if (cur.isNotEmpty && !r.docs.any((d) => d.id == cur)) {
        try {
          ni = await Cloud.db.collection('rooms').doc(cur).get();
          if (!(ni.exists)) ni = null;
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        nowIn = ni;
        user = who;
        rooms = r.docs.where((d) => d.data()['closed'] != true).toList();
        if (user == null && rooms.isEmpty) msg = 'Nothing found for ID $id';
      });
    } catch (e) {
      final t = '$e';
      final busyNet = e is TimeoutException || t.contains('unavailable') || t.contains('resource-exhausted') || t.contains('quota');
      if (mounted) setState(() => msg = busyNet ? 'No answer from the server. The ID can still be right - please try again in a little while.' : 'Search failed: $e');
    }
    if (mounted) setState(() => busy = false);
  }

  /// ids/<ID> -> the login -> its account: the same fields a public card has
  static Future<Map<String, dynamic>?> byAccount(String id) async {
    if (id.contains('/')) return null;
    final uid = ((await Cloud.db.collection('ids').doc(id).get()).data()?['uid'] ?? '').toString();
    if (uid.isEmpty) return null;
    final d = (await Cloud.db.collection('users').doc(uid).get()).data();
    if (d == null) return null;
    final card = cardOfAccount(id, uid, d);
    // the person uses a special ID now: that card is the living one (messages go there)
    if (card['sid'] != id) {
      final p = (await Cloud.db.collection('pub').doc(card['sid'].toString()).get()).data();
      if (p != null) return p;
    }
    return card;
  }

  Widget _roomTile(String id, Map<String, dynamic> d, String label) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Material(
          color: kCard,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id))),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Avatar((d['title'] ?? 'R').toString(), pic: (d['rpic'] ?? d['pic'] ?? '').toString(), size: 54, ring: false),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: const TextStyle(color: kGold, fontSize: 11, fontWeight: FontWeight.w800)),
                    Text((d['title'] ?? 'Room').toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    Text('Room ID ${d['sid'] ?? ''}', style: const TextStyle(color: kSub, fontSize: 12)),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), gradient: goldGrad),
                  child: const Text('Join', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                ),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          // a search bar like a browser's address bar (no popup): back, field, clear, search
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 10, 6),
            child: Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_rounded)),
              Expanded(
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.only(left: 14, right: 4),
                  decoration: BoxDecoration(
                    color: kCard2,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: kGold.withValues(alpha: 0.4)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.search_rounded, color: kSub, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: q,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _go(),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                            hintText: 'Search user ID or room ID', border: InputBorder.none, isDense: true),
                      ),
                    ),
                    if (q.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20, color: kSub),
                        onPressed: () => setState(() => q.clear()),
                      ),
                  ]),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: _go,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: goldGrad),
                  child: const Icon(Icons.search_rounded, color: Colors.black),
                ),
              ),
            ]),
          ),
          Expanded(
            child: busy
                ? const Center(child: CircularProgressIndicator())
                : ListView(padding: const EdgeInsets.all(12), children: [
                    if (msg.isNotEmpty)
                      Padding(padding: const EdgeInsets.all(20), child: Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: kSub))),
                    if (user != null)
                      Material(
                        color: kCard,
                        borderRadius: BorderRadius.circular(18),
                        child: ListTile(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          leading: Avatar((user!['name'] ?? '?').toString(), pic: (user!['pic'] ?? '').toString(), size: 50),
                          title: ShinyName((user!['name'] ?? '').toString(), font: (user!['nf'] ?? '').toString(), tier: tierOf(user!), size: 16, special: isSpecialId(user!)),
                          subtitle: Text('ID ${user!['sid'] ?? q.text.trim()}', style: const TextStyle(color: kSub)),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showUserCard(context, {...user!, 'sid': user!['sid'] ?? q.text.trim()}),
                        ),
                      ),
                    if (nowIn != null) _roomTile(nowIn!.id, nowIn!.data() ?? {}, 'IN THIS ROOM NOW'),
                    for (final r in rooms) _roomTile(r.id, r.data(), 'ROOM'),
                  ]),
          ),
        ]),
      ),
    );
  }
}
