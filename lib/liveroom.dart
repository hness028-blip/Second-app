import 'dart:math' as math;
import 'flavor.dart';
import 'movdp.dart' show MoveDp;
import 'words.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import 'dart:convert';
// Real audio rooms: seats, chat, gifts and emojis shared live on every phone
// (Firestore), real voice on the mic (Agora).
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'vipentry.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cpfx.dart' show CpSeatArt, cpBetween, cpCoupleOn, cpLook, showCpCelebration;
import 'ownerplus.dart' show AppCfg;
import 'sheetfx.dart';

import 'cloud.dart';
import 'netfix.dart' show NetFix;
import 'pack.dart' show Pack;
import 'ledger.dart' show Ledger;
import 'homerooms.dart' show HomeRooms;
import 'fx.dart';
import 'flowfx.dart';
import 'bubbles.dart';
import 'giftfly.dart';
import 'winstrip.dart';
import 'invite.dart';
import 'roomthemes.dart';
import 'roomlock.dart';
import 'giftsound.dart';
import 'swirlshow.dart' show kTallGift, kWorldGifts;
import 'giftfilms.dart' show GiftFilms;
import 'worldgift.dart';
import 'picguard.dart' show pickChatPicture, pickChatPictureCrop, pictureIsClean;
import 'roomhub.dart';
import 'wheelgames.dart' show openWheel, wheelName, kWheelGames, kDragonTiger, kFootball, kGreedy, kLucky77, kLuxuryCar, kSpeedRacing, kSuper777;
import 'roomfx.dart';
import 'roommenu.dart';
import 'roommusic.dart';
import 'dm.dart' show PmBell;
import 'picclip.dart';
import 'updater.dart' show Updater;
import 'lucky.dart' show LuckyBurst;
import 'luckystream.dart' show LuckyStreamLayer, LuckyStreamLayerState, LuckyTo;
import 'cpreq.dart' show CpReq, CpLoveCard, CpLevelUp, cpTitle;
import 'cpflow.dart' show pickCpToEnd;
import 'cplevel.dart' show CpPts;
import 'cplist.dart' show cpOnLine;
import 'gifts100.dart' show luckyPct, luckyRoll;
import 'customgift.dart' show CustomGifts, CustomGiftGrid;
import 'roombar.dart';
import 'gamesbox.dart' show openAllGames, GamesTile, MusicTile, DragFloat;
import 'ownertools.dart' show Restrict;
import 'ownnow.dart' show OwnNow;
import 'ownplaces.dart' show OldRoom, tellAsked;
import 'chess.dart' show openChess;
import 'snake.dart' show openSnake;
import 'rocketbox.dart' show RocketFlight, drawRain, rocketLaunch, showBoxPrizes;
import 'roomvideo.dart' show RoomVideoScreen, pickRoomVideo;
import 'guard.dart' show Guard;
import 'chatrule.dart';
import 'roomplus.dart' show MiniRoom, MiniInfo, navKey;
import 'famcontrol.dart' show FamCut;
import 'svga.dart' show SvgaView, familyBadge;
import 'me.dart' show toast, HoleFrame, kFrameHole, kCards, CardPic, fmt, bestPulseFrame, kFrames;
import 'me.dart' as shop show kSeats;
import 'svga.dart' show ZipAnim, kFrameOver;
import 'rtc.dart';
import 'social.dart';
import 'broadcast.dart' show ownerAnnounce;
import 'owner.dart' show kStaffRoles;
import 'ownerpro.dart' show logMod, goldRain, BlockFinderPage, AllBlocksPage, RoomPowersPage, ReportsPage, ModLogPage, LiveDashboardPage;
import 'ownerhub.dart' show OwnerHubPage;
import 'search.dart' show SearchPage;
import 'swipereply.dart';
import 'salary.dart' show addMicMinute, flushMicTime;
import 'saver.dart' show Beat, Burst;
import 'seatsafe.dart';
import 'share.dart' show openShareSheet, kAppLink;
import 'roomhome.dart' show RoomPic, editRoom, RoomLvBadge, roomLevel, ShinyRoomName;
import 'state.dart';
import 'lvkeep.dart' show LvSeen;
import 'ui.dart';
import 'vibe.dart' show missionStep, LuckyBoxPage, VStore, myFamLevel, famThumb;
import 'ludo.dart' show openLudo;
import 'carrom.dart' show openCarrom;
import 'domino.dart' show openDomino;
import 'cards.dart' show openCards;
import 'lightloop.dart';

const kMicChatBubble = false; // typed text over a mic: off (owner's choice)
const kSeats = 30; // most seats a room can have (owner picks 10 / 15 / 20 / 25 / 30)
const kSeatChoices = [10, 15, 20, 25, 30];
// rooms I am in right now (so the join line is sent once, not again from the bubble)
final _inRooms = <String>{};
/// room pages open right now, newest last: only the newest one may say "I'm here" / beat a seat
/// (owner 21 Dec: an ID showed in the old room AND the new one - the old page under the new one kept beating)
final _roomStack = <String>[];

/// how often each room was opened: a late clean-up of an earlier visit must not touch the mic of this one
final _visits = <String, int>{};
DateTime _beatAt = DateTime(2020); // my last "still on the mic" mark
DateTime _beatOk = DateTime(2020); // the last one that the server really saved

/// App opened: what the phone had not sent before it was closed goes up only now, also an old "I sit here" - my ID then sat
/// in a room where I am not (owner 29 Dec: old IDs came and went). Taken off again, unless I am in a room by now.
Future<void> cleanLastRoom() async {
  try {
    await Future.delayed(const Duration(seconds: 12));
    bool out() => _inRooms.isEmpty && MiniRoom.roomId.isEmpty;
    final me = Cloud.user?.uid ?? '', id = (await SharedPreferences.getInstance()).getString('lastRoom') ?? '';
    if (me.isEmpty || id.isEmpty || !out()) return;
    await FirebaseFirestore.instance.waitForPendingWrites().timeout(const Duration(minutes: 2));
    if (!out()) return;
    final ref = roomsCol.doc(id);
    final q = await ref.collection('seats').where('uid', isEqualTo: me).get(const GetOptions(source: Source.server));
    for (final d in q.docs) {
      await freeSeat(d.reference, me, still: out);
    }
    if (out()) await ref.collection('here').doc(me).delete();
  } catch (_) {}
}

/// the pages of the rooms open right now (a private chat can lie on top of its room)
final _roomPages = <String, BuildContext>{};

/// Room [id] is open under this page: closes what lies over it. false = it is not open.
bool backToRoom(String id) {
  final c = _roomPages[id];
  if (c == null || !c.mounted || _roomStack.isEmpty || _roomStack.last != id) return false;
  final route = ModalRoute.of(c);
  if (route == null || !route.isActive) return false;
  Navigator.of(c).popUntil((r) => r == route || r.isFirst);
  return true;
}
/// a minimized room keeps its chat: when I entered + what was already there (cleared on a real exit)
final _keptChat = <String, (DateTime, Set<String>)>{};

CollectionReference<Map<String, dynamic>> get roomsCol => Cloud.db.collection('rooms');

/// kick still running for this person in this room? returns until (0 = forever) or null
int? kickedUntil(Map<String, dynamic> room, String? uid) {
  if (uid == null || uid.isEmpty) return null;
  final k = (room['kicks'] as Map?)?[uid];
  if (k is! num) return null;
  final u = k.toInt();
  if (u == 0 || u > DateTime.now().millisecondsSinceEpoch) return u;
  return null;
}

/// muted by the app owner himself: this person does not hear the room either. Until when (0 = until opened) or null
int? deafUntil(Map<String, dynamic> room, String? uid) {
  final m = (room['mutes'] as Map?)?[uid];
  if (m is! Map || m['deaf'] != true) return null;
  final u = ((m['until'] as num?) ?? 0).toInt();
  return u == 0 || u > DateTime.now().millisecondsSinceEpoch ? u : null;
}

String _dt(int ms) => DateTime.fromMillisecondsSinceEpoch(ms).toString().substring(0, 16);

String kickText(int until) =>
    until == 0 ? 'forever' : 'until ${DateTime.fromMillisecondsSinceEpoch(until).toString().substring(0, 16)}';

/// Makes my new room and opens it.
Future<void> createRoom(BuildContext context, String title) async {
  if (Cloud.user == null) {
    toast(context, 'Please log in first');
    return;
  }
  try {
    // one room per person: if I already have a room, open it instead of making another
    var mine = await roomsCol.where('ownerId', isEqualTo: Cloud.user!.uid).limit(1).get();
    // same person on a new login / phone: find the room by their ID too
    if (mine.docs.isEmpty && Me.shownId.isNotEmpty) {
      mine = await roomsCol.where('sid', isEqualTo: Me.shownId).limit(1).get();
    }
    if (mine.docs.isNotEmpty) {
      final d = mine.docs.first;
      // a closed room opens again; it stays the same room (same ID, admins, theme)
      await d.reference.update({'closed': false, 'ownerId': Cloud.user!.uid}).catchError((_) {});
      if (!context.mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: d.id)));
      return;
    }
    if (!context.mounted) return;
    // the user fills in the room first: name, about, country, seats, password
    final f = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => const _CreateRoomSheet(),
    );
    if (f == null || !context.mounted) return;
    final t = (f['title'] as String).isEmpty ? '${Me.name}\'s room' : Words.open(f['title'] as String, where: 'Room name');
    final doc = await roomsCol.add({
      'ownerId': Cloud.user!.uid,
      'name': Me.name,
      'pic': Me.pic,
      'title': t,
      'notice': Words.open((f['notice'] ?? '').toString(), where: 'Room notice'),
      'country': f['country'],
      'seats': f['seats'],
      'pin': f['pin'],
      'lockType': RegExp(r'^\d{4}$').hasMatch((f['pin'] ?? '').toString()) ? 'pin' : 'pass',
      'sid': Me.shownId,
      'roles': myPublic()['roles'],
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (!context.mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: doc.id)));
  } catch (e) {
    if (context.mounted) toast(context, 'Room not made: $e');
  }
}

/// Form for a new room: name, about, country, seats and an optional password.
class _CreateRoomSheet extends StatefulWidget {
  const _CreateRoomSheet();
  @override
  State<_CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<_CreateRoomSheet> {
  final name = TextEditingController(text: "${Me.name}'s room");
  final about = TextEditingController(text: 'Welcome everyone!');
  final pin = TextEditingController();
  String country = 'PK';
  int seats = 15;

  InputDecoration _dec(String h) => InputDecoration(
      labelText: h,
      filled: true,
      fillColor: kCard2,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none));

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Create your room', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          TextField(controller: name, maxLength: 30, decoration: _dec('Room name')),
          TextField(controller: about, maxLength: 120, maxLines: 2, decoration: _dec('About / notice')),
          const SizedBox(height: 4),
          const Text('Country', style: TextStyle(color: kSub, fontSize: 12)),
          Wrap(spacing: 6, children: [
            for (final c in const [['PK', 'Pakistan'], ['IN', 'India'], ['AE', 'UAE'], ['SA', 'Saudi'], ['CA', 'Canada'], ['GB', 'UK']])
              ChoiceChip(label: Text(c[1]), selected: country == c[0], onSelected: (_) => setState(() => country = c[0])),
          ]),
          const SizedBox(height: 6),
          const Text('Mic seats', style: TextStyle(color: kSub, fontSize: 12)),
          Wrap(spacing: 6, children: [
            for (final n in kSeatChoices)
              ChoiceChip(label: Text('$n'), selected: seats == n, onSelected: (_) => setState(() => seats = n)),
          ]),
          const SizedBox(height: 8),
          TextField(
              controller: pin,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: _dec('Room password (empty = open for all)')),
          const SizedBox(height: 6),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF3D7F), shape: const StadiumBorder(), padding: const EdgeInsets.all(14)),
            onPressed: () => Navigator.pop(context, {
              'title': name.text.trim(),
              'notice': about.text.trim(),
              'country': country,
              'seats': seats,
              'pin': pin.text.trim(),
            }),
            child: const Text('Create room', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ]),
      ),
    );
  }
}

/// Real rooms for the Rooms tab.
class RealRoomsList extends StatelessWidget {
  const RealRoomsList({super.key});

  @override
  Widget build(BuildContext context) {
    if (Cloud.user == null) return const SizedBox();
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: roomsCol.orderBy('createdAt', descending: true).limit(30).snapshots(),
      builder: (_, snap) {
        final docs = snap.data?.docs ?? const [];
        if (docs.isEmpty) return const SizedBox();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(Icons.circle, color: Color(0xFF2EE66B), size: 10),
              SizedBox(width: 6),
              Text('LIVE ROOMS', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
            ]),
          ),
          for (final d in docs) _card(context, d.id, d.data()),
          const SizedBox(height: 8),
        ]);
      },
    );
  }

  Widget _card(BuildContext context, String id, Map<String, dynamic> d) {
    final mine = d['ownerId'] == Cloud.user?.uid;
    return GestureDetector(
      onTap: () async {
        if (!await payJoinFee(context, id, d)) return;
        if (!context.mounted) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id)));
      },
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Glossy(
          colors: [Skin.s.grad.first, Skin.s.card],
          border: Skin.s.accent.withValues(alpha: 0.35),
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            PulseRing(on: true, size: 52, color: Skin.s.accent, child: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 52)),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text((d['title'] ?? 'Room').toString(),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 3),
                Text('by ${d['name'] ?? ''}   ID ${d['sid'] ?? ''}${mine ? '  (yours)' : ''}',
                    style: const TextStyle(color: kSub, fontSize: 12)),
              ]),
            ),
            const Pill('LIVE', Color(0xFFFF2D55)),
          ]),
        ),
      ),
    );
  }
}

class LiveRoomPage extends StatefulWidget {
  final String roomId;
  static String wantGame = ''; // game to open as soon as my room is loaded (Games > Game room)
  const LiveRoomPage({super.key, required this.roomId});
  @override
  State<LiveRoomPage> createState() => _LiveRoomPageState();
}

class _LiveRoomPageState extends State<LiveRoomPage> {
  DocumentReference<Map<String, dynamic>> get room => roomsCol.doc(widget.roomId);
  CollectionReference<Map<String, dynamic>> get seatsCol => room.collection('seats');
  CollectionReference<Map<String, dynamic>> get msgCol => room.collection('messages');

  Map<String, dynamic> info = {};
  final seats = List<Map<String, dynamic>?>.filled(kSeats, null);
  final msgs = <Map<String, dynamic>>[];
  final seen = <String>{};
  bool firstMsgs = true;
  // chat starts fresh each time I enter; coming back from Minimize keeps the same chat (same start)
  late final bool _restored = _inRooms.contains(widget.roomId) && _keptChat.containsKey(widget.roomId);
  late final DateTime _cameIn = _restored ? _keptChat[widget.roomId]!.$1 : DateTime.now().add(Guard.skew); // server time: a phone with a wrong clock saw old chat
  late final Set<String> _oldIds = _restored ? _keptChat[widget.roomId]!.$2 : <String>{};
  static StreamSubscription? _miniSeats; // minimized: taken off the mic = the phone's mic is let go
  static Timer? _miniOff;
  static final _bubbleSeat = <String, int?>{}; // my mic while the room is only the bubble
  static StreamSubscription? _miniWatch; // minimized: kicks and blocks still reach me
  static Timer? _miniHb; // heartbeat while the room is minimized
  String _chatTab = 'All'; // room chat shows All / Chat / Gifts
  final _hbSeen = <String, (int, DateTime)>{}; // seat heartbeat last seen changing (local clock) // messages that were already there when I came in
  final fx = <Widget>[];
  final banners = <Widget>[];
  int fxKey = 0;
  // back from the small bubble: the mic is exactly as I left it (owner 23 Dec: it came back unmuted)
  late bool muted = Rtc.channel == 'room_${widget.roomId}' ? Rtc.micMuted : true;
  final ctl = TextEditingController();
  bool typing = false;
  bool _kbSeen = false;
  late final FocusNode typeFocus = FocusNode()
    ..addListener(() {
      if (!typeFocus.hasFocus && typing && mounted) setState(() => typing = false); // keyboard closed
    });

  void _sendTyped() {
    final v = ctl.text.trim();
    if (v.isEmpty) return;
    if (Restrict.blocked(context, 'chat', 'room chat')) return;
    if (info['chatLock'] == true && !_boss) {
      toast(context, 'Chat is frozen in this room right now');
      return;
    }
    // @Name in the text -> that person gets told (highlighted line + small note)
    final ments = <String>[];
    for (final e in _mentioned.entries) {
      if (v.contains('@${e.key}')) ments.add(e.value);
    }
    _mentioned.clear();
    final rq = _replyTo;
    _replyTo = null;
    _say('text', Words.open(v, where: 'Room "${info['title'] ?? ''}" (Room ID ${info['sid'] ?? ''})'), {if (ments.isNotEmpty) 'mentions': ments, if (rq != null) 'rq': rq});
    ctl.clear();
  }

  /// names I tagged with @ while typing -> their shown IDs
  final _mentioned = <String, String>{};

  /// long-press a person (chat line or seat) = put @Name into the chat box
  /// the room owner's ID card (his newest name, DP, badges); my own room = my card
  Future<void> _ownerCard() async {
    final oid = (info['ownerId'] ?? '').toString();
    if (oid.isNotEmpty && oid == myUid) {
      showUserCard(context, myPublic());
      return;
    }
    var card = <String, dynamic>{'uid': oid, 'name': info['name'] ?? '', 'pic': info['pic'] ?? '', 'sid': info['sid'] ?? ''};
    try {
      final u = (await Cloud.db.collection('users').doc(oid).get()).data();
      if (u != null) {
        final isOwner = u['owner'] == true;
        card['sid'] = isOwner ? '143' : ((u['prettyId'] ?? '').toString().isNotEmpty ? u['prettyId'] : (u['shortId'] ?? card['sid'])).toString();
        final own = (u['oname'] ?? '').toString();
        card['name'] = isOwner && own.isNotEmpty ? own : (u['name'] ?? card['name']);
      }
      card = await freshPublic(card);
    } catch (_) {}
    if (mounted) showUserCard(context, card);
  }

  /// owner / admin: pick someone in the room (not on a mic) and invite them to this mic - they get a line
  /// in the chat that mentions them and a private message
  void _inviteToMic(int i) {
    final onMic = seats.where((x) => x != null && x['uid'] != null).map((x) => x!['uid'].toString()).toSet();
    final list = members.where((m) => !onMic.contains((m['uid'] ?? '').toString()) && (m['uid'] ?? '') != myUid).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: list.isEmpty
            ? const Padding(padding: EdgeInsets.all(24), child: Text('Nobody in the room to invite right now', style: TextStyle(color: kSub)))
            : ListView(shrinkWrap: true, children: [
                Padding(padding: const EdgeInsets.all(12), child: Text('Invite to mic NO.${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                for (final m in list)
                  ListTile(
                    leading: Avatar((m['name'] ?? '?').toString(), pic: (m['pic'] ?? '').toString(), size: 38, ring: false),
                    title: Text((m['name'] ?? '').toString()),
                    subtitle: Text('ID ${m['sid'] ?? ''}', style: const TextStyle(color: kSub, fontSize: 12)),
                    trailing: const Icon(Icons.mic_rounded, color: kGold),
                    onTap: () {
                      Navigator.pop(c);
                      final n = (m['name'] ?? '').toString();
                      _say('text', '@$n please come to mic NO.${i + 1}', {'mentions': [(m['sid'] ?? '').toString()]});
                      toast(context, '$n invited to mic NO.${i + 1}');
                    },
                  ),
              ]),
      ),
    );
  }

  /// app owner takes this room: owner = my account, room ID = my ID (143), my name + DP on it
  /// app owner: delete this room for ever. The room goes first (everyone inside is sent out at once),
  /// then its mics, people list and chat are cleaned up in fast batches.
  Future<void> _deleteRoom() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Delete this room for ever?'),
        content: Text('${info['title'] ?? 'Room'} (ID ${info['sid'] ?? widget.roomId}) - everyone inside is sent out.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Delete', style: TextStyle(color: Colors.redAccent))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await room.delete().timeout(const Duration(seconds: 15));
    } catch (e) {
      if (mounted) toast(context, 'Room NOT deleted: $e');
      return;
    }
    for (final col in ['seats', 'here', 'messages']) {
      unawaited(() async {
        for (var round = 0; round < 10; round++) {
          final q = await room.collection(col).limit(400).get();
          if (q.docs.isEmpty) return;
          final b = Cloud.db.batch();
          for (final d in q.docs) {
            b.delete(d.reference);
          }
          await b.commit();
          if (q.docs.length < 400) return;
        }
      }().catchError((_) {}));
    }
    if (mounted) toast(context, 'Room deleted');
  }

  Future<void> _takeRoom() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Make me the owner of this room?'),
        content: Text('Room ID becomes ${Me.shownId} and your name + picture show on it.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await room.update({
        'ownerId': myUid,
        'name': Me.name,
        'pic': Me.pic,
        if (info['prettySid'] != true) 'sid': Me.shownId,
        'ownerVip': Me.vipNow, 'ownerSvip': Me.svipNow, 'ownerWl': levelOf(Me.wealth),
      });
      if (mounted) toast(context, 'This room is yours now - Room ID ${Me.shownId}');
    } catch (e) {
      if (mounted) toast(context, 'Not done: $e');
    }
  }

  /// a deleted room message is gone for everybody at once; only the app owner still sees it, marked "Deleted"
  /// (owner 25 Dec; room chat is public. It lies in rooms/<id>/deleted, so older apps do not show it either.)
  Future<void> _delMsg(String id) async {
    setState(() => msgs.removeWhere((x) => x['_id'] == id));
    try {
      final d = (await msgCol.doc(id).get()).data();
      if (d == null) return;
      final w = Cloud.db.batch();
      w.set(room.collection('deleted').doc(id), {...d, 'delBy': Me.name, 'delSid': Me.shownId, 'delAt': FieldValue.serverTimestamp()});
      w.delete(msgCol.doc(id));
      await w.commit().timeout(const Duration(seconds: 12));
    } catch (e) {
      if (mounted) toast(context, 'Not deleted: $e');
    }
  }

  List<Map<String, dynamic>> _gone = [];

  /// the owner's chat list: the deleted lines stand where they were
  void _putGone(List<Map<String, dynamic>> newestFirst) {
    if (!Me.isOwner || _gone.isEmpty || newestFirst.isEmpty) return;
    int ms(Map<String, dynamic> m) => m['at'] is Timestamp ? (m['at'] as Timestamp).millisecondsSinceEpoch : 1 << 60;
    final oldest = ms(newestFirst.last);
    newestFirst.removeWhere((m) => m['_del'] != null);
    newestFirst.addAll(_gone.where((m) => ms(m) >= oldest));
    newestFirst.sort((a, b) => ms(b).compareTo(ms(a)));
  }

  /// owner / room boss: mention or delete a chat line (deleted for everyone)
  void _msgMenu(Map<String, dynamic> m) {
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // copy any message (owner 20 Dec: messages could not be copied anywhere)
          if (m['type'] == 'image' && (m['img'] ?? '').toString().isNotEmpty)
            ListTile(leading: const Icon(Icons.copy_rounded, color: kGold), title: const Text('Copy picture'), onTap: () async {
              Navigator.pop(c);
              final all = await PicClip.copy(m['img'].toString());
              if (mounted) toast(context, all ? 'Picture copied - paste it anywhere' : 'Picture copied - paste it in any chat here');
            })
          else if ((m['text'] ?? '').toString().isNotEmpty)
            ListTile(leading: const Icon(Icons.copy_rounded, color: kGold), title: const Text('Copy'), onTap: () {
              Navigator.pop(c);
              Clipboard.setData(ClipboardData(text: (m['text'] ?? '').toString()));
              toast(context, 'Message copied');
            }),
          if ((m['sid'] ?? '').toString().isNotEmpty && (m['sid'] ?? '').toString() != Me.shownId)
            ListTile(leading: const Icon(Icons.reply_rounded, color: kGold), title: const Text('Reply'), onTap: () {
              Navigator.pop(c);
              setState(() => _reply(m));
            }),
          ListTile(leading: const Icon(Icons.alternate_email_rounded, color: kGold), title: const Text('Mention'), onTap: () {
            Navigator.pop(c);
            _mention(m);
          }),
          if (!Me.isOwner && _controlsOf(m).isNotEmpty)
            ListTile(leading: const Icon(Icons.admin_panel_settings_rounded, color: kGold), title: const Text('Room controls'), onTap: () {
              Navigator.pop(c);
              _roomControls(m);
            }),
          if (m['_del'] == null && (Me.isOwner || _boss || (m['uid'] == myUid && m['type'] != 'join' && m['type'] != 'gift')))
          ListTile(
            leading: const Icon(Icons.delete_forever_rounded, color: Color(0xFFFF6B6B)),
            title: const Text('Delete message (for everyone)'),
            onTap: () {
              Navigator.pop(c);
              final id = (m['_id'] ?? '').toString();
              if (id.isNotEmpty) _delMsg(id);
            },
          ),
        ]),
      ),
    );
  }

  /// the message I'm answering (swipe a chat line left or right): shown above the box and sent with my text
  Map<String, String>? _replyTo;
  void _reply(Map<String, dynamic> m) {
    if ((m['sid'] ?? '').toString() == Me.shownId) return;
    final t = (m['text'] ?? '').toString();
    _replyTo = {'name': (m['name'] ?? '').toString(), 'text': t.length > 80 ? '${t.substring(0, 80)}...' : t};
    _mention(m);
  }

  void _mention(Map<String, dynamic> m) {
    final n = (m['name'] ?? '').toString().trim();
    final sid = (m['sid'] ?? '').toString();
    if (n.isEmpty || sid.isEmpty || sid == Me.shownId) return;
    _mentioned[n] = sid;
    final t = ctl.text;
    ctl.text = '${t.isEmpty || t.endsWith(' ') ? t : '$t '}@$n ';
    ctl.selection = TextSelection.collapsed(offset: ctl.text.length);
    setState(() => typing = true);
    typeFocus.requestFocus();
  }

  final subs = <StreamSubscription>[];
  Timer? _hb; // 'I am still here' on my seat every 30 s
  String voiceNote = 'Connecting voice...';
  final overlayKey = GlobalKey();
  bool _cpLive = false;
  final seatKeys = List.generate(kSeats, (_) => GlobalKey());
  final flyFx = <Widget>[];
  final luckyFx = <Widget>[]; // big count number / gift wall / win bar (lucky + normal gifts)
  bool minimizing = false; // minimized: stay on the mic, room keeps running
  late bool roomSound = Rtc.channel == 'room_${widget.roomId}' ? Rtc.soundOn : true; // Menu > Sound (hear the room)
  String videoId = ''; // video playing over the seats (YouTube)
  // BOOST / combo: same gift again to the same people
  Gift? comboGift;
  List<Map<String, dynamic>> comboTo = [];
  int comboCount = 1, comboN = 0, comboTick = 0;

  String get myUid => Cloud.user?.uid ?? '';
  /// the CP design between mic i - 1 and mic i, where the two mics meet; all but Love look as if they lay behind the two pictures
  Widget? _cpLeftOf(int i, double sz, double colW) {
    final cp = cpBetween(seats, i - 1, nSeats, myUid);
    if (cp == null) return null;
    final u1 = (cp.$2['uid'] ?? '').toString(), u2 = (cp.$3['uid'] ?? '').toString();
    final lv = CpPts.level(u1, u2, cp.$1);
    if (lv < 1) return null; // owner 2 Jan: a CP is seen from level 1 on
    return Transform.translate(
      key: ValueKey('cp${cp.$1}'),
      offset: Offset(-colW / 2, 0),
      child: CpSeatArt(type: cp.$1, level: lv, seat: sz, col: colW, couple: cpCoupleOn(cp.$2, cp.$3),
          faceL: seatFace((cp.$2['fr'] ?? '').toString(), sz), faceR: seatFace((cp.$3['fr'] ?? '').toString(), sz)),
    );
  }

  int get nSeats {
    final n = (info['seats'] is int) ? info['seats'] as int : 10;
    return kSeatChoices.contains(n) ? n : 10;
  }

  /// Seat count picker (owner): 10 / 15 / 20 / 25 / 30 with a small preview of each layout.
  Future<void> _pickSeats() async {
    final next = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF17121F),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Mic seats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              for (final n in kSeatChoices)
                GestureDetector(
                  onTap: () => Navigator.pop(c, n),
                  child: Container(
                    width: 100,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: Colors.white.withValues(alpha: 0.06),
                      border: Border.all(
                          color: n == nSeats ? const Color(0xFFFFD45E) : Colors.white24, width: n == nSeats ? 2 : 1),
                    ),
                    child: Column(children: [
                      Wrap(spacing: 3, runSpacing: 3, alignment: WrapAlignment.center, children: [
                        for (var k = 0; k < n; k++)
                          Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: k == 0 ? const Color(0xFFFFD45E) : Colors.white38)),
                      ]),
                      const SizedBox(height: 6),
                      Text('$n seats',
                          style: TextStyle(
                              fontWeight: FontWeight.w900,
                              color: n == nSeats ? const Color(0xFFFFD45E) : kText)),
                    ]),
                  ),
                ),
            ]),
          ]),
        ),
      ),
    );
    if (next == null || !mounted) return;
    final cur = nSeats;
    if (next == cur) return;
    if (next < cur) {
      for (var i = next; i < cur; i++) {
        if (seats[i]?['uid'] != null) {
          toast(context, 'Seat ${i + 1} has someone on it - free it first');
          return;
        }
      }
    }
    try {
      await room.update({'seats': next});
      _say('text', 'room now has $next seats');
    } catch (e) {
      toast(context, 'Could not change seats: $e');
    }
  }
  // the room owner - and the app owner (ID 143) has every power in every room
  bool get iOwn => (info['ownerId'] == myUid && myUid.isNotEmpty) || Me.isOwner;
  int? get mySeat {
    final k = _mySeatIdx;
    if (k != null && k < kSeats && seats[k]?['uid'] == myUid) return k;
    for (var i = 0; i < kSeats; i++) {
      if (seats[i]?['uid'] == myUid) return i;
    }
    return null;
  }

  /// Room data that keeps coming: when the connection to the server breaks, it starts again by itself
  /// (before, it stopped for good: empty room, "?" picture, kicks that never arrived).
  void _live<T>(Stream<T> Function() make, void Function(T) on) {
    if (!mounted) return;
    late final StreamSubscription<T> sub;
    sub = make().listen(on, onError: (_) {
      sub.cancel();
      subs.remove(sub);
      Future.delayed(const Duration(seconds: 4), () => _live(make, on));
    });
    subs.add(sub);
  }

  void _openWanted(String game, int tries) {
    Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted || _left || tries <= 0) return;
        if (info.isEmpty) {
          _openWanted(game, tries - 1);
          return;
        }
        if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
        switch (game) {
          case 'Ludo':
            openLudo(context, room, roomOwner: iOwn);
          case 'Carrom':
            openCarrom(context, room, roomOwner: iOwn);
          case 'Chess':
            openChess(context, room, roomOwner: iOwn);
          case 'Domino':
            openDomino(context, room, roomOwner: iOwn);
          case 'Cards':
            openCards(context, room, roomOwner: iOwn);
        }
      });
  }

  /// the mics as the server has them: over the Firebase line, or (while that one is silent) the ordinary web way.
  /// [live] = the line works: only then may anything be tidied up on the server
  void _showSeats(Map<String, Map<String, dynamic>> docs, bool live) {
    _seatsIn = true;
    _roomIn();
    setState(() {
      for (var i = 0; i < kSeats; i++) {
        seats[i] = null;
      }
      ghosts.clear();
      for (final d in docs.entries) {
        final i = int.tryParse(d.key);
        if (i != null && i >= 0 && i < kSeats) {
          final v = d.value;
          final hb = v['hb'];
          // a seat is "gone" only when its heartbeat has NOT changed for 2 minutes, measured on THIS phone's
          // own clock (phones with a wrong clock used to wipe people who were still sitting)
          var stale = false;
          if (v['uid'] != null && v['uid'] != myUid) {
            final key = '$i|${v['uid']}';
            final mark = hb is Timestamp ? hb.millisecondsSinceEpoch : -1;
            final prev = _hbSeen[key];
            final now = DateTime.now();
            _sawTime(hb);
            if (prev == null || prev.$1 != mark) {
              _hbSeen[key] = (mark, now);
              stale = _longGone(mark);
            } else {
              stale = now.difference(prev.$2).inSeconds > 300 || _longGone(mark); // 5 missed beats (150 hid people whose phone was slow / in the background) // phones on a mic (also minimized / in the background) beat every 60 s; 2.5 min of silence = that phone is gone (app closed / killed), so its ID is cleared from the mic and the members
            }
          }
          // a leftover copy of MY ID on a mic I am not sitting on now (an old session, or one made while
          // Hidden mode was on): it made my own room look full of empty mics I could not sit on
          final hbMs = hb is Timestamp ? hb.millisecondsSinceEpoch : DateTime.now().millisecondsSinceEpoch;
          final leftover = v['uid'] == myUid && _mySeatIdx != i &&
              ((v['ghost'] == true && !Me.hidden) || (_mySeatIdx == null && DateTime.now().millisecondsSinceEpoch - hbMs > 180000));
          // kicked / blacklisted IDs never stay on a mic (owner 21 Dec: kicked ID still showed on the mic)
          final gone = v['uid'] != null && v['uid'] != myUid && (v['sid'] ?? '').toString() != '143' &&
              (kickedUntil(info, v['uid'].toString()) != null || ((info['black'] as List?) ?? const []).contains(v['uid']));
          if (stale) _dropDead(i, v['uid'].toString()); // asks the server first; until then the ID stays on the mic
          if (_leaving && v['uid'] == myUid) {
            seats[i] = seatRest(v);
          } else if (leftover || gone) {
            if (live) unawaited(freeSeat(seatsCol.doc(d.key), v['uid'].toString(), tries: 1));
          } else if (v['ghost'] == true && v['uid'] != myUid) {
            // the owner in hidden mode: his seat looks empty to everyone else (or locked, when somebody locks it)
            ghosts.add(i);
            if (v['locked'] == true) seats[i] = {'locked': true};
          } else if (v['uid'] == null && v['locked'] == true && ((v['lockUntil'] as num?) ?? 0) > 0 &&
              ((v['lockUntil'] as num?) ?? 0) < DateTime.now().millisecondsSinceEpoch) {
            if (live) unawaited(_emptySeat(i, const {}, quiet: true)); // a timed mic lock ran out: the mic opens by itself
          } else {
            seats[i] = v;
          }
        }
      }
      // room owner / admin locked my mic: force it off, my own button can't open it
      // my mic is locked by a boss: on my seat, or a timed / permanent room mute that follows me to any seat
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final rm = ((info['mutes'] as Map?) ?? const {})[myUid];
      final roomMuted = rm is Map && (((rm['until'] as num?) ?? 0) == 0 || ((rm['until'] as num?) ?? 0) > nowMs);
      final lk = !Me.isOwner && (roomMuted || Restrict.on('voice') || seats.any((x) => x != null && x['uid'] == myUid && x['lockMute'] == true &&
          (((x['muteUntil'] as num?) ?? 0) == 0 || ((x['muteUntil'] as num?) ?? 0) > nowMs)));
      if (lk && !_lockMuted) {
        _lockMuted = true;
        muted = true;
        Rtc.mute(true);
      } else if (!lk && _lockMuted) {
        _lockMuted = false; // unlocked: still muted, I tap the mic myself to talk
      }
      // one person = one mic, also while a mic change is on its way (owner 2 Jan): see SeatKeeper
      final extra = _me.settle(seats, myUid);
      if (live) extra.forEach(_freeCopy);
    });
    if (live) _noDoubles();
  }

  // ---- what is in the room, as fast as the net allows (owner 2 Jan: the room stood empty first, "1" person, the IDs came
  // much later). The Firebase line is asked at once as always; does it not answer in a moment, the same is read the
  // ordinary web way, again and again until the line is there. Big pictures wait meanwhile (Pack.first).
  bool _seatsIn = false, _hereIn = false; // the server has said who sits here / who is here
  VoidCallback? _packGo;
  void _roomIn() {
    if (!_seatsIn || !_hereIn) return;
    _packGo?.call();
    _packGo = null;
  }

  void _fastLook([int n = 0]) {
    Future.delayed(Duration(milliseconds: n == 0 ? 1200 : 5000), () async {
      if (!mounted || _left || (_seatNews.live && _hereNews.live)) return;
      await _webLook();
      if (n < 60) _fastLook(n + 1);
    });
  }

  Future<void> _webLook() async {
    await Future.wait([
      if (!_seatNews.live)
        NetFix.list('rooms/${widget.roomId}/seats').then((m) {
          if (m == null || !mounted || _left || _seatNews.live || _moving) return;
          _sawTime(_webTime);
          _showSeats(m, false);
        }),
      if (!_hereNews.live)
        NetFix.list('rooms/${widget.roomId}/here').then((m) {
          if (m == null || !mounted || _left || _hereNews.live) return;
          _sawTime(_webTime);
          _showHere(m);
        }),
    ]);
  }

  Timestamp? get _webTime => NetFix.serverTime == null ? null : Timestamp.fromDate(NetFix.serverTime!);

  final _hereNews = SeatNews();
  void _showHere(Map<String, Map<String, dynamic>> docs) {
    _hereIn = true;
    _roomIn();
    _hereDocs = docs;
    for (final v in docs.values) {
      _sawTime(v['at']);
    }
    _rebuildMembers();
  }

  /// somebody else stands on two mics at the server (an older app, a cut line): the old one looks empty, but nobody can sit
  /// there. Seen for 20 seconds = the old copy is taken off, asked at the server first (freeExtra). One phone is enough:
  /// whoever comes second finds nothing to do.
  final _twoSince = <String, DateTime>{};
  void _noDoubles() {
    final now = DateTime.now();
    final keys = {for (final (i, k, u) in _me.doubles) '$i|$k|$u'};
    _twoSince.removeWhere((k, _) => !keys.contains(k));
    for (final (i, k, u) in _me.doubles) {
      final key = '$i|$k|$u';
      if (_twoSince.containsKey(key)) continue;
      _twoSince[key] = now;
      Future.delayed(Duration(seconds: 20 + Random().nextInt(20)), () {
        if (!mounted || _left || !_twoSince.containsKey(key) || !_seatNews.live) return;
        freeExtra(seatsCol.doc('$i'), seatsCol.doc('$k'), u);
      });
    }
  }

  /// the room is still empty after some seconds: ask the server directly until it answers
  bool _served = false; // the server itself has answered for this room
  void _roomRetry([int n = 0]) {
    Future.delayed(Duration(seconds: n == 0 ? 3 : 6), () async {
      if (!mounted || _left || _served) return;
      if (n == 0 && info.isEmpty) toast(context, 'Room is loading - slow internet...');
      // a room that did not change since last time gives no second answer: then the line is fine. Opening it anew again and
      // again cut it for minutes, and "I left" never reached the server (owner 27 Dec: IDs stayed in the room)
      final asked = info.isNotEmpty;
      if (asked && await NetFix.alive(room)) {
        _served = true; // the seats and the people have their own look (_fastLook)
        return;
      }
      if (!mounted || _left) return;
      // the ordinary web way, while the other line hangs
      final r = await NetFix.doc('rooms/${widget.roomId}');
      if (!mounted || _left || _served) return;
      if (r != null && r.isNotEmpty) {
        final black = ((r['black'] as List?) ?? const []).contains(myUid) || kickedUntil(r, myUid) != null || r['ownerLock'] == true;
        if (black && !Me.isOwner) {
          toast(context, 'You cannot enter this room now');
          _exit();
          return;
        }
        setState(() {
          info = LvSeen.room(widget.roomId, r);
          _dropCleared();
        });
        _hearCheck();
      }
      if (n > 0 || asked) unawaited(NetFix.renew()); // not after 3 seconds: a slow line that is just answering was cut
      if (info.isNotEmpty) {
        if (n < 20) _roomRetry(n + 1);
        return;
      }
      try {
        final s = await room.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
        if (mounted && info.isEmpty && s.data() != null) {
          setState(() {
            info = LvSeen.room(widget.roomId, s.data()!);
            _dropCleared();
          });
          _hearCheck();
        }
      } catch (e) {
        // say WHY the room stays empty (login refused / no answer), so it can be told apart from a kick
        final why = e is FirebaseException ? e.code : (e is TimeoutException ? 'no answer from server' : 'connection');
        if (mounted && info.isEmpty && n % 3 == 0) toast(context, 'Room not loaded: $why');
      }
      if (n < 20) _roomRetry(n + 1);
    });
  }

  @override
  void initState() {
    super.initState();
    // the room list already holds name, picture, admins ... of this room: show it at once, never "?" (owner 26 Dec)
    if (info.isEmpty) info = Map.of(HomeRooms.known(widget.roomId) ?? const {});
    _visits.update(widget.roomId, (n) => n + 1, ifAbsent: () => 1);
    Pack.rooms++;
    _packGo = Pack.first();
    HomeRooms.hold(true); // the list of all rooms does not load anything while I sit in a room
    ChatRule.enter(widget.roomId, _cameIn); // fix the chat start now (before this room is marked as entered)
    ChatRule.note(widget.roomId, info['chatClear']);
    Updater.inRoom = widget.roomId; // after an update the app brings me back into this room
    cardMentionHook = (d) => _mention(d); // user card > Mention puts @Name in this room's chat box
    GiftSound.on = roomSound;
    RoomFx.setRoom(info['fx']); // what the room itself has switched off
    WorldGifts.toStrip = (d) {
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return false;
      if ((d['roomId'] ?? '').toString() == widget.roomId) return true; // this room's own gift is already in the strip
      if (!RoomFx.on('fWorld')) return true;
      final to = (d['to'] ?? '').toString();
      _winKey.currentState?.add(WinItem(
        name: (d['from'] ?? '').toString(),
        pic: (d['fromPic'] ?? '').toString(),
        gift: giftByName((d['gift'] ?? '').toString()),
        count: ii(d['count'], 1),
        note: 'sent ${d['gift'] ?? ''} x${d['count'] ?? 1}${to.isEmpty ? '' : ' to $to'}',
      ));
      return true;
    };
    addRecentRoom(widget.roomId); // Home > My > Recently
    room.get().then((d) {
      _keepRoomLevel(d.data());
      if (d.data() != null && (Me.isOwner || d.data()!['ownerId'] == myUid)) HomeRooms.slimRoom(room, d.data()!); // old member pictures out
      if (d.data()?['ownerId'] == myUid && myUid.isNotEmpty) {
        room.update({
          'ownerVip': Me.vipNow, 'ownerSvip': Me.svipNow, 'ownerWl': levelOf(Me.wealth), // room name shine
          // the room ID is the owner's own ID (143 for the owner) - unless a special room ID was bought
          if (d.data()?['prettySid'] != true && (d.data()?['sid'] ?? '').toString() != Me.shownId) 'sid': Me.shownId,
          'name': Me.name, if (Me.pic.isNotEmpty) 'pic': Me.pic, // owner's newest name + DP on the room
          // owner's family under the room name - only if he switched it on (Family page)
          'ownerFam': Me.opts['famOnRoom'] == true ? FamCut.shown(Me.family) : '', 'ownerFlv': myFamLevel(),
        }).catchError((_) {});
        // a heavy (moving) room picture was downloaded again by everybody with every gift: made light once
        final rp = (d.data()?['rpic'] ?? '').toString();
        if (rp.length > 30000) {
          MoveDp.light(rp, px: 220).then((v) {
            if (v.isNotEmpty && v.length < rp.length) room.update({'rpic': v}).catchError((_) {});
          });
        }
      }
    }).catchError((_) {});
    _live(() => room.snapshots(), (s) {
      if (!mounted || _left) return;
      if (!s.metadata.isFromCache) _served = true;
      if (!s.exists) {
        if (s.metadata.isFromCache) return; // no answer from the server yet - that is not a closed room
        toast(context, 'This room was closed');
        _exit();
        return;
      }
      // the app owner locked this room: everyone else has to leave
      if ((s.data() ?? {})['ownerLock'] == true && !Me.isOwner) {
        toast(context, 'The app owner closed this room');
        _exit();
        return;
      }
      // the app owner sent everyone out of this room (after I came in)
      final ka = (s.data() ?? {})['kickAll'];
      if (ka is Timestamp && ka.toDate().isAfter(_cameIn) && !Me.isOwner) {
        toast(context, 'The app owner cleared this room');
        _exit();
        return;
      }
      final tm = (s.data() ?? {})['topMsg'];
      if (tm is Map && tm['at'] is Timestamp && tm['at'] != (info['topMsg'] is Map ? (info['topMsg'] as Map)['at'] : null)) {
        Future.delayed(const Duration(seconds: 13), () {
          if (mounted) setState(() {});
        });
      }
      // a Treasure Rocket box was opened in this room: everyone sitting here gets a share too (owner 20 Dec)
      final rr = (s.data() ?? {})['rocketRain'];
      if (rr is Map && rr['at'] is Timestamp && (rr['at'] as Timestamp).toDate().isAfter(_cameIn) &&
          rr['uid'] != myUid && '${rr['at']}' != _lastRain) {
        _lastRain = '${rr['at']}';
        _rocketShare(ii(rr['box'], 0), (rr['by'] ?? '').toString());
      }
      setState(() {
        info = LvSeen.room(widget.roomId, s.data() ?? {});
        _dropCleared(); // chat cleared by the owner / an admin: away at once on this phone too, newer lines stay
      });
      _hearCheck();
      RoomFx.setRoom(info['fx']);
      RoomRoles.admins = ((info['admins'] as List?) ?? const []).map((e) => e.toString()).toSet();
      RoomRoles.sups = ((info['sups'] as List?) ?? const []).map((e) => e.toString()).toSet();
      if (!Me.isOwner && ((info['black'] as List?) ?? const []).contains(myUid)) {
        toast(context, 'You are blocked from this room');
        _exit();
        return;
      }
      // kicked people can't come back in (any way: list, search, invite, link) until the time is over
      if (!Me.isOwner && kickedUntil(info, myUid) != null) {
        toast(context, 'You were kicked from this room (${kickText(kickedUntil(info, myUid)!)})');
        _exit();
        return;
      }
    });
    _roomRetry();
    _fastLook();
    final want = LiveRoomPage.wantGame;
    LiveRoomPage.wantGame = '';
    if (want.isNotEmpty) _openWanted(want, 20);
    // tell everyone when my music starts / stops (my mic blinks for them while it plays)
    void musicMark() {
      final m = mySeat;
      if (m == null) return;
      seatsCol.doc('$m').update({'music': RoomMusic.playing && !RoomMusic.paused}).catchError((_) {});
      if (mounted) setState(() {});
    }
    RoomMusic.tick.addListener(musicMark);
    if (_miniTags != null) Me.saved.removeListener(_miniTags!);
    _miniTags = null;
    Me.saved.addListener(_tagsChanged);
    OwnNow.tick.addListener(_ownNow);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) _tagsChanged(); // changed in the Store while the room was minimized
    });
    // I accept a CP card while in this room: everyone sees the CP celebration
    CpReq.onAccepted = (req) {
      if (!mounted) return;
      _say('cp', '${req['fromName'] ?? ''} and ${Me.name} are now ${req['type'] ?? 'Couple'} CP!',
          {'target': (req['from'] ?? '').toString(), 'targetName': (req['fromName'] ?? '').toString(), 'cpType': (req['type'] ?? 'Couple').toString(), 'cpWith': Me.name});
    };
    _musicMarkOff = () => RoomMusic.tick.removeListener(musicMark);
    // with metadata: "the server says the same" is told too, otherwise the phone's old copy would never be confirmed
    _live(() {
      _seatNews.again();
      return seatsCol.snapshots(includeMetadataChanges: true);
    }, (q) {
      if (!mounted) return;
      // the phone's own old copy (people of my last visit) is not an answer: old IDs came and went (owner 29 Dec)
      if (!_seatNews.take(fromCache: q.metadata.isFromCache)) return;
      final live = _seatNews.live; // only what the server says now may take anybody off
      _showSeats({for (final d in q.docs) d.id: OwnNow.seen(d.data())}, live);
      _checkTakenOff(sure: !q.metadata.isFromCache);
    });
    // the owner gets a long history (every message is kept on the server); others only need the newest
    _live(() => msgCol.orderBy('at', descending: true).limit(Me.isOwner ? 100 : 25).snapshots(), _onMsgs);
    if (Me.isOwner) {
      _live(() => room.collection('deleted').orderBy('at', descending: true).limit(100).snapshots(), (q) {
        if (!mounted) return;
        _gone = [for (final d in q.docs) {...d.data(), '_id': d.id, '_del': (d.data()['delBy'] ?? '').toString()}];
        setState(() {
          final l = msgs.reversed.toList();
          _putGone(l);
          msgs
            ..clear()
            ..addAll(l.reversed);
        });
      });
    }
    // game winners (Ludo, Carrom, Domino, Colour Cards) show in the WIN strip for everyone in the room
    final gSeen = <String, String>{};
    final news = WinNews(); // wins of the coin games (Football, Lucky 77 ...)
    var gFirst = true;
    subs.add(room.collection('game').snapshots().listen((q) {
      for (final d in q.docs) {
        final g = d.data();
        if (d.id == 'wheel') {
          for (final m in news.fresh(g, first: gFirst, now: Guard.justNow)) {
            if (!RoomFx.on('fGame')) continue;
            for (final beans in const [false, true]) {
              final x = ii(m[beans ? 'b' : 'x'], 0);
              if (x <= 0) continue;
              _winKey.currentState?.add(WinItem(
                  name: (m['n'] ?? '').toString(), pic: _picOf({'uid': m['u']}), gift: kGifts.first, count: 1, won: x, beans: beans, game: (m['g'] ?? '').toString()));
            }
          }
          continue;
        }
        final w = (g['winner'] ?? '').toString();
        final key = '$w|${g['at']}';
        if (g['state'] != 'done' || w.isEmpty) {
          gSeen[d.id] = '';
          continue;
        }
        if (gSeen[d.id] == key) continue;
        final wasDone = (gSeen[d.id] ?? '').isNotEmpty;
        gSeen[d.id] = key;
        if (gFirst || wasDone) continue;
        // my own game win counts for the Game TOP tile on Home
        if (w == Me.name && ii(g['prize'], 0) > 0) addTop('game', myUid, Me.name, Me.shownId, ii(g['prize'], 0), pic: Me.pic);
        final ps = ((g['players'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map));
        final p = ps.firstWhere((e) => e['name'] == w, orElse: () => <String, dynamic>{});
        if (!RoomFx.on('fGame')) continue;
        _winKey.currentState?.add(WinItem(
            name: w, pic: (p['pic'] ?? '').toString(), gift: kGifts.first, count: 1, won: ii(g['prize'], 0), game: d.id));
      }
      gFirst = false;
    }));
    // CP points: gifts between CP partners are written to tops/cp2 (tops/cp was the old board and
    // never grew any more - CP levels were stuck). A level going up plays a CP level-up show for the room.
    var cpFirst = true;
    _cpLive = true;
    CpPts.live++;
    subs.add(Cloud.db.collection('tops').doc('cp2').snapshots().listen((q) {
      final d = q.data() ?? {};
      if (!cpFirst && RoomFx.on('aCp')) {
        for (final (names, level) in CpPts.ups(d, [for (final s in seats) if (s != null) s])) {
          late Widget up;
          up = CpLevelUp(
            key: ValueKey('cplv${fxKey++}'),
            couple: names,
            level: level,
            onDone: () {
              if (mounted) setState(() => luckyFx.remove(up));
            },
          );
          if (mounted) setState(() => luckyFx.add(up));
        }
      }
      cpFirst = false;
      CpPts.take(d);
      if (mounted) setState(() {});
    }, onError: (_) {}));
    // back from the bubble: my mic is known at once. Without it my own seat looked like a leftover of an old visit when
    // its last mark was 3 minutes old, and my own phone emptied it (owner 31 Dec: back from Minimize the ID falls off)
    final kept = _bubbleSeat.remove(widget.roomId);
    if (kept != null && _inRooms.contains(widget.roomId) && _mySeatIdx == null) {
      _mySeatIdx = kept;
      _seatSeen = true;
    }
    _voice();
    if (!_inRooms.contains(widget.roomId)) _clearMyOldSeats(); // coming back from Minimize keeps my seat
    _leaveOtherRooms(); // one ID = one room: out of every other room at once (all users)
    // tell my followers which room I'm in (Home > My > Follow > Users); every minute
    void here() {
      if (Me.shownId.isEmpty) return;
      // hide mode: my ID shows nowhere (not in anyone's Follow > Users, not in a room)
      Beat.send('pub/${Me.shownId}/${widget.roomId}/${Me.hidden}', () => Cloud.db.collection('pub').doc(Me.shownId).set(
          Me.hidden ? {'room': '', 'hid': true} : {'room': widget.roomId, 'roomAt': FieldValue.serverTimestamp(), 'hid': false},
          SetOptions(merge: true)));
    }
    here();
    _inRoomMark();
    // _live: when the line breaks it starts again by itself. Before, this list stood still for good and everybody hid
    _live(() {
      _hereNews.again();
      return room.collection('here').snapshots(includeMetadataChanges: true);
    }, (q) {
      if (!mounted || !_hereNews.take(fromCache: q.metadata.isFromCache)) return; // not the phone's old copy
      _showHere({for (final d in q.docs) d.id: d.data()});
      if (_hereNews.live) _sweepSeats(); // now the server's time is known: IDs left over from before go at once, not after 15 s
    });
    _miniWatch?.cancel();
    _miniWatch = null;
    _miniSeats?.cancel();
    _miniSeats = null;
    _miniOff?.cancel();
    _miniOff = null;
    _miniHb?.cancel(); // back in the room: the page's own heartbeat takes over
    _miniHb = null;
    var hbN = 0;
    _roomStack..remove(widget.roomId)..add(widget.roomId);
    _roomPages[widget.roomId] = context;
    _hb = Timer.periodic(const Duration(seconds: 15), (_) {
      if (_roomStack.isNotEmpty && _roomStack.last != widget.roomId) return; // another room is open on top: this one is left
      // Firebase free limit (owner 21 Dec): fewer writes - every write here is read again by every phone in the room
      if (++hbN % 16 == 0) here(); // pub 'in room' mark: every 4 min
      if (hbN % 4 == 0) mySeat != null ? addMicMinute() : flushMicTime(); // mic time: one more minute on a mic; off the mic: the rest goes up
      if (hbN % 14 == 0) _inRoomMark(); // members list: every 3.5 min (people drop off after 10 min)
      _rebuildMembers(); // people whose phone stopped saying "here" drop off the top list
      _sweepSeats(); // app closed / cleared: its ID leaves the mic even if nothing else in the room changes
      final m = mySeat;
      // heartbeat also refreshes my VIP / SVIP / levels / frame on the seat so everyone sees the newest
      // only over a working line, and not while I change the mic: a beat that waits on the phone lands on the next person's mic
      if (m != null && _seatNews.live && !_moving && DateTime.now().difference(_beatAt).inSeconds >= 100) {
        _beatAt = DateTime.now();
        Beat.send(seatsCol.doc('$m').path, () => seatsCol.doc('$m').update({'hb': FieldValue.serverTimestamp(), if (!Me.hidden) ...myTags(), if (!Me.hidden) 'roles': myPublic()['roles']}).then((_) => _beatOk = DateTime.now())); // every 105 s (gone after 300 s)
      }
    });
    if (!_inRooms.contains(widget.roomId)) {
      _inRooms.add(widget.roomId);
      if (!Me.hidden) {
        final jx = {'car': Me.car, if (Me.opts['entryStrip'] == false) 'nostrip': true};
        _say('join', 'joined the room', jx);
        // my own entry strip / car plays on MY phone right away (it used to be lost in the first chat load)
        _myJoinShown = true;
        Future.delayed(const Duration(milliseconds: 700), () {
          if (mounted) _playJoin({...myPublic(), ...jx, 'type': 'join'});
        });
      }
    }
    // one ID = one room: a different room that is still minimized is left completely first
    // (seat freed, voice off, out of its members list); coming back to the same room keeps it
    final mini = MiniRoom.now.value;
    if (mini != null && MiniRoom.roomId != widget.roomId) {
      MiniRoom.close();
    } else {
      MiniRoom.now.value = null; // back from the bubble
      MiniRoom.onClose = null;
    }
    MiniRoom.roomId = '';
    Rtc.exitRequest.addListener(_exitFromNotification);
    Rtc.wentAway.addListener(_away);
    Rtc.cameBack.addListener(_back);
    Rtc.joinedLater.addListener(_voiceOn);
    _wasDeaf = Rtc.deafIn('room_${widget.roomId}');
    Rtc.deafTick.addListener(_deafNews);
  }

  /// Minimize: the room becomes a small round bubble; you stay on the mic and can go
  /// anywhere in the app or the phone. Tap the bubble to come back, its x to leave.
  void _minimize() {
    minimizing = true;
    final id = widget.roomId, seat = mySeat;
    _keptChat[id] = (_cameIn, _oldIds); // back from the bubble: same messages + join lines stay
    final myId = myUid;
    int? sits = _bubbleSeat[id] = _mySeatIdx ?? seat; // my mic while the room is only the bubble (a boss may move me or take me off)
    final hereRef = room.collection('here').doc(myUid);
    MiniRoom.roomId = id;
    // minimized: keep saying "I'm still here" so nobody's phone clears my seat (the page's own timer stops)
    _miniHb?.cancel();
    final miniNews = SeatNews();
    var miniN = 0, fell = false; // fell = the others took me off while my phone was silent
    _miniHb = Timer.periodic(const Duration(seconds: 35), (_) {
      final s = sits;
      if (s != null && !fell && miniNews.live && DateTime.now().difference(_beatAt).inSeconds >= 100) {
        _beatAt = DateTime.now();
        Beat.send(seatsCol.doc('$s').path, () => seatsCol.doc('$s').update({'hb': FieldValue.serverTimestamp()}).then((_) => _beatOk = DateTime.now()));
      }
      if (++miniN % 3 == 0) Beat.send(hereRef.path, () => hereRef.set({'at': FieldValue.serverTimestamp()}, SetOptions(merge: true)));
    });
    // a new wave / frame from the Store shows on my mic while I am still in there
    if (_miniTags != null) Me.saved.removeListener(_miniTags!);
    Timer? tt;
    _miniTags = () {
      tt?.cancel();
      tt = Timer(const Duration(seconds: 1), () {
        final s = sits;
        if (s == null || Me.hidden || MiniRoom.roomId != id) return;
        seatsCol.doc('$s').update({...myTags(), 'name': Me.name}).catchError((_) {});
      });
    };
    if (seat != null) Me.saved.addListener(_miniTags!);
    // owner 29 Dec: the mic is used only on a seat. Taken off the mic while minimized: the phone's mic is let go here too
    _miniSeats?.cancel();
    _miniSeats = sits == null
        ? null
        : seatsCol.snapshots(includeMetadataChanges: true).listen((q) {
            miniNews.take(fromCache: q.metadata.isFromCache);
            if (MiniRoom.roomId != id || sits == null || q.metadata.isFromCache) return;
            final mineNow = [for (final d in q.docs) if (d.data()['uid'] == myId) d];
            if (mineNow.isEmpty) {
              _miniOff ??= Timer(const Duration(milliseconds: 1500), () async {
                // moving to another mic is empty for a moment; still empty now = really off
                _miniOff = null;
                if (MiniRoom.roomId != id || sits == null) return;
                // the owner's ID never falls off; and whoever was only silent too long (phone asleep, no internet) was not
                // taken off by a boss: he sits down again when he opens the room (_comeBack)
                if (Me.isOwner || _silentLong) {
                  fell = true;
                  await Rtc.mute(true); // nobody is heard without a mic
                  return;
                }
                sits = null;
                _bubbleSeat[id] = null;
                await Rtc.setSpeaker(false);
                final c = navKey.currentContext;
                if (c != null && c.mounted) toast(c, 'You were taken off the mic');
              });
              return;
            }
            _miniOff?.cancel();
            _miniOff = null;
            fell = false;
            if (!mineNow.any((d) => d.id == '$sits')) sits = _bubbleSeat[id] = int.tryParse(mineNow.first.id) ?? sits;
          }, onError: (_) {});
    // kicked / blocked / room closed while the room is only a bubble: out at once, voice off
    final since = _cameIn, me = myUid;
    _miniWatch?.cancel();
    _miniWatch = Me.isOwner && ChatRule.ownerKeepsCleared
        ? null
        : room.snapshots().listen((s) {
            final d = s.data();
            if (d == null || MiniRoom.roomId != id) return;
            ChatRule.note(id, d['chatClear']); // cleared while I am in the bubble: gone when I come back
            if (Me.isOwner) return;
            unawaited(Rtc.setDeaf('room_$id', deafUntil(d, me))); // muted / opened by the owner while I am in the bubble
            final ka = d['kickAll'];
            final out = kickedUntil(d, me) != null || ((d['black'] as List?) ?? const []).contains(me) || d['ownerLock'] == true ||
                (ka is Timestamp && ka.toDate().isAfter(since));
            if (!out) return;
            MiniRoom.close();
            MiniRoom.roomId = '';
            final c = navKey.currentContext;
            if (c != null) toast(c, 'You were taken out of the room');
          }, onError: (_) {});
    MiniRoom.onClose = () {
      _miniWatch?.cancel();
      _miniWatch = null;
      _miniSeats?.cancel();
      _miniSeats = null;
      _miniOff?.cancel();
      _miniOff = null;
      _miniHb?.cancel();
      _miniHb = null;
      if (_miniTags != null) Me.saved.removeListener(_miniTags!);
      _miniTags = null;
      _inRooms.remove(id);
      _keptChat.remove(id);
      if (sits != null) unawaited(freeSeat(seatsCol.doc('$sits'), myId, still: () => !_inRooms.contains(id)));
      hereRef.delete().catchError((_) {});
      _bubbleSeat.remove(id);
      Rtc.leave(room: 'room_$id');
    };
    MiniRoom.now.value = MiniInfo((info['title'] ?? 'Room').toString(), (info['name'] ?? '?').toString(),
        () => LiveRoomPage(roomId: id));
    Navigator.pop(context);
  }

  bool _backTried = false, _satBack = false;
  /// no mark of mine reached the room for 5 minutes: the others took me for gone
  static bool get _silentLong => DateTime.now().difference(_beatOk).inSeconds > 290;
  bool _seatSeen = false; // the server showed me on a mic
  /// a boss took me off the mic: my voice stops right away on this phone too
  void _checkTakenOff({bool sure = true}) {
    bool on() => seats.any((v) => v != null && v['uid'] == myUid);
    if (on()) {
      _seatSeen = true;
      return;
    }
    // back from the bubble and no mic shows me, but the voice still thinks I sit: the phone's mic is let go
    bool lost() => _mySeatIdx == null && Rtc.seated && Rtc.channel == 'room_${widget.roomId}';
    if (sure && lost()) {
      Future.delayed(const Duration(milliseconds: 1500), () async {
        if (!mounted || _left || _moving || on() || !lost()) return;
        setState(() => muted = true);
        await Rtc.setSpeaker(false);
      });
      return;
    }
    if (!_seatSeen || _mySeatIdx == null) return;
    // moving to another mic is empty for a moment: look again before switching off
    Future.delayed(const Duration(milliseconds: 1500), () async {
      if (!mounted || _left || _moving || on() || _mySeatIdx == null || !_seatSeen) return;
      if (Me.isOwner || (_silentLong && !_backTried)) {
        _backTried = !Me.isOwner; // once: after that he is really off
        await _comeBack(); // the app owner's ID never falls off; others when only their phone had been silent
        if (Me.isOwner || (_mySeatIdx != null && _satBack)) return;
      }
      _seatSeen = false;
      setState(() {
        _mySeatIdx = null;
        muted = true;
      });
      await Rtc.mute(true);
      await Rtc.setSpeaker(false);
      if (mounted) toast(context, 'You were taken off the mic');
    });
  }

  bool _left = false;
  void _exit() {
    if (_left) return; // kick arrives by two ways: leave only once
    _left = true;
    minimizing = false;
    _removeMe();
    if (Me.shownId.isNotEmpty) Cloud.db.collection('pub').doc(Me.shownId).set({'room': ''}, SetOptions(merge: true)).catchError((_) {});
    // an open menu / card / gift panel is closed too (before, only that closed and the kicked person stayed inside)
    final route = ModalRoute.of(context);
    final nav = Navigator.of(context);
    if (route != null && route.isActive && _roomStack.isNotEmpty && _roomStack.last != widget.roomId) {
      nav.removeRoute(route); // another room is open on top: only this old one goes
      return;
    }
    if (route != null && route.isActive) nav.popUntil((r) => r == route || r.isFirst);
    nav.pop();
  }

  /// take me off every seat in this room (also seats left over from an old session / other phone)
  Future<void> _removeMe() async {
    // on a slow net this arrives late: I may be in this room again by then, and on a mic
    final me = myUid, n = _visits[widget.roomId];
    bool gone() => _visits[widget.roomId] == n;
    try {
      final q = await seatsCol.where('uid', isEqualTo: me).get();
      for (final d in q.docs) {
        await freeSeat(d.reference, me, still: gone);
      }
    } catch (_) {}
    if (gone()) _mySeatIdx = null;
  }

  /// on entering: if an old session left me sitting on a seat, free it
  /// Entering this room: my seat and "here" mark in ANY other room are removed right now - the last room
  /// this phone was in, the room my profile says I'm in, and any room still open in the background.
  /// (owner 20 Dec: one ID was sitting active in two rooms at the same time)
  Future<void> _leaveOtherRooms() async {
    if (myUid.isEmpty) return;
    final here = widget.roomId;
    final others = <String>{..._inRooms.where((r) => r != here && r != MiniRoom.roomId)};
    try {
      final p = await SharedPreferences.getInstance();
      final last = p.getString('lastRoom') ?? '';
      if (last.isNotEmpty && last != here) others.add(last);
      await p.setString('lastRoom', here);
    } catch (_) {}
    try {
      if (Me.shownId.isNotEmpty) {
        final pr = (await Cloud.db.collection('pub').doc(Me.shownId).get()).data() ?? {};
        final r = (pr['room'] ?? '').toString();
        if (r.isNotEmpty && r != here) others.add(r);
      }
    } catch (_) {}
    for (final rid in others) {
      final ref = roomsCol.doc(rid);
      try {
        final q = await ref.collection('seats').where('uid', isEqualTo: myUid).get();
        for (final d in q.docs) {
          await freeSeat(d.reference, myUid, tries: 2); // a mic's "permanently off" stays, only I leave it
        }
      } catch (_) {}
      ref.collection('here').doc(myUid).delete().catchError((_) {});
      _inRooms.remove(rid);
      _keptChat.remove(rid);
    }
  }

  /// IDs whose phone stopped beating (app closed, cleared from recents, no internet) leave the mic.
  /// The seat list only refreshed when some mic changed, so a dead ID could sit there for ever.
  void _sweepSeats() {
    final now = DateTime.now();
    for (var i = 0; i < kSeats; i++) {
      final v = seats[i];
      final u = v?['uid'];
      if (v == null || u == null || u == myUid || v['ghost'] == true) continue;
      final prev = _hbSeen['$i|$u'];
      if (prev != null && (now.difference(prev.$2).inSeconds > 300 || _longGone(prev.$1))) {
        _dropDead(i, u.toString());
      }
    }
  }

  /// the newest server time seen in this room (seat beats and "I'm here" marks, my own too). It needs no clock of any phone:
  /// a beat 5 minutes older than it is dead for sure, also for somebody who has just come in (he waited 5 minutes more, and
  /// a room where nobody stayed that long kept the ID for ever - owner 27 Dec)
  int _srvMs = 0;
  void _sawTime(Object? t) {
    if (t is Timestamp && t.millisecondsSinceEpoch > _srvMs) _srvMs = t.millisecondsSinceEpoch;
  }

  bool _longGone(int mark) => mark > 0 && _srvMs - mark > 300000;

  final _dropping = <int>{};

  /// Take a dead ID off mic [i] - only after the SERVER says it really stopped beating.
  /// Owner 25 Dec: IDs sometimes vanished from the mic. A phone that slept (or had no internet) for 5 minutes had seen no
  /// beats, and when it woke up it threw everybody off, although they were all still sitting there.
  Future<void> _dropDead(int i, String u) async {
    // 190 s: shorter than the 200 s after which the first mark can look dead when the server stops saving
    if (!Beat.works(190) || !_dropping.add(i)) return; // the server saves nobody's mark now: silence proves nothing
    final key = '$i|$u';
    final seen = _hbSeen[key];
    try {
      if (seen == null) return;
      final ref = seatsCol.doc('$i');
      final beats = await Cloud.db.runTransaction<int?>((t) async {
        final v = (await t.get(ref)).data();
        if (v == null || v['uid'] != u) return null;
        final hb = v['hb'];
        final mark = hb is Timestamp ? hb.millisecondsSinceEpoch : -1;
        if (mark != seen.$1) return mark; // still alive: it was this phone that was asleep
        // the app owner's ID gets half an hour of silence, not five minutes
        if ((v['sid'] ?? '').toString() == '143' && DateTime.now().difference(seen.$2).inSeconds < 1800) return mark;
        if (v['micOff'] == true) {
          t.set(ref, {'micOff': true, 'micOffBy': v['micOffBy'] ?? 1});
        } else {
          t.delete(ref);
        }
        return null;
      }).timeout(const Duration(seconds: 10));
      if (beats != null && beats != seen.$1) _hbSeen[key] = (beats, DateTime.now());
    } catch (_) {
      // no internet: nobody is taken off
    } finally {
      // not asked again for a minute
      Future.delayed(const Duration(seconds: 60), () => _dropping.remove(i));
    }
  }

  bool _backing = false;

  /// The app owner's ID never falls off a mic: if anybody's phone took it off and he did not leave himself, it sits down again.
  Future<void> _comeBack() async {
    final i = _mySeatIdx;
    if (_backing || i == null || _left || !mounted) return;
    _backing = true;
    _satBack = false;
    try {
      var ok = false;
      for (final k in [i, if (Me.isOwner) for (var n = 0; n < nSeats; n++) if (n != i) n]) {
        if (_left || _mySeatIdx == null || _moving) return;
        final ref = seatsCol.doc('$k');
        ok = await Cloud.db.runTransaction<bool>((t) async {
          final v = (await t.get(ref)).data();
          if (v != null && v['uid'] != null && v['uid'] != myUid) return false;
          if (!Me.isOwner && v != null && (v['locked'] == true || v['micOff'] == true)) return false;
          t.set(ref, {
            ...myPublic(),
            'aid': Rtc.myUid,
            'muted': muted,
            'locked': false,
            'hb': FieldValue.serverTimestamp(),
            if (Me.hidden) 'ghost': true,
          });
          return true;
        }).timeout(const Duration(seconds: 10));
        if (ok) {
          if (_left || _mySeatIdx == null) {
            await _freeSeatDoc(k); // he left in that very moment
          } else {
            _mySeatIdx = k;
            _satBack = true;
            _backTried = false;
            _beatAt = _beatOk = DateTime.now();
          }
          break;
        }
      }
    } catch (_) {
      // no internet: tried again with the next change in the room
    } finally {
      _backing = false;
    }
  }

  Future<void> _clearMyOldSeats() async {
    if (myUid.isEmpty) return;
    // only OLD seats from before: if I already sat down again in this visit, never touch my new seat
    // (this slow clean-up used to arrive after a quick sit-down and remove me - the mic then stopped working)
    try {
      final q = await seatsCol.where('uid', isEqualTo: myUid).get();
      for (final d in q.docs) {
        final i = int.tryParse(d.id) ?? -1;
        if (_mySeatIdx != null && i == _mySeatIdx) continue;
        final hb = d.data()['hb'];
        if (hb is Timestamp && DateTime.now().difference(hb.toDate()).inSeconds < 120 && _mySeatIdx != null) continue;
        await (_mySeatIdx == null ? _freeSeatDoc(i) : _freeCopy(i));
      }
    } catch (_) {}
  }

  /// who played the most in this room: 1st, 2nd, 3rd ... with picture and amount
  void _supporters() {
    final sup = Map<String, dynamic>.from((info['sup'] as Map?) ?? {});
    final l = sup.entries.map((e) => {'id': e.key, ...Map<String, dynamic>.from(e.value as Map)}).toList()
      ..sort((a, b) => ((b['v'] as num?) ?? 0).compareTo((a['v'] as num?) ?? 0));
    const medal = [Color(0xFFFFC93C), Color(0xFFC9D3E0), Color(0xFFE0904A)];
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF15121F),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(children: [
            const SizedBox(height: 12),
            const GoldText('Room supporters', size: 20),
            Text('Total ${fmt(((info['giftsAll'] as num?) ?? 0).toInt())}', style: const TextStyle(color: kSub, fontSize: 12)),
            const SizedBox(height: 8),
            Expanded(
              child: l.isEmpty
                  ? const Center(child: Text('No gifts in this room yet', style: TextStyle(color: kSub)))
                  : ListView.builder(
                      itemCount: l.length,
                      itemBuilder: (_, i) {
                        final p = l[i];
                        return ListTile(
                          onTap: () => showUserCard(context, {'sid': p['id'], 'name': p['name'], 'pic': p['pic']}),
                          leading: SizedBox(
                            width: 74,
                            child: Row(children: [
                              SizedBox(
                                width: 26,
                                child: i < 3
                                    ? Icon(Icons.military_tech_rounded, color: medal[i], size: 24)
                                    : Text('${i + 1}', textAlign: TextAlign.center, style: const TextStyle(color: kSub, fontWeight: FontWeight.w800)),
                              ),
                              const SizedBox(width: 4),
                              Avatar((p['name'] ?? '?').toString(), pic: (p['pic'] ?? '').toString(), size: 42),
                            ]),
                          ),
                          title: ShinyName((p['name'] ?? '').toString(), font: (p['nf'] ?? '').toString(), tier: tierOf(Map<String, dynamic>.from(p)), size: 14),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFC93C), size: 16),
                            const SizedBox(width: 3),
                            Text(fmt(((p['v'] as num?) ?? 0).toInt()), style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)),
                          ]),
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }

  void _powerMenu() {
    // AYOME style: a panel slides in from the right with Minimize + Exit on top and "More Rooms" under them
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'close',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 260),
      transitionBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      // just the two round teal buttons at the top right, like AYOME (no room list under them)
      pageBuilder: (c, _, __) => SafeArea(
        child: Align(
          alignment: Alignment.topRight,
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 14, 0),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final b in [
                  [Icons.close_fullscreen_rounded, 'Minimize', _minimize],
                  [Icons.logout_rounded, 'Exit', _exit],
                ])
                  Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: GestureDetector(
                      onTap: () {
                        Navigator.pop(c);
                        (b[2] as Function)();
                      },
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: 58,
                          height: 58,
                          decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(colors: [Color(0xFF3FE0C8), Color(0xFF14A99A)]),
                              boxShadow: [BoxShadow(color: Color(0x663FE0C8), blurRadius: 10)]),
                          child: Icon(b[0] as IconData, color: Colors.white, size: 28),
                        ),
                        const SizedBox(height: 4),
                        Text(b[1] as String, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ Menu
  bool get _boss =>
      iOwn || ((info['admins'] as List?) ?? const []).contains(myUid) || ((info['sups'] as List?) ?? const []).contains(myUid);

  /// who can undo a "mic permanently off": room owner / app owner 3, supervisor 2, admin 1
  int get _myRank => iOwn ? 3 : (((info['sups'] as List?) ?? const []).contains(myUid) ? 2 : (((info['admins'] as List?) ?? const []).contains(myUid) ? 1 : 0));
  /// room rank of anyone: room owner 3, supervisor 2, admin 1, normal 0 (the app owner is above all)
  int _rankOfUid(String u) => u == (info['ownerId'] ?? '').toString()
      ? 3
      : (((info['sups'] as List?) ?? const []).contains(u) ? 2 : (((info['admins'] as List?) ?? const []).contains(u) ? 1 : 0));
  static String _rankName(int r) => r >= 3 ? 'the room owner' : (r == 2 ? 'a supervisor' : 'an admin');

  // room supervisor (Sup) / super admin: gets the owner's room settings too
  bool get _sup => iOwn || ((info['sups'] as List?) ?? const []).contains(myUid);

  /// how many supervisors a room may have: the app owner's own room 100, every other room 6 as before (owner 23 Dec)
  int get _maxSups => (info['ownerSid'] ?? '').toString() == '143' || (info['sid'] ?? '').toString() == '143' || (Me.isOwner && (info['ownerId'] ?? '').toString() == myUid) ? 100 : 6;

  void _flipSound() {
    if (Rtc.deaf) {
      toast(context, 'The app owner muted you: no room sound until it is opened again');
      return;
    }
    setState(() => roomSound = !roomSound);
    GiftSound.on = roomSound;
    Rtc.roomSound(roomSound);
    toast(context, roomSound ? 'Room sound ON' : 'Room sound OFF (only for you)');
  }

  /// Menu > Sound and Animation: for me, and (room owner, supervisors, app owner) for the whole room
  void _openFx() => showRoomFx(
        context,
        hear: () => roomSound,
        setHear: _flipSound,
        changed: _fxOff,
        save: !_sup
            ? null
            : (id, v) async {
                try {
                  await room.update({'fx.$id': v}).timeout(const Duration(seconds: 12));
                  return true;
                } catch (_) {
                  return false;
                }
              },
      );

  /// switched off while it plays: what is on the screen goes at once
  void _fxOff() {
    if (!mounted) return;
    setState(() {
      if (!RoomFx.on('fJoin')) banners.clear();
      if (!RoomFx.on('aCar')) fx.clear();
      if (!RoomFx.on('anim')) {
        flyFx.clear();
        luckyFx.clear();
      }
    });
    if (!RoomFx.on('giftSound') || !RoomFx.on('anim')) GiftSound.cut();
  }

  void _openMenu() {
    const g1 = [Color(0xFFFF8A3D), Color(0xFFE0442B)];
    const g2 = [Color(0xFF4FA3FF), Color(0xFF2B5FE0)];
    const g3 = [Color(0xFFB57BFF), Color(0xFF7B3CFF)];
    const g4 = [Color(0xFFFF6FB0), Color(0xFFE0337B)];
    const g5 = [Color(0xFF3DDC97), Color(0xFF169E6A)];
    const g6 = [Color(0xFFFFD45E), Color(0xFFE09E1A)];
    final atmo = <MenuItem>[
      MenuItem('Lucky Box', Icons.card_giftcard_rounded, g1,
          () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LuckyBoxPage())), pic: 'lucky'),
      // every game is behind the game button (Second: bottom bar, Mehfil: Games tile), none here (owner 23 Dec)
      MenuItem('PK', Icons.flash_on_rounded, g2, () => toast(context, 'Room PK: invite another room - coming next'), pic: 'pk'),
      MenuItem('Video', Icons.smart_display_rounded, g3, _shareVideo, pic: 'video'),
      MenuItem('Treasure Rocket', Icons.rocket_launch_rounded, g2, () => showRocket(context, room), pic: 'rocket'),
      MenuItem('Music', Icons.library_music_rounded, g3, () => openRoomMusic(context, onMic: mySeat != null, onYouTube: _boss ? _shareVideo : null)),
      MenuItem('Room Theme', Icons.palette_rounded, g2,
          () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => RoomThemesPage(
                      roomId: widget.roomId, current: (info['theme'] ?? '').toString(), canSet: _sup))), // supervisors too, in every room (owner 23 Dec)
          pic: 'theme'),
      MenuItem('Sound and Animation', Icons.animation_rounded, g5, _openFx, pic: 'fx'),
    ];
    final manage = <MenuItem>[
      MenuItem('On-mic list', Icons.mic_external_on_rounded, g4, _onMicList, dot: _onMic.isNotEmpty, pic: 'onmic'),
      MenuItem(roomSound ? 'Sound: ON' : 'Sound: OFF', roomSound ? Icons.volume_up_rounded : Icons.volume_off_rounded, g5, _flipSound, state: roomSound ? 'ON' : 'OFF'),
      // Normal -> Strong -> Off
      MenuItem('Noise cancel: ${Me.opts['noise'] == false ? 'OFF' : (Me.opts['noiseHard'] == true ? 'STRONG' : 'NORMAL')}', Icons.noise_control_off_rounded, g2, () {
        setState(() {
          if (Me.opts['noise'] == false) {
            Me.opts['noise'] = true;
            Me.opts['noiseHard'] = false;
          } else if (Me.opts['noiseHard'] != true) {
            Me.opts['noiseHard'] = true;
          } else {
            Me.opts['noise'] = false;
          }
        });
        Me.save();
        Rtc.noiseSync();
        toast(context, Me.opts['noise'] == false
            ? 'Noise cancel OFF (your voice goes out as it is)'
            : (Me.opts['noiseHard'] == true ? 'Noise cancel STRONG (for very noisy places)' : 'Noise cancel NORMAL'));
      }), // three steps, so no ON / OFF switch
      // app owner's own lock: nobody else can open it or come in (not even the room owner) until he opens it
      if (Me.isOwner)
        MenuItem(info['ownerLock'] == true ? 'Owner lock: ON' : 'Owner lock: OFF', Icons.lock_person_rounded,
            const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
          final on = info['ownerLock'] != true;
          room.update({'ownerLock': on}).catchError((_) {});
          toast(context, on ? 'Owner lock ON - nobody can open or enter this room but you' : 'Owner lock OFF');
        }, state: info['ownerLock'] == true ? 'ON' : 'OFF'),
      // app owner: room-wide tools
      if (Me.isOwner)
        MenuItem(Me.opts['micBubble'] == true ? 'My message over my mic: ON' : 'My message over my mic: OFF', Icons.chat_bubble_rounded,
            const [Color(0xFFFFC93C), Color(0xFF6A1FC0)], () {
          setState(() => Me.opts['micBubble'] = Me.opts['micBubble'] != true);
          Me.save();
          toast(context, Me.opts['micBubble'] == true ? 'What you type now also shows over your mic' : 'Your messages only in the chat below');
        }, state: Me.opts['micBubble'] == true ? 'ON' : 'OFF'),
      if (Me.isOwner)
        MenuItem('Message on top of room', Icons.campaign_outlined, const [Color(0xFFFFC93C), Color(0xFF6A1FC0)], _sendTopMsg),
      if (Me.isOwner)
        MenuItem('Announce to whole app', Icons.campaign_rounded, const [Color(0xFFFFC93C), Color(0xFF6A1FC0)], () => ownerAnnounce(context)),
      if (_boss)
        MenuItem(info['chatLock'] == true ? 'Chat freeze: ON' : 'Chat freeze: OFF', Icons.speaker_notes_off_rounded,
            const [Color(0xFF4FC3F7), Color(0xFF1565C0)], () {
          final on = info['chatLock'] != true;
          room.update({'chatLock': on}).catchError((_) {});
          toast(context, on ? 'Chat frozen - only room bosses can type' : 'Chat open for everyone');
        }, state: info['chatLock'] == true ? 'ON' : 'OFF'),
      if (_boss)
        MenuItem('Mute all mics', Icons.mic_off_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
          for (var k = 0; k < kSeats; k++) {
            final v = seats[k];
            if (v != null && v['uid'] != null && v['uid'] != myUid && _canRemoveFromMic(v)) {
              seatsCol.doc('$k').set({'muted': true, 'lockMute': true, 'muteUntil': 0}, SetOptions(merge: true)).catchError((_) {});
            }
          }
          toast(context, 'All mics muted (tap a mic to open one again)');
        }),
      if (Me.isOwner)
        MenuItem('Clear all mics', Icons.event_seat_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
          for (var k = 0; k < kSeats; k++) {
            final v = seats[k];
            if (v != null && v['uid'] != null && v['uid'] != myUid) unawaited(freeSeat(seatsCol.doc('$k'), v['uid'].toString()));
          }
          toast(context, 'Everyone taken off the mics');
        }),
      if (Me.isOwner)
        MenuItem(info['pinned'] == true ? 'Pinned on Home: ON' : 'Pin room on Home: OFF', Icons.push_pin_rounded,
            const [Color(0xFFFFC93C), Color(0xFFB8860B)], () {
          final on = info['pinned'] != true;
          room.update({'pinned': on}).catchError((_) {});
          toast(context, on ? 'This room now stays on top of Home for everyone' : 'Room unpinned');
        }, state: info['pinned'] == true ? 'ON' : 'OFF'),
      if (Me.isOwner)
        MenuItem('Gold rain (gold to everyone here)', Icons.savings_rounded, const [Color(0xFFFFC93C), Color(0xFFB8860B)], () => goldRain(context, room)),
      if (Me.isOwner)
        MenuItem('Kick everyone out', Icons.exit_to_app_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
          room.update({'kickAll': FieldValue.serverTimestamp()}).catchError((_) {});
          toast(context, 'Everyone sent out of this room');
        }),
      // app owner, in ANY room: change its name / picture / frame, or wipe a bad picture or name at once
      if (Me.isOwner)
        MenuItem('Edit room (name, picture)', Icons.edit_rounded, const [Color(0xFFFFC93C), Color(0xFFB8860B)],
            () => editRoom(context, room, info)),
      if (Me.isOwner)
        MenuItem('Remove room picture', Icons.hide_image_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
          OldRoom.save(room, info, {'rpic': ''}).then((_) {
            if (mounted) toast(context, 'Room picture removed');
          }).catchError((e) {
            if (mounted) toast(context, 'Not saved: $e');
          });
        }),
      if (Me.isOwner)
        MenuItem('Reset room name', Icons.title_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () {
          OldRoom.save(room, info, {'title': 'Room ${widget.roomId}'}).then((_) {
            if (mounted) toast(context, 'Room name reset');
          }).catchError((e) {
            if (mounted) toast(context, 'Not saved: $e');
          });
        }),
      // app owner, in ANY room: delete the room for ever (everyone inside is sent out at once)
      if (Me.isOwner)
        MenuItem('Delete room', Icons.delete_forever_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], _deleteRoom),
      if (_boss)
        MenuItem('Clear chat', Icons.cleaning_services_rounded, const [Color(0xFF4FC3F7), Color(0xFF1565C0)], _clearChat),
      MenuItem('Share room', Icons.share_rounded, g6, () {
        final sid = (info['sid'] ?? widget.roomId).toString();
        openShareSheet(context,
            what: 'room',
            text: 'Join my room "${(info['title'] ?? 'Room')}" on $kAppName - Room ID $sid\n$kAppLink',
            roomId: widget.roomId, roomSid: (info['sid'] ?? '').toString(), roomTitle: (info['title'] ?? 'Room').toString());
      }),
      MenuItem('Invite', Icons.person_add_alt_1_rounded, g6,
          () => openInviteSheet(context,
              roomId: widget.roomId, roomSid: (info['sid'] ?? '').toString(), title: (info['title'] ?? 'Room').toString())),
      // app owner: make this room his own (e.g. a room he made from an old account) - room ID becomes 143
      if (Me.isOwner && (info['ownerId'] ?? '') != myUid)
        MenuItem('Make me owner', Icons.workspace_premium_rounded, g3, _takeRoom),
      if (_sup) MenuItem('Room settings', Icons.tune_rounded, g3, _roomSettings, pic: 'settings'),
      if (_sup) MenuItem('Edit room', Icons.edit_rounded, g6, () => editRoom(context, room, info)),
      if (_sup) MenuItem('Seats', Icons.event_seat_rounded, g1, _pickSeats, pic: 'seats'),
      if (_sup) MenuItem('Seat style', Icons.chair_rounded, g6, _seatStyle),
      if (_sup) MenuItem('Header colours', Icons.palette_rounded, g4, _headColours),
      if (_boss) MenuItem((info['pin'] ?? '').toString().isNotEmpty ? 'Room: Locked' : 'Room: Unlocked', (info['pin'] ?? '').toString().isNotEmpty ? Icons.lock_rounded : Icons.lock_open_rounded, g2, _roomLock,
          state: (info['pin'] ?? '').toString().isNotEmpty ? 'ON' : 'OFF'),
      if (_sup) MenuItem('Administrator', Icons.admin_panel_settings_rounded, g4, _admins),
      // supervisors open the kicks in every room (owner 28 Dec); blocks stay with the app owner
      if (_sup || _myStaff >= kSupRank) MenuItem(Me.isOwner ? 'Blacklist' : 'Kicked out', Icons.block_rounded, g1, _blacklist),
    ];
    // the app owner: his owner-only room actions + his owner pages as ONE list at the bottom of the Menu
    // (no need to minimize the room for them). Everyone else sees the Menu as before.
    var own = <MenuItem>[];
    if (Me.isOwner) {
      const ownTitles = ['Owner lock', 'My message over my mic', 'Message on top of room', 'Announce to whole app', 'Clear all mics',
        'Pinned on Home', 'Pin room on Home', 'Gold rain', 'Kick everyone out', 'Edit room (name', 'Remove room picture', 'Reset room name', 'Make me owner', 'Delete room'];
      final picked = manage.where((m) => ownTitles.any(m.title.startsWith)).toList();
      manage.removeWhere((m) => picked.contains(m));
      void hd(String t) => own.add(MenuItem('## $t', Icons.circle, const [Colors.transparent, Colors.transparent], () {}));
      hd('Switches (on / off)');
      own.addAll(picked.where((m) => m.state.isNotEmpty));
      hd('Room actions');
      own.addAll(picked.where((m) => m.state.isEmpty));
      hd('Owner panels');
      const gp = [Color(0xFFFFC93C), Color(0xFF6A1FC0)];
      void go(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p));
      own.addAll([
        MenuItem('Owner Panel (VIP, coins, badges, powers)', Icons.workspace_premium_rounded, gp, () => go(const OwnerHubPage())),
        MenuItem('Find any person or room', Icons.person_search_rounded, gp, () => go(const SearchPage())),
        MenuItem('Find blocks by ID', Icons.manage_search_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () => go(const BlockFinderPage())),
        MenuItem('All blocks', Icons.block_rounded, const [Color(0xFFFF5A5A), Color(0xFF8B0000)], () => go(const AllBlocksPage())),
        MenuItem('Room powers & blocks (all rooms)', Icons.admin_panel_settings_rounded, gp, () => go(const RoomPowersPage())),
        MenuItem('Reports inbox', Icons.flag_rounded, gp, () => go(const ReportsPage())),
        MenuItem('Admin actions log', Icons.history_rounded, gp, () => go(const ModLogPage())),
        MenuItem('Live dashboard', Icons.insights_rounded, gp, () => go(const LiveDashboardPage())),
      ]);
    }
    showRoomMenu(context, atmo, manage, owner: own);
  }

  void _onMicList() {
    showListSheet(context, 'On mic (${_onMic.length})', [
      for (final d in _onMic)
        ListTile(
          leading: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 36),
          title: Text((d['name'] ?? '').toString()),
          subtitle: Text('ID ${d['sid'] ?? ''}', style: const TextStyle(color: kSub)),
          onTap: () => showUserCard(context, d, extra: _cardPowers(d)),
          trailing: _dots(context, d),
        ),
    ]);
  }

  Future<String?> _ask(String title, String hint, {String start = '', bool number = false}) async {
    final ctl = TextEditingController(text: start);
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text(title),
        content: TextField(
            controller: ctl,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            decoration: InputDecoration(hintText: hint)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, ctl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
  }

  Future<void> _roomSettings() async {
    final t = await _ask('Room name', 'Name', start: (info['title'] ?? '').toString());
    if (t == null || !mounted) return;
    final n = await _ask('Room notice', 'Welcome everyone!', start: (info['notice'] ?? '').toString());
    if (n == null) return;
    try {
      final says = await OldRoom.save(room, info, {if (t.isNotEmpty) 'title': Words.open(t, where: 'Room name'), 'notice': Words.open(n, where: 'Room notice of "$t"')});
      if (mounted) says.isEmpty ? toast(context, 'Saved') : tellAsked(context, 'Room settings', says);
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  /// room owner / supervisor: put a seat frame they bought on every empty mic of the room
  /// colours of the top of the room (name, Room ID, gift total, family name): every row shows the real moving colours
  Future<void> _headColours() async {
    final now = (info['headCol'] ?? '').toString();
    final title = (info['title'] ?? 'Room').toString();
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(c).size.height * 0.62,
          child: Column(children: [
            const Padding(padding: EdgeInsets.all(14), child: Text('Header colours', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), children: [
                for (final h in kHeadCols)
                  GestureDetector(
                    onTap: () => Navigator.pop(c, h.id),
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                          color: const Color(0xFF0B0A14),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: (now.isEmpty ? kHeadCols.first.id : now) == h.id ? kGold : Colors.white12, width: 1.5)),
                      child: Row(children: [
                        Expanded(child: SlideLine(child: ShinyRoomName(title, size: 17, theme: headColsOf({'headCol': h.id}), gloss: true))),
                        const SizedBox(width: 10),
                        Text(h.name, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
    if (pick == null) return;
    try {
      await room.update({'headCol': pick});
      if (mounted) setState(() => info['headCol'] = pick);
      if (mounted) toast(context, 'Header colours changed for everyone in this room');
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  Future<void> _seatStyle() async {
    final mine = shop.kSeats.where((it) => Me.owned(it.key)).toList();
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('Seat style for this room', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
          if (mine.isEmpty)
            const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 14),
                child: Text('Buy a seat frame in Store > Seat Frame first - then you can put it on this room\'s mics.',
                    textAlign: TextAlign.center, style: TextStyle(color: kSub))),
          SizedBox(
            height: mine.isEmpty ? 0 : 130,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
              for (final it in mine)
                GestureDetector(
                  onTap: () => Navigator.pop(c, it.pic),
                  child: Container(
                    width: 100,
                    margin: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: kCard2,
                        border: Border.all(color: info['seatSkin'] == it.pic ? kGold : Colors.white12, width: 1.5)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Image.asset('assets/${it.pic}.png', width: 70, height: 70),
                      Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                    ]),
                  ),
                ),
            ]),
          ),
          ListTile(
            leading: const Icon(Icons.restart_alt_rounded, color: kGold),
            title: const Text('Normal seats (no style)'),
            onTap: () => Navigator.pop(c, ''),
          ),
        ]),
      ),
    );
    if (pick == null) return;
    try {
      await room.update({'seatSkin': pick});
      if (mounted) setState(() => info['seatSkin'] = pick);
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  Future<void> _roomLock() async {
    final locked = (info['pin'] ?? '').toString().isNotEmpty;
    var what = 'lock';
    if (locked) {
      // locked now: unlock it, or change the code
      final r = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: kCard,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(
                padding: EdgeInsets.all(14),
                child: Text('Room is LOCKED', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: kGold))),
            ListTile(
                leading: const Icon(Icons.lock_open_rounded, color: Color(0xFF3DDC97)),
                title: const Text('Unlock the room'),
                onTap: () => Navigator.pop(c, 'unlock')),
            ListTile(
                leading: const Icon(Icons.edit_rounded, color: kGold),
                title: const Text('Change PIN / password / pattern'),
                onTap: () => Navigator.pop(c, 'lock')),
            const SizedBox(height: 8),
          ]),
        ),
      );
      if (r == null || !mounted) return;
      what = r;
    }
    try {
      if (what == 'unlock') {
        await room.update({'pin': '', 'lockType': ''});
        if (mounted) setState(() => info['pin'] = '');
        if (mounted) toast(context, 'Room unlocked - everyone can come in');
        return;
      }
      // PIN, password or pattern
      final lk = await pickRoomLock(context);
      if (lk == null || !mounted) return;
      await room.update({'pin': lk['pin'], 'lockType': lk['lockType']});
      if (mounted) setState(() => info['pin'] = lk['pin']);
      if (mounted) {
        toast(context, 'Room locked - people need the ${lk['lockType'] == 'pattern' ? 'pattern' : (lk['lockType'] == 'pass' ? 'password' : 'PIN')} to come in');
      }
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  Future<void> _admins() async {
    final list = ((info['admins'] as List?) ?? const []).map((e) => e.toString()).toList();
    showListSheet(context, 'Administrators (${list.length}/200)', [
      ListTile(
        leading: const Icon(Icons.add_circle_rounded, color: kGold),
        title: const Text('Add admin from the mic'),
        onTap: () {
          Navigator.pop(context);
          showListSheet(context, 'Pick someone on the mic', [
            for (final d in _onMic)
              if (d['uid'] != myUid && !_protectedSeat(d) && _rankOfUid((d['uid'] ?? '').toString()) < 1)
                ListTile(
                  leading: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 34),
                  title: Text((d['name'] ?? '').toString()),
                  onTap: () {
                    Navigator.pop(context);
                    room.update({'admins': FieldValue.arrayUnion([d['uid']]), 'adminNames.${d['uid']}': d['name'] ?? '', 'adminsAt.${d['uid']}': DateTime.now().millisecondsSinceEpoch});
                    toast(context, '${d['name']} is now an admin');
                  },
                ),
          ]);
        },
      ),
      // supervisors first: how many + who + since when
      ...(() {
        final sups = ((info['sups'] as List?) ?? const []).map((e) => e.toString()).toList();
        final sn = (info['supNames'] as Map?) ?? const {};
        final sa = (info['supsAt'] as Map?) ?? const {};
        return <Widget>[
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: Text('Supervisors (${sups.length}/$_maxSups)  -  Admins (${list.length}/200)', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
          for (final u in sups)
            ListTile(
              leading: const Icon(Icons.star_rounded, color: Color(0xFF9C7BFF)),
              title: Text((sn[u] ?? u).toString()),
              subtitle: Text('Supervisor${sa[u] is num ? '  since ${_dt((sa[u] as num).toInt())}' : ''}', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: iOwn // powers only go down: a supervisor can't remove another supervisor
                  ? TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        room.update({'sups': FieldValue.arrayRemove([u])});
                      },
                      child: const Text('Remove'))
                  : null,
            ),
          if (list.isNotEmpty) const Padding(padding: EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('Admins', style: TextStyle(color: kGold, fontWeight: FontWeight.w800))),
        ];
      })(),
      for (final u in list)
        ListTile(
          leading: const Icon(Icons.shield_rounded, color: kGold),
          subtitle: (((info['adminsAt'] as Map?) ?? const {})[u] is num)
              ? Text('Admin since ${_dt((((info['adminsAt'] as Map?) ?? const {})[u] as num).toInt())}', style: const TextStyle(color: kSub, fontSize: 12))
              : null,
          title: Text((((info['adminNames'] as Map?) ?? const {})[u] ?? u).toString()),
          trailing: TextButton(
            onPressed: () {
              Navigator.pop(context);
              room.update({'admins': FieldValue.arrayRemove([u])});
            },
            child: const Text('Remove'),
          ),
        ),
    ]);
  }

  Future<void> _blacklist() async {
    final list = Me.isOwner ? ((info['black'] as List?) ?? const []).map((e) => e.toString()).toList() : const <String>[];
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await loadBlocked();
    if (!mounted) return;
    final nAll = list.length + blockedUsers.length +
        ((info['kicks'] as Map?) ?? const {}).values.where((v) => v is num && (v == 0 || v > nowMs)).length +
        ((info['mutes'] as Map?) ?? const {}).values.where((v) => v is Map && (((v['until'] as num?) ?? 0) == 0 || ((v['until'] as num?) ?? 0) > nowMs)).length;
    showListSheet(context, Me.isOwner ? 'Blacklist ($nAll)' : 'Kicked out', [
      if (Me.isOwner) ListTile(
        leading: const Icon(Icons.block_rounded, color: Color(0xFFFF6B6B)),
        title: const Text('Kick someone from the mic'),
        onTap: () {
          Navigator.pop(context);
          showListSheet(context, 'Kick and block', [
            for (var i = 0; i < nSeats; i++)
              if (seats[i] != null && seats[i]!['uid'] != null && seats[i]!['uid'] != myUid && seats[i]!['uid'] != info['ownerId'])
                ListTile(
                  leading: Avatar((seats[i]!['name'] ?? '?').toString(), pic: (seats[i]!['pic'] ?? '').toString(), size: 34),
                  title: Text((seats[i]!['name'] ?? '').toString()),
                  onTap: () {
                    final u = seats[i]!['uid'];
                    Navigator.pop(context);
                    if (i >= 0) unawaited(freeSeat(seatsCol.doc('$i'), u.toString()));
                    room.update({'black': FieldValue.arrayUnion([u]), 'blackNames.$u': seats[i]!['name'] ?? '', 'blackAt.$u': DateTime.now().millisecondsSinceEpoch});
                    logMod('blocked from room', {...seats[i]!}, room: widget.roomId);
                    toast(context, 'Blocked from this room');
                  },
                ),
          ]);
        },
      ),
      // FULL list: everyone kicked out (still running) and every mic turned off, each with Remove
      ...(() {
        final now = DateTime.now().millisecondsSinceEpoch;
        final kn = (info['kickNames'] as Map?) ?? const {};
        final kicks = ((info['kicks'] as Map?) ?? const {}).entries.where((e) => e.value is num && ((e.value as num) == 0 || (e.value as num) > now)).toList();
        final mutes = ((info['mutes'] as Map?) ?? const {}).entries.where((e) {
          final m = e.value;
          final un = m is Map ? (m['until'] as num?) ?? 0 : 0;
          if (m is Map && ((m['by'] as num?) ?? 1) > _micRank) return false; // turned off by somebody higher
          return un == 0 || un > now;
        }).toList();
        return <Widget>[
          if (kicks.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('Kicked out (${kicks.length})', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
          for (final e in kicks)
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Color(0xFFFF8A65)),
              title: Text((kn[e.key] ?? e.key).toString()),
              subtitle: Text(kickText((e.value as num).toInt()), style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(
                onPressed: () async {
                  Navigator.pop(context);
                  Guard.post('/ban/rkick', {'room': widget.roomId, 'uid': e.key, 'remove': true}).catchError((_) => <String, dynamic>{});
                  // say "removed" only when the server really saved it (it said so even when saving failed)
                  String? bad;
                  try {
                    await room.update({'kicks.${e.key}': FieldValue.delete(), 'kickNames.${e.key}': FieldValue.delete()}).timeout(const Duration(seconds: 12));
                  } catch (x) {
                    bad = x is FirebaseException ? x.code : 'no answer from server';
                  }
                  if (mounted) toast(this.context, bad == null ? 'Kick removed' : 'Kick NOT removed: $bad');
                },
                child: const Text('Remove'),
              ),
            ),
          if (mutes.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('Mic off (${mutes.length})', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
          for (final e in mutes)
            ListTile(
              leading: const Icon(Icons.mic_off_rounded, color: Color(0xFFFF6B6B)),
              title: Text(((e.value is Map ? (e.value as Map)['name'] : null) ?? e.key).toString().isEmpty ? e.key.toString() : (e.value as Map)['name'].toString()),
              subtitle: Text(kickText(((e.value as Map)['until'] as num? ?? 0).toInt()), style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  room.update({'mutes.${e.key}': FieldValue.delete()}).catchError((_) {});
                  toast(context, 'Mic on again');
                },
                child: const Text('Remove'),
              ),
            ),
          if (list.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('Blocked from room (${list.length})', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
        ];
      })(),
      for (final u in list)
        ListTile(
          leading: const Icon(Icons.person_off_rounded),
          title: Text((((info['blackNames'] as Map?) ?? const {})[u] ?? u).toString()),
          subtitle: (((info['blackAt'] as Map?) ?? const {})[u] is num)
              ? Text('Blocked ${_dt((((info['blackAt'] as Map?) ?? const {})[u] as num).toInt())}', style: const TextStyle(color: kSub, fontSize: 12))
              : null,
          trailing: TextButton(
            onPressed: () {
              Navigator.pop(context);
              room.update({'black': FieldValue.arrayRemove([u])});
            },
            child: const Text('Unblock'),
          ),
        ),
      // "Block" on a person's card is another thing (only I do not see the messages): shown here too, else nobody finds it
      if (blockedUsers.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 2), child: Text('Blocked only for me (${blockedUsers.length})', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
      for (final e in blockedUsers.entries.toList())
        ListTile(
          leading: const Icon(Icons.speaker_notes_off_rounded),
          title: Text(e.value),
          subtitle: Text('ID ${e.key}', style: const TextStyle(color: kSub, fontSize: 12)),
          trailing: TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await unblockUser(e.key);
              if (!mounted) return;
              setState(() {});
              toast(context, '${e.value} unblocked');
            },
            child: const Text('Unblock'),
          ),
        ),
      if (Me.isOwner)
        ListTile(
          leading: const Icon(Icons.list_alt_rounded, color: kGold),
          title: const Text('Banned IDs, phones and all rooms'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () {
            Navigator.pop(context);
            Navigator.push(context, MaterialPageRoute(builder: (_) => const AllBlocksPage()));
          },
        ),
    ]);
  }

  /// "Exit room" on the notification: leave the seat and the room, mic is freed.
  void _exitFromNotification() {
    final s = mySeat;
    if (s != null) unawaited(freeSeat(seatsCol.doc('$s'), myUid));
    _outOfRoom(); // out of the people list too (app cleared from recents / Exit on the notification)
    // really leave (owner 27 Dec: IDs stayed in the room after leaving). maybePop only MINIMIZED the room here, and the
    // minimized room went on saying "I'm still here". The page's own timer stops now too, not only when the page is gone.
    _hb?.cancel();
    if (mounted) _exit();
  }

  /// anyone sitting on a mic counts as a member too (older app versions don't say "here")
  void _mergeSeated() {
    var add = false;
    for (final x in seats) {
      if (x == null || x['uid'] == null || x['ghost'] == true) continue;
      if (!members.any((m) => m['uid'] == x['uid'])) {
        members.add(Map<String, dynamic>.from(x));
        add = true;
      }
    }
    if (add && mounted) setState(() {});
  }

  /// this person's power in THIS room: 'Owner', 'Admin', 'Sup' or null
  String? _roomRole(Map<String, dynamic> d) {
    final u = (d['uid'] ?? '').toString();
    if (u.isEmpty) return null;
    // the app owner (143) already wears the big Owner badge: no extra room-owner gem after his name
    if ((d['sid'] ?? '').toString() == '143') return null;
    if (u == info['ownerId']) return 'Owner';
    // supervisor first: it is the higher power when someone is both
    if (((info['sups'] as List?) ?? const []).contains(u)) return 'Sup';
    if (((info['admins'] as List?) ?? const []).contains(u)) return 'Admin';
    return null;
  }

  /// a person's picture on a mic: the same size as an empty mic seat (sitting down never makes the mic bigger)
  Widget _seatPic(Map<String, dynamic> d, double sz) => SizedBox(
      width: sz,
      height: sz,
      child: Center(child: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: sz * kSeatPic, ring: false))); // no yellow ring

  /// small shiny gem badge for the room power (owner / admin / supervisor), shown after the name
  Widget _roomRoleLogo(String r) => RoleGem(r);

  /// the room announcement as the first chat line
  Widget _noticeLine(String note) => Align(
        // the room announcement like his reference: one teal pill with a small icon, no title
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [Color(0xFF2F8FD0), Color(0xFF2BB5A8)]),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.campaign_rounded, size: 22, color: Color(0xFFB8FF6A)),
            const SizedBox(width: 8),
            Flexible(child: Text(note, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800, height: 1.25))),
          ]),
        ),
      );

  /// the shared state of the room video ({} when it belongs to an older video)
  Map<String, dynamic> get _videoSt {
    final m = info['videoSt'];
    return m is Map && m['u'] == info['video'] ? Map<String, dynamic>.from(m) : {};
  }

  /// one person pauses, moves or changes the volume: it happens on every phone
  void _videoSet(double pos, bool stop, int vol) => room.update({
        'videoAt': FieldValue.serverTimestamp(),
        'videoSt': {'u': info['video'], 'pos': pos, 'stop': stop, 'vol': vol},
      }).catchError((_) {});

  /// Video: room owner / admin puts a YouTube (or any video) link; everyone in the room gets a Watch button
  Future<void> _shareVideo() async {
    final cur = (info['video'] ?? '').toString();
    if (!_boss) {
      if (cur.isEmpty) {
        toast(context, 'No video in this room right now');
      } else {
        toast(context, 'Video is playing at the top of the room');
      }
      return;
    }
    // YouTube and other video / song sites open right inside the app: pick a video, it plays for the room
    final link = await pickRoomVideo(context, playing: cur.isNotEmpty);
    if (link == null) return;
    final l = link.trim();
    try {
      await room.update({
        'video': l, 'videoBy': Me.name, 'videoAt': FieldValue.serverTimestamp(),
        'videoSt': {'u': l, 'pos': 0, 'stop': false, 'vol': _videoSt['vol'] ?? 70},
      });
      if (l.isNotEmpty) _say('text', 'is playing a video in the room');
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  /// room owner / admin: wipe the room chat for everyone (old lines disappear on every phone)
  Future<void> _clearChat() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Clear room chat?'),
        content: const Text('The chat is cleared for everyone in this room.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok != true) return;
    final ids = [for (final m in msgs) (m['_id'] ?? '').toString()];
    ChatRule.wipe(widget.roomId, ids);
    if (mounted) setState(_dropCleared);
    try {
      await room.update({'chatClear': FieldValue.serverTimestamp()});
      if (mounted) toast(context, 'Room chat cleared');
    } catch (e) {
      ChatRule.unwipe(widget.roomId, ids);
      if (mounted) toast(context, 'Not cleared: $e');
    }
  }

  /// take the newest clear from the room's data and drop what is older (call inside setState)
  void _dropCleared() {
    ChatRule.note(widget.roomId, info['chatClear']);
    msgs.removeWhere((m) => !ChatRule.shows(widget.roomId, (m['_id'] ?? '').toString(), m['at'], owner: Me.isOwner));
  }

  /// people inside the room now (members list under the close button)
  List<Map<String, dynamic>> members = [];

  /// seats, mic waves and buttons take the room theme's colour (like AYOME themes)
  Color get _acc => roomAccent((info['theme'] ?? '').toString()) ?? Skin.s.accent;

  Map<String, Map<String, dynamic>> _hereDocs = {};
  final _hereSeen = <String, (int, DateTime)>{};
  static const _hereGone = 460; // seconds without a mark = gone
  int _myMark = 0;
  DateTime _myMarkAt = DateTime(2020);

  /// who is really inside: gone once their "here" mark has not changed for 75 s on THIS phone's clock
  void _rebuildMembers() {
    final now = DateTime.now();
    final list = <Map<String, dynamic>>[];
    // my own mark does not come back from the server: MY line hangs (weak internet, phone slept) - nobody is hidden for that
    final my = _hereDocs[myUid]?['at'];
    if (my is Timestamp && my.millisecondsSinceEpoch != _myMark) {
      _myMark = my.millisecondsSinceEpoch;
      _myMarkAt = now;
    }
    final lineOk = now.difference(_myMarkAt).inSeconds < 240;
    for (final e in _hereDocs.entries) {
      final v = e.value;
      if (e.key != myUid && kickedUntil(info, e.key) != null && (v['sid'] ?? '').toString() != '143') continue; // kicked: gone from the list at once
      if (v['ghost'] == true) continue; // hidden owner: never in the members list or count (not even on his own phone)
      if (e.key != myUid) {
        final at = v['at'];
        final mark = at is Timestamp ? at.millisecondsSinceEpoch : -1;
        final prev = _hereSeen[e.key];
        // last "I'm here" older than 10 min (marks come every 2 min) = left long ago: never listed, and the
        // leftover is cleaned up (owner 21 Dec: IDs from 2 days ago were still in the members list)
        // Owner 28 Dec: IDs hid and came back again and again. A mark comes every 210 s and one late mark was already enough
        // (330 s); now two may be missing. The phone's own clock is not asked any more: a wrong one hid everybody.
        if (_srvMs - mark > _hereGone * 1000 && mark > 0) continue; // left long ago by the server's own time
        if (prev == null) {
          _hereSeen[e.key] = (mark, now);
        } else if (prev.$1 != mark) {
          _hereSeen[e.key] = (mark, now);
        } else if (lineOk && Beat.works(300) && now.difference(prev.$2).inSeconds > _hereGone) {
          continue;
        }
      }
      list.add({...v, 'uid': e.key});
    }
    list.sort((a, b) => tierOf(b).compareTo(tierOf(a)));
    if (mounted) setState(() => members = list);
    _mergeSeated();
  }

  void _inRoomMark() {
    if (myUid.isEmpty) return;
    room.collection('here').doc(myUid).set({
      ...myPublic(),
      if (!Me.hidden) ...myTags(),
      'at': FieldValue.serverTimestamp(),
      if (Me.hidden) 'ghost': true,
    }).then((_) => Beat.ok(), onError: (_) {});
  }

  void _outOfRoom() {
    if (myUid.isEmpty) return;
    room.collection('here').doc(myUid).delete().catchError((_) {});
  }

  /// tap the members pill: everyone inside, with picture, name, ID; tap one = their card
  void _showMembers() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1426),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Members in room (${members.length})', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: members.length,
                itemBuilder: (_, i) {
                  final m = members[i];
                  final onSeat = seats.any((x) => x != null && x['uid'] == m['uid']);
                  return ListTile(
                    leading: Avatar((m['name'] ?? '?').toString(), pic: (m['pic'] ?? '').toString(), size: 42),
                    title: Row(children: [
                      Flexible(child: ShinyName((m['name'] ?? '').toString(), font: (m['nf'] ?? '').toString(), tier: tierOf(m), size: 16)),
                      if (_roomRole(m) != null) ...[const SizedBox(width: 4), _roomRoleLogo(_roomRole(m)!)],
                    ]),
                    subtitle: Text('ID ${m['sid'] ?? ''}${onSeat ? '  ·  on mic' : ''}', style: const TextStyle(color: kSub, fontSize: 12)),
                    trailing: _dots(c, m),
                    onTap: () {
                      Navigator.pop(c);
                      final si = seats.indexWhere((x) => x != null && x['uid'] == m['uid']);
                      if (si >= 0) {
                        _tapSeat(si); // on a mic: the full seat card with every power
                        return;
                      }
                      showUserCard(context, m, extra: _cardPowers(m));
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// App left: my seat is freed and the voice is already off (Rtc.goBackground). Mic stays muted.
  void _away() {
    // app left: keep my seat and the room sound; only my mic is muted (and shows muted to everyone)
    if (muted || !Rtc.micMuted) return; // the mic stays open while the app is away (Rtc.goBackground)
    muted = true;
    final s = mySeat;
    if (s != null) seatsCol.doc('$s').update({'muted': true}).catchError((_) {});
    if (mounted) setState(() {});
  }

  /// App opened again: listen only; to talk, take a seat and tap the mic yourself.
  void _back() {
    if (Rtc.video) return; // a live is open over this room: leave its voice alone
    _inRoomMark();
    // the mic is as it was when I left the app (owner 25 Dec): open stays open, muted stays muted
    if (muted != Rtc.micMuted && Rtc.channel == 'room_${widget.roomId}' && mySeat != null && !_lockMuted) {
      muted = Rtc.micMuted;
      seatsCol.doc('$mySeat').update({'muted': muted}).catchError((_) {});
      if (mounted) setState(() {});
    }
    if (Rtc.channel != 'room_${widget.roomId}' && mounted) _voice(onSeat: mySeat != null);
  }

  /// the app owner muted me: I do not hear this room either, until he opens it again or the time is over (owner 1 Jan)
  void _hearCheck() => unawaited(Rtc.setDeaf('room_${widget.roomId}', Me.isOwner ? null : deafUntil(info, myUid)));

  bool _wasDeaf = false;
  void _deafNews() {
    if (!mounted || _left) return;
    final d = Rtc.deafIn('room_${widget.roomId}');
    if (d != _wasDeaf) toast(context, d ? 'The app owner muted you: no mic and no room sound' : 'You can hear the room again');
    setState(() => _wasDeaf = d);
  }

  /// the call ended and the room's voice connected by itself
  void _voiceOn() {
    if (!mounted) return;
    setState(() => voiceNote = '');
    if (!roomSound) Rtc.roomSound(false);
  }

  Future<void> _voice({bool onSeat = false}) async {
    // back from another app on my seat: join again as a speaker (still muted - I tap the mic to talk)
    final err = await Rtc.joinVoice('room_${widget.roomId}', onSeat: onSeat);
    if (mounted) setState(() => voiceNote = err ?? '');
  }

  void _onMsgs(QuerySnapshot<Map<String, dynamic>> q) {
    if (!mounted) return;
    final fresh = <Map<String, dynamic>>[];
    for (final d in q.docs) {
      if (!seen.contains(d.id)) {
        seen.add(d.id);
        // older lines that only arrive now (first list came from the phone's cache, the server sends the
        // rest a moment later) are NOT new: no old entry strips / gift shows / joins for anyone (owner 21 Dec)
        final fat = d.data()['at'];
        final oldOne = !_restored && fat is Timestamp && fat.toDate().isBefore(_cameIn.subtract(const Duration(seconds: 5)));
        if (oldOne) _oldIds.add(d.id);
        if (!firstMsgs && !oldOne) {
          fresh.add({...d.data(), 'pic': _picOf(d.data())});
          final sm = d.data();
          // what someone on a mic writes shows in a small bubble over their mic for 8 seconds
          if (sm['type'] == 'text' && sm['uid'] != null && (sm['text'] ?? '').toString().isNotEmpty && (kMicChatBubble || sm['bub'] == true)) {
            final u = sm['uid'].toString();
            _said[u] = ((sm['text']).toString(), DateTime.now());
            Future.delayed(const Duration(seconds: 8, milliseconds: 100), () {
              if (mounted) setState(() {});
            });
          }
          final dm = d.data();
          final ms = ((dm['mentions'] as List?) ?? const []).map((e) => e.toString());
          if (ms.contains(Me.shownId) && dm['sid'] != Me.shownId) {
            scheduleMicrotask(() {
              if (mounted) toast(context, '${dm['name'] ?? 'Someone'} mentioned you: ${dm['text'] ?? ''}');
            });
          }
        }
        if (firstMsgs && !_restored) _oldIds.add(d.id); // already there when I came in = old chat (not after Minimize)
      }
    }
    firstMsgs = false;
    setState(() {
      // only what was said after I entered (old messages of people who already left stay hidden);
      // a person's repeated "joined the room" lines show once (the newest)
      final list = <Map<String, dynamic>>[];
      final joined = <String>{};
      for (final d in q.docs) {
        final m = d.data();
        // cleared lines never come back, everybody's chat starts fresh on every entry (no old lines, no old joins),
        // Minimize keeps the stay; only the app owner sees everything (chatrule.dart)
        if (!ChatRule.shows(widget.roomId, d.id, m['at'], owner: Me.isOwner, old: _oldIds.contains(d.id))) continue;
        // the owner sees every entry (A to Z); others see a person's repeated joins once
        if (m['type'] == 'join' && !Me.isOwner) {
          final who = (m['uid'] ?? m['sid'] ?? m['name'] ?? '').toString();
          if (!joined.add(who)) continue;
        }
        if (m['cg'] == true && !kCustomGift.containsKey((m['gift'] ?? '').toString())) {
          CustomGifts.fetch((m['gift'] ?? '').toString()).then((ok) {
            if (mounted && ok) setState(() {});
          });
        }
        list.add({...m, '_id': d.id});
      }
      _putGone(list);
      msgs
        ..clear()
        ..addAll(list.reversed);
    });
    for (final m in fresh.reversed) {
      if (!Guard.justNow(m['at'])) continue; // not played now: no show
      if (m['type'] == 'gift') _playGift(m);
      if (m['type'] == 'join' && !(m['uid'] == myUid && _myJoinShown)) _playJoin(m);
      // a CP card was played on me: I get the CP too (both sides), celebration for everyone
      // a CP card was played: the love card shows on everyone's screen while the other person decides
      if (m['type'] == 'cpreq' && RoomFx.on('aCp')) {
        late Widget lc;
        lc = CpLoveCard(
          key: ValueKey('cpq${fxKey++}'),
          fromName: (m['name'] ?? '').toString(), fromPic: (m['pic'] ?? '').toString(),
          toName: (m['targetName'] ?? '').toString(), toPic: (m['targetPic'] ?? '').toString(),
          type: (m['cpType'] ?? 'Couple').toString(),
          onDone: () {
            if (mounted) setState(() => luckyFx.remove(lc));
          },
        );
        setState(() => luckyFx.add(lc));
      }
      if (m['type'] == 'cp') {
        // who has it now is said by the answer to my card (cpreq.dart), never by a chat line
        if (RoomFx.on('aCp')) showCpCelebration(context, (m['cpWith'] ?? '').toString(), (m['targetName'] ?? '').toString(), (m['cpType'] ?? 'Couple').toString());
      }
      if (m['type'] == 'kick' && m['target'] == myUid) {
        toast(context, '${m['name'] ?? 'Someone'} kicked you out of the room');
        _exit();
        return;
      }
    }
  }

  Offset? _centerOf(GlobalKey k) {
    final ob = overlayKey.currentContext?.findRenderObject() as RenderBox?;
    final rb = k.currentContext?.findRenderObject() as RenderBox?;
    if (ob == null || rb == null || !rb.attached) return null;
    return ob.globalToLocal(rb.localToGlobal(rb.size.center(Offset.zero)));
  }

  final _winKey = GlobalKey<WinStripState>();
  final _tabsKey = GlobalKey();

  /// the free place right of the All / Chat / Gifts tabs: its left end, in the middle of that row
  Offset? _besideTabs() {
    final ob = overlayKey.currentContext?.findRenderObject() as RenderBox?;
    final rb = _tabsKey.currentContext?.findRenderObject() as RenderBox?;
    if (ob == null || rb == null || !rb.attached) return null;
    return ob.globalToLocal(rb.localToGlobal(Offset(rb.size.width + 6, rb.size.height / 2)));
  }

  final _streamKey = GlobalKey<LuckyStreamLayerState>();

  /// owner 28 Dec: every gift plays under the mics, also under 15 of them. The line below the last row.
  double _underMics(double h, [double names = 30]) {
    var y = 0.0;
    for (var i = 0; i < nSeats; i++) {
      final c = _centerOf(seatKeys[i]), rb = seatKeys[i].currentContext?.findRenderObject() as RenderBox?;
      if (c != null && rb != null) y = max(y, c.dy + rb.size.height / 2);
    }
    return min(y + names, h * .66); // below the names under the pictures
  }
  /// Play a CP card from the gift panel's Bag: it is a REQUEST - a love card shows on everyone's screen,
  /// the other person gets Accept / Reject (even outside the room); the CP starts only after Accept.
  /// Only ONE love (Couple) CP each; Brother / Sister / Best Friend ... are unlimited, and no CP ends another one.
  Future<void> _playCpCard(List<Object> card, Map<String, dynamic> to) async {
    final key = card[0] as String, type = card[5] as String;
    if (Me.cards(key) <= 0) return;
    final name = (to['name'] ?? '').toString();
    final no = CpReq.whyNot(type, to);
    if (no.isNotEmpty) {
      toast(context, no);
      return;
    }
    if (await CpReq.waits('${to['uid']}', type)) {
      if (mounted) toast(context, '$name has not answered your ${cpTitle(type)} card yet');
      return;
    }
    if (!mounted || Me.cards(key) <= 0) return;
    Me.bag[key] = Me.cards(key) - 1; // given back if they say no
    await Me.save();
    await CpReq.send(toUid: (to['uid'] ?? '').toString(), toName: name, type: type, card: key, toId: '${to['sid'] ?? ''}');
    await _say('cpreq', '${Me.name} sent a $type CP card to $name', {
      'target': (to['uid'] ?? '').toString(), 'targetName': name, 'targetPic': (to['pic'] ?? '').toString(), 'cpType': type,
    });
    if (mounted) toast(context, 'CP card sent - waiting for $name to accept');
  }

  /// A chat line with the CP its writer has now: one that ended goes off the old lines too
  Map<String, dynamic> _cpNow(Map<String, dynamic> m) {
    if ('${m['cp'] ?? ''}'.isEmpty) return m;
    if (m['uid'] == myUid) return m; // mine: badgeLine knows
    final cp = cpOnLine(m, [for (final s in seats) if (s != null) s, {'uid': myUid, 'name': Me.name, ...myTags()}, ...msgs.reversed]);
    return {...m, 'cp': cp, 'cps': [if (cp.isNotEmpty) cp], 'cpu': const []};
  }

  String _lastGift = '';
  int _lineN = 0;
  DateTime _lastGiftAt = DateTime(2000);

  void _playGift(Map<String, dynamic> m) {
    // a gift somebody made: get its picture first, then play it
    if (m['cg'] == true && !kCustomGift.containsKey((m['gift'] ?? '').toString())) {
      CustomGifts.fetch((m['gift'] ?? '').toString()).then((ok) {
        if (mounted && ok) _playGift(m);
      });
      return;
    }
    final price = giftByName((m['gift'] ?? '').toString()).price;
    final show = RoomFx.gift(price, byMe: m['uid'] == myUid); // its animation (and the sound that belongs to it)
    // rocket: launches from the bottom over the whole room screen (worldwide only gets the top banner)
    if (show && (m['gift'] ?? '').toString().toLowerCase().contains('rocket') && !(giftByName((m['gift'] ?? '').toString())?.pic.startsWith('ga_') ?? false)) {
      final ov = Overlay.of(context);
      late OverlayEntry r;
      r = OverlayEntry(builder: (_) => RocketLaunch(onDone: () => r.remove()));
      ov.insert(r);
    }
    final ob = overlayKey.currentContext?.findRenderObject() as RenderBox?;
    final size = ob?.size ?? MediaQuery.of(context).size;
    final uids = ((m['toUids'] ?? const []) as List).map((e) => e.toString()).toSet();
    final targets = <Offset>[];
    final people = <LuckyTo>[]; // who gets it, with the place of the seat
    Offset? fromAt; // the seat of the one who plays it: lucky gifts come out of there
    for (var i = 0; i < nSeats; i++) {
      final d = seats[i];
      if (d != null && '${d['uid'] ?? ''}'.isNotEmpty && '${d['uid']}' == '${m['uid']}') fromAt = _centerOf(seatKeys[i]);
      if (d != null && uids.contains((d['uid'] ?? '').toString())) {
        final c = _centerOf(seatKeys[i]);
        people.add((name: (d['name'] ?? '').toString(), pic: (d['pic'] ?? '').toString(), at: c));
        if (c != null) targets.add(c);
      }
    }
    final to = (m['to'] ?? '').toString();
    final combo = ii(m['combo'], 1);
    // every gift also shows in the small banner of the trophy row
    if (RoomFx.on('fGift')) _winKey.currentState?.add(WinItem(
      name: (m['name'] ?? '').toString(),
      pic: (m['pic'] ?? '').toString(),
      gift: giftByName((m['gift'] ?? '').toString()),
      count: ii(m['count'], 1),
      to: to,
      toPic: people.isEmpty ? '' : people.first.pic,
    ));
    final lk = RoomFx.on('fLucky');
    if (!show) {
      // no animation, but what a lucky gift won still shows
      if (lk && ii(m['won'], 0) > 0) _streamKey.currentState?.plate((m['name'] ?? '').toString(), (m['pic'] ?? '').toString(), ii(m['won'], 0), ii(m['wx'], 0), max(_underMics(size.height, 9), (_besideTabs()?.dy ?? 0) + 16));
      return;
    }
    final k = fxKey++;
    final gname = (m['gift'] ?? '').toString();
    // fast / boost plays of the same gift: no new big show - each one flies straight to the person,
    // so many quick plays make a whole line of gifts going to the seat
    final now = DateTime.now();
    final gg = giftByName(gname);
    // lucky gifts: only the line flying to the person (no big show);
    // big animated gifts: only their animation (no sticker flying to the DP);
    // all other gifts: play in the lower part of the screen
    final lucky = gg.tab == 'Lucky';
    final animated = !lucky && (giftIsLuxury(gg) || giftAnimPath(gg) != null);
    // custom gifts have their own picture (not one of the app): they keep the old line
    final film = kTallGift.containsKey(gg.pic); // a whole-screen film, also when it is cheap: nothing is drawn over it
    final line = !film && gg.tab != 'Custom' && gg.price < kWorldGiftPrice && gname == _lastGift && now.difference(_lastGiftAt).inMilliseconds < 4000;
    final quick = lucky || line || (flyFx.isNotEmpty && gname == _lastGift && now.difference(_lastGiftAt).inMilliseconds < 4000);
    _lastGift = gname;
    _lastGiftAt = now;
    // one tap = one gift, quick taps = a line of big gifts, in the middle it parts to every chosen mic (as in AFFI Ludo)
    final beside = _besideTabs();
    if (lucky || line || (!kVibe && isSmallGift(gg))) {
      _streamKey.currentState?.play(
        gift: gg,
        from: (m['name'] ?? '').toString(),
        fromPic: (m['pic'] ?? '').toString(),
        to: people.isEmpty && to.isNotEmpty ? [(name: to, pic: '', at: null)] : people,
        count: ii(m['count'], 1),
        combo: combo,
        won: lk ? ii(m['won'], 0) : 0,
        times: ii(m['wx'], 0),
        // right under the names (owner 28 Dec), but below the row of the tabs: there stands who sent it (owner 1 Jan)
        under: max(_underMics(size.height, 9), beside == null ? 0 : beside.dy + 16),
        line: beside,
        fromAt: fromAt,
      );
      return;
    }
    late Widget w;
    // lucky / quick plays: like petals - the first ones small, every next one in the line a bit smaller
    final lineScale = lucky ? max(0.25, 0.38 - 0.03 * _lineN) : (quick ? max(0.45, 1 - 0.1 * _lineN) : 1.0);
    w = GiftFly(
      key: ValueKey('g$k'),
      quick: quick,
      scale: lineScale,
      top: _underMics(size.height, -36), // the big gifts touch the last mics a little (owner 28 Dec)
      line: beside,
      gift: giftByName(gname),
      label: '${m['name'] ?? ''} → ${to.isEmpty ? 'room' : to}  x${ii(m['count'], 1)}${combo > 1 ? '  combo x$combo' : ''}',
      show: lucky
          ? Offset(size.width / 2, size.height * 0.78)
          : Offset(size.width / 2, giftByName(gname).price >= kWorldGiftPrice ? size.height * 0.5 : size.height * 0.72), // worldwide: middle of the whole screen; the rest just under the mics, touching them
      targets: const <Offset>[], // the flight to the mics is drawn by LuckyBurst (stars from one big gift)
      onDone: () {
        if (mounted) setState(() => flyFx.remove(w));
      },
    );
    // owner 20 Dec (his reference videos): every gift except the worldwide ones shows how many were played
    // as a big shiny 3D number (many = the gift piles up over the screen); lucky gifts also show the times
    // multiplier and the coins won
    final total = ii(m['count'], 1) * combo;
    final won = lk ? ii(m['won'], 0) : 0;
    if (!film && gg.price < kWorldGiftPrice && (lucky || total > 1 || won > 0)) {
      late Widget lb;
      lb = LuckyBurst(
        key: ValueKey('lb$k'),
        gift: gg,
        name: (m['name'] ?? '').toString(),
        count: total,
        won: won,
        times: ii(m['wx'], 0),
        targets: targets,
        onDone: () {
          if (mounted) setState(() => luckyFx.remove(lb));
        },
      );
      setState(() {
        luckyFx.clear(); // the newest count replaces the old one
        luckyFx.add(lb);
      });
    }
    // quick plays leave one after another (gift behind gift), so they make a line instead of one pile
    _lineN = quick ? (_lineN + 1) % 3 : 0;
    final wait = Duration(milliseconds: 260 * _lineN);
    void go() {
      if (!mounted) return;
      setState(() {
        // one big show at a time (no double lion / double car on top of each other); quick plays join the line
        if (!quick) flyFx.clear();
        // at most 3 flying at once: a long column of gifts over the mics looked messy
        while (flyFx.length >= 3) {
          flyFx.removeAt(0);
        }
        flyFx.add(w);
      });
    }
    if (wait == Duration.zero) {
      go();
    } else {
      Future.delayed(wait, go);
    }
  }

  void _playJoin(Map<String, dynamic> m) {
    // I turned off other people's entries (My entries): nothing plays for me (my own still shows)
    if (Me.opts['seeEntries'] == false && m['uid'] != myUid) return;
    final k = fxKey++;
    late Widget w;
    final wl = LvSeen.of(m, 'wl');
    void done() {
      if (mounted) setState(() => banners.remove(w));
    }
    // from level 18: the straight level strip (DP inside, darker and fiercer every 10 levels)
    final showSlide = m['nostrip'] != true && (entryTierFor(wl) > 0 || tierOf(m) > 0); // under level 18 only VIPs get a slide; the person can turn theirs off
    // VIP / SVIP: their own banner from his art (comes with the VIP / SVIP level)
    final vt = vipEntryArt(tierOf(m));
    w = vt > 0
        ? VipEntryStrip(key: ValueKey('j$k'), name: (m['name'] ?? '').toString(), pic: _picOf(m), tier: tierOf(m), onDone: done)
        : entryTierFor(wl) > 0
        ? EntryStrip(key: ValueKey('j$k'), name: (m['name'] ?? '').toString(), pic: _picOf(m), level: wl, vip: tierOf(m), onDone: done)
        : EntryBanner(key: ValueKey('j$k'), name: (m['name'] ?? '').toString(), tier: tierOf(m), onDone: done);
    if (showSlide && RoomFx.on('fJoin')) {
      setState(() {
        // one entry strip at a time: the new one replaces the old (no pile of "joined" strips over the chat)
        banners.removeWhere((b) => b is EntryStrip || b is EntryBanner || b is VipEntryStrip);
        banners.add(w);
      });
    }
    final t = tierOf(m);
    final sh = entrySheet((m['car'] ?? '').toString(), t > 10 ? t - 10 : 0, vip: t > 0 && t <= 10 ? t : 0);
    if (sh != null && RoomFx.on('aCar')) {
      fx.clear(); // never two cars at once
      late Widget e;
      e = SheetFx(
          key: ValueKey('e$k'),
          name: sh,
          label: '${m['name'] ?? ''} arrived',
          onDone: () {
            if (mounted) setState(() => fx.remove(e));
          });
      setState(() => fx.add(e));
    }
  }

  String _lastRain = '';
  VoidCallback? _musicMarkOff;

  /// my share of an opened rocket box: one of the things in it, everybody another one, now and then coins. Everyone in the
  /// room sees that rocket fly first (Menu > Sound and Animation, Treasure Rocket off: only the box).
  Future<void> _rocketShare(int box, String by) async {
    final got = drawRain(box);
    got.give();
    Me.save();
    Ledger.log('Reward', 'Rocket box: ${got.text}', coins: got.slot == 'coins' ? got.n : 0);
    if (RoomFx.on('aRocket') && !appHidden) await RocketFlight.play(context, box);
    if (!mounted) return;
    showBoxPrizes(context, box, [got], title: '$by opened Rocket ${box + 1} - your gift');
  }

  // Chat lines carry a SMALL picture (owner 21 Dec: rooms opened empty on slow internet - every line had the full
  // moving DP inside, 60 lines = many MB before the room showed). The full DP comes from the seat / members list.
  static String _miniOf = '', _mini = '';
  /// the small picture when it is at hand, without waiting
  static String? get _picNow => Me.pic.length < 4000 ? Me.pic : (_miniOf == Me.pic ? _mini : null);
  static Future<String> _smallPic() async {
    // every chat line carries this picture to every phone: very small (owner 26 Dec: slow on weak internet)
    if (Me.pic.length < 4000) return Me.pic;
    final t = Me.pic;
    if (_miniOf == t) return _mini;
    try {
      final m = await MoveDp.tiny(t, 64);
      if (m.isEmpty || m.length >= t.length) return t;
      _miniOf = t;
      return _mini = m;
    } catch (_) {
      return t;
    }
  }

  Future<void> _say(String type, String text, [Map<String, dynamic> extra = const {}]) async {
    if (Cloud.user == null) return;
    // hidden owner: nothing at all goes out (no join, chat, gift, admin or kick messages)
    if (Me.hidden) {
      if (type == 'text' && mounted) toast(context, 'Hidden mode: nobody can see your messages');
      return;
    }
    missionStep(type == 'text' ? 'chat' : type); // daily missions (join / gift / chat)
    final m = {
      ...myPublic(),
      'pic': _picNow ?? await _smallPic(),
      // owner's switch: his typed message also shows over his mic for 8 s
      if (type == 'text' && Me.isOwner && Me.opts['micBubble'] == true) 'bub': true,
      'type': type,
      'text': text.length > 300 ? text.substring(0, 300) : text,
      ...extra,
      'at': FieldValue.serverTimestamp(),
    };
    try {
      await msgCol.add(m);
    } catch (e) {
      // older server rules may not know the new 'pic' field yet: send without it
      try {
        await msgCol.add(Map.of(m)..remove('pic'));
      } catch (e2) {
        if (mounted) toast(context, 'Not sent: $e2');
      }
    }
  }

  Future<void> _takeSeat(int i) async {
    missionStep('mic');
    if (!_seatsIn) {
      // nobody has told yet who sits here: a tap now hit mics that only looked empty
      final end = Pack.first();
      await _webLook();
      end();
      if (!mounted || _left) return;
      if (!_seatsIn) {
        toast(context, 'The room is still loading - tap again in a moment');
        return;
      }
    }
    final cur = seats[i];
    // a seat holding an old copy of me (not the seat I sit on now) can be taken again
    if (cur != null && cur['uid'] != null && !(cur['uid'] == myUid && _mySeatIdx != i)) return;
    if (ghosts.contains(i) && !Me.isOwner) {
      toast(context, 'This mic is busy - take another one');
      return;
    }
    if (cur != null && cur['ownerLock'] == true && !Me.isOwner) {
      toast(context, 'This mic is locked by the app owner');
      return;
    }
    if (cur != null && cur['locked'] == true && !_boss) {
      toast(context, 'This seat is locked');
      return;
    }
    final old = mySeat;
    // a new seat always starts with the mic OFF - the person taps the mic to talk (never unmuted by itself)
    if (old == null) {
      muted = true;
      Rtc.micMuted = true; // the voice engine also starts with the phone's mic released
    }
    // Only the newest tap counts (owner 23 Dec: changing the mic threw the ID off). Before, the clean-up of an
    // EARLIER change could arrive late on a slow net and delete the mic the person sat on by then.
    final go = ++_seatGo;
    _moving = true;
    _leaving = false;
    try {
      // voice not joined yet (or it dropped)? join as a speaker - but NEVER wait for it before taking the
      // seat (a stuck voice join used to make every seat tap do nothing)
      Future<void>? voiceJoin;
      if (Rtc.channel != 'room_${widget.roomId}') {
        voiceJoin = Rtc.joinVoice('room_${widget.roomId}', onSeat: true).timeout(const Duration(seconds: 10), onTimeout: () => 'Voice is slow - tap the mic again').then((err) {
          if (mounted) setState(() => voiceNote = err ?? '');
        }).catchError((_) {});
      }
      _mySeatIdx = i;
      // a seat whose mic is permanently off: whoever sits there stays muted until a boss opens it
      var off = cur != null && cur['micOff'] == true;
      if (off) {
        _lockMuted = true;
        muted = true;
      }
      final me = myUid;
      Map<String, dynamic> seat(Map<String, dynamic>? v) => {...myPublic(), 'aid': Rtc.myUid, 'muted': muted || _lockMuted || v?['micOff'] == true,
        if (_lockMuted || v?['micOff'] == true) 'lockMute': true, 'locked': false, if (Me.hidden) 'ghost': true,
        if (RoomMusic.playing && !RoomMusic.paused) 'music': true,
        if (v?['micOff'] == true) ...{'micOff': true, 'micOffBy': v!['micOffBy'] ?? 1, 'lockBy': v['micOffBy'] ?? 1}};
      // my ID shows on the new mic at once; the server's answer follows (owner 29 Dec: "Take mic" did nothing)
      final mine = {for (var k = 0; k < kSeats; k++) if (k != i && seats[k]?['uid'] == me) k: seats[k]!};
      _me.sat = (i, {...seat(cur), 'hb': Timestamp.now()}, DateTime.now());
      if (mounted) {
        setState(() {
          for (final k in mine.keys) {
            seats[k] = seatRest(mine[k]);
          }
          seats[i] = _me.sat!.$2;
        });
      }
      // the new mic is taken and the old one emptied in ONE step on the server: nobody ever sees the ID on none or on two
      // mics, nobody is sat upon, and nothing waits on the phone to arrive hours later
      final ref = seatsCol.doc('$i');
      var late = false;
      String? no;
      try {
        no = await seatStep<String?>(seatsCol, ['$i', for (final k in mine.keys) '$k'], (now) {
          final v = now['$i'];
          final no = seatNo(v, me, boss: _boss, owner: Me.isOwner, dead: (x) {
            final hb = x['hb'];
            return (x['sid'] ?? '').toString() != '143' && hb is Timestamp && _longGone(hb.millisecondsSinceEpoch);
          });
          if (no != null) return (no, const {});
          off = v?['micOff'] == true;
          return (null, {
            for (final k in mine.keys)
              if (now['$k']?['uid'] == me) '$k': seatRest(now['$k']),
            '$i': {...seat(v), 'hb': FieldValue.serverTimestamp()},
          });
        }, late: (no) {
          // given up, but the server did it after all. The old mic is empty by then: the new one is mine, it is not emptied
          // too (owner 2 Jan: on a weak net the ID fell off). Only if I came from no mic my ID does not stay behind there.
          if (no != null || _mySeatIdx == i) return;
          if (late && go == _seatGo && old != null && _mySeatIdx == old) {
            _mySeatIdx = i;
          } else {
            _mySeatIdx == null ? freeSeat(ref, me) : _freeCopy(i);
          }
        });
      } catch (e) {
        late = true;
        no = seatWhy(e);
      }
      if (no != null) {
        if (go != _seatGo) return;
        if (off) _lockMuted = false; // looked at again with the next news of the room
        // back to where I was - unless a boss has put me on another mic meanwhile: then I stay there
        final back = _mySeatIdx == i;
        final shown = _me.sat == null && back; // the server itself has shown me on the new mic: the answer only came late
        if (back && !shown) {
          _me.sat = null;
          _mySeatIdx = old;
        }
        if (mounted) {
          if (back && !shown) {
            setState(() {
              if (seats[i]?['uid'] == me) seats[i] = cur;
              if (!seats.any((x) => x?['uid'] == me)) {
                mine.forEach((k, v) {
                  if (k == old && seats[k]?['uid'] == null) seats[k] = v;
                });
              }
            });
          }
          if (!shown) toast(context, no);
        }
        if (!shown || !late) {
          if (old == null && _mySeatIdx == null) unawaited(Rtc.setSpeaker(false));
          return;
        }
      }
      _beatAt = _beatOk = DateTime.now();
      if (_me.sat?.$1 == i) _me.sat = (i, _me.sat!.$2, DateTime.now());
      if (off && !_lockMuted) {
        _lockMuted = true;
        muted = true;
      }
      if (go != _seatGo) {
        if (_mySeatIdx == null) unawaited(freeSeat(ref, me, still: () => _mySeatIdx != i)); // left while the server was answering
        if (_mySeatIdx != null && _mySeatIdx != i) unawaited(_freeCopy(i));
        return;
      }
      _moving = false;
      if (seats[i]?['muted'] != (muted || _lockMuted)) ref.update({'muted': muted || _lockMuted}).catchError((_) {}); // tapped meanwhile
      if (Me.hidden && mounted) toast(context, 'You are on mic NO.${i + 1} - Hidden mode is ON, others see this mic empty');
      if (_lockMuted) muted = true;
      if (voiceJoin != null) await voiceJoin;
      if (go != _seatGo) return;
      // from one mic to another the voice simply goes on; only a new sit-down (or a mic that is off) switches it
      if (old == null || off || voiceJoin != null || Rtc.micMuted != muted) {
        await Rtc.setSpeaker(true, muted: muted).timeout(const Duration(seconds: 5), onTimeout: () {});
        if (go == _seatGo) await Rtc.mute(muted).timeout(const Duration(seconds: 5), onTimeout: () {});
        if (go != _seatGo && _mySeatIdx == null) await Rtc.setSpeaker(false); // left again meanwhile
      }
      // a seat still holding my ID from an old session or another phone - never the one I sit on now
      try {
        final q = await seatsCol.where('uid', isEqualTo: myUid).get().timeout(const Duration(seconds: 10));
        for (final d in q.docs) {
          final k = int.tryParse(d.id) ?? -1;
          if (go == _seatGo && _mySeatIdx != null && k != _mySeatIdx) await _freeCopy(k);
        }
      } catch (_) {}
    } catch (e) {
      if (go == _seatGo) {
        _me.sat = null;
        if (_mySeatIdx == i) _mySeatIdx = old; // the move failed: stay on the old seat
        if (old == null) unawaited(Rtc.setSpeaker(false));
      }
      if (mounted) toast(context, 'Seat not taken: $e');
    } finally {
      if (go == _seatGo) _moving = false;
    }
  }

  int _seatGo = 0;
  final _seatNews = SeatNews();
  bool _leaving = false; // my mic is being emptied on the server: older news does not put me back on it
  /// which mic is mine, and everybody on one mic only
  final _me = SeatKeeper();
  bool get _moving => _me.moving;
  set _moving(bool v) => _me.moving = v;

  /// a name or picture that the app owner changed, on the mics
  void _ownNow() {
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < seats.length; i++) {
        if (seats[i]?['sid'] != null) seats[i] = OwnNow.seen(seats[i]!);
      }
    });
  }

  /// a new wave, frame, name, badge ... shows on my mic at once (before: only after a minute or a mic change)
  Timer? _tagT;
  void _tagsChanged() {
    _tagT?.cancel();
    _tagT = Timer(const Duration(milliseconds: 500), () {
      final m = mySeat;
      if (!mounted || m == null || Me.hidden || _moving) return;
      final now = seats[m] ?? const <String, dynamic>{};
      final diff = <String, dynamic>{};
      myPublic().forEach((k, v) {
        if (k == 'uid' || k == 'sent' || k == 'recv') return; // totals go with the heartbeat
        if ('$v' != '${now[k]}') diff[k] = v;
      });
      if (diff.isNotEmpty) seatsCol.doc('$m').update(diff).catchError((_) {});
    });
  }

  static VoidCallback? _miniTags; // the same while the room is only the small bubble

  /// room owner (and the app owner in ANY room): make / remove admin and supervisor from any card
  /// (chat lines, entries, members) - not only from a mic. A supervisor can make / remove admins too
  /// (owner 23 Dec), but not touch another supervisor or the room owner; supervisors are made only by the owner.
  List<Widget> _roleButtons(Map<String, dynamic> d) {
    final u = (d['uid'] ?? '').toString();
    if (!_sup || u.isEmpty || u == myUid) return const [];
    if (!iOwn && (_protectedSeat(d) || _rankOfUid(u) >= 2)) return const [];
    final isAdm = ((info['admins'] as List?) ?? const []).contains(u);
    final isSup = ((info['sups'] as List?) ?? const []).contains(u);
    return [
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
                _toggleList('admins', 'adminNames', d, 200, 'Admin');
              },
              child: Text(isAdm ? 'Remove admin' : 'Make admin'),
            ),
          ),
          if (iOwn) const SizedBox(width: 8),
          if (iOwn) Expanded(
            child: OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
                _toggleList('sups', 'supNames', d, _maxSups, 'Supervisor');
              },
              child: Text(isSup ? 'Remove supervisor' : 'Make supervisor'),
            ),
          ),
        ]),
      ),
    ];
  }

  /// owner: lock an empty mic - for a time, for ever, or with his own lock nobody else can open
  void _ownerLockSeat(int i) {
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(12), child: Text('Lock mic NO.${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          for (final o in const [['10 minutes', 10, false], ['1 hour', 60, false], ['1 day', 1440, false], ['1 week', 10080, false],
              ['Permanent (room bosses can open)', 0, false], ['Owner lock (only I can open)', 0, true]])
            ListTile(
              leading: Icon((o[2] as bool) ? Icons.lock_person_rounded : Icons.lock_rounded, color: (o[2] as bool) ? const Color(0xFFFF5A5A) : kGold),
              title: Text(o[0] as String),
              onTap: () {
                Navigator.pop(c);
                final mins = o[1] as int;
                _emptySeat(i, {
                  'locked': true,
                  'lockUntil': mins == 0 ? 0 : DateTime.now().millisecondsSinceEpoch + mins * 60000,
                  if (o[2] as bool) 'ownerLock': true,
                });
                toast(context, 'Mic NO.${i + 1} locked (${o[0]})');
              },
            ),
        ]),
      ),
    );
  }

  /// the seat I sit on now (so an old copy of me on another seat is cleared)
  int? get _mySeatIdx => _me.mine;
  set _mySeatIdx(int? i) => _me.mine = i;
  /// my own entry already played locally
  bool _myJoinShown = false;
  /// owner's message on top of the room
  bool get _topMsgOn {
    final t = info['topMsg'];
    if (t is! Map) return false;
    final at = t['at'];
    return at is Timestamp && DateTime.now().difference(at.toDate()).inSeconds < 12 && (t['text'] ?? '').toString().isNotEmpty;
  }

  Widget _topMsgBar() {
    final t = info['topMsg'] as Map;
    return Container(
      margin: const EdgeInsets.fromLTRB(10, 2, 10, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(colors: [Color(0xE66A1FC0), Color(0xE6B8860B)]),
        border: Border.all(color: const Color(0xFFFFE08A)),
      ),
      child: Row(children: [
        const Icon(Icons.campaign_rounded, color: Color(0xFFFFE08A), size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text('${t['name'] ?? 'SHUT UP'}: ${t['text']}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
        ),
      ]),
    );
  }

  Future<void> _sendTopMsg() async {
    final ctl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Message on top of the room'),
        content: TextField(controller: ctl, maxLength: 120, maxLines: 2, decoration: const InputDecoration(hintText: 'Everyone in this room sees it on top')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Show on top')),
        ],
      ),
    );
    if (ok != true || ctl.text.trim().isEmpty) return;
    await room.update({'topMsg': {'text': ctl.text.trim(), 'name': Me.name, 'at': FieldValue.serverTimestamp()}}).catchError((_) {});
    Future.delayed(const Duration(seconds: 13), () {
      if (mounted) setState(() {});
    });
  }
  /// last chat line of each person + when (shown over their mic for 8 s)
  final _said = <String, (String, DateTime)>{};

  /// who can move a person to another mic: the app owner anyone; the others only people they could also take off the mic.
  /// Supervisors may also change each other's mic (owner 28 Dec), but not kick each other. Nobody moves 143 or the room owner.
  bool _canMoveSeat(Map<String, dynamic> d) =>
      Me.isOwner || (!_protectedSeat(d) && (_canRemoveFromMic(d) || (_isSup(myPublic()) && _isSup(d))));

  /// move the person on seat [from] to another mic: an empty mic, or swap with the person sitting there
  void _moveSeatPicker(int from, Map<String, dynamic> d) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xF01E1A2B),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Move ${d['name'] ?? ''} to mic...', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 4),
            const Text('Empty mic = move. Taken mic = swap places.', style: TextStyle(fontSize: 12, color: Colors.white60)),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              for (var k = 0; k < nSeats; k++)
                if (k != from)
                  Builder(builder: (_) {
                    final t = seats[k];
                    final taken = t != null && t['uid'] != null;
                    // the app owner can swap with anyone; others not with someone above them
                    final ok = !taken || _canMoveSeat(t!);
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: ok
                          ? () {
                              Navigator.pop(c);
                              _moveSeat(from, k);
                            }
                          : null,
                      child: Container(
                        width: 58,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: ok ? (taken ? const Color(0x33FFB300) : const Color(0x2229B6F6)) : const Color(0x11FFFFFF),
                          border: Border.all(color: ok ? kGold.withOpacity(0.7) : Colors.white12),
                        ),
                        child: Column(children: [
                          Icon(taken ? Icons.swap_horiz_rounded : (t?['locked'] == true ? Icons.lock_rounded : Icons.mic_rounded),
                              size: 18, color: ok ? kGold : Colors.white30),
                          const SizedBox(height: 2),
                          Text('NO.${k + 1}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ok ? Colors.white : Colors.white30)),
                          if (taken)
                            Text((t!['name'] ?? '').toString(),
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9, color: Colors.white60)),
                        ]),
                      ),
                    );
                  }),
            ]),
          ]),
        ),
      ),
    );
  }

  /// one write for both seats, so nobody shows twice or vanishes in between
  Future<void> _moveSeat(int from, int to) async {
    final a = seats[from];
    if (a == null || a['uid'] == null) return;
    final b = seats[to];
    final takenB = b != null && b['uid'] != null;
    final mv = DateTime.now().millisecondsSinceEpoch;
    Map<String, dynamic> carry(Map<String, dynamic> p, Map<String, dynamic>? seatNow) {
      final m = Map<String, dynamic>.of(p)
        ..remove('locked');
      // moved off a mic that is permanently off: the lock belongs to that mic, not to the person
      if (p['micOff'] == true) {
        m
          ..remove('lockMute')
          ..remove('lockBy');
      }
      m
        ..remove('micOff')
        ..remove('micOffBy');
      m['mv'] = mv;
      m['hb'] = FieldValue.serverTimestamp();
      // a mic that is permanently off keeps that: whoever is moved there stays muted
      if (seatNow != null && seatNow['micOff'] == true) {
        m['micOff'] = true;
        m['micOffBy'] = seatNow['micOffBy'] ?? 1;
        m['lockMute'] = true;
        m['lockBy'] = seatNow['micOffBy'] ?? 1;
        m['muted'] = true;
      }
      return m;
    }
    try {
      // asked at the server: only when the same people still sit there
      final done = await seatStep<bool>(seatsCol, ['$from', '$to'], (now) {
        final va = now['$from'], vb = now['$to'];
        if (va?['uid'] != a['uid'] || vb?['uid'] != b?['uid']) return (false, const {});
        return (true, {'$to': carry(va!, vb), '$from': takenB ? carry(vb!, va) : seatRest(va)});
      });
      if (!done) {
        if (mounted) toast(context, 'Somebody else sits there now - try again');
        return;
      }
      if (a['uid'] == myUid) _mySeatIdx = to;
      if (takenB && b!['uid'] == myUid) _mySeatIdx = from;
      _say('text', takenB
          ? 'swapped ${a['name']} (mic ${from + 1}) and ${b!['name']} (mic ${to + 1})'
          : 'moved ${a['name']} to mic ${to + 1}');
    } catch (e) {
      if (mounted) toast(context, seatWhy(e).replaceFirst('Not on the mic', 'Not moved'));
    }
  }

  /// mics where the hidden app owner sits (they look empty here)
  final ghosts = <int>{};

  /// lock / unlock / open an EMPTY mic. Owner 25 Dec: somebody locked a mic he had just sat on (or sat on hidden) and his
  /// ID fell off, because the lock was written over the seat. Now the server is looked at first, in one step:
  /// a mic with a person on it is never written over. {} = open the mic again.
  Future<void> _emptySeat(int i, Map<String, dynamic> put, {bool quiet = false}) async {
    try {
      final ref = seatsCol.doc('$i');
      final done = await Cloud.db.runTransaction<bool>((t) async {
        final v = (await t.get(ref)).data();
        if (v != null && v['uid'] != null) {
          if (v['ghost'] != true) return false;
          t.set(ref, {'locked': put['locked'] == true}, SetOptions(merge: true)); // hidden owner stays, the mic looks locked
          return true;
        }
        if (put.isEmpty) {
          t.delete(ref);
        } else {
          t.set(ref, put);
        }
        return true;
      }).timeout(const Duration(seconds: 10));
      if (!done && !quiet && mounted) toast(context, 'Somebody is sitting on this mic now');
    } catch (_) {
      if (!quiet && mounted) toast(context, 'Not saved - check the internet and try again');
    }
  }

  /// my ID leaves mic [i]; somebody else who sits there by now stays
  Future<void> _freeSeatDoc(int i) async {
    if (i < 0 || i >= kSeats) return;
    await freeSeat(seatsCol.doc('$i'), myUid, still: () => _left || !mounted || _mySeatIdx != i);
  }

  /// an old copy of my ID leaves mic [i]; my only mic is never emptied by this
  Future<void> _freeCopy(int i) async {
    final at = _mySeatIdx;
    if (at == null || at == i || i < 0 || i >= kSeats) return;
    await freeExtra(seatsCol.doc('$i'), seatsCol.doc('$at'), myUid);
  }

  Future<void> _leaveSeat() async {
    final s = mySeat;
    _seatGo++;
    _moving = false;
    _mySeatIdx = null;
    muted = true;
    final off = Rtc.setSpeaker(false); // the phone's mic first: a slow net must not keep it open
    _me.sat = null;
    if (s == null) return off;
    final mine = [for (var i = 0; i < kSeats; i++) if (seats[i]?['uid'] == myUid) i];
    if (mounted) {
      setState(() {
        for (final i in mine) {
          seats[i] = seatRest(seats[i]); // off my own screen at once
        }
      });
    }
    final go = _seatGo;
    _leaving = true;
    await Future.wait([for (final i in mine) _freeSeatDoc(i)]);
    if (go == _seatGo) _leaving = false;
    await off;
  }

  /// the room owner / an admin muted my mic: only they can open it again
  bool _lockMuted = false;

  Future<void> _toggleMute() async {
    if (muted && _lockMuted) {
      toast(context, 'Your mic was muted by the room admin');
      return;
    }
    if (mySeat == null) return; // the mic is only for a seat
    setState(() => muted = !muted);
    if (!muted && !Rtc.seated) await Rtc.setSpeaker(true, muted: true); // the voice did not know my seat yet
    await Rtc.mute(muted);
    final s = mySeat;
    if (s != null && !_moving) { // still sitting down: _takeSeat writes it
      try {
        await seatsCol.doc('$s').update({'muted': muted});
      } catch (_) {}
    }
  }

  void _tapSeat(int i) {
    final d = seats[i];
    if (d == null || d['uid'] == null || (d['uid'] == myUid && _mySeatIdx != i)) {
      final canLock = _boss; // room owner, admins and supervisors lock / unlock mics
      if (d?['locked'] == true && !canLock) {
        toast(context, 'This seat is locked');
        return;
      }
      {
        // small box right next to the seat (like AYOME / VIBE WORLD), not a big sheet from the bottom
        final box = seatKeys[i].currentContext?.findRenderObject() as RenderBox?;
        final o = box?.localToGlobal(Offset.zero) ?? const Offset(100, 200);
        final sz = box?.size ?? const Size(60, 60);
        final scr = MediaQuery.of(context).size;
        showMenu<String>(
          context: context,
          color: const Color(0xEE1E1A2B),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          position: RelativeRect.fromLTRB(o.dx + sz.width * 0.6, o.dy + sz.height * 0.6,
              scr.width - o.dx - sz.width * 0.6, scr.height - o.dy - sz.height),
          items: [
            PopupMenuItem(
                value: 'sit',
                height: 38,
                child: Row(children: [
                  const Icon(Icons.mic_rounded, size: 18, color: kGold),
                  const SizedBox(width: 8),
                  Text('Take mic NO.${i + 1}', style: const TextStyle(fontSize: 13)),
                ])),
            if (canLock) ...[
              PopupMenuItem(
                  value: 'lock',
                  height: 38,
                  child: Row(children: [
                    Icon(d?['locked'] == true ? Icons.lock_open_rounded : Icons.lock_rounded, size: 18, color: kGold),
                    const SizedBox(width: 8),
                    Text(d?['locked'] == true ? 'Unlock mic' : 'Lock mic', style: const TextStyle(fontSize: 13)),
                  ])),
              const PopupMenuItem(
                  value: 'lockall',
                  height: 38,
                  child: Row(children: [
                    Icon(Icons.lock_rounded, size: 18, color: kGold),
                    SizedBox(width: 8),
                    Text('Lock all empty mics', style: TextStyle(fontSize: 13)),
                  ])),
              const PopupMenuItem(
                  value: 'unlockall',
                  height: 38,
                  child: Row(children: [
                    Icon(Icons.lock_open_rounded, size: 18, color: kGold),
                    SizedBox(width: 8),
                    Text('Unlock all mics', style: TextStyle(fontSize: 13)),
                  ])),
              PopupMenuItem(
                  value: 'micoff',
                  height: 38,
                  child: Row(children: [
                    Icon(d?['micOff'] == true ? Icons.mic_rounded : Icons.mic_off_rounded, size: 18, color: const Color(0xFFFF6B6B)),
                    const SizedBox(width: 8),
                    Text(d?['micOff'] == true ? 'Turn this mic back on' : 'Mic permanently off', style: const TextStyle(fontSize: 13)),
                  ])),
              PopupMenuItem(
                  value: 'invite',
                  height: 38,
                  child: Row(children: [
                    const Icon(Icons.person_add_alt_1_rounded, size: 18, color: kGold),
                    const SizedBox(width: 8),
                    Text('Invite to mic NO.${i + 1}', style: const TextStyle(fontSize: 13)),
                  ])),
            ],
          ],
        ).then((v) {
          if (v == 'sit') _takeSeat(i);
          if (v == 'lock') {
            if (d?['ownerLock'] == true && !Me.isOwner) {
              toast(context, 'Only the app owner can open this mic');
            } else if (Me.isOwner && d?['locked'] != true) {
              _ownerLockSeat(i);
            } else {
              _emptySeat(i, {'locked': !(d?['locked'] == true)});
            }
          }
          if (v == 'lockall') {
            for (var k = 0; k < nSeats; k++) {
              // the app owner's "lock all" is his own lock: nobody but him can open these mics again
              if (seats[k] == null || seats[k]!['uid'] == null) {
                _emptySeat(k, {'locked': true, if (Me.isOwner) 'ownerLock': true}, quiet: true);
              }
            }
            toast(context, Me.isOwner ? 'All empty mics locked - only you can open them' : 'All empty mics locked');
          }
          if (v == 'unlockall') {
            for (var k = 0; k < nSeats; k++) {
              if (seats[k] != null && seats[k]!['uid'] == null && seats[k]!['locked'] == true && (seats[k]!['ownerLock'] != true || Me.isOwner)) {
                _emptySeat(k, const {}, quiet: true);
              }
            }
            toast(context, 'All mics unlocked');
          }
          if (v == 'invite') _inviteToMic(i);
          if (v == 'micoff') {
            final isOff = d?['micOff'] == true;
            final by = ((d?['micOffBy'] as num?) ?? 1).toInt();
            if (isOff && _myRank < by) {
              toast(context, 'Only ${_rankName(by)} (or higher) can turn this mic back on');
            } else if (isOff) {
              _emptySeat(i, const {});
              toast(context, 'Mic NO.${i + 1} is on again');
            } else {
              seatsCol.doc('$i').set({'micOff': true, 'micOffBy': _myRank}, SetOptions(merge: true)).catchError((_) {});
              toast(context, 'Mic NO.${i + 1} permanently off - whoever sits there stays muted');
            }
          }
        });
      }
      return;
    }
    final mine = d['uid'] == myUid;
    showUserCard(context, d, onGift: mine ? null : () {
      Navigator.pop(context);
      _openGifts(d);
    }, extra: [
      if (mine)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC62828), foregroundColor: Colors.white),
                onPressed: () {
                  Navigator.pop(context);
                  _leaveSeat();
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Leave mic'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _openEmojis();
                },
                icon: const Icon(Icons.emoji_emotions_rounded),
                label: const Text('Emoji'),
              ),
            ),
          ]),
        ),
      if (Me.isOwner) ..._seatPowers(i, d),
    ]);
  }

  /// what I may do with the person on mic [i]: mic off, another mic, off the mic, admin / supervisor, kick
  List<Widget> _seatPowers(int i, Map<String, dynamic> d) {
    final mine = d['uid'] == myUid;
    return [
      if (!mine && _canRemoveFromMic(d) && (Me.isOwner || !_protectedSeat(d)))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              final on = d['lockMute'] != true;
              // permanently off: only someone of the same or higher rank can open it again
              // (supervisor's lock = supervisor / owner; admin's lock = admin, supervisor or owner)
              final by = ((d['lockBy'] as num?) ?? 1).toInt();
              if (!on && _micRank < by) {
                toast(context, 'Only ${_rankName(by)} (or higher) can open this mic');
                return;
              }
              final u = (d['uid'] ?? '').toString();
              if (!on) {
                seatsCol.doc('$i').update({'lockMute': false, 'lockBy': 0, 'micOff': false}).catchError((_) {});
                room.update({'mutes.$u': FieldValue.delete()}).catchError((_) {});
                _say('text', 'allowed ${d['name']} to talk again');
                return;
              }
              // how long: 10 min, 1 hour, 1 day, 1 week, 1 month or for ever (follows them to any seat in this room)
              showModalBottomSheet(
                context: context,
                backgroundColor: kCard,
                builder: (c) => SafeArea(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: const EdgeInsets.all(12), child: Text('Mic off for ${d['name']}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                    if (Me.isOwner) const Text('They will not hear the room either', style: TextStyle(color: kSub, fontSize: 12)),
                    for (final o in const [['10 minutes', 10], ['1 hour', 60], ['1 day', 1440], ['1 week', 10080], ['1 month', 43200], ['Permanent', 0]])
                      ListTile(
                        leading: const Icon(Icons.mic_off_rounded, color: Color(0xFFFF6B6B)),
                        title: Text(o[0] as String),
                        onTap: () {
                          Navigator.pop(c);
                          final mins = o[1] as int;
                          final until = mins == 0 ? 0 : DateTime.now().millisecondsSinceEpoch + mins * 60000;
                          seatsCol.doc('$i').update({'lockMute': true, 'muted': true, 'lockBy': _micRank, 'muteUntil': until}).catchError((_) {});
                          room.update({'mutes.$u': {'until': until, 'by': _micRank, 'name': (d['name'] ?? '').toString(), if (Me.isOwner) 'deaf': true}}).catchError((_) {});
                          _say('text', 'turned ${d['name']}\'s mic off ${mins == 0 ? 'permanently' : 'for ${o[0]}'}');
                          logMod('mic off (${o[0]})', d, room: widget.roomId);
                        },
                      ),
                  ]),
                ),
              );
            },
            icon: Icon(d['lockMute'] == true ? Icons.mic_rounded : Icons.mic_off_rounded, color: const Color(0xFFFF6B6B)),
            label: Text(d['lockMute'] == true ? 'Turn mic back on' : 'Mic off (pick how long)'),
          ),
        ),
      // move this person to another mic (or swap): app owner anyone, others only people below them
      if (_canMoveSeat(d) && (!mine || Me.isOwner))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _moveSeatPicker(i, d);
            },
            icon: const Icon(Icons.swap_horiz_rounded, color: kGold),
            label: const Text('Move to another mic'),
          ),
        ),
      // only people BELOW me: supervisor removes admins + users, admin only users, room owner everyone
      if (!mine && _canRemoveFromMic(d) && (Me.isOwner || !_protectedSeat(d)))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              unawaited(freeSeat(seatsCol.doc('$i'), d['uid'].toString()));
              _say('text', 'removed ${d['name']} from the mic');
              logMod('took off mic', d, room: widget.roomId);
            },
            icon: const Icon(Icons.remove_circle_outline_rounded, color: Color(0xFFFF6B6B)),
            label: const Text('Remove from mic'),
          ),
        ),
      ..._roleButtons(d),
      if (!mine && _canKick(d))
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _kickFor(i, d);
            },
            icon: const Icon(Icons.gavel_rounded, color: Color(0xFFFF6B6B)),
            label: const Text('Kick from room'),
          ),
        ),
    ];
  }

  /// The small card of a person shows nobody but the app owner any control (owner 2 Jan: like Ayoom, whatever post they
  /// have). What a room owner, supervisor or admin may do with a person in this room is in this sheet: hold the person's
  /// mic, hold their chat line, or the three dots beside them in Members / On mic.
  List<Widget> _controlsOf(Map<String, dynamic> d) {
    final u = (d['uid'] ?? '').toString();
    final i = u.isEmpty ? -1 : seats.indexWhere((x) => x != null && x['uid'] == u);
    return i >= 0 ? _seatPowers(i, seats[i]!) : _powerButtons(d);
  }

  void _roomControls(Map<String, dynamic> d) {
    final l = _controlsOf(d);
    if (l.isEmpty) return;
    showListSheet(context, 'Room controls: ${d['name'] ?? ''}', [
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: l)),
    ]);
  }

  /// three dots beside a person in a list, only for somebody who can do something with them; [c] = the list to close first
  Widget? _dots(BuildContext c, Map<String, dynamic> d) => Me.isOwner || _controlsOf(d).isEmpty
      ? null
      : IconButton(
          tooltip: 'Room controls',
          icon: const Icon(Icons.more_vert_rounded, color: kGold),
          onPressed: () {
            Navigator.pop(c);
            _roomControls(d);
          });

  /// Room admins (200) / supervisors (6, his own room 100): set by the room owner, admins also by supervisors, from the user card.
  Future<void> _toggleList(String key, String names, Map<String, dynamic> d, int max, String what) async {
    final list = ((info[key] as List?) ?? const []).map((e) => e.toString()).toList();
    final u = (d['uid'] ?? '').toString();
    try {
      if (list.contains(u)) {
        await room.update({key: FieldValue.arrayRemove([u])});
        _say('text', '${d['name']} is no longer $what');
        logMod('removed $what', d, room: widget.roomId);
      } else {
        if (list.length >= max) {
          toast(context, 'Most $max ${what.toLowerCase()}s in a room');
          return;
        }
        await room.update({key: FieldValue.arrayUnion([u]), '$names.$u': d['name'] ?? '', '${key}At.$u': DateTime.now().millisecondsSinceEpoch});
        _say('text', '${d['name']} is now $what');
        logMod('made $what', d, room: widget.roomId);
      }
    } catch (e) {
      if (mounted) toast(context, 'Not saved: $e');
    }
  }

  /// Kick out of the room for a time: 1 hour, 1 day, 7 days, 6 months, 1 year or forever.
  void _kickFor(int i, Map<String, dynamic> d) {
    const opts = [
      ['1 day', 86400], ['1 week', 604800], ['6 months', 15552000], ['1 year', 31536000], ['Permanent', 0],
    ];
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('Kick ${d['name']} for how long?', style: const TextStyle(fontWeight: FontWeight.w900)),
          ),
          for (final o in opts)
            ListTile(
              dense: true,
              leading: const Icon(Icons.timer_outlined, color: Color(0xFFFF6B6B)),
              title: Text(o[0] as String),
              onTap: () {
                Navigator.pop(c);
                final secs = o[1] as int;
                final until = secs == 0 ? 0 : DateTime.now().millisecondsSinceEpoch + secs * 1000;
                if (i >= 0) unawaited(freeSeat(seatsCol.doc('$i'), d['uid'].toString()));
                for (var k = 0; k < kSeats; k++) {
                  if (k != i && seats[k]?['uid'] == d['uid']) unawaited(freeSeat(seatsCol.doc('$k'), d['uid'].toString()));
                }
                room.collection('here').doc('${d['uid']}').delete().catchError((_) {});
                // saved on the room itself too (the server list can be full for the day): kicks.<uid> = until (0 = forever)
                room.update({'kicks.${d['uid']}': until, 'kickNames.${d['uid']}': (d['name'] ?? '').toString()}).catchError((x) {
                  if (mounted) toast(context, 'Kick NOT saved: ${x is FirebaseException ? x.code : 'server'}');
                });
                Guard.post('/ban/rkick', {'room': widget.roomId, 'uid': d['uid'], 'until': until, 'by': Me.name})
                    .catchError((_) => <String, dynamic>{});
                logMod('kicked out (${o[0]})', d, room: widget.roomId);
                _say('kick', 'kicked ${d['name']} out of the room (${o[0]})',
                    {'target': d['uid'], 'tname': d['name'] ?? '', 'until': until});
              },
            ),
        ]),
      ),
    );
  }

  /// Rank in a room: SVIP counts above every VIP (SVIP1 > VIP8), then VIP, by level.
  static int rankOf(Map<String, dynamic> d) {
    final sv = (d['sv'] is num) ? (d['sv'] as num).toInt() : 0;
    final vip = (d['vip'] is num) ? (d['vip'] as num).toInt() : 0;
    return sv * 100 + vip;
  }

  /// Higher VIP/SVIP can kick a lower one; never the room owner or the app owner;
  /// the room owner and admins can kick anyone but the owner.
  /// the app owner (143) and the room owner can never be mute-locked
  bool _protectedSeat(Map<String, dynamic> d) {
    final u = (d['uid'] ?? '').toString();
    return u == (info['ownerId'] ?? '').toString() || (d['sid'] ?? '').toString() == '143';
  }

  int get _myStaff => staffRank(myPublic());

  /// supervisor of this room, or the app post Supervisor (works in every room)
  bool _isSup(Map<String, dynamic> d) {
    final st = staffRank(d);
    return st == kSupRank || (st < kSupRank && _rankOfUid((d['uid'] ?? '').toString()) == 2);
  }

  /// Owner 28 Dec, one rule for every room: a power works only on people BELOW me. Never on the same post (supervisor on
  /// supervisor), never on a higher one - not to kick, not to take off the mic, not to turn a mic off; the buttons do not show.
  /// The ladder: 143 > CEO > Co-Owner > Super Admin > room owner > supervisor > the other posts > room admin > people.
  bool _above(Map<String, dynamic> d) {
    final u = (d['uid'] ?? '').toString();
    if (u.isEmpty || u == myUid || (d['sid'] ?? '').toString() == '143') return false;
    if (Me.isOwner) return true;
    if (u == (info['ownerId'] ?? '').toString()) return false; // the room owner in his own room: only 143
    final room = _rankOfUid(u);
    // an old chat line may not know the newest post of this person: the mark in the room does
    final their = max(max(staffRank(d), staffRank(_hereDocs[u] ?? const {})), room == 2 ? kSupRank : 0);
    final mine = max(_myStaff, iOwn ? kSupRank + 1 : 0);
    if (their >= kSupRank) return mine > their;
    if (their > 0) return mine > their;
    return mine > 0 || _myRank > room;
  }

  /// who can take someone off the mic / turn the mic off: people with a power in this room and the app's supervisors and higher
  bool _canRemoveFromMic(Map<String, dynamic> d) => (_boss || _myStaff >= kSupRank) && _above(d);

  /// how strong my "mic off" is: only the same rank or higher opens it again
  int get _micRank => max(_myRank, _myStaff > kSupRank ? 3 : (_myStaff == kSupRank ? 2 : 0));

  bool _canKick(Map<String, dynamic> d) {
    if (_above(d)) return true;
    final u = (d['uid'] ?? '').toString();
    if (u.isEmpty || u == myUid || (d['sid'] ?? '').toString() == '143' || u == info['ownerId']) return false;
    // a higher VIP may kick normal people, never someone with a post in this room (owner 26 Dec) or a higher app post
    int post(Map<String, dynamic> x) => rolesOf(x).map(kStaffRoles.indexOf).where((i) => i >= 0).fold(99, min);
    return staffRank(d) == 0 && _rankOfUid(u) == 0 && post(myPublic()) <= post(d) && rankOf(myPublic()) > rankOf(d);
  }

  /// role buttons + Kick: the same on every card (chat, entries, members), not only on a mic (owner 26 Dec)
  List<Widget> _powerButtons(Map<String, dynamic> d) => [
        ..._roleButtons(d),
        if ((d['uid'] ?? '').toString().isNotEmpty && d['uid'] != myUid && _canKick(d))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _kickFor(-1, d);
              },
              icon: const Icon(Icons.gavel_rounded, color: Color(0xFFFF6B6B)),
              label: const Text('Kick from room'),
            ),
          ),
      ];

  /// on the card itself: only the app owner's
  List<Widget> _cardPowers(Map<String, dynamic> d) => Me.isOwner ? _powerButtons(d) : const [];

  static const kSupRank = 88;

  /// Power of a staff role (0 = no kick power).
  static int staffRank(Map<String, dynamic> d) {
    const power = {'OWNER': 100, 'CEO': 100, 'Co-Owner': 98, 'Super Admin': 90, 'Supervisor': kSupRank, 'Super Manager': 85, 'Manager': 80,
      'Admin': 70, 'Official': 60, 'Moderator': 55, 'CS': 50};
    var best = 0;
    for (final r in ((d['roles'] ?? const []) as List)) {
      final p = power[r.toString()] ?? 0;
      if (p > best) best = p;
    }
    return best;
  }

  void _openEmojis() {
    if (Restrict.blocked(context, 'emoji', 'emojis')) return;
    final s = mySeat;
    if (s == null) {
      toast(context, 'Take a seat first');
      return;
    }
    openEmojiPanel(context, (e, all) {
      // All mic: only MY seat is written, every phone then shows the emoji over all the mics with people on them
      seatsCol.doc('${mySeat ?? s}').update({'emo': e, 'emoAt': DateTime.now().millisecondsSinceEpoch, 'emoAll': all}).catchError((_) {});
    });
  }

  List<Map<String, dynamic>> get _onMic => [
        for (var i = 0; i < nSeats; i++)
          if (seats[i] != null && seats[i]!['uid'] != null) seats[i]!,
      ];

  /// gold played in this room, added up during a combo: (gold, starts a new week)
  late final _roomGold = Burst<(int, bool)>((week, s) {
    room.update({
      'weekGifts': s.$2 ? s.$1 : FieldValue.increment(s.$1),
      'weekKey': week,
      // room supporters: total of all gifts played here + each sender's own total (for the ranking)
      'giftsAll': FieldValue.increment(s.$1),
      'sup.${Me.shownId}.v': FieldValue.increment(s.$1),
      'sup.${Me.shownId}.name': Me.name,
      'sup.${Me.shownId}.pic': Me.pic,
    }).catchError((_) {});
  }, (a, b) => (a.$1 + b.$1, a.$2 || b.$2));

  /// An older room whose total is smaller than its week (it was counted from later on) showed its level from the week,
  /// and fell on Monday when the week began again: the total takes over the week's number, so the level stays.
  void _keepRoomLevel(Map<String, dynamic>? d) {
    if (d == null || ii(d['weekGifts']) <= ii(d['giftsAll'])) return;
    Cloud.db.runTransaction((t) async {
      final n = (await t.get(room)).data();
      if (n != null && ii(n['weekGifts']) > ii(n['giftsAll'])) t.update(room, {'giftsAll': ii(n['weekGifts'])});
    }).catchError((_) {});
  }

  /// Sends a gift to the chosen people (each one gets it), or to the room if nobody is chosen.
  void _sendGift(Gift g, List<Map<String, dynamic>> to, int count, {bool combo = false}) {
    if (Restrict.blocked(context, 'gifts', 'gifts')) return;
    final n = to.isEmpty ? 1 : to.length;
    final total = g.price * count * n;
    if (!Me.spend(total, what: '')) {
      toast(context, 'Not enough gold (needs ${fmt(total)})');
      setState(() => comboGift = null);
      return;
    }
    final all = to.length > 1 && to.length == _onMic.length;
    final label = to.isEmpty
        ? ''
        : all
            ? 'All mic'
            : to.length <= 2
                ? to.map((e) => e['uid'] == myUid ? 'self' : (e['name'] ?? '').toString()).join(', ')
                : '${to.length} people';
    setState(() {
      comboN = combo ? comboN + 1 : 1;
      comboGift = g;
      comboTo = to;
      comboCount = count;
      comboTick++;
    });
    // lucky gift: maybe wins gold back (x2 ... x500 of one play), straight into the wallet
    final luckyWon = g.tab == 'Lucky' ? luckyRoll(g.price * count) : 0;
    if (luckyWon > 0) {
      Me.gold += luckyWon;
      Me.save();
    }
    // the play itself goes out first, before all the counting below: the writes leave this phone in their order
    _say('gift', 'sent ${g.name} x$count', {
      'gift': g.name,
      if (g.tab == 'Custom') 'cg': true,
      'price': g.price,
      'count': count,
      'to': label,
      'toUids': [for (final e in to) (e['uid'] ?? '').toString()],
      'combo': comboN,
      if (luckyWon > 0) 'won': luckyWon,
      if (luckyWon > 0) 'wx': luckyWon ~/ (g.price * count),
    });
    final spent = total;
    // a new week (Monday): the weekly total starts again from this gift
    final newWeek = info['weekKey'] != roomWeekKey();
    if (newWeek) {
      _roomGold.flush(); // what waits belongs to the old week
      info['weekKey'] = roomWeekKey();
    }
    _roomGold.add(roomWeekKey(), (spent, newWeek)); // a combo is added up for 3 s: every write here is read by all phones in the room
    addTop('wealth', myUid, Me.name, Me.shownId, spent, pic: Me.pic);
    {
      // CP points (and the CP level) grow with every gift sent to your CP partner, and with Couple / Relation gifts
      for (final e in to) {
        final other = (e['uid'] ?? '').toString();
        final isCp = Me.cpl.any((x) => x.isWith(other, '${e['name'] ?? ''}'));
        // only a REAL CP couple counts for the CP top (not any love gift to anyone)
        if (!isCp) continue;
        if (other.isNotEmpty && other != myUid) {
          final mineFirst = myUid.compareTo(other) < 0;
          addTop('cp2', mineFirst ? '${myUid}_$other' : '${other}_$myUid',
              mineFirst ? '${Me.name} & ${e['name'] ?? ''}' : '${e['name'] ?? ''} & ${Me.name}',
              mineFirst ? '${Me.shownId} & ${e['sid'] ?? ''}' : '${e['sid'] ?? ''} & ${Me.shownId}', spent ~/ n,
              pic: mineFirst ? Me.pic : (e['pic'] ?? '').toString(), pic2: mineFirst ? (e['pic'] ?? '').toString() : Me.pic);
        }
      }
    }
    if (FamCut.shown(Me.family).isNotEmpty) {
      final fam = FamCut.shown(Me.family);
      // a family has no ID of its own: the list shows the one of its maker (not when the owner hides the family)
      final sid = Me.isOwner && Me.ownerHide.contains('fam') ? '' : ('${VStore.d['famUp'] ?? ''}'.isEmpty ? Me.shownId : '${VStore.d['famUp']}');
      famThumb().then((p) => addTop('family', fam, fam, sid, spent, pic: p));
    }
    // charm board (Leaderboard > Charm): what each receiver got
    for (final e in to) {
      final other = (e['uid'] ?? '').toString();
      if (other.isEmpty) continue;
      addTop('charm', other, (e['name'] ?? '').toString(), (e['sid'] ?? '').toString(), spent ~/ n, pic: (e['pic'] ?? '').toString());
    }
    // big expensive gifts are shown to everyone in the whole app
    // big gifts and every rocket go worldwide (the rocket launches on everyone's screen)
    if (g.tab != 'Custom' && (g.price >= kWorldGiftPrice || g.pic.contains('rocket'))) {
      WorldGifts.send(
          from: Me.name, gift: g.name, pic: g.path, count: count, to: label,
          roomId: widget.roomId, roomTitle: (info['title'] ?? '').toString());
    }
    {
      // receipt: who sent what to whom, in which room (a combo is one receipt that counts up)
      final ids = [for (final e in to) (e['sid'] ?? '').toString()];
      final names = [for (final e in to.take(15)) '${e['name'] ?? ''} (ID ${e['sid'] ?? ''})'].join(', ');
      final where = '${info['title'] ?? ''} (room ID ${info['sid'] ?? ''})';
      Ledger.more('gift_${g.name}_${ids.join('_')}_${widget.roomId}_$count', 'Gift',
          (k, c, w) => 'Gift ${g.name} x${count * k}, ${g.price} each\nTo: ${names.isEmpty ? '-' : names}\nRoom: $where${w > 0 ? '\nLucky win: $w' : ''}${Me.isOwner ? '\nValue ${g.price * count * n * k} (free, app owner)' : ''}',
          coins: (Me.isOwner ? 0 : -total) + luckyWon, gems: luckyWon, who: ids);
    }
    // every receiver gets the gift's gold in their exchange (diamonds), right away, even if they left the room
    Cloud.addEarn([for (final e in to) (e['uid'] ?? '').toString()], g.price * count);
  }

  void _openGifts([Map<String, dynamic>? to]) {
    if (Restrict.blocked(context, 'gifts', 'gifts')) return;
    final mic = _onMic;
    // who gets it: the person tapped, else everybody on the mic
    final picked = <String>{
      if (to != null) (to['uid'] ?? '').toString() else ...mic.map((e) => (e['uid'] ?? '').toString()),
    };
    // only tabs that still have gifts (emoji gifts were taken out, their tabs went empty)
    final tabs = [
      for (final t in const ['Popular', 'Lucky', 'Custom', 'Exclusive', 'Couple', 'Relation', 'Luxury', 'Mega', 'Animals', 'Food', 'Travel', 'Nature', 'Fun', 'Bag'])
        if (t == 'Bag' || t == 'Exclusive' || t == 'Custom' || kGifts.any((g) => g.tab == t)) t
    ];
    var tab = 'Popular';
    Gift? sel;
    var count = 1;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xE80E0F26), // dark, only a little see-through: the gifts must stand out
      barrierColor: Colors.black12,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => StatefulBuilder(builder: (c, set) {
        final chosen = mic.where((e) => picked.contains((e['uid'] ?? '').toString())).toList();
        final allOn = mic.isNotEmpty && chosen.length == mic.length;
        final total = (sel?.price ?? 0) * count * (chosen.isEmpty ? 1 : chosen.length);
        Widget who(Map<String, dynamic> d) {
          final id = (d['uid'] ?? '').toString();
          final on = picked.contains(id);
          final self = id == myUid;
          return GestureDetector(
            onTap: () => set(() => on ? picked.remove(id) : picked.add(id)),
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: on ? const Color(0xFFFFD45E) : Colors.transparent, width: 2),
                  ),
                  child: Opacity(opacity: on ? 1 : 0.5, child: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 38)),
                ),
                SizedBox(
                  width: 52,
                  child: Text(self ? 'Self' : (d['name'] ?? '').toString(),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10, color: on ? kText : kSub, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // my level line on top (like the Room Level bar), shinier as my level grows
              const MyLevelLine(),
              // who gets the gift
              SizedBox(
                height: 64,
                child: mic.isEmpty
                    ? const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Nobody on the mic - the gift goes to the room', style: TextStyle(color: kSub)))
                    : ListView(scrollDirection: Axis.horizontal, children: [
                        GestureDetector(
                          onTap: () => set(() {
                            if (allOn) {
                              picked.clear();
                            } else {
                              picked.addAll(mic.map((e) => (e['uid'] ?? '').toString()));
                            }
                          }),
                          child: Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: Column(children: [
                              Container(
                                width: 42,
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                      colors: allOn
                                          ? const [Color(0xFFFFD45E), Color(0xFFE08A1E)]
                                          : const [Color(0xFF3A3346), Color(0xFF231E2C)]),
                                ),
                                child: const Text('ALL', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                              ),
                              const SizedBox(height: 2),
                              const Text('All mic', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                        for (final d in mic) who(d),
                      ]),
              ),
              const SizedBox(height: 6),
              // tabs
              SizedBox(
                height: 32,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final t in tabs)
                    GestureDetector(
                      onTap: () => set(() => tab = t),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Text(t,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: tab == t ? const Color(0xFFFFD45E) : kSub)),
                      ),
                    ),
                ]),
              ),
              if (tab == 'Lucky')
                Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('Luck only: on average about $luckyPct of every 100 gold come back', style: const TextStyle(color: Colors.white70, fontSize: 11.5))),
              if (tab == 'Bag')
                // CP cards bought in the Store: pick one person on the mic and play it - you both get the CP
                SizedBox(
                  height: 250,
                  child: () {
                    final mine = kCards.where((k) => Me.cards(k[0] as String) > 0).toList();
                    if (mine.isEmpty) {
                      return const Center(
                          child: Text('Your bag has no CP cards and no Separation cards.\nBuy one in Store > Special, then use it here.',
                              textAlign: TextAlign.center, style: TextStyle(color: kSub)));
                    }
                    return GridView.count(crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 0.85, children: [
                      for (final k in mine)
                        GestureDetector(
                          onTap: () {
                            if (k[5] == 'sep') {
                              // a Separation card: which CP shall end? (owner 2 Jan: they were missing here)
                              Navigator.pop(c);
                              pickCpToEnd(context, k[0] as String);
                              return;
                            }
                            final to = mic.where((e) => picked.contains((e['uid'] ?? '').toString()) && (e['uid'] ?? '') != myUid).toList();
                            if (to.length != 1) {
                              toast(c, 'Pick ONE person on the mic for the CP card');
                              return;
                            }
                            Navigator.pop(c);
                            _playCpCard(k, to.first);
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: LinearGradient(
                                  colors: [(k[5] == 'sep' ? const Color(0xFF6A6A78) : cpLook(k[5] as String)[0] as Color).withValues(alpha: 0.5), const Color(0xFF231E2C)],
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter),
                              border: Border.all(color: (k[5] == 'sep' ? const Color(0xFFFF6B6B) : cpLook(k[5] as String)[1] as Color).withValues(alpha: 0.7)),
                            ),
                            padding: const EdgeInsets.all(4),
                            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                              CardPic(k, size: 58),
                              Text(k[1] as String,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)),
                              Text('x${Me.cards(k[0] as String)}  - ${k[5] == 'sep' ? 'Use' : 'Play'}', style: const TextStyle(fontSize: 10, color: kGold)),
                            ]),
                          ),
                        ),
                    ]);
                  }(),
                )
              else if (tab == 'Custom')
                SizedBox(height: 250, child: CustomGiftGrid(sel: sel, pick: (g) => set(() => sel = g)))
              else
              SizedBox(
                height: 250,
                child: GridView.count(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 0.8,
                  children: [
                    for (final g in kGifts.where((g) => g.tab == tab && AppCfg.giftOn(g.name)))
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          GiftFilms.soon(g); // its film comes while the finger is still on the way to Send
                          set(() => sel = g);
                        },
                        child: _GiftCell(g, sel == g),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.monetization_on_rounded, color: kGold, size: 18),
                ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => Text(' ${fmt(Me.goldNow)}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
                const Spacer(),
                for (final n in const [1, 10, 99])
                  GestureDetector(
                    onTap: () => set(() => count = n),
                    child: Container(
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: count == n ? const Color(0xFFFFD45E) : const Color(0xFF2E2838),
                      ),
                      child: Text('x$n',
                          style: TextStyle(
                              fontWeight: FontWeight.w900, color: count == n ? Colors.black : kText, fontSize: 12)),
                    ),
                  ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF3D7F),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
                  onPressed: sel == null
                      ? null
                      : () {
                          Navigator.pop(c);
                          _sendGift(sel!, chosen, count);
                        },
                  child: Text(sel == null ? 'Send' : 'Send ${fmt(total)}',
                      style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                ),
              ]),
            ]),
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    _musicMarkOff?.call();
    CpReq.onAccepted = null;
    if (WorldGifts.toStrip != null) WorldGifts.toStrip = null;
    // out of the room: only my own switches count (minimized: the room's stay)
    scheduleMicrotask(() {
      if (Updater.inRoom.isEmpty) RoomFx.setRoom(null);
    });
    GiftSound.on = true;
    cardMentionHook = null;
    if (Updater.inRoom == widget.roomId && MiniRoom.roomId != widget.roomId) Updater.inRoom = '';
    RoomRoles.admins = {};
    RoomRoles.sups = {};
    Rtc.exitRequest.removeListener(_exitFromNotification);
    Rtc.wentAway.removeListener(_away);
    Rtc.cameBack.removeListener(_back);
    Rtc.joinedLater.removeListener(_voiceOn);
    Rtc.deafTick.removeListener(_deafNews);
    HomeRooms.hold(false);
    Pack.rooms--;
    _packGo?.call();
    if (_cpLive) CpPts.live--;
    _roomGold.close();
    if (!minimizing) flushMicTime();
    _hb?.cancel();
    Me.saved.removeListener(_tagsChanged);
    OwnNow.tick.removeListener(_ownNow);
    _tagT?.cancel();
    if (_roomPages[widget.roomId] == context) _roomPages.remove(widget.roomId);
    _roomStack.removeWhere((r) => r == widget.roomId); // page gone (minimized rooms beat from the bubble)
    for (final s in subs) {
      s.cancel();
    }
    if (minimizing) {
      super.dispose();
      return;
    }
    _inRooms.remove(widget.roomId);
    _keptChat.remove(widget.roomId); // real exit: next entry starts with a fresh chat
    _outOfRoom();
    final s = mySeat;
    if (s != null) unawaited(freeSeat(seatsCol.doc('$s'), myUid, still: () => !_inRooms.contains(widget.roomId)));
    _removeMe();
    Rtc.leave(room: 'room_${widget.roomId}');
    super.dispose();
  }

  Widget _seat(int i, Set<int> talking) {
    // bigger rooms get smaller seats so 25-30 still fit
    final w = MediaQuery.of(context).size.width;
    final perRow = nSeats <= 20 ? 5 : 6;
    final double sz = (w / perRow) * (nSeats <= 15 ? 0.84 : (nSeats <= 20 ? 0.72 : 0.64)); // big mics so the pictures (moving ones too) read clearly
    final d = seats[i];
    // hidden owner (invisible mode): his seat looks like an empty mic for everyone else - on his own phone
    // he sees himself sitting (it used to look empty to him too, as if he could not sit at all)
    final taken = d != null && d['uid'] != null && (d['ghost'] != true || d['uid'] == myUid);
    final mine = taken && d['uid'] == myUid;
    final playingMusic = taken && (mine ? (RoomMusic.playing && !RoomMusic.paused) : d['music'] == true);
    // the mic also blinks while that person plays music, so everyone sees who put the song on (owner 20 Dec)
    final speaking = taken &&
        (playingMusic ||
            (d['muted'] != true && (mine ? talking.contains(0) : talking.contains(ii(d['aid'], -1)))));
    // the newest emoji for this mic: its own, or one somebody sent to all mics
    var emo = '';
    if (taken) {
      var best = 0;
      for (final v in [d, for (final x in seats) if (x != null && x['emoAll'] == true && x['uid'] != null) x]) {
        final e = (v['emo'] ?? '').toString();
        final at = ii(v['emoAt']);
        if (e.isEmpty || at <= best) continue;
        if (DateTime.now().millisecondsSinceEpoch - at < (e.startsWith('n:') || e.startsWith('f:') ? 4500 : e.startsWith('img:v_') ? 4200 : 3500)) {
          best = at;
          emo = e;
        }
      }
    }
    final emoFresh = emo.isNotEmpty;
    // every seat has the same fixed column (5 or 6 always fit in one row, never jumps)
    // full width: the side mics sit a little further out, so the gap between mics is a bit bigger
    final colW = (w / perRow).floorToDouble();
    final cp = _cpLeftOf(i, sz, colW);
    return GestureDetector(
      // opaque: an empty mic in a room with a seat style is only a picture that ignores taps - the whole
      // seat must still catch the tap (in his own room no empty mic could be tapped at all)
      behavior: HitTestBehavior.opaque,
      onTap: () => _tapSeat(i),
      // whoever has a power in this room: the controls for the person on this mic (they are not on the card any more)
      onLongPress: taken && !Me.isOwner && d!['uid'] != myUid ? () => _roomControls(d) : null,
      child: SizedBox(width: colW, child: Column(mainAxisSize: MainAxisSize.min, children: [
        // every mic takes exactly the same space (a frame, seat or wave only draws around it)
        SeatPile(pileKey: seatKeys[i], size: sz, col: colW, cp: cp, left: cp == null ? null : seats[i - 1], d: taken || d?['micOff'] == true ? d : null, under: [
          // the person's bought seat frame (armchair / throne) sits behind them on the mic
          if (taken && (d['ss'] ?? '').toString().isNotEmpty)
            IgnorePointer(
              child: Image.asset('assets/${seatNow(d['ss'].toString())}.png', width: sz * 1.45, height: sz * 1.45, fit: BoxFit.contain,
                  gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox()),
            ),
          // empty mic: the room's seat style (picked by the owner from what he bought)
          if (!taken && (info['seatSkin'] ?? '').toString().isNotEmpty)
            IgnorePointer(
              child: Opacity(
                opacity: d?['locked'] == true ? 0.5 : 1,
                child: Image.asset('assets/${seatNow(info['seatSkin'].toString())}.png', width: sz * 1.0, height: sz * 1.0, fit: BoxFit.contain,
                    gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox()),
              ),
            ),
          WaveRing(
            on: speaking,
            music: playingMusic,
            size: sz,
            wave: taken ? (d['wave'] ?? '').toString() : '',
            color: _acc,
            child: taken
                ? ((d['fr'] ?? '').toString() == 'none'
                    ? _seatPic(d, sz) // frame taken off
                    : (d['fr'] ?? '').toString().startsWith('frame_pulse_')
                    // a VIP / SVIP frame the person picked to wear (Store > Wear)
                    // only the frame the person put on (no automatic VIP / SVIP frame)
                    ? SeatFrame(frame: (d['fr'] ?? '').toString(), size: sz, d: d)
                    : ((d['fr'] ?? '').toString().isNotEmpty && !(d['fr'] ?? '').toString().startsWith('frame_pulse_'))
                        ? SizedBox(
                            width: sz,
                            height: sz,
                            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                              Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: sz * 0.74, ring: false),
                              Positioned(
                                  left: -sz * 0.14,
                                  top: -sz * 0.14,
                                  child: IgnorePointer(child: FlowFrame(pic: 'assets/${d['fr']}.png', size: sz * 1.28))),
                            ]))
                        : _seatPic(d, sz))
                : ((info['seatSkin'] ?? '').toString().isNotEmpty
                    ? SizedBox(width: sz, height: sz, child: d?['locked'] == true ? const Icon(Icons.lock_rounded, color: Colors.white70) : null)
                    : kVibe
                        ? ShineSeat(size: sz, locked: d?['locked'] == true, accent: _acc)
                        // Second: a gold armchair in a gold ring (like his reference room), lock on top when locked
                        // Second: his royal glass-orb seats (empty = black armchair, locked = gold padlock)
                        : SizedBox(
                            width: sz,
                            height: sz,
                            child: Image.asset(d?['locked'] == true ? 'assets/seat_locked.png' : 'assets/seat_empty.png',
                                width: sz, height: sz, fit: BoxFit.contain, gaplessPlayback: true),
                          )),
          ),
        ], over: [
          // chat bubble over the mic for 8 seconds (like before): shiny rounded, not a corner box
          // owner: what people type shows ONLY in the chat below, never on or over their picture
          if (taken && _said[d['uid'].toString()] != null &&
              DateTime.now().difference(_said[d['uid'].toString()]!.$2).inSeconds < 8)
            Positioned(
              // ABOVE the picture, never over the DP (it used to cover the person's picture)
              bottom: sz * 1.04,
              child: IgnorePointer(
                child: Container(
                  constraints: BoxConstraints(maxWidth: colW * 1.6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(colors: [Color(0xEE6A1FC0), Color(0xEE2D5BB8)]),
                    border: Border.all(color: const Color(0xFFFFE08A), width: 1),
                    boxShadow: const [BoxShadow(color: Color(0x88B79CFF), blurRadius: 8)],
                  ),
                  child: Text(_said[d['uid'].toString()]!.$1,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                ),
              ),
            ),
          if (emoFresh)
            emo.startsWith('img:v_')
                ? EmoVideoPop(emo.substring(4), key: ValueKey(emo), size: sz * 0.85)
                : (emo.startsWith('img:') || emo.startsWith('zip:') || emo.startsWith('n:') || emo.startsWith('f:'))
                ? EmoImgPop(emo.startsWith('img:') ? emo.substring(4) : emo, size: sz * 0.85)
                : EmoPop(emo, size: 40),
        ]),
        const SizedBox(height: 2),
        SizedBox(
          width: colW - 2, // whole column wide so names stay big and readable (not squeezed small)
          child: taken
              // the name on the mic shines like everywhere else (VIP/SVIP colours, special ID, owner)
              ? Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    // just the name, no box behind it
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      // room power logo before the name: room owner / admin / supervisor
                      ShinyName((d['name'] ?? '').toString(), font: (d['nf'] ?? '').toString(),
                          tier: (d['sid'] ?? '').toString() == '143' ? 18 : tierOf(d), size: 16, special: isSpecialId(d), roleCols: roleShine(d), royal: false),
                      if (_roomRole(d) != null) ...[const SizedBox(width: 3), _roomRoleLogo(_roomRole(d)!)],
                    ]),
                  ),
                )
              : Text(
                  'NO.${i + 1}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600),
                ),
        ),
        const SizedBox(height: 6),
      ])),
    );
  }

  /// Send a picture (or GIF) in the room chat: gallery or camera, kept small so it arrives fast.
  void _sendPicture() {
    Future<void> go(ImageSource src) async {
      // the whole picture (no crop), any camera; checked for dirty pictures before it goes
      final bytes = await pickChatPictureCrop(context, src);
      if (bytes == null) return; // cancelled
      if (bytes == null) {
        if (mounted) toast(context, 'Could not send this picture - try another one');
        return;
      }
      if (!mounted || !await pictureIsClean(context, bytes, where: 'Room ${info['sid'] ?? ''}')) return;
      await _say('image', 'sent a picture', {'img': base64Encode(bytes)});
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (PicClip.last != null)
            ListTile(
                leading: ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.memory(PicClip.last!, width: 36, height: 36, fit: BoxFit.cover)),
                title: const Text('Paste the copied picture'),
                onTap: () async {
                  Navigator.pop(c);
                  final b = PicClip.last!;
                  if (!await pictureIsClean(context, b, where: 'Room ${info['sid'] ?? ''}')) return;
                  await _say('image', 'sent a picture', {'img': base64Encode(b)});
                }),
          ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: kGold),
              title: const Text('Send a picture / GIF'),
              onTap: () {
                Navigator.pop(c);
                go(ImageSource.gallery);
              }),
          ListTile(
              leading: const Icon(Icons.photo_camera_rounded, color: kGold),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(c);
                go(ImageSource.camera);
              }),
        ]),
      ),
    );
  }

  /// picture for a chat line: the one in the message, else mine (my own lines), else from that person's seat
  String _picOf(Map<String, dynamic> m) {
    if (m['uid'] == myUid) return Me.thumb;
    // the person's full (moving) DP when still in the room, else the small one in the line
    final live = (_hereDocs[(m['uid'] ?? '').toString()]?['pic'] ?? '').toString();
    if (live.isNotEmpty) return live;
    final p = (m['pic'] ?? '').toString();
    if (p.isNotEmpty) return p;
    for (final x in seats) {
      if (x != null && x['uid'] == m['uid'] && (x['pic'] ?? '').toString().isNotEmpty) return x['pic'].toString();
    }
    return '';
  }

  Widget _msg(Map<String, dynamic> m) => m['_del'] == null
      ? _msg0(m)
      : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('Deleted by ${m['_del']} - only you see this', style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 11, fontWeight: FontWeight.w800)),
          Opacity(opacity: 0.65, child: _msg0(m)),
        ]);

  Widget _msg0(Map<String, dynamic> m) {
    if (isBlocked((m['sid'] ?? '').toString())) return const SizedBox.shrink(); // people I blocked
    final type = m['type'];
    if (type == 'image' && (m['img'] ?? '').toString().isNotEmpty) {
      Uint8List? bytes;
      try {
        bytes = base64Decode(m['img'].toString());
      } catch (_) {}
      if (bytes != null) {
        final b = bytes;
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74), // as wide as a text line
            child: VipBubble(
              skin: (m['bb'] ?? '').toString(),
              tier: tierOf(m),
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                GestureDetector(
                    onTap: () => showUserCard(context, m, extra: _cardPowers(m)),
                    child: Avatar((m['name'] ?? '?').toString(), pic: _picOf(m), size: 28, ring: false)),
                const SizedBox(width: 6),
                // Flexible: the badges go on in a second line (they ran out of the bubble on the right, owner 31 Dec)
                Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  badgeName(_cpNow(m), size: 14, scale: 0.72, after: _roomRole(m) == null ? null : _roomRoleLogo(_roomRole(m)!)),
                  const SizedBox(height: 4),
                  // the picture pops in with a little bounce; tap to see it big
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.5, end: 1),
                    duration: const Duration(milliseconds: 650),
                    curve: Curves.elasticOut,
                    builder: (_, v, child) => Transform.scale(scale: v, alignment: Alignment.topLeft, child: child),
                    child: GestureDetector(
                      onLongPress: () => _msgMenu(m), // copy the picture
                      onTap: () => showDialog(
                        context: context,
                        builder: (c) => GestureDetector(
                          onTap: () => Navigator.pop(c),
                          child: InteractiveViewer(child: Center(child: Image.memory(b, gaplessPlayback: true))),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: ConstrainedBox(
                          // whole picture in its own shape (no square cut)
                          constraints: const BoxConstraints(maxWidth: 200, maxHeight: 300),
                          child: Image.memory(b, fit: BoxFit.contain, gaplessPlayback: true),
                        ),
                      ),
                    ),
                  ),
                ])),
              ]),
            ),
          ),
        );
      }
    }
    final txt = (m['text'] ?? '').toString();
    Color bg = Colors.black38;
    if (type == 'gift') bg = _acc.withValues(alpha: 0.25);
    if (type == 'join') bg = Colors.white10;
    final mentionsMe = ((m['mentions'] as List?) ?? const []).map((e) => e.toString()).contains(Me.shownId);
    return GestureDetector(
      onTap: () => showUserCard(context, m, extra: _cardPowers(m)),
      // long-press = @mention this person; the app owner / room boss also gets "Delete message"
      onLongPress: () => _msgMenu(m), // Copy / Reply / Mention (+ Delete for the owner and room bosses)
      // swipe a message left or right = reply: that person is mentioned and their line is quoted
      child: SwipeReply(
      // any line from a person (text, gift, picture ...) can be answered
      onReply: (m['sid'] ?? '').toString().isNotEmpty && (m['sid'] ?? '').toString() != Me.shownId ? () => setState(() => _reply(m)) : null,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 2),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
          // a line that mentions me gets a gold edge
          decoration: mentionsMe
              ? BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: kGold, width: 1.6),
                  boxShadow: [BoxShadow(color: kGold.withValues(alpha: 0.35), blurRadius: 10)])
              : null,
          child: VipBubble(
            // the "joined the room" line wears the same bubble as the person's messages (never a black box)
            skin: (m['bb'] ?? '').toString(),
            tier: tierOf(m),
            // text, join and gift lines all look the same: DP, name with badges, then the line
            child: (type == 'text' || type == 'join' || type == 'gift')
                ? Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Avatar((m['name'] ?? '?').toString(), pic: _picOf(m), size: 28, ring: false),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  // smaller chat bubbles: name + badges a size down
                  badgeName(_cpNow(m), size: 14, scale: 0.72, after: _roomRole(m) == null ? null : _roomRoleLogo(_roomRole(m)!)),
                        const SizedBox(height: 3),
                        if (type == 'gift')
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            pic(giftByName((m['gift'] ?? '').toString()).path, 20),
                            const SizedBox(width: 4),
                            Flexible(child: Text((m['to'] ?? '') != '' ? '$txt to ${m['to']}' : txt, style: const TextStyle(fontSize: 14.5, color: kText))),
                          ])
                        else ...[
                          if (m['rq'] is Map) _quote(m['rq'] as Map),
                          _mentionText(txt, kText),
                        ],
                      ]),
                    ),
                  ])
                : Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                    Avatar((m['name'] ?? '?').toString(), pic: _picOf(m), size: 24, ring: false),
                    nameLine(m),
                    if (type == 'gift') pic(giftByName((m['gift'] ?? '').toString()).path, 20),
                    Text(type == 'gift' && (m['to'] ?? '') != '' ? '$txt to ${m['to']}' : txt,
                        style: TextStyle(fontSize: 13, color: type == 'join' ? kSub : kText)),
                  ]),
          ),
        ),
      ),
      ),
    );
  }

  /// the small quoted message a reply answers
  Widget _quote(Map q) => Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(8),
          border: const Border(left: BorderSide(color: kGold, width: 3)),
        ),
        child: Text('${q['name'] ?? ''}: ${q['text'] ?? ''}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.white70)),
      );

  /// chat text with @Names in gold
  Widget _mentionText(String txt, Color c) {
    if (!txt.contains('@')) return Text(txt, style: TextStyle(fontSize: 14.5, color: c));
    final spans = <TextSpan>[];
    final re = RegExp(r'@[^\s@]+(?: [^\s@]+)?');
    var last = 0;
    for (final mt in re.allMatches(txt)) {
      if (mt.start > last) spans.add(TextSpan(text: txt.substring(last, mt.start)));
      spans.add(TextSpan(text: mt.group(0), style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)));
      last = mt.end;
    }
    if (last < txt.length) spans.add(TextSpan(text: txt.substring(last)));
    return Text.rich(TextSpan(children: spans), style: TextStyle(fontSize: 14, color: c));
  }

  @override
  Widget build(BuildContext context) {
    final on = mySeat != null;
    // keyboard closed with the phone's back / hide key: close the typing panel too
    final kb = MediaQuery.of(context).viewInsets.bottom;
    if (typing && kb > 0) _kbSeen = true;
    if (typing && _kbSeen && kb == 0) {
      _kbSeen = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        typeFocus.unfocus();
        if (mounted) setState(() => typing = false);
      });
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (typing) {
          typeFocus.unfocus();
          setState(() => typing = false);
          return;
        }
        if (!didPop) _minimize();
      },
      child: Scaffold(
      // keyboard opens OVER the room: seats, rocket and chat stay where they are
      resizeToAvoidBottomInset: false,
      body: RoomThemeBg(
        roomId: widget.roomId,
        theme: (info['theme'] ?? '').toString(),
        child: SafeArea(
          child: Stack(key: overlayKey, children: [
          Column(children: [
            // header
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 4, 4),
              child: Row(children: [
                GestureDetector(
                  // tap the room picture = Room Info (room settings, join fee, members) - owner 20 Dec;
                  // the owner's ID card opens from inside Room Info (owner card)
                  onTap: () => showRoomProfile(context, room, info,
                      owner: iOwn, online: seats.where((e) => e != null && e['uid'] != null && e['ghost'] != true).length + (Me.hidden ? 0 : 1)),
                  onLongPress: iOwn ? () => editRoom(context, room, info) : null,
                  child: Stack(clipBehavior: Clip.none, children: [
                    RoomPic(info, size: 68),
                    if (iOwn)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: GestureDetector(
                          onTap: () => editRoom(context, room, info),
                          child: const CircleAvatar(radius: 10, backgroundColor: Colors.black87, child: Icon(Icons.edit_rounded, size: 12, color: kGold)),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // long names go on 2 lines; a line still too long slides (never runs over "10 seats" or the buttons)
                    // tap the room name = Room Info (level, members, announcement, rewards)
                    GestureDetector(
                      onTap: () => showRoomProfile(context, room, info,
                          owner: iOwn, online: seats.where((e) => e != null && e['uid'] != null && e['ghost'] != true).length + (Me.hidden ? 0 : 1)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (final line in _titleLines((info['title'] ?? 'Room').toString()))
                          SlideLine(child: ShinyRoomName(line, size: 17, theme: headColsOf(info), gloss: true)),
                      ]),
                    ),
                    GestureDetector(
                      onTap: () => copyId(context, (info['sid'] ?? '').toString(), what: 'Room ID'),
                      child: Row(children: [
                        Flexible(child: ShinyRoomName('Room ID ${info['sid'] ?? ''}', size: 13, theme: headColsOf(info), gloss: true)),
                        const SizedBox(width: 4),
                        const Icon(Icons.copy_rounded, size: 12, color: kSub),
                        const SizedBox(width: 6),
                        RoomLvBadge(roomLevel(info)), // room level shown in the room too (like AYOME)
                      ]),
                    ),
                    // the room owner's family name + badge under the room name (like AYOME)
                    if ((info['ownerFam'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: familyBadge(info['ownerFam'].toString(), height: 18, lv: ((info['ownerFlv'] as num?) ?? 1).toInt(), cols: headColsOf(info)),
                        ),
                      ),
                  ]),
                ),
                if (iOwn)
                  TextButton(
                    onPressed: _pickSeats,
                    child: Text('$nSeats seats', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                  ),

                IconButton(
                    tooltip: 'Minimize / Exit',
                    onPressed: _powerMenu,
                    icon: Icon(Icons.power_settings_new_rounded, color: kVibe ? const Color(0xFFFF6B6B) : Colors.white)),
                IconButton(
                    tooltip: 'Minimize', onPressed: _minimize, icon: const Icon(Icons.close_fullscreen_rounded)),
              ]),
            ),
            // trophy (left) and members in the room (right, under the close button) like AYOME
            Row(children: [
              // trophy with everything played in this room (shiny); tap = supporters ranking
              Padding(
                padding: const EdgeInsets.only(left: 12, top: 2),
                child: GestureDetector(
                  onTap: _supporters,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 3, 12, 3),
                    decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(16)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFC93C), size: 18),
                      const SizedBox(width: 5),
                      ShinyRoomName(fmt(((info['giftsAll'] as num?) ?? 0).toInt()), size: 14, theme: headColsOf(info), gloss: true),
                      const SizedBox(width: 2),
                      const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 16),
                    ]),
                  ),
                ),
              ),
              // game wins and gifts: small banners in the free place between the two (winstrip.dart)
              Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: WinStrip(key: _winKey))),
              GestureDetector(
                onTap: _showMembers,
                child: Container(
                  margin: const EdgeInsets.only(right: 10, top: 2),
                  padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                  decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white24)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      width: 24.0 + 14.0 * ((members.length.clamp(1, 2)) - 1), // only 1-2 pictures + the count; tap = full list
                      height: 24,
                      child: Stack(children: [
                        for (var k = 0; k < members.length && k < 2; k++)
                          Positioned(
                            left: 14.0 * k,
                            child: Container(
                              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white70, width: 1)),
                              child: Avatar((members[k]['name'] ?? '?').toString(), pic: (members[k]['pic'] ?? '').toString(), size: 22, ring: false), // with its gold ring it was cut off
                            ),
                          ),
                        if (members.isEmpty) const Icon(Icons.person_rounded, size: 20, color: Colors.white70),
                      ]),
                    ),
                    const SizedBox(width: 6),
                    if (!_hereIn && members.length < 2)
                      // not "1": the server has not said yet who is here
                      const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70))
                    else
                      Text('${members.isEmpty ? (Me.hidden ? 0 : 1) : members.length}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                  ]),
                ),
              ),
            ]),
            // a call silences the room: said here in both cases, and a tap brings the sound back when the phone is wrong
            ValueListenableBuilder<bool>(
              valueListenable: Rtc.phoneCall,
              builder: (_, call, __) {
                final note = call ? Rtc.waitNote : (Rtc.deafIn('room_${widget.roomId}') ? 'The app owner muted you: no room sound' : voiceNote);
                if (note.isEmpty) return const SizedBox.shrink();
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: note == Rtc.waitNote ? Rtc.notOnCall : null,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: note == Rtc.waitNote ? 6 : 0),
                    child: Text(note, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: kSub)),
                  ),
                );
              },
            ),
            // shared video plays right here as a screen above the mics (seats stay below)
            if ((info['video'] ?? '').toString().isNotEmpty)
              RoomVideoScreen(
                key: ValueKey('${info['video']}'),
                url: (info['video'] ?? '').toString(),
                at: info['videoAt'] is Timestamp ? (info['videoAt'] as Timestamp).toDate() : null,
                pos: (_videoSt['pos'] as num?)?.toDouble() ?? 0,
                stop: _videoSt['stop'] == true,
                vol: (_videoSt['vol'] as num?)?.toInt() ?? 70,
                quiet: Rtc.deafIn('room_${widget.roomId}'),
                onSet: _videoSet,
                onNext: _shareVideo,
                canClose: _boss,
                onClose: () => room.update({'video': ''}).catchError((_) {}),
              ),
            // the app owner's message on top of the room (shows for everyone for 12 seconds)
            if (_topMsgOn) _topMsgBar(),
            // seats (effects never cover them)
            ValueListenableBuilder<Set<int>>(
              valueListenable: Rtc.talking,
              builder: (_, talking, __) => Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 6), // mics close under the top strip (no big empty gap)
                child: Stack(children: [
                  Wrap(
                    // a bit more room between mics (side to side and row to row)
                    alignment: WrapAlignment.center,
                    spacing: 0,
                    runSpacing: 0,
                    children: [for (var i = 0; i < nSeats; i++) _seat(i, talking)],
                  ),
                  // not an empty room: the server has not said yet who sits here
                  if (!_seatsIn)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(20)),
                            child: const Row(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: kGold)),
                              SizedBox(width: 9),
                              Text('Loading the room...', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                            ]),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            // lower area: chat with effects on top of it
            Expanded(
              child: Stack(clipBehavior: Clip.none, children: [
                // chat stays in the lower part only (max ~30% of the screen, 78% wide),
                // newest at the bottom and older lines fading out at the top.
                // Chat tab (owner 20 Dec): the messages rise a little over the mics and turn see-through,
                // so more of every message can be read (taps on the mics above still reach the mics)
                Positioned(
                  left: 0,
                  bottom: 0,
                  // under the All / Chat / Gifts tabs, never behind them (owner 31 Dec: the date slid under "All")
                  top: _chatTab == 'Chat' ? -MediaQuery.of(context).size.height * 0.17 : 27,
                  child: SizedBox(
                    width: MediaQuery.of(context).size.width * (_chatTab == 'Chat' ? 0.86 : 0.80),
                    child: Opacity(opacity: _chatTab == 'Chat' ? 0.8 : 1, child: ShaderMask(
                      shaderCallback: (r) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.white, Colors.white],
                        stops: [0, 0.12, 1],
                      ).createShader(r),
                      blendMode: BlendMode.dstIn,
                      child: Builder(builder: (_) {
                        final shown = _chatTab == 'Chat'
                            ? msgs.where((m) => m['type'] == 'text' || m['type'] == 'image').toList()
                            : _chatTab == 'Gifts'
                                ? msgs.where((m) => m['type'] == 'gift').toList()
                                : msgs;
                        // the room announcement is the first line of the chat (right under the mics) when you come in
                        // only a real announcement (no default welcome text - it took too much space)
                        final note = (info['notice'] ?? '').toString().trim();
                        final hasNote = note.isNotEmpty && _chatTab == 'All';
                        final cap = Me.isOwner ? 150 : 40;
                        final cnt = shown.length > cap ? cap : shown.length;
                        return ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.fromLTRB(8, 14, 4, 4),
                          itemCount: cnt + (hasNote ? 1 : 0),
                          itemBuilder: (_, i) {
                            if (i == cnt) return _noticeLine(note);
                            final m = shown[shown.length - 1 - i];
                            if (!Me.isOwner) return _msg(m);
                            // owner: every line with its date + time, and a date heading when the day changes
                            final at = m['at'] is Timestamp ? (m['at'] as Timestamp).toDate() : null;
                            final older = shown.length - 2 - i >= 0 ? shown[shown.length - 2 - i] : null;
                            final oAt = older != null && older['at'] is Timestamp ? (older['at'] as Timestamp).toDate() : null;
                            final newDay = at != null && (oAt == null || oAt.day != at.day || oAt.month != at.month || oAt.year != at.year);
                            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (newDay)
                                Center(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(vertical: 6),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                                    child: Text(_dayLabel(at), style: const TextStyle(fontSize: 11, color: Color(0xFFFFD36A), fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              if (at != null)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(_timeLabel(at), style: const TextStyle(fontSize: 10, color: Colors.white54)),
                                ),
                              _msg(m),
                            ]);
                          },
                        );
                      }),
                    )),
                  ),
                ),
                // All / Chat / Gifts (like his reference): pick what the chat shows
                Positioned(
                  left: 4,
                  top: 0,
                  child: Container(
                    key: _tabsKey,
                    padding: const EdgeInsets.fromLTRB(8, 0, 6, 1),
                    // Chat tab: the messages rise up behind the tabs, so the tabs stand on dark glass there
                    decoration: _chatTab == 'Chat' ? BoxDecoration(color: const Color(0xD9101018), borderRadius: BorderRadius.circular(12)) : null,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (final t in const ['All', 'Chat', 'Gifts'])
                      GestureDetector(
                        onTap: () => setState(() => _chatTab = t),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 16),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Text(t,
                                style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: _chatTab == t ? FontWeight.w900 : FontWeight.w600,
                                    color: _chatTab == t ? Colors.white : Colors.white60)),
                            const SizedBox(height: 2),
                            Container(width: 14, height: 2.5, color: _chatTab == t ? kGold : Colors.transparent),
                          ]),
                        ),
                      ),
                    // owner only: search this room's chat by day + time (and words / name)
                    if (Me.isOwner)
                      GestureDetector(
                        onTap: _searchChat,
                        child: const Icon(Icons.manage_search_rounded, size: 22, color: kGold),
                      ),
                  ])),
                ),
                // entry strips sit just under the All / Chat / Gifts tabs (they used to cover the tabs)
                Positioned(
                  left: 8,
                  right: 8,
                  top: 30,
                  child: IgnorePointer(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: banners)),
                ),
                // effects never catch taps (a stuck animation used to block every button in the room)
                Positioned.fill(child: IgnorePointer(child: Stack(alignment: Alignment.center, children: fx))),
              ]),
            ),
            // bottom bar (Second): his black-gold bar art, his gold buttons, big gift box in the middle hump
            if (!kVibe)
              RoomBar(
                onChat: () {
                  setState(() => typing = true);
                  WidgetsBinding.instance.addPostFrameCallback((_) => typeFocus.requestFocus());
                },
                pm: const PmBell(size: 42, art: true),
                onEmoji: _openEmojis,
                onGift: () => _openGifts(),
                onMenu: _openMenu,
                micOn: on && !muted,
                // mic: mute / unmute, only there while I sit on a seat (owner 31 Dec)
                onMic: on ? _toggleMute : null,
              )
            else
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              // Mehfil's own order (owner 23 Dec: the two apps must not look the same): gift first, mic last
              child: Row(children: [
                _round(Icons.card_giftcard_rounded, kPink, () => _openGifts()),
                const SizedBox(width: 8),
                // chat box like before: a shiny rounded "Say hi..." pill (not a second message icon)
                Expanded(child: GestureDetector(
                  onTap: () {
                    setState(() => typing = true);
                    WidgetsBinding.instance.addPostFrameCallback((_) => typeFocus.requestFocus());
                  },
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(colors: kVibe ? const [Color(0xCC103A2D), Color(0xCC060F16)] : const [Color(0xCC1E2D55), Color(0xCC0F1630)]),
                      border: Border.all(color: const Color(0x99FFD36A), width: 1),
                    ),
                    child: const Row(children: [
                      Icon(Icons.chat_bubble_outline_rounded, size: 16, color: Color(0xFFFFD36A)),
                      SizedBox(width: 6),
                      Flexible(child: Text('Say hi...', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600))),
                    ]),
                  ),
                )),
                const SizedBox(width: 8),
                _round(Icons.emoji_emotions_rounded, kGold, _openEmojis),
                const SizedBox(width: 8),
                // private messages: red count of unread, tap = inbox
                const PmBell(size: 36),
                const SizedBox(width: 8),
                _round(Icons.grid_view_rounded, const Color(0xFF7B3CFF), _openMenu),
                if (on) const SizedBox(width: 8),
                // mic button shows only after sitting on a seat: tap = mute / unmute
                if (on) _round(muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    muted ? kCard2 : _acc, () {
                  if (!on) {
                    final free = List.generate(nSeats, (i) => i)
                        .where((i) => seats[i] == null || (seats[i]!['uid'] == null && seats[i]!['locked'] != true));
                    if (free.isEmpty) {
                      toast(context, 'All seats are taken');
                    } else {
                      _takeSeat(free.first);
                    }
                  } else {
                    _toggleMute();
                  }
                }),
              ]),
            ),
          ]),
          // Treasure Rocket: low on the right side, above the chat bar (like the reference app)
          // someone sent me a private message: a small box pops up above the bar (tap = open that chat)
          // PmPopup now lives app-wide (main.dart builder), shown on every screen
          // Games box right under the rocket, same size: Ludo, Carrom, Chess, Snake, Domino, Colour Cards
          // Second: Rocket, under it the game remote (owner 31 Dec), under that the Music button,
          // which floats: anyone can drag it anywhere on the screen
          if (kVibe)
            Positioned(
              left: 8, // Mehfil: rocket + games on the left side
              bottom: 68, // low, just above the chat bar
              child: GamesTile(onTap: () => openAllGames(context, room, roomOwner: iOwn)),
            ),
          if (!kVibe)
            Positioned(
              right: 8,
              bottom: kSideGames,
              child: RoomGamesButton(onTap: () => openAllGames(context, room, roomOwner: iOwn)),
            ),
          DragFloat(
              startRight: kVibe ? 8 : 11, // its middle under the middle of the game button
              startBottom: kSideMusic,
              child: MusicTile(onTap: () => openRoomMusic(context, onMic: mySeat != null, onYouTube: _boss ? _shareVideo : null)),
            ),
          Positioned(
            right: kVibe ? null : 8,
            left: kVibe ? 8 : null,
            bottom: kVibe ? 162 : kSideRocket,
            // the moving rocket, always the last one, the golden king (owner 31 Dec)
            child: RoomRocketTile(onTap: () => showRocket(context, room), child: rocketLaunch(3, 70)),
          ),
          // typing panel: sits right on top of the keyboard, shows the newest chat and what you type
          if (typing)
            Positioned.fill(
              child: GestureDetector(
                onTap: () => typeFocus.unfocus(),
                child: Container(color: Colors.black38),
              ),
            ),
          if (typing)
            Positioned(
              left: 0,
              right: 0,
              bottom: (MediaQuery.of(context).viewInsets.bottom - MediaQuery.of(context).padding.bottom).clamp(0.0, 9999.0),
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                decoration: const BoxDecoration(
                  color: Color(0xF2141022),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 150),
                    child: ListView.builder(
                      reverse: true,
                      shrinkWrap: true,
                      padding: const EdgeInsets.only(bottom: 6),
                      itemCount: msgs.length > 12 ? 12 : msgs.length,
                      itemBuilder: (_, i) => Transform.scale(
                          scale: 0.9, alignment: Alignment.centerLeft, child: _msg(msgs[msgs.length - 1 - i])),
                    ),
                  ),
                  // replying to: the quoted line, x to cancel
                  if (_replyTo != null)
                    Row(children: [
                      const Icon(Icons.reply_rounded, size: 16, color: kGold),
                      const SizedBox(width: 4),
                      Expanded(child: _quote(_replyTo!)),
                      GestureDetector(
                        onTap: () => setState(() => _replyTo = null),
                        child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close_rounded, size: 16, color: Colors.white54)),
                      ),
                    ]),
                  Row(children: [
                    _round(Icons.image_rounded, Skin.s.card, () {
                      typeFocus.unfocus();
                      setState(() => typing = false);
                      _sendPicture();
                    }),
                    const SizedBox(width: 6),
                    _round(Icons.emoji_emotions_rounded, Skin.s.card, () {
                      typeFocus.unfocus();
                      setState(() => typing = false);
                      _openEmojis();
                    }),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: ctl,
                        focusNode: typeFocus,
                        autofocus: true,
                        maxLength: 300,
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.send,
                        style: const TextStyle(color: kText, fontSize: 15),
                        onSubmitted: (_) => _sendTyped(),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: 'Say something...',
                          hintStyle: const TextStyle(color: kSub),
                          filled: true,
                          fillColor: Colors.white10,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _round(Icons.send_rounded, Skin.s.accent, _sendTyped),
                  ]),
                ]),
              ),
            ),
          // gifts: big SVGA show, then flight to every chosen mic
          Positioned.fill(child: IgnorePointer(child: Stack(clipBehavior: Clip.none, children: flyFx))),
          Positioned.fill(child: LuckyStreamLayer(
            key: _streamKey,
            // typing: keyboard + the field (up to 3 lines) + the quoted line stay free
            keep: _typeHigh(context),
          )), // lucky gifts: a stream of big gifts to the seat
          Positioned.fill(child: IgnorePointer(child: Stack(clipBehavior: Clip.none, children: luckyFx))),
          if (comboGift != null)
            comboSpot(
              keep: _typeHigh(context),
              child: ComboButton(
                gift: comboGift!,
                combo: comboN,
                tick: comboTick,
                onTap: () => _sendGift(comboGift!, comboTo, comboCount, combo: true),
                onEnd: () {
                  if (mounted) setState(() => comboGift = null);
                },
              ),
            ),
          ]),
        ),
      ),
      ),
    );
  }

  // room bar buttons blend with the app's theme: dark glass in the theme colour, icon in the theme's gold
  // (Second: night blue + gold, Mehfil: royal wine + champagne); the gift button keeps a soft highlight
  /// Owner: tap a day = the whole room chat of that day (no words to type, owner 25 Dec)
  Future<void> _searchChat() async {
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
      helpText: 'Tap a day to see its chat',
    );
    if (day == null || !mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => DayChatPage(room: room, title: (info['title'] ?? 'Room').toString(), day: day)));
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static String _dayLabel(DateTime t) => '${t.day} ${_months[t.month - 1]} ${t.year}';
  static String _timeLabel(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${t.day} ${_months[t.month - 1]}  $h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  /// what the keyboard, the typing line and the quoted line take from below while one types, else 0
  double _typeHigh(BuildContext context) =>
      typing ? (MediaQuery.of(context).viewInsets.bottom - MediaQuery.of(context).padding.bottom).clamp(0.0, 9999.0) + 92 + (_replyTo != null ? 48 : 0) : 0;

  /// one of his gold room buttons (black glass + gold rim)
  Widget _round(IconData i, Color c, VoidCallback f) {
    final base = kVibe ? const Color(0xFF103A2D) : const Color(0xFF172443);
    final hot = c == kPink; // gift
    return GestureDetector(
      onTap: f,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hot
                  ? (kVibe ? const [Color(0xFFA3E9D6), Color(0xFF258E71)] : const [Color(0xFFFFD36A), Color(0xFFB8862B)])
                  : [base.withValues(alpha: 0.45), Color.lerp(base, Colors.black, 0.5)!.withValues(alpha: 0.45)]),
          border: Border.all(color: kGold.withValues(alpha: hot ? 0.9 : 0.45), width: 1),
          boxShadow: [BoxShadow(color: kGold.withValues(alpha: 0.18), blurRadius: 8)],
        ),
        child: Icon(i, color: hot ? (kVibe ? const Color(0xFF082A21) : const Color(0xFF2A0A12)) : (c == kCard2 ? kSub : kGold), size: 19),
      ),
    );
  }
}

// keeps "dart:math" used for future seat shuffles
int seatRand(int n) => Random().nextInt(n);


/// Seat with a VIP/SVIP frame: the picture is a perfect circle as big as an empty mic seat,
/// and the moving frame is drawn around it (larger than the seat) so its hole fits the picture.
/// picture size on a mic, as a part of the seat: matches the gold ring of an empty mic
const double kSeatPic = 0.84;

/// how wide the round picture itself is on a mic [sz] wide, with the frame [fr] on ('' or 'none' = no frame)
double seatFace(String fr, double sz) {
  if (fr.isEmpty || fr == 'none') return sz * kSeatPic;
  if (!fr.startsWith('frame_pulse_')) return sz * 0.74;
  final hole = (kFrameHole[fr] ?? const [0.0, 0.0, 0.5])[2];
  final want = sz * kSeatPic;
  final fs = (want / hole).clamp(sz, sz * 1.5); // the same sum as in SeatFrame
  return kFrameOver.contains(fr) ? fs * hole : min(fs * hole * 1.04, want);
}

/// "Mic is off": small, INSIDE the round picture, at its bottom right (owner 2 Jan: all of them, never beside or under it).
/// [off] = an empty mic that is switched off for good.
class SeatMicSign extends StatelessWidget {
  final double size, face;
  final bool off;
  const SeatMicSign({super.key, required this.size, required this.face, this.off = false});
  @override
  Widget build(BuildContext context) {
    final r = size * 0.115;
    final d = (face / 2 - r) * 0.7071; // on the slant down to the right, its edge touches the edge of the picture from inside
    return IgnorePointer(
      child: Transform.translate(
        offset: Offset(d, d),
        child: CircleAvatar(
            radius: r,
            backgroundColor: off ? const Color(0xFFD32F2F) : Colors.black87,
            child: Icon(Icons.mic_off_rounded, size: r * 1.4, color: off ? Colors.white : const Color(0xFFFF6B6B))),
      ),
    );
  }
}

/// What lies on one mic: the seat and the picture ([under]), the CP design with the person on the [left], the mic signs,
/// then bubbles and emojis ([over]). [d] = who sits here, or an empty mic that is switched off for good.
class SeatPile extends StatelessWidget {
  final Key? pileKey;
  final double size, col; // one mic; from one mic to the next
  final Widget? cp;
  final Map<String, dynamic>? d, left;
  final List<Widget> under, over;
  const SeatPile({super.key, this.pileKey, required this.size, required this.col, this.cp, this.d, this.left, required this.under, this.over = const []});

  Widget? _sign(Map<String, dynamic>? v) {
    if (v == null) return null;
    if (v['uid'] == null) return v['micOff'] == true ? SeatMicSign(size: size, face: size * kSeatPic, off: true) : null;
    return v['muted'] == true ? SeatMicSign(size: size, face: seatFace((v['fr'] ?? '').toString(), size)) : null;
  }

  @override
  Widget build(BuildContext context) {
    final mine = _sign(d), his = cp == null ? null : _sign(left);
    return SizedBox(
      width: size,
      height: size,
      child: OverflowBox(
        maxWidth: size * 2.6,
        maxHeight: size * 2.6,
        child: Stack(key: pileKey, alignment: Alignment.center, clipBehavior: Clip.none, children: [
          ...under,
          // the design takes no room of its own: a wide one pushed the mic sign onto the next mic (owner 2 Jan)
          if (cp != null) Positioned.fill(child: OverflowBox(minWidth: 0, minHeight: 0, maxWidth: size * 2.6, maxHeight: size * 2.6, child: cp)),
          // it lies over the corner of the picture on its left: that person's mic sign once more, on top of it
          if (his != null) Transform.translate(offset: Offset(-col, 0), child: his),
          if (mine != null) mine,
          ...over,
        ]),
      ),
    );
  }
}

class SeatFrame extends StatelessWidget {
  final String frame;
  final double size;
  final Map<String, dynamic> d;
  const SeatFrame({super.key, required this.frame, required this.size, required this.d});
  @override
  Widget build(BuildContext context) {
    final h = kFrameHole[frame] ?? const [0.0, 0.0, 0.5];
    // frame no more than 1.45x the seat, so it never covers the seats beside it
    // the picture stays as big as an empty mic seat; the frame is drawn bigger around it (its full design shows)
    // frame big enough that its hole fits the picture; the picture then sits INSIDE the hole
    // (never over the frame's design), so frame and picture are each clearly seen
    // picture as big as an empty mic seat (never smaller inside a frame); the frame grows a little so its hole fits it
    final want = size * kSeatPic;
    // the picture is ALWAYS the same size, frame or no frame; only the frame grows around it
    // the frame must fit the mic (never spill over the mics beside it): at most 1.5x the seat;
    // the picture then fits the frame's round hole
    final fs = (want / h[2]).clamp(size, size * 1.5);
    final hole = fs * h[2] * 1.04;
    final ps = hole < want ? hole : want;
    if (kFrameOver.contains(frame)) {
      // the new frames lie over the photo: nothing of the design is covered
      final pd = fs * h[2];
      return SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          ClipOval(child: Container(color: Colors.black, width: pd, height: pd, child: FittedBox(fit: BoxFit.cover,
              child: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: pd, ring: false)))),
          IgnorePointer(
            child: OverflowBox(
              maxWidth: fs,
              maxHeight: fs,
              child: Transform.translate(
                offset: Offset(-h[0] * fs, h[1] * fs),
                child: SizedBox(width: fs, height: fs, child: ZipAnim('assets/$frame.zip', size: fs, fps: 12)),
              ),
            ),
          ),
        ]),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        IgnorePointer(
          child: OverflowBox(
            maxWidth: fs,
            maxHeight: fs,
            child: Transform.translate(
              offset: Offset(-h[0] * fs, h[1] * fs),
              child: SizedBox(width: fs, height: fs, child: ZipAnim('assets/$frame.zip', size: fs, fps: 12)),
            ),
          ),
        ),
        // picture ON TOP of the frame: always a perfect circle, never cut by the frame's hole
        Container(
          width: ps,
          height: ps,
          // thin dark line + gold edge: the picture is clearly separate from the frame around it
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black), // no yellow ring
          child: ClipOval(child: SizedBox(width: ps, height: ps, child: FittedBox(fit: BoxFit.cover,
              child: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: ps, ring: false)))),
        ),
      ]),
    );
  }
}

/// a long room name split into 2 lines at the space nearest the middle (short names stay 1 line)
List<String> _titleLines(String t) {
  final r = t.runes.length;
  if (r <= 16) return [t];
  final mid = t.length ~/ 2;
  var cut = -1;
  for (var d = 0; d < mid; d++) {
    if (mid + d < t.length && t[mid + d] == ' ') { cut = mid + d; break; }
    if (mid - d > 0 && t[mid - d] == ' ') { cut = mid - d; break; }
  }
  if (cut <= 0) {
    // no space: cut by letters (never inside an emoji pair)
    final rs = t.runes.toList();
    final h = rs.length ~/ 2;
    return [String.fromCharCodes(rs.sublist(0, h)), String.fromCharCodes(rs.sublist(h))];
  }
  return [t.substring(0, cut).trim(), t.substring(cut).trim()];
}

/// one line that slides slowly left and back when it is wider than its space
class SlideLine extends StatefulWidget {
  final Widget child;
  const SlideLine({super.key, required this.child});
  @override
  State<SlideLine> createState() => _SlideLineState();
}

class _SlideLineState extends State<SlideLine> {
  final sc = ScrollController();
  bool _on = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    while (mounted && _on) {
      await Future.delayed(const Duration(milliseconds: 1500));
      if (!mounted || !sc.hasClients) return;
      final max = sc.position.maxScrollExtent;
      if (max <= 0) return; // fits: no sliding
      await sc.animateTo(max, duration: Duration(milliseconds: (max * 28).toInt().clamp(800, 9000)), curve: Curves.linear);
      await Future.delayed(const Duration(milliseconds: 1200));
      if (!mounted || !sc.hasClients) return;
      await sc.animateTo(0, duration: Duration(milliseconds: (max * 28).toInt().clamp(800, 9000)), curve: Curves.linear);
    }
  }

  @override
  void dispose() {
    _on = false;
    sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: sc,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: widget.child,
      );
}

/// Room power badge with a light sweeping over it: owner = gem plate with the word, supervisor / admin = picture tag only
class RoleGem extends StatefulWidget {
  final String role;
  const RoleGem(this.role, {super.key});
  @override
  State<RoleGem> createState() => _RoleGemState();
}

class _RoleGemState extends State<RoleGem> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.role;
    final cols = r == 'Owner'
        ? const [Color(0xFFFFF1B0), Color(0xFFF5B800), Color(0xFFB87300)]
        : r == 'Admin'
            ? const [Color(0xFFB8FFF0), Color(0xFF19C9A0), Color(0xFF0B7A62)]
            : const [Color(0xFFF0D2FF), Color(0xFF9A4DFF), Color(0xFF5517B8)];
    final ic = r == 'Owner' ? Icons.workspace_premium_rounded : (r == 'Admin' ? Icons.shield_rounded : Icons.star_rounded);
    // supervisor and admin: a picture tag, no written word (owner 23 Dec) - purple hexagon + star / green shield + key
    final shape = r == 'Admin' ? Icons.shield_rounded : Icons.hexagon_rounded;
    final Widget plate = r != 'Owner'
        ? Semantics(
            label: r == 'Admin' ? 'Room admin' : 'Room supervisor',
            child: SizedBox(
              width: 22,
              height: 22,
              child: Stack(alignment: Alignment.center, children: [
                Icon(shape, size: 22, color: Colors.white, shadows: [Shadow(color: cols[1], blurRadius: 7)]),
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (rc) => LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols).createShader(rc),
                  child: Icon(shape, size: 19, color: Colors.white),
                ),
                Icon(r == 'Admin' ? Icons.vpn_key_rounded : Icons.star_rounded,
                    size: r == 'Admin' ? 9 : 12,
                    color: Colors.white,
                    shadows: const [Shadow(color: Colors.black54, blurRadius: 2, offset: Offset(0, 0.6))]),
              ]),
            ),
          )
        : Container(
      height: 17,
      padding: const EdgeInsets.fromLTRB(2, 0, 6, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: cols),
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(9), right: Radius.circular(5)),
        border: Border.all(color: Colors.white, width: 0.9),
        boxShadow: [BoxShadow(color: cols[1].withValues(alpha: 0.7), blurRadius: 6)],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
              shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.28), border: Border.all(color: Colors.white70, width: 0.6)),
          child: Icon(ic, size: 9.5, color: Colors.white),
        ),
        const SizedBox(width: 2),
        Text(r,
            style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: 0.2,
                shadows: [Shadow(color: Colors.black45, blurRadius: 2, offset: Offset(0, 0.6))])),
      ]),
    );
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) {
        final t = a.value * 3 - 1;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rc) => LinearGradient(
            begin: Alignment(t - 0.35, -1),
            end: Alignment(t + 0.35, 1),
            colors: const [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)],
          ).createShader(rc),
          child: child,
        );
      },
      child: plate,
    );
  }
}

/// the whole chat of one day in a room, for the app owner: loads more while scrolling, deleted lines are marked
class DayChatPage extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> room;
  final String title;
  final DateTime day;
  const DayChatPage({super.key, required this.room, required this.title, required this.day});
  @override
  State<DayChatPage> createState() => _DayChatPageState();
}

class _DayChatPageState extends State<DayChatPage> {
  late DateTime day = widget.day;
  final list = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> gone = [];
  DocumentSnapshot<Map<String, dynamic>>? last;
  bool busy = false, all = false;
  String err = '';
  int run = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Query<Map<String, dynamic>> _q(String col) => widget.room
      .collection(col)
      .where('at', isGreaterThanOrEqualTo: Timestamp.fromDate(DateTime(day.year, day.month, day.day)))
      .where('at', isLessThan: Timestamp.fromDate(DateTime(day.year, day.month, day.day + 1)))
      .orderBy('at');

  Future<void> _start() async {
    final me = ++run;
    setState(() {
      list.clear();
      gone = [];
      last = null;
      all = busy = false;
      err = '';
    });
    try {
      final g = await _q('deleted').get().timeout(const Duration(seconds: 20));
      if (!mounted || me != run) return;
      gone = [for (final d in g.docs) {...d.data(), '_del': (d.data()['delBy'] ?? '').toString()}];
    } catch (_) {}
    if (mounted && me == run) await _more();
  }

  int _ms(Map<String, dynamic> m) => m['at'] is Timestamp ? (m['at'] as Timestamp).millisecondsSinceEpoch : 0;

  Future<void> _more() async {
    if (busy || all) return;
    final me = run;
    setState(() {
      busy = true;
      err = '';
    });
    try {
      var q = _q('messages').limit(200);
      if (last != null) q = q.startAfterDocument(last!);
      final r = await q.get().timeout(const Duration(seconds: 25));
      if (!mounted || me != run) return;
      setState(() {
        list.addAll(r.docs.map((d) => d.data()));
        if (r.docs.isNotEmpty) last = r.docs.last;
        all = r.docs.length < 200;
        final upTo = all || list.isEmpty ? 1 << 60 : _ms(list.last);
        list.addAll(gone.where((m) => _ms(m) <= upTo));
        gone.removeWhere((m) => _ms(m) <= upTo);
        list.sort((a, b) => _ms(a).compareTo(_ms(b)));
        busy = false;
      });
    } catch (e) {
      if (mounted && me == run) {
        setState(() {
          busy = false;
          err = 'Could not load - tap to try again';
        });
      }
    }
  }

  Future<void> _pick() async {
    final d = await showDatePicker(context: context, initialDate: day, firstDate: DateTime(2024), lastDate: DateTime.now(), helpText: 'Tap a day to see its chat');
    if (d == null || !mounted) return;
    day = d;
    _start();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text('${_LiveRoomPageState._dayLabel(day)} - ${widget.title}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          actions: [IconButton(onPressed: _pick, icon: const Icon(Icons.calendar_month_rounded, color: kGold))],
        ),
        body: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 600 && err.isEmpty) _more();
            return false;
          },
          child: list.isEmpty && all
              ? const Center(child: Text('No chat on this day', style: TextStyle(color: kSub)))
              : ListView.builder(
                  itemCount: list.length + 1,
                  itemBuilder: (_, i) {
                    if (i == list.length) {
                      return Padding(
                        padding: const EdgeInsets.all(18),
                        child: Center(
                            child: err.isNotEmpty
                                ? TextButton(onPressed: _more, child: Text(err))
                                : busy
                                    ? const CircularProgressIndicator()
                                    : all
                                        ? const Text('End of this day', style: TextStyle(color: kSub, fontSize: 12))
                                        : TextButton(onPressed: _more, child: const Text('Show more'))),
                      );
                    }
                    final m = list[i];
                    final at = m['at'] is Timestamp ? (m['at'] as Timestamp).toDate() : null;
                    final img = m['type'] == 'image' ? picBytes((m['img'] ?? '').toString()) : null;
                    final what = m['type'] == 'join'
                        ? 'joined the room'
                        : m['type'] == 'gift'
                            ? 'sent ${m['gift'] ?? 'a gift'} x${m['count'] ?? 1}${(m['to'] ?? '').toString().isNotEmpty ? ' to ${m['to']}' : ''}'
                            : (m['text'] ?? '').toString();
                    return ListTile(
                      dense: true,
                      title: Text('${m['name'] ?? ''}  (ID ${m['sid'] ?? ''})', style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (img != null) Padding(padding: const EdgeInsets.only(top: 4), child: Image.memory(img, width: 160)) else Text(what),
                        if (m['_del'] != null) Text('Deleted by ${m['_del']}', style: const TextStyle(color: Color(0xFFFF6B6B), fontSize: 11, fontWeight: FontWeight.w800)),
                      ]),
                      trailing: Text(at == null ? '' : _LiveRoomPageState._timeLabel(at), style: const TextStyle(fontSize: 11, color: kSub)),
                    );
                  },
                ),
        ),
      );
}

/// one gift in the panel (owner 28 Dec, like his two screenshots): no card behind it, the picture bright and large on the
/// dark panel, name and coin price below; only the picked one has a frame and moves
class _GiftCell extends StatelessWidget {
  final Gift g;
  final bool on;
  const _GiftCell(this.g, this.on);
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final s = min(box.maxWidth - 6, box.maxHeight - 38);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: on ? const Color(0x26FFD45E) : Colors.transparent,
            border: Border.all(color: on ? const Color(0xFFFFD45E) : Colors.transparent, width: 1.5),
          ),
          child: Stack(children: [
            Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: s,
                height: s,
                child: on && giftAnimPath(g) == null && !g.pic.startsWith('f3d/') ? SvgaView(giftSvga(g), placeholder: giftPic(g, s)) : giftPic(g, s, moving: on && g.tab != 'Old'),
              ),
              Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, height: 1.25, fontWeight: FontWeight.w600, color: Colors.white)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Image.asset('assets/coin.png', width: 12, height: 12, errorBuilder: (_, __, ___) => const Icon(Icons.monetization_on_rounded, size: 12, color: kGold)),
                Text(' ${fmt(g.price)}', style: const TextStyle(fontSize: 11.5, height: 1.25, color: Color(0xFFE6DFC8))),
              ]),
            ]),
            if (!kVibe && kWorldGifts.contains(g.pic))
              Positioned(
                left: 0,
                top: 1,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A3208), Color(0xFF1C1204)]),
                      border: Border.all(color: const Color(0xFFFFD36B), width: .9),
                      boxShadow: const [BoxShadow(color: Color(0x66FFB52E), blurRadius: 5)]),
                  child: ShaderMask(
                      shaderCallback: (r) => const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF3C0), Color(0xFFFFC12E)]).createShader(r),
                      child: const Text('Worldwide', style: TextStyle(fontSize: 9, height: 1.1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white))),
                ),
              ),
            if (g.tab == 'Lucky')
              Positioned(
                left: 2,
                top: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), gradient: const LinearGradient(colors: [Color(0xFF2ECC71), Color(0xFF1E8E4E)])),
                  child: const Text('Lucky', style: TextStyle(fontSize: 8.5, height: 1.1, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white)),
                ),
              ),
          ]),
        );
      });
}
