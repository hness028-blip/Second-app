// People's posts (owner 28 Dec: "aisa section jahan log apni postein kar sakein"): Home > Video.
// Follow / Hot / New, thoughts, up to 3 pictures or a CP card, like / comment / share, a bell, report and block.
//
//  feed/<id>             one post, only text and small things. The id begins with the time turned round, so the
//                        ordinary order of the ids is newest first (that is how Follow works without a server index)
//  feed/<id>/likes/<sid>, feed/<id>/comments/<..>
//  feedpic/<id>_<n>      one picture each. A phone gets a picture only when its post is on the screen, and only once
//  feednote/<sid>/n/<..> the bell of one person
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'cpfx.dart' show CpArt, cpLook;
import 'cplevel.dart' show CpPts, cpTint, cpTinted, kCpTop;
import 'cplist.dart' show Cp, cpSorted;
import 'procard.dart' show CardCpData;
import 'follow.dart' show Follow;
import 'invite.dart' show openPostShare;
import 'liveroom.dart' show SeatFrame;
import 'me.dart' show fmt, toast;
import 'ownerpro.dart' show logMod, reportUser;
import 'ownertools.dart' show Restrict;
import 'picguard.dart' show pictureIsClean;
import 'social.dart' show badgeName, blockUser, isBlocked, loadBlocked, myPublic, showUserCard;
import 'state.dart';
import 'ui.dart';
import 'words.dart';

const _ink = Color(0xFF2A1A10);
const _soft = Color(0xFF9A8778);
const _gold = Color(0xFFC77A12);
const _line = Color(0xFFFFE9C6);
const kFeedTabs = ['Follow', 'Hot', 'New'];
const _kPage = 12;
const _kMaxPics = 3;
const _kMaxText = 500;

int _n(Object? v) => v is num ? v.toInt() : 0;

class FeedPost {
  final String id;
  final Map<String, dynamic> d;
  final DocumentSnapshot<Map<String, dynamic>>? snap; // where the next page begins
  FeedPost(this.id, this.d, [this.snap]);
  String get sid => (d['sid'] ?? '').toString();
  String get name => (d['name'] ?? '').toString();
  String get text => (d['text'] ?? '').toString();
  List<double> get shapes => [for (final a in (d['ar'] as List?) ?? const []) a is num ? a.toDouble() : 1.0];
  bool get mine => sid.isNotEmpty && sid == Me.shownId;
}

class _TabList {
  List<FeedPost> posts = [];
  bool loaded = false, busy = false, more = true;
  String err = '';
  int run = 0;
}

class Feed {
  static final tick = ValueNotifier<int>(0);
  static final tabs = [_TabList(), _TabList(), _TabList()];
  static CollectionReference<Map<String, dynamic>> get col => Cloud.db.collection('feed');
  static CollectionReference<Map<String, dynamic>> get _pics => Cloud.db.collection('feedpic');
  static CollectionReference<Map<String, dynamic>> notes(String sid) => Cloud.db.collection('feednote').doc(sid).collection('n');

  // ---- what this phone remembers
  static Set<String> liked = {}, hidden = {};
  static int noteSeen = 0;
  static bool _read = false;
  static Future<void> _remember() async {
    if (_read) return;
    _read = true;
    try {
      final p = await SharedPreferences.getInstance();
      liked = {...liked, ...?p.getStringList('feedLiked')};
      hidden = {...hidden, ...?p.getStringList('feedHidden')};
      noteSeen = p.getInt('feedNoteSeen') ?? 0;
      await loadBlocked();
    } catch (_) {}
    tick.value++;
  }

  static Future<void> _keep(String k, Set<String> s) async {
    final l = s.toList();
    final p = await SharedPreferences.getInstance();
    await p.setStringList(k, l.length > 600 ? l.sublist(l.length - 600) : l);
  }

  static bool shows(FeedPost p) => !hidden.contains(p.id) && !isBlocked(p.sid);

  // ---- lists
  static Future<void> load(int tab, {bool fresh = false}) async {
    final t = tabs[tab];
    unawaited(_remember());
    if (Cloud.user == null || (t.busy && !fresh) || (!fresh && t.loaded && !t.more)) return;
    final run = ++t.run;
    t.busy = true;
    t.err = '';
    try {
      final after = fresh || t.posts.isEmpty ? null : t.posts.last;
      final got = tab == 0 ? await _followed(after) : await _all(tab == 1 ? 'hot' : 'at', after);
      if (run != t.run) return;
      final have = after == null ? <String>{} : {for (final p in t.posts) p.id};
      t.posts = [if (after != null) ...t.posts, ...got.where((p) => !have.contains(p.id))];
      t.more = got.length >= _kPage;
      t.loaded = true;
    } catch (e) {
      if (run != t.run) return;
      t.err = 'Posts did not come. Check the internet and pull down to try again.';
    }
    t.busy = false;
    tick.value++;
  }

  static Future<List<FeedPost>> _all(String by, FeedPost? after) async {
    var q = col.orderBy(by, descending: true).limit(_kPage);
    if (after?.snap != null) q = q.startAfterDocument(after!.snap!);
    final s = await q.get().timeout(const Duration(seconds: 15));
    return [for (final d in s.docs) FeedPost(d.id, d.data(), d)];
  }

  /// posts of the people I follow and my own; asked in groups of 30 people
  static Future<List<FeedPost>> _followed(FeedPost? after) async {
    final who = {for (final p in await Follow.list(Me.shownId, 'following')) (p['sid'] ?? '').toString(), Me.shownId}..remove('');
    final ids = who.take(300).toList();
    final out = <FeedPost>[];
    await Future.wait([
      for (var i = 0; i < ids.length; i += 30)
        () async {
          var q = col.where('sid', whereIn: ids.sublist(i, min(i + 30, ids.length))).orderBy(FieldPath.documentId).limit(_kPage);
          if (after != null) q = q.startAfter([after.id]);
          final s = await q.get().timeout(const Duration(seconds: 15));
          out.addAll([for (final d in s.docs) FeedPost(d.id, d.data(), d)]);
        }()
    ]);
    out.sort((a, b) => a.id.compareTo(b.id)); // newest first
    return out.take(_kPage).toList();
  }

  static Future<FeedPost?> one(String id) async {
    unawaited(_remember());
    for (final t in tabs) {
      for (final p in t.posts) {
        if (p.id == id) return p;
      }
    }
    final s = await col.doc(id).get().timeout(const Duration(seconds: 12));
    return s.exists ? FeedPost(s.id, s.data() ?? {}, s) : null;
  }

  // ---- pictures
  static final _mem = <String, Uint8List>{};
  static final _coming = <String, Future<Uint8List?>>{};
  static Uint8List? have(String key) => _mem[key];
  static void put(String key, Uint8List b) {
    while (_mem.length >= 30) {
      _mem.remove(_mem.keys.first);
    }
    _mem[key] = b;
  }

  static Future<Uint8List?> picture(String key) => _mem[key] != null
      ? Future.value(_mem[key])
      : _coming[key] ??= () async {
          try {
            DocumentSnapshot<Map<String, dynamic>>? s;
            // a picture never changes: once on the phone it is not asked for again
            try {
              s = await _pics.doc(key).get(const GetOptions(source: Source.cache));
            } catch (_) {}
            if (s == null || !s.exists) s = await _pics.doc(key).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 25));
            final b = base64Decode((s.data()?['b'] ?? '').toString());
            if (b.isEmpty) return null;
            put(key, b);
            return b;
          } catch (_) {
            return null;
          } finally {
            unawaited(Future.microtask(() => _coming.remove(key)));
          }
        }();

  // ---- writing
  static String _newId() => '${(9999999999999 - DateTime.now().millisecondsSinceEpoch).toString().padLeft(13, '0')}'
      '${Random().nextInt(1 << 32).toRadixString(36).padLeft(7, '0')}';

  /// a small copy of my card: how my name, badges and frame look on the post
  static Map<String, dynamic> _me() {
    final p = myPublic();
    return {
      for (final k in const ['uid', 'sid', 'name', 'pic', 'roles', 'pretty', 'vip', 'sv', 'wl', 'cl', 'nf', 'fr', 'fam', 'flv'])
        if (p[k] != null) k: p[k]
    };
  }

  static Future<void> publish(String text, List<FeedPic> pics, Map<String, dynamic>? cp) async {
    final id = _newId();
    for (var i = 0; i < pics.length; i++) {
      await _pics.doc('${id}_$i').set({'b': base64Encode(pics[i].bytes), 'uid': Cloud.user?.uid ?? '', 'at': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 40));
      put('${id}_$i', pics[i].bytes);
    }
    final d = {
      ..._me(),
      'text': text,
      'ar': [for (final p in pics) p.shape],
      if (cp != null) 'cpCard': cp,
      'likes': 0, 'comments': 0, 'shares': 0,
      // Hot = when it was written (hours) + what people did: a like lifts it 1 hour, a comment 2, a share 2
      'hot': DateTime.now().millisecondsSinceEpoch / 3600000,
    };
    await col.doc(id).set({...d, 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 20));
    final p = FeedPost(id, {...d, 'at': Timestamp.now()});
    for (final t in tabs) {
      t.posts = [p, ...t.posts];
    }
    tick.value++;
  }

  static Future<void> like(FeedPost p) async {
    final on = !liked.contains(p.id);
    void show(bool v) {
      v ? liked.add(p.id) : liked.remove(p.id);
      p.d['likes'] = max(0, _n(p.d['likes']) + (v ? 1 : -1));
      tick.value++;
    }

    show(on);
    try {
      final ref = col.doc(p.id), mine = ref.collection('likes').doc(Me.shownId);
      // counted by the server's own list: the same person never counts twice, also after installing again
      await Cloud.db.runTransaction((t) async {
        final was = (await t.get(mine)).exists;
        if (was == on) return;
        on ? t.set(mine, {'name': Me.name, 'at': FieldValue.serverTimestamp()}) : t.delete(mine);
        t.update(ref, {'likes': FieldValue.increment(on ? 1 : -1), 'hot': FieldValue.increment(on ? 1 : -1)});
      }).timeout(const Duration(seconds: 15));
      unawaited(_keep('feedLiked', liked).catchError((_) {}));
      if (on) _tell(p, 'like', '');
    } catch (_) {
      show(!on);
    }
  }

  static Future<void> comment(FeedPost p, String text) async {
    final ref = col.doc(p.id);
    final b = Cloud.db.batch();
    b.set(ref.collection('comments').doc(), {..._me(), 'text': text, 'at': FieldValue.serverTimestamp()});
    b.update(ref, {'comments': FieldValue.increment(1), 'hot': FieldValue.increment(2)});
    await b.commit().timeout(const Duration(seconds: 15));
    p.d['comments'] = _n(p.d['comments']) + 1;
    tick.value++;
    _tell(p, 'comment', text);
  }

  static Future<void> removeComment(FeedPost p, DocumentReference<Map<String, dynamic>> c) async {
    final b = Cloud.db.batch();
    b.delete(c);
    b.update(col.doc(p.id), {'comments': FieldValue.increment(-1), 'hot': FieldValue.increment(-2)});
    await b.commit().timeout(const Duration(seconds: 15));
    p.d['comments'] = max(0, _n(p.d['comments']) - 1);
    tick.value++;
  }

  static void shared(FeedPost p) {
    p.d['shares'] = _n(p.d['shares']) + 1;
    tick.value++;
    col.doc(p.id).update({'shares': FieldValue.increment(1), 'hot': FieldValue.increment(2)}).catchError((_) {});
  }

  static void _tell(FeedPost p, String what, String text) {
    if (p.mine || p.sid.isEmpty) return;
    final me = _me()..remove('roles');
    final doc = what == 'like' ? notes(p.sid).doc('${p.id}_${Me.shownId}_like') : notes(p.sid).doc();
    doc.set({...me, 'what': what, 'post': p.id, 'text': text, 'at': FieldValue.serverTimestamp()}).catchError((_) {});
  }

  static Future<void> hide(FeedPost p) async {
    hidden.add(p.id);
    tick.value++;
    await _keep('feedHidden', hidden).catchError((_) {});
  }

  /// the app owner changes what somebody wrote
  static Future<void> edit(FeedPost p, String text) async {
    await col.doc(p.id).update({'text': text}).timeout(const Duration(seconds: 15));
    logMod('edited a post: "${p.text}" -> "$text"', p.d);
    p.d['text'] = text;
    tick.value++;
  }

  static Future<void> remove(FeedPost p) async {
    await col.doc(p.id).delete().timeout(const Duration(seconds: 15));
    for (final t in tabs) {
      t.posts = [for (final x in t.posts) if (x.id != p.id) x];
    }
    tick.value++;
    if (!p.mine) logMod('deleted a post${p.text.isEmpty ? '' : ' ("${p.text}")'}', p.d);
    // what belonged to it
    for (var i = 0; i < p.shapes.length; i++) {
      _pics.doc('${p.id}_$i').delete().catchError((_) {});
    }
    for (final sub in const ['comments', 'likes']) {
      try {
        while (true) {
          final q = await col.doc(p.id).collection(sub).limit(200).get(const GetOptions(source: Source.server));
          if (q.docs.isEmpty) break;
          final b = Cloud.db.batch();
          for (final d in q.docs) {
            b.delete(d.reference);
          }
          await b.commit();
        }
      } catch (_) {}
    }
  }

  static Future<void> seen(int at) async {
    if (at <= noteSeen) return;
    noteSeen = at;
    tick.value++;
    (await SharedPreferences.getInstance()).setInt('feedNoteSeen', at);
  }
}

// ------------------------------------------------------------------ pictures made small
class FeedPic {
  final Uint8List bytes;
  final double shape; // width / height
  const FeedPic(this.bytes, this.shape);
}

Uint8List _jpg((Uint8List, int, int, int) a) =>
    img.encodeJpg(img.Image.fromBytes(width: a.$2, height: a.$3, bytes: a.$1.buffer, numChannels: 4), quality: a.$4);

/// at most 1080 wide and about 250 KB, always a still JPEG (the place where it was taken is not in it any more)
Future<FeedPic?> smallPicture(Uint8List b) async {
  try {
    FeedPic? out;
    for (final (w, q) in const [(1080, 76), (900, 70), (720, 66), (560, 60)]) {
      final buf = await ui.ImmutableBuffer.fromUint8List(b);
      final codec = await ui.instantiateImageCodecWithSize(buf, getTargetSize: (iw, ih) {
        final k = min(1.0, min(w / iw, w * 1.8 / ih));
        return ui.TargetImageSize(width: max(1, (iw * k).round()), height: max(1, (ih * k).round()));
      });
      final im = (await codec.getNextFrame()).image;
      final raw = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw == null) return null;
      final j = await compute(_jpg, (raw.buffer.asUint8List(), im.width, im.height, q));
      out = FeedPic(j, im.width / im.height);
      im.dispose();
      codec.dispose();
      if (j.length <= 250000) break;
    }
    return out == null || out.bytes.length > 650000 ? null : out;
  } catch (_) {
    return null;
  }
}

String feedAgo(Object? at, [DateTime? now]) {
  if (at is! Timestamp) return 'Just now';
  final t = at.toDate(), n = now ?? DateTime.now();
  final m = n.difference(t).inMinutes;
  if (m < 1) return 'Just now';
  if (m < 60) return '$m min ago';
  final days = DateTime.utc(n.year, n.month, n.day).difference(DateTime.utc(t.year, t.month, t.day)).inDays;
  if (days == 0) return '${m ~/ 60} h ago';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  return '${t.day}/${t.month}/${t.year}';
}

// ------------------------------------------------------------------ the section on Home
class FeedSection extends StatefulWidget {
  const FeedSection({super.key});
  @override
  State<FeedSection> createState() => _FeedSectionState();
}

class _FeedSectionState extends State<FeedSection> {
  int tab = 1;
  final _scroll = [ScrollController(), ScrollController(), ScrollController()];

  @override
  void initState() {
    super.initState();
    Feed.load(tab);
  }

  @override
  void dispose() {
    for (final s in _scroll) {
      s.dispose();
    }
    super.dispose();
  }

  void _pick(int i) {
    if (tab == i && _scroll[i].hasClients) _scroll[i].animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    setState(() => tab = i);
    if (!Feed.tabs[i].loaded) Feed.load(i);
  }

  Future<void> _write() async {
    if (Restrict.blocked(context, 'posts', 'posting')) return;
    final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const NewPostPage()));
    if (ok != true || !mounted) return;
    if (_scroll[tab].hasClients) _scroll[tab].jumpTo(0);
    toast(context, 'Your post is live');
  }

  @override
  Widget build(BuildContext context) {
    final low = MediaQuery.of(context).padding.bottom; // the bubble buttons lie over the page
    return Stack(children: [
      Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          child: Row(children: [
            for (var i = 0; i < kFeedTabs.length; i++)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _pick(i),
                child: Padding(
                  padding: const EdgeInsets.only(right: 20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(kFeedTabs[i],
                        style: TextStyle(fontSize: tab == i ? 20 : 16, fontWeight: tab == i ? FontWeight.w900 : FontWeight.w600,
                            color: tab == i ? _ink : _ink.withValues(alpha: .75))),
                    const SizedBox(height: 2),
                    Container(
                      width: 26,
                      height: 4,
                      decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: tab == i ? const LinearGradient(colors: [Color(0xFFFFC94A), Color(0xFFE07A10)]) : null),
                    ),
                  ]),
                ),
              ),
            const Spacer(),
            const _Bell(),
          ]),
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: Feed.tick,
            builder: (_, __, ___) => IndexedStack(index: tab, sizing: StackFit.expand, children: [
              for (var i = 0; i < 3; i++) TickerMode(enabled: i == tab, child: _list(i, low)),
            ]),
          ),
        ),
      ]),
      Positioned(right: 14, bottom: low + 14, child: _Plus(onTap: _write)),
    ]);
  }

  Widget _list(int i, double low) {
    final t = Feed.tabs[i];
    final posts = t.posts.where(Feed.shows).toList();
    return RefreshIndicator(
      onRefresh: () => Feed.load(i, fresh: true),
      child: ListView.builder(
        controller: _scroll[i],
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(12, 4, 12, low + 84),
        itemCount: posts.length + 1,
        itemBuilder: (_, k) {
          if (k < posts.length) return FeedCard(posts[k], key: ValueKey(posts[k].id));
          if (t.err.isNotEmpty) return _note(Icons.wifi_off_rounded, t.err);
          if (!t.loaded && posts.isEmpty) {
            return const Padding(padding: EdgeInsets.all(50), child: Center(child: CircularProgressIndicator(color: _gold)));
          }
          if (t.loaded && t.more) {
            // the last post came on the screen: the next ones
            WidgetsBinding.instance.addPostFrameCallback((_) => Feed.load(i));
            return const Padding(padding: EdgeInsets.all(18), child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: _gold))));
          }
          if (posts.isEmpty) {
            return _note(Icons.auto_awesome_rounded,
                i == 0 ? 'Posts of the people you follow show here' : 'No posts yet. Tap the golden + and write the first one!');
          }
          return const SizedBox(height: 10);
        },
      ),
    );
  }

  Widget _note(IconData ic, String t) => Padding(
        padding: const EdgeInsets.fromLTRB(40, 60, 40, 20),
        child: Column(children: [
          Icon(ic, size: 46, color: const Color(0xFFF0B64A)),
          const SizedBox(height: 10),
          Text(t, textAlign: TextAlign.center, style: const TextStyle(color: _soft, fontSize: 15)),
        ]),
      );
}

class _Plus extends StatelessWidget {
  final VoidCallback onTap;
  const _Plus({required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'New post',
        button: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(center: Alignment(-.35, -.5), radius: 1.05, colors: [Color(0xFFFFF0B0), Color(0xFFF0BC48), Color(0xFFB87A14)]),
              border: Border.all(color: const Color(0xFFFFE9A8), width: 3),
              boxShadow: const [BoxShadow(color: Color(0x80904A00), blurRadius: 10, offset: Offset(0, 4))],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 42, shadows: [Shadow(color: Color(0xAA7A4600), blurRadius: 4, offset: Offset(0, 2))]),
          ),
        ),
      );
}

// ------------------------------------------------------------------ one post
class FeedCard extends StatelessWidget {
  final FeedPost p;
  final bool open; // on its own page: tapping it does not open it again
  final VoidCallback? onGone;
  const FeedCard(this.p, {super.key, this.open = false, this.onGone});

  void _go(BuildContext c) {
    if (!open) Navigator.push(c, MaterialPageRoute(builder: (_) => PostPage(p.id, post: p)));
  }

  @override
  Widget build(BuildContext context) {
    final likes = _n(p.d['likes']), on = Feed.liked.contains(p.id);
    final cp = p.d['cpCard'];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _go(context),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDF9),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _line),
          boxShadow: const [BoxShadow(color: Color(0x1FC07020), blurRadius: 8, offset: Offset(0, 3))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GestureDetector(onTap: () => showUserCard(context, _who(p.d)), child: _Face(p.d, 50)),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => showUserCard(context, _who(p.d)),
                  child: Padding(padding: const EdgeInsets.only(top: 4), child: badgeName(p.d, size: 17, scale: .9))),
            ),
            IconButton(
              tooltip: 'More',
              visualDensity: VisualDensity.compact,
              onPressed: () => _menu(context),
              icon: const Icon(Icons.more_horiz_rounded, color: _ink, size: 26),
            ),
          ]),
          if (p.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(p.text,
                  maxLines: open ? null : 6,
                  overflow: open ? null : TextOverflow.ellipsis,
                  style: const TextStyle(color: _ink, fontSize: 16, height: 1.35)),
            ),
          if (cp is Map) Padding(padding: const EdgeInsets.only(top: 10), child: CpPostCard(Map<String, dynamic>.from(cp))),
          if (p.shapes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: _Pictures(p)),
          const SizedBox(height: 9),
          Text(feedAgo(p.d['at']), style: const TextStyle(color: _soft, fontSize: 13)),
          Row(children: [
            _act(Icons.reply_rounded, 'Share', _n(p.d['shares']), () => _share(context), flip: true),
            _act(Icons.sms_outlined, 'Comment', _n(p.d['comments']), () => _go(context)),
            _act(on ? Icons.thumb_up_alt_rounded : Icons.thumb_up_alt_outlined, 'Like', likes, () => Feed.like(p), on: on),
          ]),
        ]),
      ),
    );
  }

  Widget _act(IconData ic, String label, int n, VoidCallback f, {bool on = false, bool flip = false}) {
    final c = on ? const Color(0xFFE58A12) : const Color(0xFF7D6A5C);
    return Expanded(
      child: Semantics(
        label: '$label $n',
        button: true,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: f,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Transform.flip(flipX: flip, child: Icon(ic, size: 22, color: c)),
              const SizedBox(width: 7),
              Text(fmt(n), style: TextStyle(color: c, fontSize: 15, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }

  void _share(BuildContext context) {
    final t = p.text.isEmpty ? (p.d['cpCard'] is Map ? 'CP post' : 'Picture') : p.text;
    openPostShare(context,
        postId: p.id, line: 'Post of ${p.name}: ${t.length > 80 ? '${t.substring(0, 80)}...' : t}', onSent: () => Feed.shared(p));
  }

  Future<void> _menu(BuildContext context) async {
    final what = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFFFFF8EC),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) {
        Widget row(IconData ic, String t, String k, {Color col = _ink}) => ListTile(
            leading: Icon(ic, color: col), title: Text(t, style: TextStyle(color: col, fontWeight: FontWeight.w700)), onTap: () => Navigator.pop(c, k));
        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            if (!p.mine) row(Icons.flag_rounded, 'Report this post', 'report'),
            if (!p.mine) row(Icons.visibility_off_rounded, 'Hide this post', 'hide'),
            if (!p.mine && p.sid != '143') row(Icons.block_rounded, 'Block ${p.name}', 'block', col: const Color(0xFFD9443B)),
            if (Me.isOwner && !p.mine && p.text.isNotEmpty) row(Icons.edit_rounded, 'Edit the text of this post', 'edit'),
            if (p.mine || Me.isOwner) row(Icons.delete_rounded, 'Delete this post', 'delete', col: const Color(0xFFD9443B)),
            const SizedBox(height: 8),
          ]),
        );
      },
    );
    if (what == null || !context.mounted) return;
    if (what == 'report') {
      final pic = p.shapes.isEmpty ? null : await Feed.picture('${p.id}_0');
      if (!context.mounted) return;
      final sent = await reportUser(context, _who(p.d),
          post: p.id, postText: p.text.isEmpty ? '[picture]' : p.text, postImg: pic == null ? '' : base64Encode(pic));
      if (!sent) return;
      await Feed.hide(p);
      onGone?.call();
    } else if (what == 'hide') {
      await Feed.hide(p);
      onGone?.call();
    } else if (what == 'block') {
      if (!await _sure(context, 'Block ${p.name}?', 'You will not see their posts, comments and messages. Unblock: Settings > Block list.', 'Block')) return;
      await blockUser(p.sid, p.name);
      Feed.tick.value++;
      if (context.mounted) toast(context, '${p.name} blocked');
      onGone?.call();
    } else if (what == 'edit') {
      final ctl = TextEditingController(text: p.text);
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(title: Text('Post of ${p.name}'), content: TextField(controller: ctl, maxLines: 6, minLines: 2), actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ]),
      );
      final t = ctl.text.trim();
      if (ok != true || t == p.text) return;
      try {
        await Feed.edit(p, t);
        if (context.mounted) toast(context, 'Saved - everybody sees it when the list loads again');
      } catch (_) {
        if (context.mounted) toast(context, 'Not saved. Check the internet and try again.');
      }
    } else if (what == 'delete') {
      if (!await _sure(context, 'Delete this post?', 'It is gone for everybody.', 'Delete')) return;
      try {
        await Feed.remove(p);
        onGone?.call();
      } catch (_) {
        if (context.mounted) toast(context, 'Not deleted. Check the internet and try again.');
      }
    }
  }
}

/// what the user card needs (the post's own fields must not look like the person's)
Map<String, dynamic> _who(Map<String, dynamic> d) =>
    {for (final e in d.entries) if (!const {'text', 'ar', 'cpCard', 'likes', 'comments', 'shares', 'hot', 'at', 'what', 'post'}.contains(e.key)) e.key: e.value};

Future<bool> _sure(BuildContext context, String title, String text, String yes) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: Text(title), content: Text(text), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
      ]),
    ) ??
    false;

class _Face extends StatelessWidget {
  final Map<String, dynamic> d;
  final double size;
  const _Face(this.d, this.size);
  @override
  Widget build(BuildContext context) {
    final fr = (d['fr'] ?? '').toString();
    return Padding(
      padding: EdgeInsets.all(size * .1), // room for the frame around the picture
      child: fr.isEmpty
          ? Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: size - 5)
          : SeatFrame(frame: fr, size: size, d: d),
    );
  }
}

class _Pictures extends StatelessWidget {
  final FeedPost p;
  const _Pictures(this.p);
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        final s = p.shapes, w = b.maxWidth;
        if (s.length == 1) {
          // wide pictures full, tall ones on the left at half the width, like the owner's example
          final a = s[0].clamp(.45, 3.0);
          final pw = a >= 1.05 ? w : w * .56;
          return _FeedImage('${p.id}_0', width: pw, height: min(pw / a, w * .8), all: s.length, id: p.id);
        }
        final pw = (w - 6.0 * (s.length - 1)) / s.length;
        return Row(children: [
          for (var i = 0; i < s.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _FeedImage('${p.id}_$i', width: pw, height: s.length == 2 ? pw * 1.15 : pw * 1.25, all: s.length, id: p.id, at: i),
          ]
        ]);
      });
}

class _FeedImage extends StatefulWidget {
  final String pic, id;
  final double width, height;
  final int all, at;
  const _FeedImage(this.pic, {required this.width, required this.height, required this.all, required this.id, this.at = 0});
  @override
  State<_FeedImage> createState() => _FeedImageState();
}

class _FeedImageState extends State<_FeedImage> {
  Uint8List? b;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    b = Feed.have(widget.pic);
    if (b == null) _get();
  }

  Future<void> _get() async {
    if (failed) setState(() => failed = false);
    final x = await Feed.picture(widget.pic);
    if (mounted) setState(() {
      b = x;
      failed = x == null;
    });
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: b == null
            ? (failed ? _get : null)
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => _FullPictures(widget.id, widget.all, widget.at))),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: widget.width,
            height: widget.height,
            color: const Color(0xFFFFF0DA),
            child: b == null
                ? Icon(failed ? Icons.refresh_rounded : Icons.image_rounded, color: const Color(0xFFE3BE85), size: 34)
                : Image.memory(b!, fit: BoxFit.cover, gaplessPlayback: true, cacheWidth: pxFor(widget.width, 1),
                    errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_rounded, color: Color(0xFFE3BE85))),
          ),
        ),
      );
}

class _FullPictures extends StatelessWidget {
  final String id;
  final int all, at;
  const _FullPictures(this.id, this.all, this.at);
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: PageView(controller: PageController(initialPage: at), children: [
          for (var i = 0; i < all; i++)
            FutureBuilder<Uint8List?>(
              future: Feed.picture('${id}_$i'),
              builder: (_, s) => s.data == null
                  ? Center(child: s.connectionState == ConnectionState.done
                      ? const Text('The picture did not come', style: TextStyle(color: Colors.white70))
                      : const CircularProgressIndicator(color: _gold))
                  : InteractiveViewer(maxScale: 4, child: Center(child: Image.memory(s.data!))),
            ),
        ]),
      );
}

/// both partners, their names and the CP between them. Love = the owner's own design (tools/make_cp_post.py), moving like
/// the one on the mics: arrow heart on top, big ruby heart below, the partners at the two ends of the heartbeat line.
/// It moves only while the card is on the screen (the list drops cards that are far away, hidden pages stand still).
class CpPostCard extends StatelessWidget {
  final Map<String, dynamic> cp; // n1 p1 n2 p2 t
  const CpPostCard(this.cp, {super.key});
  @override
  Widget build(BuildContext context) {
    final type = (cp['t'] ?? 'Couple').toString();
    final lv = cp['lv'] is num ? (cp['lv'] as num).toInt().clamp(1, kCpTop) : 1; // as it was on the day of the post
    final c = cpTint(cpLook(type)[0] as Color, type, lv), c2 = cpTint(cpLook(type)[1] as Color, type, lv);
    return LayoutBuilder(builder: (_, b) {
      final w = b.maxWidth, face = w * .25;
      if (type == 'Couple') return _love(w, lv);
      Widget one(String n, String p) => Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                padding: const EdgeInsets.all(3.5),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF3C4), Color(0xFFE0A93B), Color(0xFFFFE9A8)]),
                    boxShadow: [BoxShadow(color: c.withValues(alpha: .8), blurRadius: 18, spreadRadius: 1)]),
                child: Avatar(n, pic: p, size: face, ring: false),
              ),
              const SizedBox(height: 9),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFFFFE08A), fontSize: 17, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xAA000000), blurRadius: 4)])),
              ),
            ]),
          );
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          height: w * .56,
          decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color.lerp(c, const Color(0xFF2A0E5E), .55)!, const Color(0xFF3A1478), Color.lerp(c, const Color(0xFF1B0A44), .7)!])),
          child: CustomPaint(
            painter: _CpBack(c, c2),
            child: Row(children: [
              one((cp['n1'] ?? '').toString(), (cp['p1'] ?? '').toString()),
              // the owner's own moving 3D design of this CP, never a flat drawn sign (owner 28 Dec)
              SizedBox(
                width: w * .36,
                child: type == 'Brother'
                    ? Center(child: OverflowBox(maxWidth: w * .56, maxHeight: w * .56, child: CpArt(type: type, level: cp['lv'] is num ? lv : null, w: w * .56)))
                    : Center(child: CpArt(type: type, level: lv, w: w * .36)),
              ),
              one((cp['n2'] ?? '').toString(), (cp['p2'] ?? '').toString()),
            ]),
          ),
        ),
      );
    });
  }

  Widget _love(double w, int lv) {
    final h = w * 732 / 1050, face = w * .235;
    List<Widget> one(String n, String p, double at) => [
          Positioned(
            left: w * at - face / 2,
            top: h * .674 - face / 2,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFF3C4), Color(0xFFE0A93B), Color(0xFFFFE9A8)]),
                  boxShadow: [BoxShadow(color: Color(0xFFFF4FD8), blurRadius: 14)]),
              child: Avatar(n, pic: p, size: face - 6, ring: false),
            ),
          ),
          Positioned(
            left: w * at - w * .15,
            width: w * .3,
            top: h * .86,
            child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFFE08A), fontSize: 17, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xCC000000), blurRadius: 4)])),
          ),
        ];
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: RepaintBoundary(
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            Positioned.fill(child: cpTinted('Couple', lv, Image.asset('assets/cp_post_love.webp', fit: BoxFit.fill, gaplessPlayback: true))),
            // the moving design exactly over the same place of the still one
            Positioned(left: w * .1781, top: 0, width: w * .6438, height: h * .8197,
                child: cpTinted('Couple', lv, Image.asset('assets/cp_post_move.webp', fit: BoxFit.fill, gaplessPlayback: true, errorBuilder: (_, __, ___) => const SizedBox.shrink()))),
            ...one((cp['n1'] ?? '').toString(), (cp['p1'] ?? '').toString(), .158),
            ...one((cp['n2'] ?? '').toString(), (cp['p2'] ?? '').toString(), .842),
          ]),
        ),
      ),
    );
  }
}

/// soft light and small sparks behind the design; stands still
class _CpBack extends CustomPainter {
  final Color a, b;
  const _CpBack(this.a, this.b);
  @override
  void paint(Canvas c, Size s) {
    final m = Offset(s.width / 2, s.height * .5);
    c.drawCircle(m, s.width * .42, Paint()..shader = ui.Gradient.radial(m, s.width * .42, [a.withValues(alpha: .65), a.withValues(alpha: 0)]));
    final r = Random(5);
    for (var i = 0; i < 40; i++) {
      c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height), .6 + r.nextDouble() * 1.5,
          Paint()..color = (i.isEven ? b : const Color(0xFFFFE08A)).withValues(alpha: .3 + r.nextDouble() * .5));
    }
  }

  @override
  bool shouldRepaint(_CpBack o) => o.a != a || o.b != b;
}

// ------------------------------------------------------------------ a post on its own page, with the comments
class PostPage extends StatefulWidget {
  final String id;
  final FeedPost? post;
  const PostPage(this.id, {super.key, this.post});
  @override
  State<PostPage> createState() => _PostPageState();
}

class _PostPageState extends State<PostPage> {
  FeedPost? p;
  String err = '';
  bool sending = false;
  final ctl = TextEditingController();
  Stream<QuerySnapshot<Map<String, dynamic>>>? _comments;

  @override
  void initState() {
    super.initState();
    p = widget.post;
    if (Cloud.user != null) {
      _comments = Feed.col.doc(widget.id).collection('comments').orderBy('at', descending: true).limit(100).snapshots();
    }
    if (p == null) _load();
  }

  Future<void> _load() async {
    try {
      final x = await Feed.one(widget.id);
      if (mounted) setState(() {
        p = x;
        err = x == null ? 'This post is not there any more' : '';
      });
    } catch (_) {
      if (mounted) setState(() => err = 'The post did not come. Check the internet.');
    }
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final raw = ctl.text.trim();
    if (raw.isEmpty || sending || p == null) return;
    if (Restrict.blocked(context, 'posts', 'commenting')) return;
    setState(() => sending = true);
    try {
      await Feed.comment(p!, Words.open(raw, where: 'Comment on a post'));
      ctl.clear();
    } catch (_) {
      if (mounted) toast(context, 'Not sent. Check the internet and try again.');
    }
    if (mounted) setState(() => sending = false);
  }

  Future<void> _commentMenu(DocumentSnapshot<Map<String, dynamic>> c) async {
    final d = c.data() ?? {};
    final sid = (d['sid'] ?? '').toString(), name = (d['name'] ?? '').toString();
    final mine = sid == Me.shownId;
    final what = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFFFFF8EC),
      builder: (x) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (ic, t, k) in [
            if (!mine) (Icons.flag_rounded, 'Report this comment', 'report'),
            if (!mine && sid != '143') (Icons.block_rounded, 'Block $name', 'block'),
            if (mine || p!.mine || Me.isOwner) (Icons.delete_rounded, 'Delete this comment', 'delete'),
          ])
            ListTile(leading: Icon(ic, color: _ink), title: Text(t, style: const TextStyle(color: _ink, fontWeight: FontWeight.w700)), onTap: () => Navigator.pop(x, k)),
        ]),
      ),
    );
    if (what == null || !mounted) return;
    if (what == 'report') await reportUser(context, _who(d), post: widget.id, postText: 'Comment: ${d['text'] ?? ''}');
    if (what == 'block') {
      await blockUser(sid, name);
      Feed.tick.value++;
      if (mounted) toast(context, '$name blocked');
    }
    if (what == 'delete') {
      try {
        await Feed.removeComment(p!, c.reference);
      } catch (_) {
        if (mounted) toast(context, 'Not deleted. Check the internet and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFFF6E9),
        appBar: AppBar(title: const Text('Post', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: const Color(0xFFFFC46B), foregroundColor: _ink),
        body: p == null
            ? Center(child: err.isEmpty ? const CircularProgressIndicator(color: _gold) : Text(err, style: const TextStyle(color: _soft)))
            : Column(children: [
                Expanded(
                  child: ValueListenableBuilder<int>(
                    valueListenable: Feed.tick,
                    builder: (_, __, ___) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _comments,
                      builder: (_, s) {
                        final l = [for (final c in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) if (!isBlocked((c.data()['sid'] ?? '').toString())) c];
                        return ListView(padding: const EdgeInsets.all(12), children: [
                          FeedCard(p!, open: true, onGone: () => Navigator.of(context).maybePop()),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                            child: Text('Comments', style: TextStyle(color: _ink.withValues(alpha: .85), fontSize: 16, fontWeight: FontWeight.w900)),
                          ),
                          if (s.hasError) const Text('Comments did not come. Check the internet.', style: TextStyle(color: _soft)),
                          if (s.hasData && l.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Center(child: Text('Write the first comment', style: TextStyle(color: _soft)))),
                          for (final c in l) _comment(c),
                        ]);
                      },
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Container(
                    color: const Color(0xFFFFFDF9),
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    child: Row(children: [
                      Expanded(
                        child: TextField(
                          controller: ctl,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 300,
                          style: const TextStyle(color: _ink),
                          decoration: InputDecoration(
                              isDense: true, counterText: '', hintText: 'Write a comment', hintStyle: const TextStyle(color: _soft),
                              filled: true, fillColor: const Color(0xFFFFF1DC),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)),
                        ),
                      ),
                      IconButton(tooltip: 'Send', onPressed: sending ? null : _send, icon: Icon(Icons.send_rounded, color: sending ? _soft : _gold)),
                    ]),
                  ),
                ),
              ]),
      );

  Widget _comment(DocumentSnapshot<Map<String, dynamic>> c) {
    final d = c.data() ?? {};
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _commentMenu(c),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          GestureDetector(onTap: () => showUserCard(context, _who(d)), child: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 36)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((d['name'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _gold, fontWeight: FontWeight.w800, fontSize: 14)),
              Text((d['text'] ?? '').toString(), style: const TextStyle(color: _ink, fontSize: 15, height: 1.3)),
              Text(feedAgo(d['at']), style: const TextStyle(color: _soft, fontSize: 12)),
            ]),
          ),
          IconButton(tooltip: 'More', visualDensity: VisualDensity.compact, onPressed: () => _commentMenu(c), icon: const Icon(Icons.more_horiz_rounded, color: _soft, size: 20)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ writing a post
class NewPostPage extends StatefulWidget {
  const NewPostPage({super.key});
  @override
  State<NewPostPage> createState() => _NewPostPageState();
}

class _NewPostPageState extends State<NewPostPage> {
  static DateTime _last = DateTime(2000);
  final ctl = TextEditingController();
  final pics = <FeedPic>[];
  Map<String, dynamic>? cp;
  String busy = '';

  @override
  void initState() {
    super.initState();
    ctl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  bool get _ready => busy.isEmpty && (ctl.text.trim().isNotEmpty || pics.isNotEmpty || cp != null);

  Future<void> _addPics(ImageSource src) async {
    if (Restrict.blocked(context, 'pics', 'pictures')) return;
    final left = _kMaxPics - pics.length;
    if (left <= 0) return;
    var got = <XFile>[];
    try {
      if (src == ImageSource.camera || left == 1) {
        final x = await ImagePicker().pickImage(source: src, maxWidth: 1440, maxHeight: 2600, imageQuality: 88);
        if (x != null) got = [x];
      } else {
        got = await ImagePicker().pickMultiImage(maxWidth: 1440, maxHeight: 2600, imageQuality: 88, limit: left);
      }
    } catch (_) {}
    if (got.isEmpty || !mounted) return;
    setState(() => busy = 'Checking the picture...');
    for (final x in got.take(left)) {
      final p = await smallPicture(await x.readAsBytes());
      if (!mounted) return;
      if (p == null) {
        toast(context, 'This picture could not be opened');
        continue;
      }
      if (!await pictureIsClean(context, p.bytes, where: 'Post')) break;
      if (!mounted) return;
      setState(() => pics.add(p));
    }
    if (mounted) setState(() => busy = '');
  }

  Future<void> _addCp() async {
    if (cp != null) {
      setState(() => cp = null);
      return;
    }
    if (Me.cpl.isEmpty) {
      toast(context, 'You have no CP yet');
      return;
    }
    await CpPts.load();
    if (!mounted) return;
    int lv(Cp x) => CpPts.level(Cloud.user?.uid ?? '', x.uid, x.type, x.name);
    final can = [for (final x in cpSorted(Me.cpl)) if (lv(x) > 0) x]; // a CP is seen from level 1 on
    if (can.isEmpty) {
      toast(context, 'Your CP shows from level 1: play gifts to each other first');
      return;
    }
    var who = can.first;
    if (can.length > 1) {
      final x = await showModalBottomSheet<Cp>(
        context: context,
        backgroundColor: const Color(0xFFFFF8EC),
        builder: (c) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
            for (final e in can)
              ListTile(
                leading: Icon(Icons.favorite_rounded, color: cpLook(e.type)[0] as Color),
                title: Text(e.name, style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
                subtitle: Text(e.type, style: const TextStyle(color: _soft)),
                onTap: () => Navigator.pop(c, e),
              ),
          ]),
        ),
      );
      if (x == null || !mounted) return;
      who = x;
    }
    setState(() => busy = 'Making the CP card...');
    var pic = '';
    try {
      pic = '${(await CardCpData.who(who.name, uid: who.uid))['pic'] ?? ''}';
    } catch (_) {}
    if (mounted) setState(() {
      busy = '';
      cp = {'n1': Me.name, 'p1': Me.pic, 'n2': who.name, 'p2': pic, 't': who.type, 'lv': lv(who)};
    });
  }

  Future<void> _post() async {
    if (!_ready) return;
    if (Restrict.blocked(context, 'posts', 'posting')) return;
    if (DateTime.now().difference(_last).inSeconds < 30) {
      toast(context, 'Please wait a moment before the next post');
      return;
    }
    setState(() => busy = 'Posting...');
    try {
      await Feed.publish(Words.open(ctl.text.trim(), where: 'Post'), pics, cp);
      _last = DateTime.now();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => busy = '');
        toast(context, 'Not posted. Check the internet and try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget tool(IconData ic, String t, VoidCallback f, {bool on = false}) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: busy.isEmpty ? f : null,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(colors: on ? const [Color(0xFFFFE39A), Color(0xFFF7B93C)] : const [Color(0xFFFFFFFF), Color(0xFFFFF1DC)]),
                  border: Border.all(color: const Color(0xFFF1CF98))),
              child: Column(children: [
                Icon(ic, color: _gold),
                const SizedBox(height: 3),
                Text(t, style: const TextStyle(color: _ink, fontSize: 13, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        );
    return Scaffold(
      backgroundColor: const Color(0xFFFFF6E9),
      appBar: AppBar(
        title: const Text('New post', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: const Color(0xFFFFC46B),
        foregroundColor: _ink,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD9780E), foregroundColor: Colors.white),
              onPressed: _ready ? _post : null,
              child: const Text('Post', style: TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(14), children: [
          TextField(
            controller: ctl,
            minLines: 5,
            maxLines: 12,
            maxLength: _kMaxText,
            style: const TextStyle(color: _ink, fontSize: 17, height: 1.35),
            decoration: InputDecoration(
                hintText: 'What is on your mind?', hintStyle: const TextStyle(color: _soft), filled: true, fillColor: const Color(0xFFFFFDF9),
                counterStyle: const TextStyle(color: _soft),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _line)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: _line)),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFF0B64A), width: 2))),
          ),
          if (cp != null) Padding(padding: const EdgeInsets.only(top: 8), child: CpPostCard(cp!)),
          if (pics.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final p in pics)
                  Stack(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.memory(p.bytes, width: 104, height: 104, fit: BoxFit.cover)),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton(
                        tooltip: 'Remove picture',
                        visualDensity: VisualDensity.compact,
                        onPressed: busy.isEmpty ? () => setState(() => pics.remove(p)) : null,
                        icon: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close_rounded, size: 16, color: Colors.white)),
                      ),
                    ),
                  ]),
              ]),
            ),
          const SizedBox(height: 12),
          Row(children: [
            tool(Icons.photo_library_rounded, 'Pictures ${pics.length}/$_kMaxPics', () => _addPics(ImageSource.gallery)),
            const SizedBox(width: 8),
            tool(Icons.photo_camera_rounded, 'Camera', () => _addPics(ImageSource.camera)),
            const SizedBox(width: 8),
            tool(Icons.favorite_rounded, cp == null ? 'My CP' : 'Remove CP', _addCp, on: cp != null),
          ]),
          const SizedBox(height: 14),
          if (busy.isNotEmpty)
            Row(children: [
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: _gold)),
              const SizedBox(width: 10),
              Text(busy, style: const TextStyle(color: _ink)),
            ]),
          const SizedBox(height: 6),
          const Text('Everybody in the app can see your post. No dirty pictures, abuse or other people\'s private pictures: such posts are removed and the ID can be closed.',
              style: TextStyle(color: _soft, fontSize: 12.5, height: 1.35)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ the bell
class _Bell extends StatefulWidget {
  const _Bell();
  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> {
  Stream<QuerySnapshot<Map<String, dynamic>>>? _new;
  String _for = '';

  @override
  Widget build(BuildContext context) {
    if (Cloud.user != null && Me.shownId.isNotEmpty && _for != Me.shownId) {
      _for = Me.shownId;
      _new = Feed.notes(_for).orderBy('at', descending: true).limit(1).snapshots();
    }
    return ValueListenableBuilder<int>(
      valueListenable: Feed.tick,
      builder: (_, __, ___) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _new,
        builder: (_, s) {
          final at = (s.data?.docs.isNotEmpty ?? false) ? s.data!.docs.first.data()['at'] : null;
          final ms = at is Timestamp ? at.millisecondsSinceEpoch : 0;
          return IconButton(
            tooltip: 'Likes and comments',
            onPressed: () {
              Feed.seen(ms);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const FeedNotesPage()));
            },
            icon: Badge(isLabelVisible: ms > Feed.noteSeen, smallSize: 10, backgroundColor: const Color(0xFFFF3B4E), child: const Icon(Icons.notifications_none_rounded, color: _ink, size: 28)),
          );
        },
      ),
    );
  }
}

class FeedNotesPage extends StatefulWidget {
  const FeedNotesPage({super.key});
  @override
  State<FeedNotesPage> createState() => _FeedNotesPageState();
}

class _FeedNotesPageState extends State<FeedNotesPage> {
  late final _l = Feed.notes(Me.shownId).orderBy('at', descending: true).limit(60).get();

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFFF6E9),
        appBar: AppBar(title: const Text('Likes and comments', style: TextStyle(fontWeight: FontWeight.w900)), backgroundColor: const Color(0xFFFFC46B), foregroundColor: _ink),
        body: FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
          future: _l,
          builder: (_, s) {
            if (s.hasError) return const Center(child: Text('Did not come. Check the internet.', style: TextStyle(color: _soft)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: _gold));
            final l = [for (final d in s.data!.docs) if (!isBlocked((d.data()['sid'] ?? '').toString())) d.data()];
            if (l.isEmpty) return const Center(child: Text('Nobody yet', style: TextStyle(color: _soft)));
            return ListView(children: [
              for (final d in l)
                ListTile(
                  leading: Avatar((d['name'] ?? '?').toString(), pic: (d['pic'] ?? '').toString(), size: 42),
                  title: Text((d['name'] ?? '').toString(), style: const TextStyle(color: _ink, fontWeight: FontWeight.w800)),
                  subtitle: Text('${d['what'] == 'like' ? 'likes your post' : 'wrote: ${d['text'] ?? ''}'}\n${feedAgo(d['at'])}',
                      maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _soft)),
                  trailing: Icon(d['what'] == 'like' ? Icons.thumb_up_alt_rounded : Icons.sms_rounded, color: _gold, size: 20),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostPage((d['post'] ?? '').toString()))),
                ),
            ]);
          },
        ),
      );
}
