// PK battle between two live hosts: 3 minutes, score = gifts, winner banner.
// A host starts it by picking another live; it runs when both picked each other
// (the other host taps PK and picks back, or accepts from the invite strip).
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'fx.dart';
import 'me.dart' show toast;
import 'social.dart' show ii;
import 'ui.dart';

const kPkSeconds = 180;

CollectionReference<Map<String, dynamic>> get livesCol => Cloud.db.collection('lives');

/// Is this live really on? The host's phone marks it every 45 s ('hb'); no mark for 4 minutes = the app was
/// closed or crashed. Lives from older builds have no mark: they count for 30 minutes from the start.
bool liveFresh(Map<String, dynamic> d) {
  final marked = d.containsKey('hb');
  final t = marked ? d['hb'] : d['startedAt'];
  if (t is! Timestamp) return true; // just written, the server time is not back yet
  return DateTime.now().difference(t.toDate()).inMinutes < (marked ? 4 : 30);
}

/// The live this phone started last: remembered so one left behind by a crash is removed next time.
Future<void> rememberLive(String id) async {
  final p = await SharedPreferences.getInstance();
  await p.setString('myLive', id);
}

Future<void> dropOldLive() async {
  try {
    final p = await SharedPreferences.getInstance();
    final id = p.getString('myLive') ?? '';
    if (id.isEmpty) return;
    await livesCol.doc(id).delete();
    await p.remove('myLive');
  } catch (_) {}
}

int _ms(Object? t) => t is Timestamp ? t.millisecondsSinceEpoch : 0;

/// Host: choose the other live for PK.
Future<void> pickPk(BuildContext context, String myLiveId) async {
  final q = await livesCol.orderBy('startedAt', descending: true).limit(30).get();
  final others = q.docs.where((d) => d.id != myLiveId && liveFresh(d.data())).toList();
  if (!context.mounted) return;
  if (others.isEmpty) {
    toast(context, 'No other host is live right now');
    return;
  }
  showModalBottomSheet(
    context: context,
    backgroundColor: kCard,
    builder: (c) => SafeArea(
      child: ListView(shrinkWrap: true, children: [
        const Padding(
          padding: EdgeInsets.all(14),
          child: Text('PK with...', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        ),
        for (final d in others)
          ListTile(
            leading: Avatar((d.data()['name'] ?? '?').toString(), pic: (d.data()['pic'] ?? '').toString(), size: 40),
            title: Text((d.data()['name'] ?? '').toString()),
            subtitle: Text('ID ${d.data()['shortId'] ?? ''}${d.data()['pkWith'] == myLiveId ? '  - invited you!' : ''}'),
            trailing: const Pill('PK', Color(0xFFFF2D55)),
            onTap: () async {
              Navigator.pop(c);
              await livesCol.doc(myLiveId).update({'pkWith': d.id, 'pkAt': FieldValue.serverTimestamp()});
            },
          ),
      ]),
    ),
  );
}

Future<void> endPk(String myLiveId) async {
  try {
    await livesCol.doc(myLiveId).update({'pkWith': FieldValue.delete(), 'pkAt': FieldValue.delete()});
  } catch (_) {}
}

/// Score bar shown in a live (for host and viewers).
class PkBar extends StatefulWidget {
  final String liveId;
  final bool isHost;
  const PkBar({super.key, required this.liveId, this.isHost = false});
  @override
  State<PkBar> createState() => _PkBarState();
}

class _PkBarState extends State<PkBar> {
  Map<String, dynamic> me = {};
  Map<String, dynamic> other = {};
  String otherId = '';
  List<Map<String, dynamic>> myGifts = [];
  List<Map<String, dynamic>> otherGifts = [];
  StreamSubscription? s1, s2, s3, s4;
  Timer? tick;

  @override
  void initState() {
    super.initState();
    s1 = livesCol.doc(widget.liveId).snapshots().listen((d) {
      if (!mounted) return;
      me = d.data() ?? {};
      final w = (me['pkWith'] ?? '').toString();
      if (w != otherId) _watchOther(w);
      setState(() {});
    });
    s3 = livesCol
        .doc(widget.liveId)
        .collection('comments')
        .where('type', isEqualTo: 'gift')
        .limit(300)
        .snapshots()
        .listen((q) {
      if (mounted) setState(() => myGifts = q.docs.map((e) => e.data()).toList());
    });
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && active) setState(() {});
    });
  }

  void _watchOther(String id) {
    otherId = id;
    s2?.cancel();
    s4?.cancel();
    other = {};
    otherGifts = [];
    if (id.isEmpty) return;
    s2 = livesCol.doc(id).snapshots().listen((d) {
      if (mounted) setState(() => other = d.data() ?? {});
    });
    s4 = livesCol
        .doc(id)
        .collection('comments')
        .where('type', isEqualTo: 'gift')
        .limit(300)
        .snapshots()
        .listen((q) {
      if (mounted) setState(() => otherGifts = q.docs.map((e) => e.data()).toList());
    });
  }

  bool get active => otherId.isNotEmpty && other['pkWith'] == widget.liveId;
  int get start => _ms(me['pkAt']) > _ms(other['pkAt']) ? _ms(me['pkAt']) : _ms(other['pkAt']);
  int get left {
    if (start == 0) return kPkSeconds;
    final l = kPkSeconds - (DateTime.now().millisecondsSinceEpoch - start) ~/ 1000;
    return l < 0 ? 0 : l;
  }

  int _score(List<Map<String, dynamic>> gifts) {
    var s = 0;
    for (final g in gifts) {
      final at = _ms(g['at']);
      if (start > 0 && at >= start && at <= start + kPkSeconds * 1000) s += ii(g['price']);
    }
    return s;
  }

  @override
  void dispose() {
    s1?.cancel();
    s2?.cancel();
    s3?.cancel();
    s4?.cancel();
    tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (otherId.isEmpty) return const SizedBox();
    if (!active) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Glossy(
          colors: const [Color(0xFF5B1A8A), Color(0xFF240B3A)],
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            const Icon(Icons.sports_mma_rounded, color: Colors.white),
            const SizedBox(width: 6),
            Expanded(
                child: Text('PK invite sent to ${other['name'] ?? '...'} - waiting',
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            if (widget.isHost)
              TextButton(onPressed: () => endPk(widget.liveId), child: const Text('Cancel')),
          ]),
        ),
      );
    }
    final a = _score(myGifts), b = _score(otherGifts);
    final total = a + b;
    final frac = total == 0 ? 0.5 : a / total;
    final done = left == 0;
    final mm = (left ~/ 60).toString(), ss = (left % 60).toString().padLeft(2, '0');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Row(children: [
              Avatar((me['name'] ?? '?').toString(), pic: (me['pic'] ?? '').toString(), size: 30),
              const SizedBox(width: 4),
              Flexible(
                  child: Text((me['name'] ?? '').toString(),
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900))),
            ]),
          ),
          Glossy(
            colors: const [Color(0xFFFF2D55), Color(0xFF7B1FA2)],
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            child: Text(done ? 'PK END' : 'PK  $mm:$ss', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Flexible(
                  child: Text((other['name'] ?? '').toString(),
                      overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900))),
              const SizedBox(width: 4),
              Avatar((other['name'] ?? '?').toString(), pic: (other['pic'] ?? '').toString(), size: 30),
            ]),
          ),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 20,
            child: Row(children: [
              Expanded(
                flex: (frac * 1000).round().clamp(60, 940).toInt(),
                child: Container(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.only(left: 6),
                  decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xFFFF4F7B), Color(0xFFFF9A5C)])),
                  child: Text('$a', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                ),
              ),
              Expanded(
                flex: 1000 - (frac * 1000).round().clamp(60, 940).toInt(),
                child: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 6),
                  decoration: const BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0xFF3FA9FF), Color(0xFF5B5BFF)])),
                  child: Text('$b', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                ),
              ),
            ]),
          ),
        ),
        if (done) ...[
          const SizedBox(height: 8),
          Spin3D(
            child: Glossy(
              colors: const [Color(0xFFFFE08A), Color(0xFFB8862B)],
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Text(
                a == b ? 'DRAW!' : '${a > b ? me['name'] : other['name']} WINS!',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF2A1A00)),
              ),
            ),
          ),
          if (widget.isHost)
            TextButton(onPressed: () => endPk(widget.liveId), child: const Text('Close PK')),
        ],
      ]),
    );
  }
}


/// Host: random PK match with any other live host.
Future<void> randomPk(BuildContext context, String myLiveId) async {
  final q = await livesCol.orderBy('startedAt', descending: true).limit(30).get();
  final others = q.docs.where((d) => d.id != myLiveId && d.data()['pkWith'] == null && liveFresh(d.data())).toList();
  if (!context.mounted) return;
  if (others.isEmpty) {
    toast(context, 'No free host to match right now - try again soon');
    return;
  }
  others.shuffle();
  final d = others.first;
  await livesCol.doc(myLiveId).update({'pkWith': d.id, 'pkAt': FieldValue.serverTimestamp()});
  if (context.mounted) toast(context, 'Match sent to ${d.data()['name'] ?? 'a host'} - PK starts when they accept');
}
