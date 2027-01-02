// 100+ more gifts (owner 20 Dec): from a 4-coin Lollipop up to a 1,000,000-coin Legend gift.
// Every gift is a real 3D picture (Microsoft Fluent 3D, MIT, downloaded by the build into assets/f3d)
// with its OWN show: 14 motion styles x 10 colour sets, never the same pair twice; the bigger the
// price, the longer, bigger and richer the show (more particles, light rays, shockwaves, screen glow).
import 'dart:math';

import 'package:flutter/material.dart';

import 'f3d_list.dart';
import 'gifts_more.dart';
import 'ownerplus.dart' show AppCfg;
import 'ui.dart' show Gift;

/// cheap -> expensive. [slug, name]
const _kOrder = <List<String>>[
  ['lollipop', 'Lollipop'], ['candy', 'Candy'], ['rose', 'Red Rose'], ['balloon', 'Balloon'], ['cookie', 'Cookie'],
  ['ice_cream', 'Ice Cream'], ['doughnut', 'Doughnut'], ['cherries', 'Cherries'], ['strawberry', 'Strawberry'], ['tulip', 'Tulip'],
  ['cherry_blossom', 'Cherry Blossom'], ['hibiscus', 'Hibiscus'], ['sunflower', 'Sunflower'], ['four_leaf_clover', 'Clover'],
  ['mushroom', 'Magic Mushroom'], ['hot_beverage', 'Hot Coffee'], ['watermelon', 'Watermelon'], ['pizza', 'Pizza'],
  ['chocolate_bar', 'Chocolate'], ['cupcake', 'Cupcake'], ['shortcake', 'Strawberry Cake'], ['thumbs_up', 'Thumbs Up'],
  ['clapping_hands', 'Applause'], ['waving_hand', 'Hello'], ['folded_hands', 'Thank You'], ['flexed_biceps', 'Strong'],
  ['love-you_gesture', 'Love You'], ['heart_hands', 'Heart Hands'], ['face_blowing_a_kiss', 'Flying Kiss'],
  ['kissing_face', 'Kiss'], ['kissing_face_with_closed_eyes', 'Sweet Kiss'], ['kiss_mark', 'Lipstick Kiss'],
  ['smiling_face_with_heart-eyes', 'Heart Eyes'], ['smiling_face_with_hearts', 'In Love'], ['star-struck', 'Star Struck'],
  ['partying_face', 'Party Face'], ['hugging_face', 'Big Hug'], ['smiling_face_with_sunglasses', 'Cool Boss'],
  ['cowboy_hat_face', 'Cowboy'], ['nerd_face', 'Genius'], ['money-mouth_face', 'Money Face'], ['smiling_face_with_halo', 'Angel'],
  ['ghost', 'Ghost'], ['hatching_chick', 'Chick'], ['penguin', 'Penguin'], ['rabbit_face', 'Bunny'], ['koala', 'Koala'],
  ['fox', 'Fox'], ['owl', 'Owl'], ['bear', 'Bear'], ['panda', 'Panda'], ['sloth', 'Sloth'], ['smiling_cat_with_heart-eyes', 'Love Cat'],
  ['kissing_cat', 'Kiss Cat'], ['butterfly', 'Butterfly'], ['dove', 'Peace Dove'], ['bubbles', 'Bubbles'], ['dizzy', 'Dizzy Star'],
  ['pink_heart', 'Pink Heart'], ['orange_heart', 'Orange Heart'], ['yellow_heart', 'Yellow Heart'], ['green_heart', 'Green Heart'],
  ['blue_heart', 'Blue Heart'], ['light_blue_heart', 'Sky Heart'], ['purple_heart', 'Purple Heart'], ['white_heart', 'White Heart'],
  ['black_heart', 'Black Heart'], ['red_heart', 'Red Heart'], ['two_hearts', 'Two Hearts'], ['revolving_hearts', 'Spinning Hearts'],
  ['growing_heart', 'Growing Heart'], ['beating_heart', 'Beating Heart'], ['heart_with_arrow', 'Cupid Arrow'],
  ['heart_with_ribbon', 'Heart Gift'], ['love_letter', 'Love Letter'], ['heart_exclamation', 'Heart Shout'],
  ['heart_decoration', 'Heart Charm'], ['cupid', 'Cupid'], ['teddy_bear', 'Teddy Bear'], ['bouquet', 'Bouquet'],
  ['birthday_cake', 'Birthday Cake'], ['party_popper', 'Party Popper'], ['wrapped_gift', 'Surprise Box'], ['ribbon', 'Golden Ribbon'],
  ['tropical_drink', 'Tropical Drink'], ['clinking_glasses', 'Cheers'], ['bottle_with_popping_cork', 'Champagne'],
  ['sparkler', 'Sparkler'], ['fireworks', 'Fireworks'], ['sparkles', 'Sparkles'], ['star', 'Star'], ['glowing_star', 'Glowing Star'],
  ['shooting_star', 'Shooting Star'], ['crescent_moon', 'Moon'], ['sun', 'Sun'], ['rainbow', 'Rainbow'], ['comet', 'Comet'],
  ['fire', 'Fire'], ['hundred_points', '100 Points'], ['sparkling_heart', 'Sparkling Heart'], ['heart_on_fire', 'Heart on Fire'],
  ['coin', 'Gold Coin'], ['money_with_wings', 'Flying Money'], ['money_bag', 'Money Bag'], ['sports_medal', 'Medal'],
  ['1st_place_medal', 'Gold Medal'], ['trophy', 'Trophy'], ['ring', 'Diamond Ring'], ['diamond_with_a_dot', 'Blue Diamond'],
  ['gem_stone', 'Gem Stone'], ['crystal_ball', 'Crystal Ball'], ['magic_wand', 'Magic Wand'], ['peacock', 'Peacock'],
  ['swan', 'Swan'], ['dolphin', 'Dolphin'], ['spouting_whale', 'Whale'], ['unicorn', 'Unicorn'], ['lion', 'Lion'],
  ['tiger_face', 'Tiger'], ['dragon', 'Dragon'], ['carousel_horse', 'Carousel'], ['ferris_wheel', 'Ferris Wheel'],
  ['speedboat', 'Speedboat'], ['racing_car', 'Racing Car'], ['helicopter', 'Helicopter'], ['airplane', 'Airplane'],
  ['rocket', 'Rocket'], ['flying_saucer', 'UFO'], ['castle', 'Castle'], ['crown', 'Crown'],
];

int _nice(double v) {
  if (v < 10) return v.round();
  final steps = [10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000];
  for (final s in steps.reversed) {
    if (v >= s * 10) return ((v / s).round() * s) - (s >= 100 ? 1 : 0); // 1999, 4999 ... like other apps
  }
  return v.round();
}

/// price of the i-th gift: 4 coins at the start, 1,000,000 at the very end (rises smoothly)
int _priceAt(int i) {
  if (i == _kOrder.length - 1) return 1000000;
  final t = i / (_kOrder.length - 1);
  return max(4, _nice(4 * pow(250000, t).toDouble()));
}

String _tabFor(int price) => price >= 100000 ? 'Mega' : (price >= 2000 ? 'Luxury' : 'Popular');

String _title(int price, String name) => price >= 500000
    ? 'Legend $name'
    : (price >= 100000 ? 'Royal $name' : name);

/// slug -> its own show (style, palette, power 0..1)
final Map<String, (int, int, double)> kGift3dLook = {};

/// the new gifts, only the ones whose 3D picture really came with the build
final List<Gift> kMoreGifts = () {
  final have = kF3d.toSet();
  final out = <Gift>[];
  for (var i = 0; i < _kOrder.length; i++) {
    final slug = _kOrder[i][0];
    final price = _priceAt(i);
    kGift3dLook[slug] = (i % 14, (i ~/ 14 + i * 3) % 10, i / (_kOrder.length - 1));
    if (have.isNotEmpty && !have.contains(slug)) continue;
    // emoji (3D emoji picture) gifts are no longer sold (owner 21 Dec); kept as 'Old' so old chat lines still show
    out.add(Gift(_title(price, _kOrder[i][1]), 'f3d/$slug', price, 'Old'));
  }
  // 500+ more 3D gifts in their own tabs (lib/gifts_more.dart), each with its own show
  for (var i = 0; i < kGiftsMore2.length; i++) {
    final g = kGiftsMore2[i];
    final slug = g[0] as String;
    final price = g[2] as int;
    kGift3dLook[slug] = ((i * 5) % 14, (i * 3 + 1) % 10, (log(price + 1) / log(1000000)).clamp(0.0, 1.0));
    if (have.isNotEmpty && !have.contains(slug)) continue;
    out.add(Gift(g[1] as String, 'f3d/$slug', price, 'Old')); // emoji gifts not sold any more
  }
  // HIS gift videos (green-screen MP4s -> see-through moving pictures), first in the panel.
  // Prices, owner 28 Dec: Exclusive goes up in steps of 1 lakh, the better the gift the dearer and the bigger its show.
  // To change a price: only the number here.
  out.insertAll(0, const [
    // cheapest first, the big lion last (owner 28 Dec)
    Gift('Silver Vintage Car', 'ga_vintagecar', 100000, 'Exclusive'),
    Gift('Phoolon Wali Gaari', 'ga_rosecar', 100000, 'Exclusive'), // our own film (1 Jan): roses fly out of the car and become a heart, "I Love You"
    Gift('Red Sports Car', 'ga_redsports', 200000, 'Exclusive'),
    Gift('Black SUV', 'ga_blacksuv', 300000, 'Exclusive'),
    Gift('White Luxury Sedan', 'ga_sedan', 400000, 'Exclusive'),
    Gift('Golden Fighter Jet', 'ga_goldjet', 400000, 'Exclusive'), // our own film (28 Dec): one jet; both prices are the owner's
    Gift('Blue Sports Car', 'ga_bluesports', 500000, 'Exclusive'),
    Gift('Golden Rocket', 'ga_goldrocket', 500000, 'Exclusive'), // our own film after his GIF (28 Dec): fire, space, the earth, a star
    Gift('Fire Tiger', 'ga_firetiger', 600000, 'Exclusive'),
    Gift('Royal Fighter Jet', 'ga_royaljet', 600000, 'Exclusive'), // our own film (28 Dec): three jets
    Gift('Lion', 'ga_lion', 700000, 'Exclusive'),
    Gift('Helicopter', 'ga_helicopter', 800000, 'Exclusive'), // changed places with the tiger (owner 28 Dec)
    Gift('Crown Black Luxury', 'ga_crownluxury', 900000, 'Exclusive'),
    Gift('Roaring Lion', 'ga_roarlion', 1000000, 'Exclusive'), // whole screen, for everybody in the app, with its own roar
    // our own 11 whole-screen films (29 Dec), each with its own sound; the owner wants them small: 5,000 to 50,000. "Love You" stands on the first six
    Gift('Red Kiss', 'ga_redkiss', 5000, 'Couple'),
    Gift('Do Dil Ek Teer', 'ga_loveheart', 10000, 'Couple'),
    Gift('Heart Balloon', 'ga_loveballoon', 15000, 'Couple'),
    Gift('Love Lock', 'ga_lovelock', 20000, 'Couple'),
    Gift('Love Swans', 'ga_loveswans', 20000, 'Couple'),
    Gift('Diamond Ring', 'ga_diamondring', 25000, 'Couple'),
    Gift('Treasure Chest', 'ga_treasurechest', 30000, 'Luxury'),
    Gift('Royal Crown', 'ga_royalcrown', 35000, 'Luxury'),
    Gift('Royal Ship', 'ga_royalship', 40000, 'Luxury'),
    Gift('Dream Castle', 'ga_dreamcastle', 45000, 'Luxury'),
    Gift('Fire Phoenix', 'ga_firephoenix', 50000, 'Luxury'),
    Gift('Parrot', 'ga_parrot', 14999, 'Popular'),
    Gift('Golden Rose', 'ga_goldrose', 4999, 'Popular'),
    Gift('Paper Airplane', 'ga_airplane', 2999, 'Popular'),
    Gift('Heart Burst', 'ga_heartburst', 2999, 'Popular'),
    Gift('Rose Bloom', 'ga_rosebloom', 1999, 'Popular'),
  ]);
  // Lucky (owner 2 Jan): only the 11 golden ones after his picture 6112; may win
  // back 2x ... 500x. ('Golden Rose' is the name of ga_goldrose, and lines look gifts up by name: this one is 'Golden Rose Bud'.)
  for (final l in const [
    ['lk_peacock', 'Peacock Feather', 10], ['lk_star', 'Lucky Star', 20], ['lk_clover', 'Lucky Clover', 50], ['lk_bell', 'Lucky Bell', 50],
    ['lk_cat', 'Lucky Cat', 50], ['lk_moon', 'Lucky Moon', 70], ['lk_diamond', 'Lucky Diamond', 100], ['lk_rose', 'Golden Rose Bud', 200],
    ['lk_orb', 'Lucky Orb', 300], ['lk_heart', 'Lucky Heart', 399], ['lk_lamp', 'Magic Lamp', 999],
  ]) {
    out.add(Gift(l[1] as String, l[0] as String, l[2] as int, 'Lucky'));
  }
  // his 13 golden gifts of 28 Dec, in Lucky until 2 Jan: ordinary gifts now, same names and prices (lines look them up by name)
  for (final l in const [
    ['lk_feather', 'Royal Feather', 10], ['lk_leaf', 'Clover Charm', 50], ['lk_jbell', 'Jingle Bell', 50],
    ['lk_crescent', 'Crescent Star', 70], ['lk_butterfly', 'Lucky Butterfly', 99], ['lk_smile', 'Smiling Star', 100],
    ['lk_fish', 'Lucky Fish', 199], ['lk_horseshoe', 'Lucky Horseshoe', 200], ['lk_lantern', 'Lucky Lantern', 299],
    ['lk_coin', 'Clover Coin', 300], ['lk_key', 'Lucky Key', 399], ['lk_emerald', 'Emerald Cup', 499], ['lk_sack', 'Lucky Sack', 999],
  ]) {
    out.add(Gift(l[1] as String, l[0] as String, l[2] as int, 'Popular'));
  }
  // (the recoloured 3D lucky gifts looked fake - removed; only his own golden lucky gifts stay)
  return out;
}();

bool isGift3d(Gift g) => g.pic.startsWith('f3d/') && g.tab != 'Lucky'; // lucky ones fly as a line + big count

/// lucky win: one roll per play. Pays back the play x2 ... x500 now and then; on average about 82%
/// comes back to players (the rest stays with the app).
/// The owner's slider (Games control) sets how much comes back; everybody sees that number on the Lucky tab.
int get luckyPct => ((AppCfg.c['luckyPct'] as num?) ?? 82).toInt().clamp(10, 100);
int luckyRoll(int playCost) {
  final r = Random().nextDouble() * 100000 * 82 / luckyPct;
  int x;
  if (r < 5) {
    x = 500;
  } else if (r < 55) {
    x = 100;
  } else if (r < 255) {
    x = 50;
  } else if (r < 1755) {
    x = 10;
  } else if (r < 5755) {
    x = 5;
  } else if (r < 20755) {
    x = 2;
  } else {
    x = 0;
  }
  return playCost * x;
}

const _kPalettes = <List<Color>>[
  [Color(0xFFFFD45E), Color(0xFFFF8A00), Color(0xFFFFF3C4)], // gold
  [Color(0xFFFF4F8B), Color(0xFFFFB3C7), Color(0xFFB0145A)], // rose
  [Color(0xFF40C4FF), Color(0xFF7C4DFF), Color(0xFFE0F7FF)], // ice violet
  [Color(0xFF3DDC97), Color(0xFFB9F6CA), Color(0xFF0F8A5F)], // emerald
  [Color(0xFFB388FF), Color(0xFFFF80AB), Color(0xFF4A148C)], // amethyst
  [Color(0xFFFF5252), Color(0xFFFFD740), Color(0xFF8B0000)], // fire
  [Color(0xFF00E5FF), Color(0xFF1DE9B6), Color(0xFF004D60)], // ocean
  [Color(0xFFFFFFFF), Color(0xFFB0BEC5), Color(0xFF90CAF9)], // platinum
  [Color(0xFFFF6E40), Color(0xFFFFAB40), Color(0xFF6A1B9A)], // sunset
  [Color(0xFFEEFF41), Color(0xFF76FF03), Color(0xFF00C853)], // neon lime
];

/// The full-room show of one 3D gift. Plays once, then [onDone] (the gift then flies to the mics).
class Gift3dShow extends StatefulWidget {
  final Gift gift;
  final VoidCallback onDone;
  const Gift3dShow({super.key, required this.gift, required this.onDone});
  @override
  State<Gift3dShow> createState() => _Gift3dShowState();
}

class _Gift3dShowState extends State<Gift3dShow> with SingleTickerProviderStateMixin {
  late final String slug = widget.gift.pic.substring(4);
  late final (int, int, double) look = kGift3dLook[slug] ?? (0, 0, 0.0);
  late final AnimationController a = AnimationController(
      vsync: this, duration: Duration(milliseconds: (2600 + 3400 * look.$3).round()))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(builder: (_, box) {
          final w = box.maxWidth.isFinite ? box.maxWidth : 360.0;
          final h = box.maxHeight.isFinite ? box.maxHeight : 640.0;
          final img = Image.asset('assets/${widget.gift.pic}.png', fit: BoxFit.contain, gaplessPlayback: true,
              errorBuilder: (_, __, ___) => const SizedBox());
          return AnimatedBuilder(
            animation: a,
            builder: (_, __) {
              final t = a.value;
              final style = look.$1;
              final cols = _kPalettes[look.$2];
              final power = look.$3;
              final size = w * (0.42 + 0.3 * power);
              final fadeOut = t > 0.85 ? (1 - t) / 0.15 : 1.0;
              final (Offset pos, double sc, double rot) = _motion(style, t, Size(w, h), size);
              return Opacity(
                opacity: fadeOut.clamp(0.0, 1.0),
                child: Stack(clipBehavior: Clip.none, children: [
                  // background glow for the big ones
                  if (power > 0.55)
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(colors: [
                            cols[0].withValues(alpha: 0.28 * power * sin(min(1.0, t * 3) * pi / 2)),
                            Colors.black.withValues(alpha: 0.25 * power),
                          ]),
                        ),
                      ),
                    ),
                  Positioned.fill(child: CustomPaint(painter: _FxPainter(style, t, cols, power, pos, size))),
                  Positioned(
                    left: pos.dx - size / 2,
                    top: pos.dy - size / 2,
                    width: size,
                    height: size,
                    child: Transform.rotate(
                      angle: rot,
                      child: Transform.scale(
                        scale: sc,
                        child: DecoratedBox(
                          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                            BoxShadow(color: cols[0].withValues(alpha: 0.55), blurRadius: 30 + 40 * power, spreadRadius: 4),
                          ]),
                          child: img,
                        ),
                      ),
                    ),
                  ),
                ]),
              );
            },
          );
        }),
      );
}

/// where the gift is, how big, how turned - different for every style
(Offset, double, double) _motion(int style, double t, Size s, double size) {
  final c = Offset(s.width / 2, s.height * 0.42);
  final inT = Curves.easeOutBack.transform((t / 0.28).clamp(0.0, 1.0));
  final e = Curves.easeOutCubic.transform((t / 0.3).clamp(0.0, 1.0));
  final bob = sin(t * pi * 6) * 6;
  switch (style % 7) {
    case 0: // pop up from nothing
      return (c + Offset(0, bob), inT, 0);
    case 1: // drop from the top, bounce
      return (Offset(c.dx, -size + (c.dy + size) * Curves.bounceOut.transform((t / 0.4).clamp(0.0, 1.0))), 1, 0);
    case 2: // spin in
      return (c, e, (1 - e) * pi * 4);
    case 3: // rise from the bottom
      return (Offset(c.dx, s.height + size - (s.height + size - c.dy) * e) + Offset(0, bob), 1, 0);
    case 4: // swoop in from the left on a curve
      return (Offset(-size + (c.dx + size) * e, c.dy - sin(e * pi) * s.height * 0.15), 1, (1 - e) * -0.8);
    case 5: // heart-beat pulse
      return (c, inT * (1 + 0.12 * max(0, sin(t * pi * 10))), 0);
    default: // swing like a pendulum
      return (c, inT, sin(t * pi * 5) * 0.35 * (1 - t));
  }
}

class _FxPainter extends CustomPainter {
  final int style;
  final double t, power, size;
  final List<Color> cols;
  final Offset c;
  _FxPainter(this.style, this.t, this.cols, this.power, this.c, this.size);

  static final _r = List.generate(240, (i) => Random(i * 31 + 7).nextDouble());

  @override
  void paint(Canvas cv, Size s) {
    final n = (18 + 90 * power).round();
    final p = Paint();
    switch (style % 14) {
      case 0: // light rays turning behind
      case 7:
        final rays = 12 + (power * 12).round();
        for (var i = 0; i < rays; i++) {
          final a = i / rays * pi * 2 + t * (style == 0 ? 1.5 : -1.5);
          final path = Path()
            ..moveTo(c.dx, c.dy)
            ..lineTo(c.dx + cos(a - 0.06) * s.height, c.dy + sin(a - 0.06) * s.height)
            ..lineTo(c.dx + cos(a + 0.06) * s.height, c.dy + sin(a + 0.06) * s.height)
            ..close();
          cv.drawPath(path, Paint()..color = cols[i % 2].withValues(alpha: 0.12 + 0.1 * power));
        }
        _ring(cv, s, n);
      case 1: // fireworks bursts
      case 8:
        for (var b = 0; b < 3 + (power * 4).round(); b++) {
          final bt = ((t - b * 0.12) * 1.6).clamp(0.0, 1.0);
          if (bt <= 0) continue;
          final o = Offset(_r[b] * s.width, _r[b + 10] * s.height * 0.6);
          for (var i = 0; i < 28; i++) {
            final a = i / 28 * pi * 2;
            final d = 90 * Curves.easeOut.transform(bt);
            cv.drawCircle(o + Offset(cos(a) * d, sin(a) * d + bt * bt * 30), 3 * (1 - bt) + 0.8,
                p..color = cols[(i + b) % 3].withValues(alpha: (1 - bt)));
          }
        }
      case 2: // rain of little hearts / stars falling
      case 9:
        for (var i = 0; i < n; i++) {
          final x = _r[i] * s.width;
          final y = ((t * (0.8 + _r[i + 1]) + _r[i + 2]) % 1) * s.height;
          _diamond(cv, Offset(x + sin(t * 6 + i) * 8, y), 3 + 4 * _r[i + 3], cols[i % 3].withValues(alpha: 0.85));
        }
      case 3: // orbiting sparks around the gift
      case 10:
        for (var i = 0; i < n; i++) {
          final a = _r[i] * pi * 2 + t * pi * (2 + _r[i + 4] * 2) * (style == 3 ? 1 : -1);
          final rr = size * (0.55 + 0.35 * _r[i + 5]);
          cv.drawCircle(c + Offset(cos(a) * rr, sin(a) * rr * 0.45), 2 + 2 * _r[i + 6],
              p..color = cols[i % 3]..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
        }
        p.maskFilter = null;
      case 4: // shockwave rings
      case 11:
        for (var k = 0; k < 4; k++) {
          final rt = ((t * 1.4 - k * 0.18) % 1);
          cv.drawCircle(c, rt * s.width * 0.8,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 6 * (1 - rt) + 1
                ..color = cols[k % 3].withValues(alpha: (1 - rt) * 0.8));
        }
        _ring(cv, s, n ~/ 2);
      case 5: // confetti storm
      case 12:
        for (var i = 0; i < n; i++) {
          final x = (_r[i] * s.width + t * 60 * (_r[i + 7] - 0.5));
          final y = ((t * 0.9 + _r[i + 8]) % 1) * s.height;
          cv.save();
          cv.translate(x, y);
          cv.rotate(t * 10 * _r[i + 9] + i);
          cv.drawRect(Rect.fromCenter(center: Offset.zero, width: 8, height: 4), p..color = cols[i % 3]);
          cv.restore();
        }
      default: // 6, 13: bubbles / glitter rising from below
        for (var i = 0; i < n; i++) {
          final x = _r[i] * s.width;
          final y = s.height - ((t * (0.6 + _r[i + 3]) + _r[i + 11]) % 1) * s.height;
          final rad = 3 + 7 * _r[i + 12];
          cv.drawCircle(Offset(x + sin(t * 5 + i) * 10, y), rad,
              Paint()
                ..style = style == 6 ? PaintingStyle.stroke : PaintingStyle.fill
                ..strokeWidth = 1.4
                ..color = cols[i % 3].withValues(alpha: 0.75));
        }
    }
    // the big ones: a final flash + a crown of light
    if (power > 0.7 && t > 0.25 && t < 0.4) {
      cv.drawRect(Offset.zero & s, Paint()..color = cols[2].withValues(alpha: 0.25 * (1 - (t - 0.25) / 0.15)));
    }
  }

  void _ring(Canvas cv, Size s, int n) {
    for (var i = 0; i < n; i++) {
      final a = 0.5 + 0.5 * sin((t * 4 + _r[i + 20]) * pi * 2);
      cv.drawCircle(Offset(_r[i + 40] * s.width, _r[i + 60] * s.height), 1 + 2.5 * a,
          Paint()..color = Color.lerp(Colors.white, cols[i % 3], 0.5)!.withValues(alpha: a));
    }
  }

  void _diamond(Canvas cv, Offset o, double r, Color col) {
    final path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..lineTo(o.dx + r * 0.7, o.dy)
      ..lineTo(o.dx, o.dy + r)
      ..lineTo(o.dx - r * 0.7, o.dy)
      ..close();
    cv.drawPath(path, Paint()..color = col);
  }

  @override
  bool shouldRepaint(_FxPainter o) => true;
}


/// lucky gifts shine gold (his reference panel): the 3D picture turned gold + a light passing over it
const _kGold = <double>[
  0.55, 0.45, 0.10, 0, 30,
  0.42, 0.40, 0.08, 0, 14,
  0.12, 0.14, 0.05, 0, -10,
  0, 0, 0, 1, 0,
];
Widget goldenGift(Widget img) => ColorFiltered(colorFilter: const ColorFilter.matrix(_kGold), child: img);
