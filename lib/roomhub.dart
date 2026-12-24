import 'dart:async';
// Room hub: tap the room picture -> Follow (red heart), members, join fee, Room Reward;
// Treasure Rocket panel; and the Wealth / CP / Family TOP cards on the Rooms tab.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'rocketbox.dart' show RocketTriggers;

import 'cloud.dart';
import 'rewards.dart' show RoomRewardCoin;
import 'liveroom.dart' show kickedUntil, kickText;
import 'guard.dart' show Guard;
import 'me.dart' show fmt, kRoomTiers, toast;
import 'state.dart';
import 'svga.dart';
import 'ui.dart';
import 'flavor.dart';
import 'roomlock.dart' show askRoomUnlock;
import 'fx.dart' show tierOf, tagsOf, ShinyLevelBar;
import 'social.dart' show ShinyName, freshPublic, showUserCard, myPublic;
import 'roomhome.dart' show RoomPic, RoomLvBadge, roomLevel, roomAllGifts, editRoom;

const kRocketNames = ['blue', 'green', 'red', 'purple', 'gold'];
/// Monday of this week (UTC) as a key, e.g. 2026-12-14
String roomWeekKey() {
  final n = DateTime.now().toUtc();
  final m = DateTime.utc(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1));
  return '${m.year}-${m.month}-${m.day}';
}

/// this week's room gifts: a total from an older week counts as 0 (everything starts again on Monday)
int roomWeekGifts(Map<String, dynamic> d) =>
    d['weekKey'] == roomWeekKey() && d['weekGifts'] is num ? (d['weekGifts'] as num).toInt() : 0;

const kRocketGoal = [20000, 80000, 250000, 700000, 2000000]; // room gifts this week

int rocketLevel(int gifts) {
  var l = 0;
  for (var i = 0; i < kRocketGoal.length; i++) {
    if (gifts >= kRocketGoal[i]) l = i;
  }
  return l;
}

// ---------------------------------------------------------------- follow rooms (kept on the phone)
Future<Set<String>> followedRooms() async {
  final p = await SharedPreferences.getInstance();
  return (p.getStringList('followedRooms') ?? []).toSet();
}

/// rooms I went into, newest first (max 30) - for Home > My > Recently
Future<List<String>> recentRooms() async {
  final p = await SharedPreferences.getInstance();
  return p.getStringList('recentRooms') ?? [];
}

Future<void> addRecentRoom(String id) async {
  final p = await SharedPreferences.getInstance();
  final l = (p.getStringList('recentRooms') ?? [])..remove(id);
  l.insert(0, id);
  await p.setStringList('recentRooms', l.take(30).toList());
}

Future<void> setFollowRoom(String id, bool on) async {
  final p = await SharedPreferences.getInstance();
  final s = (p.getStringList('followedRooms') ?? []).toSet();
  on ? s.add(id) : s.remove(id);
  await p.setStringList('followedRooms', s.toList());
}

Future<bool> paidRoom(String id) async => (await SharedPreferences.getInstance()).getBool('paid_$id') ?? false;

/// Asks for the join fee (if the room has one) before going in. Returns true when you may enter.
Future<bool> payJoinFee(BuildContext context, String roomId, Map<String, dynamic> d) async {
  final me = Cloud.user?.uid;
  // the app owner (ID 143) goes into every room: no lock, no fee, no blacklist
  if (Me.isOwner || d['ownerId'] == me) return true;
  // looks kicked / blocked: this copy of the room can be an old one (the lists on Home load once), so ask the
  // server before saying no - a kick that was removed must open the room right away
  if (((d['black'] as List?) ?? const []).contains(me) || kickedUntil(d, me) != null) {
    try {
      final s = await Cloud.db.collection('rooms').doc(roomId).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
      if (s.data() != null) d = s.data()!;
    } catch (_) {}
    if (!context.mounted) return false;
  }
  if (((d['black'] as List?) ?? const []).contains(me)) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You are blocked from this room')));
    return false;
  }
  // kick saved on the room itself
  final ku = kickedUntil(d, me);
  if (ku != null) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('You were kicked from this room (${kickText(ku)})')));
    return false;
  }
  // the room's own kick list (above) decides; the server's second copy kept people out after an unblock
  if (!context.mounted) return false;
  // the app owner's lock: only he can come in, nobody else (room owner and staff included)
  if (d['ownerLock'] == true && !Me.isOwner) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This room is closed by the app owner')));
    return false;
  }
  final pin = (d['pin'] ?? '').toString();
  // the room's own owner, its admins and supervisors (and app staff Admin+) never need the code
  final myU = Cloud.user?.uid ?? '';
  // only the app owner (and the room's own owner) walk into a locked room; nobody else, staff included
  final roomTeam = d['ownerId'] == myU || Me.isOwner;
  if (pin.isNotEmpty && !roomTeam) {
    final typed = await askRoomUnlock(context, (d['lockType'] ?? 'pin').toString());
    if (typed != pin) {
      if (typed != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Wrong - the room did not open')));
      }
      return false;
    }
    if (!context.mounted) return false;
  }
  final fee = (d['fee'] is num) ? (d['fee'] as num).toInt() : 0;
  if (fee <= 0 || d['ownerId'] == Cloud.user?.uid || Me.isOwner) return true;
  if (await paidRoom(roomId)) return true;
  if (!context.mounted) return false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: const Text('Join fee'),
      content: Text('This room costs ${fmt(fee)} gold to join (one time). You have ${fmt(Me.gold)}.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text('Pay ${fmt(fee)}')),
      ],
    ),
  );
  if (ok != true) return false;
  if (!Me.spend(fee)) {
    if (context.mounted) toast(context, 'Not enough gold');
    return false;
  }
  final p = await SharedPreferences.getInstance();
  await p.setBool('paid_$roomId', true);
  return true;
}

// ---------------------------------------------------------------- room profile
void showRoomProfile(BuildContext context, DocumentReference<Map<String, dynamic>> room, Map<String, dynamic> info,
    {required bool owner, required int online}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => _RoomProfile(room: room, info: info, owner: owner, online: online),
  );
}

class _RoomProfile extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> room;
  final Map<String, dynamic> info;
  final bool owner;
  final int online;
  const _RoomProfile({required this.room, required this.info, required this.owner, required this.online});
  @override
  State<_RoomProfile> createState() => _RoomProfileState();
}

class _RoomProfileState extends State<_RoomProfile> {
  bool followed = false;
  int fee = 0;
  late final Future<Map<String, dynamic>> ownerF = _owner();

  /// the room owner's REAL card from his account (newest name, ID, DP, badges) - not the old copy in the room
  Future<Map<String, dynamic>> _owner() async {
    final info = widget.info;
    final oid = (info['ownerId'] ?? '').toString();
    var card = <String, dynamic>{'name': info['ownerName'] ?? info['name'] ?? '', 'pic': info['ownerPic'] ?? info['pic'] ?? '', 'sid': info['ownerSid'] ?? ''};
    // my own room: show me exactly as I am now (my newest name, ID, DP and badges)
    if (oid.isNotEmpty && oid == Cloud.user?.uid) return myPublic();
    try {
      if (oid.isNotEmpty) {
        final u = (await Cloud.db.collection('users').doc(oid).get().timeout(const Duration(seconds: 4))).data();
        if (u != null) {
          final isOwner = u['owner'] == true;
          final sid = isOwner ? '143' : ((u['prettyId'] ?? '').toString().isNotEmpty ? u['prettyId'] : (u['shortId'] ?? '')).toString();
          // the app owner: the name he has chosen himself (owner 23 Dec: SHUT UP stayed here after he changed it)
          final own = (u['oname'] ?? '').toString();
          card = {...card, 'name': isOwner && own.isNotEmpty ? own : (u['name'] ?? card['name']), 'sid': sid, 'uid': oid};
        }
      }
    } catch (_) {}
    if ((card['sid'] ?? '').toString().isNotEmpty) card = await freshPublic(card);
    if ((card['sid'] ?? '').toString() == '143') {
      if (Me.isOwner) {
        card['name'] = Me.name;
      } else {
        // his public card has the newest name
        final now = (await freshPublic({'sid': '143'}))['name'];
        if ((now ?? '').toString().isNotEmpty) card['name'] = now;
      }
      if ((card['name'] ?? '').toString().isEmpty) card['name'] = 'SHUT UP';
    }
    return card;
  }

  @override
  void initState() {
    super.initState();
    fee = (widget.info['fee'] is num) ? (widget.info['fee'] as num).toInt() : 0;
    // I changed my name since I joined: the member list gets the new one for everybody
    final u = Cloud.user?.uid ?? '', me = ((widget.info['memInfo'] as Map?) ?? const {})[u];
    if (u.isNotEmpty && me is Map && Me.name.isNotEmpty && me['name'] != Me.name) {
      widget.room.update({'memInfo.$u.name': Me.name}).catchError((_) {});
    }
    followedRooms().then((s) {
      if (mounted) setState(() => followed = s.contains(widget.room.id));
    });
  }

  Future<void> _setFee() async {
    final ctl = TextEditingController(text: '$fee');
    final v = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Join member fee'),
        content: TextField(
          controller: ctl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: '0 = free'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, int.tryParse(ctl.text.trim()) ?? 0), child: const Text('Save')),
        ],
      ),
    );
    if (v == null) return;
    try {
      await widget.room.update({'fee': v < 0 ? 0 : v});
      if (mounted) setState(() => fee = v < 0 ? 0 : v);
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  int tab = 0; // 0 = Room Info, 1 = Members

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    // AYOME-style white sheet: tabs Room Info / Member(N)
    return Container(
      height: MediaQuery.of(context).size.height * 0.62,
      // rich dark sheet with a gold edge (the old plain white one looked fake)
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A1B4A), Color(0xFF140E26), Color(0xFF0B0816)]),
        border: const Border(top: BorderSide(color: Color(0xFFFFD36A), width: 1.5)),
        boxShadow: [BoxShadow(color: const Color(0xFFFFB300).withValues(alpha: 0.25), blurRadius: 20)],
      ),
      child: SafeArea(
        top: false,
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: widget.room.snapshots(),
          builder: (_, snap) {
            final d = snap.data?.data() ?? info;
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: widget.room.collection('here').snapshots(),
              builder: (_, hs) {
                final now = DateTime.now();
                final mem = <Map<String, dynamic>>[];
                for (final x in hs.data?.docs ?? const []) {
                  final v = x.data();
                  final at = v['at'];
                  if (at is Timestamp && now.difference(at.toDate()).inSeconds > 90) continue;
                  if (v['ghost'] == true) continue;
                  mem.add({...v, 'uid': x.id});
                }
                final joinedN = ((d['members'] as List?) ?? const []).length;
                final n = joinedN > 0 ? joinedN : (mem.isEmpty ? widget.online : mem.length);
                return Column(children: [
                  const SizedBox(height: 10),
                  Row(children: [
                    _tabBtn('Room Info', 0),
                    _tabBtn('Member($n)', 1),
                    // the spinning Room Rewards coin lives here now (taken out of the room's top bar)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: RoomRewardCoin(roomId: widget.room.id, size: 38),
                    ),
                  ]),
                  const Divider(height: 1, color: Colors.white12),
                  Expanded(child: tab == 0 ? _info(d) : _members(mem, d)),
                ]);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _tabBtn(String t, int i) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => tab = i),
          behavior: HitTestBehavior.opaque,
          child: Column(children: [
            Text(t, style: TextStyle(fontSize: 17, fontWeight: tab == i ? FontWeight.w800 : FontWeight.w500,
                color: tab == i ? const Color(0xFFFFE08A) : Colors.white54)),
            const SizedBox(height: 6),
            Container(width: 34, height: 4, decoration: BoxDecoration(gradient: tab == i ? const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE09E1A)]) : null, borderRadius: BorderRadius.circular(3))),
            const SizedBox(height: 6),
          ]),
        ),
      );

  Widget _info(Map<String, dynamic> d) {
    final lv = roomLevel(d);
    final week = roomAllGifts(d);
    final step = 50000 * kCoinX;
    final into = lv >= 100 ? step : week - lv * step;
    final notice = (d['notice'] ?? '').toString();
    const dark = Colors.white;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RoomPic(d, size: 70),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((d['title'] ?? 'Room').toString(), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: dark)),
            const SizedBox(height: 6),
            Row(children: [
              RoomLvBadge(lv),
              const SizedBox(width: 6),
              Flexible(child: Text('Room ID ${d['sid'] ?? ''}', style: const TextStyle(color: Colors.white70, fontSize: 14))),
            ]),
          ]),
        ),
        if (widget.owner)
          GestureDetector(
            onTap: () {
              Navigator.pop(context);
              editRoom(context, widget.room, d);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: const Color(0xFF2EC4B6), borderRadius: BorderRadius.circular(20)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.edit_rounded, size: 16, color: Colors.white),
                SizedBox(width: 4),
                Text('Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
          )
        else
          GestureDetector(
            onTap: () async {
              await setFollowRoom(widget.room.id, !followed);
              if (mounted) setState(() => followed = !followed);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: followed ? const Color(0xFFEDEDED) : const Color(0xFFFF3D7F), borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(followed ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 16, color: followed ? const Color(0xFFFF3D7F) : Colors.white),
                const SizedBox(width: 4),
                Text(followed ? 'Following' : 'Follow', style: TextStyle(color: followed ? dark : Colors.white, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      // Join the room as a member (shows in Member list, like other apps)
      Builder(builder: (_) {
        final myU = Cloud.user?.uid ?? '';
        final joined = ((d['members'] as List?) ?? const []).contains(myU);
        return GestureDetector(
          onTap: () async {
            if (myU.isEmpty) return;
            try {
              if (joined) {
                await widget.room.update({'members': FieldValue.arrayRemove([myU]), 'memInfo.$myU': FieldValue.delete()});
              } else {
                final pub = myPublic();
                await widget.room.update({
                  'members': FieldValue.arrayUnion([myU]),
                  'memInfo.$myU': {'name': pub['name'] ?? '', 'sid': pub['sid'] ?? '', 'at': DateTime.now().millisecondsSinceEpoch},
                });
              }
            } catch (e) {
              if (context.mounted) toast(context, 'Not saved: $e');
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: joined ? null : const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE09E1A)]),
              color: joined ? Colors.white10 : null,
              border: Border.all(color: const Color(0xFFFFD36A), width: 1.2),
            ),
            child: Text(joined ? 'Joined  ✓  (tap to leave)' : 'Join as member  (${((d['members'] as List?) ?? const []).length})',
                style: TextStyle(fontWeight: FontWeight.w900, color: joined ? const Color(0xFFFFE08A) : Colors.black)),
          ),
        );
      }),
      const SizedBox(height: 18),
      const Text('Room Level', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: dark)),
      const SizedBox(height: 8),
      Row(children: [
        Text('Lv.$lv', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFB8862B))),
        const SizedBox(width: 10),
        Expanded(
          // shines more as the room level goes up (colour band + sliding light line)
          child: ShinyLevelBar(value: (into / step).clamp(0.0, 1.0).toDouble(), level: lv, height: 10),
        ),
        const SizedBox(width: 10),
        Text('Lv.${(lv + 1).clamp(0, 100)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFB8862B))),
      ]),
      const SizedBox(height: 4),
      Center(
        child: Text.rich(TextSpan(children: [
          TextSpan(text: fmt((step - into).clamp(0, step)), style: const TextStyle(color: Color(0xFFE85D3A))),
          const TextSpan(text: ' Exp left to the next level', style: TextStyle(color: Colors.white60)),
        ]), style: const TextStyle(fontSize: 13)),
      ),
      const SizedBox(height: 16),
      // room owner card: the owner's real account (name, ID, DP, VIP badges), tap = his card
      FutureBuilder<Map<String, dynamic>>(
        future: ownerF,
        builder: (_, os) {
          final o = os.data ?? const <String, dynamic>{};
          final sid = (o['sid'] ?? '').toString();
          return GestureDetector(
            onTap: o.isEmpty ? null : () => showUserCard(context, o),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(colors: [Color(0xFF3B2A12), Color(0xFF1E1530), Color(0xFF2A1640)]),
                border: Border.all(color: const Color(0xFFFFD36A), width: 1.3),
                boxShadow: [BoxShadow(color: const Color(0xFFFFB300).withValues(alpha: 0.2), blurRadius: 14)],
              ),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFB8862B)])),
                  child: Avatar((o['name'] ?? '?').toString(), pic: (o['pic'] ?? '').toString(), size: 56, ring: false),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: os.connectionState != ConnectionState.done
                      ? const Text('Loading owner...', style: TextStyle(color: Colors.white54))
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            const Icon(Icons.home_rounded, size: 18, color: Color(0xFFFFC23A)),
                            const SizedBox(width: 4),
                            Flexible(child: ShinyName((o['name'] ?? 'Owner').toString(), font: (o['nf'] ?? '').toString(), tier: sid == '143' ? 18 : tierOf(o), size: 16, color: Colors.white)),
                          ]),
                          const SizedBox(height: 4),
                          tagsOf(o),
                          const SizedBox(height: 4),
                          Text('Room owner  ·  ID $sid', style: const TextStyle(color: Color(0xFFFFE08A), fontSize: 12, fontWeight: FontWeight.w700)),
                        ]),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white38),
              ]),
            ),
          );
        },
      ),
      const SizedBox(height: 16),
      const Text('Announcement', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: dark)),
      const SizedBox(height: 6),
      Text(notice.isEmpty ? 'Welcome everyone!' : notice, style: const TextStyle(fontSize: 15, color: Colors.white70)),
      const SizedBox(height: 16),
      Row(children: [
        _lightStat(Icons.monetization_on_rounded, 'Join fee', fee <= 0 ? 'Free' : fmt(fee), widget.owner ? _setFee : null),
        const SizedBox(width: 8),
        _lightStat(Icons.card_giftcard_rounded, 'Gifts this week', fmt(week), null),
      ]),
    ]);
  }

  Widget _lightStat(IconData i, String t, String v, VoidCallback? tap) => Expanded(
        child: GestureDetector(
          onTap: tap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2C2148), Color(0xFF17122A)]),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(children: [
              Icon(i, color: const Color(0xFFFFC23A), size: 20),
              Text(v, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
              Text(tap != null ? '$t (tap to change)' : t, style: const TextStyle(fontSize: 10, color: Colors.white54)),
            ]),
          ),
        ),
      );

  Widget _members(List<Map<String, dynamic>> mem, Map<String, dynamic> d) {
    // joined members (with a green dot when they are in the room now), then others who are here now
    final infoMap = (d['memInfo'] as Map?) ?? const {};
    final online = {for (final m in mem) (m['uid'] ?? '').toString()};
    final joined = ((d['members'] as List?) ?? const []).map((e) => e.toString()).toList();
    final rows = <Widget>[];
    Widget row(Map m, bool on, bool member) => ListTile(
          leading: Stack(clipBehavior: Clip.none, children: [
            MemberPic(m, size: 44),
            if (on)
              Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(width: 12, height: 12, decoration: BoxDecoration(color: const Color(0xFF3DDC97), shape: BoxShape.circle, border: Border.all(color: Colors.black, width: 2)))),
          ]),
          title: ShinyName((m['name'] ?? '').toString(), font: (m['nf'] ?? '').toString(), tier: (m['sid'] ?? '').toString() == '143' ? 18 : tierOf(Map<String, dynamic>.from(m)), size: 14, color: Colors.white),
          subtitle: Text('ID ${m['sid'] ?? ''}${member ? '  ·  member' : ''}', style: const TextStyle(color: Colors.white54, fontSize: 12)),
          onTap: () => showUserCard(context, Map<String, dynamic>.from(m)),
        );
    if (joined.isNotEmpty) {
      rows.add(Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('Members (${joined.length})', style: const TextStyle(color: Color(0xFFFFE08A), fontWeight: FontWeight.w900))));
      for (final u in joined) {
        final m = {...((infoMap[u] as Map?) ?? {'name': u}), 'uid': u};
        // here now: the newest picture is already with us
        for (final x in mem) {
          if ((x['uid'] ?? '').toString() != u) continue;
          if ((x['pic'] ?? '').toString().isNotEmpty) m['pic'] = x['pic'];
          if ((x['name'] ?? '').toString().isNotEmpty) m['name'] = x['name']; // the newest name too
        }
        if (u == Cloud.user?.uid) m['name'] = Me.name;
        rows.add(row(m, online.contains(u), true));
      }
    }
    final others = mem.where((m) => !joined.contains((m['uid'] ?? '').toString())).toList();
    if (others.isNotEmpty) {
      rows.add(Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('In the room now (${others.length})', style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w900))));
      for (final m in others) {
        rows.add(row(m, true, false));
      }
    }
    if (rows.isEmpty) return const Center(child: Text('Nobody here yet', style: TextStyle(color: Colors.white54)));
    return ListView(children: rows);
  }

  Widget _stat(IconData i, String t, String v, {String hint = ''}) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(color: const Color(0xFF231E2C), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Icon(i, color: kGold, size: 20),
            Text(v, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            Text(t, style: const TextStyle(fontSize: 10, color: kSub)),
            if (hint.isNotEmpty) Text(hint, style: const TextStyle(fontSize: 9, color: kPink)),
          ]),
        ),
      );
}

/// picture of a room member: from the person's own profile (it is not saved inside the room any more)
class MemberPic extends StatelessWidget {
  final Map m;
  final double size;
  const MemberPic(this.m, {super.key, this.size = 44});
  static final _got = <String, Future<Map<String, dynamic>>>{};
  @override
  Widget build(BuildContext context) {
    final name = (m['name'] ?? '?').toString(), pic = (m['pic'] ?? '').toString(), sid = (m['sid'] ?? '').toString();
    if (pic.isNotEmpty || sid.isEmpty) return Avatar(name, pic: pic, size: size);
    return FutureBuilder<Map<String, dynamic>>(
      future: _got[sid] ??= freshPublic(Map<String, dynamic>.from(m)),
      builder: (_, s) => Avatar(name, pic: (s.data?['pic'] ?? '').toString(), size: size),
    );
  }
}

// ---------------------------------------------------------------- Treasure Rocket
/// Treasure Rocket: NOT full screen - a small box under the mics on the right half of the screen
/// (tap outside to close). Inside: 4 rockets on top, the chosen rocket's progress and what's inside.
void showRocket(BuildContext context, DocumentReference<Map<String, dynamic>> room) {
  final sz = MediaQuery.of(context).size;
  showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'rocket',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (_, a, __, child) => FadeTransition(
        opacity: a, child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), alignment: Alignment.centerRight, child: child)),
    pageBuilder: (c, _, __) => Align(
      alignment: const Alignment(0.96, 0.32), // right side, below the mics
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: sz.width * 0.58,
          constraints: BoxConstraints(maxHeight: sz.height * 0.5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF3A2414), Color(0xFF1A0D08)]),
            border: Border.all(color: const Color(0xFFE0B354), width: 1.4),
            boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 18)],
          ),
          child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: room.snapshots(),
            builder: (_, snap) {
              final week = roomWeekGifts(snap.data?.data() ?? {});
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Treasure Rocket',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFFFFE08A))),
                  const SizedBox(height: 6),
                  RocketTriggers(roomId: room.id, week: week, compact: true),
                ]),
              );
            },
          ),
        ),
      ),
    ),
  );
}

class RocketPanel extends StatelessWidget {
  final int week;
  final String roomId;
  const RocketPanel({super.key, required this.week, this.roomId = ''});

  static const rewards = [
    ['SVIP frame', 'assets/frame_p_gold.png', 'x2 day(s)'],
    ['Gold Supercar', 'assets/gift_car.png', 'x2 day(s)'],
    ['Crown badge', 'assets/badge_crown.png', 'x2 day(s)'],
    ['Coins', 'assets/coin_big.png', 'x200'],
    ['Diamond', 'assets/gift_diamond.png', 'x1'],
    ['Lion', 'assets/gift_lion.png', 'x1 day(s)'],
  ];

  @override
  Widget build(BuildContext context) {
    // his launching rocket in 4 trigger boxes: play this much in the room -> this box opens
    return Container(
      height: MediaQuery.of(context).size.height * 0.82,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A1670), Color(0xFF0E0A2E)]),
      ),
      child: Column(children: [
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 6),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(colors: [Color(0xFF4F8CFF), Color(0xFF1C47B8)])),
          child: const Text('Treasure Rocket',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
          child: Text('Room gifts this week: ${fmt(week)}  ·  resets every Monday',
              style: const TextStyle(color: Color(0xFFBFD4FF), fontSize: 12, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: roomId.isEmpty ? const SizedBox.shrink() : RocketTriggers(roomId: roomId, week: week),
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Wealth / CP / Family TOP cards
Future<void> addTop(String board, String key, String name, String sid, int amount, {String pic = '', String pic2 = ''}) async {
  if (Cloud.user == null || key.isEmpty || amount <= 0) return;
  try {
    await Cloud.db.collection('tops').doc(board).set({
      'u': {
        key: {'name': name, 'sid': sid, 'v': FieldValue.increment(amount), if (pic.isNotEmpty) 'pic': pic, if (pic2.isNotEmpty) 'pic2': pic2}
      }
    }, SetOptions(merge: true));
  } catch (_) {}
}

/// His moving TOP banners (Rank / CP / Family) sliding on the home page: the TOP 1-2-3 pictures sit in
/// the round holes (CP: the No.1 couple's two pictures), names under them.
class Top3Banners extends StatefulWidget {
  const Top3Banners({super.key});
  @override
  State<Top3Banners> createState() => _Top3BannersState();
}

class _Top3BannersState extends State<Top3Banners> {
  final pc = PageController(viewportFraction: 0.92);
  Timer? t;
  int page = 0;
  // board, art, holes [x centre, y centre, diameter] as parts of the banner size, order = 1st, 2nd, 3rd
  static const banners = [
    ['wealth', 'top3_rank', [[0.504, 0.569, 0.158], [0.27, 0.605, 0.122], [0.734, 0.605, 0.122]]],
    ['cp', 'top3_cp', [[0.296, 0.571, 0.23], [0.704, 0.569, 0.23]]],
    ['family', 'top3_family', [[0.511, 0.491, 0.225], [0.196, 0.529, 0.173], [0.816, 0.529, 0.175]]],
  ];

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!pc.hasClients) return;
      page = (page + 1) % banners.length;
      pc.animateToPage(page, duration: const Duration(milliseconds: 600), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() {
    t?.cancel();
    pc.dispose();
    super.dispose();
  }

  // Second: his new Game / CP / Family tiles (photo holes punched out). [board, asset, w/h, holes (x, y, d as parts of the tile width)]
  static const tiles = [
    ['game', 'tile_game', 555 / 442, [[0.493, 0.421, 0.29], [0.269, 0.587, 0.16], [0.729, 0.578, 0.16]]],
    ['cp', 'tile_cp', 561 / 440, [[0.316, 0.475, 0.235], [0.672, 0.476, 0.235]]],
    ['family', 'tile_family', 511 / 469, [[0.494, 0.416, 0.29], [0.365, 0.751, 0.15], [0.631, 0.749, 0.15]]],
  ];

  Widget _tile(List<Object> b, double w) {
    final board = b[0] as String;
    final ar = b[2] as double;
    final h = w / ar;
    final holes = (b[3] as List).cast<List<double>>();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: Cloud.user == null ? null : Cloud.db.collection('tops').doc(board == 'cp' ? 'cp2' : board).snapshots(),
      builder: (_, snap) {
        final u = Map<String, dynamic>.from((snap.data?.data()?['u'] as Map?) ?? {});
        final list = u.values.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          ..sort((a, c) => ((c['v'] as num?) ?? 0).compareTo((a['v'] as num?) ?? 0));
        final kids = <Widget>[];
        for (var i = 0; i < holes.length; i++) {
          final o = holes[i];
          final d = w * o[2];
          String pic = '', name = '';
          if (board == 'cp') {
            if (list.isNotEmpty) {
              pic = ((i == 0 ? list[0]['pic'] : list[0]['pic2']) ?? '').toString();
              final names = (list[0]['name'] ?? '').toString().split(' & ');
              name = names.length > i ? names[i] : '';
            }
          } else if (list.length > i) {
            pic = (list[i]['pic'] ?? '').toString();
            name = (list[i]['name'] ?? '').toString();
          }
          kids.add(Positioned(
            left: w * o[0] - d / 2,
            top: h * o[1] - d / 2,
            child: ClipOval(
              child: SizedBox(
                width: d,
                height: d,
                child: name.isEmpty && pic.isEmpty
                    ? Container(color: const Color(0xFF1A1024))
                    : Avatar(name.isEmpty ? '?' : name, pic: pic, size: d, ring: false),
              ),
            ),
          ));
        }
        kids.add(Positioned.fill(child: IgnorePointer(child: Image.asset('assets/${b[1]}.png', fit: BoxFit.fill, gaplessPlayback: true))));
        return SizedBox(width: w, height: h, child: Stack(clipBehavior: Clip.none, children: kids));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!kVibe) {
      final w = (MediaQuery.of(context).size.width - 20 - 2 * 6) / 3;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          for (var k = 0; k < tiles.length; k++) ...[
            if (k > 0) const SizedBox(width: 6),
            _tile(tiles[k], w),
          ],
        ]),
      );
    }
    // three small cards in one row (CP, Rank, Family) like his reference; the rooms start right under them
    // the whole picture shows (its own 480x300 shape, nothing cut, titles readable) with a clear gap between cards
    final w = (MediaQuery.of(context).size.width - 20 - 2 * 10) / 3;
    final h = w * 300 / 480;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(children: [
        for (final i in const [1, 0, 2]) ...[
          if (i != 1) const SizedBox(width: 10),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: _banner(banners[i], w, h),
          ),
        ],
      ]),
    );
  }

  Widget _banner(List<Object> b, double w, double h) {
    final board = b[0] as String;
    final holes = (b[2] as List).cast<List<double>>();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      // CP banner reads only real CP couples (board 'cp2'); the old 'cp' list had wrong people in it
      stream: Cloud.user == null ? null : Cloud.db.collection('tops').doc(board == 'cp' ? 'cp2' : board).snapshots(),
      builder: (_, snap) {
        final u = Map<String, dynamic>.from((snap.data?.data()?['u'] as Map?) ?? {});
        final list = u.values.map((e) => Map<String, dynamic>.from(e as Map)).toList()
          ..sort((a, c) => ((c['v'] as num?) ?? 0).compareTo((a['v'] as num?) ?? 0));
        final kids = <Widget>[];
        for (var i = 0; i < holes.length; i++) {
          final hole = holes[i];
          final aw = h * 480 / 300; // the art is drawn to the card's height, sides cut a little
          final ox = (aw - w) / 2;
          final d = aw * hole[2] * 1.2; // a little bigger than the hole so no white edge shows
          String pic = '', name = '';
          if (board == 'cp') {
            if (list.isNotEmpty) {
              pic = ((i == 0 ? list[0]['pic'] : list[0]['pic2']) ?? '').toString();
              final names = (list[0]['name'] ?? '').toString().split(' & ');
              name = names.length > i ? names[i] : '';
            }
          } else if (list.length > i) {
            pic = (list[i]['pic'] ?? '').toString();
            name = (list[i]['name'] ?? '').toString();
          }
          kids.add(Positioned(
            left: aw * hole[0] - ox - d / 2,
            top: h * hole[1] - d / 2,
            child: ClipOval(
              child: SizedBox(
                width: d,
                height: d,
                child: name.isEmpty && pic.isEmpty
                    // nobody there yet: an empty dark hole (no fake person picture)
                    ? Container(color: const Color(0xFF1A1024))
                    : Avatar(name.isEmpty ? '?' : name, pic: pic, size: d, ring: false),
              ),
            ),
          ));
        }
        kids.add(Positioned.fill(child: IgnorePointer(child: Image.asset('assets/${b[1]}.webp', fit: BoxFit.cover, gaplessPlayback: true))));
        // names on the ribbons under the pictures
        for (var i = 0; i < holes.length; i++) {
          String name = '';
          if (board == 'cp') {
            if (list.isNotEmpty) {
              final names = (list[0]['name'] ?? '').toString().split(' & ');
              name = names.length > i ? names[i] : '';
            }
          } else if (list.length > i) {
            name = (list[i]['name'] ?? '').toString();
          }
          if (name.isEmpty) continue;
          final hole = holes[i];
          final aw2 = h * 480 / 300;
          kids.add(Positioned(
            left: aw2 * hole[0] - (aw2 - w) / 2 - w * 0.16,
            width: w * 0.32,
            top: h * hole[1] + aw2 * hole[2] * 0.55,
            child: Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: i == 0 ? 8 : 7,
                    shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
          ));
        }
        return Padding(
          padding: EdgeInsets.zero,
          child: ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: w, height: h, child: Stack(children: kids))),
        );
      },
    );
  }
}

class TopCards extends StatelessWidget {
  const TopCards({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (final b in const [
        ['wealth', 'Wealth', Color(0xFF8A5A12), Color(0xFF3A2306)],
        ['cp', 'CP', Color(0xFFB0124F), Color(0xFF4A0626)],
        ['family', 'Family', Color(0xFFB02A12), Color(0xFF4A1006)],
      ])
        Expanded(child: _Card(board: b[0] as String, title: b[1] as String, c1: b[2] as Color, c2: b[3] as Color)),
    ]);
  }
}

class _Card extends StatelessWidget {
  final String board, title;
  final Color c1, c2;
  const _Card({required this.board, required this.title, required this.c1, required this.c2});

  @override
  Widget build(BuildContext context) {
    final stream = Cloud.user == null ? null : Cloud.db.collection('tops').doc(board).snapshots();
    // owner's moving TOP1 card: pictures sit in its round holes, the title on its ribbon
    final holes = board == 'cp'
        ? const [[0.256, 0.502, 0.279], [0.746, 0.5, 0.275]]
        : (board == 'family' ? const [[0.502, 0.532, 0.354]] : const [[0.502, 0.522, 0.354]]);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: AspectRatio(
        aspectRatio: 360 / 306,
        child: LayoutBuilder(builder: (_, box) {
          final w = box.maxWidth, h = box.maxHeight;
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (_, snap) {
              final m = (snap.data?.data()?['u'] ?? {}) as Map;
              final list = [for (final e in m.values) Map<String, dynamic>.from(e as Map)]
                ..sort((a, b) => ((b['v'] ?? 0) as num).compareTo((a['v'] ?? 0) as num));
              return Stack(children: [
                for (var i = 0; i < holes.length; i++)
                  Positioned(
                    left: holes[i][0] * w - holes[i][2] * w / 2,
                    top: holes[i][1] * h - holes[i][2] * w / 2,
                    child: i < list.length
                        ? Avatar((list[i]['name'] ?? '?').toString(), pic: (list[i]['pic'] ?? '').toString(), size: holes[i][2] * w, ring: false)
                        : Container(
                            width: holes[i][2] * w,
                            height: holes[i][2] * w,
                            decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black38),
                            child: const Icon(Icons.person_outline_rounded, color: kSub, size: 18)),
                  ),
                Positioned.fill(
                    child: IgnorePointer(child: Image.asset('assets/top_$board.webp', fit: BoxFit.fill, gaplessPlayback: true))),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: h * 0.06,
                  child: Center(
                    child: Text(title,
                        style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: (w * 0.12).clamp(10, 16).toDouble(),
                            color: const Color(0xFFFFF1C1),
                            shadows: const [Shadow(color: Colors.black, blurRadius: 4)])),
                  ),
                ),
              ]);
            },
          );
        }),
      ),
    );
  }
}
