// The owner lends his ban power (owner 2 Jan: "I am not always there. Whoever I give this power to looks at the proof of a
// complaint and can ban / unban, block / unblock the ID").
// Who has it stands in the app settings (AppCfg 'lent': {account: {s: ID, p: [what was ticked]}}); the server takes those only with the owner's
// password, and every step asks for the newest list first, so a power that was taken back is gone at once.
// What they stop lies in restrict/<account>, the same place as the owner's own stops, so every app version obeys it. New
// beside it: 'by' (who), 'lv' (how big the post of that one is) and 'why', each for every stopped thing.
// A smaller power can do nothing to the same or a bigger one, and nobody but the owner opens what the owner closed.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart' show Guard;
import 'me.dart' show myRoles, roleTag, toast;
import 'notes.dart';
import 'owner.dart' show Owner, kStaffRoles;
import 'ownerplus.dart' show AppCfg, kRolePower;
import 'ownerpro.dart' show logMod;
import 'ownertools.dart' show kStopItems;
import 'savebtn.dart';
import 'state.dart';
import 'ui.dart';

const kSmallPower = 'A smaller power can not do anything to the same or a bigger power.';

int powerOf(Iterable roles) => roles.fold(0, (a, r) => (kRolePower['$r'] ?? 0) > a ? kRolePower['$r']! : a);

/// everything that can be closed (kStopItems) in short words
const kStopNames = {'ban': 'Ban the ID', 'voice': 'Mic', 'chat': 'Room chat', 'gifts': 'Gifts', 'pics': 'Pictures', 'pm': 'Private messages', 'posts': 'Posts', 'dp': 'DP', 'emoji': 'Emojis'};

/// every power the owner can lend, each ticked by itself (owner 2 Jan: "I click the ones I want and save, only those go to
/// them"). No tag ever brings one of these.
final kLent = <(String, String)>[
  ('ban', 'Ban / unban IDs'),
  for (final e in kStopNames.entries) if (e.key != 'ban') ('stop:${e.key}', 'Block / unblock ${e.value}'),
  ('leave', 'Approve leaving a team'), // the posts: only the server puts one on an ID (route /ban/approve, it checks the tick again)
  for (final r in kStaffRoles) ('ok:$r', 'Approve $r'),
];

class BanPower {
  static const cfg = 'lent';

  /// account -> (ID, what was ticked for it)
  static Map<String, (String, Set<String>)> holders(Object? m) => {
        if (m is Map)
          for (final e in m.entries)
            if (e.value is Map) '${e.key}': ('${(e.value as Map)['s']}', _each([for (final p in ((e.value as Map)['p'] as List?) ?? const []) '$p']))
      };

  /// Build 782 had one tick 'stop' for all the things together: whoever got it then keeps every one of them
  static Set<String> _each(List<String> p) => {...p, if (p.contains('stop')) ..._stops};
  static final _stops = [for (final k in kLent) if (k.$1.startsWith('stop:')) k.$1];

  static Map<String, (String, Set<String>)> get now => holders(AppCfg.c[cfg]);

  /// what the owner ticked for me; he himself has everything
  static Set<String> get mySet => Me.isOwner ? {for (final k in kLent) k.$1} : (Me.authUid.isEmpty ? const {} : now[Me.authUid]?.$2 ?? const {});
  static bool has(String p) => mySet.contains(p);

  /// which power a stop needs: the whole ID, or one thing of it
  static String need(String k) => k == 'ban' ? 'ban' : 'stop:$k';
  static bool get mine => has('ban') || _stops.any(has);

  /// may I say yes or no to something?
  static bool get approves => mySet.any((p) => p == 'leave' || p.startsWith('ok:'));

  /// '' = I may do [need] to this ID right now (asked from the server), else why not
  static Future<String> check(String need, String sid) async {
    if (Me.isOwner) return '';
    final h = await fresh();
    if (h == null) return 'no answer from the server - try again';
    if (!(h[Cloud.user?.uid]?.$2.contains(need) ?? false)) return 'the app owner did not give you this power';
    final x = await BanTarget.load(sid);
    if (x == null) return 'no user with ID $sid';
    return may(owner: false, my: myRoles(), me: Me.shownId, sid: sid, theirs: x.roles, theyHaveIt: h.containsKey(x.uid));
  }

  /// '' = [my] posts may stop or open [sid], else why not, in words for the screen.
  /// Without a bigger post the ban power alone still reaches ordinary users and hosts.
  static String may({required bool owner, required Iterable my, required String me, required String sid, required Iterable theirs, required bool theyHaveIt}) {
    if (sid == me) return 'This is your own ID';
    if (owner) return '';
    if (sid == '143') return 'This is the app owner. $kSmallPower';
    if (theyHaveIt) return 'The app owner gave this ID special powers - only the owner can stop it';
    final a = powerOf(my), b = powerOf(theirs);
    if (b > kRolePower['Host']! && b >= a) {
      final top = theirs.firstWhere((r) => kRolePower['$r'] == b);
      return 'This ID is $top. $kSmallPower';
    }
    return '';
  }

  static bool isOn(Map<String, dynamic> r, String k, [int? at]) {
    final v = r[k];
    return v is num && (v < 0 || v > (at ?? DateTime.now().millisecondsSinceEpoch));
  }

  static Object? _of(Map<String, dynamic> r, String what, String k) => r[what] is Map ? (r[what] as Map)[k] : null;
  static String by(Map<String, dynamic> r, String k) => '${_of(r, 'by', k) ?? ''}';
  static String why(Map<String, dynamic> r, String k) => '${_of(r, 'why', k) ?? ''}';

  /// '' = I may change what is stopped there now. A stop without a name on it is from the owner (only he could do it before)
  static String mayChange(Map<String, dynamic> r, String k, {required bool owner, required String me, required Iterable my, int? at}) {
    if (owner || !isOn(r, k, at)) return '';
    final b = by(r, k);
    if (b.isEmpty || b == '143') return 'The app owner did this - only the owner can change it';
    final lv = _of(r, 'lv', k);
    if (b != me && lv is num && lv > powerOf(my)) return 'ID $b with a bigger power did this. $kSmallPower';
    return '';
  }

  /// what is written for one stop; [until]: -1 = for ever, 0 = open again
  static Map<String, dynamic> entry(String k, int until, {required String me, required int lv, String why = '', String name = ''}) {
    final off = until == 0 ? FieldValue.delete() : null;
    return {
      k: off ?? until,
      'by': {k: off ?? me},
      'lv': {k: off ?? lv},
      'why': {k: until == 0 || why.isEmpty ? FieldValue.delete() : why},
      if (name.isNotEmpty) 'name': name,
    };
  }

  /// the newest settings, straight from the server. null = no answer
  static Future<Map<String, (String, Set<String>)>?> fresh() async {
    try {
      final r = await Guard.post('/ban/config', {}).timeout(const Duration(seconds: 15));
      if (r['ok'] != true || r['config'] is! Map) return null;
      AppCfg.c = Map<String, dynamic>.from(r['config'] as Map);
      return now;
    } catch (_) {
      return null;
    }
  }

  /// owner: exactly these powers and no other; none = taken back. null = done
  static Future<String?> give(String pass, String uid, String sid, String name, Set<String> p) async {
    if (uid.isEmpty) return 'this ID has no account';
    final had = now[uid]?.$2 ?? const <String>{};
    // 'stop' beside all of them together: a phone still on build 782 knows only that word
    final list = [for (final k in kLent) if (p.contains(k.$1)) k.$1, if (p.containsAll(_stops)) 'stop'];
    final e = await AppCfg.store(pass, (c) => {
          cfg: {
            for (final h in holders(c[cfg]).entries)
              if (h.key != uid && h.value.$1 != sid) h.key: {'s': h.value.$1, 'p': h.value.$2.toList()},
            if (list.isNotEmpty) uid: {'s': sid, 'p': list},
          }
        });
    if (e != null) return e;
    final words = [for (final k in kLent) if (p.contains(k.$1)) k.$2].join(', ');
    logMod(list.isEmpty ? 'took the special powers from' : 'gave special powers ($words) to', {'name': name, 'sid': sid, 'uid': uid});
    if (list.isNotEmpty || had.isNotEmpty) {
      unawaited(sendNote(Sec.posts, sid, name,
          list.isEmpty ? 'The app owner took your special powers back.' : '🛡️ The app owner gave you special powers: $words.\nOpen them: Settings > Powers. Look at the proof first.'));
    }
    Cloud.db.collection('ping').doc(sid).set({'at': FieldValue.serverTimestamp()}).catchError((_) {}); // their phone looks at once
    return null;
  }
}

/// one ID as the ban page sees it
class BanTarget {
  final String sid, uid, name, pic;
  final List<String> roles;
  Map<String, dynamic> stops;
  final bool byOwnerWithPhone; // the owner's ban of the ID and its phones (server)
  BanTarget(this.sid, this.uid, this.name, this.pic, this.roles, this.stops, {this.byOwnerWithPhone = false});

  static Future<BanTarget?> load(String sid) async {
    const net = GetOptions(source: Source.server);
    const t = Duration(seconds: 12);
    final got = await Future.wait([
      Cloud.db.collection('pub').doc(sid).get(net),
      Cloud.db.collection('ids').doc(sid).get(net),
      Cloud.db.collection('bans').doc(sid).get(net),
    ]).timeout(t);
    final p = got[0].data() ?? const <String, dynamic>{};
    final uid = '${got[1].data()?['uid'] ?? p['uid'] ?? ''}';
    if (uid.isEmpty) return null;
    final r = (await Cloud.db.collection('restrict').doc(uid).get(net).timeout(t)).data() ?? {};
    return BanTarget(sid, uid, '${p['name'] ?? ''}', '${p['pic'] ?? ''}', [for (final x in (p['roles'] as List?) ?? const []) '$x'], r,
        byOwnerWithPhone: got[2].data()?['on'] == true);
  }

  String get title => name.isEmpty ? 'ID $sid' : name;
}

const _times = [('1 hour', 60), ('1 day', 1440), ('3 days', 4320), ('1 week', 10080), ('1 month', 43200), ('Permanent', -1)];
const _reasons = ['Bad / dirty picture', 'Abuse / bad words', 'Fake ID / cheating', 'Spam', 'Someone under 18'];

String _till(Object? v) => v is! num ? '' : (v < 0 ? 'for ever' : 'until ${DateTime.fromMillisecondsSinceEpoch(v.toInt()).toString().substring(0, 16)}');

/// write an ID, see what is closed there, ban / unban the ID or block / unblock one thing of it
class BanPage extends StatefulWidget {
  final String sid;

  /// the complaint or report it is about (stays in the record)
  final String proof;

  /// for a picture or a test: what is shown without asking the server
  final BanTarget? show;
  const BanPage({super.key, this.sid = '', this.proof = '', this.show});
  @override
  State<BanPage> createState() => _BanPageState();
}

class _BanPageState extends State<BanPage> {
  late final idCtl = TextEditingController(text: widget.show?.sid ?? widget.sid);
  final whyCtl = TextEditingController();
  BanTarget? t;
  String what = kStopNames.keys.firstWhere((k) => BanPower.has(BanPower.need(k)), orElse: () => 'ban'), note = '';
  int mins = 1440;
  bool busy = false, bad = false;

  @override
  void initState() {
    super.initState();
    t = widget.show;
    if (t == null && widget.sid.isNotEmpty) _find();
  }

  @override
  void dispose() {
    idCtl.dispose();
    whyCtl.dispose();
    super.dispose();
  }

  void _say(String s, {bool no = false}) {
    if (!mounted) return;
    setState(() {
      note = s;
      bad = no;
      busy = false;
    });
  }

  Future<void> _find() async {
    final id = idCtl.text.trim();
    if (id.isEmpty || id.contains('/')) return;
    setState(() {
      busy = true;
      note = '';
      t = null;
    });
    try {
      final x = await BanTarget.load(id);
      if (!mounted || idCtl.text.trim() != id) return _say('');
      t = x;
      _say(x == null ? 'No user with ID $id' : '', no: x == null);
    } catch (_) {
      _say('No answer from the server - try again', no: true);
    }
  }

  String _no(BanTarget x) =>
      BanPower.may(owner: Me.isOwner, my: myRoles(), me: Me.shownId, sid: x.sid, theirs: x.roles, theyHaveIt: BanPower.now.containsKey(x.uid));

  Future<void> _do(String k, bool on) async {
    final x0 = t;
    if (x0 == null || busy) return;
    final why = whyCtl.text.trim();
    if (on && why.isEmpty) return _say('Write the reason first: what did this ID do?', no: true);
    final label = '${kStopItems.firstWhere((e) => e[0] == k)[1]}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text(on ? (k == 'ban' ? 'Ban ${x0.title}?' : '$label?') : (k == 'ban' ? 'Unban ${x0.title}?' : 'Allow again?')),
        content: Text('ID ${x0.sid}\n${on ? '${_times.firstWhere((e) => e.$2 == mins).$1}\nReason: $why' : label}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(on ? (k == 'ban' ? 'Ban' : 'Block') : (k == 'ban' ? 'Unban' : 'Unblock'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      busy = true;
      note = '';
    });
    try {
      // everything again from the server: my power, their posts, what is stopped there now
      final has = await BanPower.fresh(), x = await BanTarget.load(x0.sid);
      if (has == null) return _say('Not done: no answer from the server - try again', no: true);
      if (!Me.isOwner && !(has[Cloud.user?.uid]?.$2.contains(BanPower.need(k)) ?? false)) return _say('Not done: you do not have this power any more', no: true);
      if (x == null) return _say('Not done: no user with ID ${x0.sid}', no: true);
      t = x;
      var no = _no(x);
      if (no.isEmpty) no = BanPower.mayChange(x.stops, k, owner: Me.isOwner, me: Me.shownId, my: myRoles());
      if (no.isNotEmpty) return _say('Not done: $no', no: true);
      final until = !on ? 0 : (mins < 0 ? -1 : DateTime.now().millisecondsSinceEpoch + mins * 60000);
      await Cloud.db
          .collection('restrict')
          .doc(x.uid)
          .set(BanPower.entry(k, until, me: Me.shownId, lv: powerOf(myRoles()), why: why.length > 200 ? why.substring(0, 200) : why, name: x.name), SetOptions(merge: true))
          .timeout(const Duration(seconds: 12));
      final time = _times.firstWhere((e) => e.$2 == mins).$1;
      final did = on ? (k == 'ban' ? 'banned ($time: $why)' : '$label ($time: $why)') : (k == 'ban' ? 'unbanned' : 'allowed again: $label');
      logMod(did, {'name': x.name, 'sid': x.sid, 'uid': x.uid});
      if (!Me.isOwner) {
        unawaited(sendNote(Sec.complaints, '143', '',
            '${on ? '🚫 BAN' : '✅ UNBAN'} by ${Me.name} (ID ${Me.shownId})\n${x.title} (ID ${x.sid}): $did${widget.proof.isEmpty ? '' : '\nAbout: ${widget.proof}'}'));
      }
      x.stops = (await Cloud.db.collection('restrict').doc(x.uid).get().timeout(const Duration(seconds: 12))).data() ?? {};
      whyCtl.clear();
      _say(on ? 'Done: ${x.title} - $did' : 'Done: ${x.title} is open again. If their app still shows the lock, they close it and open it again.');
    } catch (_) {
      _say('No answer from the server - search the ID again to see what is set', no: true);
    }
  }

  Widget _head(String s) => Padding(padding: const EdgeInsets.fromLTRB(2, 18, 2, 8), child: Text(s, style: const TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1)));

  @override
  Widget build(BuildContext context) {
    final x = t, no = x == null ? '' : _no(x);
    final on = [if (x != null) for (final it in kStopItems) if (BanPower.isOn(x.stops, it[0] as String)) it];
    final isBanned = x != null && BanPower.isOn(x.stops, 'ban');
    return Scaffold(
      appBar: AppBar(title: const Text('Ban / unban IDs', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: idCtl,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: kText),
              onSubmitted: (_) => _find(),
              decoration: InputDecoration(hintText: 'User ID', filled: true, fillColor: kCard2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: busy ? null : _find, child: const Text('Search')),
        ]),
        if (widget.proof.isNotEmpty) ...[
          _head('THE COMPLAINT'),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(14)),
            child: Text(widget.proof, style: const TextStyle(color: kText)),
          ),
        ],
        if (busy) const Padding(padding: EdgeInsets.only(top: 14), child: LinearProgressIndicator()),
        if (note.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: (bad ? const Color(0xFFFF6B6B) : const Color(0xFF4CD964)).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
            child: Text(note, style: TextStyle(color: bad ? const Color(0xFFFF8A8A) : const Color(0xFF4CD964), fontWeight: FontWeight.w800)),
          ),
        if (x != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(16), border: Border.all(color: isBanned ? const Color(0xFFFF6B6B) : Colors.white24)),
            child: Row(children: [
              Avatar(x.title, pic: x.pic, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kText, fontSize: 17, fontWeight: FontWeight.w900)),
                  Text('ID ${x.sid}', style: const TextStyle(color: kSub)),
                  if (x.roles.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 5, runSpacing: 4, children: [for (final r in x.roles.take(3)) roleTag(r)])),
                ]),
              ),
              Text(isBanned ? 'BANNED' : 'OPEN', style: TextStyle(color: isBanned ? const Color(0xFFFF6B6B) : const Color(0xFF4CD964), fontWeight: FontWeight.w900)),
            ]),
          ),
          if (x.byOwnerWithPhone)
            const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('The app owner banned this ID together with its phone. Only the owner can open that.', style: TextStyle(color: Color(0xFFFFB066), fontWeight: FontWeight.w700))),
          if (on.isNotEmpty) ...[
            _head('CLOSED NOW'),
            for (final it in on)
              Builder(builder: (_) {
                final k = it[0] as String, who = BanPower.by(x.stops, k), why = BanPower.why(x.stops, k);
                final cant = no.isNotEmpty
                    ? no
                    : !BanPower.has(BanPower.need(k))
                        ? 'The app owner did not give you this power'
                        : BanPower.mayChange(x.stops, k, owner: Me.isOwner, me: Me.shownId, my: myRoles());
                return Card(
                  color: kCard2,
                  child: ListTile(
                    leading: Icon(it[2] as IconData, color: const Color(0xFFFF6B6B)),
                    title: Text(k == 'ban' ? 'ID banned' : '${it[1]}', style: const TextStyle(color: kText, fontWeight: FontWeight.w800)),
                    subtitle: Text('${_till(x.stops[k])}\nBy: ${who.isEmpty || who == '143' ? 'the app owner' : 'ID $who'}${why.isEmpty ? '' : '\nReason: $why'}', style: const TextStyle(color: kSub, fontSize: 12.5)),
                    trailing: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: cant.isEmpty ? const Color(0xFF1F8A5B) : Colors.white12),
                      onPressed: busy ? null : () => cant.isEmpty ? _do(k, false) : _say(cant, no: true),
                      child: Text(k == 'ban' ? 'Unban' : 'Unblock', style: const TextStyle(color: Colors.white)),
                    ),
                  ),
                );
              }),
          ],
          if (no.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: const Color(0x22FF6B6B), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFF6B6B))),
              child: Row(children: [
                const Icon(Icons.lock_rounded, color: Color(0xFFFF8A8A)),
                const SizedBox(width: 10),
                Expanded(child: Text(no, style: const TextStyle(color: Color(0xFFFF8A8A), fontWeight: FontWeight.w800))),
              ]),
            )
          else ...[
            _head('WHAT'),
            Wrap(spacing: 8, runSpacing: 2, children: [
              for (final it in kStopItems)
                if (BanPower.has(BanPower.need(it[0] as String)))
                  ChoiceChip(
                    label: Text(kStopNames[it[0]] ?? '${it[1]}'),
                    selected: what == it[0],
                    onSelected: (_) => setState(() => what = it[0] as String)),
            ]),
            _head('HOW LONG'),
            Wrap(spacing: 8, runSpacing: 2, children: [for (final (s, m) in _times) ChoiceChip(label: Text(s), selected: mins == m, onSelected: (_) => setState(() => mins = m))]),
            _head('REASON (THE PERSON SEES IT)'),
            Wrap(spacing: 8, runSpacing: 2, children: [for (final r in _reasons) ActionChip(label: Text(r), onPressed: () => setState(() => whyCtl.text = r))]),
            const SizedBox(height: 6),
            TextField(
              controller: whyCtl,
              maxLength: 200,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(color: kText),
              decoration: InputDecoration(hintText: 'What did this ID do?', filled: true, fillColor: kCard2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
            ),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C)),
                onPressed: busy
                    ? null
                    : () {
                        final cant = BanPower.mayChange(x.stops, what, owner: Me.isOwner, me: Me.shownId, my: myRoles());
                        cant.isEmpty ? _do(what, true) : _say(cant, no: true);
                      },
                icon: const Icon(Icons.block_rounded, color: Colors.white),
                label: Text(what == 'ban' ? 'BAN THIS ID' : 'BLOCK THIS', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
              ),
            ),
          ],
        ],
        if (x == null && !busy) const BannedNow(),
      ]),
    );
  }
}

/// every ID that is banned right now, so an unban needs no number
class BannedNow extends StatefulWidget {
  const BannedNow({super.key});
  @override
  State<BannedNow> createState() => _BannedNowState();
}

class _BannedNowState extends State<BannedNow> {
  List<(String, Map<String, dynamic>)>? rows; // account, what is stopped
  String err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (Cloud.user == null) return;
    try {
      final c = Cloud.db.collection('restrict');
      final q = await Future.wait([
        c.where('ban', isLessThan: 0).limit(60).get(),
        c.where('ban', isGreaterThan: DateTime.now().millisecondsSinceEpoch).limit(60).get(),
      ]).timeout(const Duration(seconds: 15));
      rows = [for (final s in q) for (final d in s.docs) (d.id, d.data())];
    } catch (_) {
      err = 'The list did not load - open the page again';
    }
    if (mounted) setState(() {});
  }

  Future<void> _open(String uid) async {
    try {
      final q = await Cloud.db.collection('pub').where('uid', isEqualTo: uid).limit(1).get().timeout(const Duration(seconds: 12));
      if (!mounted) return;
      if (q.docs.isEmpty) return toast(context, 'This ID has no public card - write its number above');
      await Navigator.push(context, MaterialPageRoute(builder: (_) => BanPage(sid: q.docs.first.id)));
      _load();
    } catch (_) {
      if (mounted) toast(context, 'No answer from the server - try again');
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(padding: EdgeInsets.fromLTRB(2, 18, 2, 8), child: Text('BANNED NOW', style: TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1))),
        if (err.isNotEmpty) Text(err, style: const TextStyle(color: kSub)),
        if (rows?.isEmpty ?? false) const Text('Nobody', style: TextStyle(color: kSub)),
        for (final (uid, r) in rows ?? const <(String, Map<String, dynamic>)>[])
          Card(
            color: kCard2,
            child: ListTile(
              leading: const Icon(Icons.no_accounts_rounded, color: Color(0xFFFF6B6B)),
              title: Text('${r['name'] ?? ''}'.isEmpty ? uid : '${r['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kText, fontWeight: FontWeight.w800)),
              subtitle: Text('${_till(r['ban'])}${BanPower.why(r, 'ban').isEmpty ? '' : ' - ${BanPower.why(r, 'ban')}'}', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right_rounded, color: kSub),
              onTap: () => _open(uid),
            ),
          ),
      ]);
}

// ------------------------------------------------------------------ the owner gives them

/// one person: a tick for every single power, one Save
class LentPowers extends StatefulWidget {
  final String sid;
  final Future<String> Function() pass;

  /// known already: no question to the server
  final String uid, name;
  const LentPowers({super.key, required this.sid, required this.pass, this.uid = '', this.name = ''});
  @override
  State<LentPowers> createState() => _LentPowersState();
}

class _LentPowersState extends State<LentPowers> {
  late String uid = widget.uid, name = widget.name;
  String err = '';
  bool ready = false;

  @override
  void initState() {
    super.initState();
    ready = uid.isNotEmpty;
    if (!ready) _load();
  }

  Future<void> _load() async {
    try {
      final x = await BanTarget.load(widget.sid);
      if (await BanPower.fresh() == null) throw 'no answer';
      if (x == null) {
        err = 'No user with ID ${widget.sid}';
      } else {
        uid = x.uid;
        name = x.name;
        ready = true;
      }
    } catch (_) {
      err = 'Special powers: no answer from the server';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    Widget ticks(String title, Iterable<(String, String)> l, List<String> v, ValueChanged<List<String>> set) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 10, bottom: 2), child: Text(title, style: const TextStyle(color: kGold, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1))),
          Wrap(spacing: 8, children: [
            for (final k in l)
              FilterChip(
                  label: Text(k.$1.startsWith('stop:') ? kStopNames[k.$1.substring(5)]! : k.$2),
                  selected: v.contains(k.$1),
                  onSelected: (on) => set([for (final x in kLent) if (x.$1 == k.$1 ? on : v.contains(x.$1)) x.$1])),
          ]),
        ]);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFB71C1C))),
      child: !ready
          ? Text(err.isEmpty ? 'Special powers: loading...' : err, style: const TextStyle(color: kSub))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.gavel_rounded, color: Color(0xFFFF6B6B)),
                const SizedBox(width: 8),
                Expanded(child: Text('${name.isEmpty ? 'ID' : name}  -  ${widget.sid}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kText, fontWeight: FontWeight.w900, fontSize: 16))),
              ]),
              const Text('Special powers: only what you tick goes to this ID. No tag brings them.', style: TextStyle(color: kSub, fontSize: 12)),
              Setting<List<String>>(
                value: [for (final k in kLent) if (BanPower.now[uid]?.$2.contains(k.$1) ?? false) k.$1],
                save: (v) async {
                  final e = await BanPower.give(await widget.pass(), uid, widget.sid, name, v.toSet());
                  if (e == null && mounted) setState(() {});
                  return e;
                },
                builder: (_, v, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ticks('THE WHOLE ID', kLent.where((k) => k.$1 == 'ban'), v, set),
                  ticks('MAY BLOCK / UNBLOCK', kLent.where((k) => k.$1.startsWith('stop:')), v, set),
                  const Text('One by one they work only with an app newer than build 782 on that person\'s phone. All 8 together work on 782 too.', style: TextStyle(color: kSub, fontSize: 11.5)),
                  ticks('MAY APPROVE (SAY YES OR NO TO REQUESTS)', kLent.where((k) => k.$1.startsWith('ok:')), v, set),
                  ticks('TEAMS', kLent.where((k) => k.$1 == 'leave'), v, set),
                ]),
              ),
            ]),
    );
  }
}

/// owner: who has special powers; write an ID to give them to one more
class LentPowersPage extends StatefulWidget {
  const LentPowersPage({super.key});
  @override
  State<LentPowersPage> createState() => _LentPowersPageState();

  static Future<String> pass() async => Owner.pass.isNotEmpty ? Owner.pass : ((await SharedPreferences.getInstance()).getString('banPass') ?? '');
}

class _LentPowersPageState extends State<LentPowersPage> {
  final ctl = TextEditingController();
  String id = '', err = '';
  Map<String, String> first = {}; // who had some when the page opened: a card stays after "none", so they can be ticked again
  Map<String, String> names = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final m = await BanPower.fresh();
    if (m == null) {
      err = 'No answer from the server - open the page again';
    } else {
      first = {for (final e in m.entries) e.key: e.value.$1};
      for (final e in first.entries) {
        try {
          names[e.key] = '${(await Cloud.db.collection('pub').doc(e.value).get().timeout(const Duration(seconds: 8))).data()?['name'] ?? ''}';
        } catch (_) {}
      }
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Special powers')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          const Text('They find them in Settings > Powers. They can do nothing to you, to the same or a bigger post, or to what you closed yourself. You get a message about everything they do.',
              style: TextStyle(color: kSub)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: ctl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: kText),
                decoration: InputDecoration(hintText: 'ID to give them to', filled: true, fillColor: kCard2, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => setState(() => id = ctl.text.trim().contains('/') ? '' : ctl.text.trim()), child: const Text('Open')),
          ]),
          if (id.isNotEmpty) LentPowers(key: ValueKey('new$id'), sid: id, pass: LentPowersPage.pass),
          const Padding(padding: EdgeInsets.only(top: 20), child: Text('HAVE SOME NOW', style: TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1))),
          if (loading) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
          if (err.isNotEmpty) Text(err, style: const TextStyle(color: Color(0xFFFF6B6B))),
          if (!loading && err.isEmpty && first.isEmpty) const Padding(padding: EdgeInsets.only(top: 8), child: Text('Only you', style: TextStyle(color: kSub))),
          for (final e in first.entries)
            if (e.value != id) LentPowers(key: ValueKey(e.key), sid: e.value, uid: e.key, name: names[e.key] ?? '', pass: LentPowersPage.pass),
        ]),
      );
}
