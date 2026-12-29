// Mic time (how long a person sat on a mic: today / this week, with the WEEKLY salary target - owner 23 Dec: no month) and
// sending salary (diamonds) to the owner or an official coin seller, who pays it out.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'fx.dart' show ShinyLevelBar;
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'flavor.dart';
import 'me.dart' show fmt;
import 'ownerplus.dart' show AppCfg;
import 'salarypanel.dart' show weekMicTarget;
import 'saver.dart' show MicWait;
import 'state.dart';
import 'ui.dart';

/// the salary clock: Pakistan time for everybody, so a week closes at the same moment on every phone (owner 27 Dec)
DateTime pkNow() {
  final u = DateTime.now().toUtc().add(const Duration(hours: 5));
  return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
}

String dayKey([DateTime? d]) {
  final x = d ?? pkNow();
  return '${x.year}${x.month.toString().padLeft(2, '0')}${x.day.toString().padLeft(2, '0')}';
}

/// mic time goes up 5 minutes at a time (it was one write every minute for everybody on a mic: the biggest part of the
/// daily limit). The rest goes up when I leave the mic or the app goes to the background.
final _micWait = MicWait((uid, days) {
  Cloud.db.collection('mictime').doc(uid).set({
    'd': {for (final e in days.entries) e.key: FieldValue.increment(e.value)},
    'total': FieldValue.increment(days.values.fold<int>(0, (a, b) => a + b)),
    if (Cloud.user?.uid == uid) 'sid': Me.shownId,
    if (Cloud.user?.uid == uid) 'name': Me.name,
  }, SetOptions(merge: true)).catchError((_) {});
});

/// called every 60 s while I sit on a mic
void addMicMinute() {
  final u = Cloud.user?.uid;
  if (u != null) _micWait.add(u, dayKey(), 60);
}

/// what still waits on the phone goes up now
Future<void> flushMicTime() async {
  if (Cloud.user != null) await _micWait.flush();
}

String hm(int secs) => '${secs ~/ 3600}h ${(secs % 3600) ~/ 60}m';

/// owner's targets (Control can put micDayMin / micDays in the app config); defaults 120 min a day, 5 days a week
/// (an old monthly number, like 20 days, counts as a quarter of it for each week)
int get _dayTarget => ((AppCfg.c['micDayMin'] as num?)?.toInt() ?? 120) * 60;
/// owner 23 Dec: only a BD is paid every MONTH (with the props pack, lib/bdreward.dart); agents and hosts every WEEK
const _monthRoles = ['Super BD', 'BD'];
bool get paidMonthly => Me.roles.any(_monthRoles.contains) || _monthRoles.contains(Me.role);
String get salaryWhen => paidMonthly ? 'BD salary is paid monthly, together with the BD reward (Rewards > BD).' : kVibe ? 'Agent and host salary is paid DAILY: a day counts when its mic time is complete.' : 'Agent and host salary is paid weekly (Monday to Sunday).';
int get _monthDays {
  final v = (AppCfg.c['micDays'] as num?)?.toInt() ?? 20;
  return v > 7 ? v : v * 4;
}

class MicTimePage extends StatelessWidget {
  final String uid;
  final String title;
  const MicTimePage({super.key, this.uid = '', this.title = 'My mic time'});

  @override
  Widget build(BuildContext context) {
    if (uid.isEmpty) flushMicTime(); // my own page shows every minute
    final u = uid.isEmpty ? (Cloud.user?.uid ?? '') : uid;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: Cloud.db.collection('mictime').doc(u).snapshots(),
        builder: (_, s) {
          final d = ((s.data?.data() ?? {})['d'] as Map?) ?? const {};
          int sec(String k) => (d[k] as num?)?.toInt() ?? 0;
          final now = pkNow();
          final today = sec(dayKey(now));
          // another person's page (owner) shows both; my own only the one I am paid by
          final showMonth = uid.isNotEmpty || paidMonthly, showWeek = uid.isNotEmpty || !paidMonthly;
          var month = 0, monthDays = 0;
          for (var i = 1; i <= now.day; i++) {
            final v = sec(dayKey(DateTime(now.year, now.month, i)));
            month += v;
            if (v >= _dayTarget) monthDays++;
          }
          var week = 0;
          // the salary week: Monday to Sunday
          for (var i = 0; i < now.weekday; i++) {
            final v = sec(dayKey(DateTime(now.year, now.month, now.day - i)));
            week += v;
          }
          Widget bar(String t, int v, int target, String txt) => Card(
                color: kCard,
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text(txt, style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ShinyLevelBar(value: (target <= 0 ? 0 : (v / target).clamp(0.0, 1.0)).toDouble(), level: 60, height: (10).toDouble()),
                    ),
                  ]),
                ),
              );
          return ListView(children: [
            if (showMonth || kVibe)
              bar('Today on mic', today, _dayTarget, '${hm(today)} of ${hm(_dayTarget)} target${today >= _dayTarget ? '  -  done!' : ''}')
            else
              bar('Today on mic', today, weekMicTarget, hm(today)),
            // owner 23 Dec: 4 hours in the whole week, no matter on which days
            if (showWeek && !kVibe) bar('This week', week, weekMicTarget, '${hm(week)} of ${hm(weekMicTarget)}${week >= weekMicTarget ? '  -  done!' : '  -  ${hm(weekMicTarget - week)} left'}'),
            // Mehfil: salary by the DAY (owner 23 Dec) - the days before today, each complete or not
            if (showWeek && kVibe)
              Card(
                color: kCard,
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Column(children: [
                  const ListTile(dense: true, title: Text('Daily salary - last 7 days', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
                  for (var i = 1; i <= 7; i++)
                    Builder(builder: (_) {
                      final day = DateTime(now.year, now.month, now.day - i);
                      final v = sec(dayKey(day));
                      final ok = v >= _dayTarget;
                      return ListTile(
                        dense: true,
                        leading: Icon(ok ? Icons.check_circle_rounded : Icons.cancel_outlined, color: ok ? const Color(0xFF3DDC97) : kSub),
                        title: Text('${day.day}/${day.month}/${day.year}'),
                        subtitle: Text(ok ? 'Complete - salary day' : 'Not complete', style: const TextStyle(color: kSub)),
                        trailing: Text(hm(v), style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
                      );
                    }),
                ]),
              ),
            if (showMonth) bar('Valid days this month', monthDays, _monthDays, '$monthDays of $_monthDays days (a day counts at ${hm(_dayTarget)})'),
            if (showMonth) bar('This month', month, _dayTarget * _monthDays, '${hm(month)} of ${hm(_dayTarget * _monthDays)} target'),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text('${uid.isEmpty ? '$salaryWhen ' : ''}Time counts while you sit on a mic in any room (one minute at a time).', style: const TextStyle(color: kSub)),
            ),
          ]);
        },
      ),
    );
  }
}

/// send my salary (diamonds) to the owner or an official coin seller - the owner is always first
class SendSalaryPage extends StatefulWidget {
  const SendSalaryPage({super.key});
  @override
  State<SendSalaryPage> createState() => _SendSalaryPageState();
}

class _SendSalaryPageState extends State<SendSalaryPage> {
  final amt = TextEditingController();

  Future<void> _send(Map x) async {
    final n = int.tryParse(amt.text.trim()) ?? 0;
    if (n <= 0 || n > Me.diamonds) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Put an amount up to ${Me.diamonds} (${fmt(Me.diamonds)}) diamonds')));
      return;
    }
    try {
      await Cloud.db.collection('salaryreq').add({
        'from': Me.name,
        'fromSid': Me.shownId,
        'uid': Cloud.user?.uid ?? '',
        'to': (x['name'] ?? '').toString(),
        'toSid': (x['id'] ?? '').toString(),
        'diamonds': n,
        'status': 'new',
        'at': FieldValue.serverTimestamp(),
      });
      setState(() => Me.diaUsed += n);
      await Me.save();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$n diamonds sent to ${x['name']} (ID ${x['id']})')));
      var ph = (x['phone'] ?? '').toString().replaceAll(RegExp(r'[^0-9]'), '');
      if (ph.startsWith('0')) ph = '92${ph.substring(1)}';
      if (ph.isNotEmpty) {
        launchUrl(Uri.parse('https://wa.me/$ph?text=${Uri.encodeComponent('Salary: I sent $n diamonds to you from ID ${Me.shownId}')}'),
            mode: LaunchMode.externalApplication);
      }
      amt.clear();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sellers = ((AppCfg.c['sellers'] as List?) ?? const []).whereType<Map>().where((x) => (x['id'] ?? '').toString() != '143').toList();
    final list = [
      {'name': 'App owner', 'id': '143', 'pin': true}, // only his ID, never a number
      ...sellers,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Send salary')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Text('Your diamonds: ${fmt(Me.diamonds)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kGold)),
        const SizedBox(height: 8),
        TextField(controller: amt, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'How many diamonds to send')),
        const SizedBox(height: 8),
        Text(salaryWhen, style: const TextStyle(color: kSub)),
        const SizedBox(height: 8),
        const Text('Send to (they pay you out):', style: TextStyle(color: kSub)),
        for (final x in list)
          Card(
            color: kCard,
            child: ListTile(
              leading: Icon(x['pin'] == true ? Icons.push_pin_rounded : Icons.verified_rounded, color: kGold),
              title: Text((x['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('ID ${x['id'] ?? ''}', style: const TextStyle(color: kSub)),
              trailing: FilledButton(onPressed: () => _send(x), child: const Text('Send')),
            ),
          ),
      ]),
    );
  }
}

/// owner: every salary request (who sent how many diamonds to whom)
class SalaryRequestsPage extends StatelessWidget {
  const SalaryRequestsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Salary requests')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: Cloud.db.collection('salaryreq').orderBy('at', descending: true).limit(300).snapshots(),
          builder: (_, s) {
            final docs = s.data?.docs ?? const [];
            if (docs.isEmpty) return const Center(child: Text('No salary requests', style: TextStyle(color: kSub)));
            return ListView(children: [
              for (final r in docs)
                ListTile(
                  title: Text('${r['from']} (ID ${r['fromSid']}) -> ${r['to']} (ID ${r['toSid']})'),
                  subtitle: Text('${fmt(int.tryParse('${r['diamonds']}') ?? 0)} diamonds  ·  ${r['status']}', style: const TextStyle(color: kSub)),
                  trailing: r['status'] == 'paid'
                      ? const Icon(Icons.check_circle_rounded, color: Colors.green)
                      : TextButton(onPressed: () => r.reference.update({'status': 'paid'}), child: const Text('Mark paid')),
                ),
            ]);
          },
        ),
      );
}
