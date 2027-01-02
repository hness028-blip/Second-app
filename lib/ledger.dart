// Receipts (owner 25 Dec): a written proof of everything - coins in and out, every gift, buying, games, diamonds, salary,
// posts, complaints. receipts/<newest first id>: no, kind, sid, name, who (all IDs in it), text, coins, bal, ms, at.
// The app has no button that changes or deletes one, for nobody. A person sees the own ones, the owner sees all.
import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'newyear.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'me.dart' show fmt, toast;
import 'state.dart';
import 'ui.dart';

const kLedgerKinds = ['Coins', 'Gift', 'Bought', 'Game', 'Reward', 'Diamonds', 'Salary', 'Post', 'Complaint', 'Report'];

class _Open {
  final String id, no;
  final DateTime from = DateTime.now();
  int n = 0, coins = 0, gems = 0;
  Timer? t;
  _Open(this.id, this.no);
}

class Ledger {
  static CollectionReference<Map<String, dynamic>> get all => Cloud.db.collection('receipts');
  static final _rnd = Random();
  static final _open = <String, _Open>{};

  /// the ID counts down with the time: a plain list is always newest first, and no index is needed
  static (String, String) _newId() {
    final ms = DateTime.now().millisecondsSinceEpoch;
    final r = _rnd.nextInt(1679616).toRadixString(36).padLeft(4, '0').toUpperCase();
    return ('${(9999999999999 - ms).toString().padLeft(13, '0')}$r', 'R${(ms ~/ 1000).toRadixString(36).toUpperCase()}$r');
  }

  static Future<void> _put(String id, String no, String kind, String text, int coins, Iterable<String> who) async {
    if (Cloud.user == null || Me.shownId.isEmpty) return;
    try {
      await all.doc(id).set({
        'no': no,
        'kind': kind,
        'sid': Me.shownId,
        'name': Me.name,
        'who': {Me.shownId, ...who.where((e) => e.isNotEmpty)}.take(40).toList(),
        'text': text.length > 1800 ? text.substring(0, 1800) : text,
        'coins': coins,
        'bal': Me.gold,
        'ms': DateTime.now().millisecondsSinceEpoch,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  /// one receipt; gives back its number
  static String log(String kind, String text, {int coins = 0, Iterable<String> who = const []}) {
    final (id, no) = _newId();
    unawaited(_put(id, no, kind, text, coins, who));
    return no;
  }

  /// the same thing many times in a row (gift combo, a game): ONE receipt that counts up, so it costs little data
  static void more(String key, String kind, String Function(int n, int coins, int gems) text,
      {int n = 1, int coins = 0, int gems = 0, Iterable<String> who = const [], int minutes = 1}) {
    var o = _open[key];
    final first = o == null || DateTime.now().difference(o.from).inMinutes >= minutes;
    if (first) {
      final (id, no) = _newId();
      o = _open[key] = _Open(id, no);
    }
    final x = o;
    x.n += n;
    x.coins += coins;
    x.gems += gems;
    final ids = who.toList();
    void save() => unawaited(_put(x.id, x.no, kind, text(x.n, x.coins, x.gems), x.coins, ids));
    if (first) return save(); // written at once: it is there even when the app is closed now
    x.t?.cancel();
    x.t = Timer(const Duration(seconds: 4), save);
  }
}

String ledgerTime(Map d) {
  final a = d['at'];
  final t = a is Timestamp ? a.toDate() : DateTime.fromMillisecondsSinceEpoch(((d['ms'] as num?) ?? 0).toInt());
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year}  ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

IconData _icon(String k) => switch (k) {
      'Coins' => Icons.monetization_on_rounded,
      'Gift' => Icons.card_giftcard_rounded,
      'Bought' => Icons.shopping_bag_rounded,
      'Game' => Icons.sports_esports_rounded,
      'Reward' => Icons.emoji_events_rounded,
      'Diamonds' => Icons.diamond_rounded,
      'Salary' => Icons.payments_rounded,
      'Post' => Icons.badge_rounded,
      _ => Icons.flag_rounded,
    };

/// my receipts; the owner: everybody's, with search by ID
class ReceiptsPage extends StatefulWidget {
  final String of; // the owner looks at one person's receipts
  const ReceiptsPage({super.key, this.of = ''});
  @override
  State<ReceiptsPage> createState() => _ReceiptsPageState();
}

class _ReceiptsPageState extends State<ReceiptsPage> {
  late final idCtl = TextEditingController(text: Me.isOwner ? widget.of : '');
  String kind = '';
  late String id = Me.isOwner ? widget.of : Me.shownId;
  int max = 60;
  bool busy = true, end = false;
  String err = '';
  List<Map<String, dynamic>> list = [];

  @override
  void initState() {
    super.initState();
    _load();
    if (Me.isOwner) SharedPreferences.getInstance().then((p) => p.setInt('ledgerSeen', DateTime.now().millisecondsSinceEpoch));
  }

  @override
  void dispose() {
    idCtl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      busy = true;
      err = '';
    });
    try {
      Query<Map<String, dynamic>> q = Ledger.all;
      if (id.isNotEmpty) {
        q = q.where('who', arrayContains: id);
      } else if (kind.isNotEmpty) {
        q = q.where('kind', isEqualTo: kind);
      }
      final r = await q.limit(max).get().timeout(const Duration(seconds: 15));
      list = [for (final d in r.docs) d.data()];
      end = r.docs.length < max;
    } catch (_) {
      err = 'Not loaded - pull down to try again';
    }
    if (mounted) setState(() => busy = false);
  }

  void _find() {
    FocusScope.of(context).unfocus();
    id = idCtl.text.trim();
    max = 60;
    _load();
  }

  void _show(Map<String, dynamic> d) {
    final c = ((d['coins'] as num?) ?? 0).toInt();
    final t = 'RECEIPT ${d['no']}\n${ledgerTime(d)}\n\n${d['kind']}\n${d['text']}\n\nBy: ${d['name']} (ID ${d['sid']})'
        '${c == 0 ? '' : '\nCoins: ${c > 0 ? '+' : '-'}${c.abs()}'}\nBalance after: ${d['bal']}';
    showDialog(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        content: SingleChildScrollView(child: SelectableText(t)),
        actions: [
          TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: t));
                Navigator.pop(x);
                toast(context, 'Receipt copied - paste it in any chat');
              },
              child: const Text('Copy')),
          TextButton(onPressed: () => Navigator.pop(x), child: const Text('Close')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final show = kind.isEmpty ? list : list.where((d) => d['kind'] == kind).toList();
    return Scaffold(
      appBar: AppBar(title: Text(Me.isOwner ? 'Receipts of everyone' : 'My receipts')),
      body: Column(children: [
        if (Me.isOwner)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: TextField(
              controller: idCtl,
              onSubmitted: (_) => _find(),
              decoration: InputDecoration(
                  hintText: 'ID (empty = everybody)', filled: true, isDense: true, suffixIcon: IconButton(icon: const Icon(Icons.search_rounded), onPressed: _find)),
            ),
          ),
        SizedBox(
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final k in ['', ...kLedgerKinds])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                    label: Text(k.isEmpty ? 'All' : k),
                    selected: kind == k,
                    onSelected: (_) {
                      kind = k;
                      max = 60;
                      _load();
                    }),
              ),
          ]),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(children: [
              if (busy) const LinearProgressIndicator(minHeight: 2),
              if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(20), child: Text(err, style: const TextStyle(color: kGold))),
              if (!busy && err.isEmpty && show.isEmpty)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('No receipts yet (they are written since this version)', style: TextStyle(color: kSub)))),
              for (final d in show)
                ListTile(
                  leading: Icon(_icon('${d['kind']}'), color: kGold),
                  title: Text('${d['text']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
                  subtitle: Text('${Me.isOwner ? '${d['name']} (ID ${d['sid']})\n' : ''}${ledgerTime(d)}   ${d['no']}', style: const TextStyle(color: kSub, fontSize: 11.5)),
                  trailing: ((d['coins'] as num?) ?? 0) == 0
                      ? null
                      : Text('${(d['coins'] as num) > 0 ? '+' : '-'}${fmt((d['coins'] as num).toInt().abs())}',
                          style: TextStyle(fontWeight: FontWeight.w900, color: (d['coins'] as num) > 0 ? const Color(0xFF3DDC97) : const Color(0xFFFF8A3C))),
                  onTap: () => _show(d),
                ),
              if (!busy && !end && list.isNotEmpty)
                TextButton(
                    onPressed: () {
                      max += 100;
                      _load();
                    },
                    child: const Text('Show older ones')),
              const SizedBox(height: 30),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// owner, on top of Messages: the last receipt and how many are new
class ReceiptsRow extends StatefulWidget {
  const ReceiptsRow({super.key});
  @override
  State<ReceiptsRow> createState() => _ReceiptsRowState();
}

class _ReceiptsRowState extends State<ReceiptsRow> {
  final last = Ledger.all.limit(20).snapshots();
  int seen = 0;

  Future<void> _seen() async {
    seen = (await SharedPreferences.getInstance()).getInt('ledgerSeen') ?? 0;
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _seen();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: last,
        builder: (_, s) {
          final docs = s.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
          final fresh = docs.where((d) => ((d.data()['ms'] as num?) ?? 0) > seen).length;
          return ListTile(
            leading: const CircleAvatar(radius: 24, backgroundColor: Color(0xFF1F6F4A), child: Icon(Icons.receipt_long_rounded, color: Colors.white)),
            title: const Text('Receipts of everyone', style: TextStyle(fontWeight: FontWeight.w900)),
            subtitle: Text(docs.isEmpty ? 'Coins, gifts, buying, salary, complaints' : '${docs.first.data()['name']}: ${docs.first.data()['text']}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: nySub)),
            trailing: fresh == 0
                ? Icon(Icons.chevron_right_rounded, color: nySub)
                : CircleAvatar(radius: 13, backgroundColor: Colors.red, child: Text(fresh >= 20 ? '20+' : '$fresh', style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w900))),
            onTap: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => const ReceiptsPage()));
              _seen();
            },
          );
        },
      );
}
