// Owner only (Control): every Gmail and the IDs made on it (owner 21 Dec - users never see any of this).
// Data: uinfo/<uid> (each Second phone sends name, shown ID, Gmail, phone model, last seen).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'privinfo.dart' show PrivInfo;

class GmailIdsPage extends StatefulWidget {
  const GmailIdsPage({super.key});
  @override
  State<GmailIdsPage> createState() => _GmailIdsPageState();
}

class _GmailIdsPageState extends State<GmailIdsPage> {
  Map<String, List<Map<String, dynamic>>> byMail = {};
  String err = '', q = '';
  bool loading = true, manyOnly = false;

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
      // Gmail + city: on the server, behind the owner password
      final pass = (await SharedPreferences.getInstance()).getString('banPass') ?? '';
      await PrivInfo.sweep(pass, again: true);
      final priv = await PrivInfo.all(pass);
      final s = await FirebaseFirestore.instance.collection('uinfo').limit(5000).get().timeout(const Duration(seconds: 25));
      final m = <String, List<Map<String, dynamic>>>{};
      for (final d in s.docs) {
        final v = {...d.data(), ...?priv[d.id]};
        final mail = (v['email'] ?? '').toString().trim().toLowerCase();
        m.putIfAbsent(mail.isEmpty ? '(no Gmail)' : mail, () => []).add(v);
      }
      for (final l in m.values) {
        l.sort((a, b) => ((b['seen'] ?? 0) as num).compareTo((a['seen'] ?? 0) as num));
      }
      setState(() => byMail = m);
    } catch (e) {
      setState(() => err = 'Could not load: $e');
    }
    if (mounted) setState(() => loading = false);
  }

  String _when(dynamic ms) {
    if (ms is! num || ms <= 0) return '-';
    return DateTime.fromMillisecondsSinceEpoch(ms.toInt()).toString().substring(0, 16);
  }

  @override
  Widget build(BuildContext context) {
    final t = q.trim().toLowerCase();
    var mails = byMail.keys.where((k) {
      if (manyOnly && byMail[k]!.length < 2) return false;
      if (t.isEmpty) return true;
      if (k.contains(t)) return true;
      return byMail[k]!.any((v) => '${v['sid']} ${v['name']}'.toLowerCase().contains(t));
    }).toList()
      ..sort((a, b) => byMail[b]!.length.compareTo(byMail[a]!.length));
    final ids = byMail.values.fold<int>(0, (n, l) => n + l.length);
    return Scaffold(
      appBar: AppBar(title: const Text('Gmail & IDs'), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))]),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Gmail, ID or name', border: OutlineInputBorder()),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Expanded(child: Text('${byMail.length} Gmails  -  $ids IDs', style: const TextStyle(fontWeight: FontWeight.w700))),
            const Text('2+ IDs only'),
            Switch(value: manyOnly, onChanged: (v) => setState(() => manyOnly = v)),
          ]),
        ),
        if (loading) const LinearProgressIndicator(),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(err, style: const TextStyle(color: Colors.redAccent))),
        Expanded(
          child: ListView.builder(
            itemCount: mails.length,
            itemBuilder: (_, i) {
              final k = mails[i];
              final l = byMail[k]!;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                child: ExpansionTile(
                  title: Text(k, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${l.length} ID${l.length == 1 ? '' : 's'}: ${l.map((v) => v['sid']).join(', ')}'),
                  trailing: CircleAvatar(
                      backgroundColor: l.length > 1 ? Colors.redAccent : Colors.green,
                      child: Text('${l.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
                  children: [
                    if (k.contains('@'))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                        child: Row(children: [
                          Expanded(child: SelectableText(k, style: const TextStyle(fontWeight: FontWeight.w700))),
                          FilledButton.icon(
                            icon: const Icon(Icons.email_rounded),
                            label: const Text('Send email'),
                            onPressed: () => launchUrl(Uri(scheme: 'mailto', path: k, query: 'subject=Second app')),
                          ),
                        ]),
                      ),
                    for (final v in l)
                      ListTile(
                        dense: true,
                        title: Text('ID ${v['sid'] ?? '-'}  -  ${v['name'] ?? ''}'),
                        subtitle: Text(
                            'Phone: ${v['model'] ?? '-'}   City: ${v['city'] ?? '-'}\nFirst login: ${_when(v['first'])}   Last seen: ${_when(v['seen'])}'),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
