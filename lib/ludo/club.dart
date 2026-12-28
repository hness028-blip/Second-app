// AFFI Ludo: clubs, the weekly league and the weekly prizes.
import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue, SetOptions;
import 'package:flutter/material.dart';

import '../cloud.dart';
import '../ledger.dart' show Ledger;
import '../state.dart';
import '../words.dart' show Words;
import 'art.dart';
import 'dice.dart' show Floating;
import 'home.dart';
import 'play.dart' show LudoDialog;
import 'sfx.dart';
import 'wallet.dart';

typedef Row1 = Map<String, dynamic>;
/// badge of a club: his 3D pictures; the names stay, so clubs that are there keep their badge
const _clubPic = {'lion_face': 'lion', 'eagle': 'eagle', 'crown': 'crown', 'dragon_face': 'dragon', 'fire': 'fire', 'high_voltage': 'bolt', 'trophy': 'cup', 'shield': 'shield', 'rocket': 'rocket', 'tiger_face': 'tiger', 'wolf': 'wolf', 'unicorn': 'unicorn'};
Widget clubBadge(String icon, double s) => ClipRRect(
      borderRadius: BorderRadius.circular(s * .2),
      child: Image.asset('assets/ludo/c_${_clubPic[icon] ?? 'shield'}.webp', width: s, height: s, fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium),
    );
const kClubIcons = ['lion_face', 'eagle', 'crown', 'dragon_face', 'fire', 'high_voltage', 'trophy', 'shield', 'rocket', 'tiger_face', 'wolf', 'unicorn'];

Future<List<Row1>> _top(String col, int n) async {
  final q = await Cloud.db.collection(col).orderBy('pts', descending: true).limit(n).get().timeout(const Duration(seconds: 12));
  return [for (final d in q.docs) {...d.data(), 'id': d.id}];
}

/// last week's place: my league prize and my club's prize, once
Future<void> claimWeek(BuildContext context) async {
  final u = Cloud.user?.uid ?? '', wk = weekKey(1);
  if (u.isEmpty || LM.m['claim'] == wk) return;
  final played = LM.m['wk'] == wk && LM.stat('pts') > 0;
  if (!played) return; // nothing to get for that week
  try {
    final won = <String>[];
    var gems = 0;
    final l = await _top('league_$wk', 10);
    final me = l.indexWhere((x) => x['id'] == u);
    if (me >= 0) {
      gems += prizeAt(kLeaguePrize, me);
      won.add('League: place ${me + 1}');
    }
    final c = '${LM.m['cwk'] ?? ''}'.split('|');
    if (c.length == 2 && c[0] == wk && c[1].isNotEmpty && LM.stat('cpts') > 0) {
      final q = await _top('clubweek_$wk', 10);
      final at = q.indexWhere((x) => x['id'] == c[1]);
      if (at >= 0) {
        gems += prizeAt(kClubPrize, at);
        won.add('Your club: place ${at + 1}');
      }
    }
    LM.m['claim'] = wk;
    Me.gold += gems;
    if (gems > 0) Ledger.log('Reward', 'Weekly prize: ${won.join(', ')}', coins: gems);
    await Me.save();
    if (gems == 0 || !context.mounted) return;
    Sfx.play('win');
    await showDialog(
      context: context,
      builder: (c) => LudoDialog(
        title: 'Weekly prize',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          pic3d('trophy', 110),
          for (final w in won) Text(w, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [gemIcon(36), const SizedBox(width: 8), GT('+${short(gems)}', size: 34)]),
          const SizedBox(height: 14),
          Btn3(onTap: () => Navigator.pop(c), child: const GT.white('Thank you', edge: Color(0xFF14480A))),
        ]),
      ),
    );
  } catch (_) {} // no internet: asked again at the next start
}

class PrizeRow extends StatelessWidget {
  const PrizeRow(this.l, {super.key});
  final List<int> l;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (final (t, i) in const [('1st', 0), ('2nd', 1), ('3rd', 2), ('4-10', 3)])
          Column(children: [Text(t, style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 15)), Row(children: [gemIcon(18), Text(' ${short(l[i])}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 16))])]),
      ]);
}

class RankLine extends StatelessWidget {
  const RankLine(this.place, this.pic, this.name, this.pts, {super.key, this.me = false, this.sub = ''});
  final int place, pts;
  final Widget pic;
  final String name, sub;
  final bool me;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: me ? const Color(0xCCB5650A) : const Color(0xAA1E1450), border: Border.all(color: me ? lGold : Colors.white24)),
        child: Row(children: [
          SizedBox(width: 40, child: Center(child: place < 3 ? pic3d(const ['1st_place_medal', '2nd_place_medal', '3rd_place_medal'][place], 34) : Text('${place + 1}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 18)))),
          const SizedBox(width: 8),
          pic,
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)), if (sub.isNotEmpty) Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12))])),
          Text(short(pts), style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 18)),
        ]),
      );
}

/// the first three on their gold, silver and bronze steps
class Podium extends StatelessWidget {
  const Podium(this.l, {super.key});
  final List<(Widget, String, int)> l; // picture, name, points - best first
  @override
  Widget build(BuildContext context) {
    Widget one(int i) {
      final h = const [104.0, 78.0, 58.0][i];
      const cols = [[Color(0xFFFFF1A8), Color(0xFFFFB52E), Color(0xFF9A5A00)], [Color(0xFFFFFFFF), Color(0xFFB9C6D6), Color(0xFF5F6E80)], [Color(0xFFFFD9B0), Color(0xFFD9833A), Color(0xFF7A3A0E)]];
      return Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          Floating(by: 3, turn: .02, ms: 2400 + i * 400, child: l[i].$1),
          const SizedBox(height: 6),
          Text(l[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13)),
          const SizedBox(height: 4),
          Container(
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols[i]),
              border: Border.all(color: Colors.white54, width: 1.6),
              boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 5))],
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [GT('${i + 1}', size: 34), Text(short(l[i].$3), style: const TextStyle(fontFamily: kFont, color: Color(0xFF3A1A00), fontSize: 15))]),
          ),
        ]),
      );
    }

    return SizedBox(height: 236, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [if (l.length > 1) one(1), one(0), if (l.length > 2) one(2)]));
  }
}

Widget _wait(AsyncSnapshot s, String empty) => Padding(
      padding: const EdgeInsets.all(30),
      child: Center(child: s.connectionState != ConnectionState.done ? const CircularProgressIndicator(color: lGold) : Text(s.hasError ? 'No connection - try again' : empty, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w700))),
    );

// ================================================================== league (tournament)
class LeaguePage extends StatefulWidget {
  const LeaguePage({super.key});
  @override
  State<LeaguePage> createState() => _LeaguePageState();
}

class _LeaguePageState extends State<LeaguePage> {
  int back = 0;
  late Future<List<Row1>> f = _top('league_${weekKey()}', 50);
  @override
  Widget build(BuildContext context) => Page3(
        'Weekly Tournament',
        FutureBuilder<List<Row1>>(
          future: f,
          builder: (_, s) => ListView(padding: const EdgeInsets.fromLTRB(14, 4, 14, 24), children: [
            Panel3(
              child: Column(children: [
                Text(back == 0 ? 'Ends in ${leftText(weekLeft())}' : 'Last week', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                const PrizeRow(kLeaguePrize),
                const SizedBox(height: 10),
                Text('Every online win gives 10 points and more on bigger tables. My points: ${LM.weekPoints}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(height: 10),
            Pick3(const [('0', 'This week'), ('1', 'Last week')], '$back', (v) => setState(() {
                  back = int.parse(v);
                  f = _top('league_${weekKey(back)}', 50);
                })),
            const SizedBox(height: 8),
            if (!s.hasData || s.data!.isEmpty)
              _wait(s, 'Nobody has points yet. Win an online game and be the first!')
            else ...[
              Podium([for (final d in s.data!.take(3)) (Face('${d['name']}', '${d['pic'] ?? ''}', size: 58, crown: '${d['crn'] ?? ''}'), '${d['name']}', ((d['pts'] as num?) ?? 0).toInt())]),
              const SizedBox(height: 8),
              for (var i = 0; i < s.data!.length; i++)
                RankLine(i, Face('${s.data![i]['name']}', '${s.data![i]['pic'] ?? ''}', size: 44, crown: '${s.data![i]['crn'] ?? ''}'), '${s.data![i]['name']}', ((s.data![i]['pts'] as num?) ?? 0).toInt(), me: s.data![i]['id'] == Cloud.user?.uid, sub: 'Level ${s.data![i]['lv'] ?? 1}   ID ${s.data![i]['sid'] ?? ''}'),
            ],
          ]),
        ),
      );
}

// ================================================================== clubs
class ClubsPage extends StatefulWidget {
  const ClubsPage({super.key});
  @override
  State<ClubsPage> createState() => _ClubsPageState();
}

class _ClubsPageState extends State<ClubsPage> {
  String tab = 'mine';
  late Future<Object?> f = _load();
  String get my => '${LM.m['club'] ?? ''}';

  Future<Object?> _load() async {
    final db = Cloud.db;
    if (tab == 'rank') {
      final l = await _top('clubweek_${weekKey()}', 30);
      return [
        for (final d in await Future.wait([for (final x in l) db.collection('clubs').doc('${x['id']}').get()]))
          if (d.exists) {...d.data()!, 'id': d.id, 'pts': l.firstWhere((x) => x['id'] == d.id)['pts']},
      ];
    }
    if (tab == 'all' || my.isEmpty) {
      final q = await db.collection('clubs').orderBy('n', descending: true).limit(60).get().timeout(const Duration(seconds: 12));
      return [for (final d in q.docs) {...d.data(), 'id': d.id}];
    }
    final d = await db.collection('clubs').doc(my).get().timeout(const Duration(seconds: 12));
    if (!d.exists) {
      LM.m['club'] = '';
      await Me.save();
      return _load();
    }
    final m = await db.collection('clubs').doc(my).collection('m').limit(100).get();
    int p(Row1 x) => x['wk'] == weekKey() ? ((x['pts'] as num?) ?? 0).toInt() : 0;
    final l = [for (final x in m.docs) {...x.data(), 'id': x.id}]..sort((a, b) => p(b) - p(a));
    return (<String, dynamic>{...d.data()!, 'id': d.id}, l);
  }

  void _again([String? t]) => setState(() {
        if (t != null) tab = t;
        f = _load();
      });

  Future<void> _make() async {
    final name = TextEditingController();
    var icon = kClubIcons.first;
    const cost = 500;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => LudoDialog(neon: true, 
          title: 'Make a club',
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, maxLength: 18, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18), decoration: const InputDecoration(hintText: 'Name of the club', hintStyle: TextStyle(color: Colors.white54), filled: true, fillColor: Color(0x55000000))),
            Wrap(spacing: 6, runSpacing: 6, children: [for (final i in kClubIcons) GestureDetector(onTap: () => set(() => icon = i), child: Container(padding: const EdgeInsets.all(5), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: icon == i ? const Color(0xFF35D6FF) : const Color(0x33000000), boxShadow: icon == i ? const [BoxShadow(color: Color(0xFF35D6FF), blurRadius: 10)] : null), child: clubBadge(i, 44)))]),
            const SizedBox(height: 14),
            Btn3(onTap: () => Navigator.pop(c, true), child: Row(mainAxisSize: MainAxisSize.min, children: [gemIcon(24), const SizedBox(width: 6), GT.white(Me.isOwner ? 'Free' : '$cost', size: 21, edge: const Color(0xFF14480A))])),
          ]),
        ),
      ),
    );
    final n = name.text.trim();
    if (ok != true || !mounted) return;
    if (n.length < 3) return ludoSay(context, 'The name needs 3 letters or more');
    if (Words.hasMine(n) && !Me.isOwner) return ludoSay(context, 'Please choose another name');
    if (!Me.isOwner && Me.gold < cost) return ludoSay(context, 'Not enough diamonds');
    try {
      final ref = Cloud.db.collection('clubs').doc();
      await ref.set({'name': n, 'icon': icon, 'host': Cloud.user!.uid, 'hostName': Me.name, 'n': 1, 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 12));
      if (!Me.isOwner) {
        Me.gold -= cost;
        Ledger.log('Store', 'Made the club "$n"', coins: -cost);
      }
      await _enter(ref.id, count: false);
    } catch (_) {
      if (mounted) ludoSay(context, 'No connection - try again');
    }
  }

  Future<void> _enter(String id, {bool count = true}) async {
    final u = Cloud.user?.uid;
    if (u == null) return;
    if (my.isNotEmpty) return ludoSay(context, 'Leave your club first');
    final ref = Cloud.db.collection('clubs').doc(id);
    try {
      if (count) {
        final d = await ref.get();
        if (((d.data()?['n'] as num?) ?? 0) >= 50) {
          if (mounted) ludoSay(context, 'This club is full (50)');
          return;
        }
        await ref.update({'n': FieldValue.increment(1)});
      }
      await ref.collection('m').doc(u).set({'name': Me.name, 'sid': Me.shownId, 'pic': Me.pic, 'crn': LM.worn('crown'), 'lv': LM.level, 'wk': weekKey(), 'pts': 0}, SetOptions(merge: true));
      LM.m['club'] = id;
      await Me.save();
      Sfx.play('open');
      if (mounted) _again('mine');
    } catch (_) {
      if (mounted) ludoSay(context, 'No connection - try again');
    }
  }

  Future<void> _leave(Row1 c) async {
    final u = Cloud.user?.uid;
    if (u == null) return;
    final sure = await showDialog<bool>(
      context: context,
      builder: (x) => LudoDialog(neon: true, title: c['host'] == u ? 'Close the club?' : 'Leave the club?', child: Row(children: [
        Expanded(child: Btn3(a: const Color(0xFFFF6B6B), b: const Color(0xFFC62828), onTap: () => Navigator.pop(x, true), child: const GT.white('Yes', edge: Color(0xFF5C0A0A)))),
        const SizedBox(width: 12),
        Expanded(child: Btn3(onTap: () => Navigator.pop(x), child: const GT.white('No', edge: Color(0xFF14480A)))),
      ])),
    );
    if (sure != true) return;
    final ref = Cloud.db.collection('clubs').doc(my);
    try {
      await ref.collection('m').doc(u).delete();
      c['host'] == u ? await ref.delete() : await ref.update({'n': FieldValue.increment(-1)});
    } catch (_) {}
    LM.m['club'] = '';
    await Me.save();
    if (mounted) _again('all');
  }

  @override
  Widget build(BuildContext context) => ThemeBg(
        'neon',
        child: SafeArea(
          bottom: false,
          child: Column(children: [
            const TopBar3(),
            const GT('Clubs', size: 38),
            const SizedBox(height: 8),
            Pick3([if (my.isNotEmpty) ('mine', 'My club'), ('all', 'All clubs'), ('rank', 'Ranking')], my.isEmpty && tab == 'mine' ? 'all' : tab, _again),
            Expanded(
              child: FutureBuilder<Object?>(
                future: f,
                builder: (_, s) {
                  final d = s.data;
                  return RefreshIndicator(
                    onRefresh: () async => _again(),
                    child: ListView(padding: EdgeInsets.fromLTRB(14, 12, 14, 100 + MediaQuery.of(context).padding.bottom), children: [
                      if (tab == 'rank') ...[NeonBox(child: Column(children: [Text('Every member who played gets the prize. Ends in ${leftText(weekLeft())}', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)), const SizedBox(height: 10), const PrizeRow(kClubPrize)])), const SizedBox(height: 8)],
                      if (tab != 'rank' && my.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Center(child: Btn3(a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), onTap: _make, child: const GT.white('Make a club', size: 20, edge: Color(0xFF7A1E00))))),
                      if (s.connectionState != ConnectionState.done || d == null)
                        _wait(s, 'No clubs yet')
                      else if (d is (Row1, List<Row1>)) ...[
                        NeonBox(
                          child: Row(children: [
                            clubBadge('${d.$1['icon']}', 76),
                            const SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [FittedBox(child: GT('${d.$1['name']}', size: 25)), Text('${d.$2.length} members', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)), Text('Host: ${d.$1['hostName'] ?? ''}', style: const TextStyle(color: Colors.white70))])),
                            IconButton(onPressed: () => _leave(d.$1), icon: const Icon(Icons.logout_rounded, color: Colors.white)),
                          ]),
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < d.$2.length; i++)
                          RankLine(i, Face('${d.$2[i]['name']}', '${d.$2[i]['pic'] ?? ''}', size: 44, crown: '${d.$2[i]['crn'] ?? ''}'), '${d.$2[i]['name']}', d.$2[i]['wk'] == weekKey() ? ((d.$2[i]['pts'] as num?) ?? 0).toInt() : 0, me: d.$2[i]['id'] == Cloud.user?.uid, sub: 'Level ${d.$2[i]['lv'] ?? 1}   ID ${d.$2[i]['sid'] ?? ''}'),
                      ] else if (d is List && d.isEmpty)
                        _wait(s, tab == 'rank' ? 'No club has points this week yet' : 'No clubs yet. Make the first one!')
                      else if (d is List)
                        for (var i = 0; i < d.length; i++)
                          () {
                            final c = d[i] as Row1;
                            return GestureDetector(
                              onTap: () => c['id'] == my || my.isNotEmpty ? null : _enter('${c['id']}'),
                              child: RankLine(i, clubBadge('${c['icon']}', 46), '${c['name']}', ((c[tab == 'rank' ? 'pts' : 'n'] as num?) ?? 0).toInt(), me: c['id'] == my, sub: '${c['n']}/50 members${my.isEmpty ? '  -  tap to join' : ''}'),
                            );
                          }(),
                    ]),
                  );
                },
              ),
            ),
          ]),
        ),
      );
}
