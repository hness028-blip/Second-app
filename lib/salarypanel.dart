// Salary & target (owner 23 Dec, like the "Salary bill" / "BD center" he showed): everybody sees their OWN target and how
// much is left. Host: gifts + mic hours of the week; agent / BD / manager: also every host of the team; reseller: stock and
// sold; owner: everyone in one list and the Paid mark. Only Second for now (Mehfil pays by the day, lib/salary.dart).
// earn/<uid>.dd.<yyyymmdd> = gifts got that day, mictime/<uid>.d.<yyyymmdd> = seconds on a mic, teams/<id>.ids = my team,
// salarybill/<id>_<monday> = the owner's Paid mark.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'posts.dart' show LeaveList, PostRequestsPage, Posts, letGo;
import 'staffpage.dart' show StaffPowersPage;
import 'salarysend.dart' show SalarySendPage, SellerOwedPage;
import 'notes.dart';
import 'ledger.dart' show Ledger;
import 'cloud.dart';
import 'fx.dart' show ShinyLevelBar;
import 'guard.dart' show Guard;
import 'me.dart' show fmt, toast;
import 'owner.dart' show MyTeamPage, Owner, kChain;
import 'ownerplus.dart' show ResellerPage, can;
import 'salary.dart' show SalaryRequestsPage, dayKey, hm, pkNow;
import 'teamshare.dart' show TakeOffPage, TakenOffNote, TeamShareCard, TeamSharesPage, hasShare;
import 'state.dart';
import 'ui.dart';

/// week's gifts -> salary in Rs at Rs 285 = US$1 (28% of what the coins are worth). His table.
const kWeekTargets = [
  [20000, 1150], [50000, 2850], [100000, 5700], [200000, 11400], [500000, 28500],
  [1000000, 57000], [2000000, 114000], [5000000, 285000], [10000000, 570000], [20000000, 1140000],
];

/// salarycfg/now, the owner changes it on his own page (pencil): rupees for US$1 and hours on a mic in the whole week
/// (owner 23 Dec: Rs 285, 4 hours a week)
class SalaryCfg {
  static double rate = 285, hours = 4;
  static Future<void> pull() async {
    try {
      final d = (await Cloud.db.collection('salarycfg').doc('now').get().timeout(const Duration(seconds: 8))).data();
      final r = (d?['rate'] as num?)?.toDouble() ?? 0, h = (d?['hours'] as num?)?.toDouble() ?? 0;
      if (r > 0) rate = r;
      if (h > 0) hours = h;
    } catch (_) {}
  }

  static Future<void> save(double r, double h) async {
    await Cloud.db.collection('salarycfg').doc('now').set({'rate': r, 'hours': h, 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 10));
    rate = r;
    hours = h;
  }
}

int get weekMicTarget => (SalaryCfg.hours * 3600).round();
double get _rate => SalaryCfg.rate;

DateTime mondayOf(DateTime d, [int back = 0]) => DateTime(d.year, d.month, d.day - (d.weekday - 1) - 7 * back);
List<String> _weekDays(DateTime monday) => [for (var i = 0; i < 7; i++) dayKey(DateTime(monday.year, monday.month, monday.day + i))];
String _dm(DateTime d) => '${d.day}/${d.month}';
/// the salary in dollars (USDT)
String _usdt(num rs) => '${(rs / _rate).toStringAsFixed(2)} USDT';
String usdtOf(num rs) => _usdt(rs);

String _rs(num v) {
  final t = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < t.length; i++) {
    if (i > 0 && (t.length - i) % 3 == 0) b.write(',');
    b.write(t[i]);
  }
  return 'Rs $b';
}

class PersonWeek {
  final String id; // the ID people see
  String uid = '', name = '';
  Map gifts = const {}, mic = const {};
  List<String> roles = const [];
  /// targets and salary by gifts are only for hosts (owner 25 Dec)
  bool get host => roles.contains('Host') || roles.contains('Super Host');
  PersonWeek(this.id);

  int _sum(Map m, DateTime monday) => _weekDays(monday).fold(0, (a, k) => a + ((m[k] as num?) ?? 0).toInt());
  int got(int back) => _sum(gifts, mondayOf(pkNow(), back));
  int secs(int back) => _sum(mic, mondayOf(pkNow(), back));

  /// gifts above a COMPLETED target of the week before (gifts and mic time both done) go on into this week: 25K on the
  /// 20K target = this week starts with 5K. A week without a completed target gives nothing (owner 25 Dec).
  /// Counted from the week of Monday 21 Dec 2026.
  static final _first = DateTime(2026, 12, 21);
  final _carry = <DateTime, int>{};
  int carry(int back) {
    final m = mondayOf(pkNow(), back);
    if (!m.isAfter(_first)) return 0;
    return _carry[m] ??= () {
      final l = level(back + 1);
      return l < 0 || !timeOk(back + 1) ? 0 : total(back + 1) - kWeekTargets[l][0];
    }();
  }

  /// what counts for the target of that week
  int total(int back) => got(back) + carry(back);

  /// which target is reached with the gifts (-1 = none yet)
  int level(int back) {
    if (!host) return -1;
    final g = total(back);
    var l = -1;
    for (var i = 0; i < kWeekTargets.length; i++) {
      if (g >= kWeekTargets[i][0]) l = i;
    }
    return l;
  }

  bool timeOk(int back) => secs(back) >= weekMicTarget;

  /// the salary of that week: gifts AND hours have to be complete
  double full(int back) {
    final l = level(back);
    return l < 0 || !timeOk(back) ? 0 : kWeekTargets[l][1] * _rate / 285;
  }

  /// taken off by the owner (cheating): period -> rupees (lib/teamshare.dart)
  final Map<String, double> off = {};

  /// what is left to pay
  double rupees(int back) {
    final v = full(back) - (off[dayKey(mondayOf(pkNow(), back))] ?? 0);
    return v < 0 ? 0 : v;
  }
}

class SalaryData {
  /// many people at once: names, mic time and gifts
  /// [roles] = the powers of these IDs when they are known; else they are looked up
  static Future<List<PersonWeek>> of(List<String> ids, {Map<String, String>? roles}) async {
    final out = [for (final i in ids.toSet()) if (i.isNotEmpty) PersonWeek(i)];
    for (final p in out) {
      p.roles = p.id == Me.shownId ? (Me.roles.isNotEmpty ? Me.roles : [Me.role]) : (roles?[p.id] ?? '').split(', ').where((e) => e.isNotEmpty).toList();
    }
    final db = Cloud.db;
    for (var i = 0; i < out.length; i += 30) {
      final part = out.sublist(i, i + 30 > out.length ? out.length : i + 30);
      final q = await db.collection('mictime').where('sid', whereIn: [for (final p in part) p.id]).get().timeout(const Duration(seconds: 15));
      for (final d in q.docs) {
        for (final p in part.where((x) => x.id == '${d.data()['sid']}')) {
          p.uid = d.id;
          p.name = (d.data()['name'] ?? '').toString();
          p.mic = (d.data()['d'] as Map?) ?? const {};
        }
      }
      final o = await db.collection('salaryoff').where('id', whereIn: [for (final p in part) p.id]).get().timeout(const Duration(seconds: 15));
      for (final d in o.docs) {
        final m = d.data();
        if (m['back'] == true) continue;
        for (final p in part.where((x) => x.id == '${m['id']}')) {
          p.off['${m['key']}'] = (p.off['${m['key']}'] ?? 0) + ((m['rs'] as num?) ?? 0).toDouble();
        }
      }
    }
    await Future.wait([
      for (final p in out)
        () async {
          try {
            if (p.id == Me.shownId) {
              p.uid = Cloud.user?.uid ?? p.uid;
              p.name = Me.name;
            }
            if (p.uid.isEmpty) p.uid = ((await db.collection('ids').doc(p.id).get()).data()?['uid'] ?? '').toString();
            if (p.name.isEmpty || (p.roles.isEmpty && p.id != Me.shownId)) {
              final d = (await db.collection('pub').doc(p.id).get()).data();
              if (p.name.isEmpty) p.name = (d?['name'] ?? '').toString();
              if (p.roles.isEmpty) p.roles = [for (final x in (d?['roles'] as List?) ?? const []) '$x'];
            }
            if (p.uid.isEmpty) return;
            p.gifts = ((await db.collection('earn').doc(p.uid).get()).data()?['dd'] as Map?) ?? const {};
          } catch (_) {}
        }(),
    ]).timeout(const Duration(seconds: 25));
    return out;
  }

  static List<Map> team = [];

  /// my team from the server; the list is also written down, so whoever stands above me can add up my hosts
  static Future<List<Map>> loadTeam() async {
    final roles = Me.roles.isNotEmpty ? Me.roles : [Me.role];
    if (Me.isOwner || !roles.any(kChain.containsKey)) return team = [];
    final r = await Guard.post('/ban/team', {'dev': Guard.dev, 'id': Me.uid, 'sid': Me.shownId});
    if (r['ok'] != true) throw r['error'] ?? 'no answer';
    final left = (await Posts.link(Me.shownId)).$2; // got leave
    team = ((r['team'] as List?) ?? const []).whereType<Map>().where((x) => !left.contains('${x['id']}')).toList();
    Cloud.db.collection('teams').doc(Me.shownId).set({
      'ids': [for (final x in team) '${x['id']}'],
      'roles': {for (final x in team) '${x['id']}': '${x['role']}'},
      'name': Me.name,
      'at': FieldValue.serverTimestamp(),
    }).catchError((_) {});
    return team;
  }

  /// quietly at app start
  static Future<void> syncTeam() async {
    await SalaryCfg.pull();
    await Posts.myDue();
    try {
      await loadTeam();
    } catch (_) {}
  }

  /// everybody under these IDs (agencies of my BDs ...), three steps deep
  static Future<Map<String, String>> below(Map<String, String> first) async {
    final all = <String, String>{...first};
    var step = first.keys.toList();
    for (var n = 0; n < 3 && step.isNotEmpty; n++) {
      final next = <String>[];
      for (final id in step.take(60)) {
        try {
          final d = (await Cloud.db.collection('teams').doc(id).get().timeout(const Duration(seconds: 10))).data();
          final roles = (d?['roles'] as Map?) ?? const {};
          final lk = await Posts.link(id);
          for (final x in ((d?['ids'] as List?) ?? const [])) {
            final k = '$x';
            if (all.containsKey(k) || lk.$2.contains(k)) continue;
            all[k] = '${roles[k] ?? ''}';
            next.add(k);
          }
          for (final k in lk.$1) {
            if (all.containsKey(k)) continue;
            all[k] = '';
            next.add(k);
          }
        } catch (_) {}
      }
      step = next;
    }
    return all;
  }
}

Widget _card(Widget child) => Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B1D55), Color(0xFF170F30), Color(0xFF0E0A1E)]),
        border: Border.all(color: const Color(0x88FFD45E)),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: child,
    );

Widget _num(String t, String v, [Color c = Colors.white]) => Expanded(
      child: Column(children: [
        FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: c))),
        const SizedBox(height: 3),
        Text(t, textAlign: TextAlign.center, style: const TextStyle(color: kSub, fontSize: 11)),
      ]),
    );

/// one person's week: target, what is done, what is left
class _WeekCard extends StatelessWidget {
  final PersonWeek p;
  final int back;
  const _WeekCard(this.p, this.back);

  @override
  Widget build(BuildContext context) {
    final g = p.total(back), s = p.secs(back), lv = p.level(back), extra = p.carry(back);
    final over = lv < 0 ? 0 : g - kWeekTargets[lv][0];
    final next = lv + 1 < kWeekTargets.length ? kWeekTargets[lv + 1] : null;
    final from = lv < 0 ? 0 : kWeekTargets[lv][0];
    final part = next == null ? 1.0 : ((g - from) / (next[0] - from)).clamp(0.0, 1.0).toDouble();
    final left = weekMicTarget - s;
    final pay = p.rupees(back);
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(p.name.isEmpty ? 'ID ${p.id}' : p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
        Text('ID ${p.id}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 14),
      if (!p.host) ...[
        Row(children: [_num('Gifts of the week', fmt(p.got(back)), kGold), _num('Time on mic', hm(s))]),
        const SizedBox(height: 12),
        const Text('No target: this ID is not a host. Targets and their salary are only for hosts.', style: TextStyle(color: kSub, fontSize: 12.5)),
      ] else ...[
      Text(back == 0 ? (next == null ? 'All targets reached' : 'Target: ${fmt(next[0])} gifts  =  ${_usdt(next[1] * _rate / 285)} (${_rs(next[1] * _rate / 285)})') : 'Gifts of that week',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      const SizedBox(height: 6),
      ShinyLevelBar(value: part, level: 65, height: 13),
      const SizedBox(height: 5),
      Text(next == null || back > 0 ? '${fmt(g)} gifts' : '${fmt(g)} done  ·  ${fmt(next[0] - g)} left', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
      if (extra > 0) Text('${fmt(extra)} of it came over from the week before', style: const TextStyle(color: kSub, fontSize: 12)),
      if (over > 0) Text(pay > 0 ? '${fmt(over)} above the target ${back == 0 ? 'go' : 'went'} on into the next week' : (back == 0 ? '${fmt(over)} above the target go on into the next week when the mic time is complete' : ''), style: const TextStyle(color: Color(0xFF3DDC97), fontSize: 12)),
      const SizedBox(height: 14),
      Text('Time on mic: ${hm(weekMicTarget)} in the week', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
      const SizedBox(height: 6),
      ShinyLevelBar(value: weekMicTarget <= 0 ? 1 : (s / weekMicTarget).clamp(0.0, 1.0).toDouble(), level: 25, height: 13),
      const SizedBox(height: 5),
      Text(left <= 0 ? '${hm(s)}  ·  complete' : '${hm(s)} done  ·  ${hm(left)} left', style: TextStyle(color: left <= 0 ? const Color(0xFF3DDC97) : kGold, fontWeight: FontWeight.w800)),
      const Divider(height: 26, color: Colors.white12),
      Row(children: [
        const Expanded(child: Text('Salary so far', style: TextStyle(fontWeight: FontWeight.w800))),
        Text(pay > 0 ? '${_usdt(pay)}  (${_rs(pay)})' : '0 USDT', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF3DDC97))),
      ]),
      if (pay == 0 && lv >= 0)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('The gifts are enough for ${_rs(kWeekTargets[lv][1] * _rate / 285)} - ${back == 0 ? 'finish the mic time to get it' : 'the mic time was not complete'}', style: const TextStyle(color: kSub, fontSize: 12)),
        ),
      ],
    ]));
  }
}

class SalaryPanelPage extends StatefulWidget {
  final String id; // '' = me; another ID = the owner / the team leader looks at this person
  const SalaryPanelPage({super.key, this.id = ''});
  @override
  State<SalaryPanelPage> createState() => _SalaryPanelPageState();
}

class _SalaryPanelPageState extends State<SalaryPanelPage> {
  int back = 0; // 0 = this week, 1 = last week
  bool loading = true;
  String err = '', teamErr = '';
  PersonWeek? me;
  List<PersonWeek> team = [];
  bool get mine => widget.id.isEmpty || widget.id == Me.shownId;
  String get id => widget.id.isEmpty ? Me.shownId : widget.id;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = teamErr = '';
    });
    await SalaryCfg.pull();
    try {
      me = (await SalaryData.of([id])).first;
    } catch (_) {
      err = 'No answer from the server - pull down to try again';
    }
    if (mounted) setState(() => loading = false);
    try {
      final first = <String, String>{};
      if (mine) {
        if (Me.isOwner) {
          final r = await Guard.post('/ban/staff', {'pass': Owner.pass}).timeout(const Duration(seconds: 15));
          if (r['ok'] != true) throw r['error'] ?? 'no answer';
          ((r['staff'] as Map?) ?? const {}).forEach((k, v) => first['$k'] = '$v');
        } else {
          for (final x in await SalaryData.loadTeam()) {
            first['${x['id']}'] = '${x['role']}';
          }
          for (final x in await Posts.under(Me.shownId)) {
            first.putIfAbsent(x, () => ''); // came in through an approved request
          }
        }
      }
      final all = mine ? (Me.isOwner ? first : await SalaryData.below(first)) : await SalaryData.below({id: ''});
      all
        ..remove(id)
        ..remove('143');
      if (all.isEmpty) return;
      final l = await SalaryData.of(all.keys.take(300).toList(), roles: all);
      if (mounted) setState(() => team = l);
    } catch (e) {
      if (mounted) setState(() => teamErr = 'Team list not loaded: $e');
    }
  }

  void _edit() {
    final r = TextEditingController(text: SalaryCfg.rate.toStringAsFixed(0)), h = TextEditingController(text: '${SalaryCfg.hours}'.replaceAll('.0', ''));
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Salary settings'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: r, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rupees for US\$1')),
          TextField(controller: h, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Hours on a mic in a week')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final rv = double.tryParse(r.text.trim()) ?? 0, hv = double.tryParse(h.text.trim()) ?? 0;
              if (rv <= 0 || hv <= 0) return;
              Navigator.pop(c);
              try {
                await SalaryCfg.save(rv, hv);
                if (mounted) setState(() {});
              } catch (_) {
                if (mounted) toast(context, 'Not saved - try again');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mon = mondayOf(pkNow(), back);
    final end = DateTime(mon.year, mon.month, mon.day + 7).difference(pkNow());
    final list = [...team]..sort((a, b) => b.got(back).compareTo(a.got(back)));
    final tab = Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        for (final e in const ['This week', 'Last week'].asMap().entries)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => back = e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                alignment: Alignment.center,
                decoration: back == e.key ? BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: goldGrad) : null,
                child: Text(e.value, style: TextStyle(fontWeight: FontWeight.w900, color: back == e.key ? Colors.black : kText)),
              ),
            ),
          ),
      ]),
    );
    return Scaffold(
      appBar: AppBar(title: Text(mine ? 'Salary & target' : 'Salary - ID $id'), actions: [
        if (Me.isOwner && !mine)
          IconButton(
              tooltip: 'Take dollars off',
              icon: const Icon(Icons.money_off_rounded, color: Colors.redAccent),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TakeOffPage(id: id))).then((_) => _load())),
        if (Me.isOwner && mine) IconButton(tooltip: 'Rate and hours', icon: const Icon(Icons.edit_rounded, color: kGold), onPressed: _edit),
        IconButton(
            tooltip: 'Salary bills',
            icon: const Icon(Icons.receipt_long_rounded, color: kGold),
            onPressed: me == null ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => SalaryBillsPage(me!)))),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(children: [
          tab,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(children: [
              Expanded(child: Text('${_dm(mon)} - ${_dm(DateTime(mon.year, mon.month, mon.day + 6))}', style: const TextStyle(color: kSub, fontWeight: FontWeight.w700))),
              Text(back > 0 ? 'Closed' : 'Closes in ${end.inDays}d ${end.inHours % 24}h', style: const TextStyle(color: kGold, fontWeight: FontWeight.w700)),
            ]),
          ),
          if (loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(err, style: const TextStyle(color: kGold))),
          if (me != null && mine && me!.host && !Me.isOwner)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalarySendPage())),
                  icon: const Icon(Icons.payments_rounded),
                  label: const Text('My salary in USDT: send it and get paid')),
            ),
          if (me != null && !(mine && Me.isOwner)) ...[
            _WeekCard(me!, back),
            if (hasShare(me!.roles)) TeamShareCard(key: ValueKey('share$id'), id: id, back: back),
            TakenOffNote(id: id),
          ],
          if (mine && can('resell') && !Me.isOwner) const _SellerCard(),
          if (teamErr.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: Text(teamErr, style: const TextStyle(color: kSub))),
          if (list.isNotEmpty) ...[
            _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(Me.isOwner && mine ? 'Everyone with a power' : 'My team', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Row(children: [
                _num('Gifts of the week', fmt(list.fold(0, (a, p) => a + p.got(back))), kGold),
                _num('Mic hours', hm(list.fold(0, (a, p) => a + p.secs(back)))),
                _num('People', '${list.length}'),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                _num('Sat on a mic', '${list.where((p) => p.secs(back) > 0).length}'),
                _num('Got gifts', '${list.where((p) => p.got(back) > 0).length}'),
                _num('Target reached', '${list.where((p) => p.rupees(back) > 0).length}', const Color(0xFF3DDC97)),
              ]),
              if (Me.isOwner) ...[
                const Divider(height: 26, color: Colors.white12),
                Row(children: [
                  const Expanded(child: Text('Salary to pay', style: TextStyle(fontWeight: FontWeight.w800))),
                  Text(_rs(list.fold<double>(0, (a, p) => a + p.rupees(back))), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF3DDC97))),
                ]),
              ],
            ])),
            for (final p in list) _row(p),
          ],
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 30),
            child: Text(
                'Targets are only for hosts. A week is Monday to Sunday. The salary counts when BOTH are complete: the gifts of a target and the mic time. '
                'Gifts above a completed target are not lost: they go on into the next week. '
                'Gifts are counted since 24 Dec 2026. The owner checks every bill before paying.',
                style: TextStyle(color: kSub, fontSize: 12)),
          ),
        ]),
      ),
    );
  }

  Widget _row(PersonWeek p) {
    final lv = p.level(back);
    final next = lv + 1 < kWeekTargets.length ? kWeekTargets[lv + 1][0] : 0;
    final left = weekMicTarget - p.secs(back);
    final pay = p.rupees(back);
    return Card(
      color: kCard,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: ListTile(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SalaryPanelPage(id: p.id))),
        title: Text('${p.name.isEmpty ? 'ID' : p.name}  ${p.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
        subtitle: Text(
            '${p.roles.isEmpty ? '' : '${p.roles.take(2).join(', ')}\n'}${fmt(p.total(back))} gifts${p.host && next > 0 && back == 0 ? ' (${fmt(next - p.total(back))} left)' : ''}  ·  ${hm(p.secs(back))}${!p.host ? '  ·  no target' : left > 0 && back == 0 ? ' (${hm(left)} left)' : ''}',
            style: const TextStyle(color: kSub, fontSize: 12)),
        trailing: Text(pay > 0 ? _rs(pay) : '-', style: TextStyle(fontWeight: FontWeight.w900, color: pay > 0 ? const Color(0xFF3DDC97) : kSub)),
      ),
    );
  }
}

/// reseller: stock, sold, last sales. Needs the PIN the owner gave - it is never saved on the phone.
class _SellerCard extends StatefulWidget {
  const _SellerCard();
  @override
  State<_SellerCard> createState() => _SellerCardState();
}

class _SellerCardState extends State<_SellerCard> {
  final pin = TextEditingController();
  Map? r;
  String note = '';
  bool busy = false;

  Future<void> _open() async {
    if (pin.text.trim().isEmpty) return;
    setState(() => busy = true);
    Map x;
    try {
      x = await Guard.post('/ban/rme', {'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim()});
    } catch (_) {
      x = {'error': 'No answer - try again'};
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      if (x['ok'] == true) {
        r = x;
        note = '';
      } else {
        note = '${x['error'] ?? 'error'}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final stock = ((r?['stock'] as num?) ?? 0).toInt(), sent = ((r?['sent'] as num?) ?? 0).toInt();
    return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Coin seller', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
      const SizedBox(height: 10),
      if (r == null)
        Row(children: [
          Expanded(child: TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Your seller PIN', filled: true, isDense: true))),
          const SizedBox(width: 8),
          FilledButton(onPressed: busy ? null : _open, child: Text(busy ? '...' : 'Show')),
        ])
      else ...[
        Row(children: [_num('Got in total', fmt(stock + sent)), _num('Sold', fmt(sent), kGold), _num('Left', fmt(stock), const Color(0xFF3DDC97))]),
        const SizedBox(height: 10),
        ShinyLevelBar(value: stock + sent == 0 ? 0 : sent / (stock + sent), level: 65, height: 12),
        Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ResellerPage())), child: const Text('Open coin seller'))),
      ],
      if (note.isNotEmpty) Text(note, style: const TextStyle(color: kGold)),
    ]));
  }
}

/// one slip per week: amount, how it was paid, paid or waiting. The owner puts the Paid mark.
class SalaryBillsPage extends StatelessWidget {
  final PersonWeek p;
  const SalaryBillsPage(this.p, {super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Salary bill')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('salarybill').where('id', isEqualTo: p.id).snapshots(),
          builder: (_, s) {
            final paid = {for (final d in s.data?.docs ?? const []) (d.data()['week'] ?? '').toString(): d.data()};
            final now = pkNow();
            return ListView(padding: const EdgeInsets.only(top: 12), children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Text('${p.name}  ·  ID ${p.id}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
              for (var b = 0; b < 12; b++)
                if (b < 2 || p.got(b) > 0 || p.secs(b) > 0 || paid.containsKey(dayKey(mondayOf(now, b)))) _slip(context, b, paid[dayKey(mondayOf(now, b))]),
              const SizedBox(height: 30),
            ]);
          },
        ),
      );

  Widget _slip(BuildContext context, int back, Map<String, dynamic>? bill) {
    final mon = mondayOf(pkNow(), back);
    final done = bill?['paid'] == true;
    final rs = done ? ((bill?['rs'] as num?) ?? 0).toDouble() : p.rupees(back);
    final toSeller = '${bill?['to'] ?? ''}'.isNotEmpty && '${bill?['to']}' != '143';
    final state = done ? 'Salary paid' : bill?['st'] == 'sent' ? 'Sent to ${bill?['toName']}, waiting for the money' : (back == 0 ? 'Week is running' : (rs > 0 ? 'Waiting for payment' : 'Target not reached'));
    return _card(Column(children: [
      Row(children: [
        Container(width: 5, height: 20, decoration: BoxDecoration(color: const Color(0xFF2ED8C3), borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Text('${_dm(mon)} - ${_dm(DateTime(mon.year, mon.month, mon.day + 6))}  ${mon.year}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF9CC2FF))),
      ]),
      const SizedBox(height: 14),
      const Text('Salary of the week', style: TextStyle(color: kSub, fontSize: 12)),
      const SizedBox(height: 4),
      Text('${_usdt(rs)}  (${_rs(rs)})', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
      const SizedBox(height: 14),
      Row(children: [
        _num('Gifts', fmt(p.total(back))),
        _num('Mic time', hm(p.secs(back))),
        _num('Paid by', done ? '${bill?['method'] ?? ''}' : '-'),
      ]),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(done ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded, size: 18, color: done ? const Color(0xFF3DDC97) : kGold),
        const SizedBox(width: 6),
        Text(state, style: TextStyle(fontWeight: FontWeight.w900, color: done ? const Color(0xFF3DDC97) : kGold)),
      ]),
      if (Me.isOwner && back > 0 && (rs > 0 || done) && !toSeller)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: FilledButton(onPressed: () => payMark(context, p, dayKey(mon), rs), child: Text(done ? 'Change the mark' : 'Mark paid')),
        ),
    ]));
  }
}


/// Centers (owner 25 Dec): Agency, BD and Manager center open by themselves for whoever has that post (a big post has them all).
/// Each shows the people under me on that level with this week's gifts, mic time and target.
enum TeamCenter { agency, bd, manager, reseller }

const _kAgencyPosts = {'Super Agency', 'Agency', 'Agent'};
const _kBdPosts = {'Super BD', 'BD'};
const _kManagerPosts = {'CEO', 'Co-Owner', 'Super Admin', 'Super Manager', 'Manager'};

/// which centers these posts open
Set<TeamCenter> centersOf(Iterable<String> roles, {bool mine = true}) => {
      if ((mine && Me.isOwner) || roles.any((r) => _kManagerPosts.contains(r))) ...const {TeamCenter.agency, TeamCenter.bd, TeamCenter.manager},
      if (roles.contains('Super Reseller') || roles.contains('Reseller')) TeamCenter.reseller,
      if (roles.any((r) => _kBdPosts.contains(r))) ...{TeamCenter.agency, TeamCenter.bd},
      if (roles.any((r) => _kAgencyPosts.contains(r))) TeamCenter.agency,
    };

String centerName(TeamCenter c) => switch (c) { TeamCenter.agency => 'Agency center', TeamCenter.bd => 'BD center', TeamCenter.manager => 'Manager center', TeamCenter.reseller => 'Reseller center' };

class CenterPage extends StatefulWidget {
  final TeamCenter center;
  final String forId, forName; // the owner looks into somebody's team
  const CenterPage(this.center, {super.key, this.forId = '', this.forName = ''});
  @override
  State<CenterPage> createState() => _CenterPageState();
}

class _CenterPageState extends State<CenterPage> {
  List<PersonWeek> all = [];
  bool loading = true;
  String err = '';
  int back = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = '';
    });
    await SalaryCfg.pull();
    try {
      final first = <String, String>{};
      final own = widget.forId.isEmpty;
      if (!own) {
        first[widget.forId] = '';
      } else if (Me.isOwner) {
        for (final e in (await Posts.staff() ?? const <String, List<String>>{}).entries) {
          first[e.key] = e.value.join(', ');
        }
      } else {
        for (final x in await SalaryData.loadTeam()) {
          first['${x['id']}'] = '${x['role']}';
        }
        for (final x in await Posts.under(Me.shownId)) {
          first.putIfAbsent(x, () => '');
        }
      }
      final m = Me.isOwner && own ? first : await SalaryData.below(first);
      m
        ..remove(widget.forId)
        ..remove(Me.shownId)
        ..remove('143');
      all = m.isEmpty ? [] : await SalaryData.of(m.keys.take(300).toList(), roles: m);
      all.sort((a, b) => b.total(back).compareTo(a.total(back)));
    } catch (e) {
      err = 'Not loaded - pull down to try again';
    }
    if (mounted) setState(() => loading = false);
  }

  /// a person stands under the highest post it has
  static String _group(PersonWeek p) {
    if (p.roles.any(_kManagerPosts.contains)) return 'Managers';
    if (p.roles.any(_kBdPosts.contains)) return 'BDs';
    if (p.roles.any(_kAgencyPosts.contains)) return 'Agencies and agents';
    if (p.roles.any((r) => r.contains('Reseller'))) return 'Resellers';
    return p.host ? 'Hosts' : 'Others';
  }

  @override
  Widget build(BuildContext context) {
    final groups = switch (widget.center) {
      TeamCenter.agency => const ['Hosts'],
      TeamCenter.bd => const ['Agencies and agents', 'Hosts'],
      TeamCenter.reseller => const ['Resellers', 'BDs', 'Agencies and agents', 'Hosts'],
      TeamCenter.manager => const ['Managers', 'BDs', 'Agencies and agents', 'Resellers', 'Hosts', 'Others'],
    };
    final list = [for (final p in all) if (groups.contains(_group(p))) p];
    return Scaffold(
      appBar: AppBar(title: Text(widget.forId.isEmpty ? centerName(widget.center) : 'Team of ${widget.forName.isEmpty ? widget.forId : widget.forName}')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final e in const ['This week', 'Last week'].asMap().entries)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: ChoiceChip(label: Text(e.value), selected: back == e.key, onSelected: (_) => setState(() => back = e.key)),
              ),
          ]),
          const SizedBox(height: 12),
          // how many of each stand under this person
          _card(Wrap(spacing: 8, runSpacing: 8, children: [
            Text('Team: ${list.length} people', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
            for (final g in groups)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: Colors.white10),
                child: Text('$g: ${list.where((p) => _group(p) == g).length}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800, fontSize: 12.5)),
              ),
          ])),
          _card(Row(children: [
            _num('Gifts', fmt(list.fold(0, (a, p) => a + p.got(back))), kGold),
            _num('Mic hours', hm(list.fold(0, (a, p) => a + p.secs(back)))),
            _num('Target reached', '${list.where((p) => p.rupees(back) > 0).length}', const Color(0xFF3DDC97)),
          ])),
          if (!Me.isOwner && widget.forId.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: FilledButton.icon(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTeamPage())),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Add a person (the owner approves)'),
              ),
            ),
          if (widget.forId.isEmpty) const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: LeaveList()),
          if (loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(err, style: const TextStyle(color: kGold))),
          if (!loading && err.isEmpty && list.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nobody here yet', style: TextStyle(color: kSub)))),
          for (final g in groups)
            if (list.any((p) => _group(p) == g)) ...[
              Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 8), child: Text('$g (${list.where((p) => _group(p) == g).length})', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900))),
              for (final p in list)
                if (_group(p) == g)
                  Card(
                    color: kCard,
                    margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: ListTile(
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SalaryPanelPage(id: p.id))),
                      title: Text('${p.name.isEmpty ? 'ID' : p.name}  ${p.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('${p.roles.take(2).join(', ')}\n${fmt(p.total(back))} gifts  ·  ${hm(p.secs(back))}', style: const TextStyle(color: kSub, fontSize: 12)),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (p.rupees(back) > 0) const Icon(Icons.check_circle_rounded, color: Color(0xFF3DDC97)),
                        if (Me.isOwner)
                          TextButton(
                            onPressed: () async {
                              if (await letGo(context, p.id, p.name)) _load();
                            },
                            child: const Text('Leave'),
                          ),
                      ]),
                    ),
                  ),
            ],
        ]),
      ),
    );
  }
}

/// owner: whose team is how big - every leader with the number of managers, BDs, agencies, resellers and hosts under him
class TeamsPage extends StatefulWidget {
  const TeamsPage({super.key});
  @override
  State<TeamsPage> createState() => _TeamsPageState();
}

class _TeamsPageState extends State<TeamsPage> {
  Map<String, Set<String>> kids = {};
  Map<String, List<String>> roles = {};
  final names = <String, String>{};
  bool loading = true;
  String err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = '';
    });
    try {
      final s = await Posts.staff();
      if (s == null) throw 'Open the Owner Panel once and check your password';
      roles = s;
      final k = <String, Set<String>>{};
      final a = await Cloud.db.collection('teams').get().timeout(const Duration(seconds: 20));
      for (final d in a.docs) {
        names[d.id] = (d.data()['name'] ?? '').toString();
        k.putIfAbsent(d.id, () => {}).addAll([for (final x in (d.data()['ids'] as List?) ?? const []) '$x']);
      }
      final b = await Cloud.db.collection('teamapp').get().timeout(const Duration(seconds: 20));
      for (final d in b.docs) {
        final kid = k.putIfAbsent(d.id, () => {});
        kid.addAll([for (final e in ((d.data()['ids'] as Map?) ?? const {}).entries) if (e.value != null) '${e.key}']);
        kid.removeAll([for (final e in ((d.data()['gone'] as Map?) ?? const {}).entries) if (e.value == true) '${e.key}']);
      }
      for (final v in k.values) {
        v.removeWhere((x) => !roles.containsKey(x)); // power was taken away
      }
      k.removeWhere((id, v) => v.isEmpty || id == '143');
      kids = k;
      final need = [for (final x in roles.keys) if ((names[x] ?? '').isEmpty) x];
      for (var i = 0; i < need.length; i += 30) {
        final q = await Cloud.db.collection('pub').where(FieldPath.documentId, whereIn: need.sublist(i, i + 30 > need.length ? need.length : i + 30)).get().timeout(const Duration(seconds: 15));
        for (final d in q.docs) {
          names[d.id] = (d.data()['name'] ?? '').toString();
        }
      }
    } catch (e) {
      err = e is String ? e : 'Not loaded - pull down to try again';
    }
    if (mounted) setState(() => loading = false);
  }

  /// everybody under [id], all steps down
  Set<String> _all(String id) {
    final out = <String>{};
    final todo = [...?kids[id]];
    while (todo.isNotEmpty) {
      final x = todo.removeLast();
      if (x == id || !out.add(x)) continue;
      todo.addAll(kids[x] ?? const {});
    }
    return out;
  }

  /// the posts of one group; a person stands once, under the highest post. (title, posts)
  static const _groups = <(String, List<String>)>[
    ('CEO and Co-Owner', ['CEO', 'Co-Owner']),
    ('Super Admins', ['Super Admin']),
    ('Super Managers', ['Super Manager']),
    ('Managers', ['Manager']),
    ('Super Resellers', ['Super Reseller']),
    ('Resellers', ['Reseller', 'Sub Reseller']),
    ('Super BDs', ['Super BD']),
    ('BDs', ['BD']),
    ('Super Agencies', ['Super Agency']),
    ('Agencies and agents', ['Agency', 'Agent']),
    ('Super Hosts', ['Super Host']),
    ('Admins, Supervisors, Moderators, CS', ['Admin', 'Supervisor', 'Moderator', 'CS', 'Official']),
    ('Hosts', ['Host']),
  ];

  static String _of(List<String> r) => _groups.firstWhere((g) => r.any(g.$2.contains), orElse: () => ('Others', const [])).$1;

  @override
  Widget build(BuildContext context) {
    final by = <String, List<String>>{};
    for (final e in roles.entries) {
      if (e.key != '143') by.putIfAbsent(_of(e.value), () => []).add(e.key);
    }
    final sizes = {for (final id in roles.keys) id: _all(id)};
    void go(Widget p) => Navigator.push(context, MaterialPageRoute(builder: (_) => p)).then((_) => mounted ? _load() : null);
    Widget link(IconData i, String t, String sub, Widget p) => ListTile(
        dense: true,
        leading: Icon(i, color: kGold),
        title: Text(t, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        subtitle: Text(sub, style: const TextStyle(color: kSub, fontSize: 12)),
        trailing: const Icon(Icons.chevron_right_rounded, color: kSub),
        onTap: () => go(p));
    return Scaffold(
      appBar: AppBar(title: const Text('All staff')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.only(top: 6, bottom: 30), children: [
          link(Icons.how_to_reg_rounded, 'Requests for posts', 'Somebody gives a post: you approve it here, then the person stands in that team', const PostRequestsPage()),
          link(Icons.payments_rounded, 'Salary to pay', 'Who gets how much in USDT, with the account - Mark paid', const SalaryToPayPage()),
          link(Icons.pie_chart_rounded, 'Parts of every post', 'Agency, BD, Manager, CEO: how much each one gets - Mark paid', const TeamSharesPage()),
          link(Icons.money_off_rounded, 'Take dollars off', 'Somebody cheats: take the unpaid salary off that ID, with a reason', const TakeOffPage()),
          link(Icons.point_of_sale_rounded, 'Resellers who paid salaries', 'Give the coins back into their stock', const SellerOwedPage()),
          link(Icons.savings_rounded, 'Targets of everyone', 'Gifts, mic hours, what is left', const SalaryPanelPage()),
          link(Icons.badge_rounded, 'Change or end a post', 'Everybody with a post: ID, name, Gmail', const StaffPowersPage()),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: LeaveList()),
          const Divider(height: 18, color: Colors.white12),
          if (loading) const LinearProgressIndicator(minHeight: 2),
          if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(err, style: const TextStyle(color: kGold))),
          if (!loading || roles.isNotEmpty)
            for (final g in [for (final x in _groups) x.$1, 'Others'])
              if (g != 'Others' || by[g] != null)
                ExpansionTile(
                  key: PageStorageKey('staff_$g'),
                  title: Text('$g (${by[g]?.length ?? 0})', style: const TextStyle(fontWeight: FontWeight.w900)),
                  children: [
                    if (by[g] == null) const Padding(padding: EdgeInsets.all(12), child: Text('Nobody yet', style: TextStyle(color: kSub))),
                    for (final id in [...?by[g]]..sort((a, b) => sizes[b]!.length.compareTo(sizes[a]!.length)))
                      ListTile(
                        title: Text('${names[id] ?? ''}  ID $id', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(sizes[id]!.isEmpty ? 'No team yet' : 'Team: ${_count(sizes[id]!)}', style: const TextStyle(color: kSub, fontSize: 12)),
                        trailing: sizes[id]!.isEmpty ? null : Text('${sizes[id]!.length} people  >', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)),
                        onTap: () => go(CenterPage(TeamCenter.manager, forId: id, forName: names[id] ?? '')),
                      ),
                  ],
                ),
        ]),
      ),
    );
  }

  String _count(Set<String> ids) {
    final n = <String, int>{};
    for (final x in ids) {
      final g = _of(roles[x] ?? const []);
      n[g] = (n[g] ?? 0) + 1;
    }
    return [for (final e in n.entries) '${e.key} ${e.value}'].join(', ');
  }
}

/// owner: this week's salary of [p] is paid (how), or the mark comes off again
Future<void> payMark(BuildContext context, PersonWeek p, String key, double rs) async {
  final how = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: kCard,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(14), child: Text('${_usdt(rs)} (${_rs(rs)}) paid to ID ${p.id} - how?', style: const TextStyle(fontWeight: FontWeight.w900))),
        for (final m in const ['JazzCash', 'Easypaisa', 'Bank', 'USDT', 'PayPal', 'Coins', 'Not paid (take the mark off)']) ListTile(title: Text(m), onTap: () => Navigator.pop(c, m)),
      ]),
    ),
  );
  if (how == null) return;
  try {
    final ref = Cloud.db.collection('salarybill').doc('${p.id}_$key');
    if (how.startsWith('Not paid')) {
      await ref.set({'id': p.id, 'week': key, 'paid': false, 'st': '', 'to': '', 'owe': false, 'at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      Ledger.log('Salary', 'Paid mark taken off: ${p.name} (ID ${p.id}), week of $key', who: [p.id]);
    } else {
      // which target was paid: these diamonds go off the person's ID (SalaryCut, on that phone)
      final l = kWeekTargets.lastIndexWhere((t) => t[1] * _rate / 285 <= rs + 0.5);
      final dia = l < 0 ? 0 : kWeekTargets[l][0];
      await ref.set({'id': p.id, 'name': p.name, 'week': key, 'rs': rs, 'usdt': rs / _rate, 'dia': dia, 'method': how, 'paid': true, 'st': 'done', 'owe': false, 'at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      final text = 'SALARY PAID: ${_usdt(rs)} (${_rs(rs)}) by $how\nTo: ${p.name} (ID ${p.id})\nWeek from Monday $key, target $dia gifts';
      final no = Ledger.log('Salary', text, who: [p.id]);
      sendNote(Sec.salary, p.id, p.name, '✅ $text\nReceipt: $no');
    }
  } catch (_) {
    if (context.mounted) toast(context, 'Not saved - try again');
  }
}

/// owner: one page with everybody who gets a salary for a week - counted by the app from gifts and mic time, with the account
/// to pay to. Nobody sends diamonds for a salary any more (owner 25 Dec: he had to count each one by hand).
class SalaryToPayPage extends StatefulWidget {
  const SalaryToPayPage({super.key});
  @override
  State<SalaryToPayPage> createState() => _SalaryToPayPageState();
}

class _SalaryToPayPageState extends State<SalaryToPayPage> {
  int back = 1; // last week: that one is finished
  bool loading = true;
  String err = '';
  List<PersonWeek> all = [];
  Map acc = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      err = '';
    });
    try {
      await SalaryCfg.pull();
      final s = await Posts.staff();
      if (s == null) throw 'Open the Owner Panel once and check your password';
      final roles = {for (final e in s.entries) if (e.key != '143') e.key: e.value.join(', ')};
      all = roles.isEmpty ? [] : (await SalaryData.of(roles.keys.toList(), roles: roles)).where((p) => p.host).toList();
      try {
        final r = await Guard.post('/ban/payouts', {'pass': Owner.pass}).timeout(const Duration(seconds: 12));
        if (r['payouts'] is Map) acc = r['payouts'] as Map;
      } catch (_) {}
    } catch (e) {
      err = e is String ? e : 'Not loaded - pull down to try again';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final mon = mondayOf(pkNow(), back), key = dayKey(mon);
    final due = all.where((p) => p.rupees(back) > 0).toList()..sort((a, b) => b.rupees(back).compareTo(a.rupees(back)));
    return Scaffold(
      appBar: AppBar(title: const Text('Salary to pay'), actions: [
        IconButton(tooltip: 'Old diamond requests', icon: const Icon(Icons.history_rounded), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalaryRequestsPage()))),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          key: ValueKey(key),
          stream: Cloud.db.collection('salarybill').where('week', isEqualTo: key).snapshots(),
          builder: (_, s) {
            final paid = {for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) if (d.data()['paid'] == true) '${d.data()['id']}': d.data()};
            final cuts = {for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) '${d.data()['id']}': d.data()['cut']};
            // sent to a reseller: that one pays the host, the owner settles with the reseller
            final sent = {for (final d in s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) if (d.data()['st'] == 'sent') '${d.data()['id']}': d.data()};
            bool seller(PersonWeek p) => sent[p.id] != null && '${sent[p.id]!['to']}' != '143';
            final atSeller = due.where((p) => !paid.containsKey(p.id) && seller(p)).toList();
            final open = due.where((p) => !paid.containsKey(p.id) && !seller(p)).toList()..sort((a, b) => (sent[b.id] == null ? 0 : 1).compareTo(sent[a.id] == null ? 0 : 1));
            final done = due.where((p) => paid.containsKey(p.id)).toList();
            double sum(List<PersonWeek> l) => l.fold<double>(0, (a, p) => a + (paid[p.id] == null ? p.rupees(back) : ((paid[p.id]!['rs'] as num?) ?? 0).toDouble()));
            return ListView(padding: const EdgeInsets.only(top: 12, bottom: 30), children: [
              Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
                for (final e in const {1: 'Last week', 2: '2 weeks ago', 0: 'This week (running)'}.entries)
                  ChoiceChip(label: Text(e.value), selected: back == e.key, onSelected: (_) => setState(() => back = e.key)),
              ]),
              const SizedBox(height: 8),
              Center(child: Text('${_dm(mon)} - ${_dm(DateTime(mon.year, mon.month, mon.day + 6))}', style: const TextStyle(color: kSub))),
              const SizedBox(height: 10),
              _card(Row(children: [
                _num('Still to pay', _usdt(sum(open)), kGold),
                _num('People', '${open.length}'),
                _num('Paid already', _usdt(sum(done)), const Color(0xFF3DDC97)),
              ])),
              if (loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(err, style: const TextStyle(color: kGold))),
              if (!loading && err.isEmpty && due.isEmpty)
                const Padding(padding: EdgeInsets.all(26), child: Center(child: Text('Nobody completed a target in this week', style: TextStyle(color: kSub)))),
              for (final p in atSeller)
                _card(Text('${p.name}  ID ${p.id}: ${_usdt(p.rupees(back))} sent to reseller ${sent[p.id]!['toName']} (ID ${sent[p.id]!['to']}). Do not pay it yourself.', style: const TextStyle(color: kSub))),
              for (final p in [...open, ...done])
                _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${p.name}  ID ${p.id}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900))),
                    Text('${_usdt(paid[p.id] == null ? p.rupees(back) : ((paid[p.id]!['rs'] as num?) ?? 0))}\n${_rs(paid[p.id] == null ? p.rupees(back) : ((paid[p.id]!['rs'] as num?) ?? 0))}', textAlign: TextAlign.right,
                        style: const TextStyle(color: Color(0xFF3DDC97), fontWeight: FontWeight.w900)),
                  ]),
                  Text('Target ${fmt(p.level(back) < 0 ? 0 : kWeekTargets[p.level(back)][0])} reached  ·  ${fmt(p.total(back))} gifts  ·  ${hm(p.secs(back))} on mic', style: const TextStyle(color: kSub, fontSize: 12)),
                  if (sent[p.id] != null) const Text('Sent to you: wants the money from you', style: TextStyle(color: kGold, fontWeight: FontWeight.w800, fontSize: 12.5)),
                  if (cuts[p.id] is num) Text('${fmt((cuts[p.id] as num).toInt())} diamonds taken off by the app', style: const TextStyle(color: kSub, fontSize: 12)),
                  const SizedBox(height: 6),
                  if (acc[p.id] is Map)
                    SelectableText('${acc[p.id]['method']}: ${acc[p.id]['account']}   ${acc[p.id]['holder'] ?? ''}', style: const TextStyle(color: kGold))
                  else
                    const Text('No salary account yet - the person puts it in Me > Salary account', style: TextStyle(color: kSub, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(children: [
                    if (paid.containsKey(p.id)) ...[
                      const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF3DDC97)),
                      Text('  Paid: ${paid[p.id]!['method'] ?? ''}', style: const TextStyle(color: Color(0xFF3DDC97), fontWeight: FontWeight.w800)),
                    ],
                    const Spacer(),
                    if (back > 0 && paid[p.id]?['paidBy'] == null) FilledButton(onPressed: () => payMark(context, p, key, p.rupees(back)), child: Text(paid.containsKey(p.id) ? 'Change' : 'Mark paid')),
                  ]),
                ])),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text('The app counts it: gifts of a target + mic time. Only hosts. Nobody has to send you diamonds: every Monday the diamonds of a completed target go off the person\'s ID by themselves.', style: TextStyle(color: kSub, fontSize: 12)),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

/// every week by itself (owner 25 Dec): when the week is over and the target is complete, the diamonds of that target go off
/// the ID, once for each week, without waiting for Mark paid. The salary stays in 'Salary to pay' - it is counted from the gifts.
class SalaryCut {
  static String _k(String week) => 'salcut_$week';
  static bool _busy = false;

  static String _done = ''; // ID + week already looked at: the check every 10 minutes costs nothing

  static Future<void> run() async {
    final now = pkNow(), key = '${Me.shownId}_${dayKey(mondayOf(now, 0))}';
    if (_done == key || (now.weekday == 1 && now.hour == 0 && now.minute < 5)) return;
    if (_busy || Cloud.user == null || Me.isOwner || Me.shownId.isEmpty) return;
    _busy = true;
    try {
      final id = Me.shownId, uid = Cloud.user!.uid;
      await SalaryCfg.pull();
      final me = (await SalaryData.of([id])).first;
      for (var b = 1; b <= 6 && me.host; b++) {
        final week = dayKey(mondayOf(pkNow(), b));
        if (me.full(b) <= 0 || Me.opts[_k(week)] == true) continue;
        final ref = Cloud.db.collection('salarybill').doc('${id}_$week');
        final old = (await ref.get().timeout(const Duration(seconds: 12))).data();
        if (Cloud.user?.uid != uid || Me.shownId != id) return; // another ID logged in meanwhile
        if (old?['cut'] != null) continue;
        final dia = kWeekTargets[me.level(b)][0];
        final n = dia < Me.diamonds ? dia : Me.diamonds;
        Me.diaUsed += n;
        Me.opts[_k(week)] = true;
        await Me.save();
        Ledger.log('Diamonds', '$n diamonds taken off by the app: week of $week is over, target $dia complete. Salary: ${_usdt(me.full(b))}');
        await ref.set({'id': id, 'week': week, 'cut': n, 'cutAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      }
      final q = await Cloud.db.collection('salarybill').where('id', isEqualTo: id).get().timeout(const Duration(seconds: 12));
      for (final d in q.docs) {
        final b = d.data(), week = '${b['week']}';
        final dia = ((b['dia'] as num?) ?? 0).toInt();
        if (b['paid'] != true || dia <= 0 || b['cut'] != null || Me.opts[_k(week)] == true) continue;
        if (Cloud.user?.uid != uid || Me.shownId != id) return; // another ID logged in meanwhile
        final n = dia < Me.diamonds ? dia : Me.diamonds;
        Me.diaUsed += n;
        Me.opts[_k(week)] = true;
        await Me.save();
        Ledger.log('Diamonds', '$n diamonds taken off: salary of the week $week was paid (target $dia)');
        await d.reference.set({'cut': n, 'cutAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      }
      _done = key;
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  /// diamonds a salary is still counted from: this running week, and finished targets that are not paid yet. -1 = no answer
  static Future<int> held() async {
    await run();
    try {
      final me = (await SalaryData.of([Me.shownId])).first;
      final q = await Cloud.db.collection('salarybill').where('id', isEqualTo: Me.shownId).get().timeout(const Duration(seconds: 12));
      final paid = {for (final d in q.docs) if (d.data()['paid'] == true) '${d.data()['week']}'};
      var h = me.total(0);
      for (var b = 1; b <= 6; b++) {
        final week = dayKey(mondayOf(pkNow(), b));
        if (me.full(b) > 0 && !paid.contains(week) && Me.opts[_k(week)] != true) h += kWeekTargets[me.level(b)][0];
      }
      return h;
    } catch (_) {
      return -1;
    }
  }
}
