import 'flavor.dart';
// CP (couple / brother / sister / best friend) effects: celebration when a CP is made,
// a beating heart between the two pictures, and a CP tag next to the name in chat.
import 'dart:math';

import 'package:flutter/material.dart';

import 'cplevel.dart';
import 'cplevelui.dart' show CpSteps;
import 'cplist.dart' show cpOfTwo;
import 'svga.dart';
import 'ui.dart';
import 'lightloop.dart';

/// type -> [main colour, second colour, svga played behind]
const kCpLook = <String, List<Object>>{
  'Couple': [Color(0xFFFF4F8B), Color(0xFFFFB3C7), 'gift_fx_hearts'],
  'Brother': [Color(0xFF3D8BFF), Color(0xFF9CC7FF), 'party_trophy'],
  'Sister': [Color(0xFFC04BE0), Color(0xFFF0B3FF), 'party_bouquet'],
  'Best Friend': [Color(0xFF2FC24A), Color(0xFFB6F5A6), 'party_confetti'],
  'Cousin': [Color(0xFFFFB13D), Color(0xFFFFE0A6), 'party_giftbox'],
  'Relative': [Color(0xFF9B6BFF), Color(0xFFD9C8FF), 'party_lantern'],
};

List<Object> cpLook(String type) => kCpLook[type] ?? kCpLook['Couple']!;

/// Big CP celebration: both pictures in a glowing heart, hearts flying up, names and the CP type.
void showCpCelebration(BuildContext context, String me, String partner, String type) {
  showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (c) => GestureDetector(
      onTap: () => Navigator.pop(c),
      child: Material(color: Colors.transparent, child: _CpShow(me: me, partner: partner, type: type)),
    ),
  );
}

class _CpShow extends StatefulWidget {
  final String me, partner, type;
  const _CpShow({required this.me, required this.partner, required this.type});
  @override
  State<_CpShow> createState() => _CpShowState();
}

class _CpShowState extends State<_CpShow> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  final rnd = Random(7);
  late final hearts = List.generate(22, (i) => [rnd.nextDouble(), rnd.nextDouble(), 0.5 + rnd.nextDouble()]);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = cpLook(widget.type);
    final c1 = look[0] as Color, c2 = look[1] as Color;
    final w = MediaQuery.of(context).size.width;
    return Stack(alignment: Alignment.center, children: [
      Positioned.fill(child: IgnorePointer(child: SvgaView(look[2] as String))),
      // hearts flying up
      AnimatedBuilder(
        animation: a,
        builder: (_, __) => CustomPaint(size: Size(w, MediaQuery.of(context).size.height), painter: _Hearts(a.value, hearts, c1, c2)),
      ),
      Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final beat = 1 + 0.06 * sin(a.value * 2 * pi * 2).abs();
            return Transform.scale(
              scale: beat,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(80),
                  gradient: SweepGradient(colors: [c1, c2, c1, c2, c1], transform: GradientRotation(a.value * 2 * pi)),
                  boxShadow: [BoxShadow(color: c1.withValues(alpha: 0.6), blurRadius: 30)],
                ),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(70), color: const Color(0xEE1A1024)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Avatar(widget.me, size: 78),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(widget.type == 'Couple' ? Icons.favorite_rounded : Icons.handshake_rounded, color: c1, size: 40),
                    ),
                    Avatar(widget.partner, size: 78),
                  ]),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        ShaderMask(
          shaderCallback: (r) => LinearGradient(colors: [c2, Colors.white, c1]).createShader(r),
          child: Text('${widget.me}  &  ${widget.partner}',
              style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(gradient: LinearGradient(colors: [c1, c2]), borderRadius: BorderRadius.circular(20)),
          child: Text('${widget.type} CP', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15)),
        ),
        const SizedBox(height: 14),
        const Text('Tap anywhere to close', style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]),
    ]);
  }
}

class _Hearts extends CustomPainter {
  final double t;
  final List<List<double>> h;
  final Color c1, c2;
  _Hearts(this.t, this.h, this.c1, this.c2);
  @override
  void paint(Canvas c, Size s) {
    for (final x in h) {
      final p = (t * x[2] + x[1]) % 1;
      final pos = Offset(s.width * x[0] + 18 * sin((p + x[1]) * 6), s.height * (1 - p));
      final r = 6 + 8 * x[2];
      final col = Color.lerp(c1, c2, x[1])!.withValues(alpha: (1 - p) * 0.9);
      final path = Path()
        ..moveTo(pos.dx, pos.dy + r)
        ..cubicTo(pos.dx - r * 2, pos.dy - r * 0.4, pos.dx - r * 0.6, pos.dy - r * 1.6, pos.dx, pos.dy - r * 0.5)
        ..cubicTo(pos.dx + r * 0.6, pos.dy - r * 1.6, pos.dx + r * 2, pos.dy - r * 0.4, pos.dx, pos.dy + r);
      c.drawPath(path, Paint()..color = col);
    }
  }

  @override
  bool shouldRepaint(_Hearts o) => true;
}

/// A beating heart (or hands) between two CP pictures, in the CP's colour.
class CpHeart extends StatefulWidget {
  final String type;
  final double size;
  const CpHeart({super.key, required this.type, this.size = 22});
  @override
  State<CpHeart> createState() => _CpHeartState();
}

class _CpHeartState extends State<CpHeart> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 900))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = cpLook(widget.type)[0] as Color;
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) => Transform.scale(
        scale: 1 + 0.25 * sin(a.value * pi),
        child: Icon(widget.type == 'Couple' ? Icons.favorite_rounded : Icons.handshake_rounded,
            color: c, size: widget.size, shadows: [Shadow(color: c, blurRadius: 10)]),
      ),
    );
  }
}

/// Small shiny "CP ♥ name" tag for chat / profile.
Widget cpTag(String partner, String type, {double size = 11, int level = 1}) {
  final look = cpLook(type);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      gradient: LinearGradient(colors: [cpTint(look[0] as Color, type, level), cpTint(look[1] as Color, type, level)]),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text('CP ${type == 'Couple' ? '\u2665' : '\u2726'} $partner',
        style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w900)),
  );
}

/// The owner's moving CP designs between two mics (28 Dec). They are light animated pictures: no clock of our own,
/// a picture that is not on the screen does not move. tools/make_cp_seats.py makes them from his GIF, videos and picture.
const kCpSeatArt = <String, String>{
  'Couple': 'cpseat_crystal', // crystal hearts, arrow and butterflies (owner 1 Jan); the hugging couple is the bought Couple Heart
  'Brother': 'cpseat_brothers', // his winged handshake, growing green stars, a flag with the CP level (owner 1 Jan)
  'Best Friend': 'cpseat_friend', // handshake badge with the shield
  'Cousin': 'cpseat_ruby', // ruby heart with the arrow
  'Sister': 'cpseat_wings', // pink heart with wings
  'Relative': 'cpseat_wings',
};

/// The CP of the people on mic [i] and mic [i] + 1: (type, name, name), or null.
/// Owner 28 Dec: a CP design runs only while the two sit on mics right next to each other, and nowhere else in the room.
/// The last mic of a row and the first of the next row are not next to each other.
(String, Map<String, dynamic>, Map<String, dynamic>)? cpBetween(List<Map<String, dynamic>?> seats, int i, int nSeats, String myUid) {
  final perRow = nSeats <= 20 ? 5 : 6;
  if (i < 0 || i + 1 >= nSeats || i + 1 >= seats.length || (i + 1) % perRow == 0) return null;
  final a = seats[i], b = seats[i + 1];
  // a hidden owner's mic looks empty to everybody else, so no design may show that he sits there
  bool here(Map<String, dynamic>? d) => d != null && d['uid'] != null && (d['ghost'] != true || d['uid'] == myUid);
  if (!here(a) || !here(b)) return null;
  if ('${a!['name'] ?? ''}'.isEmpty || '${b!['name'] ?? ''}'.isEmpty) return null;
  final type = cpOfTwo(a, b);
  return type == null ? null : (type, a, b);
}

/// cpseat_couple: width / height of the picture, and width of the picture / width of the heart in its middle
const kCpCoupleShape = 563 / 267, kCpCoupleHeart = 563 / 138;

/// one of the two on the mics (or on the profile) has the bought Couple Heart on (myTags 'cpArt', cpcouple.dart)
bool cpCoupleOn(Map<String, dynamic>? a, Map<String, dynamic>? b) => a?['cpArt'] == 'couple' || b?['cpArt'] == 'couple';

/// The moving design of a CP type, [w] wide: on the mics and on the CP card of a profile the very same one.
/// [couple] = a Love CP with the Couple Heart; no other type has a second design.
class CpArt extends StatelessWidget {
  final String type;
  final double w;
  final bool couple;
  final int? level; // its colour, its sparks, butterflies and roses (cplevel.dart), and the number on the flag of a Brother CP; null = not known here, a star instead
  const CpArt({super.key, required this.type, required this.w, this.couple = false, this.level});

  @override
  Widget build(BuildContext context) {
    final c = couple && type == 'Couple', lv = level ?? 1;
    Widget extras(bool back) => Transform.translate(
        offset: Offset(0, c ? w * (193 - 133.5) / 563 : 0),
        child: CpExtras(level: lv, low: c, back: back, u: c ? w / 1.32 : type == 'Couple' || type == 'Brother' ? w / 1.36 : w / .8));
    Widget art() => Image.asset('assets/${c ? 'cpseat_couple' : kCpSeatArt[type] ?? kCpSeatArt['Couple']!}.webp',
        width: w, height: c ? w / kCpCoupleShape : w, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => const SizedBox());
    return IgnorePointer(
      child: RepaintBoundary(
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          if (lv >= 20) extras(true),
          cpTinted(type, lv, art()),
          // the two people in the Couple Heart keep their own colours
          if (c && cpTier(lv) > 0) ClipPath(clipper: const _CoupleOnly(), child: art()),
          if (type == 'Brother')
            Transform.translate(
              offset: Offset(0, w * 0.221), // the middle of the flag
              child: level == null
                  ? Icon(Icons.star_rounded, size: w * 0.1, color: const Color(0xFFEFFFF0))
                  : SizedBox(
                      width: w * 0.105,
                      height: w * 0.085,
                      child: FittedBox(
                          child: Text('$lv',
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(color: Color(0xFFEFFFF0), fontFamily: 'serif', fontWeight: FontWeight.w900, height: 1, shadows: [Shadow(color: Color(0xCC00320F), blurRadius: 2)])))),
            ),
          if (lv > 1) extras(false),
        ]),
      ),
    );
  }
}

/// where the two people are in assets/cpseat_couple.webp (563 x 267)
class _CoupleOnly extends CustomClipper<Path> {
  const _CoupleOnly();
  @override
  Path getClip(Size s) {
    final k = s.width / 563;
    return Path()
      ..moveTo(224 * k, 132 * k)
      ..quadraticBezierTo(252 * k, 112 * k, 283 * k, 138 * k)
      ..quadraticBezierTo(314 * k, 112 * k, 342 * k, 132 * k)
      ..lineTo(336 * k, 190 * k)
      ..lineTo(308 * k, 220 * k)
      ..lineTo(262 * k, 220 * k)
      ..lineTo(230 * k, 190 * k)
      ..close();
  }

  @override
  bool shouldReclip(_CoupleOnly o) => false;
}

/// on the mics: a little bigger with every CP level, never more than it was at level 10 before
class CpSeatArt extends StatelessWidget {
  final String type;
  final int level;
  final double seat; // size of one mic
  final double? col; // from the middle of one mic to the middle of the next
  final bool couple;
  final double? faceL, faceR; // how wide the two round pictures are (smaller in some frames); null = as without a frame
  const CpSeatArt({super.key, required this.type, required this.level, required this.seat, this.col, this.couple = false, this.faceL, this.faceR});

  @override
  Widget build(BuildContext context) {
    final lv = 1 + 9 * (level.clamp(1, kCpTop) - 1) / (kCpTop - 1);
    if (couple && type == 'Couple') {
      // owner 2 Jan: the Couple Heart in the middle between the two, never over a picture (behind them where it is wider than
      // the gap); its heartbeat lines run in front of both pictures, a small golden heart circles above it
      final w = seat * (0.44 + 0.002 * lv) * kCpCoupleHeart, up = w * (193 - 133.5) / 563; // the mics' middle is at 193 of 267
      return Transform.translate(
          offset: Offset(0, -up),
          child: ClipPath(
              clipper: _BesideFaces(seat * 0.42, (col ?? seat / 0.84) / 2, up),
              child: CpArt(type: type, couple: true, level: level, w: w)));
    }
    if (type == 'Couple') return CpArt(type: type, level: level, w: seat * (1.34 + 0.012 * lv)); // the hearts sit between the two mics, the heartbeat line runs low over both, under the faces
    // owner 2 Jan: every CP but Love a little smaller and BEHIND the two pictures: seen in the gap between them, covering nobody
    final half = (col ?? seat / 0.84) / 2;
    return ClipPath(
        clipper: _BehindFaces((faceL ?? seat * 0.84) / 2, (faceR ?? seat * 0.84) / 2, half),
        child: CpArt(type: type, level: level, w: seat * ((type == 'Brother' ? 1.14 : type == 'Best Friend' ? 0.63 : 0.58) + 0.007 * lv)));
  }
}

/// the Couple Heart without what of the HEART lies on two round pictures (radius [r], [half] left and right of the middle,
/// [down] below it); the heartbeat lines left and right of it stay whole
class _BesideFaces extends CustomClipper<Path> {
  final double r, half, down;
  const _BesideFaces(this.r, this.half, this.down);
  @override
  Path getClip(Size s) {
    final m = s.center(Offset(0, down));
    final faces = Path()
      ..addOval(Rect.fromCircle(center: m.translate(-half, 0), radius: r))
      ..addOval(Rect.fromCircle(center: m.translate(half, 0), radius: r));
    // the heart in assets/cpseat_couple.webp (563 x 267), from under the golden heart down to just above the line
    final heart = Path()..addRect(Rect.fromLTRB(s.width * 210 / 563, s.height * 100 / 267, s.width * 352 / 563, s.height * 166 / 267)); // below that the picture itself leaves it out softly
    return Path.combine(PathOperation.difference, Path()..addRect((Offset.zero & s).inflate(s.width)), Path.combine(PathOperation.intersect, faces, heart));
  }

  @override
  bool shouldReclip(_BesideFaces o) => o.r != r || o.half != half || o.down != down;
}

/// everything but two round pictures (radius [l] and [r], [half] left and right of the middle): what is clipped with it
/// looks as if it lay behind them
class _BehindFaces extends CustomClipper<Path> {
  final double l, r, half;
  const _BehindFaces(this.l, this.r, this.half);
  @override
  Path getClip(Size s) {
    final m = s.center(Offset.zero);
    return Path.combine(
        PathOperation.difference,
        Path()..addRect((Offset.zero & s).inflate(s.width)),
        Path()
          ..addOval(Rect.fromCircle(center: m.translate(-half, 0), radius: l))
          ..addOval(Rect.fromCircle(center: m.translate(half, 0), radius: r)));
  }

  @override
  bool shouldReclip(_BehindFaces o) => o.l != l || o.r != r || o.half != half;
}

/// What a CP looks like in a room, for the CP page and the Store (owner 1 Jan: people must see which animation is in
/// a CP before they take it): my picture and an empty one on two mics, the real moving design between them.
class CpDemo extends StatelessWidget {
  final String type, name, pic;
  final double seat;
  final bool couple;
  final int level;
  const CpDemo({super.key, required this.type, required this.name, this.pic = '', this.seat = 60, this.couple = false, this.level = 1});

  @override
  Widget build(BuildContext context) {
    final c = cpLook(type)[1] as Color;
    final col = seat / 0.84; // the same distance as between the mics of a room
    Widget mic(Widget child) => SizedBox(
        width: col,
        child: Center(
            child: Container(
                width: seat * 0.84, // a picture on a mic is that wide (kSeatPic)
                height: seat * 0.84,
                decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFF2A1840), border: Border.all(color: c.withValues(alpha: 0.9), width: 1.5)),
                child: ClipOval(child: child))));
    return IgnorePointer(
      child: SizedBox(
        width: col * 2,
        height: seat * 1.35,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Row(children: [
            mic(Avatar(name, pic: pic, size: seat * 0.84, ring: false)),
            mic(Icon(Icons.person_rounded, size: seat * 0.6, color: Colors.white54)),
          ]),
          CpSeatArt(type: type, level: level, seat: seat, couple: couple),
        ]),
      ),
    );
  }
}

/// The same, big: opens from the CP page and from a card in the Store. [make] = the button under it (none = only look).
void showCpDemo(BuildContext context, {required String type, required String name, String pic = '', String? button, VoidCallback? make, bool couple = false}) {
  final c1 = cpLook(type)[0] as Color, c2 = cpLook(type)[1] as Color;
  showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (d) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(colors: [Color.lerp(c1, const Color(0xFF120A18), 0.55)!, const Color(0xFF120A18)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
          border: Border.all(color: c2, width: 1.4),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(couple ? 'Couple Heart' : '$type CP', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
          const SizedBox(height: 18),
          FittedBox(child: CpDemo(type: type, name: name, pic: pic, seat: 124, couple: couple)),
          const SizedBox(height: 14),
          const Text('Moves between you two while you sit on mics side by side', textAlign: TextAlign.center, style: TextStyle(color: kSub, fontSize: 13)),
          if (!kVibe) ...[const SizedBox(height: 12), CpSteps(type: type, couple: couple, lv: 0)],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: TextButton(onPressed: () => Navigator.pop(d), child: const Text('Close', style: TextStyle(color: Colors.white)))),
            if (make != null)
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: kGold),
                  onPressed: () {
                    Navigator.pop(d);
                    make();
                  },
                  child: Text(button ?? 'Make CP', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                ),
              ),
          ]),
        ]),
      ),
    ),
  );
}
