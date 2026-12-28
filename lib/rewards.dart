// Rewards centre: weekly + monthly buying rewards, room rewards (gifts received in my room
// this week), and the winners of the week (top buyer / top room) with their own prizes.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'fx.dart' show ShinyLevelBar;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'ledger.dart' show Ledger;
import 'me.dart' show fmt, toast, page, kRoomTiers, kTeal;
import 'state.dart';
import 'svga.dart' show ZipAnim;
import 'ui.dart';
import 'bdreward.dart' show BdRewardBody, isBd;
import 'roomhub.dart' show roomWeekGifts;

const _kD = 86400;

/// [spend in $, gold reward, item key, item days, item name]
const kWeekBuy = [
  [10, 1400, 'wave_peach', 3, 'Soft Peach mic wave'],
  [50, 8000, 'fr_emerald2', 7, 'Emerald Crown frame'],
  [100, 18000, 'xcar_ruby', 7, 'Ruby Supercar'],
  [500, 100000, 'fr_blackdragon', 15, 'Black Dragon frame'],
];
const kMonthBuy = [
  [50, 7000, 'wave_stars', 15, 'Star Orbit mic wave'],
  [200, 30000, 'fr_whitecrown', 30, 'White-Gold Crown frame'],
  [1000, 160000, 'xcar_black', 30, 'Black Pearl Supercar'],
  [5000, 900000, 'wave_galaxy', 30, 'Galaxy Pulse mic wave'],
];

String _week() {
  final d = DateTime.now();
  final m = d.subtract(Duration(days: d.weekday - 1));
  return 'w${m.year}-${m.month}-${m.day}';
}

String _month() {
  final d = DateTime.now();
  return 'm${d.year}-${d.month}';
}

class Rw {
  static Map<String, dynamic> s = {};
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      s = jsonDecode(p.getString('rewards') ?? '{}') as Map<String, dynamic>;
    } catch (_) {
      s = {};
    }
  }

  static Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('rewards', jsonEncode(s));
  }

  static int got(String k) => (s[k] is num) ? (s[k] as num).toInt() : 0;
  static bool claimed(String k) => s['c_$k'] == true;

  /// called when bought gold arrives (owner / reseller)
  static Future<void> addBought(int g) async {
    await load();
    s[_week()] = got(_week()) + g;
    s[_month()] = got(_month()) + g;
    await save();
  }
}

void _give(int gold, String item, int days) {
  Me.gold += gold;
  final now = nowSec();
  final cur = Me.bag[item] ?? 0;
  Me.bag[item] = (cur > now ? cur : now) + days * _kD;
  Me.save();
  Ledger.log('Reward', 'Buying reward: $gold coins + $item for $days days', coins: gold);
}

class RewardsPage extends StatefulWidget {
  final int startTab;
  const RewardsPage({super.key, this.startTab = 0});
  @override
  State<RewardsPage> createState() => _RewardsPageState();
}

class _RewardsPageState extends State<RewardsPage> {
  late int tab = widget.startTab;
  int roomWeek = 0;
  String roomId = '';

  @override
  void initState() {
    super.initState();
    Rw.load().then((_) => mounted ? setState(() {}) : null);
    _room();
  }

  Future<void> _room() async {
    try {
      final me = Cloud.user?.uid;
      if (me == null) return;
      final q = await Cloud.db.collection('rooms').where('ownerId', isEqualTo: me).limit(1).get();
      if (q.docs.isEmpty) return;
      final d = q.docs.first.data();
      roomId = q.docs.first.id;
      roomWeek = roomWeekGifts(d);
      if (mounted) setState(() {});
    } catch (_) {}
  }

  Widget _tier({required String title, required double prog, required String reward, required bool ok,
      required bool done, required VoidCallback onClaim, IconData icon = Icons.card_giftcard_rounded}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: ok ? const [Color(0xFF5A3A0A), Color(0xFF2A1A06)] : const [Color(0xFF1A2F55), Color(0xFF101E3A)]),
        border: Border.all(color: ok ? const Color(0xFFE0B354) : Colors.white12),
      ),
      child: Row(children: [
        Icon(icon, color: ok ? const Color(0xFFFFD75A) : Colors.white54, size: 40),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: ShinyLevelBar(value: (prog.clamp(0.0, 1.0)).toDouble(), level: 60, height: (7).toDouble()),
            ),
            const SizedBox(height: 5),
            Text(reward, style: const TextStyle(color: Color(0xFFFFE08A), fontSize: 12.5)),
          ]),
        ),
        const SizedBox(width: 8),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: done ? Colors.white12 : (ok ? const Color(0xFFFFC23A) : Colors.white12)),
          onPressed: done
              ? null
              : () {
                  if (!ok) {
                    toast(context, 'Not reached yet');
                    return;
                  }
                  onClaim();
                  setState(() {});
                },
          child: Text(done ? 'Got' : 'Claim', style: TextStyle(color: ok && !done ? Colors.black : Colors.white70, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }

  Widget _buyList(String label, String key, List<List<Object>> tiers) {
    final g = Rw.got(key);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Text('$label: you bought \$${g ~/ 1400}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      ),
      for (final t in tiers)
        _tier(
          title: 'Buy \$${t[0]} ${label.toLowerCase()}',
          prog: g / ((t[0] as int) * 1400),
          reward: '+${fmt(t[1] as int)} gold  +  ${t[4]} (${t[3]} days)',
          ok: g >= (t[0] as int) * 1400,
          done: Rw.claimed('$key-${t[0]}'),
          icon: Icons.diamond_rounded,
          onClaim: () {
            _give(t[1] as int, t[2] as String, t[3] as int);
            Rw.s['c_$key-${t[0]}'] = true;
            Rw.save();
            toast(context, 'Reward added: ${fmt(t[1] as int)} gold + ${t[4]}');
          },
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final wk = _week();
    final tabs = ['Buying', 'Room', 'Winners', if (isBd) 'BD'];
    Widget body;
    if (tab == 3) {
      body = const BdRewardBody();
    } else if (tab == 0) {
      body = ListView(padding: const EdgeInsets.all(12), children: [
        _buyList('This week', wk, kWeekBuy),
        _buyList('This month', _month(), kMonthBuy),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Weekly rewards start again every Monday, monthly on the 1st. Gold from the official seller or a reseller counts. Your total also raises your VIP.',
              style: TextStyle(color: Colors.white60, fontSize: 12)),
        ),
      ]);
    } else if (tab == 1 && roomId.isNotEmpty) {
      body = RoomRewardsBody(roomId: roomId);
    } else if (tab == 1) {
      body = ListView(padding: const EdgeInsets.all(12), children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(colors: [Color(0xFF5A3A0A), Color(0xFF2A1A06)]),
            border: Border.all(color: const Color(0xFFE0B354)),
          ),
          child: Column(children: [
            const GoldText('My room this week', size: 20),
            const SizedBox(height: 6),
            Text(roomId.isEmpty ? 'Make a room first' : fmt(roomWeek), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900)),
            const Text('Gold of gifts sent in your room. Starts again every Monday.', style: TextStyle(color: Colors.white60, fontSize: 12)),
          ]),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < kRoomTiers.length; i++)
          _tier(
            title: 'Room gifts ${fmt(kRoomTiers[i][0])}',
            prog: roomWeek / kRoomTiers[i][0],
            reward: '+${fmt(kRoomTiers[i][1])} gold for the room owner',
            ok: roomWeek >= kRoomTiers[i][0],
            done: Rw.claimed('room-$wk-$i'),
            icon: Icons.emoji_events_rounded,
            onClaim: () {
              Me.gold += kRoomTiers[i][1];
              Me.save();
              Ledger.log('Reward', 'Room reward', coins: kRoomTiers[i][1]);
              Rw.s['c_room-$wk-$i'] = true;
              Rw.save();
              toast(context, 'Room reward: +${fmt(kRoomTiers[i][1])} gold');
            },
          ),
      ]);
    } else {
      body = ListView(padding: const EdgeInsets.all(12), children: [
        for (final w in const [
          ['Top buyer of the week', 'SVIP3 for 7 days + White-Gold Crown frame + 50,000 gold', Icons.workspace_premium_rounded],
          ['2nd and 3rd buyer', 'VIP6 for 7 days + 20,000 gold', Icons.military_tech_rounded],
          ['Top room of the week', 'Room owner: 100,000 gold + room crown on the home list', Icons.emoji_events_rounded],
          ['Top gift receiver (charm)', 'Golden Dragon frame 7 days + 30,000 gold', Icons.favorite_rounded],
        ])
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(colors: [Color(0xFF4A1F7A), Color(0xFF1E0F3A)]),
              border: Border.all(color: const Color(0xFFE0B354)),
            ),
            child: Row(children: [
              Icon(w[2] as IconData, color: const Color(0xFFFFD75A), size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(w[0] as String, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(w[1] as String, style: const TextStyle(color: Color(0xFFFFE08A), fontSize: 13)),
                ]),
              ),
            ]),
          ),
        const Padding(
          padding: EdgeInsets.all(8),
          child: Text('Winners are picked from the Leaderboard every Monday and the prizes are sent by the official team.',
              style: TextStyle(color: Colors.white60, fontSize: 12)),
        ),
      ]);
    }
    return page(
        'Rewards',
        Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => tab = i),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: tab == i ? kTeal : Colors.white10,
                      ),
                      child: Text(tabs[i], style: TextStyle(fontWeight: FontWeight.w900, color: tab == i ? Colors.black : Colors.white70)),
                    ),
                  ),
                ),
            ]),
          ),
          Expanded(child: body),
        ]));
  }
}

// ------------------------------------------------------------------ Room Rewards (like the big apps)
/// weekly room gift revenue -> gold for the room owner (10%), cumulative: you get the highest
/// reached step, and only what you have not received yet is "Available".
const kRoomBonus = [
  [400000, 40000],
  [600000, 60000],
  [1000000, 100000],
  [1400000, 140000],
  [2000000, 200000],
  [3000000, 300000],
  [4000000, 400000],
  [5000000, 500000],
  [7000000, 700000],
  [8000000, 800000],
  [10000000, 1000000],
];

int roomBonusFor(int revenue) {
  var g = 0;
  for (final t in kRoomBonus) {
    if (revenue >= t[0]) g = t[1];
  }
  return g;
}

/// The spinning coin on a stand shown in the room; tap = Room Rewards.
class RoomRewardCoin extends StatelessWidget {
  final String roomId;
  final double size;
  const RoomRewardCoin({super.key, required this.roomId, this.size = 40});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomRewardsPage(roomId: roomId))),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(alignment: Alignment.bottomCenter, children: [
            // stand
            Positioned(
              bottom: 0,
              child: Container(
                width: size * 0.8,
                height: size * 0.22,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.all(Radius.elliptical(size, size * 0.3)),
                  gradient: const LinearGradient(colors: [Color(0xFF8A5A10), Color(0xFFFFD75A), Color(0xFF8A5A10)]),
                  boxShadow: const [BoxShadow(color: Color(0x88FFC23A), blurRadius: 8)],
                ),
              ),
            ),
            Positioned(bottom: size * 0.12, child: ZipAnim('assets/coin_anim.zip', size: size * 0.78, fps: 14)),
          ]),
        ),
      );
}

class RoomRewardsPage extends StatefulWidget {
  final String roomId;
  const RoomRewardsPage({super.key, required this.roomId});
  @override
  State<RoomRewardsPage> createState() => _RoomRewardsPageState();
}

class _RoomRewardsPageState extends State<RoomRewardsPage> {
  @override
  void initState() {
    super.initState();
    Rw.load().then((_) => mounted ? setState(() {}) : null);
  }

  @override
  Widget build(BuildContext context) {
    final doc = Cloud.db.collection('rooms').doc(widget.roomId);
    final wk = _week();
    return Scaffold(
      backgroundColor: const Color(0xFF2B2838),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2B2838),
        centerTitle: true,
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('Room Rewards', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => showDialog(
                context: context,
                builder: (c) => AlertDialog(
                      title: const Text('Room Rewards'),
                      content: const Text(
                          'Only the room owner gets this. Every gift sent in your room counts for the week. Reach a step in the table and that gold becomes Available - tap Receive. It starts again every Monday.'),
                      actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
                    )),
            child: const Icon(Icons.help_rounded, size: 22),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () {
              final rec = (Rw.s['roomrec'] is List) ? List<String>.from(Rw.s['roomrec'] as List) : <String>[];
              showDialog(
                  context: context,
                  builder: (c) => AlertDialog(
                        title: const Text('Record'),
                        content: Text(rec.isEmpty ? 'Nothing received yet' : rec.reversed.join('\n')),
                        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
                      ));
            },
            child: const Text('Record', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshotLike>(
        stream: doc.snapshots().map((s) => DocumentSnapshotLike(s.data() ?? {})),
        builder: (_, snap) {
          final d = snap.data?.d ?? {};
          final rev = roomWeekGifts(d);
          final owner = d['ownerId'] == Cloud.user?.uid || Me.isOwner;
          final got = Rw.got('roomgot-${widget.roomId}-$wk');
          final avail = owner ? (roomBonusFor(rev) - got).clamp(0, 1 << 31) : 0;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                    colors: [Color(0xFF1A1A1E), Color(0xFF2A2026), Color(0xFF101014)]),
                border: Border.all(color: const Color(0xFFE8B070), width: 2),
                boxShadow: const [BoxShadow(color: Color(0x55FF4040), blurRadius: 24, offset: Offset(0, 10))],
              ),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Available( ', style: TextStyle(fontSize: 18)),
                  pic('assets/coin.png', 22),
                  const Text(' )', style: TextStyle(fontSize: 18)),
                ]),
                const SizedBox(height: 6),
                Text(fmt(avail), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Color(0xFFFFD23A))),
                const SizedBox(height: 4),
                const Text('Room rewards are calculated weekly based on gift revenue.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () async {
                    if (!owner) {
                      toast(context, 'Only the room owner can receive this');
                      return;
                    }
                    if (avail <= 0) {
                      toast(context, 'Nothing to receive yet');
                      return;
                    }
                    Me.gold += avail;
                    await Me.save();
                    Ledger.log('Reward', 'Room support reward', coins: avail);
                    Rw.s['roomgot-${widget.roomId}-$wk'] = got + avail;
                    final rec = (Rw.s['roomrec'] is List) ? List<String>.from(Rw.s['roomrec'] as List) : <String>[];
                    final n = DateTime.now();
                    rec.add('${n.day}/${n.month}  +${fmt(avail)} gold');
                    Rw.s['roomrec'] = rec.length > 30 ? rec.sublist(rec.length - 30) : rec;
                    await Rw.save();
                    if (!mounted) return;
                    toast(this.context, '+${fmt(avail)} gold received');
                    setState(() {});
                  },
                  child: Container(
                    width: 200,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFF3B0), Color(0xFFFFD23A)]),
                    ),
                    child: const Text('Receive', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Color(0xFF6A2A0A))),
                  ),
                ),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Text('Room Gift Revenue This Week: ', style: TextStyle(fontSize: 15)),
                  Text(fmt(rev), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(width: 4),
                  pic('assets/coin.png', 18),
                ]),
                const SizedBox(height: 6),
                const Text('Progress resets every Monday at 00:00.', style: TextStyle(color: Colors.white54, fontSize: 12.5)),
              ]),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFF3A3850),
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
              child: const Text('Cumulative Room Revenue Bonus', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: Color(0xFF3B4466),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(18)),
              ),
              child: Column(children: [
                _row(const Column(children: [
                  Text('Gift', style: TextStyle(fontSize: 18)),
                  Text('(Weekly Revenue)', style: TextStyle(color: Colors.white60, fontSize: 12)),
                ]), const Text('Gold', style: TextStyle(fontSize: 18)), false),
                for (final t in kRoomBonus)
                  _row(Text('${t[0]}', style: const TextStyle(fontSize: 18)), Text('${t[1]}', style: const TextStyle(fontSize: 18)), rev >= t[0]),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _row(Widget a, Widget b, bool reached) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: reached ? const Color(0xFF5A4A20) : const Color(0xFF34406A),
          borderRadius: BorderRadius.circular(16),
          border: reached ? Border.all(color: const Color(0xFFFFD23A)) : null,
        ),
        child: Row(children: [Expanded(child: Center(child: a)), Expanded(child: Center(child: b))]),
      );
}

class DocumentSnapshotLike {
  final Map<String, dynamic> d;
  DocumentSnapshotLike(this.d);
}

class RoomRewardsBody extends StatelessWidget {
  final String roomId;
  const RoomRewardsBody({super.key, required this.roomId});
  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RoomRewardCoin(roomId: roomId, size: 90),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomRewardsPage(roomId: roomId))),
            child: const Text('Open Room Rewards'),
          ),
        ]),
      );
}
