// Owner only: everyone who has a power (given by the owner or passed on by staff), with ID, name, Gmail and who
// gave it - keep, change or end any of them (owner 21 Dec). Users never see any of this.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart' show Guard;
import 'owner.dart' show Owner, kStaffRoles;
import 'powers.dart' show PowerPicker;
import 'privinfo.dart' show PrivInfo;
import 'ui.dart';

class StaffPowersPage extends StatefulWidget {
  final String pass;
  const StaffPowersPage({super.key, this.pass = ''});
  @override
  State<StaffPowersPage> createState() => _StaffPowersPageState();
}

class _Row {
  final String id, by;
  final List<String> roles;
  String name = '', mail = '', seen = '', uid = '', dev = '', model = '', phone = '';
  List<String> same = []; // every ID on the same phone
  _Row(this.id, this.roles, this.by);
}

class _StaffPowersPageState extends State<StaffPowersPage> {
  List<_Row> rows = [];
  String pass = '', err = '', q = '', only = '';
  bool loading = true;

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
      if (pass.isEmpty) {
        pass = widget.pass.isNotEmpty ? widget.pass : ((await SharedPreferences.getInstance()).getString('banPass') ?? Owner.pass);
      }
      final a = await Guard.post('/ban/staff', {'pass': pass}).timeout(const Duration(seconds: 15));
      if (a['ok'] != true) throw a['error'] ?? 'Error';
      Map by = const {};
      try {
        by = ((await Guard.post('/ban/teamlog', {'pass': pass}))['by'] as Map?) ?? const {};
      } catch (_) {}
      final out = <_Row>[];
      ((a['staff'] as Map?) ?? const {}).forEach((k, v) {
        final roles = v.toString().split(', ').where((e) => e.isNotEmpty).toList();
        if (roles.isNotEmpty) out.add(_Row(k.toString(), roles, (by[k] ?? '').toString()));
      });
      int rank(_Row r) {
        final i = kStaffRoles.indexOf(r.roles.first);
        return i < 0 ? 99 : i;
      }
      out.sort((x, y) => rank(x).compareTo(rank(y)));
      Map<String, Map<String, dynamic>> priv = const {};
      try {
        priv = await PrivInfo.all(pass);
      } catch (_) {}
      // names + phones: 30 IDs per question
      for (var i = 0; i < out.length; i += 30) {
        final part = out.sublist(i, i + 30 > out.length ? out.length : i + 30);
        final ids = [for (final r in part) r.id];
        for (final field in const ['sid', 'uid']) {
          try {
            final s = await Cloud.db.collection('uinfo').where(field, whereIn: ids).get().timeout(const Duration(seconds: 12));
            for (final d in s.docs) {
              final m = d.data();
              for (final r in part) {
                if (r.id != '${m[field]}' || r.uid.isNotEmpty) continue;
                r.name = '${m['name'] ?? ''}';
                r.uid = '${m['uid'] ?? d.id}';
                r.mail = '${priv[r.uid]?['email'] ?? m['email'] ?? ''}';
                r.dev = '${m['dev'] ?? ''}';
                r.model = '${m['model'] ?? ''}';
                final t = m['seen'];
                if (t is num && t > 0) r.seen = DateTime.fromMillisecondsSinceEpoch(t.toInt()).toString().substring(0, 16);
              }
            }
          } catch (_) {}
        }
        // all IDs that log in on the same phone
        final devs = {for (final r in part) if (r.dev.isNotEmpty) r.dev}.toList();
        if (devs.isNotEmpty) {
          try {
            final s = await Cloud.db.collection('uinfo').where('dev', whereIn: devs).get().timeout(const Duration(seconds: 12));
            for (final r in part.where((r) => r.dev.isNotEmpty)) {
              r.same = [for (final d in s.docs) if (d.data()['dev'] == r.dev) '${d.data()['sid']} ${d.data()['name'] ?? ''}'.trim()];
            }
          } catch (_) {}
        }
        // phone numbers people wrote themselves (server, owner password)
        try {
          final x = await Guard.post('/ban/phones', {'pass': pass, 'ids': [for (final r in part) r.uid.isEmpty ? r.id : r.uid]});
          final m = (x['phones'] as Map?) ?? const {};
          for (final r in part) {
            r.phone = '${m[r.uid.isEmpty ? r.id : r.uid] ?? ''}';
          }
        } catch (_) {}
        for (final r in part.where((r) => r.name.isEmpty)) {
          try {
            r.name = '${(await Cloud.db.collection('pub').doc(r.id).get()).data()?['name'] ?? ''}';
          } catch (_) {}
        }
      }
      rows = out;
    } catch (e) {
      err = 'Could not load: $e';
    }
    if (mounted) setState(() => loading = false);
  }

  void _say(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _end(_Row r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('End powers of ${r.name.isEmpty ? 'ID ${r.id}' : r.name}?'),
        content: Text('ID ${r.id} loses: ${r.roles.join(', ')}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD9443B)),
              onPressed: () => Navigator.pop(c, true),
              child: const Text('End')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final x = await Guard.post('/ban/role', {'pass': pass, 'id': r.id, 'roles': const <String>[]});
      if (x['ok'] != true) {
        _say('Not done: ${x['error'] ?? 'Error'}');
        return;
      }
      Cloud.db.collection('pub').doc(r.id).set({'roles': const <String>[]}, SetOptions(merge: true)).catchError((_) {});
      _say('Done - ID ${r.id} has no power now');
      await _load();
    } catch (_) {
      _say('Not done - no internet');
    }
  }

  void _change(_Row r) {
    final ctl = TextEditingController(text: r.id);
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  appBar: AppBar(title: Text(r.name.isEmpty ? 'ID ${r.id}' : '${r.name}  -  ${r.id}')),
                  body: ListView(padding: const EdgeInsets.all(16), children: [PowerPicker(idCtl: ctl, pass: () => pass)]),
                ))).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final t = q.trim().toLowerCase();
    final count = <String, int>{};
    for (final r in rows) {
      for (final x in r.roles) {
        count[x] = (count[x] ?? 0) + 1;
      }
    }
    final show = rows.where((r) => (only.isEmpty || r.roles.contains(only)) && (t.isEmpty || '${r.id} ${r.name} ${r.mail} ${r.phone}'.toLowerCase().contains(t))).toList();
    // one category under the other, highest power first; a person stands under the highest power they have
    final lines = <Object>[];
    if (only.isNotEmpty) {
      lines
        ..add('$only (${show.length})')
        ..addAll(show);
    } else {
      for (final k in kStaffRoles) {
        final g = show.where((r) => r.roles.first == k).toList();
        if (g.isEmpty) continue;
        lines
          ..add('$k (${g.length})')
          ..addAll(g);
      }
      final rest = show.where((r) => !kStaffRoles.contains(r.roles.first)).toList();
      if (rest.isNotEmpty) {
        lines
          ..add('Other (${rest.length})')
          ..addAll(rest);
      }
    }
    return Scaffold(
      appBar: AppBar(title: Text('People with powers (${rows.length})'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'ID, name, Gmail or number'),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
            for (final x in ['', ...kStaffRoles.where(count.containsKey)])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(x.isEmpty ? 'All' : '$x (${count[x]})'),
                  selected: only == x,
                  onSelected: (_) => setState(() => only = x),
                ),
              ),
          ]),
        ),
        if (loading) const LinearProgressIndicator(),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(err, style: const TextStyle(color: Color(0xFFFF6B6B)))),
        Expanded(
          child: ListView.builder(
            itemCount: lines.length,
            itemBuilder: (_, i) {
              final x = lines[i];
              if (x is String) {
                return Container(
                  margin: const EdgeInsets.fromLTRB(10, 14, 10, 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: kGold.withValues(alpha: 0.18), border: Border.all(color: kGold.withValues(alpha: 0.6))),
                  child: Text(x.toUpperCase(), style: const TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1)),
                );
              }
              final r = x as _Row;
              return Card(
                color: kCard2,
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.name.isEmpty ? '(no name yet)' : r.name, style: const TextStyle(color: kText, fontSize: 17, fontWeight: FontWeight.w900)),
                    SelectableText('ID ${r.id}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
                    SelectableText(r.mail.isEmpty ? 'Gmail not known yet' : r.mail, style: const TextStyle(color: kSub)),
                    SelectableText(r.phone.isEmpty ? 'Number: not given' : 'Number: ${r.phone}', style: const TextStyle(color: kSub)),
                    Text(
                        r.same.isEmpty
                            ? 'IDs on this phone: not known yet'
                            : 'IDs on this phone: ${r.same.length}${r.model.isEmpty ? '' : ' (${r.model})'}\n${r.same.join('\n')}',
                        style: TextStyle(color: r.same.length > 1 ? const Color(0xFFFFB066) : kSub, fontSize: 12.5)),
                    const SizedBox(height: 4),
                    Text(r.roles.join(', '), style: const TextStyle(color: kText, fontWeight: FontWeight.w700)),
                    Text('Given by: ${r.by.isEmpty || r.by == '143' ? 'you' : 'ID ${r.by}'}${r.seen.isEmpty ? '' : '   -   last seen ${r.seen}'}', style: const TextStyle(color: kSub, fontSize: 12)),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: OutlinedButton.icon(onPressed: () => _change(r), icon: const Icon(Icons.edit_rounded, size: 18), label: const Text('Change'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFD9443B)),
                              onPressed: () => _end(r),
                              icon: const Icon(Icons.person_remove_rounded, size: 18),
                              label: const Text('End'))),
                    ]),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
