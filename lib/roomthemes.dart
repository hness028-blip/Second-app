// Moving room themes: the room owner picks one, everybody in the room sees it.
// Drawn by code (no video files), so the app stays light.
import 'dart:math';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'fx.dart' show SkinBg;
import 'cloud.dart';
import 'cropper.dart' show cropPicture;
import 'flavor.dart';
import 'gifpic.dart';
import 'movingpic.dart';
import 'picguard.dart' show pictureIsClean;
import 'state.dart';
import 'lightloop.dart';

class RoomTheme {
  final String id, name;
  final List<Color> bg;
  final String kind; // stars snow petals fireflies bubbles hearts rain aurora embers gold
  final Color dot;
  const RoomTheme(this.id, this.name, this.bg, this.kind, this.dot);
}

const kRoomThemes = <RoomTheme>[
  RoomTheme('galaxy', 'Galaxy Night', [Color(0xFF0B0830), Color(0xFF2A0E5C), Color(0xFF05040F)], 'stars', Colors.white),
  RoomTheme('snow', 'Snow Fall', [Color(0xFF1C3B5E), Color(0xFF4F7FA8), Color(0xFF0E1E33)], 'snow', Colors.white),
  RoomTheme('sakura', 'Sakura', [Color(0xFF5B1A3E), Color(0xFFB0476F), Color(0xFF2A0C1D)], 'petals', Color(0xFFFFC1D9)),
  RoomTheme('fireflies', 'Fireflies', [Color(0xFF06231A), Color(0xFF0E4A33), Color(0xFF02100B)], 'fireflies', Color(0xFFE6FF7A)),
  RoomTheme('ocean', 'Deep Ocean', [Color(0xFF02284A), Color(0xFF0A5B8C), Color(0xFF011627)], 'bubbles', Color(0xFFB3ECFF)),
  RoomTheme('love', 'Love Room', [Color(0xFF4A0721), Color(0xFFA3123F), Color(0xFF22030F)], 'hearts', Color(0xFFFF6E9C)),
  RoomTheme('rain', 'Night Rain', [Color(0xFF121826), Color(0xFF2A3447), Color(0xFF070A11)], 'rain', Color(0xFF9DB7E0)),
  RoomTheme('aurora', 'Aurora', [Color(0xFF041A24), Color(0xFF0A3C46), Color(0xFF020B10)], 'aurora', Color(0xFF63FFB4)),
  RoomTheme('fire', 'Fire Embers', [Color(0xFF2A0800), Color(0xFF6E1A02), Color(0xFF120300)], 'embers', Color(0xFFFF8A2B)),
  RoomTheme('royal', 'Royal Gold', [Color(0xFF231505), Color(0xFF5A3A0A), Color(0xFF0E0802)], 'gold', Color(0xFFFFD66B)),
  // the 16 designs he sent (each with its own moving touch)
  RoomTheme('candy', 'Candy Cloud', [Color(0xFFF7D3E4), Color(0xFFE9CFF2), Color(0xFFD7E3FA)], 'clouds', Color(0xFFFFFFFF)),
  RoomTheme('pinkglam', 'Pink Glam', [Color(0xFFB0336B), Color(0xFFD9558A), Color(0xFF8E1F52)], 'hearts', Color(0xFFFFB3CF)),
  RoomTheme('blossom', 'Cherry Blossom', [Color(0xFFFBE6EA), Color(0xFFF6D5DC), Color(0xFFF2C9D3)], 'petals', Color(0xFFF59BB8)),
  RoomTheme('pastel', 'Pastel Dream', [Color(0xFFF5C9E4), Color(0xFFD9C7F2), Color(0xFFB9D3F5)], 'sparkle', Color(0xFFFFFFFF)),
  RoomTheme('violetroyal', 'Violet Royal', [Color(0xFF3A1653), Color(0xFF55226F), Color(0xFF240C36)], 'gold', Color(0xFFF2C76B)),
  RoomTheme('emerald', 'Emerald Palace', [Color(0xFF0C3B2E), Color(0xFF145443), Color(0xFF06241B)], 'gold', Color(0xFFE8C772)),
  RoomTheme('ruby', 'Ruby Palace', [Color(0xFF5E0B14), Color(0xFF8A1522), Color(0xFF3A050B)], 'gold', Color(0xFFF2C46B)),
  RoomTheme('sapphire', 'Sapphire Light', [Color(0xFF16336B), Color(0xFF1E4A8F), Color(0xFF0B1A3D)], 'beams', Color(0xFFBFD8FF)),
  RoomTheme('blackgold', 'Black Gold', [Color(0xFF151210), Color(0xFF221C14), Color(0xFF0A0806)], 'gold', Color(0xFFE5B95A)),
  RoomTheme('goldwave', 'Gold Wave', [Color(0xFF0E1630), Color(0xFF1A1F3A), Color(0xFF2A2210)], 'ribbons', Color(0xFFF2C46B)),
  RoomTheme('goldlines', 'Gold Lines', [Color(0xFF121014), Color(0xFF1C1816), Color(0xFF0A0809)], 'ribbons', Color(0xFFD9A84E)),
  RoomTheme('neon', 'Neon City', [Color(0xFF1A0F33), Color(0xFF2B1450), Color(0xFF12082A)], 'neon', Color(0xFFFF4FD8)),
  RoomTheme('aurora2', 'Crystal Aurora', [Color(0xFF0D1838), Color(0xFF133149), Color(0xFF1C1440)], 'aurora', Color(0xFF63FFE0)),
  RoomTheme('marble', 'White Marble', [Color(0xFFFFFFFF), Color(0xFFF6F1EA), Color(0xFFEFE6D8)], 'sparkle', Color(0xFFD9B26A)),
  RoomTheme('rosewine', 'Rose Wine', [Color(0xFF4A0E1E), Color(0xFF6E1A2E), Color(0xFF2E0712)], 'ribbons', Color(0xFFE7A98C)),
  RoomTheme('crystal', 'Crystal Night', [Color(0xFF0A1230), Color(0xFF14204A), Color(0xFF241246)], 'stars', Colors.white),
  // ten more moving ones (owner 23 Dec)
  RoomTheme('comets', 'Shooting Stars', [Color(0xFF050818), Color(0xFF141B4D), Color(0xFF03040C)], 'comets', Color(0xFF9FD0FF)),
  RoomTheme('planets', 'Planets', [Color(0xFF0B0620), Color(0xFF251048), Color(0xFF05030F)], 'planets', Color(0xFFFFB86B)),
  RoomTheme('storm', 'Thunder Storm', [Color(0xFF0A0E1A), Color(0xFF1F2A44), Color(0xFF05070D)], 'storm', Color(0xFFBFD4FF)),
  RoomTheme('lanterns', 'Sky Lanterns', [Color(0xFF0D1030), Color(0xFF3A1B4A), Color(0xFF1A0A1E)], 'lanterns', Color(0xFFFF9A3C)),
  RoomTheme('butterfly', 'Butterflies', [Color(0xFF0B2A2E), Color(0xFF1B4F55), Color(0xFF061618)], 'butterflies', Color(0xFF5FE3FF)),
  RoomTheme('autumn', 'Autumn Leaves', [Color(0xFF2B1206), Color(0xFF6A3110), Color(0xFF140803)], 'leaves', Color(0xFFFF8A2B)),
  RoomTheme('fireworks', 'Fireworks', [Color(0xFF070716), Color(0xFF1A1440), Color(0xFF04040C)], 'fireworks', Color(0xFFFF5FA8)),
  RoomTheme('moonsea', 'Moon Sea', [Color(0xFF061428), Color(0xFF12385C), Color(0xFF020A16)], 'moonsea', Color(0xFFE8F2FF)),
  RoomTheme('disco', 'Party Lights', [Color(0xFF140520), Color(0xFF2E0B45), Color(0xFF08020E)], 'disco', Color(0xFFFF4FD8)),
  RoomTheme('diamonds', 'Diamond Rain', [Color(0xFF07142B), Color(0xFF163A66), Color(0xFF030A17)], 'diamonds', Color(0xFFBDF0FF)),
];

/// the theme's main colour for seats, waves and buttons
Color? roomAccent(String id) {
  final t = roomThemeOf(id);
  return t == null ? null : _app(t.dot);
}

/// deep colours that flow through the room name, room ID, gift total and family name (owner 23 Dec:
/// many dark colours like his own name, no yellow and no pale ones)
const kDeepCols = [
  Color(0xFFA31EFF), Color(0xFFFF1E8C), Color(0xFF6A35FF), Color(0xFF0A8DFF), Color(0xFF00B7A8), Color(0xFF14C45A), Color(0xFFA31EFF),
];

/// Colours for the top of the room (room name, Room ID, gift total, family name). Bright and shiny, flowing slowly
/// (owner 24 Dec). The room owner / supervisors pick one in Menu > Header colours; saved on the room as 'headCol'.
class HeadCol {
  final String id, name;
  final List<Color> cols; // first and last are the same, so the flow has no edge
  const HeadCol(this.id, this.name, this.cols);
}

const kHeadCols = [
  HeadCol('aurora', 'Aurora', [Color(0xFFC79BFF), Color(0xFF6FA8FF), Color(0xFF2FE0E0), Color(0xFF35E86B), Color(0xFF8FE38A), Color(0xFFC79BFF)]),
  HeadCol('rainbow', 'Rainbow', [Color(0xFFFF3B5C), Color(0xFFFF9A2E), Color(0xFFFFE84D), Color(0xFF3DF08A), Color(0xFF35C6FF), Color(0xFFB46BFF), Color(0xFFFF3B5C)]),
  HeadCol('neon', 'Neon', [Color(0xFF28E1FF), Color(0xFF7C7BFF), Color(0xFFD94DFF), Color(0xFFFF4FA3), Color(0xFF28E1FF)]),
  HeadCol('fire', 'Fire', [Color(0xFFFF4A2E), Color(0xFFFF9628), Color(0xFFFFE27A), Color(0xFFFF9628), Color(0xFFFF4A2E)]),
  HeadCol('gold', 'Gold', [Color(0xFFFFB52E), Color(0xFFFFE27A), Color(0xFFFFFBE8), Color(0xFFFFD75C), Color(0xFFFFB52E)]),
  HeadCol('ocean', 'Ocean', [Color(0xFF3D8BFF), Color(0xFF2FE0FF), Color(0xFFD6FBFF), Color(0xFF2FE0FF), Color(0xFF3D8BFF)]),
  HeadCol('emerald', 'Emerald', [Color(0xFF1FD67A), Color(0xFF9CFFC4), Color(0xFFE9FFF2), Color(0xFF3CFFB0), Color(0xFF1FD67A)]),
  HeadCol('rose', 'Rose', [Color(0xFFFF4D8D), Color(0xFFFFA3CF), Color(0xFFFFE6F2), Color(0xFFFF7AB8), Color(0xFFFF4D8D)]),
  HeadCol('royal', 'Royal purple', [Color(0xFF9A4DFF), Color(0xFFD79BFF), Color(0xFFF6E9FF), Color(0xFFB46BFF), Color(0xFF9A4DFF)]),
  HeadCol('silver', 'Silver', [Color(0xFFB9C6DA), Color(0xFFFFFFFF), Color(0xFFDCE6F5), Color(0xFFFFFFFF), Color(0xFFB9C6DA)]),
  HeadCol('deep', 'Deep colours', kDeepCols),
];

/// the colours a room uses on top (Aurora when nothing was picked)
List<Color> headColsOf(Map<String, dynamic> info) {
  final id = (info['headCol'] ?? '').toString();
  for (final h in kHeadCols) {
    if (h.id == id) return [for (final c in h.cols) _app(c)];
  }
  return [for (final c in kHeadCols.first.cols) _app(c)];
}

/// the room name in the header takes the theme's colours (bright and solid, never see-through)
List<Color>? roomNameCols(String id) {
  final t = roomThemeOf(id);
  if (t == null) return null;
  final d = _app(t.dot);
  final light = HSVColor.fromColor(d).withSaturation(0.35).withValue(1).toColor();
  return [d, light, Colors.white, light, d];
}

/// Mehfil shows every theme with its colours turned a little, so the two apps look different
Color _app(Color c) {
  if (!kVibe) return c;
  final h = HSVColor.fromColor(c);
  // nothing pink in Mehfil (owner 23 Dec): the pink ones become blue, the rest turn a little
  if (h.hue >= 288 && h.hue <= 352) return h.withHue((h.hue + 235) % 360).toColor();
  return h.withHue(h.hue >= 268 && h.hue < 288 ? h.hue - 24 : (h.hue + 14) % 360).toColor();
}

RoomTheme? roomThemeOf(String id) {
  for (final t in kRoomThemes) {
    if (t.id == id) return t;
  }
  return null;
}

/// Room background: the chosen moving theme, or the app skin when none is set.
class RoomThemeBg extends StatelessWidget {
  final String theme, roomId;
  final Widget child;
  const RoomThemeBg({super.key, required this.theme, required this.child, this.roomId = ''});
  @override
  Widget build(BuildContext context) {
    final t = roomThemeOf(theme);
    if (theme.startsWith('custom:') && roomId.isNotEmpty) return _CustomBg(roomId: roomId, theme: theme, child: child);
    if (t == null) {
      if (kVibe) return SkinBg(child: child);
      // no theme picked: his royal black-gold room picture
      return Stack(children: [
        Positioned.fill(child: Image.asset('assets/room_bg_royal.jpg', fit: BoxFit.cover, gaplessPlayback: true)),
        Positioned.fill(child: child),
      ]);
    }
    return Stack(children: [
      Positioned.fill(child: ThemeAnim(theme: t, count: 32)), // fewer particles: smooth on every phone
      Positioned.fill(child: child),
    ]);
  }
}

/// the room's own picture or GIF behind everything (owner 23 Dec): rooms/<id>/bg/now {pic}. The room itself only
/// carries 'custom:<time>', so the big picture is loaded once per phone and not with every change of the room.
class _CustomBg extends StatefulWidget {
  final String roomId, theme;
  final Widget child;
  const _CustomBg({required this.roomId, required this.theme, required this.child});
  @override
  State<_CustomBg> createState() => _CustomBgState();
}

class _CustomBgState extends State<_CustomBg> {
  static String _key = '';
  static Uint8List? _pic;
  String get _want => '${widget.roomId}|${widget.theme}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_CustomBg o) {
    super.didUpdateWidget(o);
    if (o.theme != widget.theme || o.roomId != widget.roomId) _load();
  }

  Future<void> _load([int n = 0]) async {
    final want = _want;
    if (_key == want && _pic != null) return;
    try {
      final d = await Cloud.db.collection('rooms').doc(widget.roomId).collection('bg').doc('now').get().timeout(const Duration(seconds: 15));
      final b = base64Decode((d.data()?['pic'] ?? '').toString());
      if (b.isEmpty) return;
      if (!mounted || want != _want) return;
      setState(() {
        _key = want;
        _pic = b;
      });
    } catch (_) {
      if (n < 4) Future.delayed(const Duration(seconds: 5), () => mounted && want == _want ? _load(n + 1) : null);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: _key == _want && _pic != null
              ? RepaintBoundary(child: Image.memory(_pic!, fit: BoxFit.cover, gaplessPlayback: true, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFF15101F))))
              : const ColoredBox(color: Color(0xFF15101F)),
        ),
        // a soft veil, so names and chat stay readable on any picture
        const Positioned.fill(child: ColoredBox(color: Color(0x47000000))),
        Positioned.fill(child: widget.child),
      ]);
}

class _P {
  double x, y, s, v, ph;
  _P(this.x, this.y, this.s, this.v, this.ph);
}

class ThemeAnim extends StatefulWidget {
  final RoomTheme theme;
  final int count;
  const ThemeAnim({super.key, required this.theme, this.count = 60});
  @override
  State<ThemeAnim> createState() => _ThemeAnimState();
}

class _ThemeAnimState extends State<ThemeAnim> with SingleTickerProviderStateMixin {
  late final AnimationController c = LightLoop(vsync: this, duration: const Duration(seconds: 20))..repeat();
  final r = Random(7);
  late List<_P> ps = _make();

  List<_P> _make() =>
      List.generate(widget.count, (_) => _P(r.nextDouble(), r.nextDouble(), r.nextDouble(), 0.5 + r.nextDouble(), r.nextDouble() * 6.28));

  @override
  void didUpdateWidget(covariant ThemeAnim old) {
    super.didUpdateWidget(old);
    if (old.theme.id != widget.theme.id) ps = _make();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: c,
          builder: (_, __) => CustomPaint(painter: _ThemePainter(widget.theme, ps, c.value * 20)),
        ),
      );
}

class _ThemePainter extends CustomPainter {
  final RoomTheme t;
  final List<_P> ps;
  final double sec;
  _ThemePainter(this.t, this.ps, this.sec);

  Path _heart(Offset c, double s) {
    final p = Path()..moveTo(c.dx, c.dy + s * 0.35);
    p.cubicTo(c.dx - s, c.dy - s * 0.3, c.dx - s * 0.45, c.dy - s, c.dx, c.dy - s * 0.4);
    p.cubicTo(c.dx + s * 0.45, c.dy - s, c.dx + s, c.dy - s * 0.3, c.dx, c.dy + s * 0.35);
    return p;
  }

  void _star(Canvas c, Offset o, double r, Paint p) {
    final path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r)
      ..close();
    c.drawPath(path, p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size,
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: t.bg.map(_app).toList()).createShader(Offset.zero & size));
    final p = Paint()..isAntiAlias = true;
    if (t.kind == 'aurora') {
      for (var k = 0; k < 3; k++) {
        final path = Path()..moveTo(0, h * (0.18 + k * 0.08));
        for (var x = 0.0; x <= w; x += 12) {
          path.lineTo(x, h * (0.18 + k * 0.08) + sin(x / w * 6 + sec * (0.5 + k * 0.2) + k) * h * 0.05);
        }
        path
          ..lineTo(w, h * 0.55)
          ..lineTo(0, h * 0.55)
          ..close();
        final col = [const Color(0xFF63FFB4), const Color(0xFF3FD5FF), const Color(0xFFB26BFF)][k];
        canvas.drawPath(
            path,
            Paint()
              ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                col.withValues(alpha: 0.35),
                col.withValues(alpha: 0.0)
              ]).createShader(Rect.fromLTWH(0, h * 0.1, w, h * 0.45))
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
      }
    }
    final dot = _app(t.dot);
    // light designs: a soft veil so the white names and chat stay readable
    if (t.bg[1].computeLuminance() > 0.45) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0x52000000));
    }
    if (t.kind == 'neon') {
      // glowing floor grid running towards you
      final hz = h * 0.62;
      final g = Paint()
        ..strokeWidth = 1.2
        ..color = dot.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);
      for (var k = -8; k <= 8; k++) {
        canvas.drawLine(Offset(w / 2 + k * w * 0.04, hz), Offset(w / 2 + k * w * 0.3, h), g);
      }
      for (var k = 0; k < 10; k++) {
        final f = ((k + (sec * 0.6) % 1) / 10);
        final y = hz + (h - hz) * f * f;
        canvas.drawLine(Offset(0, y), Offset(w, y), g..color = const Color(0xFF4FE3FF).withValues(alpha: 0.18 + 0.3 * f));
      }
    }
    if (t.kind == 'ribbons') {
      // slow flowing golden silk lines
      for (var k = 0; k < 7; k++) {
        final path = Path();
        final base = h * (0.62 + k * 0.035);
        for (var x = 0.0; x <= w; x += 10) {
          final y = base + sin(x / w * 3.2 + sec * 0.35 + k * 0.4) * h * 0.08 - x / w * h * 0.25;
          x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.1
              ..color = dot.withValues(alpha: 0.18 + k * 0.05));
      }
    }
    if (t.kind == 'beams') {
      // light falling from the top like a stage
      for (var k = 0; k < 5; k++) {
        final a = 0.06 + 0.05 * (0.5 + 0.5 * sin(sec * 0.6 + k));
        final path = Path()
          ..moveTo(w * 0.5, -10)
          ..lineTo(w * (0.08 + k * 0.21) - 30, h * 0.55)
          ..lineTo(w * (0.08 + k * 0.21) + 30, h * 0.55)
          ..close();
        canvas.drawPath(path, Paint()..color = dot.withValues(alpha: a)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
      }
    }
    if (t.kind == 'comets') {
      for (var k = 0; k < 5; k++) {
        final f = (sec * 0.2 + k * 0.37) % 1.0;
        final o = Offset(w * (1.15 - f * 1.3 + (k % 3) * 0.12), h * (0.02 + k * 0.13 + f * 0.4));
        final tail = o + Offset(w * 0.24, -h * 0.074);
        final a = sin(pi * f);
        canvas.drawLine(
            o,
            tail,
            Paint()
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round
              ..shader = LinearGradient(colors: [dot.withValues(alpha: 0.9 * a), dot.withValues(alpha: 0)]).createShader(Rect.fromPoints(o, tail)));
        canvas.drawCircle(o, 2.4, Paint()..color = Colors.white.withValues(alpha: a));
      }
    }
    if (t.kind == 'planets') {
      const cols = [
        [Color(0xFFFFD9A0), Color(0xFFB5541E)],
        [Color(0xFF9FE0FF), Color(0xFF1E4FA8)],
        [Color(0xFFF2B0FF), Color(0xFF6A1E9A)],
      ];
      for (var k = 0; k < 3; k++) {
        final r = w * (0.13 - k * 0.032);
        final o = Offset(w * (0.78 - k * 0.3) + sin(sec * pi / 10 + k * 2) * w * 0.05, h * (0.3 + k * 0.23) + cos(sec * pi / 10 + k) * h * 0.02);
        final box = Rect.fromCircle(center: o, radius: r);
        canvas.drawCircle(o, r, Paint()..shader = RadialGradient(center: const Alignment(-0.5, -0.5), colors: cols[k]).createShader(box));
        if (k != 1) {
          canvas.save();
          canvas.translate(o.dx, o.dy);
          canvas.rotate(-0.4);
          canvas.drawOval(
              Rect.fromCenter(center: Offset.zero, width: r * 3.2, height: r * 0.8),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.4
                ..color = cols[k][0].withValues(alpha: 0.55));
          canvas.restore();
        }
      }
    }
    if (t.kind == 'storm') {
      // a flash every five seconds, with its bolt
      final f = sec % 5;
      if (f < 0.45) {
        final a = (1 - f / 0.45) * (f > 0.12 && f < 0.2 ? 0.3 : 1.0);
        canvas.drawRect(Offset.zero & size, Paint()..color = dot.withValues(alpha: 0.16 * a));
        final n = (sec ~/ 5) % 4;
        var o = Offset(w * (0.2 + n * 0.2), 0);
        final path = Path()..moveTo(o.dx, 0);
        for (var k = 0; k < 7; k++) {
          o += Offset((((k * 7 + n * 5) % 5) - 2) * w * 0.035, h * 0.065);
          path.lineTo(o.dx, o.dy);
        }
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6
              ..color = Colors.white.withValues(alpha: 0.9 * a));
      }
    }
    if (t.kind == 'fireworks') {
      const cols = [Color(0xFFFF5FA8), Color(0xFFFFC93C), Color(0xFF4FD8FF), Color(0xFF8CFF6B), Color(0xFFB388FF)];
      for (var k = 0; k < 4; k++) {
        final run = sec * 0.4 + k * 0.27, f = run % 1.0, n = run.floor() * 3 + k * 5;
        final o = Offset(w * (0.12 + (n * 37 % 76) / 100), h * (0.1 + (n * 23 % 42) / 100));
        final col = cols[n % cols.length];
        if (f < 0.25) {
          final y = h + (o.dy - h) * (f / 0.25);
          canvas.drawLine(Offset(o.dx, y), Offset(o.dx, y + 16), Paint()..strokeWidth = 2..color = col.withValues(alpha: 0.8));
        } else {
          final e = (f - 0.25) / 0.75;
          final r = w * 0.2 * (1 - (1 - e) * (1 - e));
          final dotP = Paint()..color = col.withValues(alpha: (1 - e) * 0.95);
          for (var j = 0; j < 18; j++) {
            final g = j * 2 * pi / 18, m = j.isEven ? 1.0 : 0.62;
            canvas.drawCircle(o + Offset(cos(g) * r * m, sin(g) * r * m + e * e * 22), 2.3, dotP);
          }
        }
      }
    }
    if (t.kind == 'moonsea') {
      final o = Offset(w * 0.74, h * 0.25);
      canvas.drawCircle(o, w * 0.15, Paint()..color = dot.withValues(alpha: 0.22)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26));
      canvas.drawCircle(o, w * 0.085, Paint()..color = dot.withValues(alpha: 0.92));
      for (var k = 0; k < 4; k++) {
        final base = h * (0.7 + k * 0.075);
        final path = Path()..moveTo(0, h);
        for (var x = 0.0; x <= w + 12; x += 12) {
          path.lineTo(x, base + sin(x / w * (5 + k) + sec * pi / 10 * (k + 2) + k) * h * 0.012);
        }
        path
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(path, Paint()..color = Color.lerp(const Color(0xFF2E7FB8), const Color(0xFF04142A), k / 3)!.withValues(alpha: 0.55));
      }
    }
    if (t.kind == 'disco') {
      const cols = [Color(0xFFFF2E9A), Color(0xFF2E9BFF), Color(0xFF26E07A), Color(0xFFB04CFF), Color(0xFFFF7A1A)];
      final o = Offset(w / 2, -h * 0.03);
      for (var k = 0; k < 5; k++) {
        final g = pi / 2 + sin(sec * pi / 10 * (2 + k % 3) + k * 1.3) * 0.75;
        final a = o + Offset(cos(g - 0.09), sin(g - 0.09)) * h, b = o + Offset(cos(g + 0.09), sin(g + 0.09)) * h;
        final path = Path()
          ..moveTo(o.dx, o.dy)
          ..lineTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy)
          ..close();
        canvas.drawPath(
            path,
            Paint()
              ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [cols[k].withValues(alpha: 0.4), cols[k].withValues(alpha: 0.02)])
                  .createShader(Offset.zero & size));
      }
    }
    for (final q in ps) {
      final ph = q.ph;
      switch (t.kind) {
        case 'clouds':
          final x = ((q.x + sec * 0.006 * q.v) % 1.3 - 0.15) * w;
          final y = h * (0.55 + q.y * 0.45);
          p
            ..color = Colors.white.withValues(alpha: 0.10 + q.s * 0.12)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
          canvas.drawCircle(Offset(x, y), 18 + q.s * 30, p);
          p.maskFilter = null;
          if (q.s > 0.7) {
            final a = 0.5 + 0.5 * sin(sec * 2 * q.v + ph);
            p.color = Colors.white.withValues(alpha: a * 0.9);
            _star(canvas, Offset(q.y * w, q.x * h * 0.9), 3 + q.s * 4, p);
          }
          break;
        case 'sparkle':
        case 'neon':
        case 'ribbons':
        case 'beams':
        case 'disco':
          final a = (0.5 + 0.5 * sin(sec * 1.8 * q.v + ph)).clamp(0.0, 1.0);
          p.color = (t.kind == 'neon' ? (q.s > 0.5 ? dot : const Color(0xFF4FE3FF)) : dot).withValues(alpha: a * 0.85);
          final o = Offset(q.x * w, (q.y + (t.kind == 'sparkle' ? 0 : sec * 0.008 * q.v)) % 1.0 * h);
          if (q.s > 0.6) {
            _star(canvas, o, 2 + q.s * 5 * a, p);
          } else {
            canvas.drawCircle(o, 0.8 + q.s * 1.4, p);
          }
          break;
        case 'stars':
        case 'comets':
        case 'planets':
        case 'fireworks':
          final a = (0.35 + 0.65 * (0.5 + 0.5 * sin(sec * 2 * q.v + ph))).clamp(0.0, 1.0);
          p.color = Colors.white.withValues(alpha: a);
          final o = Offset(q.x * w, q.y * h);
          canvas.drawCircle(o, 0.8 + q.s * 1.8, p);
          if (q.s > 0.85) {
            p.strokeWidth = 1;
            canvas.drawLine(o.translate(-6 * a, 0), o.translate(6 * a, 0), p);
            canvas.drawLine(o.translate(0, -6 * a), o.translate(0, 6 * a), p);
          }
          break;
        case 'snow':
          final y = ((q.y + sec * 0.04 * q.v) % 1.1) * h;
          final x = q.x * w + sin(sec * q.v + ph) * 18;
          p.color = Colors.white.withValues(alpha: 0.5 + q.s * 0.4);
          canvas.drawCircle(Offset(x, y), 1.5 + q.s * 3, p);
          break;
        case 'petals':
          final y = ((q.y + sec * 0.03 * q.v) % 1.1) * h;
          final x = q.x * w + sin(sec * 0.8 * q.v + ph) * 30;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(sec * q.v + ph);
          p.color = dot.withValues(alpha: 0.75);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 8 + q.s * 8, height: 5 + q.s * 4), p);
          canvas.restore();
          break;
        case 'fireflies':
          final x = (q.x + sin(sec * 0.2 * q.v + ph) * 0.05) * w;
          final y = (q.y + cos(sec * 0.15 * q.v + ph) * 0.05) * h;
          final a = (0.5 + 0.5 * sin(sec * 1.6 * q.v + ph)).clamp(0.0, 1.0);
          p.color = dot.withValues(alpha: a * 0.35);
          p.maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
          canvas.drawCircle(Offset(x, y), 6 + q.s * 4, p);
          p.maskFilter = null;
          p.color = dot.withValues(alpha: a);
          canvas.drawCircle(Offset(x, y), 1.5 + q.s, p);
          break;
        case 'bubbles':
          final y = h - ((q.y + sec * 0.03 * q.v) % 1.1) * h;
          final x = q.x * w + sin(sec * q.v + ph) * 10;
          p
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = dot.withValues(alpha: 0.45);
          canvas.drawCircle(Offset(x, y), 3 + q.s * 9, p);
          p.style = PaintingStyle.fill;
          break;
        case 'hearts':
          final y = h - ((q.y + sec * 0.025 * q.v) % 1.1) * h;
          final x = q.x * w + sin(sec * 0.7 * q.v + ph) * 20;
          p.color = dot.withValues(alpha: 0.25 + q.s * 0.45);
          canvas.drawPath(_heart(Offset(x, y), 5 + q.s * 9), p);
          break;
        case 'rain':
        case 'storm':
          final y = ((q.y + sec * 0.35 * q.v) % 1.1) * h;
          final x = q.x * w;
          p
            ..strokeWidth = 1.1
            ..color = dot.withValues(alpha: 0.35);
          canvas.drawLine(Offset(x, y), Offset(x - 3, y + 14 + q.s * 10), p);
          break;
        case 'embers':
          final y = h - ((q.y + sec * 0.05 * q.v) % 1.1) * h;
          final x = q.x * w + sin(sec * 1.3 * q.v + ph) * 14;
          final a = (0.4 + 0.6 * sin(sec * 3 * q.v + ph).abs()).clamp(0.0, 1.0);
          p.color = Color.lerp(dot, const Color(0xFFFFE08A), q.s)!.withValues(alpha: a);
          canvas.drawCircle(Offset(x, y), 1.2 + q.s * 2.2, p);
          break;
        case 'gold':
          final y = ((q.y + sec * 0.02 * q.v) % 1.1) * h;
          final x = q.x * w + sin(sec * 0.5 * q.v + ph) * 12;
          final a = (0.3 + 0.7 * (0.5 + 0.5 * sin(sec * 2.5 * q.v + ph))).clamp(0.0, 1.0);
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(pi / 4);
          p.color = dot.withValues(alpha: a);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 2 + q.s * 4, height: 2 + q.s * 4), p);
          canvas.restore();
          break;
        case 'lanterns':
          if (q.s < 0.45) {
            p.color = Colors.white.withValues(alpha: 0.25 + 0.4 * (0.5 + 0.5 * sin(sec * 2 * q.v + ph)));
            canvas.drawCircle(Offset(q.x * w, q.y * h), 0.8 + q.s, p);
            break;
          }
          final ly = h * 1.1 - ((q.y + sec * 0.02 * q.v) % 1.2) * h;
          final lx = q.x * w + sin(sec * 0.6 * q.v + ph) * 12;
          final ls = 8 + q.s * 12;
          p
            ..color = dot.withValues(alpha: 0.28)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
          canvas.drawCircle(Offset(lx, ly), ls * 1.1, p);
          p.maskFilter = null;
          final body = Path()
            ..moveTo(lx - ls * 0.55, ly - ls * 0.7)
            ..quadraticBezierTo(lx, ly - ls * 1.05, lx + ls * 0.55, ly - ls * 0.7)
            ..lineTo(lx + ls * 0.38, ly + ls * 0.7)
            ..lineTo(lx - ls * 0.38, ly + ls * 0.7)
            ..close();
          p.color = dot.withValues(alpha: 0.9);
          canvas.drawPath(body, p);
          p.color = const Color(0xFFFFF0B0).withValues(alpha: 0.75 + 0.25 * sin(sec * 5 + ph));
          canvas.drawOval(Rect.fromCenter(center: Offset(lx, ly + ls * 0.3), width: ls * 0.45, height: ls * 0.6), p);
          break;
        case 'butterflies':
          if (q.s < 0.5) {
            p.color = dot.withValues(alpha: 0.2 + 0.4 * (0.5 + 0.5 * sin(sec * 2 * q.v + ph)));
            canvas.drawCircle(Offset(q.x * w, q.y * h), 0.8 + q.s, p);
            break;
          }
          final flap = 0.25 + 0.75 * sin(sec * 7 * q.v + ph).abs();
          final bs = 7 + q.s * 8;
          canvas.save();
          canvas.translate((q.x + sin(sec * pi / 10 * (1 + (ph * 10).floor() % 2) + ph) * 0.12) * w, (q.y + cos(sec * pi / 10 + ph) * 0.06) * h);
          canvas.rotate(sin(sec * 0.8 + ph) * 0.5);
          p.color = (q.x > 0.5 ? dot : const Color(0xFFFF8AD8)).withValues(alpha: 0.85);
          for (final side in const [-1.0, 1.0]) {
            canvas.drawOval(Rect.fromCenter(center: Offset(side * bs * 0.55 * flap, -bs * 0.3), width: bs * 1.05 * flap, height: bs * 1.1), p);
            canvas.drawOval(Rect.fromCenter(center: Offset(side * bs * 0.42 * flap, bs * 0.42), width: bs * 0.8 * flap, height: bs * 0.75), p);
          }
          p.color = const Color(0xFF10202A);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: bs * 0.16, height: bs * 1.3), p);
          canvas.restore();
          break;
        case 'leaves':
          final fy = ((q.y + sec * 0.035 * q.v) % 1.1) * h;
          final fx = q.x * w + sin(sec * 0.9 * q.v + ph) * 34;
          final fs = 6 + q.s * 9;
          canvas.save();
          canvas.translate(fx, fy);
          canvas.rotate(sec * 0.9 * q.v + ph);
          p.color = Color.lerp(const Color(0xFFC62F12), const Color(0xFFFFB52E), q.s)!.withValues(alpha: 0.85);
          canvas.drawPath(
              Path()
                ..moveTo(0, -fs)
                ..quadraticBezierTo(fs * 0.8, 0, 0, fs)
                ..quadraticBezierTo(-fs * 0.8, 0, 0, -fs)
                ..close(),
              p);
          canvas.restore();
          break;
        case 'diamonds':
          final dy = ((q.y + sec * 0.045 * q.v) % 1.1) * h;
          final ds = 4 + q.s * 7;
          canvas.save();
          canvas.translate(q.x * w, dy);
          canvas.rotate(sin(sec * q.v + ph) * 0.5);
          p.color = dot.withValues(alpha: 0.4 + 0.45 * (0.5 + 0.5 * sin(sec * 3 * q.v + ph)));
          canvas.drawPath(
              Path()
                ..moveTo(-ds * 0.6, -ds * 0.6)
                ..lineTo(ds * 0.6, -ds * 0.6)
                ..lineTo(ds, -ds * 0.1)
                ..lineTo(0, ds)
                ..lineTo(-ds, -ds * 0.1)
                ..close(),
              p);
          p.color = Colors.white.withValues(alpha: 0.6);
          canvas.drawCircle(Offset(-ds * 0.3, -ds * 0.25), ds * 0.16, p);
          canvas.restore();
          break;
        case 'moonsea':
          p.color = Colors.white.withValues(alpha: 0.2 + 0.6 * (0.5 + 0.5 * sin(sec * 2 * q.v + ph)));
          canvas.drawCircle(Offset(q.x * w, q.y * h * 0.62), 0.7 + q.s * 1.3, p);
          break;
        case 'aurora':
          p.color = Colors.white.withValues(alpha: 0.2 + 0.5 * (0.5 + 0.5 * sin(sec * 2 * q.v + ph)));
          canvas.drawCircle(Offset(q.x * w, q.y * h), 0.6 + q.s * 1.2, p);
          break;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ThemePainter o) => true;
}

/// Room themes page: live previews; the room owner taps one to set it for everyone.
class RoomThemesPage extends StatelessWidget {
  final String roomId;
  final String current;
  final bool canSet;
  const RoomThemesPage({super.key, required this.roomId, required this.current, required this.canSet});

  Future<void> _set(BuildContext context, String id) async {
    if (!canSet) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Only the room owner and supervisors can change the theme')));
      return;
    }
    // the room changes at once; when the server does not take it, he is told (before: the page just stood there)
    final msg = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    try {
      await Cloud.db.collection('rooms').doc(roomId).update({'theme': id}).timeout(const Duration(seconds: 12));
    } catch (_) {
      msg.showSnackBar(const SnackBar(content: Text('Theme not saved - the server is not answering right now. Please try again later.')));
    }
  }

  /// own picture (everybody) or own GIF (VIP6+ / SVIP) as the room background
  Future<void> _custom(BuildContext context, bool gif) async {
    void say(String t) {
      if (context.mounted) ScaffoldMessenger.of(context)..hideCurrentSnackBar()..showSnackBar(SnackBar(content: Text(t)));
    }

    if (!canSet) return say('Only the room owner and supervisors can change the theme');
    if (gif && !Me.canGif) return say('A moving (GIF) theme opens at VIP6 or any SVIP');
    Uint8List? out;
    var stills = const <Uint8List>[];
    if (gif) {
      final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['gif'], withData: true);
      final d = r?.files.single.bytes;
      if (d == null) return;
      if (d.length > 40 * 1024 * 1024) return say('GIF too big (max 40 MB)');
      say('Making your theme...');
      stills = await gifStills(d);
      out = d.length <= 600 * 1024 ? d : await movingSmall(d, 600 * 1024, square: false, maxW: 420) ?? await compute(gifWhole, (d, 600 * 1024));
    } else {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 92);
      if (x == null || !context.mounted) return;
      final cut = await cropPicture(context, await x.readAsBytes(), aspect: 0.5, outWidth: 720);
      if (cut == null) return;
      say('Making your theme...');
      out = await compute(photoJpeg, (cut, 720, 320 * 1024));
    }
    if (out == null) return say(gif ? 'This GIF is too long - try a shorter one' : 'This picture could not be used - try another one');
    for (final p in stills.isEmpty ? [out] : stills) {
      if (!context.mounted || !await pictureIsClean(context, p, where: 'room theme')) return;
    }
    try {
      final room = Cloud.db.collection('rooms').doc(roomId);
      await room.collection('bg').doc('now').set({'pic': base64Encode(out), 'by': Me.shownId, 'at': FieldValue.serverTimestamp()}).timeout(const Duration(seconds: 25));
      await room.update({'theme': 'custom:${DateTime.now().millisecondsSinceEpoch}'}).timeout(const Duration(seconds: 12));
      if (context.mounted) Navigator.pop(context);
    } catch (_) {
      say('Not saved - no answer from the server, try again');
    }
  }

  void _pickCustom(BuildContext context) => showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xFF1C1826),
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Padding(padding: EdgeInsets.all(14), child: Text('My own room theme', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900))),
            ListTile(
              leading: const Icon(Icons.photo_rounded, color: Color(0xFFF5C04A)),
              title: const Text('Photo from my gallery'),
              onTap: () {
                Navigator.pop(c);
                _custom(context, false);
              },
            ),
            ListTile(
              leading: Icon(Me.canGif ? Icons.gif_box_rounded : Icons.lock_rounded, color: const Color(0xFFF5C04A)),
              title: const Text('Moving GIF'),
              subtitle: const Text('VIP6+ and every SVIP'),
              onTap: () {
                Navigator.pop(c);
                _custom(context, true);
              },
            ),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF110D18),
        appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Room Theme')),
        body: GridView.count(
          crossAxisCount: 2,
          padding: const EdgeInsets.all(12),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.72,
          children: [
            GestureDetector(
              onTap: () => _pickCustom(context),
              child: _card('Custom', current.startsWith('custom:'),
                  const DecoratedBox(
                      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7A2CFF), Color(0xFF0A8DFF), Color(0xFF00B7A8)])),
                      child: Center(child: Icon(Icons.add_photo_alternate_rounded, size: 54, color: Colors.white)))),
            ),
            GestureDetector(
              onTap: () => _set(context, ''),
              child: _card('Default', current.isEmpty, const ColoredBox(color: Color(0xFF2A2236), child: Center(child: Icon(Icons.palette_rounded, size: 40)))),
            ),
            for (final t in kRoomThemes)
              GestureDetector(
                onTap: () => _set(context, t.id),
                child: _card(kVibe ? (const {'pinkglam': 'Blue Glam', 'blossom': 'Ice Blossom', 'sakura': 'Blue Sakura', 'rosewine': 'Royal Ribbon', 'candy': 'Sky Cloud'}[t.id] ?? t.name) : t.name, current == t.id, ThemeAnim(theme: t, count: 30)),
              ),
          ],
        ),
      );

  Widget _card(String name, bool on, Widget preview) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? const Color(0xFFF5C04A) : Colors.white12, width: on ? 2.5 : 1),
        ),
        child: Stack(children: [
          Positioned.fill(child: preview),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              color: Colors.black45,
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (on) const Icon(Icons.check_circle_rounded, color: Color(0xFFF5C04A), size: 16),
                if (on) const SizedBox(width: 4),
                Text(name, style: const TextStyle(fontWeight: FontWeight.w900)),
              ]),
            ),
          ),
        ]),
      );
}
