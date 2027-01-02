// Owner Panel > Games control (owner 21 Dec): every coin game in one place - on/off, luck, chips, the most per round,
// how much was played and won, and the leaderboard. The luck is one setting for ALL players of a game (never for one
// person, and never the result of a round), and the "?" page of the game always shows the real chances.
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'flavor.dart';
import 'guard.dart' show Guard;
import 'me.dart' show fmt;
import 'ownerplus.dart' show AppCfg;
import 'savebtn.dart';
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
  Map<String, double> luck = {}, wins = {}; // what the server has
  bool loaded = false;
  String failed = '';
  int day = 0; // 0 today, 1 yesterday
  String open = 'bf';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (failed.isNotEmpty) setState(() => failed = '');
    final l = _luck({});
    await AppCfg.pull();
    final e = await l;
    if (!mounted) return;
    setState(() {
      failed = e ?? (AppCfg.c.isEmpty ? kNoAnswer : '');
      loaded = failed.isEmpty;
    });
  }

  Future<void> _last = Future.value();

  /// one after another: the server keeps the numbers of all games in one list
  Future<String?> _luck(Map<String, dynamic> m) {
    final job = _last.then((_) => _send(m));
    _last = job.then((_) {});
    return job;
  }

  /// null = the server answered with exactly this value
  Future<String?> _send(Map<String, dynamic> m) async {
    try {
      final r = await Guard.post('/ban/luck', {'pass': widget.pass, ...m});
      if (r['ok'] != true) return '${r['error'] ?? kNoAnswer}';
      Map<String, double> read(String k) => {for (final e in ((r[k] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toDouble()};
      luck = read('luck');
      wins = read('wins');
      if (mounted) setState(() {});
      for (final g in kWheelGames) {
        if (m['g'] != g.key && m['g'] != 'all') continue;
        if (m['w'] != null && _w(g) != m['w'] || m['a'] != null && ((luck[g.key] ?? 1) - (m['a'] as num)).abs() > 0.001) {
          return 'the server kept another value. Press Save again.';
        }
      }
      return null;
    } catch (_) {
      return kNoAnswer;
    }
  }

  Future<String?> _after(Future<String?> job) async {
    final e = await job;
    if (mounted) setState(() {});
    return e;
  }

  Future<String?> _save(Map<String, dynamic> part) => _after(AppCfg.store(widget.pass, (_) => part));

  int _w(WheelGame g) => (wins[g.key] ?? 100).round();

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
  double _backOf(Map<String, int> w) => [for (final g in kWheelGames) _full(g) * w[g.key]!].reduce((a, b) => a + b) / kWheelGames.length;
  int get _backNow => _backOf({for (final g in kWheelGames) g.key: _w(g)}).round();

  /// more can not come back: then every round of every game has a winner (owner 1 Jan: he set 100 here and it went back to 95)
  int get _backMost => _backOf({for (final g in kWheelGames) g.key: 100}).round();

  /// the winning rounds of each game so that [pct] of 100 come back over all games; a game that is already at 100 gives no more,
  /// so the others make up for it and the saved number is the one that was picked
  Map<String, int> _plan(int pct) {
    var lo = 0.0, hi = 400.0;
    Map<String, int> at(double p) => {for (final g in kWheelGames) g.key: (p / _full(g)).round().clamp(10, 100)};
    if (pct >= _backMost) return at(hi);
    for (var i = 0; i < 40; i++) {
      final m = (lo + hi) / 2;
      _backOf(at(m)) < pct ? lo = m : hi = m;
    }
    return at(hi);
  }

  /// owner 28 Dec: a win pays the full number on the box, in coins; how much comes back over all rounds is set here for every
  /// game at once (his 800 of every 1,000), by the rounds without a winner. The "?" page of each game shows the new chances.
  Future<String?> _backAll(int pct) async {
    final want = _plan(pct);
    final to = <Map<String, dynamic>>[];
    if (want.values.toSet().length == 1) {
      to.add({'g': 'all', 'w': want.values.first});
    } else {
      for (final g in kWheelGames) {
        if (_w(g) != want[g.key]) to.add({'g': g.key, 'w': want[g.key]});
      }
    }
    String? no;
    for (var i = 0; i < to.length; i++) {
      // the server's store takes one change a second
      if (i > 0) await Future.delayed(const Duration(milliseconds: 1100));
      no = await _luck(to[i]);
      if (no != null) {
        await Future.delayed(const Duration(milliseconds: 1500));
        no = await _luck(to[i]);
      }
      if (no != null) return no;
    }
    final bad = [for (final g in kWheelGames) if (_w(g) != want[g.key]) wheelName(g)];
    return bad.isEmpty ? null : '${bad.join(', ')}. Press Save again.';
  }

  Widget _game(WheelGame g) {
    final name = wheelName(g);
    final on = AppCfg.gameOn(name);
    final l = luck[g.key] ?? 1.0;
    final w = _w(g).toDouble();
    final back = [for (var i = 0; i < g.items.length; i++) wheelChance(g, i, l) * g.items[i].x * w];
    return Card(
      color: kCard2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Setting<bool>(
            key: ValueKey('on ${g.key}'),
            value: on,
            save: (v) => _after(AppCfg.storeOff(widget.pass, 'gamesOff', name, v)),
            builder: (_, v, set) => Row(children: [
              WheelIcon(g, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(color: kText, fontSize: 17, fontWeight: FontWeight.w900)),
                  Text(v ? 'Open for everyone' : 'Closed', style: TextStyle(color: v ? const Color(0xFF4CD964) : const Color(0xFFFF6B6B), fontSize: 13)),
                ]),
              ),
              Switch(value: v, onChanged: set),
            ]),
          ),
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
          Setting<int>(
            key: ValueKey('wins ${g.key}'),
            value: _w(g),
            save: (v) => _luck({'g': g.key, 'w': v}),
            builder: (_, v, set) => PercentLine(title: 'Winning rounds', sub: '$v of 100 rounds have a winner, ${100 - v} have no winner.', value: v, set: set),
          ),
          const SizedBox(height: 12),
          const Text('Size of the wins', style: TextStyle(color: kText, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Setting<double>(
            key: ValueKey('size ${g.key}'),
            value: l,
            save: (v) => _luck({'g': g.key, 'a': v}),
            builder: (_, v, set) => Wrap(spacing: 8, children: [
              for (final e in _luckNames.entries) ChoiceChip(label: Text(e.value), selected: (v - e.key).abs() < 0.001, onSelected: (_) => set(e.key)),
            ]),
          ),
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
    final all = [for (final g in kWheelGames) _w(g)];
    final lo = all.reduce(min), hi = all.reduce(max), differ = lo != hi;
    final most = ((AppCfg.c['wheelMax'] as num?) ?? 100000).toInt();
    return Scaffold(
      appBar: AppBar(title: const Text('Games control')),
      body: !loaded
          ? Center(
              child: failed.isEmpty
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('The settings did not come: $failed', textAlign: TextAlign.center, style: const TextStyle(color: kSub)),
                        const SizedBox(height: 10),
                        FilledButton(onPressed: _load, child: const Text('Try again')),
                      ])))
          : ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          for (final e in const ['Today', 'Yesterday'].asMap().entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: Text(e.value), selected: day == e.key, onSelected: (_) => setState(() => day = e.key)),
            ),
        ]),
        const SizedBox(height: 10),
        const Text('Every setting has its own Save button. Games start with a new number about 3 minutes after Saved, for everyone.', style: TextStyle(color: kSub, fontSize: 12.5)),
        const SizedBox(height: 10),
        _box(
            Setting<int>(
              key: const ValueKey('lucky'),
              value: ((AppCfg.c['luckyPct'] as num?) ?? 82).round(),
              save: (v) => _save({'luckyPct': v}),
              builder: (_, v, set) => PercentLine(title: 'Lucky gifts', sub: 'About this much of the gold played on lucky gifts comes back to the players.', value: v, set: set),
            ),
            const [Color(0xFF5A2A10), Color(0xFF2A1420)]),
        _box(
            Setting<int>(
              key: const ValueKey('all'),
              value: lo,
              save: (v) => _luck({'g': 'all', 'w': v}),
              builder: (_, v, set) => PercentLine(
                  title: 'All games: winning rounds',
                  sub: '${differ ? 'Now the games differ, from $lo to $hi. Save gives all of them $v. ' : ''}Below, every game also has its own line.',
                  value: v,
                  set: set),
            ),
            const [Color(0xFF2A1A6E), Color(0xFF1A1230)]),
        _box(
            Setting<int>(
              key: const ValueKey('back'),
              value: _backNow,
              save: _backAll,
              builder: (_, v, set) => PercentLine(
                  title: 'Coins that come back (all games)',
                  sub: 'Of every 100 coins played, about this many come back over a long time. A win still pays the full number on the box. '
                      '$_backMost is the most: then every round has a winner. Saving this changes the winning rounds of every game.',
                  value: v,
                  max: _backMost,
                  set: set),
            ),
            const [Color(0xFF0E4A3A), Color(0xFF10201E)]),
        const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text('The same for every player. The "?" page of each game and the Lucky tab always show the real numbers.', style: TextStyle(color: kSub, fontSize: 12.5))),
        for (final g in kWheelGames) _game(g),
        const Text('Chips (all games)', style: TextStyle(color: kText, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Setting<bool>(
          key: const ValueKey('chips'),
          value: big,
          save: (v) => _save({'wheelBig': v}),
          builder: (_, v, set) => Wrap(spacing: 8, children: [
            ChoiceChip(label: const Text(kVibe ? '20 - 5K' : '500 - 20K'), selected: !v, onSelected: (_) => set(false)),
            ChoiceChip(label: const Text('500 - 100K'), selected: v, onSelected: (_) => set(true)),
          ]),
        ),
        const SizedBox(height: 14),
        const Text('Most one person can play in a round', style: TextStyle(color: kText, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Setting<int>(
          key: const ValueKey('most'),
          value: most,
          save: (v) => _save({'wheelMax': v}),
          builder: (_, v, set) => Wrap(spacing: 8, children: [
            for (final m in const [1000, 5000, 20000, 50000, 100000, 500000, 1000000, 0]) ChoiceChip(label: Text(m == 0 ? 'No limit' : fmt(m)), selected: v == m, onSelected: (_) => set(m)),
          ]),
        ),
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
