// Salary & target (owner 23 Dec, like the "Salary bill" / "BD center" he showed): everybody sees their OWN target and how
// much is left. Host: gifts + mic hours of the week; agent / BD / manager: also every host of the team; reseller: stock and
// sold; owner: everyone in one list and the Paid mark. Only Second for now (Mehfil pays by the day, lib/salary.dart).
// earn/<uid>.dd.<yyyymmdd> = gifts got that day, mictime/<uid>.d.<yyyymmdd> = seconds on a mic, teams/<id>.ids = my team,
// salarybill/<id>_<monday> = the owner's Paid mark.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'fx.dart' show ShinyLevelBar;
import 'guard.dart' show Guard;
import 'me.dart' show fmt, toast;
import 'owner.dart' show Owner, kChain;
import 'ownerplus.dart' show ResellerPage, can;
import 'salary.dart' show dayKey, hm;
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
  int got(int back) => _sum(gifts, mondayOf(DateTime.now(), back));
  int secs(int back) => _sum(mic, mondayOf(DateTime.now(), back));

  /// gifts above a COMPLETED target of the week before (gifts and mic time both done) go on into this week: 25K on the
  /// 20K target = this week starts with 5K. A week without a completed target gives nothing (owner 25 Dec).
  /// Counted from the week of Monday 21 Dec 2026.
  static final _first = DateTime(2026, 12, 21);
  final _carry = <DateTime, int>{};
  int carry(int back) {
    final m = mondayOf(DateTime.now(), back);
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
  double rupees(int back) {
    final l = level(back);
    return l < 0 || !timeOk(back) ? 0 : kWeekTargets[l][1] * _rate / 285;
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
    team = ((r['team'] as List?) ?? const []).whereType<Map>().toList();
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
          for (final x in ((d?['ids'] as List?) ?? const [])) {
            final k = '$x';
            if (all.containsKey(k)) continue;
            all[k] = '${roles[k] ?? ''}';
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
      Text(back == 0 ? (next == null ? 'All targets reached' : 'Target: ${fmt(next[0])} gifts  =  ${_rs(next[1] * _rate / 285)}') : 'Gifts of that week',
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
        Text(pay > 0 ? '${_rs(pay)}  (\$${(pay / _rate).toStringAsFixed(2)})' : 'Rs 0', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF3DDC97))),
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
    final mon = mondayOf(DateTime.now(), back);
    final end = DateTime(mon.year, mon.month, mon.day + 7).difference(DateTime.now());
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
          if (me != null && !(mine && Me.isOwner)) _WeekCard(me!, back),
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

  Future<void> _pay(BuildContext context, String key, double rs) async {
    final how = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(14), child: Text('${_rs(rs)} paid to ID ${p.id} - how?', style: const TextStyle(fontWeight: FontWeight.w900))),
          for (final m in const ['JazzCash', 'Easypaisa', 'Bank', 'USDT', 'PayPal', 'Coins', 'Not paid (take the mark off)']) ListTile(title: Text(m), onTap: () => Navigator.pop(c, m)),
        ]),
      ),
    );
    if (how == null) return;
    try {
      final ref = Cloud.db.collection('salarybill').doc('${p.id}_$key');
      if (how.startsWith('Not paid')) {
        await ref.delete();
      } else {
        await ref.set({'id': p.id, 'name': p.name, 'week': key, 'rs': rs, 'method': how, 'paid': true, 'at': FieldValue.serverTimestamp()});
      }
    } catch (_) {
      if (context.mounted) toast(context, 'Not saved - try again');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Salary bill')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('salarybill').where('id', isEqualTo: p.id).snapshots(),
          builder: (_, s) {
            final paid = {for (final d in s.data?.docs ?? const []) (d.data()['week'] ?? '').toString(): d.data()};
            final now = DateTime.now();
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
    final mon = mondayOf(DateTime.now(), back);
    final done = bill?['paid'] == true;
    final rs = done ? ((bill?['rs'] as num?) ?? 0).toDouble() : p.rupees(back);
    final state = done ? 'Salary paid' : (back == 0 ? 'Week is running' : (rs > 0 ? 'Waiting for payment' : 'Target not reached'));
    return _card(Column(children: [
      Row(children: [
        Container(width: 5, height: 20, decoration: BoxDecoration(color: const Color(0xFF2ED8C3), borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Text('${_dm(mon)} - ${_dm(DateTime(mon.year, mon.month, mon.day + 6))}  ${mon.year}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF9CC2FF))),
      ]),
      const SizedBox(height: 14),
      const Text('Salary of the week', style: TextStyle(color: kSub, fontSize: 12)),
      const SizedBox(height: 4),
      Text('${_rs(rs)}  (\$${(rs / _rate).toStringAsFixed(2)})', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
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
      if (Me.isOwner && back > 0 && (rs > 0 || done))
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: FilledButton(onPressed: () => _pay(context, dayKey(mon), rs), child: Text(done ? 'Change the mark' : 'Mark paid')),
        ),
    ]));
  }
}
