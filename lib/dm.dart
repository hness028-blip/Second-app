import 'newyear.dart';
import 'ownertools.dart' show Restrict;
// Private chat (1-on-1): text, pictures and moving emojis.
// chats/{a_b} holds both IDs, names, small pictures, last line and unread counts;
// chats/{a_b}/msgs holds the messages.
import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'swipereply.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'cloud.dart';
import 'cpflow.dart' show CpChatCard, cpSheet;
import 'picguard.dart' show pickChatPicture, pickChatPictureCrop, pictureIsClean;
import 'roombar.dart' show RoomIcon, SoftRound;
import 'flavor.dart';
import 'state.dart';
import 'ui.dart';
import 'me.dart' show toast;
import 'worldgift.dart' show WorldGifts;
import 'bubbles.dart' show VipBubble;
import 'roomplus.dart' show navKey;
import 'notes.dart';
import 'official.dart' show iAmOfficial, isOfficial;
import 'officialhub.dart';
import 'ownerpro.dart' show reportUser;
import 'feed.dart' show PostPage;
import 'picclip.dart';
import 'words.dart';
import 'track.dart' show ChatTopCard;

String _pair(String a, String b) => (a.compareTo(b) < 0) ? '${a}_$b' : '${b}_$a';
CollectionReference<Map<String, dynamic>> get _chats => Cloud.db.collection('chats');

/// the private chat open on screen right now (no popup for it)
String openChatId = '';

/// Sends a private message without opening the chat (room invites etc.). true = sent.
Future<bool> sendPmTo(String id, String name, String pic, String type, String body, [Map<String, dynamic> extra = const {}]) async {
  if (Cloud.user == null || id.isEmpty || id == Me.shownId) return false;
  final chat = _chats.doc(_pair(Me.shownId, id));
  try {
    // one step: when it had to wait on the phone and the app was closed, only the line arrived and the other person never saw it
    final w = Cloud.db.batch();
    w.set(chat.collection('msgs').doc(), {'from': Me.shownId, 'type': type, 'text': body, ...extra, 'at': FieldValue.serverTimestamp()});
    w.set(chat, {
      'ids': [Me.shownId, id],
      'names': {Me.shownId: Me.name, id: name},
      'pics': {Me.shownId: Me.pic, if (pic.isNotEmpty) id: pic},
      'last': body,
      'lastFrom': Me.shownId,
      'at': FieldValue.serverTimestamp(),
      'unread': {id: FieldValue.increment(1), Me.shownId: 0},
    }, SetOptions(merge: true));
    await w.commit();
    return true;
  } catch (_) {
    return false;
  }
}

/// A message written by the app itself: from / to are IDs, one of them is an app name like COINS (the sections of Official, notes.dart).
Future<void> sendPmAs(String from, String fromName, String to, String toName, String body, [Map<String, dynamic> extra = const {}, bool quiet = false]) async {
  if (Cloud.user == null || from.isEmpty || to.isEmpty || from == to) return;
  final w = Cloud.db.batch();
  putPmAs(w, from, fromName, to, toName, body, extra, quiet);
  await w.commit();
}

/// [quiet]: only to look at, no alert and no unread mark.
/// the same as a part of a bigger step: what it tells about and the message arrive together, or both do not
void putPmAs(WriteBatch w, String from, String fromName, String to, String toName, String body, [Map<String, dynamic> extra = const {}, bool quiet = false]) {
  final chat = _chats.doc(_pair(from, to));
  w.set(chat.collection('msgs').doc(), {'from': from, 'type': 'text', 'text': body, ...extra, 'at': FieldValue.serverTimestamp()});
  w.set(chat, {
    'ids': [from, to],
    'names': {if (fromName.isNotEmpty) from: fromName, if (toName.isNotEmpty) to: toName},
    'last': body.split('\n').first,
    'lastFrom': from,
    'at': FieldValue.serverTimestamp(),
    'unread': {to: FieldValue.increment(quiet ? 0 : 1)},
  }, SetOptions(merge: true));
}

/// Following someone puts their chat in my Chats list right away (no message needed, nothing unread).
Future<void> addChatFor(String id, String name, String pic) async {
  if (Cloud.user == null || id.isEmpty || id == Me.shownId) return;
  try {
    final chat = _chats.doc(_pair(Me.shownId, id));
    final s = await chat.get();
    if (s.exists) return;
    await chat.set({
      'ids': [Me.shownId, id],
      'names': {Me.shownId: Me.name, id: name},
      'pics': {Me.shownId: Me.pic, if (pic.isNotEmpty) id: pic},
      'last': 'You followed $name - say hi!',
      'lastFrom': Me.shownId,
      'at': FieldValue.serverTimestamp(),
      'unread': {id: 0, Me.shownId: 0},
    }, SetOptions(merge: true));
  } catch (_) {}
}

/// Deletes the chat with [id] from MY Messages only (owner 2 Jan). Nothing is taken off the server: the other person and the
/// owner keep every message; on my side only what comes after this moment is shown. The owner himself has no delete.
/// [upTo] / [seen]: the newest line and the unread ones I had in front of me. true = deleted.
Future<bool> deleteMyChat(String id, {int upTo = 0, int seen = 0}) async {
  final me = Me.shownId;
  if (Cloud.user == null || Me.isOwner || id.isEmpty || me.isEmpty) return false;
  final chat = _chats.doc(_pair(me, id));
  try {
    await Cloud.db.runTransaction((t) async {
      final card = (await t.get(chat)).data();
      if (card == null) return;
      final g = goneCard(card, me, upTo: upTo, seen: seen);
      t.update(chat, {'gone.$me': Timestamp.fromMillisecondsSinceEpoch(g.gone), 'unread.$me': g.unread});
    }).timeout(const Duration(seconds: 15));
    return true;
  } catch (_) {
    return false;
  }
}

/// asks once, then deletes; true = deleted
Future<bool> askDeleteChat(BuildContext context, String id, String name, {int Function()? upTo, int seen = 0}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: const Text('Delete this chat?', style: TextStyle(color: kText)), // own colours: Messages has a light theme
      content: Text('The chat with $name goes away from your Messages. The other person keeps their copy.', style: const TextStyle(color: kText)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No', style: TextStyle(color: kSub))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete', style: TextStyle(color: Color(0xFFFF6B6B)))),
      ],
    ),
  );
  if (ok != true) return false;
  final done = await deleteMyChat(id, upTo: upTo?.call() ?? 0, seen: seen);
  if (context.mounted) toast(context, done ? 'Chat deleted' : 'Could not delete the chat - check your internet and try again');
  return done;
}

void openDm(BuildContext context, {required String id, required String name, String pic = ''}) {
  if (id.isEmpty || id == Me.shownId) return;
  final sec = Sec.byId(id);
  if (sec != null) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => NotesPage(sec)));
    return;
  }
  Navigator.push(context, MaterialPageRoute(builder: (_) => DmPage(id: id, name: name, pic: pic)));
}

/// Number of unread private messages (for a red dot).
Stream<int> dmUnread() {
  if (Cloud.user == null || Me.shownId.isEmpty) return Stream.value(0);
  return _chats.where('ids', arrayContains: Me.shownId).snapshots().map((q) => q.docs.fold<int>(0, (a, d) {
        final u = (d.data()['unread'] as Map?)?[Me.shownId];
        return a + (u is int ? u : 0);
      }));
}

class InboxPage extends StatelessWidget {
  const InboxPage({super.key});
  @override
  Widget build(BuildContext context) => MsgPage('Messages',
      child: Cloud.user == null
          ? Center(child: Text('Log in to chat', style: TextStyle(color: nySub)))
          : InboxBuilder((context, box, err) => Column(children: [
                msgCard(3, OfficialRow(box)),
                if (!NewYear.on) const Divider(height: 1, color: Colors.white10),
                Expanded(child: _people(box, err)),
              ])));

  Widget _people(Inbox? box, Object? err) {
    if (err != null) return Center(child: Text('Could not load: $err', style: TextStyle(color: nySub)));
    if (box == null) return const Center(child: CircularProgressIndicator());
    final list = box.people;
    if (list.isEmpty) {
      return Center(child: Text('No messages yet.\nOpen someone\'s card and tap Message.', textAlign: TextAlign.center, style: TextStyle(color: nySub)));
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => NewYear.on ? const SizedBox.shrink() : const Divider(height: 1, color: Colors.white10),
      itemBuilder: (context, i) {
        final c = list[i];
        return msgCard(i, ListTile(
          leading: Avatar(c.name, pic: c.pic, size: 48),
          // name + the person's ID, so you always know who it is
          title: Row(children: [
            Flexible(child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800))),
            const SizedBox(width: 6),
            Text('ID ${c.id}', style: TextStyle(color: nySub, fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
          subtitle: Text(c.last, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: nySub)),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(msgTime(c.ms), style: TextStyle(color: nySub, fontSize: 11)),
            if (c.unread > 0) Padding(padding: const EdgeInsets.only(top: 4), child: UnreadPill(c.unread)),
          ]),
          onTap: () => openDm(context, id: c.id, name: c.name, pic: c.pic),
          // everybody can delete a chat on the own side; the owner's Messages never lose one
          onLongPress: Me.isOwner ? null : () => askDeleteChat(context, c.id, c.name, upTo: () => c.ms, seen: c.unread),
        ));
      },
    );
  }
}

String _when(DateTime t) => msgTime(t.millisecondsSinceEpoch);

class DmPage extends StatefulWidget {
  const DmPage({super.key, required this.id, required this.name, this.pic = ''});
  final String id, name, pic;
  @override
  State<DmPage> createState() => _DmPageState();
}

class _DmPageState extends State<DmPage> {
  final text = TextEditingController();
  String err = '';

  late final String pair = _pair(Me.shownId, widget.id);
  DocumentReference<Map<String, dynamic>> get chat => _chats.doc(pair);

  @override
  void initState() {
    super.initState();
    openChatId = widget.id;
    _markRead();
    if (Cloud.user != null) {
      _seenSub = chat.snapshots().listen((s) {
        if (!mounted) return;
        final t = (s.data()?['seen'] as Map?)?[widget.id], gone = goneAt(s.data(), Me.shownId);
        if (_msgs == null || gone != _gone) {
          setState(() {
            _gone = gone;
            _msgs = _load();
          });
        }
        if (t is Timestamp && (_seen == null || t.compareTo(_seen!) > 0)) setState(() => _seen = t);
      }, onError: (_) {
        if (mounted && _msgs == null) setState(() => _msgs = _load());
      });
    } else {
      _msgs = _load();
    }
  }

  /// when the other person last had this chat open: my messages up to then show "Seen"
  Timestamp? _seen;
  StreamSubscription? _seenSub;
  int _max = 150;
  int _gone = 0; // I deleted this chat then: nothing older is shown to me
  int _newest = 0; // the newest line on the screen
  Stream<QuerySnapshot<Map<String, dynamic>>>? _msgs; // only once it is known what I deleted, so old lines never flash up
  Stream<QuerySnapshot<Map<String, dynamic>>> _load() {
    Query<Map<String, dynamic>> q = chat.collection('msgs');
    if (_gone > 0) q = q.where('at', isGreaterThanOrEqualTo: Timestamp.fromMillisecondsSinceEpoch(_gone));
    return q.orderBy('at', descending: true).limit(_max).snapshots();
  }

  Future<void> _delete() async {
    final nav = Navigator.of(context);
    if (await askDeleteChat(context, widget.id, widget.name, upTo: () => _newest) && mounted) nav.pop();
  }

  String _readTo = '';

  /// Sent / Seen under my own messages
  Widget _tick(Timestamp at, {Color plain = kSub, Color seen = const Color(0xFF35A8FF)}) {
    final ok = _seen != null && at.compareTo(_seen!) <= 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Text(_when(at.toDate()), style: TextStyle(fontSize: 10, color: plain)),
      const SizedBox(width: 4),
      Icon(ok ? Icons.done_all_rounded : Icons.done_rounded, size: 13, color: ok ? seen : plain),
      Text(ok ? ' Seen' : ' Sent', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: ok ? seen : plain)),
    ]);
  }

  @override
  void dispose() {
    if (openChatId == widget.id) openChatId = '';
    _seenSub?.cancel();
    text.dispose();
    super.dispose();
  }

  Future<void> _markRead() async {
    try {
      await chat.set({'unread': {Me.shownId: 0}, 'seen': {Me.shownId: FieldValue.serverTimestamp()}}, SetOptions(merge: true));
    } catch (_) {}
  }

  /// rule: anyone can send ONE message to anyone; more only after the other person replies or follows
  /// back (the app owner has no limit)
  Future<bool> _mayWrite() async {
    if (Me.isOwner || widget.id == '143' || iAmOfficial) return true; // the owner and officials: always open
    try {
      final msgs = chat.collection('msgs');
      final theirs = await msgs.where('from', isEqualTo: widget.id).limit(1).get();
      if (theirs.docs.isNotEmpty) return true; // they wrote to me
      final f = await Cloud.db.collection('follows').doc('${widget.id}_${Me.shownId}').get();
      if (f.exists) return true; // they follow me
      final mine = await msgs.where('from', isEqualTo: Me.shownId).limit(1).get();
      if (mine.docs.isEmpty) return true; // my first message is always allowed
      // officials can always be written to (owner 23 Dec: complaints straight to them)
      final p = await Cloud.db.collection('pub').doc(widget.id).get();
      return isOfficial((p.data()?['roles'] as List?) ?? const []);
    } catch (_) {
      return true; // never block because of a network hiccup
    }
  }

  /// may I write now? If not, it says why
  Future<bool> _mayNow() async {
    if (Cloud.user == null || Restrict.blocked(context, 'pm', 'private messages')) return false;
    if (await _mayWrite()) return true;
    if (mounted) toast(context, 'You can send one message - wait until ${widget.name} replies or follows you back');
    return false;
  }

  /// the heart beside the picture button (owner 2 Jan): offer a CP here, or end one
  void _cp() => cpSheet(context, id: widget.id, name: widget.name, may: _mayNow, line: (t, x) async {
        // 'it has ended' is only said where I may write; the CP ends either way
        if (x['req'] == null && !await _mayWrite()) return;
        await _send('cp', t, x);
      });

  Future<void> _send(String type, String body, [Map<String, dynamic> extra = const {}]) async {
    if (!await _mayNow()) return;
    final myName = Me.name;
    try {
      final w = Cloud.db.batch(); // line and chat card in one step (see sendPmTo)
      w.set(chat.collection('msgs').doc(), {
        'from': Me.shownId,
        'type': type,
        'text': body,
        // my VIP / SVIP level and chosen bubble: private messages show the same bubble as in rooms
        'tier': Me.svipNow > 0 ? 10 + Me.svipNow : Me.vipNow,
        if (Me.bubble.isNotEmpty) 'bb': Me.bubble,
        ...extra,
        'at': FieldValue.serverTimestamp(),
      });
      w.set(chat, {
        'ids': [Me.shownId, widget.id],
        'names': {Me.shownId: myName, widget.id: widget.name},
        'pics': {Me.shownId: Me.pic, if (widget.pic.isNotEmpty) widget.id: widget.pic},
        'last': type == 'text' ? body : (type == 'image' ? '📷 Picture' : body),
        'lastFrom': Me.shownId,
        'at': FieldValue.serverTimestamp(),
        'unread': {widget.id: FieldValue.increment(1), Me.shownId: 0},
      }, SetOptions(merge: true));
      await w.commit();
      if (err.isNotEmpty && mounted) setState(() => err = '');
    } catch (e) {
      if (mounted) setState(() => err = e.toString().contains('PERMISSION') ? 'Server rules block private chat - owner must allow chats/*' : '$e');
    }
  }

  void _sendText() {
    final t = text.text.trim();
    if (t.isEmpty) return;
    text.clear();
    final out = Words.stars(t); // the owner's name and ID become stars; nothing of a private message goes to anybody else
    final rq = _replyTo;
    setState(() => _replyTo = null);
    _send('text', out.length > 1000 ? out.substring(0, 1000) : out, {if (rq != null) 'rq': rq});
  }

  Future<void> _pickPicture(ImageSource src) async {
    // the whole picture (no crop), any camera; checked for dirty pictures before it goes
    final bytes = await pickChatPictureCrop(context, src);
      if (bytes == null) return; // cancelled
    if (bytes == null) {
      if (mounted) toast(context, 'Could not send this picture - try another one');
      return;
    }
    if (!mounted || !await pictureIsClean(context, bytes, where: 'PM')) return;
    _send('image', '📷', {'img': base64Encode(bytes)});
  }

  void _attach() => showModalBottomSheet(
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
                    if (!await pictureIsClean(context, b, where: 'PM')) return;
                    _send('image', '📷', {'img': base64Encode(b)});
                  }),
            ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Gallery'),
                onTap: () {
                  Navigator.pop(c);
                  _pickPicture(ImageSource.gallery);
                }),
            ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: const Text('Camera'),
                onTap: () {
                  Navigator.pop(c);
                  _pickPicture(ImageSource.camera);
                }),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        // a person: photo, badges, ID and Track are on the card under this bar (owner 28 Dec)
        centerTitle: true,
        title: Text(widget.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        actions: [
          if (Cloud.user != null && !Me.isOwner) IconButton(tooltip: 'Delete chat', onPressed: _delete, icon: const Icon(Icons.delete_outline_rounded)),
        ],
      ),
      body: Column(children: [
        ChatTopCard(id: widget.id, name: widget.name, pic: widget.pic),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _msgs,
            builder: (c, s) {
              if (s.hasError) return Center(child: Text('Could not load: ${s.error}', style: const TextStyle(color: kSub)));
              if (!s.hasData) return const Center(child: CircularProgressIndicator());
              final docs = s.data!.docs;
              final top = docs.firstOrNull?.data()['at'];
              _newest = top is Timestamp ? top.millisecondsSinceEpoch : 0;
              // opened while a message arrives: keep my unread at 0
              // (once for every new message; that also tells the other person "Seen")
              final his = docs.where((d) => d.data()['from'] != Me.shownId).firstOrNull;
              if (his != null) {
                if (_readTo != his.id) {
                  _readTo = his.id;
                  scheduleMicrotask(_markRead);
                }
                // an answer means my messages before it were seen (also from older versions of the app)
                final t = his.data()['at'];
                if (t is Timestamp && (_seen == null || t.compareTo(_seen!) > 0)) _seen = t;
              }
              // lines the app wrote here in older versions are shown in Official, not between the words of two people
              final real = <Map<String, dynamic>>[], notes = <Note>[];
              for (final d in docs) {
                final m = d.data(), sec = secOf(m), at = m['at'];
                if (sec == null) {
                  real.add(m);
                } else {
                  notes.add(Note(d.id, sec, '${m['text']}', at is Timestamp ? at.millisecondsSinceEpoch : 0, who: widget.id, name: widget.name, mine: m['from'] == Me.shownId));
                }
              }
              if (notes.isNotEmpty) scheduleMicrotask(() => NoteStore.i.add(pair, notes));
              if (real.length < 20 && docs.length >= _max && _max < 1200) {
                scheduleMicrotask(() {
                  if (!mounted || docs.length < _max) return;
                  setState(() {
                    _max *= 2;
                    _msgs = _load();
                  });
                });
              }
              return Column(children: [
                if (notes.isNotEmpty) _official(notes),
                Expanded(child: real.isEmpty ? const Center(child: Text('Say hi 👋', style: TextStyle(color: kSub, fontSize: 18))) : ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(12),
                itemCount: real.length,
                itemBuilder: (_, i) => _bubble(real[i]),
              )),
              ]);
            },
          ),
        ),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(6), child: Text(err, style: const TextStyle(color: kPink, fontSize: 12))),
        if (_replyTo != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
            child: Row(children: [
              const Icon(Icons.reply_rounded, size: 16, color: kGold),
              const SizedBox(width: 4),
              Expanded(child: _quote(_replyTo!)),
              IconButton(iconSize: 16, onPressed: () => setState(() => _replyTo = null), icon: const Icon(Icons.close_rounded, color: Colors.white54)),
            ]),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
            child: Row(children: [
              IconButton(onPressed: _attach, icon: const Icon(Icons.add_photo_alternate_rounded, color: kGold)),
              IconButton(tooltip: 'CP', visualDensity: VisualDensity.compact, onPressed: _cp, icon: const Icon(Icons.favorite_rounded, color: Color(0xFFFF4F8B))),
              Expanded(
                child: TextField(
                  controller: text,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendText(),
                  decoration: InputDecoration(
                    hintText: 'Message',
                    filled: true,
                    fillColor: kCard2,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              CircleAvatar(
                backgroundColor: kGold,
                child: IconButton(onPressed: _sendText, icon: const Icon(Icons.send_rounded, color: Colors.black, size: 20)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  /// one line on top of the chat: the official messages that were written here
  Widget _official(List<Note> notes) => ListTile(
        dense: true,
        tileColor: kCard2,
        leading: const Icon(Icons.verified_user_rounded, color: Color(0xFF4FA3FF)),
        title: Text(notes.length == 1 ? '1 official message' : '${notes.length} official messages', style: const TextStyle(fontWeight: FontWeight.w800)),
        trailing: const Icon(Icons.chevron_right_rounded, color: kSub),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MsgPage('Official: ${widget.name}', child: NotesList(notes)))),
      );

  /// swipe a message left or right = reply to it (it is quoted above my answer)
  Map<String, String>? _replyTo;
  Widget _bubble(Map<String, dynamic> m) => GestureDetector(
        // long-press = copy the message
        // long-press = Copy or Reply
        onLongPress: () {
          final t = (m['text'] ?? '').toString();
          showModalBottomSheet(
            context: context,
            backgroundColor: kCard,
            builder: (c) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (m['type'] == 'image' && (m['img'] ?? '').toString().isNotEmpty)
                  ListTile(
                    leading: const Icon(Icons.copy_rounded, color: kGold),
                    title: const Text('Copy picture'),
                    onTap: () async {
                      Navigator.pop(c);
                      final all = await PicClip.copy(m['img'].toString());
                      if (mounted) toast(context, all ? 'Picture copied - paste it anywhere' : 'Picture copied - paste it in any chat here');
                    },
                  ),
                if (t.isNotEmpty && m['type'] != 'image')
                  ListTile(
                    leading: const Icon(Icons.copy_rounded, color: kGold),
                    title: const Text('Copy'),
                    onTap: () {
                      Navigator.pop(c);
                      Clipboard.setData(ClipboardData(text: t));
                      toast(context, 'Message copied');
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.reply_rounded, color: kGold),
                  title: const Text('Reply'),
                  onTap: () {
                    Navigator.pop(c);
                    setState(() => _replyTo = {
                          'name': m['from'] == Me.shownId ? Me.name : widget.name,
                          'text': m['type'] == 'image' ? '[picture]' : (t.length > 80 ? '${t.substring(0, 80)}...' : t),
                        });
                  },
                ),
                // a bad private message: the person who got it can send a copy to the app owner
                if (m['from'] != Me.shownId && RegExp(r'^\d+$').hasMatch(widget.id))
                  ListTile(
                    leading: const Icon(Icons.flag_rounded, color: Color(0xFFFF6B6B)),
                    title: const Text('Report this message'),
                    subtitle: const Text('The app owner gets a copy of this one message', style: TextStyle(color: kSub, fontSize: 12)),
                    onTap: () {
                      Navigator.pop(c);
                      reportUser(context, {'sid': widget.id, 'name': widget.name}, room: 'Private message', msg: m);
                    },
                  ),
              ]),
            ),
          );
        },
        // swipe left / right = reply (raw finger moves, any message)
        child: SwipeReply(
          onReply: () {
            final t = (m['text'] ?? '').toString();
            setState(() => _replyTo = {
                  'name': m['from'] == Me.shownId ? Me.name : widget.name,
                  'text': m['type'] == 'image' ? '[picture]' : (t.length > 80 ? '${t.substring(0, 80)}...' : t),
                });
          },
          child: _bubble0(m),
        ),
      );

  Widget _quote(Map q, {bool dark = false}) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 3),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(8),
          border: const Border(left: BorderSide(color: kGold, width: 3)),
        ),
        child: Text('${q['name'] ?? ''}: ${q['text'] ?? ''}',
            maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: dark ? Colors.black87 : Colors.white70)),
      );

  Widget _bubble0(Map<String, dynamic> m) {
    final mine = m['from'] == Me.shownId;
    final at = m['at'];
    Widget body;
    if (m['type'] == 'image' && (m['img'] ?? '').toString().isNotEmpty) {
      final bytes = picBytes(m['img'].toString());
      body = bytes == null
          ? const Text('📷')
          : GestureDetector(
              onTap: () => showDialog(
                  context: context,
                  builder: (c) => GestureDetector(onTap: () => Navigator.pop(c), child: InteractiveViewer(child: Image.memory(bytes)))),
              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(bytes, width: 200, gaplessPlayback: true)),
            );
    } else if (m['type'] == 'invite' && (m['room'] ?? '').toString().isNotEmpty) {
      // room invite: the line + a Join button that opens the room
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.black : kText, fontSize: 15)),
        const SizedBox(height: 6),
        if (!mine)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7B3CFF), visualDensity: VisualDensity.compact),
            icon: const Icon(Icons.meeting_room_rounded, size: 18),
            label: const Text('Join room'),
            onPressed: () => WorldGifts.openRoom?.call(m['room'].toString()),
          ),
      ]);
    } else if (m['type'] == 'cp' && (m['req'] ?? '').toString().isNotEmpty) {
      body = CpChatCard(key: ValueKey('cp${m['req']}'), req: '${m['req']}', type: '${m['cpType'] ?? 'Couple'}', text: '${m['text'] ?? ''}', mine: mine);
    } else if (m['type'] == 'post' && (m['post'] ?? '').toString().isNotEmpty) {
      // a shared post: its first words + a button that opens it
      body = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.black : kText, fontSize: 15)),
        const SizedBox(height: 6),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD9780E), foregroundColor: Colors.white, visualDensity: VisualDensity.compact),
          icon: const Icon(Icons.article_rounded, size: 18),
          label: const Text('Open post'),
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage(m['post'].toString()))),
        ),
      ]);
    } else {
      body = m['rq'] is Map
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              _quote(m['rq'] as Map, dark: mine),
              Text((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.black : kText, fontSize: 15)),
            ])
          : Text((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.black : kText, fontSize: 15));
      // VIP / SVIP (or a bubble from the Store): the better the VIP, the better the bubble - same as in rooms
      final tier = (m['tier'] is num) ? (m['tier'] as num).toInt() : 0;
      final bb = (m['bb'] ?? '').toString();
      if (tier > 0 || bb.isNotEmpty) {
        return Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
              child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                VipBubble(
                    tier: tier,
                    skin: bb,
                    child: Text((m['text'] ?? '').toString(), style: const TextStyle(color: Colors.white, fontSize: 15))),
                if (at is Timestamp) mine ? _tick(at) : Text(_when(at.toDate()), style: const TextStyle(fontSize: 10, color: kSub)) else if (mine) const NotSentYet(),
              ]),
            ),
          ),
        );
      }
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.85, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutBack,
        builder: (_, s, child) => Transform.scale(scale: s, alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: child),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.74),
          decoration: BoxDecoration(
            color: mine ? kGold : kCard2,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(mine ? 16 : 4),
              bottomRight: Radius.circular(mine ? 4 : 16),
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            body,
            if (at is Timestamp)
              mine ? _tick(at, plain: Colors.black54, seen: const Color(0xFF0B55C4)) : Text(_when(at.toDate()), style: const TextStyle(fontSize: 10, color: kSub))
            else if (mine)
              const NotSentYet(plain: Colors.black54, bad: Color(0xFFB3001B)),
          ]),
        ),
      ),
    );
  }
}

/// under my own message while the server does not have it yet. After 10 s it says so plainly (before, a message that never
/// left the phone looked like a sent one). It goes by itself when the server takes it.
class NotSentYet extends StatefulWidget {
  final Color plain, bad;
  const NotSentYet({super.key, this.plain = kSub, this.bad = const Color(0xFFFF6B6B)});
  @override
  State<NotSentYet> createState() => _NotSentYetState();
}

class _NotSentYetState extends State<NotSentYet> {
  bool slow = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => slow = true);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(slow ? Icons.error_outline_rounded : Icons.schedule_rounded, size: 12, color: slow ? widget.bad : widget.plain),
        const SizedBox(width: 4),
        Flexible(
          child: Text(slow ? 'Not sent yet - it goes by itself later' : 'Sending...',
              style: TextStyle(fontSize: 10, fontWeight: slow ? FontWeight.w800 : FontWeight.w400, color: slow ? widget.bad : widget.plain)),
        ),
      ]);
}

/// Room bottom bar: private messages button with a red count of unread messages; tap = inbox.
class PmBell extends StatelessWidget {
  final double size;
  final bool art; // the thin envelope of the room bar instead of the plain round one
  const PmBell({super.key, this.size = 44, this.art = false});
  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
        stream: dmUnread(),
        builder: (_, s) {
          final n = s.data ?? 0;
          return GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InboxPage())),
            child: Stack(clipBehavior: Clip.none, children: [
              if (art)
                SoftRound(RoomIcon.pm, size: size)
              else
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: kVibe ? const [Color(0xFF103A2D), Color(0xFF061A14)] : const [Color(0xFF172443), Color(0xFF0B1226)]),
                  border: Border.all(color: kGold.withValues(alpha: 0.45)),
                  boxShadow: [BoxShadow(color: const Color(0xFF4FA3FF).withValues(alpha: 0.5), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Icon(Icons.chat_bubble_rounded, color: kGold, size: 22),
              ),
              if (n > 0)
                Positioned(
                  right: -3,
                  top: -3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    constraints: const BoxConstraints(minWidth: 18),
                    decoration: BoxDecoration(color: kPink, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white, width: 1.2)),
                    child: Text(n > 99 ? '99+' : '$n',
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                ),
            ]),
          );
        },
      );
}

/// A small box (stays ~12 s) that slides in when someone sends me a private message (name + message); tap = open that chat.
class PmPopup extends StatefulWidget {
  const PmPopup({super.key});
  @override
  State<PmPopup> createState() => _PmPopupState();
}

class _PmPopupState extends State<PmPopup> {
  StreamSubscription? sub;
  final seen = <String, int>{};
  bool first = true;
  Map<String, String>? now; // {id, name, pic, text}
  Timer? hide;

  Timer? watch;
  String subId = '';

  // shown on every screen (app-wide, not only inside rooms). Login can finish after this box is built,
  // and the ID can change (special ID): keep checking and listen with the current ID.
  @override
  void initState() {
    super.initState();
    _listen();
    watch = Timer.periodic(const Duration(seconds: 4), (_) => _listen());
  }

  void _listen() {
    if (Cloud.user == null || Me.shownId.isEmpty) return;
    if (sub != null && subId == Me.shownId) return;
    sub?.cancel();
    subId = Me.shownId;
    first = true;
    seen.clear();
    sub = _chats.where('ids', arrayContains: Me.shownId).snapshots().listen((q) {
      for (final d in q.docs) {
        final v = d.data();
        final at = v['at'];
        final ms = at is Timestamp ? at.millisecondsSinceEpoch : 0;
        final old = seen[d.id];
        seen[d.id] = ms;
        if (first || old == ms || ms == 0) continue;
        final from = (v['lastFrom'] ?? '').toString();
        final unread = (v['unread'] as Map?)?[Me.shownId];
        if (from == Me.shownId || !(unread is int && unread > 0)) continue;
        final other = ((v['ids'] as List?) ?? const []).map((e) => e.toString()).firstWhere((e) => e != Me.shownId, orElse: () => '');
        if (other.isEmpty || other == openChatId) continue; // already reading that chat
        final sec = other == Sec.alerts.id ? secOfText('${v['last']}') ?? Sec.alerts : Sec.byId(other);
        if (sec != null && sec.id == openChatId) continue;
        _show({
          'id': sec?.id ?? other,
          'name': sec != null ? 'Official: ${sec.title}' : ((v['names'] as Map?)?[other] ?? other).toString(),
          'pic': ((v['pics'] as Map?)?[other] ?? '').toString(),
          'text': (v['last'] ?? '').toString(),
        });
      }
      first = false;
    }, onError: (_) {});
  }

  void _show(Map<String, String> m) {
    if (!mounted) return;
    setState(() => now = m);
    hide?.cancel();
    hide = Timer(const Duration(seconds: 12), () { // stays 12 s
      if (mounted) setState(() => now = null);
    });
  }

  @override
  void dispose() {
    sub?.cancel();
    watch?.cancel();
    hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = now;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (c, a) => SlideTransition(position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(a), child: FadeTransition(opacity: a, child: c)),
      child: m == null
          ? const SizedBox.shrink()
          : GestureDetector(
              key: ValueKey('${m['id']}${m['text']}'),
              onTap: () {
                setState(() => now = null);
                final c = navKey.currentContext;
                if (c != null) openDm(c, id: m['id']!, name: m['name']!, pic: m['pic']!);
              },
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                decoration: BoxDecoration(
                  color: const Color(0xEE1C1830),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFF4FA3FF), width: 1.2),
                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 10)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Avatar(m['name']!, pic: m['pic']!, size: 34),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(m['name']!, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF8CC4FF))),
                      Text(m['text']!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.white)),
                    ]),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.reply_rounded, size: 18, color: Colors.white54),
                ]),
              ),
            ),
    );
  }
}
