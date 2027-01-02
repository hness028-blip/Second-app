// The level of a CP (owner 2 Jan): the gifts that the two play to each other, together. Level 1 at 30,000 coins, every next
// level costs more than the one before, up to level 100. Below level 1 nobody sees the CP. Every 10 levels the same design
// gets another colour, and on the way it shines a little more and gains sparks, butterflies, roses and gem hearts, one at a time; level 100 wears a crown.
// All of it is drawn over the design the app has: no other pictures to download, only one small one (cp_extras, 30 KB).
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'cloud.dart';
import 'cpfx.dart' show cpLook;
import 'cplist.dart';
import 'flavor.dart';
import 'lightloop.dart';
import 'ownerplus.dart' show AppCfg;
import 'procard.dart' show cpsOf;
import 'state.dart' show Me;

// ------------------------------------------------------------------ the steps

const kCpFirst = 30000, kCpTop = 100, kCpHarder = 1.05; // coins for level 1, the highest level, each level costs 5% more

/// coins of gifts for level 1, 2, 3 ... (all together since the beginning)
final List<int> kCpLevelAt = () {
  final l = <int>[];
  var sum = 0;
  for (var i = 0; i < kCpTop; i++) {
    sum += (kCpFirst * pow(kCpHarder, i) / 1000).round() * 1000;
    l.add(sum);
  }
  return l;
}();
const _vibeAt = [0, 1000, 20000, 60000, 150000, 400000, 1000000, 3000000, 8000000, 20000000]; // Mehfil keeps its ten levels

/// 0 = not shown yet
int cpLevel(int points) {
  final p = points ~/ kCoinX, at = kVibe ? _vibeAt : kCpLevelAt;
  var lv = 0;
  while (lv < at.length && p >= at[lv]) {
    lv++;
  }
  return lv;
}

/// coins that are still missing for the next level; 0 = the highest one
int cpMissing(int points) {
  final at = kVibe ? _vibeAt : kCpLevelAt, lv = cpLevel(points);
  return lv >= at.length ? 0 : at[lv] * kCoinX - points;
}

const kCpTiers = kCpTop ~/ 10;

/// which colour: 0 for levels 1 to 10, 1 for 11 to 20 ... 9 for 91 to 100
int cpTier(int lv) => ((max(1, lv) - 1) ~/ 10).clamp(0, kCpTiers - 1);
int cpTierFrom(int tier) => tier * 10 + 1;

// ------------------------------------------------------------------ the points of everybody

class CpPts {
  static Map<String, int> all = {};
  static Map<String, String> _names = {};
  static final tick = ValueNotifier(0);
  static DateTime? _asked;
  static int live = 0; // rooms that are open: they get the board by themselves

  static String key(String a, String b) => a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

  // The board counts for two PEOPLE, and older apps only know that sum. What a CP has of its own is the sum minus what stood
  // there when this CP was made: 'b': {'uidA_uidB|kind': [when it was asked for, the sum then]}. So every CP begins at zero,
  // however often the two had one before (owner 2 Jan). No entry = made by an app before this rule: all of the sum is its own.
  static Map<String, (int, int)> _from = {};
  static final Map<String, int> _new = {}; // made on this phone just now, the board does not have it yet: nothing is its own

  static Map<String, (int, int)> _starts(Object? b) => {
        if (b is Map)
          for (final e in b.entries)
            if (e.value is List && (e.value as List).length > 1 && (e.value as List).every((x) => x is num)) '${e.key}': (((e.value as List)[0] as num).toInt(), ((e.value as List)[1] as num).toInt()),
      };

  /// the coins of one CP. [k] = key() of the two
  static int own(String k, String type) => _own(all[k] ?? 0, _from['$k|$type'], _new['$k|$type']);
  static int _own(int sum, (int, int)? from, int? mine) => mine != null && mine > (from?.$1 ?? 0) ? 0 : max(0, sum - (from?.$2 ?? 0));

  /// A new CP begins at zero. Both phones say it, the first one counts; false = no internet, to be said again.
  static Future<bool> begin(String a, String b, String type, int at) async {
    final id = '${key(a, b)}|$type', ref = Cloud.db.collection('tops').doc('cp2');
    _new[id] = at;
    tick.value++;
    try {
      await Cloud.db.runTransaction((t) async {
        final s = await t.get(ref), d = s.data() ?? {};
        if ((_starts(d['b'])[id]?.$1 ?? 0) >= at) return;
        final l = [at, (((d['u'] as Map?)?[key(a, b)] as Map?)?['v'] as num? ?? 0).toInt()];
        s.exists ? t.update(ref, {'b.$id': l}) : t.set(ref, {'b': {id: l}});
      }).timeout(const Duration(seconds: 10));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// what went up on the board [d] since the last one, for the CPs of the people on the [seats]: (names, new level)
  static List<(String, int)> ups(Map d, Iterable<Map<String, dynamic>> seats) {
    final u = d['u'] is Map ? d['u'] as Map : const {}, from = _starts(d['b']), out = <String, (String, int)>{};
    for (final s in seats) {
      final me = '${s['uid'] ?? ''}';
      if (me.isEmpty) continue;
      for (final x in cpsOf(s)) {
        final k = _find(me, x.uid, x.name), id = '$k|${x.type}', e = u[k];
        if (k.isEmpty || e is! Map || out.containsKey(id) || given(k, x.type) != null) continue;
        final lv = cpLevel(_own((e['v'] as num? ?? 0).toInt(), from[id], _new[id]));
        if (lv > cpLevel(own(k, x.type))) out[id] = ('${e['name'] ?? ''}', lv);
      }
    }
    return [...out.values];
  }

  /// the board tops/cp2, as it came
  static void take(Map d) {
    final u = d['u'] is Map ? d['u'] as Map : const {};
    _from = _starts(d['b']);
    all = {for (final e in u.entries) '${e.key}': (((e.value as Map?)?['v'] as num?) ?? 0).toInt()};
    _names = {for (final e in u.entries) '${e.key}': '${(e.value as Map?)?['name'] ?? ''}'};
    _asked = DateTime.now();
    scheduleMicrotask(() => tick.value++);
  }

  /// at most once a minute; a room has it live anyway
  static Future<void> load({bool now = false}) async {
    if (live > 0 || Cloud.user == null || (!now && _asked != null && DateTime.now().difference(_asked!).inSeconds < 60)) return;
    _asked = DateTime.now();
    try {
      take((await Cloud.db.collection('tops').doc('cp2').get().timeout(const Duration(seconds: 8))).data() ?? {});
    } catch (_) {}
  }

  /// the coins of this CP of these two. A CP of an older app has no uid: then by the name on the board.
  static int of(String a, String b, String type, [String name = '']) => own(_find(a, b, name), type);
  static String _find(String a, String b, String name) {
    if (a.isEmpty) return '';
    if (b.isNotEmpty) return key(a, b);
    if (name.isEmpty) return '';
    for (final k in all.keys) {
      if (k.startsWith('${a}_') && '${_names[k]}'.endsWith('& $name') || k.endsWith('_$a') && '${_names[k]}'.startsWith('$name &')) return k;
    }
    return '';
  }

  // ---- a level that the owner gave. It stands in the app settings: the server takes those only with the owner's password

  static const cfg = 'cpLv', keep = 150; // every phone reads the settings each minute: they must stay small
  static String _short(String k) => k.split('_').map((x) => x.length > 10 ? x.substring(0, 10) : x).join('_');

  /// it belongs to this one CP: made again, it has another beginning, and the level given to the old one is over
  static String _mark(String k, String type) => '${_short(k)}|$type|${_from['$k|$type']?.$1 ?? 0}';

  static int? given(String k, String type) {
    final m = AppCfg.c[cfg], id = '$k|$type';
    if (m is! Map || k.isEmpty || (_new[id] ?? 0) > (_from[id]?.$1 ?? 0)) return null;
    final v = m[_mark(k, type)] ?? (_from[id] == null ? m[_short(k)] : null); // build 777 to 779 gave it to the two people
    return v is num ? v.toInt().clamp(1, kCpTop) : null;
  }

  /// the settings after one step; null = the real level again. The newest stands last, the oldest goes.
  static Map<String, dynamic> next(Object? old, String k, String type, int? lv) {
    final id = _mark(k, type), was = lv == null && _from['$k|$type'] == null ? _short(k) : id;
    final m = <String, dynamic>{if (old is Map) for (final e in old.entries) if (e.key != id && e.key != was) '${e.key}': e.value, if (lv != null) id: lv};
    return {for (final x in m.entries.skip(max(0, m.length - keep))) x.key: x.value};
  }

  static int level(String a, String b, String type, [String name = '']) {
    final k = _find(a, b, name);
    return given(k, type) ?? cpLevel(own(k, type));
  }

  static int levelOf(Map<String, dynamic> who, Cp x) => level('${who['uid'] ?? ''}', x.uid, x.type, x.name);
}

/// The CPs of this person that others see: from level 1 on, Love first. [d] = a seat, a chat line or a public card.
List<(Cp, int)> cpShown(Map<String, dynamic> d) {
  final l = cpsOf(d);
  if (l.isEmpty) return const [];
  unawaited(CpPts.load());
  final me = '${d['uid'] ?? ''}'.isEmpty && d['sid'] == Me.shownId ? {'uid': Cloud.user?.uid ?? ''} : d; // my own card may have no uid
  return [
    for (final x in l)
      if (CpPts.levelOf(me, x) case final lv when lv > 0) (x, lv)
  ];
}

/// the big CP cards of a profile: what others see; on my own also those below level 1. (null, 0) = the empty card
List<(Cp?, int)> cpCards(Map<String, dynamic> d) {
  final l = d['sid'] == Me.shownId && Me.shownId.isNotEmpty ? [for (final x in cpsOf(d)) (x, CpPts.level(Cloud.user?.uid ?? '', x.uid, x.type, x.name))] : cpShown(d);
  unawaited(CpPts.load());
  return l.isEmpty ? const [(null, 0)] : l;
}

// ------------------------------------------------------------------ the colours

/// all of the design in light shades of one colour: what is dark stays clear, white stays white
List<double> _one(Color c) {
  final m = <double>[];
  for (final x in [c.r, c.g, c.b]) {
    final v = pow(x, 1.7).toDouble(), s = 1.25 + .6 * v; // the less of a colour is wanted, the less of it a red or green design may bring
    m.addAll([s * (.16 + .33 * v), s * .4, s * (.44 - .31 * v), 0, -66 + 76 * v]);
  }
  return [...m, 0, 0, 0, 1, 0];
}

/// turned on the colour wheel by [deg], [sat] stronger, [gain] lighter
List<double> _turn(double deg, [double sat = 1, double gain = 1]) {
  final c = cos(deg * pi / 180) * sat, s = sin(deg * pi / 180) * sat;
  const r = .213, g = .715, b = .072;
  final m = [
    r + c * (1 - r) - s * r, g - c * g - s * g, b - c * b + s * (1 - b), //
    r - c * r + s * .143, g + c * (1 - g) + s * .140, b - c * b - s * .283,
    r - c * r - s * (1 - r), g - c * g + s * g, b + c * (1 - b) + s * b,
  ];
  return [for (var i = 0; i < 3; i++) ...[for (var k = 0; k < 3; k++) m[i * 3 + k] * gain, 0, 0], 0, 0, 0, 1, 0];
}

const _green = {'Brother', 'Best Friend'};
const _end = [Color(0xFFD3E2FF), Color(0xFFFFC93C), Color(0xFFFFA8E8)]; // silver, gold, rainbow
const _cFriend = [Color(0xFF2FC24A), Color(0xFF4CC9FF), Color(0xFFB58CFF), Color(0xFFFF7CC0), Color(0xFFFFB27E), Color(0xFF3FE8D8), Color(0xFFFF7A88), ..._end];
const _cLove = [Color(0xFFFF4F8B), Color(0xFFFF4D5E), Color(0xFFC77BFF), Color(0xFF45C4FF), Color(0xFF5CF0A0), Color(0xFFFF9A4D), Color(0xFFFF8FD2), ..._end];

/// null = the design as it is. Ten colours, one for ten levels. Friends and brothers: green, light blue, violet, rose, coral,
/// turquoise, red; the others: pink red, shining red, violet, sky blue, mint, orange, rose; then all: silver, gold, rainbow.
/// Only light, shining colours (owner 2 Jan: no dark ones): what is dark in a design is lifted.
List<double>? cpMatrix(String type, int lv) {
  final t = cpTier(lv), green = _green.contains(type), up = 1 + .012 * ((max(1, lv) - 1) % 10); // a little more shine with every level
  final dark = type == 'Best Friend'; // its shield is nearly black
  if (lv <= 1 && !dark) return null;
  final c = (green ? _cFriend : _cLove)[t];
  final m = t > 3 || (t == 3 && !green)
      ? _one(t == 9 ? _end[0] : c) // the rainbow runs over the silver one
      : green
          ? _turn(const <double>[0, 85, 150, 205][t], const [1.0, 1.15, 1.15, 1.2][t], const [1.0, 1.1, 1.1, 1.12][t])
          : _turn(const <double>[0, 14, 300][t], const [1.0, 1.3, 1.15][t], const [1.0, 1.18, 1.2][t]);
  final gain = up * (dark ? 1.35 : 1), lift = dark ? (t == 4 || t == 6 ? .36 : .24) : t == 0 ? 0.0 : .07;
  for (final (r, v) in [(0, c.r), (5, c.g), (10, c.b)]) {
    for (var k = 0; k < 3; k++) {
      m[r + k] *= gain;
    }
    m[r + 4] += 255 * lift * v;
  }
  return m;
}

/// the colour of its tags, lines and cards; [c] = one of the two of cpLook
Color cpTint(Color c, String type, int lv) {
  final t = cpTier(lv);
  if (t == 0) return c;
  final p = (_green.contains(type) ? _cFriend : _cLove)[t];
  return c == cpLook(type)[0] ? p : Color.lerp(p, Colors.white, .5)!;
}

/// any picture of a CP in the colour of its level
Widget cpTinted(String type, int lv, Widget child) {
  final m = cpMatrix(type, lv);
  if (m == null) return child;
  final c = ColorFiltered(colorFilter: ColorFilter.matrix(m), child: child);
  return cpTier(lv) == 9 ? _Rainbow(child: c) : c;
}

/// all colours at once, slowly running over the design (levels 91 to 100)
class _Rainbow extends StatefulWidget {
  final Widget child;
  const _Rainbow({required this.child});
  @override
  State<_Rainbow> createState() => _RainbowState();
}

class _RainbowState extends State<_Rainbow> with SingleTickerProviderStateMixin {
  late final a = LightLoop(vsync: this, duration: const Duration(seconds: 5))..repeat();
  static const _c = [Color(0xFFFF8FB8), Color(0xFFFFC27A), Color(0xFFFFF08A), Color(0xFF9CF5A8), Color(0xFF86E4FF), Color(0xFFC9A6FF), Color(0xFFFF8FB8)];

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: a,
      child: widget.child,
      builder: (_, child) => ShaderMask(
          blendMode: BlendMode.modulate,
          shaderCallback: (r) => ui.Gradient.linear(Offset(-r.width * a.value, 0), Offset(r.width * (1 - a.value), r.height * .5), _c, [for (var i = 0; i < 7; i++) i / 6], TileMode.repeated),
          child: child));
}

// ------------------------------------------------------------------ what joins the design on the way up

/// (sparks, butterflies, roses, gem hearts, light behind it 0 to 5): something new every 5 levels: butterfly 1 at level 5,
/// rose 1 at 10, gem heart 1 at 15, light at 20, and the same again and again. Level 100 has all of it and the crown.
(int, int, int, int, int) cpExtras(int lv) => lv < 2 ? (0, 0, 0, 0, 0) : (min(22, 1 + lv ~/ 4), (lv + 15) ~/ 20, (lv + 10) ~/ 20, (lv + 5) ~/ 20, lv ~/ 20);

class CpExtras extends StatefulWidget {
  final int level;
  final double u; // the size of a mic that fits this design
  final bool low; // a flat design (the Couple Heart)
  final bool back; // the light that stands behind the design
  const CpExtras({super.key, required this.level, required this.u, this.low = false, this.back = false});
  @override
  State<CpExtras> createState() => _CpExtrasState();
}

class _CpExtrasState extends State<CpExtras> with SingleTickerProviderStateMixin {
  late final a = LightLoop(vsync: this, duration: const Duration(seconds: 12))..repeat();
  static ui.Image? _art;
  ImageStream? _s;
  late final _l = ImageStreamListener((i, _) {
    _art = i.image.clone();
    i.dispose();
    if (mounted) setState(() {});
  }, onError: (_, __) {});

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_art == null && _s == null) _s = const AssetImage('assets/cp_extras.webp').resolve(createLocalImageConfiguration(context))..addListener(_l);
  }

  @override
  void dispose() {
    _s?.removeListener(_l);
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(widget.u), painter: _ExtrasPaint(a, _art, widget.level, widget.u, widget.low, widget.back));
}

class _ExtrasPaint extends CustomPainter {
  final Animation<double> a;
  final ui.Image? art;
  final int lv;
  final double u;
  final bool low, back;
  _ExtrasPaint(this.a, this.art, this.lv, this.u, this.low, this.back) : super(repaint: a);

  // round the middle line between the two mics, so that the faces stay free: x, y in mic sizes
  static const _rose = [(0.0, .47), (-.16, .43), (.16, .43), (-.09, .56), (.09, .56)], _roseLow = [(0.0, .46), (-.16, .44), (.16, .44), (-.31, .45), (.31, .45)];

  @override
  void paint(Canvas c, Size s) {
    final m = s.center(Offset.zero), t = a.value, y1 = low ? .6 : 1.0;
    final (sparks, flies, roses, gems, light) = cpExtras(lv);
    if (low) {
      // the Couple Heart covers no picture (owner 2 Jan): all this passes behind the two round pictures
      c.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromCircle(center: m, radius: u * 2))
        ..addOval(Rect.fromCircle(center: m.translate(-u * .595, 0), radius: u * .43))
        ..addOval(Rect.fromCircle(center: m.translate(u * .595, 0), radius: u * .43)));
    }
    if (back) {
      if (light < 1) return;
      final R = u * (.34 + .05 * light) * (low ? .8 : 1), al = .1 + .07 * light;
      c.drawCircle(m, R, Paint()..shader = ui.Gradient.radial(m, R, [const Color(0xFFFFF6D0).withValues(alpha: al), const Color(0x00FFE9A8)]));
      final rays = Path(), n = 6 + light * 2;
      for (var i = 0; i < n; i++) {
        final w = (i / n + t / 2) * 2 * pi, q = .07 + .02 * (i % 2);
        rays
          ..moveTo(m.dx, m.dy)
          ..lineTo(m.dx + cos(w - q) * R, m.dy + sin(w - q) * R)
          ..lineTo(m.dx + cos(w + q) * R, m.dy + sin(w + q) * R)
          ..close();
      }
      c.drawPath(rays, Paint()..shader = ui.Gradient.radial(m, R, [const Color(0xFFFFF3B8).withValues(alpha: al * 1.3), const Color(0x00FFE9A8)]));
      return;
    }
    final p = Paint()..filterQuality = FilterQuality.medium;
    void pic(int k, Offset at, double size, {double flap = 1, double turn = 0}) {
      final im = art;
      if (im == null) return;
      final h = im.height.toDouble();
      c
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(turn)
        ..scale(flap, 1)
        ..drawImageRect(im, Rect.fromLTWH(k * h, 0, h, h), Rect.fromCenter(center: Offset.zero, width: size, height: size), p)
        ..restore();
    }

    for (var i = roses - 1; i >= 0; i--) {
      final (x, y) = (low ? _roseLow : _rose)[i];
      pic(1, m + Offset(x * u, y * u * y1), u * (i == 0 ? .2 : .16) * (1 + .05 * sin((t * 4 + i * .2) * 2 * pi)), turn: .12 * sin((t * 3 + i * .3) * 2 * pi));
    }
    // gem hearts rise on both sides of the design, one after the other
    for (var i = 0; i < gems; i++) {
      final k = (t * 2 + i / gems) % 1, x = (i.isEven ? 1 : -1) * (.3 + .04 * sin((k * 1.5 + i * .37) * 2 * pi));
      p.color = Color.fromRGBO(255, 255, 255, (sin(k * pi) * 1.8).clamp(0, 1));
      pic(2, m + Offset(x * u, (.5 - 1.05 * k) * u * y1), u * .14);
    }
    p.color = const Color(0xFFFFFFFF);
    if (lv >= kCpTop) pic(3, m + Offset(0, -u * (low ? .5 : .62) + sin(t * 6 * pi) * u * .015), u * .36);
    for (var i = 0; i < flies; i++) {
      final w = (t + i / flies) * 2 * pi; // one behind the other round the design, each with a small up and down of its own
      final at = m + Offset(cos(w) * u * .34, (sin(w) * .46 + .05 * sin(w * 3 + i) - .04) * u * y1);
      pic(0, at, u * (.23 - .018 * i), flap: .35 + .65 * (.5 + .5 * cos((t * 26 + i * .37) * 2 * pi)).abs(), turn: .35 * sin(w + i));
    }
    final r = Random(11);
    for (var i = 0; i < sparks; i++) {
      final x = (r.nextDouble() - .5) * (low ? .3 : .62), y = (r.nextDouble() - .5) * 1.15 * y1, ph = r.nextDouble(), sz = .035 + .035 * r.nextDouble();
      final v = sin(((t * 6 + ph) % 1) * pi), at = m + Offset(x * u, y * u), q = sz * u * v;
      if (v < .1) continue;
      c.drawPath(
          Path()
            ..moveTo(at.dx, at.dy - q * 1.5)
            ..quadraticBezierTo(at.dx, at.dy, at.dx + q, at.dy)
            ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + q * 1.5)
            ..quadraticBezierTo(at.dx, at.dy, at.dx - q, at.dy)
            ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - q * 1.5),
          Paint()..color = (i.isEven ? const Color(0xFFFFFFFF) : const Color(0xFFFFE9A8)).withValues(alpha: v));
      c.drawCircle(at, q * .3, Paint()..color = Colors.white.withValues(alpha: v));
    }
  }

  @override
  bool shouldRepaint(_ExtrasPaint o) => o.art != art || o.lv != lv || o.u != u;
}
