// Audio room: header like the big apps, NO.1-10 seats, gifts with tabs, emojis,
// 6 supervisors, a mute that never turns itself back on.
import 'dart:async';

import 'package:flutter/material.dart';
import 'svga.dart';
import 'sheetfx.dart';

import 'me.dart' show fmt, toast, kWaveColor, RoomRewardPage, myRoles, roleTag;
import 'rtc.dart';
import 'social.dart' show showUserCard;
import 'state.dart';
import 'roomplus.dart';
import 'giftfly.dart' show GiftFly;
import 'roommenu.dart' show kEmoAnim;
import 'ui.dart';

const kWalls = [
  'bg_palace', 'bg_desert', 'bg_underwater', 'bg_galaxy2', 'room_moon2', 'bg_stage', 'bg_lantern',
  'bg_scroll', 'bg_silk', 'bg_goldglass', 'bg_smoke', 'bg_bluetex', 'bg_sketch1', 'bg_sketch2',
  'bg_sketch3', 'bg_sketch4', 'bg_sketch5', 'bg_parchment'
];
// our own glossy ball emojis (assets/emo_*.png), not keyboard emojis
const kEmojis = ['smile', 'lol', 'love', 'kiss', 'cool', 'shy', 'wow', 'tongue', 'star', 'party', 'fire', 'cry',
  'sad', 'angry', 'think', 'shh', 'thumb', 'clap', 'peace', 'ok', 'hearthands', 'heart', 'brokenheart', 'pinkheart', 'rose'];
Widget emoImg(String e, double size) => kEmoAnim.contains(e)
    ? Image.asset('assets/emo_$e.webp', width: size * 1.1, height: size * 1.1, gaplessPlayback: true,
        errorBuilder: (_, __, ___) => SizedBox(width: size, height: size))
    : e.startsWith('zip:')
    ? ZipAnim('assets/emo_${e.substring(4)}.zip', size: size * 1.25, fps: 10)
    : Image.asset('assets/emo_$e.png', width: size, height: size,
        errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));

/// What a minimized room keeps, so opening it again shows the same room.
class _Snap {
  List<String?> seats = [];
  List<int> hearts = [];
  Set<String> sup = {};
  Set<String> adm = {};
  List<String> chat = [];
  int? mySeat;
  bool muted = false;
  int wall = 0;
  int cup = 0;
  String notice = '';
}

final _snaps = <String, _Snap>{};

class AudioRoomPage extends StatefulWidget {
  final String title;
  final String owner;
  const AudioRoomPage({super.key, required this.title, required this.owner});
  @override
  State<AudioRoomPage> createState() => _AudioRoomPageState();
}

class _AudioRoomPageState extends State<AudioRoomPage> with TickerProviderStateMixin {
  late List<String?> seats;
  final hearts = List<int>.filled(10, 0);
  final emo = List<String?>.filled(10, null);
  final supervisors = <String>{}; // max 6 - can change mics, never unmute anyone
  final admins = <String>{}; // max 200
  bool protectedUser(String u) => u == widget.owner || u == 'ShutUp' || u == '143';
  final chat = <String>[];
  int? mySeat;
  bool muted = false; // stays muted when changing seat
  int wall = 0;
  int cup = 0;
  Gift? bigG;
  String? entryFx;
  String entryLabel = '';
  String bigTo = '';
  int bigCount = 1;
  int giftKey = 0;
  late final AnimationController giftAnim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  late final AnimationController pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  Timer? bots;
  bool minimizing = false;
  String get roomKey => '${widget.owner}|${widget.title}';
  final seatKeys = List.generate(10, (_) => GlobalKey());
  final stackKey = GlobalKey();
  Offset giftShow = Offset.zero;
  List<Offset> giftTargets = [];
  final slides = <Map<String, dynamic>>[]; // entry / exit slides waiting
  int slideKey = 0;

  bool get iOwn => widget.owner == Me.name;

  @override
  void initState() {
    super.initState();
    MiniRoom.now.value = null;
    seats = List<String?>.filled(10, null);
    final snap = _snaps.remove(roomKey);
    _snaps.clear(); // another room that was minimized is closed now
    if (snap != null) {
      for (var i = 0; i < 10 && i < snap.seats.length; i++) {
        seats[i] = snap.seats[i];
        hearts[i] = snap.hearts[i];
      }
      supervisors.addAll(snap.sup);
      admins.addAll(snap.adm);
      chat.addAll(snap.chat);
      mySeat = snap.mySeat;
      muted = snap.muted;
      wall = snap.wall;
      cup = snap.cup;
      if (snap.notice.isNotEmpty) notice = snap.notice;
      _voice();
    } else {
      seats[0] = widget.owner;
      for (var i = 1; i < 5; i++) {
        seats[i] = kNames[(i * 5 + widget.title.length) % kNames.length];
      }
      wall = widget.title.length % kWalls.length;
      chat.add('Official: rooms are checked 24 hours. Illegal, vulgar or violent content gets the room closed.');
      _voice();
      if (Me.car.isNotEmpty && Me.car != 'none') chat.add('${Me.name} arrived in style');
      entryFx = entrySheet(Me.car, Me.svipNow);
      if (entryFx != null) entryLabel = '${Me.name} arrived';
      final myLv = Me.isOwner ? 99 : levelOf(Me.wealth);
      chat.add('${Me.name} (Lv$myLv) entered the room');
      if (myLv >= 20) slides.add({'name': Me.name, 'lv': myLv, 'out': false});
    }
    var tick = 0;
    Timer.periodic(const Duration(seconds: 9), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      tick++;
      // visitors coming and going (slide only from level 20)
      final n = kNames[rnd.nextInt(kNames.length)];
      final lv = 3 + rnd.nextInt(95);
      final out = tick % 3 == 0;
      setState(() {
        chat.add('$n (Lv$lv) ${out ? 'left' : 'entered'} the room');
        if (lv >= 20) slides.add({'name': n, 'lv': lv, 'out': out});
      });
    });
    bots = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      setState(() {
        final i = 1 + rnd.nextInt(4);
        if (seats[i] != null && i != mySeat) emo[i] = kEmojis[rnd.nextInt(kEmojis.length)];
        if (rnd.nextBool()) chat.add('${kNames[rnd.nextInt(kNames.length)]}: ${['Hi all', 'Salam', 'Nice voice', 'haha', 'welcome'][rnd.nextInt(5)]}');
        if (chat.length > 60) chat.removeAt(0);
      });
      Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => emo.fillRange(0, 10, null));
      });
    });
  }

  Future<void> _voice() async {
    final err = await Rtc.joinVoice(Rtc.chan('room', '${widget.owner}${widget.title}'), onSeat: mySeat != null);
    if (!mounted) return;
    if (err != null) {
      setState(() => chat.add('Voice not connected: $err'));
    } else {
      setState(() => chat.add('Voice connected. Take a seat to talk.'));
    }
  }

  @override
  void dispose() {
    if (!minimizing) Rtc.leave();
    bots?.cancel();
    giftAnim.dispose();
    pulse.dispose();
    super.dispose();
  }

  void minimize() {
    _snaps[roomKey] = _Snap()
      ..seats = [...seats]
      ..hearts = [...hearts]
      ..sup = {...supervisors}
      ..adm = {...admins}
      ..chat = [...chat]
      ..mySeat = mySeat
      ..muted = muted
      ..wall = wall
      ..cup = cup
      ..notice = notice;
    minimizing = true;
    final t = widget.title, o = widget.owner;
    MiniRoom.now.value = MiniInfo(t, o, () => AudioRoomPage(title: t, owner: o));
    Navigator.pop(context);
  }

  void powerMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(30, 0, 30, 30),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _powerBtn(Icons.minimize_rounded, 'Minimize', const [Color(0xFF7B3CFF), Color(0xFF3A1C7A)], () {
              Navigator.pop(c);
              minimize();
            }),
            _powerBtn(Icons.power_settings_new_rounded, 'Exit', const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
              Navigator.pop(c);
              _snaps.remove(roomKey);
              Navigator.pop(context);
            }),
          ]),
        ),
      ),
    );
  }

  Widget _powerBtn(IconData ic, String t, List<Color> cols, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols),
              border: Border.all(color: Colors.white54, width: 1.5),
              boxShadow: [BoxShadow(color: cols.first.withValues(alpha: 0.6), blurRadius: 14)],
            ),
            child: Icon(ic, color: Colors.white, size: 34),
          ),
          const SizedBox(height: 8),
          Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: Colors.white)),
        ]),
      );

  Offset? _center(GlobalKey k) {
    final rb = k.currentContext?.findRenderObject() as RenderBox?;
    final sb = stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb == null || sb == null || !rb.attached) return null;
    return sb.globalToLocal(rb.localToGlobal(rb.size.center(Offset.zero)));
  }

  final locked = List<bool>.filled(10, false);
  String notice = 'Welcome! Be kind and respectful. Take a mic and say hi.';

  Future<void> editNotice() async {
    if (!iAdmin) return;
    final ctl = TextEditingController(text: notice);
    final t = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
              backgroundColor: kCard,
              title: const Text('Room announcement', style: TextStyle(fontSize: 16)),
              content: TextField(controller: ctl, maxLength: 120, maxLines: 3, style: const TextStyle(color: kText, fontSize: 14)),
              actions: [TextButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Save'))],
            ));
    if (t != null && t.trim().isNotEmpty) setState(() => notice = t.trim());
  }

  Widget chatLine(String t) {
    if (t.contains(' entered the room') || t.contains(' left the room') || t.contains(' took mic ')) {
      final k = t.indexOf(t.contains(' took mic ') ? ' took mic ' : (t.contains(' entered') ? ' entered' : ' left'));
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 24,
          height: 24,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white12),
          child: const Icon(Icons.campaign_rounded, size: 15, color: Color(0xFFFF8AC6)),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: t.substring(0, k), style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
            TextSpan(text: t.substring(k), style: const TextStyle(color: Colors.white70)),
          ]), style: const TextStyle(fontSize: 13)),
        ),
      ]);
    }
    final c = t.indexOf(': ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(12)),
      child: c > 0 && c < 24
          ? Text.rich(TextSpan(children: [
              TextSpan(text: '${t.substring(0, c)}: ', style: const TextStyle(color: Color(0xFF9FD8FF), fontWeight: FontWeight.w700)),
              TextSpan(text: t.substring(c + 2)),
            ]), style: const TextStyle(fontSize: 13))
          : Text(t, style: const TextStyle(fontSize: 13, color: Color(0xFFB9F0FF))),
    );
  }
  bool get iAdmin => iOwn || admins.contains(Me.name) || Me.isOwner;
  bool get iSup => iAdmin || supervisors.contains(Me.name);

  void takeSeat(int i) {
    if (locked[i] && !iAdmin) {
      toast(context, 'This mic is locked');
      return;
    }
    setState(() {
      // sitting down opens the mic; changing seat keeps your own mute.
      if (mySeat == null) muted = false;
      if (mySeat != null) seats[mySeat!] = null;
      seats[i] = Me.name;
      mySeat = i;
      Rtc.setSpeaker(true).then((_) => Rtc.mute(muted));
      chat.add('${Me.name} took mic ${i + 1}');
    });
  }

  PopupMenuItem<String> _mi(String v, String t, IconData ic) => PopupMenuItem<String>(
        value: v,
        height: 42,
        child: Row(children: [
          Text(t, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF222222))),
          const Spacer(),
          Icon(ic, size: 18, color: const Color(0xFF333333)),
        ]),
      );

  /// Small menu next to the seat (like the big apps), items by power: owner > admin > supervisor > user.
  Future<void> tapSeat(int i) async {
    final u = seats[i];
    final rb = seatKeys[i].currentContext?.findRenderObject() as RenderBox?;
    final ov = Overlay.of(context).context.findRenderObject() as RenderBox;
    final at = rb == null ? const Offset(100, 300) : rb.localToGlobal(rb.size.bottomCenter(Offset.zero), ancestor: ov);
    final items = <PopupMenuItem<String>>[];
    if (u == null) {
      if (!locked[i] || iAdmin) items.add(_mi('take', mySeat == null ? 'Take the Mic' : 'Move here', Icons.mic_external_on_rounded));
      if (iAdmin) items.add(_mi('lock', locked[i] ? 'Unlock' : 'Lock', locked[i] ? Icons.lock_open_rounded : Icons.lock_rounded));
      if (iAdmin) {
        final all = locked.every((x) => x);
        items.add(_mi('lockall', all ? 'Unlock all Mic' : 'Lock all Mic', all ? Icons.lock_open_rounded : Icons.lock_rounded));
      }
      if (iSup) items.add(_mi('invite', 'Invite', Icons.reply_rounded));
      if (items.isEmpty) {
        toast(context, 'This mic is locked');
        return;
      }
    } else if (u == Me.name) {
      items.add(_mi('leave', 'Leave the Mic', Icons.mic_off_rounded));
      items.add(_mi('gift', 'Send gift', Icons.card_giftcard_rounded));
      items.add(_mi('profile', 'Profile', Icons.contact_page_rounded));
    } else {
      items.add(_mi('gift', 'Send gift', Icons.card_giftcard_rounded));
      items.add(_mi('profile', 'Profile', Icons.contact_page_rounded));
      if (iSup && !protectedUser(u)) items.add(_mi('down', 'Remove from Mic', Icons.arrow_downward_rounded));
      if (iAdmin && !protectedUser(u)) items.add(_mi('lockkick', 'Remove & Lock', Icons.lock_rounded));
      if (iOwn || Me.isOwner) items.add(_mi('manage', 'Manage', Icons.admin_panel_settings_rounded));
    }
    final v = await showMenu<String>(
      context: context,
      color: Colors.white,
      elevation: 8,
      constraints: const BoxConstraints(minWidth: 190, maxWidth: 220),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      position: RelativeRect.fromLTRB(at.dx - 60, at.dy - 6, ov.size.width - at.dx - 60, 0),
      items: items,
    );
    if (v == null || !mounted) return;
    switch (v) {
      case 'take':
        takeSeat(i);
        break;
      case 'lock':
        setState(() {
          locked[i] = !locked[i];
          chat.add('Mic ${i + 1} ${locked[i] ? 'locked' : 'unlocked'}');
        });
        break;
      case 'lockall':
        setState(() {
          final all = locked.every((x) => x);
          for (var k = 0; k < 10; k++) {
            locked[k] = !all;
          }
          chat.add(all ? 'All mics unlocked' : 'All mics locked');
        });
        break;
      case 'invite':
        toast(context, 'Invite sent - room link copied');
        setState(() => chat.add('${Me.name} invited people to mic ${i + 1}'));
        break;
      case 'leave':
        setState(() {
          seats[i] = null;
          mySeat = null;
          Rtc.setSpeaker(false);
          chat.add('${Me.name} left the mic');
        });
        break;
      case 'gift':
        openGifts(i);
        break;
      case 'profile':
        showUserCard(context,
            u == Me.name
                ? {'name': Me.name, 'sid': Me.shownId, 'wl': levelOf(Me.wealth), 'cl': levelOf(Me.charm), 'vip': Me.vipNow, 'sv': Me.svipNow}
                : {'name': u, 'sid': '${70000 + (u.hashCode.abs() % 29999)}', 'wl': 3 + i, 'cl': 2 + i},
            onGift: () => openGifts(i));
        break;
      case 'down':
      case 'lockkick':
        setState(() {
          seats[i] = null;
          if (v == 'lockkick') locked[i] = true;
          chat.add('$u was moved off the mic');
        });
        break;
      case 'manage':
        _manage(i);
        break;
    }
  }

  void _manage(int i) {
    final u = seats[i];
    if (u == null) {
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 14),
          Avatar(u, size: 70, seed: i),
          const SizedBox(height: 6),
          Text(u, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          if (u == widget.owner) const Pill('Room owner', Color(0xFFB8862B)),
          if (supervisors.contains(u)) const Pill('Supervisor', Color(0xFF7B3CFF)),
          if (admins.contains(u)) const Pill('Admin', Color(0xFF1E88E5)),
          if (u == Me.name && myRoles().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(spacing: 6, alignment: WrapAlignment.center, children: [for (final r in myRoles()) roleTag(r)]),
            ),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            if (u != Me.name)
              FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(c);
                    openGifts(i);
                  },
                  icon: const Icon(Icons.card_giftcard_rounded),
                  label: const Text('Send gift')),
            if (u == Me.name)
              FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(c);
                    setState(() {
                      seats[i] = null;
                      mySeat = null;
                      Rtc.setSpeaker(false);
                      chat.add('${Me.name} left the mic');
                    });
                  },
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Leave mic')),
            if (iOwn && u != Me.name)
              OutlinedButton(
                  onPressed: () {
                    Navigator.pop(c);
                    setState(() {
                      if (supervisors.contains(u)) {
                        supervisors.remove(u);
                      } else if (supervisors.length >= 6 && !Me.isOwner) {
                        toast(context, 'Only 6 supervisors allowed - remove one first');
                        return;
                      } else {
                        supervisors.add(u);
                      }
                      chat.add('$u is ${supervisors.contains(u) ? 'now a supervisor' : 'no longer a supervisor'}');
                    });
                  },
                  child: Text(supervisors.contains(u) ? 'Remove supervisor' : 'Make supervisor (${supervisors.length}/6)')),
            if (iOwn && u != Me.name)
              OutlinedButton(
                  onPressed: () {
                    Navigator.pop(c);
                    setState(() {
                      if (admins.contains(u)) {
                        admins.remove(u);
                      } else if (admins.length >= 200 && !Me.isOwner) {
                        toast(context, 'Only 200 admins allowed - remove one first');
                        return;
                      } else {
                        admins.add(u);
                      }
                      chat.add('$u is ${admins.contains(u) ? 'now an admin' : 'no longer an admin'}');
                    });
                  },
                  child: Text(admins.contains(u) ? 'Remove admin' : 'Make admin (${admins.length}/200)')),
            if ((iOwn || supervisors.contains(Me.name)) && u != Me.name && !protectedUser(u))
              OutlinedButton(
                  onPressed: () {
                    Navigator.pop(c);
                    setState(() {
                      seats[i] = null;
                      chat.add('$u was moved off the mic');
                    });
                  },
                  child: const Text('Remove from mic')),
          ]),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  void openGifts([int? toSeat]) {
    var tab = 'Popular';
    var count = 1;
    var target = toSeat ?? seats.indexWhere((x) => x != null && x != Me.name);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF15121C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final list = kGifts.where((g) => g.tab == tab || (tab == 'Popular' && g.tab == 'Popular')).toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(
                height: 56,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  GestureDetector(
                    onTap: () => set(() => target = -2),
                    child: Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: [Color(0xFFFF4FA3), Color(0xFF7B3CFF)]),
                        border: Border.all(color: target == -2 ? kGold : Colors.transparent, width: 2),
                      ),
                      child: const Text('All\nmic',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, height: 1)),
                    ),
                  ),
                  for (var i = 0; i < seats.length; i++)
                    if (seats[i] != null && seats[i] != Me.name)
                      GestureDetector(
                        onTap: () => set(() => target = i),
                        child: Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: target == i ? kGold : Colors.transparent, width: 2)),
                          child: Avatar(seats[i]!, size: 44, ring: false, seed: i),
                        ),
                      ),
                ]),
              ),
              Row(children: [
                for (final t in const ['Popular', 'Luxury', 'Lucky', 'Couple', 'Relation'])
                  GestureDetector(
                    onTap: () => set(() => tab = t),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 14, 8),
                      child: Text(t,
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: tab == t ? 16 : 14,
                              color: tab == t ? kGold : kSub)),
                    ),
                  ),
              ]),
              SizedBox(
                height: 230,
                child: GridView.count(
                  crossAxisCount: 4,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.82,
                  children: [
                    for (final g in list)
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          final to = target == -2
                              ? [for (var k = 0; k < seats.length; k++) if (seats[k] != null && seats[k] != Me.name) k]
                              : (target >= 0 ? [target] : <int>[]);
                          if (to.isEmpty) {
                            toast(context, 'No one on the mic to send to');
                            return;
                          }
                          if ((g.tab == 'Couple' || g.tab == 'Relation') &&
                              (to.length != 1 || !Me.cps.containsKey(seats[to.first]))) {
                            toast(context, 'Relationship gifts are only for your CP partner');
                            return;
                          }
                          final cost = g.price * count * to.length;
                          if (!Me.spend(cost, what: 'Gift ${g.name} x$count')) {
                            toast(context, 'Not enough gold - open Wallet');
                            return;
                          }
                          Navigator.pop(c);
                          final sb = stackKey.currentContext?.findRenderObject() as RenderBox?;
                          setState(() {
                            for (final k in to) {
                              hearts[k] += g.price * count;
                            }
                            cup += cost;
                            if (iOwn) {
                              Me.weekCheck();
                              Me.roomGifts += cost;
                            }
                            bigG = g;
                            bigTo = to.length == 1 ? '${seats[to.first]}' : 'All mic';
                            bigCount = count;
                            giftKey++;
                            giftShow = sb == null ? const Offset(180, 300) : sb.size.center(Offset.zero);
                            giftTargets = [for (final k in to) _center(seatKeys[k])].whereType<Offset>().toList();
                            chat.add('${Me.name} sent ${g.name} x$count to $bigTo');
                          });
                        },
                        child: Container(
                          decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(14)),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            pic(g.path, 46),
                            Text(g.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            Text(fmt(g.price), style: const TextStyle(fontSize: 11, color: kGold)),
                          ]),
                        ),
                      ),
                  ],
                ),
              ),
              Row(children: [
                pic('assets/coin.png', 20),
                ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => Text(' ${fmt(Me.goldNow)}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
                const Spacer(),
                for (final n in const [1, 10, 99, 520])
                  GestureDetector(
                    onTap: () => set(() => count = n),
                    child: Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: count == n ? kGold : kCard2, borderRadius: BorderRadius.circular(14)),
                      child: Text('x$n',
                          style: TextStyle(color: count == n ? Colors.black : kText, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ]),
            ]),
          ),
        );
      }),
    );
  }

  static const _emoTabs = {
    'Moving': ['g_heart', 'g_star', 'g_crown', 'g_mic', 'g_fire', 'g_lips', 'g_laugh', 'g_diamond', 'g_music'],
    'Faces': ['smile', 'lol', 'love', 'kiss', 'cool', 'shy', 'wow', 'tongue', 'star', 'party', 'cry', 'sad', 'angry', 'think', 'shh'],
    'Love': ['heart', 'pinkheart', 'rose', 'hearthands', 'kiss', 'love'],
    'Hands': ['thumb', 'clap', 'peace', 'ok', 'hearthands', 'fire'],
    'Stickers': ['zip:bear_cool'],
  };

  void _showEmo(String e, bool all) {
    final on = all ? [for (var k = 0; k < seats.length; k++) if (seats[k] != null) k] : [mySeat!];
    setState(() {
      for (final k in on) {
        emo[k] = e;
      }
    });
    Timer(Duration(seconds: e.startsWith('zip:') ? 4 : 3), () {
      if (mounted) setState(() => emo.fillRange(0, 10, null));
    });
  }

  void openEmojis() {
    if (mySeat == null) {
      toast(context, 'Take a seat first');
      return;
    }
    var tab = 'Moving';
    var all = false;
    final canAll = iOwn || supervisors.contains(Me.name) || admins.contains(Me.name) || Me.isOwner;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xEE15121C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final list = _emoTabs[tab]!;
        return SizedBox(
          height: MediaQuery.of(c).size.height * 0.5,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
              child: Row(children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (final t in _emoTabs.keys)
                        GestureDetector(
                          onTap: () => set(() => tab = t),
                          child: Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              gradient: tab == t ? goldGrad : null,
                              color: tab == t ? null : kCard2,
                            ),
                            child: Text(t,
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, color: tab == t ? Colors.black : kText, fontSize: 13)),
                          ),
                        ),
                    ]),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    if (!canAll) {
                      toast(context, 'All Mic is for the room owner, admins and supervisors');
                      return;
                    }
                    set(() => all = !all);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: all ? const LinearGradient(colors: [Color(0xFFFF4FA3), Color(0xFF7B3CFF)]) : null,
                      border: Border.all(color: all ? Colors.white54 : Colors.white24),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(all ? Icons.check_circle_rounded : Icons.groups_rounded, size: 15, color: Colors.white),
                      const Text(' All Mic', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900)),
                    ]),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: GridView.count(
                crossAxisCount: 5,
                padding: const EdgeInsets.all(12),
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final e in list)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        if (e == 'zip:bear_cool') {
                          // paid animated sticker: 500 gold once, free for the owner
                          final own = Me.isOwner || (Me.bag['pack_bear'] ?? 0) > 0;
                          if (!own) {
                            if (!Me.spend(500, what: 'Cool Bear stickers')) {
                              Navigator.pop(c);
                              toast(context, 'Cool Bear costs 500 gold - open Wallet');
                              return;
                            }
                            Me.bag['pack_bear'] = 1;
                            Me.save();
                            toast(context, 'Cool Bear unlocked!');
                          }
                        }
                        Navigator.pop(c);
                        _showEmo(e, all);
                      },
                      child: e == 'zip:bear_cool'
                          ? Column(mainAxisSize: MainAxisSize.min, children: [
                              Image.asset('assets/emo_bear_cool.png', width: 50, height: 50),
                              Text(Me.isOwner || (Me.bag['pack_bear'] ?? 0) > 0 ? 'Bear' : '500',
                                  style: const TextStyle(fontSize: 10, color: kGold, fontWeight: FontWeight.w800)),
                            ])
                          : Center(child: emoImg(e, 50)),
                    ),
                ],
              ),
            ),
          ]),
        );
      }),
    );
  }

  Widget seatW(int i) {
    final u = seats[i];
    final me = i == mySeat;
    final speaking = u != null && !(me && muted);
    Widget face;
    if (u == null && i == 0) {
      face = Image.asset('assets/seatskin_t_gold_ring.png', width: 66, height: 66);
    } else if (u == null) {
      // empty seat = glass mic ball (or the seat style you bought)
      face = Me.seat.startsWith('seat_')
          ? Image.asset('assets/seatskin_${Me.seat.substring(5)}.png', width: 60, height: 60,
              errorBuilder: (_, __, ___) => GlassSeat(locked: locked[i]))
          : GlassSeat(locked: locked[i]);
    } else {
      face = Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        if (speaking)
          AnimatedBuilder(
            animation: pulse,
            builder: (_, __) => Container(
              width: 62 + pulse.value * 10,
              height: 62 + pulse.value * 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                    color: (me && Me.wave.isNotEmpty ? kWaveColor[Me.wave] ?? kGold : kGold)
                        .withValues(alpha: 0.7 - pulse.value * 0.5),
                    width: 3),
              ),
            ),
          ),
        if (i == 0) Image.asset('assets/seatskin_t_gold_ring.png', width: 72, height: 72),
        Avatar(u, size: i == 0 ? 44 : 54, seed: i),
        if (emo[i] != null) emoImg(emo[i]!, 52),
        if (me && muted)
          const Positioned(
              right: -2,
              bottom: -2,
              child: CircleAvatar(
                  radius: 10,
                  backgroundColor: Colors.black87,
                  child: Icon(Icons.mic_off_rounded, size: 13, color: Color(0xFFFF6B6B)))),
        if (supervisors.contains(u))
          const Positioned(top: -4, left: -4, child: Icon(Icons.shield_rounded, color: Color(0xFFA07BFF), size: 18)),
      ]);
    }
    return GestureDetector(
      onTap: () => tapSeat(i),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(key: seatKeys[i], width: 72, height: 72, child: Center(child: face)),
        Text(u ?? 'NO.${i + 1}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: u == null ? kSub : kText, fontWeight: FontWeight.w700)),
        if (u != null)
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.favorite_rounded, size: 10, color: Color(0xFFFF4D8D)),
              Text(' ${fmt(hearts[i])}', style: const TextStyle(fontSize: 10)),
            ]),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final online = seats.where((x) => x != null).length + 23;
    return Scaffold(
      body: Stack(key: stackKey, fit: StackFit.expand, children: [
        Image.asset('assets/${kWalls[wall]}.jpg', fit: BoxFit.cover),
        Container(color: Colors.black.withValues(alpha: 0.35)),
        SafeArea(
          child: Column(children: [
            // header: picture, name, ID, level | share, exit
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 4, 0),
              child: Row(children: [
                GestureDetector(
                    onTap: () => showUserCard(context, {
                          'name': widget.owner,
                          'sid': '${widget.title.hashCode.abs() % 90000 + 10000}',
                          'wl': 10,
                          'cl': 8
                        }),
                    child: Avatar(widget.owner, size: 40)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    Row(children: [
                      Text('ID ${widget.title.hashCode.abs() % 90000 + 10000}  ',
                          style: const TextStyle(color: kSub, fontSize: 11)),
                      const Pill('Lv.5', Color(0xFF7B3CFF)),
                    ]),
                  ]),
                ),
                IconButton(onPressed: () => toast(context, 'Room link copied'), icon: const Icon(Icons.share_rounded)),
                IconButton(onPressed: powerMenu, icon: const Icon(Icons.power_settings_new_rounded)),
              ]),
            ),
            // cup on the left, people on the right
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(children: [
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RoomRewardPage())),
                  child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    const Icon(Icons.emoji_events_rounded, color: kGold, size: 16),
                    Text(' ${fmt(cup)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ]),
                ),
                ),
                const Spacer(),
                for (var i = 0; i < 3; i++)
                  Padding(padding: const EdgeInsets.only(left: 2), child: Avatar(kNames[i + 3], size: 24, ring: false)),
                Container(
                  margin: const EdgeInsets.only(left: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(12)),
                  child: Text('$online', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Wrap(alignment: WrapAlignment.center, spacing: 2, runSpacing: 6, children: [
              for (var i = 0; i < seats.length; i++) SizedBox(width: 74, child: seatW(i)),
            ]),
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.fromLTRB(10, 8, 80, 4),
                itemCount: chat.length + 1,
                itemBuilder: (_, i) {
                  if (i == chat.length) {
                    // pinned room announcement (owner / admins can change it)
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: editNotice,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: const LinearGradient(colors: [Color(0xFF1E88E5), Color(0xFF26C6DA)]),
                          ),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.campaign_rounded, size: 18, color: Color(0xFFFFF59D)),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(notice,
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                            if (iAdmin) const Icon(Icons.edit_rounded, size: 13, color: Colors.white70),
                          ]),
                        ),
                      ),
                    );
                  }
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: chatLine(chat[chat.length - 1 - i]),
                    ),
                  );
                },
              ),
            ),
            // bottom bar
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () async {
                      final ctl = TextEditingController();
                      final t = await showDialog<String>(
                          context: context,
                          builder: (c) => AlertDialog(
                                backgroundColor: kCard,
                                content: TextField(controller: ctl, autofocus: true, style: const TextStyle(color: kText)),
                                actions: [TextButton(onPressed: () => Navigator.pop(c, ctl.text), child: const Text('Send'))],
                              ));
                      if (t != null && t.trim().isNotEmpty) setState(() => chat.add('${Me.name}: ${t.trim()}'));
                    },
                    child: Container(
                      height: 42,
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(22)),
                      child: const Text('Say something...', style: TextStyle(color: kSub)),
                    ),
                  ),
                ),
                _round(Icons.emoji_emotions_rounded, const Color(0xFFFFB300), openEmojis),
                if (mySeat != null)
                  GestureDetector(
                    onTap: () {
                      setState(() => muted = !muted);
                      Rtc.mute(muted);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Image.asset(muted ? 'assets/ic_mic_btn_off.png' : 'assets/ic_mic_btn.png',
                          width: 44, height: 44),
                    ),
                  ),
                _round(Icons.wallpaper_rounded, const Color(0xFF26A69A),
                    () => setState(() => wall = (wall + 1) % kWalls.length)),
                _round(Icons.card_giftcard_rounded, const Color(0xFFFF3D7F), () => openGifts()),
              ]),
            ),
          ]),
        ),
        if (entryFx != null)
          Positioned.fill(
            child: SheetFx(
                key: const ValueKey('entryfx'),
                name: entryFx!,
                label: entryLabel,
                onDone: () {
                  if (mounted) setState(() => entryFx = null);
                }),
          ),
        if (bigG != null)
          Positioned.fill(
            child: GiftFly(
              key: ValueKey('g$giftKey'),
              gift: bigG!,
              label: '${Me.name} → $bigTo  ${bigG!.name} x$bigCount',
              show: giftShow,
              targets: giftTargets,
              onDone: () {
                if (mounted) setState(() => bigG = null);
              },
            ),
          ),
        if (slides.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            top: MediaQuery.of(context).size.height * 0.52,
            child: LevelSlide(
              key: ValueKey('s$slideKey'),
              name: '${slides.first['name']}',
              level: slides.first['lv'] as int,
              leaving: slides.first['out'] == true,
              onDone: () {
                if (!mounted) return;
                setState(() {
                  if (slides.isNotEmpty) slides.removeAt(0);
                  slideKey++;
                });
              },
            ),
          ),
      ]),
    );
  }

  Widget _round(IconData ic, Color c, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(left: 6),
        child: GestureDetector(
          onTap: f,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c, boxShadow: [BoxShadow(color: c.withValues(alpha: 0.5), blurRadius: 8)]),
            child: Icon(ic, color: c == kGold ? Colors.black : Colors.white),
          ),
        ),
      );
}
