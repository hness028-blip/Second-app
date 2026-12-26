// BD monthly reward (owner 23 Dec): a BD is paid once a month and gets a small pack of props with it - entries, a frame,
// a mic wave and a little gold for gifts. bdreward/<uid>: first (month the BD was first seen), got (months already taken).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'ledger.dart' show Ledger;
import 'flavor.dart';
import 'me.dart' show toast, fmt;
import 'state.dart';
import 'ui.dart';

bool get isBd => Me.roles.contains('BD') || Me.roles.contains('Super BD') || Me.role == 'BD' || Me.role == 'Super BD';

const kBdGold = 5000 * kCoinX;
const kBdDays = 30;
const kBdItems = [
  ['xcar_ruby', 'Ruby Supercar entry'],
  ['xcar_emerald', 'Emerald Supercar entry'],
  ['fr_emerald2', 'Emerald Crown frame'],
  ['wave_stars', 'Star Orbit mic wave'],
];

String _month() {
  final d = DateTime.now().toUtc();
  return '${d.year}-${d.month.toString().padLeft(2, '0')}';
}

class BdReward {
  static DocumentReference<Map<String, dynamic>>? get _doc {
    final u = Cloud.user?.uid;
    return u == null ? null : Cloud.db.collection('bdreward').doc(u);
  }

  /// remembers the month this BD started; the first pack comes with the next month
  static Future<Map<String, dynamic>> touch() async {
    final r = _doc;
    if (r == null || !isBd) return const {};
    final d = (await r.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 10))).data();
    if (d?['first'] != null) return d!;
    final n = {'first': _month(), 'got': <String>[], 'sid': Me.shownId, 'name': Me.name};
    await r.set(n, SetOptions(merge: true)).timeout(const Duration(seconds: 10));
    return n;
  }

  static bool ready(Map<String, dynamic> d) => d['first'] != null && d['first'] != _month() && !((d['got'] as List?) ?? const []).contains(_month());

  /// '' = given, else the reason. The server record is written first, so a month can never be taken twice.
  static Future<String> claim() async {
    final r = _doc;
    if (r == null || !isBd) return 'Only for BDs';
    final m = _month();
    try {
      final ok = await Cloud.db.runTransaction<bool>((t) async {
        final d = (await t.get(r)).data() ?? {};
        if (!ready(d)) return false;
        t.update(r, {'got': FieldValue.arrayUnion([m]), 'lastAt': FieldValue.serverTimestamp()});
        return true;
      });
      if (!ok) return 'Already taken - the next one opens on the 1st';
    } catch (_) {
      return 'No answer from the server - try again';
    }
    final now = nowSec();
    for (final i in kBdItems) {
      final cur = Me.bag[i[0]] ?? 0;
      Me.bag[i[0]] = (cur > now ? cur : now) + kBdDays * 86400;
    }
    Me.gold += kBdGold;
    await Me.save();
    Ledger.log('Reward', 'BD reward', coins: kBdGold);
    return '';
  }
}

class BdRewardBody extends StatefulWidget {
  const BdRewardBody({super.key});
  @override
  State<BdRewardBody> createState() => _BdRewardBodyState();
}

class _BdRewardBodyState extends State<BdRewardBody> {
  Map<String, dynamic>? d;
  bool busy = false, failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final x = await BdReward.touch();
      if (mounted) setState(() => d = x);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ok = d != null && BdReward.ready(d!);
    return ListView(padding: const EdgeInsets.all(12), children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(colors: [Color(0xFF3A1F7A), Color(0xFF160C33)]),
          border: Border.all(color: const Color(0xFFB79CFF)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('BD monthly reward', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          for (final i in kBdItems)
            ListTile(
              dense: true,
              leading: const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFFD75A)),
              title: Text(i[1], style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: const Text('$kBdDays days', style: TextStyle(color: kSub)),
            ),
          ListTile(
            dense: true,
            leading: const Icon(Icons.monetization_on_rounded, color: Color(0xFFFFD75A)),
            title: Text('${fmt(kBdGold)} $kCoinName for gifts', style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: !ok || busy
                ? null
                : () async {
                    setState(() => busy = true);
                    final e = await BdReward.claim();
                    if (!mounted) return;
                    toast(this.context, e.isEmpty ? 'Reward added - use the props from your Store' : e);
                    setState(() => busy = false);
                    _load();
                  },
            child: Text(failed ? 'Could not load - open this page again' : (d == null ? 'Loading...' : (ok ? 'Take this month\'s reward' : 'Opens on the 1st of next month'))),
          ),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.all(10),
        child: Text('The BD salary is paid once a month and this pack comes with it.', style: TextStyle(color: Colors.white60, fontSize: 12)),
      ),
    ]);
  }
}
