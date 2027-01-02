import 'movdp.dart' show MoveDp, isMovingPic;
import 'words.dart';
import 'flavor.dart';
// Home: the rooms list like the big apps - warm light theme, My / Popular / New / Video tabs,
// gift banner, Wealth / CP / Family TOP cards, country chips, framed room rows with flag,
// room level, Room:ID, notice line and a fire count.
import 'dart:convert' show base64Encode;
import 'dart:io' show File;
import 'dart:math' show max;
import 'dart:typed_data' show Uint8List;
import 'movingpic.dart';
import 'movingpick.dart';
import 'picguard.dart' show pictureIsClean;
import 'launchhue.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'fx.dart' show ShinyLevelBar;

import 'cloud.dart';
import 'customgift.dart' show MakeGiftPage;
import 'homerooms.dart' show HomeRooms, RoomDoc;
import 'pack.dart' show PackPic;
import 'search.dart' show SearchPage;
import 'liveroom.dart';
import 'me.dart' show toast;
import 'follow.dart' show Follow;
import 'ownerpro.dart' show logMod;
import 'ownplaces.dart' show OldRoom, tellAsked;
import 'social.dart' show showUserCard;
import 'state.dart';
import 'roomhub.dart';
import 'track.dart' show trackedRoom;
import 'ui.dart';
import 'cropper.dart';
import 'ownerplus.dart' show AppCfg;
import 'lightloop.dart';
import 'newyear.dart';
import 'homelook.dart';
import 'feed.dart' show FeedSection;

// VIBE WORLD: dark smooth teal (Yumi look); Second: warm light orange
const _ink = kVibe ? Color(0xFFF2FFFC) : Color(0xFF2A1A10);
const _soft = kVibe ? Color(0xFF9CC9C2) : Color(0xFF8A7A6E);
const _teal = kVibe ? Color(0xFF97D9C7) : Color(0xFF13B5A6); // Mehfil: rose-champagne

const kCountries = [
  ['Hot', '\u{1F525}', ''],
  ['Pakistan', '\u{1F1F5}\u{1F1F0}', 'PK'],
  ['Bangladesh', '\u{1F1E7}\u{1F1E9}', 'BD'],
  ['India', '\u{1F1EE}\u{1F1F3}', 'IN'],
  ['Canada', '\u{1F1E8}\u{1F1E6}', 'CA'],
  ['UAE', '\u{1F1E6}\u{1F1EA}', 'AE'],
  ['Saudi', '\u{1F1F8}\u{1F1E6}', 'SA'],
  ['UK', '\u{1F1EC}\u{1F1E7}', 'GB'],
];

String flagOf(String code) {
  for (final c in kCountries) {
    if (c[2] == code) return c[1];
  }
  return '\u{1F1F5}\u{1F1F0}';
}

/// All gifts the room ever got (never resets). Old rooms without 'giftsAll' use their last week total.
int roomAllGifts(Map<String, dynamic> d) {
  final a = d['giftsAll'] is num ? (d['giftsAll'] as num).toInt() : 0;
  final w = d['weekGifts'] is num ? (d['weekGifts'] as num).toInt() : 0;
  return a > w ? a : w;
}

/// Room level from ALL its gifts (owner 20 Dec: level must never drop to 0 on Monday -
/// only the weekly rewards / rocket start again each week).
int roomLevel(Map<String, dynamic> d) {
  final w = roomAllGifts(d);
  return (w ~/ (50000 * kCoinX)).clamp(0, 100); // level 0 up to 100
}

/// Frame around the room picture: the owner's pick, else by level.
String roomFrame(Map<String, dynamic> d) {
  final f = (d['frame'] ?? '').toString();
  if (f.isNotEmpty) return f;
  final lv = roomLevel(d);
  if (lv >= 20) return 'gold';
  if (lv >= 12) return 'amethyst';
  if (lv >= 6) return 'rose';
  if (lv >= 3) return 'crystal';
  return 'emerald';
}

/// Moving room frames (owner 2 Jan): three without a number that come with a VIP level, and number 1, 2, 3 in three
/// styles for the three rooms with the most gifts only - on and off by itself (HomeRooms.place).
/// The pick is kept in 'frame2' ('frame2Till': the end of that VIP, then the normal frame shows again), so an older app, which has no such picture, goes on showing 'frame'.
const kMoveFrames = ['rose', 'emerald', 'star'];
const kTopStyles = ['a', 'b', 'c'];

/// the opening for the room picture (width, height), as a part of the whole frame picture
const kMoveHole = {
  'a': (0.816, 0.80),
  'b': (0.865, 0.83),
  'c': (0.82, 0.82),
  'rose': (0.77, 0.88),
  'emerald': (0.822, 0.94),
  'star': (0.77, 0.89),
};

/// the VIP level that brings a moving frame for the own room (owner 2 Jan); none of them is sold for coins
const kMoveFrameVip = {'star': 4, 'emerald': 6, 'rose': 8};
bool canMoveFrame(String f) => Me.isOwner || Me.vipNow >= (kMoveFrameVip[f] ?? 99);

/// till when I have the VIP for frame [f], in seconds (0 = for good: VIP by bought gold never ends)
int moveFrameTill(String f) {
  final lv = kMoveFrameVip[f] ?? 99;
  if (Me.isOwner || Me.vipFromBought(Me.boughtTop) >= lv) return 0;
  return max(Me.vip >= lv ? Me.vipUntil : 0, Me.beanVip >= lv ? Me.beanVipUntil : 0);
}

/// the moving frame of a room ('' = none, then roomFrame counts)
String roomMoveFrame(Map<String, dynamic> d) {
  if (kVibe) return '';
  final p = HomeRooms.place((d['sid'] ?? '').toString());
  if (p > 0) {
    final s = (d['topStyle'] ?? '').toString();
    return '${kTopStyles.contains(s) ? s : 'a'}$p';
  }
  final f = (d['frame2'] ?? '').toString();
  if (!kMoveFrames.contains(f)) return '';
  final till = d['frame2Till'] is num ? (d['frame2Till'] as num).toInt() : 0;
  return till > 0 && till <= nowSec() ? '' : f;
}

class RoomsHome extends StatefulWidget {
  const RoomsHome({super.key});
  @override
  State<RoomsHome> createState() => _RoomsHomeState();
}

class _RoomsHomeState extends State<RoomsHome> {
  int tab = 1; // 0 My, 1 Popular, 2 New, 3 Video
  int country = 0;
  int myTab = 1; // My: 0 Follow, 1 Recently, 2 Admin, 3 Family
  int followSub = 0; // Follow: 0 Rooms, 1 Users (where the people I follow are sitting now)
  Set<String> follow = {};
  List<String> recent = [];

  @override
  void initState() {
    super.initState();
    HomeRooms.start();
    followedRooms().then((f) {
      if (mounted) setState(() => follow = f);
    });
    recentRooms().then((r) {
      if (mounted) setState(() => recent = r);
    });
  }

  // search opens a full page with a browser-style search bar: finds the person AND their room
  void _search() => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage()));

  // the small arrow beside the country chips: all of them at once
  Future<void> _countries() async {
    final i = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFFFFF8EC),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (var k = 0; k < kCountries.length; k++)
              GestureDetector(
                onTap: () => Navigator.pop(c, k),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: country == k ? _teal : const Color(0xFFF1CF98), width: 1.5)),
                  child: Text('${kCountries[k][1]} ${kCountries[k][0]}', style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
          ]),
        ),
      ),
    );
    if (i != null && mounted) setState(() => country = i);
  }

  Future<void> _open(String id, Map<String, dynamic> d) async {
    // my own room: open it straight (and open it again if I had closed it)
    if (d['ownerId'] == Cloud.user?.uid && Cloud.user != null) {
      if (d['closed'] == true) roomsCol.doc(id).update({'closed': false}).catchError((_) {});
      Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id)));
      return;
    }
    if (!await payJoinFee(context, id, d)) return;
    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id)));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: NewYear.on ? const BoxDecoration(gradient: NewYear.page) : const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: kVibe
              ? [Color(0xFF0E3B37), Color(0xFF0A2C29), Color(0xFF082422), Color(0xFF061C1A)]
              : [Color(0xFFFFB067), Color(0xFFFFD9AE), Color(0xFFFFF3E6), Color(0xFFFFF8F0)],
          stops: [0, 0.18, 0.4, 1],
        ),
      ),
      child: Stack(children: [
        // his festive palace picture behind the top of Home (fades into the page)
        if (NewYear.on) const NyHeader() else if (!kVibe)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white, Colors.white, Colors.transparent],
                stops: [0, 0.75, 1],
              ).createShader(r),
              blendMode: BlendMode.dstIn,
              child: Stack(children: [
                (kVibe ? launchTint : goldTint)(Image.asset('assets/home_header_day.jpg', fit: BoxFit.fitWidth, gaplessPlayback: true)),
                Positioned.fill(child: DecoratedBox(decoration: launchWash(alpha: 0.10))),
              ]),
            ),
          ),
        SafeArea(
        bottom: kVibe, // Second: the rooms run on behind the bar
        child: Column(children: [
          if (NewYear.on) const NyGap(),
          // top tabs + home + search
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 8, 0),
            child: Row(children: [
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < (kVibe ? 3 : 4); i++) // Mehfil: voice only, no Video tab
                GestureDetector(
                  onTap: () => setState(() => tab = i),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(['My', 'Popular', 'New', 'Video'][i],
                          style: TextStyle(
                              fontSize: tab == i ? 24 : 17,
                              fontWeight: tab == i ? FontWeight.w900 : FontWeight.w600,
                              color: NewYear.on ? NewYear.ink : tab == i ? _ink : _ink.withValues(alpha: kVibe ? 0.7 : 0.85),
                              shadows: NewYear.on ? NewYear.glow : kVibe ? null : const [Shadow(color: Color(0x99FFE6B0), blurRadius: 6)])),
                      Container(
                          width: kVibe ? 22 : 54,
                          height: 4,
                          decoration: BoxDecoration(
                              gradient: !kVibe && tab == i ? LinearGradient(colors: NewYear.on ? const [Color(0xFFE8486C), Color(0xFFB4123C)] : const [Color(0xFF5AA8FF), Color(0xFF1C62E0)]) : null,
                              color: tab == i ? (kVibe ? _teal : null) : Colors.transparent, borderRadius: BorderRadius.circular(2))),
                    ]),
                  ),
                ),
              ]))),
              if (!kVibe) ...[
                HomeGoldButton(Icons.home_rounded, 'My room', () => createRoom(context, '')),
                HomeGoldButton(Icons.search_rounded, 'Search', _search),
              ],
              if (kVibe) IconButton(
                  tooltip: 'My room',
                  onPressed: () => createRoom(context, ''),
                  icon: const Icon(Icons.home_outlined, color: _ink, size: 28)),
              if (kVibe) IconButton(onPressed: _search, icon: const Icon(Icons.search_rounded, color: _ink, size: 28)),
            ]),
          ),
          Expanded(
            child: tab == 3
                ? const FeedSection() // people's posts, owner 28 Dec
                : ValueListenableBuilder<int>(
                    valueListenable: HomeRooms.tick, // shared list that repairs itself (homerooms.dart)
                    builder: (_, __, ___) {
                      HomeRooms.start();
                      final got = HomeRooms.all;
                      var docs = got.toList();
                      // closed rooms are hidden from everyone except their owner
                      docs = docs.where((d) => d.data()['closed'] != true || d.data()['ownerId'] == Cloud.user?.uid || Me.isOwner).toList(); // the app owner sees closed rooms too
                      // rank by ALL gifts ever (room level), so a top room stays on top after the weekly reset
                      int wk(RoomDoc d) =>
                          roomAllGifts(d.data());
                      if (tab == 1) docs.sort((a, b) => wk(b).compareTo(wk(a)));
                      // rooms the app owner pinned always sit on top
                      if (tab != 0) {
                        final pin = docs.where((d) => d.data()['pinned'] == true).toList();
                        docs = [...pin, ...docs.where((d) => d.data()['pinned'] != true)];
                      }
                      // My: my own room on top, then Follow / Recently / Admin
                      RoomDoc? mine;
                      if (tab == 0) {
                        final me = Cloud.user?.uid;
                        for (final d in docs) {
                          if (d.data()['ownerId'] == me) mine = d;
                        }
                        final others = docs.where((d) => d.data()['ownerId'] != me);
                        if (myTab == 0) docs = others.where((d) => follow.contains(d.id)).toList();
                        if (myTab == 1) {
                          docs = others.where((d) => recent.contains(d.id)).toList()
                            ..sort((a, b) => recent.indexOf(a.id).compareTo(recent.indexOf(b.id)));
                        }
                        if (myTab == 3) {
                          // rooms of my family: owners who show my family on their room
                          final fam = Me.family;
                          docs = fam.isEmpty ? [] : others.where((d) => (d.data()['ownerFam'] ?? '').toString() == fam).toList();
                        }
                        if (myTab == 2) {
                          docs = others
                              .where((d) => ((d.data()['admins'] as List?) ?? const []).contains(me) ||
                                  ((d.data()['sups'] as List?) ?? const []).contains(me))
                              .toList();
                        }
                      }
                      final code = kCountries[country][2];
                      if (code.isNotEmpty) {
                        docs = docs.where((d) => (d.data()['country'] ?? 'PK') == code).toList();
                      }
                      return RefreshIndicator(
                        onRefresh: () async {
                          HomeRooms.restart();
                          _FriendsInRoomsState.again.value++; // Follow > Users: ask again who sits where
                          await Future.delayed(const Duration(seconds: 1));
                        },
                        child: ListView(physics: const AlwaysScrollableScrollPhysics(), // Second: the list runs behind the bar, so the last room needs the bar's height below it
                            padding: EdgeInsets.fromLTRB(12, 6, 12, kVibe ? 90 : MediaQuery.of(context).padding.bottom + 24), children: [
                        if (AppCfg.notice.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(color: kVibe ? const Color(0xFF123E3A) : const Color(0xFFFFF1D6), borderRadius: BorderRadius.circular(12)),
                            child: Row(children: [
                              const Icon(Icons.campaign_rounded, color: Color(0xFFE0782B), size: 18),
                              const SizedBox(width: 6),
                              Expanded(child: Text(AppCfg.notice, style: TextStyle(color: kVibe ? const Color(0xFFFFE08A) : const Color(0xFF6B3A12), fontSize: 12.5, fontWeight: FontWeight.w700))),
                            ]),
                          ),
                        if (tab == 0 && mine != null) _row(mine.id, mine.data()),
                        if (tab == 0)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(children: [
                              for (var i = 0; i < 4; i++)
                                GestureDetector(
                                  onTap: () => setState(() => myTab = i),
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: myTab == i ? _teal.withValues(alpha: 0.15) : (kVibe ? const Color(0xFF123E3A) : const Color(0xFFF1EEEA)),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(const ['Follow', 'Recently', 'Admin', 'Family'][i],
                                        style: TextStyle(color: myTab == i ? _teal : _soft, fontSize: 15, fontWeight: FontWeight.w700)),
                                  ),
                                ),
                            ]),
                          ),
                        if (tab == 0 && myTab == 0)
                          Row(children: [
                            for (var i = 0; i < 2; i++)
                              GestureDetector(
                                onTap: () => setState(() => followSub = i),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 2, 24, 6),
                                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                                    Text(const ['Rooms', 'Users'][i],
                                        style: TextStyle(color: followSub == i ? _ink : _soft, fontSize: 16, fontWeight: followSub == i ? FontWeight.w800 : FontWeight.w500)),
                                    const SizedBox(height: 3),
                                    Container(width: 26, height: 3, decoration: BoxDecoration(color: followSub == i ? _teal : Colors.transparent, borderRadius: BorderRadius.circular(2))),
                                  ]),
                                ),
                              ),
                          ]),
                        if (tab == 0 && myTab == 0 && followSub == 1) _FriendsInRooms(row: _row),
                        if (tab != 0) NewYear.on ? const HomeSlides([_GiftBanner()]) : const _GiftBanner(),
                        if (tab != 0) const SizedBox(height: kVibe ? 8 : 0),
                        if (tab != 0) kVibe ? const Top3Banners() : const HomeTops(),
                        const SizedBox(height: 10),
                        if (tab != 0)
                        SizedBox(
                          height: 40,
                          child: Row(children: [Expanded(child: ListView(scrollDirection: Axis.horizontal, children: [
                            for (var i = 0; i < kCountries.length; i++)
                              GestureDetector(
                                onTap: () => setState(() => country = i),
                                child: NewYear.on
                                    ? Padding(
                                        padding: const EdgeInsets.only(right: 8, top: 1, bottom: 5),
                                        child: _chip(
                                          i, Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 14),
                                            child: Center(widthFactor: 1, child: Text('${kCountries[i][1]} ${kCountries[i][0]}', style: TextStyle(color: country == i ? Colors.white : _ink, fontSize: 15, fontWeight: FontWeight.w700))),
                                          ),
                                        ),
                                      )
                                    : Container(
                                  margin: const EdgeInsets.only(right: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: kVibe ? const Color(0xFF123E3A) : Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    gradient: kVibe ? null : LinearGradient(colors: country == i ? const [Color(0xFFFFFFFF), Color(0xFFDDFBF5)] : const [Color(0xFFFFFFFF), Color(0xFFFFF6E8)]),
                                    border: Border.all(color: country == i ? _teal : (kVibe ? const Color(0x334FE0C8) : const Color(0xFFF1CF98)), width: 1.5),
                                  ),
                                  child: Text('${kCountries[i][1]} ${kCountries[i][0]}',
                                      style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w600)),
                                ),
                              ),
                          ])),
                            if (!kVibe)
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _countries,
                                child: const Padding(padding: EdgeInsets.fromLTRB(6, 8, 2, 8), child: Icon(Icons.keyboard_arrow_down_rounded, color: _ink, size: 26)),
                              ),
                          ]),
                        ),
                        const SizedBox(height: 10),
                        if (docs.isEmpty && !(tab == 0 && myTab == 0 && followSub == 1) && !(tab == 0 && (myTab <= 1) && (myTab == 0 ? follow.isNotEmpty : recent.isNotEmpty)))
                          Padding(
                            padding: const EdgeInsets.all(30),
                            child: Text(
                                tab == 0 ? const ['Rooms you follow show here', 'Rooms you went into show here', 'Rooms where you are admin show here', 'Rooms of your family show here'][myTab] : (got.isEmpty && !HomeRooms.loaded ? (HomeRooms.err.isEmpty ? 'Loading rooms...' : 'Rooms are not loading yet (${HomeRooms.err}).\nTrying again by itself...') : 'No rooms here yet'), // not arrived yet is not "no rooms"
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: _soft)),
                          ),
                        if (tab == 0 && (myTab == 0 && followSub == 0 || myTab == 1))
                          _RoomsById(
                            ids: myTab == 0 ? follow.toList() : recent,
                            skip: {for (final d in docs) d.id, if (mine != null) mine.id},
                            row: _row,
                          ),
                        if (!(tab == 0 && myTab == 0 && followSub == 1)) for (final (i, d) in docs.indexed) _row(d.id, d.data(), rank: tab == 1 && i < 3 ? i + 1 : 0),
                        if (tab != 0 && HomeRooms.canMore) Center(child: TextButton(onPressed: HomeRooms.more, child: const Text('More rooms'))),
                      ]));
                    },
                  ),
          ),
        ]),
      ),
      ]),
    );
  }

  /// New Year: a country, the chosen one like a button, the others each in its colour
  Widget _chip(int i, Widget child) => country == i ? DecoratedBox(decoration: nyButton(20), child: child) : NyCard(NyTint.at(i), light: true, radius: 20, child: child);

  /// [friends] = people I follow who are in this room: they show in place of the notice
  Widget _row(String id, Map<String, dynamic> d, {int rank = 0, List<Map<String, dynamic>> friends = const []}) {
    final lv = roomLevel(d);
    final notice = (d['notice'] ?? d['announcement'] ?? 'Welcome everyone!').toString();
    final fr = roomFrame(d);
    final tint2 = NyTint.frame(fr);
    final tint = {
      'gold': const Color(0xFFFFF4DA),
      'amethyst': const Color(0xFFF3EAFF),
      'rose': const Color(0xFFFFEDF3),
      'crystal': const Color(0xFFEAF4FF),
    }[fr] ?? Colors.white;
    final rowA = kVibe ? const Color(0xFF103A2D) : Colors.white; // Mehfil: royal wine cards
    final rowB = kVibe ? Color.lerp(const Color(0xFF060F16), tint, 0.06)! : tint;
    return GestureDetector(
      onTap: () => _open(id, d),
      child: _card(id, fr, rank, Container(
        margin: const EdgeInsets.only(bottom: kVibe ? 6 : 0),
        padding: kVibe ? const EdgeInsets.fromLTRB(4, 6, 10, 6) : const EdgeInsets.fromLTRB(0, 4, 10, 4),
        decoration: !kVibe ? null : BoxDecoration(
          gradient: LinearGradient(colors: [rowA, rowB]),
          border: kVibe ? Border.all(color: const Color(0x66E9C58E), width: 1) : null,
          borderRadius: BorderRadius.circular(kVibe ? 22 : 18),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 3))],
        ),
        // Mehfil: room picture on the RIGHT and a little bigger (Second keeps it on the left)
        child: Row(textDirection: kVibe ? TextDirection.rtl : TextDirection.ltr, children: [
          // framed room picture
          // big room picture so you can clearly see what the room has put up
          RoomPic(d, size: kVibe ? 92 : 96),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: EdgeInsets.only(right: rank > 0 && !kVibe ? 44 : 0), child: ShinyRoomName((d['title'] ?? 'Room').toString(), size: 16, dark: !kVibe, shine: roomShine(d))),
              const SizedBox(height: 2),
              Row(children: [
                Text(flagOf((d['country'] ?? 'PK').toString()), style: const TextStyle(fontSize: 17)),
                const SizedBox(width: 6),
                RoomLvBadge(lv),
                const SizedBox(width: 6),
                Flexible(
                  child: Text('Room:${d['sid'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: NewYear.on ? tint2.edge : _teal, fontSize: 14, fontWeight: NewYear.on ? FontWeight.w700 : FontWeight.w600)),
                ),
              ]),
              const SizedBox(height: 5),
              // room level progress (all gifts towards the next level)
              LayoutBuilder(builder: (_, b) {
                final unit = 50000 * kCoinX;
                final f = lv >= 100 ? 1.0 : (roomAllGifts(d) % unit) / unit;
                return Row(children: [
                  if (!kVibe) _InRoom(id, most: b.maxWidth < 230 ? 3 : 5), // one line less, like the owner's picture
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: ShinyLevelBar(value: (f).toDouble(), level: lv, height: (5).toDouble()),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (!kVibe) Padding(padding: const EdgeInsets.only(right: 3), child: Image.asset('assets/home_crown.png', height: 18, gaplessPlayback: true)),
                  Text('Lv.$lv', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF2E7D32))),
                ]);
              }),
              const SizedBox(height: 3),
              if (kVibe) _InRoom(id),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: friends.isNotEmpty ? Wrap(spacing: 5, runSpacing: 4, children: [for (final p in friends) _FriendTag(p)]) : Text(notice,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft, fontSize: 13)),
                ),
                const SizedBox(width: 6),
                _Fire(id),
              ]),
            ]),
          ),
          // owner (ID 143) only: three dots on every room card - delete and other room powers from Home
          if (Me.isOwner) _OwnerRoomDots(id: id, d: d),
        ]),
      )),
    );
  }

  Widget _card(String id, String frame, int rank, Widget child) => kVibe ? child : HomeRoomCard(id: id, frame: frame, rank: rank, child: child);
}

/// owner's three-dot menu on a Home room card (owner 21 Dec: delete any room right from the list)
class _OwnerRoomDots extends StatelessWidget {
  final String id;
  final Map<String, dynamic> d;
  const _OwnerRoomDots({required this.id, required this.d});

  Future<bool> _sure(BuildContext c, String q) async =>
      await showDialog<bool>(
        context: c,
        builder: (x) => AlertDialog(
          title: Text(q),
          content: Text('${d['title'] ?? 'Room'} (ID ${d['sid'] ?? id})'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('No')),
            TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Yes', style: TextStyle(color: Colors.redAccent))),
          ],
        ),
      ) ==
      true;

  void _log(String what) => logMod(what, {'name': '${d['title'] ?? 'Room'}', 'sid': '${d['sid'] ?? id}'}, room: id);

  Future<void> _delete(BuildContext c) async {
    if (!await _sure(c, 'Delete this room for ever?')) return;
    final room = roomsCol.doc(id);
    try {
      await room.delete().timeout(const Duration(seconds: 15));
    } catch (e) {
      if (c.mounted) toast(c, 'Room NOT deleted: $e');
      return;
    }
    for (final col in ['seats', 'here', 'messages']) {
      () async {
        for (var round = 0; round < 10; round++) {
          final q = await room.collection(col).limit(400).get();
          if (q.docs.isEmpty) return;
          final b = Cloud.db.batch();
          for (final x in q.docs) {
            b.delete(x.reference);
          }
          await b.commit();
          if (q.docs.length < 400) return;
        }
      }().catchError((_) {});
    }
    _log('deleted the room');
    if (c.mounted) toast(c, 'Room deleted');
  }

  Future<void> _set(BuildContext c, Map<String, dynamic> v, String done) async {
    try {
      await OldRoom.save(roomsCol.doc(id), d, v).timeout(const Duration(seconds: 25));
      _log(done);
      if (c.mounted) toast(c, done);
    } catch (e) {
      if (c.mounted) toast(c, 'Not saved: $e');
    }
  }

  Future<void> _clearMics(BuildContext c) async {
    if (!await _sure(c, 'Take everyone off the mics?')) return;
    try {
      final q = await roomsCol.doc(id).collection('seats').get();
      final b = Cloud.db.batch();
      for (final x in q.docs) {
        b.delete(x.reference);
      }
      await b.commit();
      if (c.mounted) toast(c, 'All mics cleared');
    } catch (e) {
      if (c.mounted) toast(c, 'Not done: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pinned = d['pinned'] == true;
    final locked = d['ownerLock'] == true;
    return PopupMenuButton<String>(
      icon: Icon(Icons.more_vert_rounded, color: kVibe ? Colors.white70 : Colors.black54),
      tooltip: 'Room powers',
      onSelected: (k) {
        switch (k) {
          case 'open':
            Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id)));
          case 'delete':
            _delete(context);
          case 'pin':
            _set(context, {'pinned': !pinned}, pinned ? 'Unpinned from Home' : 'Pinned on top of Home');
          case 'lock':
            _set(context, {'ownerLock': !locked}, locked ? 'Owner lock off - everyone can enter' : 'Owner lock on - only you can enter');
          case 'kick':
            _set(context, {'kickAll': FieldValue.serverTimestamp()}, 'Everyone is sent out of the room');
          case 'mics':
            _clearMics(context);
          case 'name':
            _set(context, {'title': 'Room ${d['sid'] ?? ''}'}, 'Room name reset');
          case 'pic':
            _set(context, {'rpic': ''}, 'Room picture removed');
          case 'chat':
            _set(context, {'chatClear': FieldValue.serverTimestamp()}, 'Room chat cleared');
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'open', child: Text('Open room')),
        PopupMenuItem(value: 'pin', child: Text(pinned ? 'Unpin from Home' : 'Pin on top of Home')),
        PopupMenuItem(value: 'lock', child: Text(locked ? 'Owner lock: OFF' : 'Owner lock: ON (only me)')),
        const PopupMenuItem(value: 'kick', child: Text('Kick everyone out')),
        const PopupMenuItem(value: 'mics', child: Text('Clear all mics')),
        const PopupMenuItem(value: 'chat', child: Text('Clear room chat')),
        const PopupMenuItem(value: 'name', child: Text('Reset room name')),
        const PopupMenuItem(value: 'pic', child: Text('Remove room picture')),
        const PopupMenuItem(value: 'delete', child: Text('Delete room', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800))),
      ],
    );
  }
}

class _GiftBanner extends StatelessWidget {
  const _GiftBanner();
  @override
  Widget build(BuildContext context) {
    // owner's moving gift-stage banner with the title written on it
    // a tap opens the page where a person makes the own gift (owner 31 Dec: nothing happened)
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MakeGiftPage())),
      child: _banner(),
    );
  }

  Widget _banner() {
    if (NewYear.on) {
      return AspectRatio(
        aspectRatio: 390 / 100,
        child: ClipRRect(borderRadius: BorderRadius.circular(10.5), child: _pic()),
      );
    }
    if (!kVibe) return HomeBannerFrame(child: _pic());
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 4.3, // slim, like the AYOME home banner
        child: _pic(),
      ),
    );
  }

  Widget _pic() => Stack(fit: StackFit.expand, children: [
          Image.asset('assets/home_gift_banner.webp', fit: BoxFit.cover, gaplessPlayback: true),
          Align(
            alignment: const Alignment(-0.62, 0),
            child: ShaderMask(
              shaderCallback: (r) =>
                  const LinearGradient(colors: [Color(0xFFFFF1B8), Color(0xFFFFC93C), Color(0xFFFFF1B8)]).createShader(r),
              child: const Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Come and get your',
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black87, blurRadius: 6)])),
                Text('Custom Gift !',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, height: 1.1, shadows: [Shadow(color: Colors.black87, blurRadius: 8)])),
              ]),
            ),
          ),
        ]);
}

/// Square (rounded corners) room picture with its decorative frame - used everywhere a room shows.
class RoomPic extends StatelessWidget {
  final Map<String, dynamic> d;
  final double size;
  final bool _moved; // inside the listener for the moving picture
  const RoomPic(this.d, {super.key, this.size = 60, bool moved = false}) : _moved = moved;
  @override
  Widget build(BuildContext context) {
    final fr = roomFrame(d);
    final mv = roomMoveFrame(d);
    // the moving frames are drawn a little over the edge; each one has its own opening for the picture
    final hole = kMoveHole[mv.isEmpty ? '' : mv.length == 2 ? mv[0] : mv];
    final inner = hole == null ? size * 0.84 : size * 1.1 * hole.$1;
    final innerH = hole == null ? inner : size * 1.1 * hole.$2;
    final round = inner * (hole == null ? 0.22 : 0.04); // the moving frames have square corners
    // room picture; if the owner never set one, the owner's own DP is the room picture
    final bytes = picBytes((d['rpic'] ?? '').toString()) ?? picBytes((d['pic'] ?? '').toString());
    if (bytes != null && !_moved && MoveDp.idOf(bytes).isNotEmpty) {
      return ValueListenableBuilder<int>(valueListenable: MoveDp.tick, builder: (_, __, ___) => RoomPic(d, size: size, moved: true));
    }
    final title = (d['title'] ?? d['name'] ?? '?').toString();
    final c = Colors.primaries[title.hashCode.abs() % Colors.primaries.length];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(round),
          child: bytes != null
              ? Image.memory(bytes, width: inner, height: innerH, fit: BoxFit.cover, gaplessPlayback: true)
              : Container(
                  width: inner,
                  height: innerH,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(gradient: LinearGradient(colors: [c.shade300, c.shade800])),
                  child: Text(title.isEmpty ? '?' : title.characters.first.toUpperCase(),
                      style: TextStyle(fontSize: inner * 0.45, fontWeight: FontWeight.w900, color: Colors.white)),
                ),
        ),
        if (mv.isEmpty)
          IgnorePointer(child: Image.asset(kVibe ? 'assets/rframe_$fr.png' : 'assets/home_rf_$fr.png', width: size, height: size))
        else
          Positioned(
            left: -size * 0.05,
            top: -size * 0.05,
            child: IgnorePointer(child: PackPic('assets/rf_$mv.webp', width: size * 1.1, height: size * 1.1)),
          ),
        // locked room: a gold padlock on the picture (everyone sees the room needs a code)
        if ((d['pin'] ?? '').toString().isNotEmpty)
          Container(
            width: inner,
            height: innerH,
            decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(round)),
            alignment: Alignment.center,
            child: Icon(Icons.lock_rounded, size: inner * 0.42, color: const Color(0xFFFFC93C),
                shadows: const [Shadow(color: Colors.black, blurRadius: 6)]),
          ),
      ]),
    );
  }
}

/// a moving room frame as it looks around a room picture (Store > Room Frame): my own picture stands in it
class RoomFrameDemo extends StatelessWidget {
  final String id; // star, emerald, rose, a1 ... c3
  final double size;
  const RoomFrameDemo(this.id, {super.key, required this.size});
  @override
  Widget build(BuildContext context) {
    final hole = kMoveHole[id.length == 2 ? id[0] : id]!;
    final w = size * hole.$1, h = size * hole.$2;
    final bytes = picBytes(Me.pic);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        bytes != null
            ? Image.memory(bytes, width: w, height: h, fit: BoxFit.cover, gaplessPlayback: true)
            : Container(
                width: w,
                height: h,
                decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A6FB0), Color(0xFF2B3363)])),
                child: Icon(Icons.mic_rounded, size: size * .34, color: Colors.white70)),
        PackPic('assets/rf_$id.webp', width: size, height: size),
      ]),
    );
  }
}

/// most bytes of a moving room picture
const kRoomPicMax = 220 * 1024;

Future<String?> _roomVideo(BuildContext context, String path) async {
  final b = await videoMoving(context, path, kRoomPicMax, where: 'room picture');
  if (b == null) return null;
  if (context.mounted) toast(context, 'Ready - now tap Save');
  return base64Encode(b);
}

/// a video or GIF for the room picture, made small so it moves for everybody (same levels as the moving profile picture). null = nothing picked
Future<String?> pickRoomGif(BuildContext context) async {
  if (!Me.canGif) {
    toast(context, 'A moving room picture (video or GIF) opens at VIP6 or any SVIP');
    return null;
  }
  final path = await pickMovingFile(context);
  if (path == null || !context.mounted) return null;
  if (await isVideoFile(path)) return context.mounted ? _roomVideo(context, path) : null;
  final big = await File(path).length() > 40 * 1024 * 1024;
  final data = big ? Uint8List(0) : await File(path).readAsBytes();
  if (!context.mounted) return null;
  if (big || !isMovingPic(data)) {
    toast(context, big ? 'GIF too big (max 40 MB)' : 'This file does not move - pick a video or a GIF');
    return null;
  }
  toast(context, 'Making your moving room picture...');
  final g = await movingSquare(data, kRoomPicMax);
  if (g == null) {
    if (context.mounted) toast(context, 'This GIF is too long - try a shorter one');
    return null;
  }
  for (final p in await gifStills(data)) {
    if (!context.mounted || !await pictureIsClean(context, p, where: 'room picture')) return null;
  }
  if (context.mounted) toast(context, 'Ready - now tap Save');
  return base64Encode(g);
}

Widget _framePick(bool on, VoidCallback tap, Widget pic) => GestureDetector(
      onTap: tap,
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? kGold : Colors.white12, width: 2),
        ),
        child: pic,
      ),
    );

/// Room owner: change the room picture, name and frame.
void editRoom(BuildContext context, DocumentReference<Map<String, dynamic>> room, Map<String, dynamic> info) {
  final name = TextEditingController(text: (info['title'] ?? '').toString());
  var frame = (info['frame'] ?? '').toString();
  // a supervisor edits the room too, but the frame comes with the VIP of the room's owner
  final own = Me.isOwner || (Cloud.user != null && info['ownerId'] == Cloud.user!.uid);
  final had = (info['frame2'] ?? '').toString();
  var frame2 = own && !canMoveFrame(had) ? '' : had;
  var style = (info['topStyle'] ?? '').toString();
  final place = kVibe ? 0 : HomeRooms.place((info['sid'] ?? '').toString());
  var rpic = (info['rpic'] ?? '').toString();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF16121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(c).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Edit room', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () async {
              final x = await pickGallery(quality: 90); // a video too, for those who may have a moving picture
              if (x == null || !c.mounted) return;
              if (await isVideoFile(x.path)) {
                if (!c.mounted) return;
                if (!Me.canGif) return toast(c, 'A moving room picture (video or GIF) opens at VIP6 or any SVIP');
                final g = await _roomVideo(c, x.path);
                if (g != null && c.mounted) set(() => rpic = g);
                return;
              }
              if (!c.mounted) return;
              final cut = await cropPicture(c, await x.readAsBytes(), aspect: 1, outWidth: 400);
              if (cut == null) return;
              var t = await makeThumb(cut, px: 220);
              if (t.isEmpty) t = await makeThumb(cut, px: 160);
              if (t.isEmpty) {
                if (c.mounted) toast(c, 'This picture could not be used - try another one');
                return;
              }
              set(() => rpic = t);
            },
            // moving room picture: same levels as a moving profile picture (owner 23 Dec)
            onLongPress: () async {
              final g = await pickRoomGif(c);
              if (g != null && c.mounted) set(() => rpic = g);
            },
            child: Stack(clipBehavior: Clip.none, children: [
              RoomPic({...info, 'rpic': rpic, 'frame': frame, 'frame2': frame2, 'topStyle': style, 'title': name.text}, size: 110),
              const Positioned(
                right: 4,
                bottom: 4,
                child: CircleAvatar(radius: 14, backgroundColor: Colors.black87, child: Icon(Icons.edit_rounded, size: 16, color: kGold)),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final g = await pickRoomGif(c);
              if (g != null && c.mounted) set(() => rpic = g);
            },
            icon: Icon(Me.canGif ? Icons.gif_box_rounded : Icons.lock_rounded, color: kGold),
            label: Text(Me.canGif ? 'Moving room picture (video or GIF)' : 'Moving room picture - VIP6+ or SVIP'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: name,
            maxLength: 30,
            decoration: InputDecoration(
              labelText: 'Room name',
              filled: true,
              fillColor: kCard2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          if (place > 0) ...[
            Align(alignment: Alignment.centerLeft, child: Text('Your room is Top $place - pick its frame', style: const TextStyle(fontWeight: FontWeight.w800, color: kGold))),
            const SizedBox(height: 6),
            SizedBox(
              height: 70,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final f in kTopStyles)
                  _framePick((style.isEmpty ? 'a' : style) == f, () => set(() => style = f), PackPic('assets/rf_$f$place.webp', width: 58, height: 58)),
              ]),
            ),
            const SizedBox(height: 10),
          ],
          Align(alignment: Alignment.centerLeft, child: Text(place > 0 ? 'Frame when the room is not in the Top 3' : 'Frame', style: const TextStyle(fontWeight: FontWeight.w800))),
          const SizedBox(height: 6),
          SizedBox(
            height: 70,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              if (!kVibe)
                for (final f in kMoveFrames)
                  if (frame2 == f || (own && canMoveFrame(f)))
                    _framePick(frame2 == f, () => set(() => frame2 = f), PackPic('assets/rf_$f.webp', width: 58, height: 58))
                  else
                    _framePick(
                        false,
                        () => toast(c, own ? 'Free with VIP${kMoveFrameVip[f]}' : 'Only the room owner can pick this frame'),
                        Stack(alignment: Alignment.bottomCenter, children: [
                          Opacity(opacity: 0.55, child: PackPic('assets/rf_$f.webp', width: 58, height: 58)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                            decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(6)),
                            child: Text('Free with VIP${kMoveFrameVip[f]}', style: const TextStyle(fontSize: 7.5, fontWeight: FontWeight.w800, color: kGold)),
                          ),
                        ])),
              for (final f in ['gold', 'crystal', 'rose', 'amethyst', 'emerald'])
                _framePick(frame2.isEmpty && frame == f, () => set(() {
                      frame = f;
                      frame2 = '';
                    }), Image.asset(kVibe ? 'assets/rframe_$f.png' : 'assets/home_rf_$f.png', width: 58, height: 58)),
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () async {
                try {
                  // a moving picture goes to the server once; the room carries only a small one (movdp.dart)
                  if (rpic.length > 30000) {
                    final l = await MoveDp.light(rpic, px: 220);
                    if (l.isEmpty) throw 'no answer from the server - try again';
                    rpic = l;
                  }
                  final says = await OldRoom.save(room, info, {
                    'title': name.text.trim().isEmpty ? (info['title'] ?? 'Room') : Words.open(name.text.trim(), where: 'Room name'),
                    if (frame.isNotEmpty) 'frame': frame,
                    if (frame2 != had) 'frame2': frame2,
                    if (own && frame2.isNotEmpty) 'frame2Till': moveFrameTill(frame2),
                    if (style.isNotEmpty) 'topStyle': style,
                    if (rpic.isNotEmpty) 'rpic': rpic,
                  });
                  if (c.mounted) says.isEmpty ? toast(c, 'Room saved') : await tellAsked(c, 'Edit room', says);
                  if (c.mounted) Navigator.pop(c);
                } catch (e) {
                  if (c.mounted) toast(c, 'Not saved: $e');
                }
              },
              child: const Text('Save'),
            ),
          ),
        ]),
      ),
    ),
  );
}


/// the people sitting in a room right now: small overlapping pictures + how many (like AYOME)
class _InRoom extends StatelessWidget {
  final String id;
  final int most; // pictures shown
  const _InRoom(this.id, {this.most = 5});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      initialData: _seatLast[id],
      stream: _seatsOf(id),
      builder: (_, snap) {
        final ppl = _sitting(snap.data);
        if (ppl.isEmpty) return const SizedBox.shrink();
        final show = ppl.take(most).toList();
        return Padding(
          padding: kVibe ? const EdgeInsets.only(bottom: 3) : const EdgeInsets.only(right: 8),
          child: SizedBox(
            height: 24,
            width: kVibe ? null : show.length * 16.0 + 28,
            child: Stack(children: [
              for (var i = 0; i < show.length; i++)
                Positioned(
                  left: i * 16.0,
                  child: Container(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1.2)),
                    child: Avatar((show[i]['name'] ?? '?').toString(), pic: (show[i]['pic'] ?? '').toString(), size: 22, ring: false),
                  ),
                ),
              Positioned(
                left: show.length * 16.0 + 4,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: _teal),
                  child: Text('${ppl.length}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900)),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }
}


/// small picture and name of a person I follow, on the card of the room that person is in
class _FriendTag extends StatelessWidget {
  final Map<String, dynamic> p;
  const _FriendTag(this.p);
  @override
  Widget build(BuildContext context) {
    final name = (p['name'] ?? '').toString();
    return Container(
      padding: const EdgeInsets.fromLTRB(2, 2, 10, 2),
      decoration: BoxDecoration(color: _teal.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Avatar(name.isEmpty ? '?' : name, pic: (p['pic'] ?? '').toString(), size: 22, ring: false),
        const SizedBox(width: 5),
        Flexible(
          child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
      ]),
    );
  }
}

/// Follow > Users: the rooms my people are in right now, each a full room card with their names on it (owner 1 Jan);
/// below them everybody I follow who is in no room
class _FriendsInRooms extends StatefulWidget {
  final Widget Function(String, Map<String, dynamic>, {List<Map<String, dynamic>> friends}) row;
  const _FriendsInRooms({required this.row});
  @override
  State<_FriendsInRooms> createState() => _FriendsInRoomsState();
}

class _FriendsInRoomsState extends State<_FriendsInRooms> {
  static List<(Map<String, dynamic>, String, Map<String, dynamic>?)>? _cache; // shows at once next time
  static final again = ValueNotifier<int>(0); // pulled down: load again
  late Future<List<(Map<String, dynamic>, String, Map<String, dynamic>?)>> _f = _load();

  void _reload() {
    _f = _load();
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    again.addListener(_reload);
  }

  @override
  void dispose() {
    again.removeListener(_reload);
    super.dispose();
  }

  Future<List<(Map<String, dynamic>, String, Map<String, dynamic>?)>> _load() async {
    final people = await Follow.list(Me.shownId, 'following').timeout(const Duration(seconds: 12), onTimeout: () => []);
    final rooms = <String, Future<Map<String, dynamic>?>>{};
    // all at the same time (not one by one) = fast
    final all = await Future.wait(people.take(150).map<Future<(Map<String, dynamic>, String, Map<String, dynamic>?)?>>((p) async {
      try {
        final d = (await Cloud.db.collection('pub').doc(p['sid'].toString()).get().timeout(const Duration(seconds: 8))).data() ?? {};
        if (d['hid'] == true) return null; // hidden ID: shows nowhere
        final pp = {...p, if ((d['pic'] ?? '').toString().isNotEmpty) 'pic': d['pic'], if ((d['name'] ?? '').toString().isNotEmpty) 'name': d['name'], 'pub': d};
        // the mark inside the room tells who is really there (as Track does): the time on the public card is renewed only
        // every 4 min and not at all while the room is minimized, so people dropped out of this list while they sat there
        final last = (d['room'] ?? '').toString(), uid = (d['uid'] ?? '').toString();
        if (last.isEmpty || uid.isEmpty) return (pp, '', null);
        final here = (await roomsCol.doc(last).collection('here').doc(uid).get().timeout(const Duration(seconds: 8))).data();
        final rid = trackedRoom(d, here, DateTime.now());
        if (rid.isEmpty) return (pp, '', null);
        final r = await (rooms[rid] ??= roomsCol.doc(rid).get().then((x) => x.data()));
        if (r == null || r['closed'] == true) return (pp, '', null);
        return (pp, rid, r);
      } catch (_) {
        return (p, '', null);
      }
    }));
    final out = [for (final x in all) if (x != null) x];
    _cache = out;
    return out;
  }

  Widget _user(Map<String, dynamic> p) => InkWell(
        onTap: () => showUserCard(context, {...(p['pub'] as Map<String, dynamic>? ?? {}), 'sid': p['sid'], 'name': p['name'], 'pic': p['pic']}),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(children: [
            Avatar((p['name'] ?? '?').toString(), pic: (p['pic'] ?? '').toString(), size: 50),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((p['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF2B1A10))),
                Text('ID: ${p['sid']}', style: const TextStyle(color: _soft, fontSize: 12)),
              ]),
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<(Map<String, dynamic>, String, Map<String, dynamic>?)>>(
      future: _f,
      initialData: _cache,
      builder: (_, snap) {
        final l = snap.data;
        if (l == null) {
          return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
        }
        if (l.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(30),
            child: Text('People you follow show here', textAlign: TextAlign.center, style: TextStyle(color: _soft)),
          );
        }
        // one card per room; several of my people in the same room share it
        final rooms = <String, (Map<String, dynamic>, List<Map<String, dynamic>>)>{};
        for (final (p, rid, d) in l) {
          if (d != null) (rooms[rid] ??= (d, [])).$2.add(p);
        }
        return Column(children: [
          const SizedBox(height: 6),
          for (final e in rooms.entries) widget.row(e.key, e.value.$1, friends: e.value.$2),
          for (final (p, _, d) in l) if (d == null) _user(p),
        ]);
      },
    );
  }
}


List<Map<String, dynamic>> _sitting(QuerySnapshot<Map<String, dynamic>>? q) {
  final now = DateTime.now();
  return (q?.docs ?? const []).map((d) => d.data()).where((v) {
    if (v['uid'] == null || v['ghost'] == true) return false;
    final hb = v['hb'];
    return hb is! Timestamp || now.difference(hb.toDate()).inSeconds < 300; // seats beat every 60 s now (60 hid people who were sitting)
  }).toList();
}

/// room heat: 40 for every person sitting in the room right now (like AYOME), with a flame badge
class _Fire extends StatelessWidget {
  final String id;
  const _Fire(this.id);
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      initialData: _seatLast[id],
      stream: _seatsOf(id),
      builder: (_, snap) {
        final n = _sitting(snap.data).length * 40;
        if (!kVibe) return HomeFirePill(n);
        return Container(
          padding: const EdgeInsets.fromLTRB(6, 2, 9, 2),
          decoration: BoxDecoration(color: kVibe ? const Color(0x22FFFFFF) : const Color(0x14000000), borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            ShaderMask(
              shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFFD23D), Color(0xFFFF5A1F)], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(r),
              child: const Icon(Icons.local_fire_department_rounded, size: 16, color: Colors.white),
            ),
            const SizedBox(width: 2),
            Text('$n', style: const TextStyle(color: _soft, fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        );
      },
    );
  }
}


/// Room level badge 0 - 100: a shiny gem whose colour and shape change every 10 levels (like AYOME)
class RoomLvBadge extends StatelessWidget {
  final int lv;
  const RoomLvBadge(this.lv, {super.key});
  static const _tiers = [
    // [gem colours, pill colours, icon]
    [[0xFFBFD9FF, 0xFF5A8BFF], [0xFF8FB8FF, 0xFF3E6FE0]], // 0-9 blue crystal
    [[0xFF9BFFB5, 0xFF16B04A], [0xFF46D27A, 0xFF0E8E3A]], // 10-19 green emerald
    [[0xFFFFF08A, 0xFFFF9A1F], [0xFFFFB347, 0xFFE06A10]], // 20-29 gold star
    [[0xFFFFB0E6, 0xFFE0329A], [0xFFFF6FC0, 0xFFC0157A]], // 30-39 pink ruby
    [[0xFFD8B0FF, 0xFF8A3CFF], [0xFFB27BFF, 0xFF6A22D8]], // 40-49 purple amethyst
    [[0xFFFFB3A0, 0xFFE0301A], [0xFFFF6A50, 0xFFB81E0E]], // 50-59 red fire
    [[0xFFA0FFF4, 0xFF10B5A6], [0xFF3FE0C8, 0xFF0B8C80]], // 60-69 teal
    [[0xFFFFFFFF, 0xFFB0B8C8], [0xFFD8DEE8, 0xFF7A8496]], // 70-79 platinum
    [[0xFFFFF4C2, 0xFFE0A100], [0xFFFFD45E, 0xFFB8862B]], // 80-89 royal gold
    [[0xFFFF7AD9, 0xFF6A5CFF], [0xFFFF4FA3, 0xFF7B3CFF]], // 90-100 rainbow legend
  ];
  @override
  Widget build(BuildContext context) {
    // his moving room-level badges: 1-10 each its own, then one per 10 levels (20, 30 ... 100).
    // Mehfil uses the same set with a slightly shifted colour so the two apps differ.
    if (lv >= 1) {
      final n = lv <= 10 ? lv : (lv ~/ 10 * 10).clamp(10, 100);
      return Image.asset('assets/${kVibe ? 'rlvm' : 'rlv'}_$n.webp',
          height: 22, gaplessPlayback: true, filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => _old());
    }
    return _old();
  }

  Widget _old() {
    final t = _tiers[(lv ~/ 10).clamp(0, 9)];
    final gem = (t[0]).map((e) => Color(e)).toList();
    final pill = (t[1]).map((e) => Color(e)).toList();
    final icon = lv >= 80
        ? Icons.workspace_premium_rounded
        : (lv >= 20 && lv < 30 ? Icons.star_rounded : Icons.diamond_rounded);
    return Container(
      height: 20,
      padding: const EdgeInsets.fromLTRB(2, 0, 8, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: pill),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(color: pill.first.withValues(alpha: 0.4), blurRadius: 4)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 17,
          height: 17,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: gem), border: Border.all(color: Colors.white70, width: 1)),
          child: Icon(icon, size: 11, color: Colors.white),
        ),
        const SizedBox(width: 3),
        Text('$lv', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, shadows: [Shadow(color: Colors.black38, blurRadius: 2)])),
      ]),
    );
  }
}


/// Room name that shines: bright gold / cyan / pink / white colours flowing slowly through the letters
/// how much a room name shines: 0 plain (level 0, no VIP), then more colours as the room level
/// or the owner's VIP / SVIP goes up
int roomShine(Map<String, dynamic> d) {
  // low room level and a low-level owner = plain name; it gets shinier as they grow
  final lv = roomLevel(d);
  final wl = (d['ownerWl'] as num?)?.toInt() ?? 0;
  final vip = (d['ownerVip'] as num?)?.toInt() ?? 0, sv = (d['ownerSvip'] as num?)?.toInt() ?? 0;
  final big = lv > wl ? lv : wl;
  var t = big >= 60 ? 3 : (big >= 30 ? 2 : (big >= 10 ? 1 : 0));
  final o = sv >= 5 ? 3 : (sv >= 1 || vip >= 5 ? 2 : (vip >= 1 ? 1 : 0));
  return t > o ? t : o;
}

class ShinyRoomName extends StatefulWidget {
  final String text;
  final double size;
  final bool dark; // on a light card use deeper colours
  final int shine; // 0 plain, 1 gold, 2 three colours, 3 full rainbow
  final List<Color>? theme; // room theme colours: the name takes the theme's look (like AYOME)
  final bool gloss; // room header: slow flow + a white light crossing the letters + soft glow
  const ShinyRoomName(this.text, {super.key, this.size = 16, this.dark = false, this.shine = 3, this.theme, this.gloss = false});
  @override
  State<ShinyRoomName> createState() => _ShinyRoomNameState();
}

class _ShinyRoomNameState extends State<ShinyRoomName> with SingleTickerProviderStateMixin {
  // the higher the shine, the faster the light moves
  late final AnimationController a =
      LightLoop(vsync: this, duration: Duration(milliseconds: widget.gloss ? 6000 : const [5000, 5000, 3800, 2600][widget.shine.clamp(0, 3)]))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: widget.size, fontWeight: FontWeight.w900, letterSpacing: 0.3,
        color: widget.dark ? const Color(0xFF2A1A10) : Colors.white);
    if (widget.shine <= 0 && !widget.gloss) return Text(widget.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style); // low level: plain
    final all = widget.dark
        ? const [Color(0xFF8A5A00), Color(0xFF0E7FA8), Color(0xFFB0127A), Color(0xFF6A22D8), Color(0xFF8A5A00)]
        : const [Color(0xFFFFE9A8), Color(0xFF7FE8FF), Color(0xFFFF8AD8), Color(0xFFFFFFFF), Color(0xFFFFE9A8)];
    final gold = widget.dark
        ? const [Color(0xFF8A5A00), Color(0xFFC98A12), Color(0xFF8A5A00)]
        : const [Color(0xFFFFE9A8), Color(0xFFFFC93C), Color(0xFFFFE9A8)];
    final cols = widget.theme ?? (widget.shine == 1 ? gold : (widget.shine == 2 ? [all[0], all[1], all[2], all[0]] : all));
    // emojis keep their own colours (the shine only goes over letters, never turns emojis into blobs)
    final parts = _splitEmoji(widget.text);
    final st = TextStyle(fontSize: widget.size, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.3);
    final hasEmoji = parts.any((p) => p.$2);
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (final p in parts)
          _maybeFlex(hasEmoji,
            p.$2
                ? Text(p.$1, maxLines: 1, overflow: TextOverflow.clip, style: st.copyWith(color: null))
                : widget.gloss
                ? _glossy(p.$1, st, cols)
                : ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (r) => LinearGradient(
                      begin: Alignment(-1 - a.value * 2, 0),
                      end: Alignment(1 - a.value * 2, 0),
                      tileMode: TileMode.repeated,
                      colors: cols,
                    ).createShader(r),
                    child: Text(p.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: st),
                  ),
          ),
      ]),
    );
  }

  /// colours flowing slowly, a white light crossing twice per round, and a soft glow of the same colours
  Widget _glossy(String s, TextStyle st, List<Color> cols) {
    final v = a.value;
    final glow = cols[(v * (cols.length - 1)).floor().clamp(0, cols.length - 2)];
    Widget masked(Gradient g, TextStyle ts) => ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => g.createShader(r),
          child: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts),
        );
    final x = ((v * 2) % 1) * 5 - 2.5; // the light goes from left of the word to right of it
    return Stack(children: [
      Text(s, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: st.copyWith(color: Colors.transparent, shadows: [
            const Shadow(color: Color(0xCC000000), blurRadius: 2, offset: Offset(0, 1)),
            Shadow(color: glow.withValues(alpha: 0.55), blurRadius: 9),
          ])),
      masked(LinearGradient(begin: Alignment(-1 - v * 2, 0), end: Alignment(1 - v * 2, 0), tileMode: TileMode.repeated, colors: cols), st),
      masked(LinearGradient(begin: Alignment(x - 0.35, -0.6), end: Alignment(x + 0.35, 0.6),
          colors: const [Color(0x00FFFFFF), Color(0xE6FFFFFF), Color(0x00FFFFFF)]), st),
    ]);
  }
}

/// plain names keep one piece (safe anywhere); names with emojis are drawn piece by piece
Widget _maybeFlex(bool emoji, Widget w) => w;

/// Split text into (piece, isEmoji) runs, so emojis are drawn in their own colours.
List<(String, bool)> _splitEmoji(String t) {
  final out = <(String, bool)>[];
  final re = RegExp(r'(\p{Extended_Pictographic}(\u{FE0F}|\u{200D}\p{Extended_Pictographic}|[\u{1F3FB}-\u{1F3FF}])*|[\u{1F1E6}-\u{1F1FF}]{2})', unicode: true);
  var i = 0;
  for (final m in re.allMatches(t)) {
    if (m.start > i) out.add((t.substring(i, m.start), false));
    out.add((m.group(0)!, true));
    i = m.end;
  }
  if (i < t.length) out.add((t.substring(i), false));
  if (out.isEmpty) out.add((t, false));
  return out;
}


/// Followed / recent rooms that are not among the newest 80 rooms: loaded by their IDs, so every
/// room you follow or went into shows (owner 20 Dec), with its sitting people's pictures.
class _RoomsById extends StatelessWidget {
  final List<String> ids;
  final Set<String> skip;
  final Widget Function(String, Map<String, dynamic>) row;
  const _RoomsById({required this.ids, required this.skip, required this.row});

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _load() async {
    final want = ids.where((i) => !skip.contains(i)).take(60).toList();
    final out = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    for (var i = 0; i < want.length; i += 30) {
      final part = want.sublist(i, i + 30 > want.length ? want.length : i + 30);
      try {
        final q = await roomsCol.where(FieldPath.documentId, whereIn: part).get();
        out.addAll(q.docs.where((d) => d.data()['closed'] != true));
      } catch (_) {}
    }
    out.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
    return out;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        key: ValueKey(ids.join(',') + skip.length.toString()),
        future: _load(),
        builder: (_, s) => Column(children: [for (final d in s.data ?? const []) row(d.id, d.data())]),
      );
}

/// one shared seat listener per room card (picture row + heat used two, made again on every redraw)
final _seatLast = <String, QuerySnapshot<Map<String, dynamic>>>{};
final _seatStreams = <String, Stream<QuerySnapshot<Map<String, dynamic>>>>{};
Stream<QuerySnapshot<Map<String, dynamic>>> _seatsOf(String id) =>
    _seatStreams[id] ??= roomsCol.doc(id).collection('seats').snapshots(includeMetadataChanges: true)
        .where((q) => !q.metadata.isFromCache) // not the phone's old copy: people of the last visit (owner 29 Dec)
        .map((q) => _seatLast[id] = q).asBroadcastStream(
        onCancel: (sub) {
      sub.cancel(); // card off screen: stop listening (no reads for rooms nobody looks at)
      _seatStreams.remove(id);
    });
