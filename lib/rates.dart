// SHUT UP Control > Salary & coin rates (owner 1 Jan 2027: everything old away, every post its own rate; $ -> coins and
// coins -> $ for Super Reseller / Reseller / Sub Reseller / user, coins given from here, each list saved as a picture).
// The rates are only what this page counts with (kept on this phone); the apps' own prices do not change with them.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart' show Cloud;
import 'guard.dart' show Guard;
import 'ownerhub.dart' show kCoinsPerUsd, kMinPkr, pkrRate, setPkrRate;
import 'resellers.dart' show Ask, ResellerBook, positionOf;
import 'salarypanel.dart' show kWeekTargets;
import 'savebtn.dart' show Setting;
import 'teamshare.dart' show kTeamShare;

const _bg = Color(0xFF12182B), _panel = Color(0xFF1C2030), _text = Color(0xFFE9EAF2), _dim = Color(0xFF9AA0B8);
const _gold = Color(0xFFFFD45E), _accent = Color(0xFF9D8CFF), _ok = Color(0xFF3DDC97), _bad = Color(0xFFFF7A7A);

const kBuyers = ['Super Reseller', 'Reseller', 'Sub Reseller', 'User'];

/// coins for US$1. The owner has not given a Sub Reseller rate yet: null = he writes it on the page, never guessed.
const Map<String, int?> kFirstRates = {'Super Reseller': 1750, 'Reseller': 1610, 'Sub Reseller': null, 'User': kCoinsPerUsd};

/// to whom each one sells on
const _sellsTo = {
  'Super Reseller': ['Reseller', 'Sub Reseller'],
  'Reseller': ['Sub Reseller', 'User'],
  'Sub Reseller': ['User'],
};

int coinsFor(double usd, int rate) => (usd * rate + 1e-6).floor();
double usdFor(int coins, int rate) => coins / rate;

String nice(num v) {
  final t = v.round().abs().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return v.round() < 0 ? '-$t' : t;
}

String usdText(double v) => '\$${(v - v.roundToDouble()).abs() < 0.005 ? nice(v) : '${nice(v.truncate())}.${((v - v.truncate()) * 100).round().clamp(0, 99).toString().padLeft(2, '0')}'}';

const _gallery = MethodChannel('control/gallery');
typedef SavePicture = Future<void> Function(Uint8List png, String name);
Future<void> _toGallery(Uint8List png, String name) => _gallery.invokeMethod('save', {'png': png, 'name': name});

class RatesPage extends StatefulWidget {
  final String pass;
  final Ask ask;
  final SavePicture save;
  const RatesPage({super.key, required this.pass, this.ask = Guard.post, this.save = _toGallery});
  @override
  State<RatesPage> createState() => _RatesPageState();
}

class _RatesPageState extends State<RatesPage> {
  final rupee = TextEditingController(text: '285'), usd = TextEditingController(), coins = TextEditingController();
  final rate = {for (final b in kBuyers) b: kFirstRates[b]};
  final _pics = <String, GlobalKey>{};
  double pkr = 285;

  static final List<MapEntry<String, int>> parts = [for (final e in kTeamShare.entries.toList().reversed) if (e.key != 'Agent') e];
  static final int allParts = parts.fold(0, (a, e) => a + e.value);
  static const mehfil = [[10000, 550], [30000, 1700], [60000, 3400], [120000, 6800], [300000, 17100], [600000, 34200], [1200000, 68000], [3000000, 171000], [6000000, 342000], [12000000, 684000]];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance(), r = await pkrRate();
    if (!mounted) return;
    setState(() {
      pkr = r;
      rupee.text = r.toStringAsFixed(r % 1 == 0 ? 0 : 2);
      for (final b in kBuyers) {
        rate[b] = p.getInt('coinRate_$b') ?? kFirstRates[b];
      }
    });
  }

  @override
  void dispose() {
    for (final c in [rupee, usd, coins]) {
      c.dispose();
    }
    super.dispose();
  }

  double? get _usd {
    final v = double.tryParse(usd.text.replaceAll(RegExp(r'[,\$\s]'), ''));
    return v == null || v <= 0 || !v.isFinite ? null : v;
  }

  int? get _coins {
    final v = int.tryParse(coins.text.replaceAll(RegExp(r'[,\s]'), ''));
    return v == null || v <= 0 ? null : v;
  }

  String rs(num dollars) => 'Rs ${nice(dollars * pkr)}';
  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Future<void> _picture(String name) async {
    try {
      final b = _pics[name]!.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      await widget.save(d!.buffer.asUint8List(), '${name.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')}-${DateTime.now().millisecondsSinceEpoch}');
      if (mounted) _say('Picture gallery mein save ho gayi');
    } catch (e) {
      if (mounted) _say('Picture save nahi hui: ${e is PlatformException ? e.message : e}');
    }
  }

  Future<void> _setRate(String b) async {
    final c = TextEditingController(text: '${rate[b] ?? ''}');
    final v = await showDialog<int>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: _panel,
        title: Text('$b: \$1 mein kitne coins'),
        content: TextField(key: const Key('rate'), controller: c, autofocus: true, keyboardType: TextInputType.number, style: const TextStyle(color: _text)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                final n = int.tryParse(c.text.replaceAll(',', '').trim()) ?? 0;
                if (n >= 100 && n <= 100000) Navigator.pop(x, n);
              },
              child: const Text('Save')),
        ],
      ),
    );
    if (v == null) return;
    await (await SharedPreferences.getInstance()).setInt('coinRate_$b', v);
    if (mounted) setState(() => rate[b] = v);
  }

  // ---- looks
  Widget _small(String t) => Text(t, style: const TextStyle(color: _dim, fontSize: 12, height: 1.35));

  /// a list with its own button 'Save picture': the picture is exactly the dark card
  Widget _card(String name, String title, List<Widget> body, {bool picture = true, Widget? left}) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          RepaintBoundary(
            key: _pics.putIfAbsent(name, GlobalKey.new),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: _bg, border: Border.all(color: const Color(0x66FFD45E))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: _gold, fontSize: 17, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                ...body,
              ]),
            ),
          ),
          Wrap(alignment: WrapAlignment.spaceBetween, children: [
            if (left != null) left,
            if (picture)
              TextButton.icon(key: Key('pic $name'), onPressed: () => _picture(name), icon: const Icon(Icons.download_rounded, size: 18), label: const Text('Picture save karo')),
          ]),
        ]),
      );

  Widget _table(List<String> head, List<List<String>> rows) => Table(
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: const TableBorder(horizontalInside: BorderSide(color: Color(0x22FFFFFF))),
        children: [
          TableRow(children: [for (final h in head) _cell(h, _accent, FontWeight.w800)]),
          for (final r in rows)
            TableRow(children: [for (var i = 0; i < r.length; i++) _cell(r[i], i == r.length - 1 ? _gold : _text, i == r.length - 1 ? FontWeight.w800 : FontWeight.w500)]),
        ],
      );

  Widget _cell(String t, Color c, FontWeight w) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(t, style: TextStyle(color: c, fontWeight: w, fontSize: 13))));

  // ---- the four buyers
  Widget _answer(String b) {
    final r = rate[b], u = _usd, c = _coins;
    if (u == null && c == null) return const SizedBox.shrink();
    return Container(
      key: Key('answer $b'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b, style: const TextStyle(color: _dim, fontWeight: FontWeight.w800, fontSize: 12)),
            if (r == null)
              const Text('Pehle is ka rate daalein', style: TextStyle(color: _bad, fontWeight: FontWeight.w800))
            else ...[
              Text(u != null ? '${nice(coinsFor(u, r))} coins' : usdText(usdFor(c!, r)),
                  style: const TextStyle(color: _gold, fontWeight: FontWeight.w900, fontSize: 20)),
              Text(u != null ? '${usdText(u)}  =  ${rs(u)}' : '${nice(c!)} coins  =  ${rs(usdFor(c, r))}', style: const TextStyle(color: _text, fontSize: 12)),
            ],
          ]),
        ),
        r == null
            ? OutlinedButton(onPressed: () => _setRate(b), child: const Text('Rate daalo'))
            : FilledButton(key: Key('give $b'), onPressed: () => _give(b, u != null ? coinsFor(u, r) : c!, u ?? usdFor(c!, r)), child: const Text('Coins lagao')),
      ]),
    );
  }

  Future<void> _give(String b, int n, double dollars) async {
    if (n <= 0) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => GiveCoins(pass: widget.pass, ask: widget.ask, buyer: b, coins: n, money: '${usdText(dollars)}  =  ${rs(dollars)}'),
    );
  }

  Widget _buyer(String b) {
    final r = rate[b];
    return _card('$b rate', '$b ka rate', [
        if (r == null)
          const Text('Is ka rate abhi nahi dala. Neeche "Rate badlo" se daalein.', style: TextStyle(color: _bad))
        else ...[
          Text('\$1 = ${nice(r)} coins', style: const TextStyle(color: _text, fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          _table(const ['Dollar', 'Rupay', 'Coins'], [
            for (final d in b == 'User' ? const [1, 5, 10, 25, 50, 100] : const [100, 300, 500, 1000, 2000]) [usdText(d.toDouble()), rs(d), nice(coinsFor(d.toDouble(), r))],
          ]),
          for (final to in _sellsTo[b] ?? const <String>[])
            if (rate[to] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                    '$to ko beche: \$1 = ${nice(rate[to]!)} coins. \$1,000 ke coins bechne par ${usdText(1000.0 * r / rate[to]!)} milte hain, ${r >= rate[to]! ? 'bachat' : 'nuqsan'} ${usdText((1000.0 * r / rate[to]! - 1000).abs())}.',
                    style: const TextStyle(color: _text, fontSize: 12.5)),
              ),
        ],
      ],
        picture: r != null,
        left: TextButton.icon(key: Key('edit $b'), onPressed: () => _setRate(b), icon: const Icon(Icons.edit_rounded, size: 18), label: const Text('Rate badlo')));
  }

  // ---- salary
  Widget _salary(String app, List<List<int>> l, String mic) => _card('$app host salary', '$app: host ki salary (har hafte)', [
        _table(const ['Level', 'Target coins', 'Dollar', 'Rupay'], [
          for (var i = 0; i < l.length; i++) ['LV ${i + 1}', nice(l[i][0]), usdText(l[i][1] / pkr), 'Rs ${nice(l[i][1])}'],
        ]),
        const SizedBox(height: 6),
        _small('Target aur $mic dono poore hon to salary milti hai.'),
      ]);

  Widget _keep(String app, List<List<int>> l, int cut) => _card('$app bachat', '$app: aap ko kitna bachta hai (sirf aap ke liye)', [
        _table(const ['Level', 'Coins ki qeemat', 'Host', 'Posts $_pct', 'Aap ko'], [
          for (var i = 0; i < l.length; i++)
            () {
              final worth = l[i][0] / kCoinsPerUsd * pkr, team = worth * cut / 100;
              return ['LV ${i + 1}', nice(worth), nice(l[i][1]), nice(team), 'Rs ${nice(worth - l[i][1] - team)}'];
            }(),
        ]),
        const SizedBox(height: 6),
        _small(app == 'Second'
            ? 'Posts = sab posts ka hissa milake $cut%. Koi post upar na ho to us ka hissa aap ke paas rehta hai. User ke rate (\$1 = ${nice(kCoinsPerUsd)}) se, server ka kharcha alag.'
            : 'Agency $cut%. User ke rate (\$1 = ${nice(kCoinsPerUsd)}) se, server ka kharcha alag.'),
      ], picture: false);
  static const _pct = '%';

  Widget _posts() => _card('Har post ka hissa', 'Second: har post ka hissa', [
        _table(const ['Post', 'Kab', 'LV 1 host', 'LV 5 host', 'Hissa'], [
          for (final e in parts)
            [
              e.key == 'Agency' ? 'Agency / Agent' : e.key,
              e.key == 'Agency' ? 'har hafte' : 'har mahine',
              for (final v in const [0, 4]) 'Rs ${nice(kWeekTargets[v][1] * e.value / 28)}',
              '${e.value}%',
            ],
        ]),
        const SizedBox(height: 6),
        _small('Host ki 28% salary is se alag hai. Hissa tab banta hai jab host ka target poora ho, aur har post mein host ke sab se qareeb wale ko milta hai.'),
      ]);

  InputDecoration _dec(String h) => InputDecoration(labelText: h, labelStyle: const TextStyle(color: _dim), filled: true, fillColor: _panel, isDense: true);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Setting<double>(
            value: pkr,
            savedText: 'Is phone mein save ho gaya',
            save: (v) async {
              if (v < kMinPkr || !v.isFinite) return 'poora rate likhein, jaise 285.'; // half typed ("1", "28"): never saved
              await setPkrRate(v); // the Coins page shows money with the same rate
              if (await pkrRate() != v) return 'phone ne nahi rakha, dobara Save dabao.';
              if (mounted) setState(() => pkr = v);
              return null;
            },
            builder: (_, v, set) => Row(children: [
              const Expanded(child: Text('US\$1 = kitne Rupay', style: TextStyle(color: _text, fontWeight: FontWeight.w700))),
              SizedBox(
                width: 110,
                child: TextField(
                  key: const Key('rupee'),
                  controller: rupee,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: _accent, fontWeight: FontWeight.w900),
                  onChanged: (t) => set(double.tryParse(t.trim()) ?? 0),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
                child: TextField(
                    key: const Key('usd'),
                    controller: usd,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: _text, fontSize: 18, fontWeight: FontWeight.w800),
                    decoration: _dec('\$ likho (jaise 300)'),
                    onChanged: (_) => setState(coins.clear))),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Text('ya', style: TextStyle(color: _dim))),
            Expanded(
                child: TextField(
                    key: const Key('coins'),
                    controller: coins,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: _text, fontSize: 18, fontWeight: FontWeight.w800),
                    decoration: _dec('Coins likho (50000)'),
                    onChanged: (_) => setState(usd.clear))),
          ]),
          const SizedBox(height: 10),
          for (final b in kBuyers) _answer(b),
          const SizedBox(height: 10),
          for (final b in kBuyers) _buyer(b),
          _salary('Second', kWeekTargets, 'hafte mein 4 ghante mic'),
          _posts(),
          _keep('Second', kWeekTargets, allParts),
          _salary('Mehfil', mehfil, 'roz 4 ghante mic'),
          _keep('Mehfil', mehfil, 5),
        ]),
      );
}

/// ID -> who is it -> one clear 'yes' -> coins go. Resellers get selling stock, a user gets the coins into the wallet.
class GiveCoins extends StatefulWidget {
  final String pass, buyer, money;
  final int coins;
  final Ask ask;
  const GiveCoins({super.key, required this.pass, required this.ask, required this.buyer, required this.coins, required this.money});
  @override
  State<GiveCoins> createState() => _GiveCoinsState();
}

class _GiveCoinsState extends State<GiveCoins> {
  final id = TextEditingController();
  String who = '', warn = '', note = '', checked = '';
  bool busy = false, done = false;
  bool get user => widget.buyer == 'User';

  @override
  void dispose() {
    id.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final x = id.text.trim();
    if (!RegExp(r'^\d+$').hasMatch(x)) return setState(() => note = 'Sahi ID likhein');
    setState(() {
      busy = true;
      note = '';
    });
    var name = '', w = '', at = '';
    try {
      name = ((await Cloud.db.collection('pub').doc(x).get().timeout(const Duration(seconds: 8))).data()?['name'] ?? '').toString();
    } catch (_) {}
    if (!user) {
      try {
        final book = await ResellerBook.load(widget.pass, widget.ask);
        final r = book.of(x);
        if (r == null) {
          w = 'Dhyan: ye ID abhi aap ki reseller list mein nahi hai.';
        } else {
          final sub = '${book.staff[x] ?? ''}'.split(',').map((e) => e.trim()).contains('Sub Reseller');
          at = sub ? 'Sub Reseller' : positionOf(r);
          final isIt = sub ? 'Sub Reseller' : (r['super'] == true ? 'Super Reseller' : 'Reseller');
          if (isIt != widget.buyer) w = 'Dhyan: ye ID $at hai, aap ne ${widget.buyer} ka rate chuna hai.';
        }
      } catch (_) {
        w = 'Dhyan: reseller list nahi aayi, is ID ki post check nahi hui.';
      }
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      checked = x;
      who = 'ID $x${name.isEmpty ? '' : '  $name'}${at.isEmpty ? '' : '  ($at)'}';
      warn = [if (name.isEmpty) 'Dhyan: is ID ka naam nahi mila, number dobara dekh lein.', if (w.isNotEmpty) w].join('\n');
    });
  }

  Future<void> _send() async {
    if (busy || done) return;
    setState(() => busy = true);
    Map<String, dynamic> r;
    var lost = false;
    try {
      r = await widget.ask(
          user ? '/ban/gold' : '/ban/rstock', {'pass': widget.pass, if (user) 'id': checked else 'rid': checked, if (user) 'gold': widget.coins else 'add': widget.coins});
    } catch (_) {
      r = const {};
      lost = true;
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      done = r['ok'] == true || lost; // no answer: maybe they went, so never a second press by mistake
      note = r['ok'] == true
          ? '${nice(widget.coins)} coins ID $checked ko lag gaye'
          : lost
              ? 'Server ka jawab nahi aaya. Dobara bhejne se pehle Hisaab mein dekh lein ke coins gaye ya nahi.'
              : 'Nahi lage: ${r['error'] ?? 'server ne mana kiya'}';
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: _panel,
        title: Text('${widget.buyer} ko coins'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${nice(widget.coins)} coins', style: const TextStyle(color: _gold, fontSize: 22, fontWeight: FontWeight.w900)),
            Text(widget.money, style: const TextStyle(color: _text)),
            Text(user ? 'User ke wallet mein jayenge' : 'Reseller ke stock mein jayenge', style: const TextStyle(color: _dim, fontSize: 12)),
            const SizedBox(height: 12),
            if (checked.isEmpty)
              TextField(key: const Key('give id'), controller: id, autofocus: true, keyboardType: TextInputType.number, style: const TextStyle(color: _text), decoration: const InputDecoration(hintText: 'ID'))
            else ...[
              Text(who, style: const TextStyle(color: _text, fontWeight: FontWeight.w800, fontSize: 16)),
              if (warn.isNotEmpty) Text(warn, style: const TextStyle(color: _bad)),
            ],
            if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(note, style: TextStyle(color: note.endsWith('lag gaye') ? _ok : _bad, fontWeight: FontWeight.w800))),
            if (busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
          ]),
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(done ? 'Theek hai' : 'Cancel')),
          if (!done)
            checked.isEmpty
                ? FilledButton(onPressed: busy ? null : _check, child: const Text('Aage'))
                : FilledButton(onPressed: busy ? null : _send, child: const Text('Haan, bhejo')),
        ],
      );
}
