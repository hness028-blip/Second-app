// Wheel games in rooms: Bounty Football, Luxury Car, Speed Racing (owner 21 Dec, like the videos he showed; teams and
// cars are our own designs). Everyone in the app plays the same round. The SERVER picks the result and tells it only
// after the time to play is over, so no phone can know or change it. The chances are fixed and shown under "?".
// Coins played are spent; what is won is BEANS: beans stay in the games (never gold, gifts, diamonds or salary).
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart' show Guard;
import 'codeentry.dart' show codeEntryIcon;
import 'flowfx.dart' show FlowFrame, WaveRing;
import 'me.dart' show Item, fmt, kCars, kFrames, kWaves, toast;
import 'ownerplus.dart' show AppCfg;
import 'state.dart';
import 'ui.dart' show Avatar;

class WheelItem {
  final String name, art; // art = a 3D picture in assets/f3d (empty = the drawn sign)
  final IconData icon;
  final Color a, b;
  final int x;
  const WheelItem(this.name, this.x, this.icon, this.a, this.b, [this.art = '']);
}

class WheelGame {
  final String key, title, no;
  final List<WheelItem> items;
  final List<int> ring; // which item stands where around the board
  final List<Color> bg;
  final Color rim, board, ringCol;
  final bool shield;
  const WheelGame(this.key, this.title, this.no, this.items, this.ring, this.bg, this.rim, this.board, this.ringCol, this.shield);
}

const _ringA = [9, 1, 2, 0, 6, 5, 4, 3, 8, 0, 5, 3, 7, 4, 2, 1];

// order of the items = order on the board (left, right, next line ...)
const kFootball = WheelGame('bf', 'BOUNTY FOOTBALL', 'football', [
  WheelItem('Lions', 2, Icons.sports_soccer_rounded, Color(0xFF5AA9FF), Color(0xFF143B8F), 'lion'),
  WheelItem('Tigers', 5, Icons.sports_soccer_rounded, Color(0xFFFF7A6B), Color(0xFF9B1420), 'tiger_face'),
  WheelItem('Dragons', 8, Icons.sports_soccer_rounded, Color(0xFFFFD24A), Color(0xFFB02A00), 'dragon'),
  WheelItem('Bears', 18, Icons.sports_soccer_rounded, Color(0xFFB9C7DA), Color(0xFF33445F), 'bear'),
  WheelItem('Dolphins', 20, Icons.sports_soccer_rounded, Color(0xFF6FF0E0), Color(0xFF00647A), 'dolphin'),
  WheelItem('Peacocks', 30, Icons.sports_soccer_rounded, Color(0xFF7CF08A), Color(0xFF0C6B35), 'peacock'),
  WheelItem('Unicorns', 50, Icons.sports_soccer_rounded, Color(0xFFFFB3EC), Color(0xFF8A1F8F), 'unicorn'),
  WheelItem('Pandas', 66, Icons.sports_soccer_rounded, Color(0xFFFFFFFF), Color(0xFF4A4A55), 'panda'),
  WheelItem('Swans', 88, Icons.sports_soccer_rounded, Color(0xFFCDB8FF), Color(0xFF4A22A8), 'swan'),
  WheelItem('Whales', 100, Icons.sports_soccer_rounded, Color(0xFFFFE79A), Color(0xFFB8860B), 'spouting_whale'),
], _ringA, [Color(0xFF0B3A8C), Color(0xFF1E7A34), Color(0xFF0E4A1D)], Color(0xFFFFB52E), Color(0xFF3F9A52), Color(0xFF0F3F1C), true);

const _cars = [
  ['Volt', Icons.bolt_rounded, Color(0xFF7CC4FF), Color(0xFF0B4FB0)],
  ['Nova', Icons.auto_awesome_rounded, Color(0xFFE8EEF8), Color(0xFF34507A)],
  ['Jet', Icons.flight_rounded, Color(0xFFDDE3EA), Color(0xFF59646F)],
  ['Titan', Icons.shield_rounded, Color(0xFFFF9A9A), Color(0xFF8A1020)],
  ['Terra', Icons.terrain_rounded, Color(0xFF7FE59A), Color(0xFF0B6B32)],
  ['Blaze', Icons.local_fire_department_rounded, Color(0xFFFFC36B), Color(0xFFB53A00)],
  ['Storm', Icons.cyclone_rounded, Color(0xFFC7A6FF), Color(0xFF4B1FA8)],
  ['Falcon', Icons.flutter_dash_rounded, Color(0xFFFFE76B), Color(0xFFB08400)],
  ['Royal', Icons.workspace_premium_rounded, Color(0xFFFFD0F0), Color(0xFF99247A)],
  ['Emperor', Icons.diamond_rounded, Color(0xFFFFF0B0), Color(0xFFD00036)],
];
List<WheelItem> _carItems(List<int> x) =>
    [for (var i = 0; i < 10; i++) WheelItem(_cars[i][0] as String, x[i], _cars[i][1] as IconData, _cars[i][2] as Color, _cars[i][3] as Color)];

final kLuxuryCar = WheelGame('lc', 'LUXURY CAR', 'car', _carItems(const [2, 5, 7, 12, 19, 31, 50, 69, 88, 157]), _ringA,
    const [Color(0xFF2A0F5E), Color(0xFF5B1FB0), Color(0xFF1B0A44)], const Color(0xFFE6D6FF), const Color(0xFF9A3BEA), const Color(0xFF3B1180), false);
final kSpeedRacing = WheelGame('sr', 'SPEED RACING', 'race', _carItems(const [2, 5, 8, 18, 20, 30, 50, 66, 88, 100]), _ringA,
    const [Color(0xFF1A1038), Color(0xFF3A1B5E), Color(0xFF120A2A)], const Color(0xFF5FA8FF), const Color(0xFFC9486A), const Color(0xFF7A1230), false);

/// today's winnings in the wheel games: four chests give extra Beans (500 / 50K / 1M / 10M won in a day)
const _steps = [500, 50000, 1000000, 10000000];
const _gift = [20, 500, 10000, 100000];

class _Day {
  static int won = 0;
  static Set<int> got = {};
  static String _d = '';
  static String get _today => DateTime.now().toIso8601String().substring(0, 10);
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final l = (p.getString('wheelDay_${Me.uid}') ?? '').split('|');
    _d = _today;
    final ok = l.length == 3 && l[0] == _d;
    won = ok ? int.tryParse(l[1]) ?? 0 : 0;
    got = ok ? {for (final x in l[2].split(',')) if (x.isNotEmpty) int.parse(x)} : {};
  }

  static Future<void> _save() async => (await SharedPreferences.getInstance()).setString('wheelDay_${Me.uid}', '$_d|$won|${got.join(',')}');
  static void add(int n) {
    if (_d != _today) {
      _d = _today;
      won = 0;
      got = {};
    }
    won += n;
    _save();
  }
}

/// true chance of an item: 1/x shared out to 100% - the same rule the server uses
double wheelChance(WheelGame g, int i) => (1 / g.items[i].x) / g.items.fold<double>(0, (s, e) => s + 1 / e.x);

/// coins played in rounds whose result is not paid yet (kept on the phone: closing the app never loses a win)
class _Pend {
  static List<Map<String, dynamic>> l = [];
  static bool _read = false;
  static Future<void> load() async {
    if (_read) return;
    _read = true;
    try {
      l = [for (final e in jsonDecode((await SharedPreferences.getInstance()).getString('wheelPend_${Me.uid}') ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {}
  }

  static Future<void> save() async => (await SharedPreferences.getInstance()).setString('wheelPend_${Me.uid}', jsonEncode(l));
}

Future<void> openWheel(BuildContext context, WheelGame g) async {
  if (!AppCfg.gameOn(_nameOf(g))) {
    toast(context, 'This game is closed right now');
    return;
  }
  final p = await SharedPreferences.getInstance();
  if (p.getBool('wheelOk') != true) {
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Only for 18 and older'),
        content: const Text('This is a game of luck - most rounds are lost.\n\nCoins you play are spent. You win Beans: play again with them in the games. '
            'Beans also get you frames, rides and mic waves for some days. They can not be changed into gold, gifts, diamonds or money.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Leave')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('I am 18 or older')),
        ],
      ),
    );
    if (ok != true) return;
    await p.setBool('wheelOk', true);
  }
  if (!context.mounted) return;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => WheelSheet(g),
  );
}

String _nameOf(WheelGame g) => const {'bf': 'Bounty Football', 'lc': 'Luxury Car', 'sr': 'Speed Racing'}[g.key] ?? g.title;

/// the round (or shield) sign of a team / car
class WheelSign extends StatelessWidget {
  final WheelItem it;
  final double size;
  final bool shield;
  const WheelSign(this.it, {super.key, required this.size, this.shield = false});
  @override
  Widget build(BuildContext context) {
    final inner = it.art.isEmpty
        ? Icon(it.icon, size: size * 0.58, color: Colors.white, shadows: const [Shadow(color: Colors.black54, blurRadius: 3, offset: Offset(0, 1))])
        : Image.asset('assets/f3d/${it.art}.png', width: size * 0.66, height: size * 0.66, fit: BoxFit.contain, gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Icon(it.icon, size: size * 0.58, color: Colors.white));
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shield
              ? BorderRadius.only(
                  topLeft: Radius.circular(size * 0.2), topRight: Radius.circular(size * 0.2), bottomLeft: Radius.circular(size * 0.5), bottomRight: Radius.circular(size * 0.5))
              : BorderRadius.circular(size),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [it.a, it.b]),
          border: Border.all(color: const Color(0xFFFFE9B0), width: max(1.0, size * 0.045)),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Center(child: inner),
      ),
    );
  }
}

class WheelSheet extends StatefulWidget {
  final WheelGame g;
  const WheelSheet(this.g, {super.key});
  @override
  State<WheelSheet> createState() => _WheelSheetState();
}

const _cycle = 45.0, _play = 30.0, _open = 31.0, _stop = 38.0; // seconds: play 0-30, lights 31-38, result 38-45
const _chips = [20, 100, 500, 1000, 5000];
const _chipCol = [Color(0xFF23A84A), Color(0xFF2476E0), Color(0xFF9333D6), Color(0xFFC98A12), Color(0xFFD42A2A)];
const _maxRound = 100000;

class _WheelSheetState extends State<WheelSheet> {
  WheelGame get g => widget.g;
  Timer? _t, _flushT;
  StreamSubscription? _sub;
  int? _off; // server clock - phone clock
  int round = -1;
  double t = 0;
  int? result; // of this round, known only after the play time
  bool asking = false;
  DateTime _nextAsk = DateTime(2000);
  List<int> hist = [];
  Map<int, int> mine = {}, last = {}, _send = {};
  Map<int, int> total = {};
  List<Map<String, dynamic>> winners = [];
  int chip = 0, won = 0;
  bool beans = false, paid = false;
  String err = '';
  final rnd = Random();

  @override
  void initState() {
    super.initState();
    beans = Me.beans >= _chips.first && !Me.isOwner;
    _Pend.load().then((_) => _ask());
    _Day.load();
    _t = Timer.periodic(const Duration(milliseconds: 90), (_) => _tick());
    _flushT = Timer.periodic(const Duration(seconds: 3), (_) => _flush());
  }

  @override
  void dispose() {
    _t?.cancel();
    _flushT?.cancel();
    _flush();
    _sub?.cancel();
    super.dispose();
  }

  DocumentReference<Map<String, dynamic>> _doc(int r) => Cloud.db.collection('wheel').doc('${g.key}_$r');

  /// time + last results + results of rounds I still have coins in
  Future<void> _ask() async {
    if (asking || DateTime.now().isBefore(_nextAsk)) return;
    asking = true;
    _nextAsk = DateTime.now().add(const Duration(milliseconds: 1500));
    try {
      final a = DateTime.now().millisecondsSinceEpoch;
      final want = <int>{for (final p in _Pend.l) if (p['g'] == g.key) (p['r'] as num).toInt(), if (round >= 0) round}.take(20).toList();
      final x = await Guard.post('/ban/wheel', {'g': g.key, 'rounds': want});
      final z = DateTime.now().millisecondsSinceEpoch;
      if (x['ok'] != true) throw x['error'] ?? 'Error';
      _off = (x['now'] as num).toInt() - (a + z) ~/ 2;
      final res = (x['res'] as Map?) ?? const {};
      hist = [for (final h in (x['hist'] as List?) ?? const []) (h as num).toInt()];
      if (res['$round'] is num) result = (res['$round'] as num).toInt();
      _pay(res);
      err = '';
    } catch (_) {
      err = 'No connection - trying again...';
    }
    asking = false;
    if (mounted) setState(() {});
  }

  /// pays every finished round exactly once (this round's win is shown when the lights stop)
  void _pay(Map res) {
    var got = 0;
    final left = <Map<String, dynamic>>[];
    for (final p in _Pend.l) {
      final w = res['${p['r']}'];
      if (p['g'] != g.key || w is! num) {
        left.add(p);
        continue;
      }
      final i = w.toInt();
      final n = (((p['b'] as Map)['$i'] as num?) ?? 0).toInt() * g.items[i].x;
      got += n;
      if (p['r'] == round) won = n;
    }
    if (left.length == _Pend.l.length) return;
    _Pend.l = left;
    _Pend.save();
    if (got > 0) {
      Me.beans += got;
      _Day.add(got);
      Me.save();
    }
    if (won > 0 && Cloud.user != null && !Me.hidden) {
      _doc(round).set({
        'w': {Cloud.user!.uid: {'n': Me.name, 'x': won, 'sid': Me.shownId}}
      }, SetOptions(merge: true)).catchError((_) {});
    }
  }

  void _tick() {
    if (!mounted) return;
    if (_off == null) {
      _ask();
      return;
    }
    final now = (DateTime.now().millisecondsSinceEpoch + _off!) / 1000;
    final r = now ~/ _cycle;
    t = now - r * _cycle;
    if (r != round) {
      _flush();
      if (mine.isNotEmpty) last = Map.of(mine);
      round = r;
      result = null;
      won = 0;
      mine = {};
      total = {};
      winners = [];
      _sub?.cancel();
      _sub = _doc(r).snapshots().listen((s) {
        final d = s.data() ?? const {};
        final b = (d['b'] as Map?) ?? const {};
        final w = [for (final v in ((d['w'] as Map?) ?? const {}).values) Map<String, dynamic>.from(v as Map)]..sort((p, q) => ((q['x'] ?? 0) as num).compareTo((p['x'] ?? 0) as num));
        if (!mounted) return;
        setState(() {
          total = {for (final e in b.entries) int.parse(e.key.toString()): (e.value as num).toInt()};
          winners = w.take(3).toList();
        });
      }, onError: (_) {});
      if (rnd.nextInt(4) == 0) _doc(r - 40).delete().catchError((_) {}); // old rounds are cleaned up
      _nextAsk = DateTime(2000);
      _ask();
    }
    if (t >= _open && result == null) _ask();
    setState(() {});
  }

  bool get canPlay => _off != null && t < _play;

  void _bet(int i, int n) {
    if (!canPlay) {
      toast(context, 'Wait for the next round');
      return;
    }
    if (mine.values.fold<int>(0, (a, b) => a + b) + n > _maxRound) {
      toast(context, 'Most ${fmt(_maxRound)} in one round');
      return;
    }
    if (beans) {
      if (Me.beans < n) {
        toast(context, 'Not enough beans - tap the balance to play with gold');
        return;
      }
      Me.beans -= n;
    } else if (!Me.spend(n)) {
      toast(context, 'Not enough gold');
      return;
    }
    mine[i] = (mine[i] ?? 0) + n;
    _send[i] = (_send[i] ?? 0) + n;
    var p = _Pend.l.where((e) => e['g'] == g.key && e['r'] == round).firstOrNull;
    if (p == null) {
      p = {'g': g.key, 'r': round, 'b': <String, dynamic>{}};
      _Pend.l.add(p);
    }
    final b = p['b'] as Map;
    b['$i'] = ((b['$i'] as num?) ?? 0) + n;
    _Pend.save();
    Me.save();
    setState(() {});
  }

  void _flush() {
    if (_send.isEmpty || round < 0) return;
    final s = _send;
    _send = {};
    _doc(round).set({
      'b': {for (final e in s.entries) '${e.key}': FieldValue.increment(e.value)}
    }, SetOptions(merge: true)).catchError((_) {});
  }

  void _repeat() {
    if (last.isEmpty) {
      toast(context, 'Nothing played before');
      return;
    }
    if (mine.isNotEmpty) return;
    final all = last.values.fold<int>(0, (a, b) => a + b);
    if (!Me.isOwner && (beans ? Me.beans : Me.gold) < all) {
      toast(context, 'Not enough ${beans ? 'beans' : 'gold'}');
      return;
    }
    for (final e in last.entries) {
      _bet(e.key, e.value);
    }
  }

  /// where the running light is on the ring (null = off)
  int? get _light {
    if (result == null || t < _open) return null;
    final n = g.ring.length;
    final end = g.ring.indexOf(result!);
    if (t >= _stop) return end;
    final f = Curves.easeOutCubic.transform(((t - _open) / (_stop - _open)).clamp(0.0, 1.0));
    return ((n * 5 + end) * f).floor() % n;
  }

  void _rules() => showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(_nameOf(g)),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('Put chips on one or more signs in 30 seconds. The light stops on one sign: chips on it pay its X times in Beans, all other chips are lost.\n\n'
                  'The server picks the result by these fixed chances. They are the same for everyone and nobody changes them:'),
              const SizedBox(height: 8),
              for (var i = 0; i < g.items.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    WheelSign(g.items[i], size: 24, shield: g.shield),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${g.items[i].name}  x${g.items[i].x}')),
                    Text('${(wheelChance(g, i) * 100).toStringAsFixed(1)}%'),
                  ]),
                ),
              const SizedBox(height: 8),
              Text('Over a long time about ${(100 * wheelChance(g, 0) * g.items[0].x).toStringAsFixed(0)} of every 100 played come back as Beans.\n\n'
                  'Beans stay in the games: no gold, gifts, diamonds or money. Only for 18 and older. Play for fun and stop when it is not fun.'),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );

  Widget _round(IconData i, VoidCallback f) => GestureDetector(
        onTap: f,
        child: Container(
          width: 34,
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(shape: BoxShape.circle, color: g.board, border: Border.all(color: Colors.white70)),
          child: Icon(i, size: 19, color: Colors.white),
        ),
      );

  /// Win bar: four chests on a line, a full one can be opened
  Widget _chests() => Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.black45, border: Border.all(color: g.rim)),
          child: Column(children: [
            const Text('Won today', style: TextStyle(color: Colors.white70, fontSize: 9.5)),
            Text(fmt(_Day.won), style: const TextStyle(color: Color(0xFFFFE27A), fontWeight: FontWeight.w900, fontSize: 13)),
          ]),
        ),
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
              child: Container(
                  height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: _Day.won >= _steps[i] ? const Color(0xFFFFD34A) : Colors.white24))),
          GestureDetector(
            onTap: () {
              if (_Day.got.contains(i)) return;
              if (_Day.won < _steps[i]) {
                toast(context, 'Win ${fmt(_steps[i])} in one day: this chest gives ${fmt(_gift[i])} Beans');
                return;
              }
              setState(() {
                _Day.got.add(i);
                Me.beans += _gift[i];
              });
              _Day._save();
              Me.save();
              toast(context, '+${fmt(_gift[i])} Beans');
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(_Day.got.contains(i) ? Icons.check_circle_rounded : Icons.card_giftcard_rounded,
                  size: 23,
                  color: _Day.got.contains(i) ? const Color(0xFF7CFF9A) : (_Day.won >= _steps[i] ? const Color(0xFFFFD34A) : Colors.white60)),
              Text(fmt(_steps[i]), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
            ]),
          ),
        ],
      ]);

  Widget _chipW(int i, double s) => Container(
        width: s,
        height: s,
        decoration: BoxDecoration(shape: BoxShape.circle, color: _chipCol[i], border: Border.all(color: Colors.white, width: s * 0.09), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 3)]),
        child: Center(
            child: Text(_chips[i] >= 1000 ? '${_chips[i] ~/ 1000}K' : '${_chips[i]}', style: TextStyle(color: Colors.white, fontSize: s * 0.3, fontWeight: FontWeight.w900))),
      );

  Widget _board(double d) {
    final light = _light;
    final show = result != null && t >= _stop;
    Widget cell(int i) {
      final it = g.items[i];
      final left = i.isEven;
      final my = mine[i] ?? 0, all = max(total[i] ?? 0, my);
      final x = Text('X${it.x}', style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: d * 0.058, fontWeight: FontWeight.w900));
      final sign = WheelSign(it, size: d * 0.095, shield: g.shield);
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _bet(i, _chips[chip]),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: d * 0.018),
            decoration: BoxDecoration(
              color: show && result == i ? const Color(0x99FFE04A) : (my > 0 ? const Color(0x33FFFFFF) : null),
              border: Border.all(color: show && result == i ? const Color(0xFFFFE04A) : Colors.black26, width: show && result == i ? 2.5 : 0.6),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: left ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
              Row(mainAxisSize: MainAxisSize.min, children: left ? [sign, SizedBox(width: d * 0.015), x] : [x, SizedBox(width: d * 0.015), sign]),
              Text(my > 0 ? '${fmt(my)} / ${fmt(all)}' : fmt(all),
                  maxLines: 1, style: TextStyle(color: my > 0 ? const Color(0xFFFFE04A) : Colors.white70, fontSize: d * 0.03, fontWeight: FontWeight.w800)),
            ]),
          ),
        ),
      );
    }

    final n = g.ring.length;
    final s = d * 0.092;
    return SizedBox(
      width: d,
      height: d,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: g.ringCol,
            border: Border.all(color: g.rim, width: d * 0.018),
            boxShadow: [BoxShadow(color: g.rim.withValues(alpha: 0.6), blurRadius: 14)],
          ),
        ),
        SizedBox(
          width: d * 0.755,
          height: d * 0.755,
          child: ClipOval(
            child: ColoredBox(
              color: g.board,
              child: Column(children: [
                for (var r = 0; r < 5; r++) Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cell(r * 2), cell(r * 2 + 1)])),
              ]),
            ),
          ),
        ),
        for (var k = 0; k < n; k++)
          Transform.translate(
            offset: Offset(sin(2 * pi * k / n), -cos(2 * pi * k / n)) * (d * 0.427),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: light == k ? const [BoxShadow(color: Color(0xFFFFE96B), blurRadius: 14, spreadRadius: 5)] : null,
              ),
              child: WheelSign(g.items[g.ring[k]], size: light == k ? s * 1.15 : s, shield: g.shield),
            ),
          ),
        if (_off != null && t >= _play && t < _open + 0.4)
          IgnorePointer(
            child: Text(t < _play + 0.8 ? 'STOP' : 'GO!',
                style: TextStyle(fontSize: d * 0.17, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: const Color(0xFFFFE96B), shadows: const [Shadow(color: Color(0xFFB85A00), blurRadius: 14)])),
          ),
      ]),
    );
  }

  Widget _resultBox(double h) {
    final it = g.items[result!];
    final played = mine.isNotEmpty;
    return Container(
      height: h,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [g.ringCol, Colors.black]),
        border: Border.all(color: g.rim, width: 1.4),
      ),
      child: FittedBox(
        child: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              WheelSign(it, size: 64, shield: g.shield),
              const SizedBox(width: 14),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text('X${it.x}', style: const TextStyle(color: Color(0xFFFFE04A), fontSize: 30, fontWeight: FontWeight.w900)),
              ]),
            ]),
            const SizedBox(height: 4),
            Text(won > 0 ? 'You won ${fmt(won)} Beans!' : (played ? 'Not this time' : 'You did not play this round'),
                style: TextStyle(color: won > 0 ? const Color(0xFF7CFF9A) : Colors.white70, fontSize: won > 0 ? 20 : 14, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('Top winners of this round', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 4),
            if (winners.isEmpty) const Text('Nobody won this round', style: TextStyle(color: Colors.white54, fontSize: 13)),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final w in winners)
                Column(children: [
                  Avatar('${w['n'] ?? '?'}'.isEmpty ? '?' : '${w['n']}', size: 36),
                  SizedBox(width: 90, child: Text('${w['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12))),
                  Text(fmt(((w['x'] ?? 0) as num).toInt()), style: const TextStyle(color: Color(0xFFFFE04A), fontWeight: FontWeight.w900, fontSize: 13)),
                ]),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.of(context).size;
    final d = min(sz.width * 0.95, sz.height * 0.46);
    final left = canPlay ? (_play - t).ceil() : 0;
    final myAll = mine.values.fold<int>(0, (a, b) => a + b);
    final all = max(total.values.fold<int>(0, (a, b) => a + b), myAll);
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: g.bg),
          border: Border(top: BorderSide(color: g.rim, width: 2)),
        ),
        child: Stack(alignment: Alignment.bottomCenter, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(g.title,
                  style: const TextStyle(
                      fontSize: 25, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, letterSpacing: 1.5, color: Color(0xFFFFE27A), shadows: [Shadow(color: Color(0xFF7A2E00), offset: Offset(0, 3), blurRadius: 2)])),
              const SizedBox(height: 6),
              Row(children: [
                _round(Icons.reply_rounded, () => Navigator.pop(context)),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => beans = !beans),
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: Colors.black38, border: Border.all(color: Colors.white38)),
                      child: Row(children: [
                        Text(beans ? 'Beans' : 'Gold', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                        const Spacer(),
                        Icon(beans ? Icons.spa_rounded : Icons.monetization_on_rounded, size: 18, color: beans ? const Color(0xFFFF9A5A) : const Color(0xFFFFD34A)),
                        const SizedBox(width: 4),
                        Text(fmt(beans ? Me.beans : Me.gold), style: const TextStyle(color: Color(0xFFFFE27A), fontWeight: FontWeight.w900)),
                        const Icon(Icons.swap_horiz_rounded, size: 18, color: Colors.white70),
                      ]),
                    ),
                  ),
                ),
                _round(Icons.storefront_rounded, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BeansShopPage())).then((_) {
                      if (mounted) setState(() {});
                    })),
                _round(Icons.question_mark_rounded, _rules),
                Container(
                  width: 46,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: left > 0 && left <= 5 ? const Color(0xFFD42A2A) : Colors.black54, border: Border.all(color: g.rim)),
                  child: Text(_off == null ? '..' : (canPlay ? '${left}s' : '-'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16)),
                ),
              ]),
              const SizedBox(height: 6),
              _chests(),
              const SizedBox(height: 4),
              _board(d),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                    child: Text(err.isNotEmpty ? err : 'All: ${fmt(all)}    Me: ${fmt(myAll)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13))),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE06A1A), visualDensity: VisualDensity.compact),
                    onPressed: canPlay && mine.isEmpty && last.isNotEmpty ? _repeat : null,
                    child: const Text('REPEAT')),
              ]),
              // the last results, newest first
              Container(
                height: 34,
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: Colors.black38, border: Border.all(color: g.rim.withValues(alpha: 0.7))),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final h in hist.take(12)) WheelSign(g.items[h], size: 24, shield: g.shield)]),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                for (var i = 0; i < _chips.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => chip = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: Colors.black45,
                        border: Border.all(color: chip == i ? const Color(0xFFFFE04A) : Colors.white24, width: chip == i ? 2.6 : 1),
                      ),
                      child: _chipW(i, sz.width * 0.125),
                    ),
                  ),
              ]),
            ]),
          ),
          if (result != null && t >= _stop + 0.7) _resultBox(sz.height * 0.3),
        ]),
      ),
    );
  }
}

/// Beans shop: frames, entry rides and mic waves for some days. Only for the person who won them - nothing here can
/// be sent, sold or changed back.
class BeansShopPage extends StatefulWidget {
  const BeansShopPage({super.key});
  @override
  State<BeansShopPage> createState() => _BeansShopPageState();
}

class _BeansShopPageState extends State<BeansShopPage> {
  Widget _pic(Item it, int kind, double s) {
    if (kind == 0) return FlowFrame(pic: 'assets/${it.pic}.png', size: s);
    if (kind == 2) return WaveRing(on: true, size: s * 0.6, wave: it.key, child: Avatar(Me.name, pic: Me.thumb, size: s * 0.6));
    if (it.pic.startsWith('code_')) return codeEntryIcon(it.pic.substring(5), size: s);
    return Image.asset('assets/${it.pic}.png', width: s, height: s, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(Icons.directions_car_filled_rounded, size: s * 0.6, color: Colors.white54));
  }

  void _get(Item it, int kind) => showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xFF1C1826),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 120, child: Center(child: _pic(it, kind, 110))),
              Text(it.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 12),
              Row(children: [
                for (final d in const [1, 3, 7])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(c);
                          final cost = it.perDay * d;
                          if (Me.beans < cost) {
                            toast(context, 'Not enough Beans');
                            return;
                          }
                          final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
                          final cur = Me.bag[it.key] ?? 0;
                          setState(() {
                            Me.beans -= cost;
                            Me.bag[it.key] = (cur > now ? cur : now) + d * 86400;
                          });
                          Me.save();
                          toast(context, '${it.name} for $d day${d == 1 ? '' : 's'} - put it on in Me > Bag');
                        },
                        child: Text('$d day${d == 1 ? '' : 's'}\n${fmt(it.perDay * d)}', textAlign: TextAlign.center),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Widget shelf(List<Item> l, int kind) => GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.75),
          itemCount: l.length,
          itemBuilder: (_, i) {
            final it = l[i];
            return InkWell(
              onTap: () => _get(it, kind),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A2236), Color(0xFF16131D)]),
                  border: Border.all(color: (Me.bag[it.key] ?? 0) > now ? const Color(0xFF26D7AE) : Colors.white12),
                ),
                child: Column(children: [
                  Expanded(child: Center(child: FittedBox(child: _pic(it, kind, 84)))),
                  Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                  Text('${fmt(it.perDay)} / day', style: const TextStyle(color: Color(0xFFFF9A5A), fontSize: 12, fontWeight: FontWeight.w800)),
                ]),
              ),
            );
          },
        );
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Beans shop  -  ${fmt(Me.beans)}'),
          bottom: const TabBar(tabs: [Tab(text: 'Frames'), Tab(text: 'Rides'), Tab(text: 'Mic waves')]),
        ),
        body: TabBarView(children: [shelf(kFrames, 0), shelf(kCars, 1), shelf(kWaves, 2)]),
      ),
    );
  }
}
