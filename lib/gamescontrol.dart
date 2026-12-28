// Owner Panel > Games control (owner 21 Dec): every coin game in one place - on/off, luck, chips, the most per round,
// how much was played and won, and the leaderboard. The luck is one setting for ALL players of a game (never for one
// person, and never the result of a round), and the "?" page of the game always shows the real chances.
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'flavor.dart';
import 'guard.dart' show Guard;
import 'me.dart' show fmt, toast;
import 'ownerplus.dart' show AppCfg;
import 'ui.dart';
import 'wheelgames.dart';

final _luckNames = {1.05: 'Small wins', 1.0: 'Normal', 0.96: 'Big wins'};

class GamesControlPage extends StatefulWidget {
  final String pass;
  const GamesControlPage({super.key, required this.pass});
  @override
  State<GamesControlPage> createState() => _GamesControlPageState();
}

class _GamesControlPageState extends State<GamesControlPage> {
  Map<String, double> luck = {}, wins = {}, drag = {}; // drag = a slider being moved, before it is saved
  bool busy = false;
  int day = 0; // 0 today, 1 yesterday
  String open = 'bf';

  @override
  void initState() {
    super.initState();
    AppCfg.pull().then((_) {
      if (mounted) setState(() {});
    });
    _luck({});
  }

  Future<void> _luck(Map<String, dynamic> m) async {
    final r = await Guard.post('/ban/luck', {'pass': widget.pass, ...m});
    if (!mounted) return;
    if (r['ok'] == true) {
      setState(() => luck = {for (final e in ((r['luck'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toDouble()});
      wins = {for (final e in ((r['wins'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toDouble()};
      drag = {};
      if (m.isNotEmpty) toast(context, 'Saved - starts in about 3 minutes, for everyone');
    } else {
      toast(context, '${r['error'] ?? 'Not saved'}');
    }
  }

  Future<void> _save(Map<String, dynamic> part) async {
    if (busy) return;
    setState(() => busy = true);
    final r = await Guard.post('/ban/setconfig', {'pass': widget.pass, 'config': part});
    if (!mounted) return;
    setState(() {
      busy = false;
      drag = {};
      if (r['ok'] == true) AppCfg.c = Map<String, dynamic>.from(r['config'] as Map);
    });
    toast(context, r['ok'] == true ? 'Saved - every phone gets it within 2 minutes' : '${r['error'] ?? 'Not saved'}');
  }

  Widget _slide(String key, String title, String sub, double value, void Function(int) save) {
    final v = (drag[key] ?? value).clamp(10.0, 100.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(title, style: const TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.w800))),
        Text('${v.round()}%', style: const TextStyle(color: kGold, fontSize: 22, fontWeight: FontWeight.w900)),
      ]),
      Slider(
        value: v.toDouble(),
        min: 10,
        max: 100,
        divisions: 90,
        activeColor: kGold,
        label: '${v.round()}%',
        onChanged: (x) => setState(() => drag[key] = x),
        onChangeEnd: (x) => save(x.round()),
      ),
      Text(sub, style: const TextStyle(color: kSub, fontSize: 12.5)),
    ]);
  }

  Widget _box(Widget child, List<Color> c) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16), gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c), border: Border.all(color: kGold.withValues(alpha: 0.6))),
        child: child,
      );

  Widget _num(String a, int n, Color c) => Expanded(
        child: Column(children: [
          FittedBox(child: Text(fmt(n), style: TextStyle(color: c, fontSize: 17, fontWeight: FontWeight.w900))),
          Text(a, style: const TextStyle(color: kSub, fontSize: 11.5)),
        ]),
      );

  /// of 1 coin played this much comes back when every round has a winner
  double _full(WheelGame g) => [for (var i = 0; i < g.items.length; i++) wheelChance(g, i, luck[g.key] ?? 1.0) * g.items[i].x].reduce((a, b) => a + b) / g.items.length;
  double get _backNow => [for (final g in kWheelGames) _full(g) * (wins[g.key] ?? 100)].reduce((a, b) => a + b) / kWheelGames.length;

  /// owner 28 Dec: a win pays the full number on the box, in coins; how much comes back over all rounds is set here for every
  /// game at once (his 800 of every 1,000), by the rounds without a winner. The "?" page of each game shows the new chances.
  Future<void> _backAll(int pct) async {
    if (busy) return;
    setState(() => busy = true);
    final bad = <String>[];
    Map<String, dynamic> r = const {};
    for (final g in kWheelGames) {
      final full = _full(g);
      try {
        final x = await Guard.post('/ban/luck', {'pass': widget.pass, 'g': g.key, 'w': (pct / full).round().clamp(10, 100)});
        x['ok'] == true ? r = x : bad.add(wheelName(g));
      } catch (_) {
        bad.add(wheelName(g));
      }
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      drag = {};
      if (r['wins'] is Map) wins = {for (final e in (r['wins'] as Map).entries) '${e.key}': (e.value as num).toDouble()};
    });
    toast(context, bad.isEmpty ? 'Saved for all games - starts in about 3 minutes' : 'Not saved: ${bad.join(', ')}');
  }

  Widget _game(WheelGame g) {
    final name = wheelName(g);
    final on = AppCfg.gameOn(name);
    final l = luck[g.key] ?? 1.0;
    final w = (drag[g.key] ?? wins[g.key] ?? 100.0).roundToDouble();
    final back = [for (var i = 0; i < g.items.length; i++) wheelChance(g, i, l) * g.items[i].x * w];
    return Card(
      color: kCard2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            WheelIcon(g, size: 54),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(color: kText, fontSize: 17, fontWeight: FontWeight.w900)),
                Text(on ? 'Open for everyone' : 'Closed', style: TextStyle(color: on ? const Color(0xFF4CD964) : const Color(0xFFFF6B6B), fontSize: 13)),
              ]),
            ),
            Switch(
              value: on,
              onChanged: (v) {
                final off = [for (final x in (AppCfg.c['gamesOff'] as List?) ?? const []) '$x']..remove(name);
                if (!v) off.add(name);
                _save({'gamesOff': off});
              },
            ),
          ]),
          const SizedBox(height: 10),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: wheelDayDoc(g.key, day).snapshots(),
            builder: (_, s) {
              final d = s.data?.data() ?? const <String, dynamic>{};
              final p = ((d['p'] ?? 0) as num).toInt(), w = ((d['w'] ?? 0) as num).toInt(), n = ((d['u'] as Map?) ?? const {}).length;
              return Row(children: [
                _num('Played', p, const Color(0xFFFFC65C)),
                _num('Won', w, const Color(0xFF7CFF9A)),
                _num('Winners', n, kText),
              ]);
            },
          ),
          const SizedBox(height: 12),
          _slide(g.key, 'Winning rounds', '${w.round()} of 100 rounds have a winner, ${100 - w.round()} have no winner.', wins[g.key] ?? 100, (x) => _luck({'g': g.key, 'w': x})),
          const SizedBox(height: 12),
          const Text('Size of the wins', style: TextStyle(color: kText, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final e in _luckNames.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: (l - e.key).abs() < 0.001,
                onSelected: (_) => _luck({'g': g.key, 'a': e.key}),
              ),
          ]),
          const SizedBox(height: 6),
          Text(
              'X${g.items.map((e) => e.x).reduce(min)} comes ${(wheelChance(g, 0, l) * w).toStringAsFixed(1)}% of the time. '
              'Of every 100 played, ${back.reduce(min).toStringAsFixed(0)}-${back.reduce(max).toStringAsFixed(0)} come back ${kVibe ? 'as Beans' : 'in Coins'}.',
              style: const TextStyle(color: kSub, fontSize: 12.5)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final big = AppCfg.c['wheelBig'] == true;
    final most = ((AppCfg.c['wheelMax'] as num?) ?? 100000).toInt();
    return Scaffold(
      appBar: AppBar(title: const Text('Games control')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          for (final e in const ['Today', 'Yesterday'].asMap().entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: Text(e.value), selected: day == e.key, onSelected: (_) => setState(() => day = e.key)),
            ),
        ]),
        const SizedBox(height: 10),
        _box(
            _slide('lucky', 'Lucky gifts', 'About this much of the gold played on lucky gifts comes back to the players.', ((AppCfg.c['luckyPct'] as num?) ?? 82).toDouble(), (x) => _save({'luckyPct': x})),
            const [Color(0xFF5A2A10), Color(0xFF2A1420)]),
        _box(
            _slide(
                'all',
                'All games',
                'Winning rounds in all coin games at once. Below, every game also has its own slider.',
                [for (final g in kWheelGames) wins[g.key] ?? 100].reduce((a, b) => a + b) / kWheelGames.length,
                (x) => _luck({'g': 'all', 'w': x})),
            const [Color(0xFF2A1A6E), Color(0xFF1A1230)]),
        _box(
            _slide('back', 'Coins that come back (all games)', 'Of every 100 coins played, about this many come back over a long time. A win still pays the full number on the box.', _backNow, _backAll),
            const [Color(0xFF0E4A3A), Color(0xFF10201E)]),
        const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('The same for every player. The "?" page of each game and the Lucky tab always show the real numbers.', style: TextStyle(color: kSub, fontSize: 12.5))),
        for (final g in kWheelGames) _game(g),
        const Text('Chips (all games)', style: TextStyle(color: kText, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ChoiceChip(label: const Text(kVibe ? '20 - 5K' : '500 - 20K'), selected: !big, onSelected: (_) => _save({'wheelBig': false})),
          ChoiceChip(label: const Text('500 - 100K'), selected: big, onSelected: (_) => _save({'wheelBig': true})),
        ]),
        const SizedBox(height: 14),
        const Text('Most one person can play in a round', style: TextStyle(color: kText, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          for (final m in const [1000, 5000, 20000, 50000, 100000, 500000, 1000000, 0]) ChoiceChip(label: Text(m == 0 ? 'No limit' : fmt(m)), selected: most == m, onSelected: (_) => _save({'wheelMax': m})),
        ]),
        const SizedBox(height: 18),
        const Text('Leaderboard today', style: TextStyle(color: kText, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          for (final g in kWheelGames) ChoiceChip(label: Text(wheelName(g)), selected: open == g.key, onSelected: (_) => setState(() => open = g.key)),
        ]),
        const SizedBox(height: 8),
        Container(
          height: 380,
          decoration: BoxDecoration(color: const Color(0xFF1C1430), borderRadius: BorderRadius.circular(16)),
          child: WheelRank(open, key: ValueKey(open)),
        ),
      ]),
    );
  }
}
