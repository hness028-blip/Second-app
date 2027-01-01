// Salary in USDT (owner 25 Dec): on Monday a host sees what the finished week made in dollars and sends that salary to a
// reseller or to the owner, who pays it out. Never to another host. A reseller sees who sent what and marks it paid; the
// owner sees what he owes each reseller and settles it.
// salarybill/<id>_<week>: rs, usdt, dia, to, toName, st = sent / done, owe = the owner still owes it to the reseller.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'dm.dart' show openDm;
import 'notes.dart';
import 'guard.dart' show Guard;
import 'owner.dart' show Owner;
import 'ledger.dart' show Ledger;
import 'me.dart' show toast;
import 'salary.dart' show dayKey, pkNow;
import 'salarypanel.dart' show PersonWeek, SalaryCfg, SalaryData, kWeekTargets, mondayOf, usdtOf;
import 'state.dart';
import 'ui.dart';

const kSellerPosts = ['Super Reseller', 'Reseller', 'Sub Reseller'];
CollectionReference<Map<String, dynamic>> get _bills => Cloud.db.collection('salarybill');

Widget _box(Widget w) => Container(
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18)), child: w);

Future<bool> _sure(BuildContext context, String t) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(backgroundColor: kCard, content: Text(t), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Yes')),
      ]),
    ) ==
    true;

/// host: my finished weeks in USDT, and who shall pay them
class SalarySendPage extends StatefulWidget {
  const SalarySendPage({super.key});
  @override
  State<SalarySendPage> createState() => _SalarySendPageState();
}

class _SalarySendPageState extends State<SalarySendPage> {
  PersonWeek? me;
  List<(String, String, String)> who = []; // ID, name, post
  String err = '', to = '143';
  bool loading = true, busy = false;
  late final bills = _bills.where('id', isEqualTo: Me.shownId).snapshots();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await SalaryCfg.pull();
      me = (await SalaryData.of([Me.shownId])).first;
      final q = await Cloud.db.collection('pub').where('roles', arrayContainsAny: kSellerPosts).limit(100).get().timeout(const Duration(seconds: 15));
      who = [
        for (final d in q.docs)
          if (d.id != Me.shownId && d.id != '143')
            (d.id, '${d.data()['name'] ?? ''}', kSellerPosts.firstWhere((r) => ((d.data()['roles'] as List?) ?? const []).contains(r), orElse: () => 'Reseller'))
      ];
      err = '';
    } catch (_) {
      err = 'No answer from the server - open this page again';
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _send(List<int> weeks) async {
    final p = me!;
    final name = to == '143' ? 'the owner' : who.firstWhere((e) => e.$1 == to).$2;
    final sum = weeks.fold<double>(0, (a, b) => a + p.rupees(b));
    if (!await _sure(context, 'Send your salary of ${usdtOf(sum)} to $name (ID $to)? You get the money from this person.')) return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      await Cloud.db.runTransaction((t) async {
        final refs = [for (final b in weeks) _bills.doc('${Me.shownId}_${dayKey(mondayOf(pkNow(), b))}')];
        final now = [for (final r in refs) (await t.get(r)).data()];
        if (now.any((d) => d?['paid'] == true || d?['st'] == 'sent')) throw 'This salary was already sent or paid';
        for (var i = 0; i < refs.length; i++) {
          final b = weeks[i];
          t.set(refs[i], {
            'id': Me.shownId, 'name': Me.name, 'week': dayKey(mondayOf(pkNow(), b)), 'rs': p.rupees(b), 'usdt': p.rupees(b) / SalaryCfg.rate,
            'dia': kWeekTargets[p.level(b)][0], 'to': to, 'toName': to == '143' ? 'Owner' : name, 'st': 'sent', 'owe': to != '143', 'sentAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }).timeout(const Duration(seconds: 20));
      final no = Ledger.log('Salary', 'Salary of ${usdtOf(sum)} sent to $name (ID $to), ${weeks.length} week(s). Waiting for the payment', who: [to]);
      unawaited(sendNote(Sec.salary, to, to == '143' ? '' : name,
          '💵 I sent you my salary: ${usdtOf(sum)}\nID ${Me.shownId}\nReceipt: $no\n${to == '143' ? 'Me > All staff > Salary to pay' : 'Me > Salaries sent to me: pay, then tap I paid'}'));
      // the owner sees who asked whom for his money (1 Jan)
      if (to != '143') unawaited(sendNote(Sec.salary, '143', '', '${Me.name} (ID ${Me.shownId}) sent a salary of ${usdtOf(sum)} to $name (ID $to)\n$name pays it and taps I paid\nReceipt: $no', quiet: true));
      if (mounted) toast(context, 'Sent. Receipt $no');
    } catch (e) {
      if (mounted) toast(context, e is String ? e : 'Not sent - try again');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('My salary (USDT)')),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : err.isNotEmpty || me == null
                ? Center(child: Text(err, style: const TextStyle(color: kGold)))
                : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: bills,
                    builder: (_, s) {
                      if (s.hasError) return const Center(child: Text('Not loaded - open this page again', style: TextStyle(color: kGold)));
                      if (!s.hasData) return const Center(child: CircularProgressIndicator());
                      final d = {for (final x in s.data!.docs) '${x.data()['week']}': x};
                      String k(int b) => dayKey(mondayOf(pkNow(), b));
                      final free = [
                        for (var b = 1; b <= 8; b++)
                          if (me!.rupees(b) > 0 && d[k(b)]?.data()['paid'] != true && d[k(b)]?.data()['st'] != 'sent') b
                      ];
                      final sum = free.fold<double>(0, (a, b) => a + me!.rupees(b));
                      final old = [for (final x in s.data!.docs) if (x.data()['paid'] == true || x.data()['st'] == 'sent') x]
                        ..sort((a, b) => '${b.data()['week']}'.compareTo('${a.data()['week']}'));
                      return ListView(padding: const EdgeInsets.only(top: 14, bottom: 30), children: [
                        _box(Column(children: [
                          const Text('Salary you can send now', style: TextStyle(color: kSub)),
                          Text(usdtOf(sum), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: Color(0xFF3DDC97))),
                          const Text('A week closes on Sunday at 12 at night. On Monday its salary is here.', textAlign: TextAlign.center, style: TextStyle(color: kSub, fontSize: 12)),
                        ])),
                        if (sum > 0) ...[
                          const Padding(padding: EdgeInsets.fromLTRB(16, 4, 16, 6), child: Text('Who shall pay you?', style: TextStyle(fontWeight: FontWeight.w900))),
                          for (final w in [('143', 'Owner', ''), ...who])
                            ListTile(
                              leading: Icon(to == w.$1 ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: kGold),
                              title: Text(w.$2, style: const TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text('ID ${w.$1}  ${w.$3}', style: const TextStyle(color: kSub, fontSize: 12)),
                              onTap: () => setState(() => to = w.$1),
                            ),
                          Padding(
                              padding: const EdgeInsets.all(14),
                              child: FilledButton.icon(
                                  onPressed: busy ? null : () => _send(free), icon: const Icon(Icons.send_rounded), label: Text(busy ? 'Sending...' : 'Send ${usdtOf(sum)}'))),
                        ],
                        for (final x in old)
                          _box(Row(children: [
                            Expanded(
                                child: Text('Week ${x.data()['week']}\n${usdtOf((x.data()['rs'] as num?) ?? 0)}${'${x.data()['to'] ?? ''}'.isEmpty ? '' : ' to ${x.data()['toName']} (ID ${x.data()['to']})'}',
                                    style: const TextStyle(fontWeight: FontWeight.w700))),
                            if (x.data()['paid'] == true)
                              const Text('PAID', style: TextStyle(color: Color(0xFF3DDC97), fontWeight: FontWeight.w900))
                            else
                              TextButton(onPressed: () => _back(x.reference, x.data()), child: const Text('Waiting\nTake back', textAlign: TextAlign.center)),
                          ])),
                      ]);
                    },
                  ),
      );

  Future<void> _back(DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> d) async {
    if (!await _sure(context, 'Take this salary back from ${d['toName']}? Only when you did not get the money.')) return;
    try {
      await Cloud.db.runTransaction((t) async {
        final n = (await t.get(ref)).data();
        if (n?['paid'] == true) throw 'It is already marked as paid';
        t.set(ref, {'st': '', 'to': '', 'toName': '', 'owe': false}, SetOptions(merge: true));
      });
      Ledger.log('Salary', 'Salary of week ${d['week']} (${usdtOf((d['rs'] as num?) ?? 0)}) taken back from ${d['toName']} (ID ${d['to']})', who: ['${d['to']}']);
      unawaited(sendNote(Sec.salary, '${d['to']}', '${d['toName']}', 'I took back my salary of week ${d['week']} (${usdtOf((d['rs'] as num?) ?? 0)}). Do not pay it.'));
    } catch (e) {
      if (mounted) toast(context, e is String ? e : 'Not done - try again');
    }
  }
}

/// reseller: salaries hosts sent to me
class SalaryInPage extends StatelessWidget {
  const SalaryInPage({super.key});

  Future<void> _paid(BuildContext context, DocumentReference<Map<String, dynamic>> ref, Map<String, dynamic> d) async {
    // the amount is counted again here from the gifts, so nobody can send a wrong number
    double real;
    try {
      await SalaryCfg.pull();
      final p = (await SalaryData.of(['${d['id']}'], roles: {'${d['id']}': 'Host'})).first;
      real = 0;
      for (var b = 1; b <= 12; b++) {
        if (dayKey(mondayOf(pkNow(), b)) == '${d['week']}') real = p.rupees(b);
      }
    } catch (_) {
      if (context.mounted) toast(context, 'No answer from the server - try again');
      return;
    }
    if (!context.mounted) return;
    final rs = ((d['rs'] as num?) ?? 0).toDouble();
    if (rs > real + 1) {
      toast(context, 'STOP: the app counts ${usdtOf(real)} for this week, not ${usdtOf(rs)}. Do not pay - ask the owner');
      Ledger.log('Salary', 'WRONG AMOUNT: ${d['name']} (ID ${d['id']}) sent ${usdtOf(rs)}, the app counts ${usdtOf(real)}, week ${d['week']}', who: ['${d['id']}']);
      return;
    }
    if (!await _sure(context, 'Did you really pay ${usdtOf(rs)} to ${d['name']} (ID ${d['id']})?')) return;
    try {
      await Cloud.db.runTransaction((t) async {
        final n = (await t.get(ref)).data();
        if (n?['to'] != Me.shownId || n?['st'] != 'sent' || n?['paid'] == true) throw 'The host took it back, or it is paid already';
        t.set(ref, {'paid': true, 'st': 'done', 'method': 'by ${Me.name}', 'paidBy': Me.shownId, 'at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      });
      final no = Ledger.log('Salary', 'SALARY PAID: ${usdtOf(rs)} to ${d['name']} (ID ${d['id']}), week ${d['week']}, paid by ${Me.name} (ID ${Me.shownId})', who: ['${d['id']}']);
      unawaited(sendNote(Sec.salary, '${d['id']}', '${d['name']}', '✅ I paid your salary: ${usdtOf(rs)}, week ${d['week']}\nReceipt: $no\nIf you did not get it, write a complaint in Official.'));
    } catch (e) {
      if (context.mounted) toast(context, e is String ? e : 'Not saved - try again');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Salaries sent to me')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _bills.where('to', isEqualTo: Me.shownId).snapshots(),
          builder: (_, s) {
            if (s.hasError) return const Center(child: Text('Not loaded - open this page again', style: TextStyle(color: kGold)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final l = [...s.data!.docs]..sort((a, b) => a.data()['paid'] == b.data()['paid'] ? '${b.data()['week']}'.compareTo('${a.data()['week']}') : (a.data()['paid'] == true ? 1 : -1));
            double sum(bool Function(Map d) f) => l.where((x) => f(x.data())).fold<double>(0, (a, x) => a + ((x.data()['rs'] as num?) ?? 0));
            return ListView(padding: const EdgeInsets.only(top: 14, bottom: 30), children: [
              _box(Text('You still pay to hosts: ${usdtOf(sum((d) => d['paid'] != true))}\nThe owner owes you: ${usdtOf(sum((d) => d['paid'] == true && d['owe'] == true))}',
                  style: const TextStyle(fontWeight: FontWeight.w900, height: 1.6))),
              if (l.isEmpty) const Padding(padding: EdgeInsets.all(26), child: Center(child: Text('No host sent you a salary yet', style: TextStyle(color: kSub)))),
              for (final x in l)
                _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${x.data()['name']}  ID ${x.data()['id']}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  Text('Week ${x.data()['week']}', style: const TextStyle(color: kSub, fontSize: 12)),
                  Row(children: [
                    Expanded(child: Text(usdtOf((x.data()['rs'] as num?) ?? 0), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF3DDC97)))),
                    IconButton(onPressed: () => openDm(context, id: '${x.data()['id']}', name: '${x.data()['name']}'), icon: const Icon(Icons.chat_bubble_rounded, color: kGold)),
                    if (x.data()['paid'] == true)
                      Text(x.data()['owe'] == true ? 'PAID' : 'SETTLED', style: const TextStyle(color: Color(0xFF3DDC97), fontWeight: FontWeight.w900))
                    else
                      FilledButton(onPressed: () => _paid(context, x.reference, x.data()), child: const Text('I paid')),
                  ]),
                ])),
            ]);
          },
        ),
      );
}

/// owner: what I owe each reseller for salaries they paid
class SellerOwedPage extends StatelessWidget {
  const SellerOwedPage({super.key});

  /// the owner pays a reseller back in COINS (owner 25 Dec): they go into the selling stock, and the salaries are settled
  Future<void> _settle(BuildContext context, String id, String name, List<QueryDocumentSnapshot<Map<String, dynamic>>> l, double rs) async {
    // his reseller rate: Rs 1,000 = 5,650 coins. He can change the number for each one
    final ctl = TextEditingController(text: '${(rs * 5.65).round()}');
    final n = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text('Coins for $name'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${usdtOf(rs)} for ${l.length} salaries (Rs ${rs.round()}).\nReseller rate: Rs 1,000 = 5,650 coins. The coins go into the selling stock of ID $id.'),
          const SizedBox(height: 10),
          TextField(controller: ctl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Coins', filled: true)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, int.tryParse(ctl.text.replaceAll(',', '').trim()) ?? 0), child: const Text('Give coins')),
        ],
      ),
    );
    if (n == null || n <= 0 || !context.mounted) return;
    Future<void> owe(bool v) => Cloud.db.runTransaction((t) async {
          if (!v) {
            for (final x in l) {
              if ((await t.get(x.reference)).data()?['owe'] != true) throw 'Already settled';
            }
          }
          for (final x in l) {
            t.set(x.reference, {'owe': v, if (!v) 'settledCoins': n, if (!v) 'settledAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
          }
        }).timeout(const Duration(seconds: 20));
    try {
      await owe(false); // first closed, then paid: two taps can never give the coins twice
    } catch (e) {
      if (context.mounted) toast(context, e is String ? e : 'Not saved - no coins were given, try again');
      return;
    }
    Map r;
    try {
      r = await Guard.post('/ban/rstock', {'pass': Owner.pass, 'rid': id, 'add': n});
    } catch (_) {
      r = const {'error': 'no answer from the server'};
    }
    if (r['ok'] != true) {
      await owe(true).catchError((_) {});
      if (context.mounted) {
        showDialog(
            context: context,
            builder: (c) => AlertDialog(
                backgroundColor: kCard,
                title: const Text('Not settled'),
                content: Text('${r['error'] ?? 'error'}\n\nLook at the stock of ID $id (Owner Panel > Resellers) before you try again.')));
      }
      return;
    }
    final no = Ledger.log('Salary', 'SETTLED: $n coins into the stock of reseller $name (ID $id) for ${l.length} salaries, ${usdtOf(rs)}', who: [id]);
    unawaited(sendNote(Sec.salary, id, name, '✅ Settled: $n coins are in your selling stock for ${l.length} salaries you paid (${usdtOf(rs)}).\nReceipt: $no'));
    if (context.mounted) toast(context, 'Done: $n coins given');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Resellers who paid salaries')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _bills.where('owe', isEqualTo: true).snapshots(),
          builder: (_, s) {
            if (s.hasError) return const Center(child: Text('Not loaded - open this page again', style: TextStyle(color: kGold)));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final by = <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
            for (final x in s.data!.docs) {
              by.putIfAbsent('${x.data()['to']}', () => []).add(x);
            }
            double sum(Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> l) => l.fold<double>(0, (a, x) => a + ((x.data()['rs'] as num?) ?? 0));
            return ListView(padding: const EdgeInsets.only(top: 14, bottom: 30), children: [
              if (by.isEmpty) const Padding(padding: EdgeInsets.all(26), child: Center(child: Text('Nothing to settle', style: TextStyle(color: kSub)))),
              for (final e in by.entries)
                Builder(builder: (_) {
                  final done = e.value.where((x) => x.data()['paid'] == true).toList(), wait = e.value.where((x) => x.data()['paid'] != true).toList();
                  final name = '${e.value.first.data()['toName']}';
                  return _box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$name  ID ${e.key}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    for (final x in [...done, ...wait])
                      Text('${x.data()['name']} (ID ${x.data()['id']})  week ${x.data()['week']}  ${usdtOf((x.data()['rs'] as num?) ?? 0)}  ${x.data()['paid'] == true ? 'paid' : 'not paid yet'}',
                          style: const TextStyle(color: kSub, fontSize: 12.5, height: 1.5)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Expanded(child: Text('You owe: ${usdtOf(sum(done))}', style: const TextStyle(color: Color(0xFF3DDC97), fontWeight: FontWeight.w900))),
                      if (done.isNotEmpty) FilledButton(onPressed: () => _settle(context, e.key, name, done, sum(done)), child: const Text('Give coins')),
                    ]),
                  ]));
                }),
            ]);
          },
        ),
      );
}
