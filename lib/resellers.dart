// The owner's Resellers page (owner 1 Jan 2027: "a tap on the ID opens all its details inside, not in separate lines").
// One card per reseller: ID, position and the PIN behind the eye. Everything of one reseller is on its own page; the
// mixed lists of everybody are under All records.
import 'package:flutter/material.dart';

import 'cloud.dart' show Cloud;
import 'guard.dart' show Guard;
import 'me.dart' show kTeal;
import 'pinbox.dart';
import 'ui.dart';

typedef Ask = Future<Map<String, dynamic>> Function(String path, Map<String, dynamic> body);

/// the PIN of a reseller, only with the owner password
Future<Map<String, dynamic>> pinOf(String pass, String id, [Ask ask = Guard.post]) => ask('/ban/rpin', {'pass': pass, 'rid': id});

int _i(Object? x) => x is num ? x.toInt() : 0;

/// the exact number: 9,995,000 (this is the owner's bookkeeping, so never 9.99M)
String _n(int n) => '$n'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

String _when(Object? at) {
  final d = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(_i(at)));
  return d.inDays > 0
      ? '${d.inDays}d ago'
      : d.inHours > 0
          ? '${d.inHours}h ago'
          : '${d.inMinutes < 0 ? 0 : d.inMinutes}m ago';
}

/// what stands beside the ID: Super Reseller, Reseller, or the reseller of a super reseller
String positionOf(Map r) => r['super'] == true
    ? 'Super Reseller'
    : '${r['parent'] ?? ''}'.isNotEmpty
        ? 'Reseller under ${r['parent']}'
        : 'Reseller';

/// everything the server knows about the resellers
class ResellerBook {
  final List resellers, log, goldlog, olog;
  final Map staff; // ID -> every post it has
  const ResellerBook([this.resellers = const [], this.log = const [], this.goldlog = const [], this.olog = const [], this.staff = const {}]);

  /// throws the reason when the list does not come
  static Future<ResellerBook> load(String pass, Ask ask) async {
    Map r;
    try {
      r = await ask('/ban/rall', {'pass': pass});
    } catch (_) {
      throw 'List not loaded - pull down to try again';
    }
    if (r['ok'] != true) throw '${r['error'] ?? 'error'}';
    List l(String k) => (r[k] as List?) ?? const [];
    Map staff = const {};
    try {
      staff = ((await ask('/ban/staff', {'pass': pass}))['staff'] as Map?) ?? const {};
    } catch (_) {} // the list is good without the posts too
    return ResellerBook(l('resellers'), l('log'), l('goldlog'), l('olog'), staff);
  }

  /// posts beside Reseller and Super Reseller (Manager, BD, Sub Reseller ...)
  String posts(String id) =>
      '${staff[id] ?? ''}'.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty && x != 'Reseller' && x != 'Super Reseller').join(', ');

  Map? of(String id) {
    for (final r in resellers) {
      if ('${r['rid']}' == id) return r as Map;
    }
    return null;
  }
}

final _names = <String, String>{};
Future<String> _nameOf(String id) async {
  if (_names.containsKey(id)) return _names[id]!;
  try {
    final d = await Cloud.db.collection('pub').doc(id).get().timeout(const Duration(seconds: 8));
    return _names[id] = (d.data()?['name'] ?? '').toString();
  } catch (_) {
    return '';
  }
}

InputDecoration _box(String h) => InputDecoration(
    hintText: h,
    hintStyle: const TextStyle(color: kSub),
    filled: true,
    fillColor: kCard2,
    isDense: true,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none));

Widget _head(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 6), child: Text(t, style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)));

Widget _line(IconData i, Color c, String title, String sub) => ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(i, color: c),
      title: Text(title, style: const TextStyle(color: kText)),
      subtitle: Text(sub, style: const TextStyle(color: kSub, fontSize: 11)),
    );

Widget _send(Map x, {bool from = true}) => _line(
    Icons.swap_horiz_rounded,
    kTeal,
    '${from ? '${x['rid']} -> ' : 'To '}${x['to']} : ${x['vip'] != null ? '${x['vip']}'.toUpperCase() : '${_n(_i(x['n']))} gold'}',
    '${_when(x['at'])}  ${x['note'] ?? ''}');

Widget _gold(Map x, {bool to = true}) => _line(Icons.monetization_on_rounded, kGold,
    '${to ? 'To ${x['id']} : ' : ''}${_n(_i(x['n']))} gold', '${_when(x['at'])}${to ? '' : '  into the wallet'}');

/// the position as a small coloured label
Widget _position(Map r) {
  final sup = r['super'] == true, c = sup ? kGold : kTeal;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: c.withValues(alpha: .16), borderRadius: BorderRadius.circular(12), border: Border.all(color: c)),
    child: Text('${sup ? '★ ' : ''}${positionOf(r)}', style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w800)),
  );
}

class ResellerTab extends StatefulWidget {
  final String pass;
  final Ask ask;
  const ResellerTab({super.key, required this.pass, this.ask = Guard.post});
  @override
  State<ResellerTab> createState() => _ResellerTabState();
}

class _ResellerTabState extends State<ResellerTab> {
  final rid = TextEditingController();
  ResellerBook book = const ResellerBook();
  Map<String, String> names = {};
  String note = '';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    rid.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await ResellerBook.load(widget.pass, widget.ask);
      if (!mounted) return;
      setState(() {
        book = b;
        note = '';
        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          note = '$e';
          loading = false;
        });
      }
      return;
    }
    for (final r in book.resellers) {
      final id = '${r['rid']}', n = await _nameOf(id);
      if (!mounted) return;
      if (n.isNotEmpty) setState(() => names[id] = n);
    }
  }

  Future<void> _open(String id) async {
    if (id.isEmpty) return setState(() => note = 'Type the reseller ID');
    FocusScope.of(context).unfocus();
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => ResellerDetailPage(pass: widget.pass, id: id, name: names[id] ?? '', book: book, ask: widget.ask)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(14), children: [
          const Text('Tap an ID to see everything of that reseller. New reseller: type the ID and press Open.',
              style: TextStyle(color: kSub, fontSize: 12)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: rid,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: kText),
                    decoration: _box('Reseller ID'),
                    onSubmitted: (x) => _open(x.trim()))),
            const SizedBox(width: 6),
            FilledButton(onPressed: () => _open(rid.text.trim()), child: const Text('Open')),
          ]),
          if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note, style: const TextStyle(color: kGold))),
          _head('Resellers (${book.resellers.length})'),
          if (loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          for (final r in book.resellers) _card(r as Map),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ResellerRecordsPage(book: book))),
            icon: const Icon(Icons.receipt_long_rounded),
            label: const Text('All records (gold you sent, all sends)'),
          ),
        ]),
      );

  Widget _card(Map r) {
    final id = '${r['rid']}', frozen = r['frozen'] == true;
    return Card(
      color: kCard2,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
          child: Row(children: [
            Icon(frozen ? Icons.ac_unit_rounded : Icons.storefront_rounded, color: frozen ? Colors.lightBlueAccent : kGold),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text('ID $id', style: const TextStyle(color: kText, fontSize: 16, fontWeight: FontWeight.w800)),
                  _position(r),
                  if (frozen) const Text('FROZEN', style: TextStyle(color: Colors.lightBlueAccent, fontSize: 12, fontWeight: FontWeight.w800)),
                ]),
                if ((names[id] ?? '').isNotEmpty)
                  Text(names[id]!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: kSub)),
                if (book.posts(id).isNotEmpty) Text('Also: ${book.posts(id)}', style: const TextStyle(color: kSub, fontSize: 12)),
                if (r['hasPin'] == true)
                  PinLook(key: ValueKey('pin$id'), id: id, fetch: (x) => pinOf(widget.pass, x, widget.ask))
                else
                  const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text('No PIN yet', style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w800))),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: kSub),
          ]),
        ),
      ),
    );
  }
}

/// one reseller: numbers, PIN, stock, freeze, super, VIP stock, its own sends, gold from the owner
class ResellerDetailPage extends StatefulWidget {
  final String pass, id, name;
  final ResellerBook book;
  final Ask ask;
  const ResellerDetailPage(
      {super.key, required this.pass, required this.id, this.name = '', this.book = const ResellerBook(), this.ask = Guard.post});
  @override
  State<ResellerDetailPage> createState() => _ResellerDetailPageState();
}

class _ResellerDetailPageState extends State<ResellerDetailPage> {
  late final rid = TextEditingController(text: widget.id);
  final amt = TextEditingController();
  late ResellerBook book = widget.book;
  late Map r = {...?book.of(widget.id)};
  late String name = widget.name;
  String note = '';
  bool busy = false, good = true;

  @override
  void initState() {
    super.initState();
    if (name.isEmpty) {
      _nameOf(widget.id).then((n) {
        if (mounted && n.isNotEmpty) setState(() => name = n);
      });
    }
  }

  @override
  void dispose() {
    rid.dispose();
    amt.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final b = await ResellerBook.load(widget.pass, widget.ask);
      if (mounted) {
        setState(() {
          book = b;
          r = {...r, ...?b.of(widget.id)};
        });
      }
    } catch (e) {
      if (mounted) setState(() => _say(false, '$e'));
    }
  }

  void _say(bool ok, String t) {
    good = ok;
    note = t;
  }

  /// the answer to an order is newer than the list
  void _take(Map a) {
    final s = a['reseller'];
    if (s is! Map) return;
    r = {
      ...r,
      'rid': widget.id,
      for (final k in const ['stock', 'sent', 'given', 'frozen', 'super', 'vst', 'passed', 'parent', 'got'])
        if (s[k] != null) k: s[k],
      'hasPin': '${s['pin'] ?? ''}'.isNotEmpty,
    };
  }

  Future<void> _order(Map<String, dynamic> what, String done) async {
    if (busy) return; // a second tap must not give the stock twice
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      note = '';
    });
    try {
      final a = await widget.ask('/ban/rstock', {'pass': widget.pass, 'rid': widget.id, ...what});
      if (!mounted) return;
      setState(() {
        if (a['ok'] == true) {
          _take(a);
          amt.clear();
          _say(true, done);
        } else {
          _say(false, 'Not done: ${a['error'] ?? 'error'}');
        }
      });
    } catch (_) {
      if (mounted) setState(() => _say(false, 'No answer from the server. Pull down and look at the stock before you try again'));
    } finally {
      busy = false;
      if (mounted) setState(() {});
    }
  }

  void _stock(int sign) {
    final n = int.tryParse(amt.text.trim()) ?? 0;
    if (n <= 0) return setState(() => _say(false, 'Type how much gold'));
    _order({'add': n * sign}, sign > 0 ? '${_n(n)} gold given to this reseller' : '${_n(n)} gold taken back');
  }

  Widget _num(String t, Object? v) => Expanded(
          child: Column(children: [
        FittedBox(child: Text(_n(_i(v)), style: const TextStyle(color: kText, fontSize: 18, fontWeight: FontWeight.w900))),
        Text(t, style: const TextStyle(color: kSub, fontSize: 12)),
      ]));

  @override
  Widget build(BuildContext context) {
    final id = widget.id, frozen = r['frozen'] == true, sup = r['super'] == true, known = r['rid'] != null;
    final sends = book.log.where((x) => '${x['rid']}' == id).toList();
    final fromSuper = book.log.where((x) => '${x['to']}' == id && x['sub'] == true).toList();
    final stock = book.olog.where((x) => '${x['rid']}' == id && _i(x['add']) != 0).toList();
    final gold = book.goldlog.where((x) => '${x['id']}' == id).toList();
    final vst = [
      for (final e in ((r['vst'] as Map?) ?? const {}).entries)
        if (_i(e.value) > 0) '${'${e.key}'.toUpperCase()} x${e.value}'
    ];
    return Scaffold(
      appBar: AppBar(title: Text(name.isEmpty ? 'Reseller $id' : name)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(14), children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text('ID $id', style: const TextStyle(color: kText, fontSize: 18, fontWeight: FontWeight.w900)),
                if (known) _position(r),
                if (frozen) const Text('FROZEN', style: TextStyle(color: Colors.lightBlueAccent, fontWeight: FontWeight.w800)),
              ]),
              if (!known) const Text('Not a reseller yet. Save a PIN or give stock to start.', style: TextStyle(color: kSub)),
              if (book.posts(id).isNotEmpty) Text('Also: ${book.posts(id)}', style: const TextStyle(color: kSub)),
              if (sup) Text('Passed ${_n(_i(r['passed']))} to ${_i(r['subs'])} resellers', style: const TextStyle(color: kSub)),
              const SizedBox(height: 12),
              Row(children: [_num('Stock left', r['stock']), _num('Sent', r['sent']), _num('You gave', r['given'])]),
              if (vst.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text('VIP stock: ${vst.join(', ')}', style: const TextStyle(color: kText))),
            ]),
          ),
          _head('PIN'),
          ResellerPinBox(
            rid: rid,
            hasPin: (_) => known ? r['hasPin'] == true : null,
            save: (x, pin) async {
              final a = await widget.ask('/ban/rstock', {'pass': widget.pass, 'rid': x, 'pin': pin});
              if (mounted && a['ok'] == true) setState(() => _take(a));
              return a;
            },
            fetch: (x) => pinOf(widget.pass, x, widget.ask),
          ),
          _head('Stock'),
          TextField(
              controller: amt,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: kText),
              decoration: _box('How much gold')),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: FilledButton(onPressed: busy ? null : () => _stock(1), child: const Text('Give stock'))),
            const SizedBox(width: 8),
            Expanded(child: OutlinedButton(onPressed: busy ? null : () => _stock(-1), child: const Text('Take back'))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            ActionChip(
                label: Text(frozen ? 'Unfreeze' : 'Freeze reseller'),
                onPressed: () => _order({'frozen': !frozen}, frozen ? 'Reseller opened again' : 'Reseller frozen: cannot send now')),
            ActionChip(
                label: Text(sup ? 'Remove super' : 'Make SUPER reseller'),
                onPressed: () => _order({'super': !sup}, sup ? 'Not a super reseller any more' : 'Super reseller now')),
          ]),
          if (note.isNotEmpty) PinResult(ok: good, text: note),
          _head('What this reseller sent (${sends.length})'),
          if (sends.isEmpty) const Text('Nothing in the last records', style: TextStyle(color: kSub)),
          for (final x in sends) _send(x as Map, from: false),
          _head('What this reseller got'),
          if (stock.isEmpty && gold.isEmpty && fromSuper.isEmpty)
            const Text('Nothing in the last records', style: TextStyle(color: kSub)),
          for (final x in stock)
            _line(
                Icons.inventory_2_rounded,
                kGold,
                _i(x['add']) > 0 ? '${_n(_i(x['add']))} gold stock from you' : '${_n(-_i(x['add']))} gold stock taken back',
                _when(x['at'])),
          for (final x in fromSuper)
            _line(Icons.inventory_2_rounded, kGold, '${_n(_i(x['n']))} gold stock from super ${x['rid']}', _when(x['at'])),
          for (final x in gold) _gold(x as Map, to: false),
          const SizedBox(height: 30),
        ]),
      ),
    );
  }
}

/// the lists of everybody: gold the owner sent himself (also to IDs that are no resellers), and every reseller send
class ResellerRecordsPage extends StatefulWidget {
  final ResellerBook book;
  const ResellerRecordsPage({super.key, required this.book});
  @override
  State<ResellerRecordsPage> createState() => _ResellerRecordsPageState();
}

class _ResellerRecordsPageState extends State<ResellerRecordsPage> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    bool hit(List x) => q.isEmpty || x.any((v) => '${v ?? ''}'.contains(q));
    final sends = widget.book.log.where((x) => hit([x['rid'], x['to']])).toList();
    final gold = widget.book.goldlog.where((x) => hit([x['id']])).toList();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
            title: const Text('All records'),
            bottom: TabBar(tabs: [Tab(text: 'Gold you sent (${gold.length})'), Tab(text: 'Reseller sends (${sends.length})')])),
        body: Column(children: [
          Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: TextField(
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: kText),
                  decoration: _box('Search an ID'),
                  onChanged: (x) => setState(() => q = x.trim()))),
          Expanded(
              child: TabBarView(children: [
            ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: [for (final x in gold) _gold(x as Map)]),
            ListView(padding: const EdgeInsets.symmetric(horizontal: 14), children: [for (final x in sends) _send(x as Map)]),
          ])),
        ]),
      ),
    );
  }
}
