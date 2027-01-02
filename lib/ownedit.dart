// The app owner changes the profile and settings of any user (owner 2 Jan: "when I open their big profile, all of their
// settings come to me, and I can change anything").
// A person's things live on the person's own phone and account (users/<uid>, only they can write it). So a change waits in
// ownerset/<uid>, and the person's phone puts it in and saves it on the account. Everybody signed in can write that
// collection, so the phone takes a change only when its mark also stands in the app settings (AppCfg 'userSet'): the
// server takes those only with the owner's password. What others see is changed at once (ownnow.dart).
import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart' show sha256;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart' show Guard;
import 'me.dart' show equip, kFrames, kSeats, platePic, badgeSvga;
import 'notes.dart' show Sec, sendNote;
import 'ownername.dart' show Names;
import 'movdp.dart' show MoveDp;
import 'ownerplus.dart' show AppCfg;
import 'ownnow.dart' show OwnNow;
import 'ownold.dart' show Old;
import 'ownerpro.dart' show logMod;
import 'ownertools.dart' show Restrict;
import 'social.dart' show publishNow;
import 'state.dart';

/// 'wear.<slot>' -> where it stands in the saved account
const kWearSlots = {'car': 'car', 'frame': 'frame', 'seat': 'seat', 'wave': 'wave', 'badge': 'badge', 'plate': 'plate', 'bubble': 'bubble', 'ncolor': 'nc'};
const _text = {'name', 'nf', 'bio', 'gender', 'country', 'birthday'};

class OwnEdit {
  static const cfg = 'userSet';
  static const keep = 200; // every phone reads the settings each minute: they must stay small

  static CollectionReference<Map<String, dynamic>> get _all => Cloud.db.collection('ownerset');

  // ---- the mark in the settings: when . what it is

  static String key(String uid) => uid.length > 10 ? uid.substring(0, 10) : uid;
  static String mark(int at, String j) => '${at.toRadixString(36)}.${sha256.convert(utf8.encode(j)).toString().substring(0, 20)}';
  static int atOf(Object? mark) => int.tryParse('${mark ?? ''}'.split('.').first, radix: 36) ?? 0;

  /// the change that the owner's server stands behind, out of what lies in ownerset/<uid>; null = not there (yet), or not his
  static Map<String, dynamic>? real(Map<String, dynamic>? doc, Object? m, String uid) {
    if (doc == null || m is! String || m.isEmpty) return null;
    for (final k in const ['j', 'was']) {
      final j = doc[k];
      if (j is! String || mark(atOf(m), j) != m) continue;
      try {
        final x = jsonDecode(j) as Map<String, dynamic>;
        if (x['uid'] == uid && x['f'] is Map && x['at'] == atOf(m)) return x;
      } catch (_) {}
    }
    return null;
  }

  /// the settings with this mark in them; the oldest ones go
  static Map<String, dynamic> marks(Object? old, String uid, String m) {
    final all = <String, dynamic>{if (old is Map) for (final e in old.entries) '${e.key}': e.value, key(uid): m};
    final l = all.keys.toList()..sort((a, b) => atOf(all[b]).compareTo(atOf(all[a])));
    return {for (final k in l.take(keep)) k: all[k]};
  }

  // ---- on the person's own phone

  static bool _busy = false;

  /// one thing of mine gets the value the owner gave it
  static void put(String k, Object? v) {
    final i = k.indexOf('.'), head = i < 0 ? k : k.substring(0, i), rest = i < 0 ? '' : k.substring(i + 1), s = v is String ? v : '';
    switch (head) {
      case 'name':
        if (s.trim().length < 2) return;
        if (Old.nameKey(s) != Old.nameKey(Me.name)) Old.add(Old.nameKey(Me.name));
        Me.name = s.trim();
      case 'nf':
        Me.nameFont = s;
      case 'bio':
        Me.bio = s;
      case 'gender':
        Me.gender = s;
      case 'country':
        Me.country = s;
      case 'birthday':
        Me.birthday = s;
      case 'pic':
        if (s != Me.thumb) Old.add(Old.picKey(Me.thumb));
        Me.thumb = s;
        Me.photo = ''; // the file on this phone is the old picture
      case 'was':
        if (v == true) Old.add(rest); // what the owner saw when he changed it
      case 'cover':
        Me.cover = s;
      case 'card':
        Me.cardVid = s;
      case 'wear':
        rest == 'bubble' ? Me.bubble = s : equip(s, rest);
      case 'bag':
        if (rest.isEmpty || v is! num) return;
        v <= 0 ? Me.bag.remove(rest) : Me.bag[rest] = v.toInt();
      case 'opt':
        if (rest.isNotEmpty && v is bool) Me.opts[rest] = v;
    }
  }

  /// everything in [x] that this account has not taken yet
  static void take(Map<String, dynamic> x) {
    final l = [
      for (final e in (x['f'] as Map).entries)
        if (e.value is List && (e.value as List).length == 2 && (e.value as List)[0] is num && (e.value as List)[0] > Me.ownSeen) ('${e.key}', e.value as List)
    ]..sort((a, b) => a.$1.startsWith('bag.') == b.$1.startsWith('bag.') ? 0 : (a.$1.startsWith('bag.') ? -1 : 1)); // a thing has to be in the bag before it is worn
    for (final (k, v) in l) {
      put(k, v[1]);
    }
    Me.ownSeen = (x['at'] as num).toInt();
    Old.clean();
    Me.expireCheck();
  }

  /// after every look at the settings. Nothing new for me = nothing is read
  static Future<void> applyMine() async {
    final u = Cloud.user?.uid ?? '';
    if (_busy || u.isEmpty || Me.isOwner || Me.authUid != u || AppCfg.c[cfg] is! Map) return;
    final m = (AppCfg.c[cfg] as Map)[key(u)];
    if (atOf(m) <= Me.ownSeen) return;
    _busy = true;
    try {
      // an older "reset" of the owner goes first, or it would wipe the new name or picture afterwards
      if (!await Restrict.pull()) return;
      final ref = _all.doc(u);
      final x = real((await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 20))).data(), m, u);
      if (x == null || Me.authUid != u) return; // not here yet: the next look brings it
      final had = Me.thumb;
      take(x);
      if (Me.thumb != had) await Old.photoBack(Me.thumb);
      await Me.save();
      await Cloud.saveProfile();
      await publishNow();
      unawaited(Cloud.db.collection('pub').doc(Me.shownId).set({'own': {'done': true}}, SetOptions(merge: true)).catchError((_) {})); // this phone knows now
      await ref.set({'done': Me.ownSeen}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  // ---- the owner

  static Future<String> pass() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('banPass') ?? p.getString('ownerPass') ?? '';
  }

  /// what still waits for the person's phone: key -> value
  static Map<String, Object?> waiting(Map<String, dynamic>? doc, Object? m, String uid, int seen) {
    final x = real(doc, m, uid);
    if (x == null) return {};
    return {
      for (final e in (x['f'] as Map).entries)
        if (e.value is List && ((e.value as List)[0] as num) > seen) '${e.key}': (e.value as List)[1],
    };
  }

  /// their phone has taken everything: then the line on the owner's page goes by itself
  static StreamSubscription? listen(Their t, void Function() changed) => t.uid.isEmpty
      ? null
      : _all.doc(t.uid).snapshots().listen((s) {
          final done = Their.int_(s.data()?['done']);
          if (t.wait.isEmpty || t.mark == null || done < atOf(t.mark)) return;
          t.wait = {};
          changed();
        }, onError: (_) {});

  static Future<void> _line = Future.value();

  /// '' = the server has it, else why not. One after the other: each step builds on the one before.
  /// [ok] = they asked for it and the owner says yes (ownold.dart)
  static Future<String> save(Their t, Map<String, Object?> change, String what, {bool ok = false}) {
    final r = _line.then((_) => _save(t, change, what, ok));
    _line = r.then((_) {}, onError: (_) {});
    return r;
  }

  static Future<String> _save(Their t, Map<String, Object?> change, String what, bool ok) async {
    if (!Me.isOwner) return 'Only the app owner can do this';
    if (t.uid.isEmpty) return 'This ID has no account on the server';
    if (t.uid == Cloud.user?.uid) return 'This is your own ID';
    final pw = await pass();
    if (pw.isEmpty) return 'Open Owner Panel once and put your password';
    // the old name or picture comes back only through the owner; what they asked for and got is free again
    final pic0 = change.containsKey('pic') && !ok ? Old.picKey(t.pic) : '';
    final was = [if (change.containsKey('name') && !ok) Old.nameKey(t.name), if (pic0.isNotEmpty && change['pic'] != t.pic) pic0];
    final before0 = (name: t.name, pics: [t.pic, '${t.pub['pic'] ?? ''}']);
    change = {...change, for (final k in was) 'was.$k': true};
    final ref = _all.doc(t.uid);
    try {
      final now = await Guard.post('/ban/config', {});
      if (now['ok'] != true || now['config'] is! Map) return 'No answer from the server - try again';
      final marksNow = (now['config'] as Map)[cfg];
      final m0 = marksNow is Map ? marksNow[key(t.uid)] : null;
      final doc = (await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 15))).data();
      final old = real(doc, m0, t.uid);
      final done = ((doc?['done'] as num?) ?? 0).toInt();
      var at = DateTime.now().add(Guard.skew).millisecondsSinceEpoch;
      if (at <= atOf(m0)) at = atOf(m0) + 1;
      final f = <String, dynamic>{
        if (old != null)
          for (final e in (old['f'] as Map).entries)
            if (((e.value as List)[0] as num) > done) '${e.key}': e.value,
        for (final e in change.entries) e.key: [at, e.value],
      };
      final j = jsonEncode({'uid': t.uid, 'at': at, 'f': f});
      // first the change itself (the one before stays beside it, in case the server says no), then its mark
      final before = old == null ? '' : '${mark(atOf(m0), '${doc?['j']}') == m0 ? doc!['j'] : doc!['was']}';
      if (j.length + before.length > 950000) return 'Too big - take a smaller picture';
      await ref.set({'j': j, 'was': before, 'sid': t.sid}, SetOptions(merge: true)).timeout(const Duration(seconds: 25));
      final next = marks(marksNow, t.uid, mark(at, j));
      final r = await Guard.post('/ban/setconfig', {'pass': pw, 'config': {cfg: next}});
      if (r['ok'] != true) return '${r['error'] ?? 'Not saved'}';
      if (r['config'] is Map && (r['config'] as Map)[cfg] is! Map) return 'The server did not save it';
      AppCfg.c = {...AppCfg.c, cfg: next};
      t.mark = next[key(t.uid)];
      t.doc = {...?doc, 'j': j};
    } catch (_) {
      return 'No answer from the server - try again';
    }
    logMod(what, {'name': t.name, 'sid': t.sid, 'uid': t.uid});
    t.wait.addAll(change);
    t.overlay();
    unawaited(_tell(t, change, ok, before0.name, before0.pics));
    return '';
  }

  /// the change is in force already; this only makes it seen sooner (and reaches phones with an older app)
  static Future<void> _tell(Their t, Map<String, Object?> change, bool ok, String oldName, List<String> oldPics) async {
    Future<void> step(Future<void> Function() go) async {
      try {
        await go().timeout(const Duration(seconds: 15));
      } catch (_) {}
    }

    final p = t.pubOf(change), now = DateTime.now().millisecondsSinceEpoch;
    if ('${p['pic'] ?? ''}'.length > 30000) {
      final l = await MoveDp.light(t.pic); // a moving one: everybody's list needs only the light copy
      l.isEmpty ? p.remove('pic') : p['pic'] = l;
    }
    if (p.containsKey('name') || p.containsKey('pic')) {
      // what stands on the card now can be another one than on the account (an old app wiped it, another list had an old one)
      Map<String, dynamic> c = t.pub;
      await step(() async => c = (await Cloud.db.collection('pub').doc(t.sid).get()).data() ?? c);
      final own = OwnNow.next(c['own'], at: now, name: p['name'] as String?, pic: p['pic'] as String?, oldNames: [oldName, '${c['name'] ?? ''}'], oldPics: [...oldPics, '${c['pic'] ?? ''}']);
      t.pub = {...c, ...p, 'own': own};
      await OwnNow.spread(t.uid, t.sid, p, own);
    } else if (t.sid.isNotEmpty && p.isNotEmpty) {
      await step(() => Cloud.db.collection('pub').doc(t.sid).set(p, SetOptions(merge: true)));
    }
    await step(() => Cloud.db.collection('restrict').doc(t.uid).set({
          'setAt': now, // their phone looks at once
          // an older app knows only these: the bad name or picture goes, "User123456" comes
          for (final (k, r) in const [('name', 'resetName'), ('pic', 'resetDp'), ('card', 'resetCard')])
            if (change.containsKey(k) && !ok) ...{r: now, 'soft_$r': now},
        }, SetOptions(merge: true)));
    if (t.sid.isNotEmpty) await step(() => Cloud.db.collection('ping').doc(t.sid).set({'at': FieldValue.serverTimestamp()}));
    final said = [
      if (change.containsKey('name')) 'name (it is "${change['name']}" now)',
      if (change.containsKey('pic')) 'picture',
      if (change.containsKey('bio')) '"About me"',
      if (change.containsKey('card')) 'card video',
    ];
    if (said.isNotEmpty && ok) {
      unawaited(sendNote(Sec.alerts, t.sid, t.name, '✅ The app owner approved your ${said.join(' and ')}.').catchError((_) {}));
    } else if (said.isNotEmpty) unawaited(sendNote(Sec.alerts, t.sid, t.name, '⚠️ The app owner changed your ${said.join(' and ')}. Please keep your profile clean.').catchError((_) {}));
  }

  /// another name: nobody else may have it, and the old one can be closed for everybody
  static Future<String> rename(Their t, String n, {bool closeOld = false, bool ok = false}) async {
    n = n.trim();
    if (!Me.isOwner) return 'Only the app owner can do this';
    if (n.length < 2) return 'Name must have at least 2 letters';
    if (n.length > 20) return 'Name can have 20 letters';
    if (n == t.name) return 'This is the name already';
    final was = t.name;
    final no = await Names.give(t.uid, t.sid, n);
    if (no.isNotEmpty) return no;
    final e = await save(t, {'name': n}, ok ? 'allowed the old name "$n" again for' : 'changed the name "$was" to "$n" of', ok: ok);
    if (e.isEmpty) unawaited(Names.leave(t.uid, was, n, close: closeOld));
    return e;
  }
}

/// A user as the owner sees them: the saved account, with the owner's changes that their phone has not taken yet on top.
class Their {
  String uid, sid;
  Map<String, dynamic> acc = {}; // users/<uid>
  Map<String, dynamic> pub = {}; // the public card
  Map<String, dynamic> w = {}; // the wallet of the account + what waits
  Map<String, dynamic>? doc;
  Object? mark;
  Map<String, Object?> wait = {};
  Their({this.uid = '', this.sid = '', Map<String, dynamic>? pub}) : pub = pub ?? {};

  static Future<Their> load(Map<String, dynamic> d) async {
    const net = GetOptions(source: Source.server);
    const t = Duration(seconds: 15);
    final x = Their(uid: '${d['uid'] ?? ''}', sid: '${d['sid'] ?? ''}', pub: {...d});
    if (x.uid.isEmpty && x.sid.isNotEmpty && !x.sid.contains('/')) x.uid = '${(await Cloud.db.collection('ids').doc(x.sid).get(net).timeout(t)).data()?['uid'] ?? ''}';
    if (x.uid.isEmpty) return x;
    final got = await Future.wait([Cloud.db.collection('users').doc(x.uid).get(net), OwnEdit._all.doc(x.uid).get(net)]).timeout(t);
    x.acc = got[0].data() ?? {};
    x.doc = got[1].data();
    await AppCfg.pull();
    final m = AppCfg.c[OwnEdit.cfg];
    x.mark = m is Map ? m[OwnEdit.key(x.uid)] : null;
    x.fill();
    return x;
  }

  /// the account as it was read -> what is shown
  void fill() {
    w = acc['wallet'] is Map ? Map<String, dynamic>.from(acc['wallet'] as Map) : {};
    for (final k in _text) {
      if (acc[k] != null) w[k] = k == 'nf' ? '${acc[k]}'.split('|').first : acc[k];
    }
    w['bag'] = {if (w['bag'] is Map) ...Map<String, dynamic>.from(w['bag'] as Map)};
    w['opts'] = {if (w['opts'] is Map) ...Map<String, dynamic>.from(w['opts'] as Map)};
    wait = OwnEdit.waiting(doc, mark, uid, int_(w['ownSeen']));
    overlay();
  }

  void overlay() {
    for (final e in wait.entries) {
      final k = e.key, v = e.value;
      if (k.startsWith('wear.')) {
        w[kWearSlots[k.substring(5)] ?? ''] = (v == '' && const ['wear.car', 'wear.frame'].contains(k)) ? 'none' : v;
      } else if (k.startsWith('bag.')) {
        int_(v) <= 0 ? bag.remove(k.substring(4)) : bag[k.substring(4)] = v;
      } else if (k.startsWith('opt.')) {
        opts[k.substring(4)] = v;
      } else {
        w[const {'pic': 'thumb', 'card': 'cardVid'}[k] ?? k] = v;
      }
    }
  }

  static int int_(Object? v) => v is num ? v.toInt() : 0;
  int n(String k) => int_(w[k]);
  String s(String k) => '${w[k] ?? ''}';

  bool get found => acc.isNotEmpty;
  String get name => s('name').isNotEmpty ? s('name') : '${pub['name'] ?? ''}';
  String get pic => w['thumb'] is String ? s('thumb') : '${pub['pic'] ?? ''}';
  String get shownId => s('prettyId').isNotEmpty ? s('prettyId') : sid;
  Map<String, dynamic> get bag => w['bag'] as Map<String, dynamic>;
  Map<String, dynamic> get opts => w['opts'] as Map<String, dynamic>;
  List<String> get roles => [for (final r in (pub['roles'] is List ? pub['roles'] as List : (w['roles'] as List?) ?? const [])) '$r'];

  int _top(String k, String lv) {
    final t = acc['lvTop'] is Map ? int_((acc['lvTop'] as Map)[lv]) : 0;
    return n(k) > t ? n(k) : t;
  }

  int get sent => _top('sent', 's');
  int get received => _top('received', 'r');
  int get bought => _top('bought', 'b');
  int get diamonds => n('received') - n('diaUsed') < 0 ? 0 : n('received') - n('diaUsed');

  // the same sums as Me.vipNow / Me.svipNow
  int get vip => [n('vipUntil') > nowSec() ? n('vip') : 0, Me.vipFromBought(bought), n('beanVipUntil') > nowSec() ? n('beanVip') : 0].reduce((a, b) => a > b ? a : b);
  int get svip => [n('svipUntil') > nowSec() ? n('svip') : 0, Me.svipFromPlayed(sent)].reduce((a, b) => a > b ? a : b);

  int until(String key) {
    var v = int_(bag[key]);
    for (final e in kSeatGone.entries) {
      if ('seat_${e.value}' == key && int_(bag['seat_${e.key}']) > v) v = int_(bag['seat_${e.key}']);
    }
    return v;
  }

  bool has(String key) {
    final i = Me.vipWave.indexOf(key);
    return (i >= 0 && vip >= i + 1) || until(key) > nowSec();
  }

  int days(String key) => until(key) <= nowSec() ? 0 : (until(key) - nowSec()) ~/ kDay + 1;
  String worn(String slot) => slot == 'seat' ? seatNow(s('seat')) : s(kWearSlots[slot] ?? slot);
  String get font => s('nc').isNotEmpty && has(s('nc')) ? '${s('nf')}|${s('nc')}' : s('nf');

  /// what changes on the public card (the same words as myPublic / myTags)
  Map<String, dynamic> pubOf(Map<String, Object?> ch) {
    bool any(List<String> l) => l.any(ch.containsKey);
    final bagged = ch.keys.any((k) => k.startsWith('bag.'));
    String pic0(List l, String key) {
      for (final it in l) {
        if (it.key == key) return it.pic as String;
      }
      return '';
    }

    final fr = worn('frame'), seat = worn('seat');
    return {
      if (any(['name'])) 'name': name,
      if (any(['pic'])) 'pic': pic,
      if (any(['card'])) 'cvid': s('cardVid'),
      if (any(['nf', 'wear.ncolor'])) 'nf': font,
      if (any(['wear.frame'])) 'fr': fr == 'none' || fr.startsWith('frame_pulse_') ? fr : pic0(kFrames, fr),
      if (any(['wear.seat']) || (bagged && seat.isNotEmpty && !has(seat))) 'ss': has(seat) ? pic0(kSeats, seat) : '',
      if (any(['wear.wave'])) 'wave': worn('wave'),
      if (any(['wear.badge'])) 'bdg': badgeSvga(worn('badge')),
      if (any(['wear.plate'])) 'np': platePic(worn('plate')),
      if (any(['wear.bubble'])) 'bb': worn('bubble'),
      if (any(['opt.hideSvip'])) 'sv': opts['hideSvip'] == true ? 0 : svip,
    };
  }

  /// the same as the person's own public card would say it, for a look at the card
  Map<String, dynamic> get card => {
        ...pub,
        'uid': uid,
        'sid': sid,
        ...pubOf({for (final k in [if (w['name'] != null) 'name', if (w['thumb'] is String && pic.length < 90000) 'pic', 'nf', 'wear.frame', 'wear.seat', 'wear.wave', 'wear.badge', 'wear.plate', 'wear.bubble']) k: null}),
      };
}
