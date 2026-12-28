// Team shares (owner 27 Dec): every post gets its own part by itself, counted from the hosts under it. For each host who
// completed a target (gifts AND mic time) the nearest person above with that post gets: Agency / Agent 3%, BD 3%, Super BD 2%,
// Manager 2%, Super Manager 2%, CEO 2% (of what the coins are worth; the host's 28% stays untouched). Agencies by the week,
// all others by the month (a week belongs to the month of its Sunday). Everybody sees his own part, the owner sees all.
// The owner can take salary dollars off anybody who cheats: always with a reason, a receipt and a message, and he can give
// them back. teamsharebill/<id>_<period> = Paid mark, salaryoff/<x> = taken off.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'dm.dart' show sendPmTo;
import 'ledger.dart' show Ledger;
import 'me.dart' show toast;
import 'posts.dart' show Posts;
import 'salary.dart' show dayKey, pkNow;
import 'salarypanel.dart' show PersonWeek, SalaryCfg, SalaryData, mondayOf, usdtOf;
import 'state.dart';
import 'ui.dart';

const kTeamShare = {'CEO': 2, 'Super Manager': 2, 'Manager': 2, 'Super BD': 2, 'BD': 3, 'Agency': 3, 'Agent': 3};

/// the one post somebody is paid for: the highest. '' = no share (Co-Owner, Super Admin, Super Agency ... are paid separately)
String shareTitle(List<String> roles) {
  if (roles.contains('CEO')) return 'CEO';
  if (roles.contains('Co-Owner') || roles.contains('Super Admin')) return '';
  for (final t in const ['Super Manager', 'Manager', 'Super BD', 'BD']) {
    if (roles.contains(t)) return t;
  }
  if (roles.contains('Super Agency')) return '';
  return roles.contains('Agency') ? 'Agency' : (roles.contains('Agent') ? 'Agent' : '');
}

/// whoever runs an agency himself gets the agency part for its hosts, whatever higher post he has (owner 27 Dec)
bool runsAgency(List<String> roles) => roles.any(const {'Agency', 'Agent', 'Super Agency'}.contains);

/// somebody who can have a part at all
bool hasShare(List<String> roles) => shareTitle(roles).isNotEmpty || runsAgency(roles);

bool _weekly(String title) => title == 'Agency' || title == 'Agent';

/// one period of a post: this one (0) or the one before (1). [weeks] = how many weeks back they are
class SharePeriod {
  final String key, label;
  final List<int> weeks;
  const SharePeriod(this.key, this.label, this.weeks);

  static SharePeriod of(String title, int back) {
    final now = pkNow();
    String dm(DateTime d) => '${d.day}/${d.month}';
    if (_weekly(title)) {
      final m = mondayOf(now, back);
      return SharePeriod('w${dayKey(m)}', '${dm(m)} - ${dm(DateTime(m.year, m.month, m.day + 6))}', [back]);
    }
    final want = DateTime(now.year, now.month - back);
    return SharePeriod('m${want.year}${want.month.toString().padLeft(2, '0')}', '${want.month}/${want.year}', [
      for (var b = 0; b < 11; b++)
        if (_sunday(b).year == want.year && _sunday(b).month == want.month) b
    ]);
  }

  static DateTime _sunday(int back) {
    final m = mondayOf(pkNow(), back);
    return DateTime(m.year, m.month, m.day + 6);
  }
}

/// what one person gets: from which host how much (rupees)
class Share {
  final PersonWeek who;
  final String title;
  final Map<String, double> from = {};
  Share(this.who, this.title);
  double get full => from.values.fold(0, (a, b) => a + b);
  double left(String key) {
    final v = full - (who.off[key] ?? 0);
    return v < 0 ? 0 : v;
  }
}

class TeamShares {
  final Map<String, Set<String>> _up = {}, _down = {};
  final Map<String, PersonWeek> people = {};

  /// who stands above whom, for the whole app
  Future<void> _links() async {
    final db = Cloud.db;
    final r = await Future.wait([db.collection('teams').limit(1500).get(), db.collection('teamapp').limit(1500).get()]).timeout(const Duration(seconds: 25));
    final gone = <String>{};
    for (final d in r[1].docs) {
      for (final e in ((d.data()['gone'] as Map?) ?? const {}).entries) {
        if (e.value == true) gone.add('${d.id}>${e.key}');
      }
    }
    void add(String up, String id) {
      if (up == '143' || id == '143' || up == id || id.isEmpty || gone.contains('$up>$id')) return;
      (_up[id] ??= {}).add(up);
      (_down[up] ??= {}).add(id);
    }

    for (final d in r[0].docs) {
      for (final x in (d.data()['ids'] as List?) ?? const []) {
        add(d.id, '$x');
      }
    }
    for (final d in r[1].docs) {
      for (final e in ((d.data()['ids'] as Map?) ?? const {}).entries) {
        if (e.value != null) add(d.id, '${e.key}');
      }
    }
  }

  static Set<String> _walk(Map<String, Set<String>> m, Iterable<String> start) {
    final seen = <String>{};
    var step = start.toList();
    while (step.isNotEmpty) {
      final next = <String>[];
      for (final i in step) {
        for (final x in m[i] ?? const <String>{}) {
          if (seen.add(x)) next.add(x);
        }
      }
      step = next;
    }
    return seen;
  }

  /// [only] = one person ('' = everybody, for the owner)
  static Future<TeamShares> load({String only = '', Map<String, String>? roles}) async {
    final t = TeamShares();
    await SalaryCfg.pull();
    await t._links();
    final ids = <String>{};
    if (only.isEmpty) {
      ids.addAll({...t._up.keys, ...t._down.keys, ...?roles?.keys});
    } else {
      final below = _walk(t._down, [only]);
      ids.addAll({only, ...below, ..._walk(t._up, below)});
    }
    ids.remove('143');
    for (final p in await SalaryData.of(ids.toList(), roles: roles)) {
      t.people[p.id] = p;
    }
    return t;
  }

  static String _as(String title) => title == 'Agent' ? 'Agency' : title;

  /// the nearest person above this host with that post
  String _nearest(String host, String title) {
    final seen = {host};
    var step = [host];
    while (step.isNotEmpty) {
      final next = <String>{for (final i in step) ...?_up[i]}.where((x) => !seen.contains(x)).toList()..sort();
      for (final x in next) {
        final r = people[x]?.roles ?? const <String>[];
        if (title == 'Agency' ? runsAgency(r) : shareTitle(r) == title) return x;
      }
      seen.addAll(next);
      step = next;
    }
    return '';
  }

  /// everybody's part: the agency part for the hosts of the own agency (and the own target), and the part of the ONE highest post for the whole
  /// line - nothing for the posts in between. The own host salary comes on top of it (Salary & target).
  /// [back]: 0 = running week / month, 1 = the one before
  List<Share> list(int back) {
    final out = <String, Share>{
      for (final p in people.values)
        if (shareTitle(p.roles).isNotEmpty) '${p.id} ${_as(shareTitle(p.roles))}': Share(p, _as(shareTitle(p.roles)))
    };
    final when = {for (final t in kTeamShare.keys) t: SharePeriod.of(t, back).weeks};
    for (final h in people.values.where((p) => p.host)) {
      for (final e in kTeamShare.entries) {
        if (e.key == 'Agent') continue; // an agent is an agency here
        final rs = when[e.key]!.fold<double>(0, (a, b) => a + h.rupees(b));
        if (rs <= 0) continue;
        // who runs an agency and sits on hosting himself gets the agency part for his own target too (owner 27 Dec: 200 + 21)
        final to = e.key == 'Agency' && runsAgency(h.roles) ? h : people[_nearest(h.id, e.key)];
        if (to == null) continue;
        final s = out['${to.id} ${e.key}'] ??= Share(to, e.key);
        s.from[h.id] = (s.from[h.id] ?? 0) + rs * e.value / 28;
      }
    }
    return out.values.toList()..sort((a, b) => b.full.compareTo(a.full));
  }
}

const _green = Color(0xFF3DDC97);
String _money(double rs) => '${usdtOf(rs)}  (Rs ${rs.round()})';
DocumentReference<Map<String, dynamic>> _bill(String id, String key) => Cloud.db.collection('teamsharebill').doc('${id}_$key');

Widget _box(Widget w) => Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0x55FFD45E))),
      child: w,
    );

/// on the page 'Salary & target': my own part of the team, by itself
class TeamShareCard extends StatefulWidget {
  final String id;
  final int back;
  const TeamShareCard({super.key, required this.id, required this.back});
  @override
  State<TeamShareCard> createState() => _TeamShareCardState();
}

class _TeamShareCardState extends State<TeamShareCard> {
  TeamShares? t;
  String err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final x = await TeamShares.load(only: widget.id);
      if (mounted) setState(() => t = x);
    } catch (_) {
      if (mounted) setState(() => err = 'Team part not loaded - open this page again');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (err.isNotEmpty) return _box(Text(err, style: const TextStyle(color: kSub)));
    if (t == null) return const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator()));
    final mine = t!.list(widget.back).where((s) => s.who.id == widget.id).toList();
    return Column(children: [for (final s in mine) _part(s)]);
  }

  Widget _part(Share s) {
    final per = SharePeriod.of(s.title, widget.back);
    final rows = s.from.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      key: ValueKey('${s.title}${per.key}'),
      stream: _bill(widget.id, per.key).snapshots(),
      builder: (_, b) {
        final bill = b.data?.data();
        final paid = bill?['paid'] == true;
        final rs = paid ? ((bill?['rs'] as num?) ?? 0).toDouble() : s.left(per.key);
        return _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('My part as ${s.title}: ${kTeamShare[s.title]}%', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          Text('${_weekly(s.title) ? 'Week' : 'Month'} ${per.label}', style: const TextStyle(color: kSub, fontSize: 12)),
          const SizedBox(height: 10),
          Text(_money(rs), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: _green)),
          Text(paid ? 'Paid: ${bill?['method'] ?? ''}' : (widget.back == 0 ? 'So far' : 'Waiting for payment'), style: TextStyle(color: paid ? _green : kGold, fontWeight: FontWeight.w800)),
          if (rows.isNotEmpty) const Divider(height: 22, color: Colors.white12),
          for (final e in rows.take(50))
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(children: [
                Expanded(child: Text('${t!.people[e.key]?.name ?? ''}  ID ${e.key}', maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text(usdtOf(e.value), style: const TextStyle(color: _green, fontWeight: FontWeight.w800)),
              ]),
            ),
          const SizedBox(height: 6),
          const Text('Counted from hosts who completed a target and the mic time.', style: TextStyle(color: kSub, fontSize: 12)),
        ]));
      },
    );
  }
}

/// what the owner took off this ID, with the reason: the person sees it too
class TakenOffNote extends StatelessWidget {
  final String id;
  const TakenOffNote({super.key, required this.id});
  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: Cloud.db.collection('salaryoff').where('id', isEqualTo: id).snapshots(),
        builder: (context, s) {
          final l = [for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) if (d.data()['back'] != true) d];
          if (l.isEmpty) return const SizedBox();
          return _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Taken off by the owner', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.redAccent)),
            for (final d in l)
              Row(children: [
                Expanded(child: Text('${_money(((d.data()['rs'] as num?) ?? 0).toDouble())}\n${d.data()['label']}: ${d.data()['why']}', style: const TextStyle(fontSize: 13))),
                if (Me.isOwner) TextButton(onPressed: () => giveBack(context, d), child: const Text('Give back')),
              ]),
          ]));
        },
      );
}

Future<void> giveBack(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> d) async {
  if (!Me.isOwner) return;
  final m = d.data(), rs = ((m['rs'] as num?) ?? 0).toDouble();
  try {
    await d.reference.set({'back': true, 'backAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
    final no = Ledger.log('Salary', '${_money(rs)} given back to ${m['name']} (ID ${m['id']}), ${m['label']}', who: ['${m['id']}']);
    sendPmTo('${m['id']}', '${m['name']}', '', 'text', '✅ ${_money(rs)} of your salary was given back (${m['label']}).\nReceipt: $no');
    if (context.mounted) toast(context, 'Given back - open the page again to see the new sum');
  } catch (_) {
    if (context.mounted) toast(context, 'Not saved - try again');
  }
}

/// owner: take salary dollars off anybody (cheating). Only what is not paid yet
class TakeOffPage extends StatefulWidget {
  final String id;
  const TakeOffPage({super.key, this.id = ''});
  @override
  State<TakeOffPage> createState() => _TakeOffPageState();
}

class _TakeOffPageState extends State<TakeOffPage> {
  late final idC = TextEditingController(text: widget.id);
  bool busy = false;
  String err = '', id = '';
  PersonWeek? p;
  List<(String, String, double)> open = []; // key, text, rupees that can be taken

  @override
  void initState() {
    super.initState();
    if (widget.id.isNotEmpty) _load();
  }

  @override
  void dispose() {
    idC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final want = idC.text.trim();
    if (want.isEmpty || want == '143') return;
    setState(() {
      busy = true;
      err = '';
      p = null;
      open = [];
    });
    try {
      final t = await TeamShares.load(only: want);
      final me = t.people[want];
      if (me == null || me.uid.isEmpty) throw 'No such ID';
      final db = Cloud.db;
      final a = await db.collection('salarybill').where('id', isEqualTo: want).get().timeout(const Duration(seconds: 12));
      final b = await db.collection('teamsharebill').where('id', isEqualTo: want).get().timeout(const Duration(seconds: 12));
      final done = {
        for (final d in a.docs) if (d.data()['paid'] == true) '${d.data()['week']}',
        for (final d in b.docs) if (d.data()['paid'] == true) '${d.data()['key']}',
      };
      final l = <(String, String, double)>[];
      for (var w = 0; w <= 8; w++) {
        final m = mondayOf(pkNow(), w), k = dayKey(m);
        if (me.rupees(w) > 0 && !done.contains(k)) l.add((k, 'Host salary, week from ${m.day}/${m.month}', me.rupees(w)));
      }
      for (var w = 0; w <= 1; w++) {
        for (final s in t.list(w).where((s) => s.who.id == want)) {
          final per = SharePeriod.of(s.title, w);
          if (s.left(per.key) > 0 && !done.contains(per.key)) l.add((per.key, 'Part as ${s.title}, ${per.label}', s.left(per.key)));
        }
      }
      p = me;
      id = want;
      open = l;
    } catch (e) {
      err = e is String ? e : 'No answer from the server - try again';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _take((String, String, double) x) async {
    final usd = TextEditingController(text: (x.$3 / SalaryCfg.rate).toStringAsFixed(2)), why = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text('Take dollars off ${p!.name} (ID $id)'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${x.$2}: ${_money(x.$3)}'),
          TextField(controller: usd, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'How many dollars')),
          TextField(controller: why, maxLength: 120, decoration: const InputDecoration(labelText: 'Why (the person sees this)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Take off')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    var rs = (double.tryParse(usd.text.trim()) ?? 0) * SalaryCfg.rate;
    if (rs > x.$3) rs = x.$3;
    final text = why.text.trim();
    if (rs <= 0) return toast(context, 'Write how many dollars');
    if (text.isEmpty) return toast(context, 'Write the reason');
    try {
      await Cloud.db.collection('salaryoff').add({
        'id': id, 'name': p!.name, 'key': x.$1, 'label': x.$2, 'rs': rs, 'why': text, 'at': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 12));
      final no = Ledger.log('Salary', '${_money(rs)} taken off ${p!.name} (ID $id), ${x.$2}. Reason: $text', who: [id]);
      sendPmTo(id, p!.name, '', 'text', '⚠️ ${_money(rs)} was taken off your salary.\n${x.$2}\nReason: $text\nReceipt: $no');
      if (mounted) toast(context, 'Taken off. Receipt $no');
      await _load();
    } catch (_) {
      if (mounted) toast(context, 'Not saved - try again');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Take dollars off')),
        body: !Me.isOwner
            ? const Center(child: Text('Only for the owner'))
            : ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
                _box(Row(children: [
                  Expanded(child: TextField(controller: idC, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'ID of the person'))),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: busy ? null : _load, child: const Text('Show')),
                ])),
                if (busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(err, style: const TextStyle(color: kGold))),
                if (p != null) ...[
                  Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text('${p!.name}  ID $id', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900))),
                  if (open.isEmpty) _box(const Text('No unpaid dollars on this ID', style: TextStyle(color: kSub))),
                  for (final x in open)
                    _box(Row(children: [
                      Expanded(child: Text('${x.$2}\n${_money(x.$3)}', style: const TextStyle(fontWeight: FontWeight.w800))),
                      FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.redAccent), onPressed: () => _take(x), child: const Text('Take off')),
                    ])),
                  TakenOffNote(id: id),
                ],
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Only dollars that are not paid yet. Money that somebody already has in his hands can not come back through the app.', style: TextStyle(color: kSub, fontSize: 12))),
              ]),
      );
}

/// owner: every post with its part, for the week (agencies) or the month (all others)
class TeamSharesPage extends StatefulWidget {
  const TeamSharesPage({super.key});
  @override
  State<TeamSharesPage> createState() => _TeamSharesPageState();
}

class _TeamSharesPageState extends State<TeamSharesPage> {
  int back = 1;
  TeamShares? t;
  String err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await Posts.staff();
      if (s == null) throw 'Open the Owner Panel once and check your password';
      final x = await TeamShares.load(roles: {for (final e in s.entries) if (e.key != '143') e.key: e.value.join(', ')});
      if (mounted) {
        setState(() {
          t = x;
          err = '';
        });
      }
    } catch (e) {
      if (mounted) setState(() => err = e is String ? e : 'Not loaded - pull down to try again');
    }
  }

  Future<void> _pay(Share s, SharePeriod per, double rs) async {
    final how = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(14), child: Text('${_money(rs)} paid to ID ${s.who.id} - how?', style: const TextStyle(fontWeight: FontWeight.w900))),
          for (final m in const ['JazzCash', 'Easypaisa', 'Bank', 'USDT', 'PayPal', 'Coins', 'Not paid (take the mark off)']) ListTile(title: Text(m), onTap: () => Navigator.pop(c, m)),
        ]),
      ),
    );
    if (how == null) return;
    final paid = !how.startsWith('Not paid');
    try {
      await _bill(s.who.id, per.key).set({
        'id': s.who.id, 'name': s.who.name, 'post': s.title, 'key': per.key, 'rs': rs, 'method': paid ? how : '', 'paid': paid, 'at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      final no = Ledger.log('Salary', '${paid ? 'PAID by $how' : 'Paid mark taken off'}: ${_money(rs)}, ${s.who.name} (ID ${s.who.id}), ${s.title}, ${per.label}', who: [s.who.id]);
      if (paid) sendPmTo(s.who.id, s.who.name, '', 'text', '✅ Your part as ${s.title} was paid: ${_money(rs)} by $how\n${per.label}\nReceipt: $no');
    } catch (_) {
      if (mounted) toast(context, 'Not saved - try again');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = t?.list(back) ?? const <Share>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Parts of every post')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('teamsharebill').orderBy('at', descending: true).limit(500).snapshots(),
          builder: (_, q) {
            final bills = {for (final d in q.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) if (d.data()['paid'] == true) d.id: d.data()};
            Map<String, dynamic>? bill(Share s) => bills['${s.who.id}_${SharePeriod.of(s.title, back).key}'];
            double due(Share s) => s.left(SharePeriod.of(s.title, back).key);
            final sum = l.where((s) => bill(s) == null).fold<double>(0, (a, s) => a + due(s));
            return ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
              Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                for (final e in const {1: 'Last week / month', 0: 'Running now'}.entries)
                  ChoiceChip(label: Text(e.value), selected: back == e.key, onSelected: (_) => setState(() => back = e.key)),
              ]),
              const SizedBox(height: 10),
              _box(Text('Still to pay: ${_money(sum)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: kGold))),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(err, style: const TextStyle(color: kGold))),
              if (t == null && err.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
              for (final title in kTeamShare.keys) ...[
                if (l.any((s) => s.title == title))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text('$title  ${kTeamShare[title]}%  ·  ${SharePeriod.of(title, back).label}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)),
                  ),
                for (final s in l.where((s) => s.title == title))
                  _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${s.who.name}  ID ${s.who.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900))),
                      Text(usdtOf(bill(s) == null ? due(s) : ((bill(s)!['rs'] as num?) ?? 0)), style: const TextStyle(color: _green, fontWeight: FontWeight.w900)),
                    ]),
                    Text('${s.from.length} with a completed target', style: const TextStyle(color: kSub, fontSize: 12)),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (bill(s) != null) Expanded(child: Text('Paid: ${bill(s)!['method']}', style: const TextStyle(color: _green, fontWeight: FontWeight.w800))),
                      TextButton(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TakeOffPage(id: s.who.id))).then((_) => _load()),
                          child: const Text('Take off', style: TextStyle(color: Colors.redAccent))),
                      if (back > 0 && (due(s) > 0 || bill(s) != null))
                        FilledButton(onPressed: () => _pay(s, SharePeriod.of(s.title, back), due(s)), child: Text(bill(s) == null ? 'Mark paid' : 'Change')),
                    ]),
                  ])),
              ],
            ]);
          },
        ),
      ),
    );
  }
}
