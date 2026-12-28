// AFFI Ludo: his own dice (28 Dec). Every dice is a real cube with his pictures on its sides; the app writes the numbers.
// assets/ludo/dice/<id>.webp = the whole dice, <id>_t.webp = three sides next to each other: its picture, side, side.
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'art.dart';
import 'skins.dart';

/// the sides of the dice, loaded once
class DiceSheets extends ChangeNotifier {
  static final DiceSheets i = DiceSheets();
  final _m = <String, ui.Image>{};
  final _wait = <String>{};

  ui.Image? of(String id) {
    if (id == 'd0') return null;
    final x = _m[id];
    if (x == null && _wait.add(id)) _load(id);
    return x;
  }

  Future<void> _load(String id) async {
    try {
      final b = await rootBundle.load('assets/ludo/dice/${id}_t.webp');
      final c = await ui.instantiateImageCodec(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
      _m[id] = (await c.getNextFrame()).image;
      notifyListeners();
    } catch (_) {
      _wait.remove(id);
    }
  }
}

typedef V3 = (double, double, double);

V3 _turn(V3 p, double ax, double ay) {
  var (x, y, z) = p;
  var c = cos(ay), s = sin(ay);
  (x, z) = (x * c + z * s, -x * s + z * c);
  c = cos(ax);
  s = sin(ax);
  (y, z) = (y * c - z * s, y * s + z * c);
  return (x, y, z);
}

/// the number like his letters: thick, with a dark edge and light on top
void paintNumber(Canvas c, String n, Offset o, double h, Color ink, {bool glow = false}) {
  TextPainter tp(Paint p) => TextPainter(
        text: TextSpan(text: n, style: TextStyle(fontFamily: kFont, fontSize: h, height: 1, foreground: p)),
        textDirection: TextDirection.ltr,
      )..layout();
  final light = ink.computeLuminance() > .3;
  final edge = light ? const Color(0xFF160B05) : Colors.white;
  final a = tp(Paint()..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round..strokeWidth = h * .13..color = edge);
  final at = o - Offset(a.width / 2, a.height / 2);
  if (glow) {
    tp(Paint()..style = PaintingStyle.stroke..strokeWidth = h * .22..color = ink.withValues(alpha: .75)..maskFilter = MaskFilter.blur(BlurStyle.normal, h * .12)).paint(c, at);
  }
  a.paint(c, at.translate(0, h * .045));
  a.paint(c, at);
  tp(Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(ink, Colors.white, .55)!, ink, Color.lerp(ink, Colors.black, .18)!]).createShader(at & Size(a.width, a.height))).paint(c, at);
}

const _pipAt = {
  1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]], 4: [[-1, -1], [1, -1], [-1, 1], [1, 1]], //
  5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]], 6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]],
};

/// the cube. ax, ay = how far it is still turned; 0, 0 = stands straight, the number looks at the player
class DiceP extends CustomPainter {
  DiceP(this.k, this.n, this.ax, this.ay, {this.glow = false, this.up = 0, this.pitch = -.3}) : super(repaint: DiceSheets.i);
  final Skin1 k;
  final int n;
  final double ax, ay, up, pitch;
  final bool glow;
  // middle, right, down of every side (z to the eye)
  static const _sides = <(V3, V3, V3)>[
    ((0, 0, 1), (1, 0, 0), (0, 1, 0)), ((0, -1, 0), (1, 0, 0), (0, 0, 1)), ((1, 0, 0), (0, 0, -1), (0, 1, 0)), //
    ((-1, 0, 0), (0, 0, 1), (0, 1, 0)), ((0, 1, 0), (1, 0, 0), (0, 0, -1)), ((0, 0, -1), (-1, 0, 0), (0, 1, 0)),
  ];

  @override
  void paint(Canvas c, Size z) {
    final s = z.width, h = s * .4, o = Offset(s / 2, s * .53);
    c.drawOval(Rect.fromCenter(center: Offset(s / 2, s * .95 + up * s * .4), width: s * (.86 - up * .25), height: s * .15), Paint()..color = const Color(0x66000000)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .04));
    if (glow) c.drawCircle(o, s * .54, Paint()..color = const Color(0x88FFE57F)..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .12));
    if (k.id == 'emperor') return _emperor(c, s);
    final tex = DiceSheets.i.of(k.id);
    V3 t(V3 p) => _turn(_turn(p, ax, ay), pitch, 0);
    // numbers: front = rolled, back = 7 - rolled, the others around it
    final rest = [for (var i = 1; i <= 6; i++) if (i != n && i != 7 - n) i];
    final nums = [n, 0, rest[0], 7 - rest[0], rest[1], 7 - n];
    final list = [for (var i = 0; i < 6; i++) (i, t(_sides[i].$1), t(_sides[i].$2), t(_sides[i].$3))].where((f) => f.$2.$3 > .012).toList()
      ..sort((a, b) => a.$2.$3.compareTo(b.$2.$3));
    for (final (i, m, u, v) in list) {
      c.save();
      c.translate(o.dx + m.$1 * h, o.dy + m.$2 * h);
      c.transform(Matrix4(u.$1, u.$2, 0, 0, v.$1, v.$2, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1).storage);
      final r = Rect.fromLTRB(-h, -h, h, h), light = (.55 + .45 * m.$3 - m.$2 * .3).clamp(0.0, 1.0);
      // the body under the round corners
      c.drawRRect(RRect.fromRectAndRadius(r.inflate(h * .012), Radius.circular(h * .2)), Paint()..color = Color.lerp(k.b, Colors.black, .35 * (1 - light))!);
      final rr = RRect.fromRectAndRadius(r.deflate(h * .015), Radius.circular(h * .27));
      if (tex != null) {
        final q = tex.height.toDouble(), part = nums[i] == 0 ? 0 : (i.isEven ? 1 : 2);
        c.save();
        c.clipRRect(rr);
        c.drawImageRect(tex, Rect.fromLTWH(part * q + 1, 1, q - 2, q - 2), r, Paint()..filterQuality = FilterQuality.medium);
        c.restore();
      } else {
        final col = Color.lerp(Color.lerp(k.b, Colors.black, .12)!, k.a, light)!;
        c.drawRRect(rr, Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color.lerp(col, Colors.white, .4)!, col, Color.lerp(col, k.b, .5)!]).createShader(r));
      }
      final num = nums[i];
      if (k.id == 'd0') {
        for (final q in _pipAt[num == 0 ? rest[2] : num]!) {
          final d = Offset(q[0] * h * .5, q[1] * h * .5);
          c.drawCircle(d, h * .2, Paint()..shader = const RadialGradient(center: Alignment(.3, .4), colors: [Color(0xFF3B3F55), Color(0xFF0B0C16)]).createShader(Rect.fromCircle(center: d, radius: h * .2)));
        }
      } else if (num > 0) {
        paintNumber(c, '$num', Offset(0, h * .02), h * 1.42, k.ink, glow: k.kind != 'basic');
      }
      c.drawRRect(rr, Paint()..color = Colors.black.withValues(alpha: (1 - light) * .42));
      c.drawRRect(rr.deflate(h * .04), Paint()..style = PaintingStyle.stroke..strokeWidth = h * .035..color = const Color(0x44FFFFFF));
      c.restore();
    }
  }

  /// the big gold one keeps its own shape; the rolled number stands in the big window in front
  void _emperor(Canvas c, double s) {
    final im = DiceSheets.i.of(k.id);
    if (im == null) return;
    c.save();
    c.translate(s / 2, s / 2);
    c.scale(max(.12, cos(ay).abs()) * 1.12, max(.3, cos(ax).abs()) * 1.12);
    c.rotate(ay * .5);
    c.translate(-s / 2, -s / 2);
    final z = im.width.toDouble();
    c.drawImageRect(im, Rect.fromLTWH(0, 0, z, z), Rect.fromLTWH(0, 0, s, s), Paint()..filterQuality = FilterQuality.medium);
    final others = [for (var i = 1; i <= 6; i++) if (i != n) i];
    const at = [Offset(.505, .285), Offset(.25, .5), Offset(.765, .5), Offset(.26, .3), Offset(.745, .3)];
    for (var i = 0; i < 5; i++) {
      paintNumber(c, '${others[i]}', at[i] * s, s * .125, k.ink);
    }
    paintNumber(c, '$n', Offset(s * .513, s * .655), s * .27, k.ink, glow: true);
    c.restore();
  }

  @override
  bool shouldRepaint(DiceP o) => o.ax != ax || o.ay != ay || o.k.id != k.id || o.n != n || o.glow != glow || o.up != up;
}

/// the dice of a player: a new [roll] = it turns over and stops straight
class Dice3 extends StatefulWidget {
  const Dice3({super.key, required this.value, required this.roll, required this.skin, this.size = 60, this.glow = false});
  final int value; // 0 = nobody rolled yet: the whole dice as in the collection
  final int roll;
  final Skin1 skin;
  final double size;
  final bool glow;
  @override
  State<Dice3> createState() => _Dice3State();
}

class _Dice3State extends State<Dice3> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 800), value: 1);
  double tx = 0, ty = 0;
  @override
  void didUpdateWidget(Dice3 o) {
    super.didUpdateWidget(o);
    if (o.roll != widget.roll) {
      final r = Random();
      tx = (2 + r.nextInt(2)) * 2 * pi;
      ty = (1 + r.nextInt(2)) * 2 * pi * (r.nextBool() ? 1 : -1);
      a.forward(from: 0);
    }
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final t = Curves.easeOutCubic.transform(a.value), up = sin(a.value * pi);
          if (widget.value == 0 && a.isCompleted) {
            DiceSheets.i.of(widget.skin.id); // ready before the first roll
            return DieCube(widget.skin, size: widget.size, glow: widget.glow);
          }
          return Transform.translate(
            offset: Offset(0, -up * widget.size * .45),
            child: CustomPaint(size: Size.square(widget.size), painter: DiceP(widget.skin, widget.value == 0 ? 1 : widget.value, tx * (1 - t), ty * (1 - t), glow: widget.glow, up: up)),
          );
        },
      );
}

/// the whole dice, exactly his picture
class DieCube extends StatelessWidget {
  const DieCube(this.skin, {super.key, this.size = 80, this.glow = false});
  final Skin1 skin;
  final double size;
  final bool glow;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: DecoratedBox(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: glow ? const [BoxShadow(color: Color(0xAAFFE57F), blurRadius: 16)] : null),
          child: skin.id == 'd0'
              ? Transform.scale(scale: .74, child: CustomPaint(size: Size.square(size), painter: DiceP(skin, 6, 0, -.72, pitch: -.52)))
              : Image.asset('assets/ludo/dice/${skin.id}.webp', width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => const SizedBox()),
        ),
      );
}

/// one side with its number
class DieFace extends StatelessWidget {
  const DieFace(this.n, this.skin, {super.key, this.size = 56});
  final int n;
  final Skin1 skin;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: DiceP(skin, n, 0, 0));
}

/// slowly up and down, a little to the sides: for the dice on buttons and on top of its page
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.by = 5, this.turn = .06, this.ms = 2600});
  final Widget child;
  final double by, turn;
  final int ms;
  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: Duration(milliseconds: widget.ms))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, c) => Transform.translate(offset: Offset(0, sin(a.value * 2 * pi) * widget.by), child: Transform.rotate(angle: cos(a.value * 2 * pi) * widget.turn, child: c)),
          child: widget.child,
        ),
      );
}
