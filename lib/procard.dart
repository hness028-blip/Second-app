// A card of its own for every VIP and SVIP level (owner 1 Jan 2027, after his video 6098.mp4): moving wings in the
// colours of that level, fire, lightning and falling gold, the person's frame, everybody they have a CP with at the
// bottom, and for SVIP their own video or GIF behind it. All art is our own (tools/profilecards).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'cloud.dart';
import 'cpfx.dart' show cpLevel;
import 'fx.dart' show tierOf;
import 'lightloop.dart';
import 'me.dart' show HoleFrame, kFrameHole, toast;
import 'movdp.dart' show isMovingPic;
import 'movingpic.dart';
import 'ownerpro.dart' show logMod;
import 'picguard.dart' show pictureIsClean;
import 'state.dart';
import 'svga.dart' show kFrameOver;
import 'ui.dart';

/// which card: 'x1'..'x8' = VIP, 's1'..'s8' = SVIP, null = the plain card of everybody else
String? cardKey(Map<String, dynamic> d) {
  if ((d['sid'] ?? '').toString() == '143') return 's8';
  final t = tierOf(d);
  if (t <= 0) return null;
  return t > 10 ? 's${(t - 10).clamp(1, 8)}' : 'x${t.clamp(1, 8)}';
}

/// the frame on the card: the one they wear, else the one of their level; taken off on purpose = none
String cardFrame(Map<String, dynamic> d, String key) {
  final fr = (d['fr'] ?? '').toString();
  if (fr == 'none') return '';
  if (fr.startsWith('frame_pulse_')) return fr;
  return 'frame_pulse_${key[0] == 's' ? 'svip' : 'vipx'}${key[1]}';
}

/// top, bottom, glow and light of each card (the whole colours are in the moving pictures)
const kCardTint = <String, List<Color>>{
  'x1': [Color(0xFF5F0C16), Color(0xFFE29696), Color(0xFFDC5A5A), Color(0xFFFFF0F0)],
  'x2': [Color(0xFF460A06), Color(0xFFD6783E), Color(0xFFE66E28), Color(0xFFFFE1B4)],
  'x3': [Color(0xFF081860), Color(0xFF78C4F6), Color(0xFF3C96FF), Color(0xFFE1F5FF)],
  'x4': [Color(0xFF6E0410), Color(0xFFF6A432), Color(0xFFFF8C28), Color(0xFFFFF5C8)],
  'x5': [Color(0xFF003E24), Color(0xFFAAE25A), Color(0xFF46F06E), Color(0xFFEBFFDC)],
  'x6': [Color(0xFF30066E), Color(0xFFF08CDC), Color(0xFFC85AFF), Color(0xFFFAE6FF)],
  'x7': [Color(0xFF960E06), Color(0xFFFFD03C), Color(0xFFFFA01E), Color(0xFFFFFCD7)],
  'x8': [Color(0xFF240204), Color(0xFFF87E18), Color(0xFFFF5A0A), Color(0xFFFFE6A0)],
  's1': [Color(0xFF1246AA), Color(0xFFE2F2FF), Color(0xFF82D2FF), Color(0xFFFAFFFF)],
  's2': [Color(0xFF004A28), Color(0xFFCEF06E), Color(0xFF5AFF78), Color(0xFFF5FFD7)],
  's3': [Color(0xFF460024), Color(0xFFFFA082), Color(0xFFFF5096), Color(0xFFFFE8F0)],
  's4': [Color(0xFFBE4600), Color(0xFFFFEA8C), Color(0xFFFFBE32), Color(0xFFFFFFE8)],
  's5': [Color(0xFF780006), Color(0xFFFFBE32), Color(0xFFFF6E14), Color(0xFFFFF6C8)],
  's6': [Color(0xFF2C0A80), Color(0xFF78E2F6), Color(0xFFAA6EFF), Color(0xFFEBFAFF)],
  's7': [Color(0xFF0C0908), Color(0xFFF0B832), Color(0xFFFFBE32), Color(0xFFFFFAD2)],
  's8': [Color(0xFF3C0E96), Color(0xFF5AECE2), Color(0xFFDC78FF), Color(0xFFF0FFFF)],
};

/// 0..1: a higher level has more fire, more falling gold and lightning
double cardPower(String key) => (int.parse(key[1]) + (key[0] == 's' ? 8 : 0)) / 16;
bool cardHasFire(String key) => !const ['x1', 'x2', 'x3', 'x4'].contains(key);

/// The card of a level. Everything is measured on a card 1080 wide, like the drawings: its upper edge is 498 down,
/// the middle of the picture 400 down.
class ProCard extends StatefulWidget {
  const ProCard({super.key, required this.level, required this.d, required this.photo, required this.child, this.onPhoto, this.ownVideo});
  final String level;
  final Map<String, dynamic> d;
  final Widget Function(double size) photo;
  final Widget child;
  final VoidCallback? onPhoto;
  final Uint8List? ownVideo; // a try-out in the picker; else the saved one is fetched
  @override
  State<ProCard> createState() => _ProCardState();
}

class _ProCardState extends State<ProCard> with TickerProviderStateMixin {
  late final AnimationController loop = LightLoop(vsync: this, duration: const Duration(seconds: 3))..repeat();
  late final AnimationController open = AnimationController(vsync: this, duration: const Duration(milliseconds: 950))..forward();
  Uint8List? video;

  @override
  void initState() {
    super.initState();
    _video();
  }

  @override
  void didUpdateWidget(ProCard old) {
    super.didUpdateWidget(old);
    if (old.ownVideo != widget.ownVideo) _video();
  }

  Future<void> _video() async {
    if (widget.ownVideo != null) {
      video = widget.ownVideo;
      return;
    }
    final id = CardVideo.idOf(widget.d);
    if (id.isEmpty) return;
    final b = await CardVideo.get(id);
    if (mounted && b != null) setState(() => video = b);
  }

  @override
  void dispose() {
    loop.dispose();
    open.dispose();
    super.dispose();
  }

  Widget _moving(String name, {String? still, Color? tone}) => Image.asset('assets/$name.webp',
      fit: BoxFit.fill,
      color: tone,
      colorBlendMode: BlendMode.modulate,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
      frameBuilder: still == null
          ? null
          : (_, child, n, sync) => sync || n != null ? child : Image.asset('assets/$still.webp', fit: BoxFit.fill, gaplessPlayback: true),
      errorBuilder: (_, __, ___) =>
          still == null ? const SizedBox() : Image.asset('assets/$still.webp', fit: BoxFit.fill, errorBuilder: (_, __, ___) => const SizedBox()));

  @override
  Widget build(BuildContext context) {
    final key = widget.level, tint = kCardTint[key]!, fr = cardFrame(widget.d, key);
    return LayoutBuilder(builder: (_, box) {
      final w = box.maxWidth, k = w / 1080;
      final top = 498 * k, cy = 400 * k, dia = 206 * k;
      final wings = CurvedAnimation(parent: open, curve: const Interval(0.18, 0.72, curve: Curves.easeOutBack));
      return Stack(children: [
        // light and flames behind the wings
        Positioned(
          left: 0, right: 0, top: 0, height: top + 6 * k,
          child: IgnorePointer(
            child: FadeTransition(
              opacity: CurvedAnimation(parent: open, curve: const Interval(0.25, 0.8)),
              child: Stack(fit: StackFit.expand, children: [
                DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: RadialGradient(center: const Alignment(0, 0.5), radius: 0.62, colors: [tint[2].withValues(alpha: 0.55), tint[2].withValues(alpha: 0)]))),
                if (cardHasFire(key)) Opacity(opacity: 0.55 + 0.45 * cardPower(key), child: _moving('vcard_fire_$key', tone: Color.lerp(Colors.white, tint[2], .6))),
              ]),
            ),
          ),
        ),
        // the card itself: burning colours, or the person's own video
        Positioned.fill(
          top: top,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tint[0], tint[1]]),
                  border: Border(top: BorderSide(color: tint[3], width: 1.6)),
                ),
                child: video == null
                    ? _moving('vcard_body_$key')
                    : Stack(fit: StackFit.expand, children: [
                        Image.memory(video!, fit: BoxFit.cover, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox()),
                        const DecoratedBox(
                            decoration: BoxDecoration(
                                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0, 0.25, 0.6, 1], colors: [
                          Color(0x14000000), Color(0x40000000), Color(0x66000000), Color(0x99000000),
                        ]))),
                      ]),
              ),
            ),
          ),
        ),
        // names and buttons stay easy to read on the light lower half
        if (video == null)
          Positioned.fill(
              top: top,
              child: const IgnorePointer(
                  child: DecoratedBox(
                      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x52000000)]))))),
        // gold falling inside the card, under the words
        Positioned.fill(
            child: IgnorePointer(
                child: RepaintBoundary(
                    child: CustomPaint(painter: _Fall(loop, k: k, top: top, n: (4 + 18 * cardPower(key)).round()))))),
        Positioned(
          left: 540 * k - dia / 2, top: cy - dia / 2, width: dia, height: dia,
          child: ClipOval(child: widget.photo(dia)),
        ),
        Positioned(
          left: 0, top: 0, width: w, height: 640 * k,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: wings,
              builder: (_, child) => Transform.scale(
                  alignment: const Alignment(0, 0.25), // the middle of the picture
                  scaleX: 0.3 + 0.7 * wings.value, scaleY: 0.55 + 0.45 * wings.value, child: child),
              child: RepaintBoundary(child: _moving('vcard_wing_$key', still: 'still_vcard_$key')),
            ),
          ),
        ),
        if (fr.isNotEmpty) _frame(fr, k, cy),
        // everything that can be tapped
        Container(
          width: w,
          padding: EdgeInsets.fromLTRB(12, 612 * k, 12, 14),
          child: FadeTransition(
            opacity: CurvedAnimation(parent: open, curve: const Interval(0.3, 0.7)),
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(CurvedAnimation(parent: open, curve: const Interval(0.3, 0.85, curve: Curves.easeOutCubic))),
              child: widget.child,
            ),
          ),
        ),
        // sparks, lightning and the burst of light at the opening
        Positioned.fill(
            child: IgnorePointer(
                child: RepaintBoundary(
                    child: CustomPaint(painter: _Sparks(loop, open, k: k, top: top, cy: cy, glow: tint[2], light: tint[3], bolts: cardPower(key) > 0.4))))),
        Positioned(
          left: 540 * k - 120 * k, top: cy - 120 * k, width: 240 * k, height: 240 * k,
          child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: widget.onPhoto),
        ),
      ]);
    });
  }

  /// the frame around the picture, its hole exactly on it
  Widget _frame(String fr, double k, double cy) {
    final h = kFrameHole[fr] ?? const [0.0, 0.0, 0.5];
    final size = 200 * k / h[2];
    // HoleFrame puts the picture where the hole is; here the picture stands still and the frame moves
    return Positioned(
      left: 540 * k - size / 2 - h[0] * size,
      top: cy - size / 2 + h[1] * size,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: CurvedAnimation(parent: open, curve: const Interval(0.2, 0.5)),
          child: kFrameOver.contains(fr)
              ? HoleFrame(frame: fr, size: size, child: (_) => const SizedBox())
              : HoleFrame(frame: fr, size: size, child: widget.photo),
        ),
      ),
    );
  }
}

/// small gold cubes that fall through the card, each on its own way; the same picture again every 3 seconds
class _Fall extends CustomPainter {
  _Fall(this.a, {required this.k, required this.top, required this.n}) : super(repaint: a);
  final Animation<double> a;
  final double k, top;
  final int n;
  static final _c = () {
    final r = Random(5);
    return [for (var i = 0; i < 22; i++) [330 + 420 * r.nextDouble(), r.nextDouble(), .55 + .7 * r.nextDouble(), -170 + 340 * r.nextDouble(), 6.3 * r.nextDouble(), 13 + 13 * r.nextDouble()]];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Rect.fromLTRB(0, top, size.width, size.height));
    final p = Paint();
    for (final c in _c.take(n)) {
      final u = (a.value + c[1]) % 1;
      final x = (c[0] + c[3] * u) * k, y = top + (20 + (60 * u + 560 * u * u) * c[2]) * k, s = c[5] * k;
      final op = min(1.0, u * 8) * min(1.0, (1 - u) * 3.5);
      final w = c[4] + 2 * pi * u * (c[3] > 0 ? 1 : -1);
      final q = [for (var i = 0; i < 4; i++) Offset(x + s * .62 * cos(w + i * pi / 2), y + s * .45 * sin(w + i * pi / 2))];
      var i0 = 0;
      for (var i = 1; i < 4; i++) {
        if (q[i].dy > q[i0].dy) i0 = i;
      }
      final f = q[i0], l = q[(i0 + 1) % 4], r = q[(i0 + 3) % 4], h = Offset(0, s * .55);
      canvas.drawPath(Path()..addPolygon([l, f, f + h, l + h], true), p..color = Color.fromRGBO(232, 140, 20, op));
      canvas.drawPath(Path()..addPolygon([f, r, r + h, f + h], true), p..color = Color.fromRGBO(190, 92, 8, op));
      canvas.drawPath(Path()..addPolygon(q, true), p..color = Color.fromRGBO(255, 246, 170, op));
    }
  }

  @override
  bool shouldRepaint(_Fall old) => old.k != k || old.n != n || old.top != top;
}

class _Sparks extends CustomPainter {
  _Sparks(this.a, this.open, {required this.k, required this.top, required this.cy, required this.glow, required this.light, required this.bolts})
      : super(repaint: Listenable.merge([a, open]));
  final Animation<double> a, open;
  final double k, top, cy;
  final Color glow, light;
  final bool bolts;

  static final _up = () {
    final r = Random(7);
    return [for (var i = 0; i < 46; i++) [30 + 1020 * r.nextDouble(), r.nextDouble(), 1.0 + r.nextInt(2), 200 + 260 * r.nextDouble(), 1.5 + 2.7 * r.nextDouble(), -40 + 80 * r.nextDouble(), 6.3 * r.nextDouble()]];
  }();
  static final _dust = () {
    final r = Random(9);
    return [for (var i = 0; i < 40; i++) [40 + 1000 * r.nextDouble(), r.nextDouble(), r.nextDouble(), 2 + 4 * r.nextDouble()]];
  }();
  // from, to (1080 wide; y from the upper edge of the card, 9999 = its lower edge), start and length in the 3 seconds
  static const _bolt = [
    [40, -50, 14, 9840, 0, .18], [1040, -60, 1066, 9800, .31, .18], [60, 18, 470, 22, .55, .16], [1020, 18, 600, 24, .78, .16],
    [30, -70, 200, -380, .15, .13], [1050, -70, 880, -380, .66, .13], [20, 9940, 330, 9985, .42, .13], [1060, 9930, 700, 9985, .09, .13],
  ];

  Path _way(Offset p, Offset q, int seed) {
    final r = Random(seed);
    var l = [p, q];
    for (var n = 0; n < 4; n++) {
      final o = [l.first];
      for (var i = 0; i + 1 < l.length; i++) {
        final d = l[i + 1] - l[i], g = (r.nextDouble() + r.nextDouble() + r.nextDouble() - 1.5) * .36;
        o
          ..add((l[i] + l[i + 1]) / 2 + Offset(-d.dy, d.dx) * g)
          ..add(l[i + 1]);
      }
      l = o;
    }
    return Path()..addPolygon(l, false);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = a.value, grow = ((open.value - .25) / .4).clamp(0.0, 1.0);
    if (grow > 0) {
      final p = Paint()
        ..strokeCap = StrokeCap.round
        ..blendMode = BlendMode.plus;
      for (final s in _up) {
        final u = (t * s[2] + s[1]) % 1, op = min(1.0, u * 6) * pow(1 - u, .8) * grow;
        final x = (s[0] + s[5] * u + 9 * sin(s[6] + u * 9)) * k, y = top - (60 + u * s[3]) * k;
        if (y < 0) continue;
        p
          ..color = Color.lerp(light, glow, u)!.withValues(alpha: op.toDouble())
          ..strokeWidth = s[4] * k;
        canvas.drawLine(Offset(x, y), Offset(x - s[5] * .02 * k, y + (s[4] + 4) * k), p);
      }
      for (final s in _dust) {
        final v = max(0.0, sin(2 * pi * (t + s[1])));
        p.color = light.withValues(alpha: v * v * .8 * grow);
        canvas.drawCircle(Offset(s[0] * k, top + 40 * k + s[2] * (size.height - top - 60 * k) - 26 * k * v), s[3] * k * .6, p);
      }
      if (bolts && open.isCompleted) {
        for (var i = 0; i < _bolt.length; i++) {
          final b = _bolt[i], u = (t - b[4]) / b[5];
          if (u < 0 || u >= 1) continue;
          final beat = (u * 6).floor(), op = pow(1 - u, .6) * (beat.isEven ? 1 : .55);
          double y(num v) => v > 5000 ? size.height - (9999 - v) * k : top + v * k;
          final way = _way(Offset(b[0] * k, y(b[1])), Offset(b[2] * k, y(b[3])), i * 100 + beat);
          final q = Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..blendMode = BlendMode.plus;
          canvas.drawPath(way, q..color = glow.withValues(alpha: .22 * op)..strokeWidth = 20 * k);
          canvas.drawPath(way, q..color = glow.withValues(alpha: .5 * op)..strokeWidth = 9 * k);
          canvas.drawPath(way, q..color = light.withValues(alpha: 1.0 * op)..strokeWidth = 3.5 * k);
        }
      }
    }
    // the burst of light when the wings open
    final f = 1 - (open.value - .5).abs() / .38;
    if (!open.isCompleted && f > 0) {
      final c = Offset(540 * k, cy), r = (200 + 620 * f) * k;
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.radial(c, r, [light.withValues(alpha: .9 * f), glow.withValues(alpha: .35 * f), glow.withValues(alpha: 0)], const [0, .35, 1]));
    }
  }

  @override
  bool shouldRepaint(_Sparks old) => old.k != k || old.top != top || old.glow != glow || old.bolts != bolts;
}

// ------------------------------------------------------------------ everybody this person has a CP with

const kCpSeatPic = {'Couple': 'couple', 'Brother': 'brother', 'Sister': 'sister', 'Best Friend': 'friend', 'Cousin': 'cousin', 'Relative': 'relative'};

/// 'partner|type' of everybody, Love first, nobody twice
List<(String, String)> cardCps(Map<String, dynamic> d) {
  final mine = (d['sid'] ?? '').toString() == Me.shownId && Me.shownId.isNotEmpty;
  final raw = mine
      ? [for (final e in Me.cps.entries) '${e.key}|${e.value}']
      : [for (final x in (d['cps'] as List?) ?? const []) x.toString()];
  if (raw.isEmpty && (d['cp'] ?? '').toString().contains('|')) raw.add(d['cp'].toString());
  final out = <(String, String)>[], seen = <String>{};
  for (final r in raw) {
    final i = r.lastIndexOf('|');
    if (i <= 0 || !seen.add(r.substring(0, i))) continue;
    out.add((r.substring(0, i), r.substring(i + 1)));
  }
  final love = [for (final x in out) if (x.$2 == 'Couple') x];
  return [...love, for (final x in out) if (x.$2 != 'Couple') x];
}

class CardCpData {
  static final _who = <String, (DateTime, Map<String, dynamic>)>{};
  static DateTime? _ptAt;
  static Map<String, int> _pt = {};

  /// the partner's public card, kept for 10 minutes
  static Future<Map<String, dynamic>> who(String name) async {
    final h = _who[name];
    if (h != null && DateTime.now().difference(h.$1).inMinutes < 10) return h.$2;
    try {
      final q = await Cloud.db.collection('pub').where('name', isEqualTo: name).limit(1).get().timeout(const Duration(seconds: 8));
      final m = q.docs.isEmpty ? <String, dynamic>{} : (Map<String, dynamic>.from(q.docs.first.data())..remove('at'));
      _who[name] = (DateTime.now(), m);
      return m;
    } catch (_) {
      return h?.$2 ?? {};
    }
  }

  /// CP points of all couples (the same board as in the rooms), at most once a minute
  static Future<Map<String, int>> points() async {
    if (_ptAt != null && DateTime.now().difference(_ptAt!).inSeconds < 60) return _pt;
    try {
      final u = ((await Cloud.db.collection('tops').doc('cp2').get().timeout(const Duration(seconds: 8))).data()?['u'] as Map?) ?? {};
      _pt = {for (final e in u.entries) e.key.toString(): (((e.value as Map?)?['v'] as num?) ?? 0).toInt()};
      _ptAt = DateTime.now();
    } catch (_) {}
    return _pt;
  }

  static int level(Map<String, int> pts, String a, String b) => cpLevel(a.isEmpty || b.isEmpty ? 0 : pts[a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a'] ?? 0);
}

class CardCpRow extends StatefulWidget {
  const CardCpRow({super.key, required this.d, this.onTap});
  final Map<String, dynamic> d;
  final void Function(Map<String, dynamic> partner)? onTap;
  @override
  State<CardCpRow> createState() => _CardCpRowState();
}

class _CardCpRowState extends State<CardCpRow> {
  late final cps = cardCps(widget.d);
  final who = <String, Map<String, dynamic>>{};
  Map<String, int> pts = {};

  @override
  void initState() {
    super.initState();
    if (cps.isEmpty) return;
    CardCpData.points().then((p) => mounted ? setState(() => pts = p) : null);
    for (final c in cps.take(30)) {
      CardCpData.who(c.$1).then((m) => mounted ? setState(() => who[c.$1] = m) : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (cps.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (_, box) {
      final w = (box.maxWidth / 6.4).clamp(50.0, 64.0);
      return SizedBox(
        height: w * 1.02,
        child: Center(
          child: ListView.builder(
            shrinkWrap: true,
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.zero,
            itemCount: cps.length,
            itemBuilder: (_, i) => TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 420 + 70 * min(i, 7)),
              curve: Interval(min(i, 7) * .08, 1, curve: Curves.easeOutBack),
              builder: (_, v, child) => Opacity(opacity: v.clamp(0.0, 1.0), child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child)),
              child: _seat(cps[i], w),
            ),
          ),
        ),
      );
    });
  }

  Widget _seat((String, String) c, double w) {
    final p = who[c.$1] ?? const <String, dynamic>{};
    final lv = CardCpData.level(pts, (widget.d['uid'] ?? '').toString(), (p['uid'] ?? '').toString());
    final d = w * .46;
    return Semantics(
      label: '${c.$2} CP with ${c.$1}, level $lv',
      child: GestureDetector(
        onTap: p.isEmpty || widget.onTap == null ? null : () => widget.onTap!(p),
        child: SizedBox(
          width: w,
          height: w,
          child: Stack(children: [
            Positioned.fill(child: Image.asset('assets/vcard_cp_${kCpSeatPic[c.$2] ?? 'couple'}.webp', fit: BoxFit.contain)),
            Positioned(left: w / 2 - d / 2, top: w * .435 - d / 2, child: Avatar(c.$1, size: d, ring: false, pic: (p['pic'] ?? '').toString())),
            Positioned(
              left: 0, right: 0, top: w * .73, height: w * .125,
              child: FittedBox(
                  child: Text('Lv.$lv',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, height: 1, shadows: [Shadow(color: Color(0xCC3C0A1E), blurRadius: 3)]))),
            ),
          ]),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ their own video or GIF on the card (SVIP)

/// The picture is stored once in cardvid/<id>; only its id stands on the public card (pub, 'cvid'). The app owner can
/// take anybody's off: the stored picture goes away at once, and the person's phone forgets it within a minute.
class CardVideo {
  static const most = 640 * 1024;
  static bool get may => Me.svipNow > 0 || Me.isOwner;

  /// what goes on my public card
  static String get mine => may ? Me.cardVid : '';

  static String idOf(Map<String, dynamic> d) {
    final id = (d['cvid'] ?? '').toString();
    return id.isEmpty || id.contains('/') || !(cardKey(d) ?? 'x').startsWith('s') ? '' : id;
  }

  static final _have = <String, Uint8List>{};
  static Directory get _dir => Directory('${Directory.systemTemp.path}/cardvid');

  static Future<void> _keep(String id, Uint8List b) async {
    while (_have.length >= 4) {
      _have.remove(_have.keys.first);
    }
    _have[id] = b;
    try {
      await _dir.create(recursive: true);
      final l = _dir.listSync().whereType<File>().toList()..sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
      for (final f in l.take(max(0, l.length - 19))) {
        f.deleteSync();
      }
      await File('${_dir.path}/$id').writeAsBytes(b, flush: true);
    } catch (_) {}
  }

  static void forget(String id) {
    _have.remove(id);
    try {
      File('${_dir.path}/$id').deleteSync();
    } catch (_) {}
  }

  static Future<Uint8List?> get(String id) async {
    if (_have[id] != null) return _have[id];
    try {
      final f = File('${_dir.path}/$id');
      if (await f.exists()) {
        final b = await f.readAsBytes();
        if (isMovingPic(b)) return _have[id] = b;
      }
    } catch (_) {}
    try {
      final s = await Cloud.db.collection('cardvid').doc(id).get().timeout(const Duration(seconds: 30));
      final t = (s.data()?['b'] ?? '').toString();
      if (t.isEmpty) return null;
      final b = base64Decode(t);
      if (!isMovingPic(b)) return null;
      await _keep(id, b);
      return b;
    } catch (_) {
      return null;
    }
  }

  static String newId(Uint8List b) {
    var x = 0x811c9dc5, y = 0x1234567;
    for (final v in b) {
      x = ((x ^ v) * 0x01000193) & 0xffffffff;
      y = ((y + v) * 0x01000193 + 7) & 0xffffffff;
    }
    return '${Me.shownId}_${x.toRadixString(16)}${y.toRadixString(16)}';
  }

  static Future<void> _publish() => Cloud.db.collection('pub').doc(Me.shownId).set({'cvid': mine}, SetOptions(merge: true));

  /// false = not saved, nothing changed
  static Future<bool> save(Uint8List b) async {
    final old = Me.cardVid, id = newId(b);
    try {
      await Cloud.db.collection('cardvid').doc(id).set({'b': base64Encode(b), 'uid': Me.uid, 'sid': Me.shownId, 'name': Me.name, 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 90));
      await _keep(id, b);
      Me.cardVid = id;
      await Me.save();
      await _publish().timeout(const Duration(seconds: 20));
    } catch (_) {
      if (Me.cardVid != id) return false; // the picture never arrived; else the card itself follows within a minute
    }
    if (old.isNotEmpty && old != id) unawaited(_drop(old));
    return true;
  }

  static Future<void> _drop(String id) async {
    forget(id);
    try {
      await Cloud.db.collection('cardvid').doc(id).delete();
    } catch (_) {}
  }

  static Future<void> takeOff() async {
    final old = Me.cardVid;
    if (old.isEmpty) return;
    Me.cardVid = '';
    await Me.save();
    unawaited(_drop(old));
    try {
      await _publish().timeout(const Duration(seconds: 20));
    } catch (_) {}
  }

  /// app owner: somebody's video off their card, for everybody
  static Future<bool> ownerRemove(Map<String, dynamic> d) async {
    if (!Me.isOwner) return false;
    final id = (d['cvid'] ?? '').toString(), uid = (d['uid'] ?? '').toString(), sid = (d['sid'] ?? '').toString();
    if (id.isEmpty || id.contains('/') || sid.isEmpty) return false;
    try {
      final b = Cloud.db.batch();
      b.delete(Cloud.db.collection('cardvid').doc(id));
      b.set(Cloud.db.collection('pub').doc(sid), {'cvid': ''}, SetOptions(merge: true));
      if (uid.isNotEmpty) b.set(Cloud.db.collection('restrict').doc(uid), {'resetCard': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));
      await b.commit().timeout(const Duration(seconds: 20));
      forget(id);
      logMod('Remove their card video now', d);
      return true;
    } catch (_) {
      return false;
    }
  }

  static const _ch = MethodChannel('second/keepalive');

  /// a GIF or a video from the phone as a small moving picture without sound (a video: its first 6 seconds); null = can not be used
  static Future<Uint8List?> small(String path, String name) async {
    if (name.toLowerCase().endsWith('.gif')) return movingSmall(await File(path).readAsBytes(), most, square: false, maxW: 400);
    try {
      final r = await _ch.invokeMapMethod<String, dynamic>('videoFrames', {'path': path, 'most': most});
      final f = [for (final x in (r?['files'] as List?) ?? const []) x as Uint8List];
      if (f.length < 2) return null;
      final out = webpJoin(f, List.filled(f.length, (r!['ms'] as num).toInt()), (r['w'] as num).toInt(), (r['h'] as num).toInt());
      return out == null || out.length > most + 4096 ? null : out;
    } catch (_) {
      return null;
    }
  }
}

/// Edit profile > My card video, also from my own card
class CardVideoPage extends StatefulWidget {
  const CardVideoPage({super.key, required this.me});
  final Map<String, dynamic> me; // my public card, for the try-out
  @override
  State<CardVideoPage> createState() => _CardVideoPageState();
}

class _CardVideoPageState extends State<CardVideoPage> {
  Uint8List? picked, now;
  bool busy = false;
  String note = '';

  @override
  void initState() {
    super.initState();
    if (Me.cardVid.isNotEmpty) CardVideo.get(Me.cardVid).then((b) => mounted ? setState(() => now = b) : null);
  }

  Future<void> _pick() async {
    if (!CardVideo.may) {
      toast(context, 'Your own video on the card opens with any SVIP');
      return;
    }
    FilePickerResult? r;
    try {
      r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['gif', 'mp4', 'mov', 'm4v', '3gp', 'webm', 'mkv']);
    } catch (_) {}
    final f = r?.files.single;
    if (f?.path == null || !mounted) return;
    if (f!.size > 200 * 1024 * 1024) return toast(context, 'This file is too big (max 200 MB)');
    setState(() {
      busy = true;
      note = 'Making it ready...';
    });
    final b = await CardVideo.small(f.path!, f.name);
    if (!mounted) return;
    setState(() {
      busy = false;
      note = b == null ? 'This one could not be used - try another or a shorter one' : '';
      if (b != null) picked = b;
    });
  }

  Future<void> _save() async {
    final b = picked;
    if (b == null || busy) return;
    setState(() {
      busy = true;
      note = 'Saving...';
    });
    final stills = await gifStills(b); // start and middle are checked like every picture
    if (!mounted) return;
    var ok = stills.isNotEmpty;
    for (final p in stills) {
      if (!mounted) return;
      if (!await pictureIsClean(context, p, where: 'card video')) {
        if (mounted) setState(() { busy = false; note = ''; picked = null; });
        return;
      }
    }
    ok = ok && await CardVideo.save(b);
    if (!mounted) return;
    setState(() {
      busy = false;
      note = ok ? '' : 'No answer from the server - try again';
      if (ok) {
        now = b;
        picked = null;
      }
    });
    if (ok) toast(context, 'Your video is on your card');
  }

  Future<void> _off() async {
    setState(() => busy = true);
    await CardVideo.takeOff();
    if (mounted) setState(() { busy = false; now = null; picked = null; note = ''; });
  }

  @override
  Widget build(BuildContext context) {
    final show = picked ?? now, key = cardKey(widget.me);
    return Scaffold(
      appBar: AppBar(title: const Text('My card video', style: TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.symmetric(vertical: 12), children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Text('Put a video or GIF from your phone on your profile card. Of a video the first 6 seconds play, without sound. For every SVIP.', style: TextStyle(color: kSub)),
        ),
        if (key != null)
          ProCard(
            key: ValueKey(show.hashCode),
            level: key,
            d: {...widget.me, 'cvid': ''},
            ownVideo: show,
            photo: (s) => Avatar(Me.name, size: s, ring: false, pic: Me.pic),
            child: SizedBox(
                height: 190,
                child: Align(
                    alignment: Alignment.topCenter,
                    child: Text(Me.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900, shadows: [Shadow(blurRadius: 6)])))),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(note, textAlign: TextAlign.center, style: const TextStyle(color: kGold))),
            if (picked != null)
              FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kGold, minimumSize: const Size.fromHeight(48)),
                  onPressed: busy ? null : _save,
                  child: const Text('Put it on my card', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900))),
            const SizedBox(height: 8),
            OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: busy ? null : _pick,
                icon: const Icon(Icons.video_library_rounded),
                label: Text(show == null ? 'Choose a video or GIF' : 'Choose another one')),
            if (Me.cardVid.isNotEmpty) TextButton(onPressed: busy ? null : _off, child: const Text('Take it off', style: TextStyle(color: kPink))),
          ]),
        ),
      ]),
    );
  }
}
