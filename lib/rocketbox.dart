// Treasure boxes of the Treasure Rocket: one box per rocket. When the room's weekly gifts reach a rocket,
// its box unlocks; everyone in the room can open it once a week (the lid flies open, light bursts out,
// the prize pops up). Prizes are store items for some days, so no free gold leaks.
import 'flavor.dart';
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'fx.dart' show ShinyLevelBar;
import 'package:shared_preferences/shared_preferences.dart';
import 'state.dart';
import 'cloud.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;
import 'ui.dart';
import 'lightloop.dart';
import 'flowfx.dart' show FlowFrame, WaveRing;
import 'me.dart' show Item, badgeArt, fmt, kBadges, kCars, kFrames, kNameColorItems, kPlates, kSeats, kWaves, namePlate, pulseFrameItem;
import 'mega.dart' show NameColorPreview;
import 'pack.dart' show Pack;
import 'svga.dart' show ZipAnim;
import 'swirlshow.dart' show VideoGiftShow;

// [item key, picture, name, days]
const kBoxPrizes = [
  [
    ['xcar_ruby', 'fx_car_ruby_icon', 'Ruby Supercar', 1],
    ['fr_emerald2', 'frame_emerald2', 'Emerald Crown frame', 1],
  ],
  [
    ['xcar_sapphire', 'fx_car_sapphire_icon', 'Sapphire Supercar', 2],
    ['fr_icephoenix', 'frame_icephoenix', 'Ice Phoenix frame', 2],
  ],
  [
    ['xcar_gold', 'fx_car_gold_icon', 'Gold Supercar', 2],
    ['fr_blackdragon', 'frame_blackdragon', 'Black Dragon frame', 2],
  ],
  [
    ['xchariot_gold', 'fx_chariot_gold_icon', 'Royal Gold Chariot', 3],
    ['fr_p_dragon', 'frame_p_dragon', 'Golden Dragon frame', 3],
  ],
  [
    ['car_jet', 'ga_jet', 'Golden Private Jet', 3],
    ['fr_whitecrown', 'frame_whitecrown', 'White-Gold Crown frame', 3],
  ],
];
/// his moving gift boxes (lion, panther, phoenix, dragon) for rockets 2-5; rocket 1 keeps the drawn chest
const _boxArt = ['panther', 'lion', 'panther', 'phoenix', 'dragon'];
/// box 1 is the panther box turned blue, so every box is a 3D box
const _boxHue = [-95.0, 0.0, 0.0, 0.0, 0.0];

/// turn the colours of a picture by [deg] degrees (one 3D picture, many colours)
Widget hueTint(Widget w, double deg) {
  if (deg == 0) return w;
  final a = deg * pi / 180;
  final c = cos(a), sn = sin(a);
  return ColorFiltered(
    colorFilter: ColorFilter.matrix(<double>[
      0.213 + c * 0.787 - sn * 0.213, 0.715 - c * 0.715 - sn * 0.715, 0.072 - c * 0.072 + sn * 0.928, 0, 0,
      0.213 - c * 0.213 + sn * 0.143, 0.715 + c * 0.285 + sn * 0.140, 0.072 - c * 0.072 - sn * 0.283, 0, 0,
      0.213 - c * 0.213 - sn * 0.787, 0.715 - c * 0.715 + sn * 0.715, 0.072 + c * 0.928 + sn * 0.072, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    child: w,
  );
}

/// colour turn of the gold 3D rocket for each rocket level: blue, green, red, purple, gold
const kRocketHue = [175.0, 85.0, -40.0, -110.0, 0.0];

/// The 3D rocket: his glossy gold rocket, floating, tilting, with a burning trail; recoloured per level
class Rocket3D extends StatefulWidget {
  final int level;
  final double size;
  final bool live;
  const Rocket3D({super.key, required this.level, this.size = 200, this.live = true});
  @override
  State<Rocket3D> createState() => _Rocket3DState();
}

class _Rocket3DState extends State<Rocket3D> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final pic = hueTint(Image.asset('assets/gift_rocket.png', width: s, height: s, fit: BoxFit.contain), kRocketHue[widget.level.clamp(0, 4)] + (kVibe ? 22 : 0));
    if (!widget.live) return pic;
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) {
        final t = a.value * 2 * pi;
        return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          // soft glow under it
          Container(
            width: s * 0.7,
            height: s * 0.7,
            decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
              BoxShadow(color: const Color(0xFFFFC23A).withValues(alpha: 0.22 + 0.12 * sin(t * 2)), blurRadius: s * 0.3, spreadRadius: s * 0.02),
            ]),
          ),
          Transform.translate(
            offset: Offset(sin(t) * s * 0.02, -sin(t) * s * 0.05),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0015)
                ..rotateY(sin(t) * 0.35)
                ..rotateZ(sin(t * 0.5) * 0.05),
              child: Transform.scale(scale: 1 + 0.03 * sin(t * 3), child: child),
            ),
          ),
        ]);
      },
      child: pic,
    );
  }
}

/// A reward picture that is alive: floats, turns a little in 3D, glows and gets a passing shine
class RewardShine extends StatefulWidget {
  final Widget child;
  final double size;
  const RewardShine({super.key, required this.child, this.size = 44});
  @override
  State<RewardShine> createState() => _RewardShineState();
}

class _RewardShineState extends State<RewardShine> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: Duration(milliseconds: 2000 + Random().nextInt(900)))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value, t = v * 2 * pi;
          return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            Container(
              width: widget.size * 0.9,
              height: widget.size * 0.9,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: const Color(0xFFFFC94D).withValues(alpha: 0.25 + 0.2 * sin(t)), blurRadius: widget.size * 0.4),
              ]),
            ),
            Transform.translate(
              offset: Offset(0, -widget.size * 0.06 * sin(t)),
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.002)
                  ..rotateY(0.45 * sin(t)),
                child: ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (r) => LinearGradient(
                    begin: Alignment(-1.5 + v * 3, -1),
                    end: Alignment(-0.5 + v * 3, 1),
                    colors: const [Colors.transparent, Color(0x99FFFFFF), Colors.transparent],
                    stops: const [0.4, 0.5, 0.6],
                  ).createShader(r),
                  child: child,
                ),
              ),
            ),
          ]);
        },
        child: widget.child,
      );
}

/// Mehfil shows the same boxes with the colour turned a little, so the two apps look different
Widget boxTint(Widget w) {
  if (!kVibe) return w;
  const a = 0.4; // radians
  final c = cos(a), sn = sin(a);
  return ColorFiltered(
    colorFilter: ColorFilter.matrix(<double>[
      0.213 + c * 0.787 - sn * 0.213, 0.715 - c * 0.715 - sn * 0.715, 0.072 - c * 0.072 + sn * 0.928, 0, 0,
      0.213 - c * 0.213 + sn * 0.143, 0.715 + c * 0.285 + sn * 0.140, 0.072 - c * 0.072 - sn * 0.283, 0, 0,
      0.213 - c * 0.213 - sn * 0.787, 0.715 - c * 0.715 + sn * 0.715, 0.072 + c * 0.928 + sn * 0.072, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    child: w,
  );
}

const _boxCols = [Color(0xFF39A0FF), Color(0xFF3DDC97), Color(0xFFFF5252), Color(0xFFB57BFF), Color(0xFFF5C04A)];

String _weekKey() {
  final n = DateTime.now().toUtc();
  final monday = DateTime.utc(n.year, n.month, n.day).subtract(Duration(days: n.weekday - 1));
  return '${monday.year}${monday.month.toString().padLeft(2, '0')}${monday.day.toString().padLeft(2, '0')}';
}

class RocketBoxes extends StatefulWidget {
  const RocketBoxes({super.key, required this.roomId, required this.level});
  final String roomId;
  final int level; // highest rocket reached this week (-1 none)
  @override
  State<RocketBoxes> createState() => _RocketBoxesState();
}

class _RocketBoxesState extends State<RocketBoxes> with SingleTickerProviderStateMixin {
  Set<int> opened = {};
  late final AnimationController bob = LightLoop(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
  String get _k => 'rbox_${widget.roomId}_${_weekKey()}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() => opened = (p.getStringList(_k) ?? const []).map(int.parse).toSet());
    });
  }

  @override
  void dispose() {
    bob.dispose();
    super.dispose();
  }

  Future<void> _open(int i) async {
    if (i > widget.level) {
      toastBox(context, 'Room gifts must reach rocket ${i + 1} to unlock this box');
      return;
    }
    if (opened.contains(i)) {
      toastBox(context, 'Already opened this week - comes back on Monday');
      return;
    }
    final list = kBoxPrizes[i];
    final prize = list[Random().nextInt(list.length)];
    final now = nowSec();
    final key = prize[0] as String;
    final cur = Me.bag[key] ?? 0;
    Me.bag[key] = (cur > now ? cur : now) + (prize[3] as int) * 86400;
    await Me.save();
    final p = await SharedPreferences.getInstance();
    opened.add(i);
    await p.setStringList(_k, opened.map((e) => '$e').toList());
    if (!mounted) return;
    setState(() {});
    await showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) => ChestOpenDialog(colour: _boxCols[i], art: _boxArt[i], artHue: _boxHue[i], picture: prize[1] as String, title: prize[2] as String, days: prize[3] as int),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 84,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < 5; i++)
          GestureDetector(
            onTap: () => _open(i),
            child: AnimatedBuilder(
              animation: bob,
              builder: (_, __) {
                final ready = i <= widget.level && !opened.contains(i);
                return Transform.translate(
                  offset: Offset(0, ready ? -4 * bob.value : 0),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    _boxArt[i] != null
                        ? Opacity(
                            opacity: i > widget.level ? 0.45 : 1,
                            child: hueTint(boxTint(Image.asset('assets/box_${_boxArt[i]}_still.webp', width: 54, height: 50, fit: BoxFit.contain)), _boxHue[i]),
                          )
                        : SizedBox(
                            width: 54,
                            height: 50,
                            child: CustomPaint(
                              painter: ChestPainter(_boxCols[i], lid: opened.contains(i) ? 1 : 0, glow: ready ? bob.value : 0, locked: i > widget.level),
                            ),
                          ),
                    const SizedBox(height: 3),
                    Text(
                      opened.contains(i) ? 'Opened' : (i <= widget.level ? 'OPEN!' : 'Rocket ${i + 1}'),
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: ready ? kGold : Colors.white60),
                    ),
                  ]),
                );
              },
            ),
          ),
      ]),
    );
  }
}

void toastBox(BuildContext c, String t) => ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(content: Text(t)));

/// A treasure chest drawn in code. [lid] 0 closed .. 1 fully open.
class ChestPainter extends CustomPainter {
  ChestPainter(this.c, {this.lid = 0, this.glow = 0, this.locked = false});
  final Color c;
  final double lid, glow;
  final bool locked;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final body = Rect.fromLTWH(w * 0.08, h * 0.42, w * 0.84, h * 0.52);
    final dark = Color.lerp(c, Colors.black, 0.45)!;
    final light = Color.lerp(c, Colors.white, 0.35)!;
    if (glow > 0 || lid > 0) {
      final g = lid > 0 ? 1.0 : glow;
      canvas.drawCircle(Offset(w / 2, h * 0.45), w * (0.45 + 0.2 * g),
          Paint()..shader = RadialGradient(colors: [kGold.withOpacity(0.55 * g), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(w / 2, h * 0.45), radius: w * 0.65)));
    }
    // body
    canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(w * 0.06)),
        Paint()..shader = LinearGradient(colors: [light, c, dark], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(body));
    final gold = Paint()..shader = const LinearGradient(colors: [Color(0xFFFFF1B0), Color(0xFFF5C04A), Color(0xFFB8862B)]).createShader(body);
    canvas.drawRect(Rect.fromLTWH(body.left, body.top, body.width, h * 0.06), gold);
    canvas.drawRect(Rect.fromLTWH(w * 0.2, body.top, w * 0.07, body.height), gold);
    canvas.drawRect(Rect.fromLTWH(w * 0.73, body.top, w * 0.07, body.height), gold);
    // lid (rotates back around its hinge)
    canvas.save();
    canvas.translate(w / 2, h * 0.42);
    canvas.transform((Matrix4.identity()
          ..setEntry(3, 2, 0.004)
          ..rotateX(-lid * 1.9))
        .storage);
    final lidR = Rect.fromLTWH(-w * 0.44, -h * 0.3, w * 0.88, h * 0.32);
    canvas.drawRRect(RRect.fromRectAndCorners(lidR, topLeft: Radius.circular(w * 0.3), topRight: Radius.circular(w * 0.3)),
        Paint()..shader = LinearGradient(colors: [light, c, dark], begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(lidR));
    canvas.drawRect(Rect.fromLTWH(-w * 0.44, -h * 0.04, w * 0.88, h * 0.05), gold);
    canvas.restore();
    // lock
    final lock = Offset(w / 2, h * 0.52);
    canvas.drawCircle(lock, w * 0.08, gold);
    canvas.drawCircle(lock, w * 0.03, Paint()..color = Colors.black54);
    if (locked) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(w * 0.82, h * 0.2), width: w * 0.22, height: h * 0.2), const Radius.circular(3)),
          Paint()..color = Colors.black54);
      canvas.drawCircle(Offset(w * 0.82, h * 0.2), w * 0.035, Paint()..color = Colors.white70);
    }
  }

  @override
  bool shouldRepaint(covariant ChestPainter o) => o.lid != lid || o.glow != glow || o.locked != locked || o.c != c;
}

/// Big chest that shakes, flies open with light rays and sparkles, then shows the prize.
class ChestOpenDialog extends StatefulWidget {
  const ChestOpenDialog({super.key, required this.colour, this.art, this.artHue = 0, required this.picture, required this.title, required this.days, this.content});
  final Widget? content; // shown in place of picture + title + days
  final Color colour;
  final String? art;
  final double artHue;
  final String picture, title;
  final int days;
  @override
  State<ChestOpenDialog> createState() => _ChestOpenDialogState();
}

class _ChestOpenDialogState extends State<ChestOpenDialog> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  final sparks = List.generate(26, (i) => [Random().nextDouble() * 2 * pi, 0.5 + Random().nextDouble()]);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Material(
        color: Colors.transparent,
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final t = a.value;
            final shake = t < 0.3 ? sin(t * 90) * 6 * (1 - t / 0.3) : 0.0;
            final open = ((t - 0.3) / 0.2).clamp(0.0, 1.0);
            final prize = Curves.easeOutBack.transform(((t - 0.45) / 0.35).clamp(0.0, 1.0));
            return Center(
              child: SizedBox(
                width: 320,
                height: 420,
                child: Stack(alignment: Alignment.center, children: [
                  // light rays
                  if (open > 0)
                    Transform.rotate(
                      angle: t * 2,
                      child: CustomPaint(size: const Size(320, 320), painter: _Rays(open, widget.colour)),
                    ),
                  // sparkles
                  for (final s in sparks)
                    if (open > 0)
                      Transform.translate(
                        offset: Offset(cos(s[0]) * 150 * open * s[1], sin(s[0]) * 150 * open * s[1] + 40),
                        child: Opacity(
                          opacity: (1 - open * 0.7).clamp(0.0, 1.0),
                          child: const Icon(Icons.auto_awesome, color: kGold, size: 14),
                        ),
                      ),
                  Positioned(
                    bottom: widget.content != null ? 32 : 70,
                    child: Transform.translate(
                      offset: Offset(shake, 0),
                      child: widget.art != null
                          // his moving box: the creature bursts out of the box
                          ? hueTint(boxTint(Image.asset('assets/box_${widget.art}.webp', width: 230, height: 230, gaplessPlayback: true)), widget.artHue)
                          : SizedBox(width: 170, height: 150, child: CustomPaint(painter: ChestPainter(widget.colour, lid: open, glow: open))),
                    ),
                  ),
                  Positioned(
                    top: (widget.content != null ? 0 : 40) + 50 * (1 - prize),
                    child: Opacity(
                      opacity: prize.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.4 + 0.6 * prize,
                        child: widget.content ?? Column(children: [
                          pic('assets/${widget.picture}.png', 120),
                          const SizedBox(height: 6),
                          // long prize lists (Dragon King Ride + Royal Rocket Ride + SVIP8 frame) wrap on lines, never cut
                          SizedBox(
                            width: 290,
                            child: Text(widget.title.replaceAll(' + ', '\n+ '),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFFFFD45E), height: 1.25,
                                    shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
                          ),
                          Text('${widget.days} day${widget.days > 1 ? 's' : ''} - in your Bag', style: const TextStyle(color: Colors.white70)),
                        ]),
                      ),
                    ),
                  ),
                  if (t > 0.9) const Positioned(bottom: 10, child: Text('Tap to close', style: TextStyle(color: Colors.white54))),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Rays extends CustomPainter {
  _Rays(this.k, this.c);
  final double k;
  final Color c;
  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero);
    for (var i = 0; i < 14; i++) {
      final a = i * 2 * pi / 14;
      final p = Path()
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + cos(a - 0.09) * s.width * 0.6, o.dy + sin(a - 0.09) * s.width * 0.6)
        ..lineTo(o.dx + cos(a + 0.09) * s.width * 0.6, o.dy + sin(a + 0.09) * s.width * 0.6)
        ..close();
      // soft rays fading out (they looked like flat boxes)
      final col = Color.lerp(kGold, c, (i % 2) * 0.5)!;
      canvas.drawPath(p, Paint()
        ..shader = RadialGradient(colors: [col.withOpacity(0.55 * k), col.withOpacity(0)])
            .createShader(Rect.fromCircle(center: o, radius: s.width * 0.5)));
    }
  }

  @override
  bool shouldRepaint(covariant _Rays o) => o.k != k;
}

// ---------------------------------------------------------------- Treasure Rocket: 4 trigger boxes
/// room gifts this week needed for each of the 4 rockets (play this much -> this box opens)
const kRocket4Goal = [20000, 100000, 500000, 2000000];
/// what is INSIDE each rocket box (owner 31 Dec: at least 8 different things: rides, frames, coloured names, plates, badges, mic
/// seats, mic waves), richer box by box: item of the Store / Bag, days. Who opens the box gets [kOpenerGets] of them, by luck and
/// each time others; everybody else in the room gets one, or coins ([kRainCoins]).
const kRocketPrizes = <List<(String, int)>>[
  [
    ('frame_pulse_vipx3', 3), ('nc_blue', 3), ('ride_lioncub', 3), ('seat_t_blue_throne', 3),
    ('bdg_nb_sapphire_star', 3), ('pl_flamingo', 3), ('wave_ice', 3), ('fr_g_sapphire', 3),
  ],
  [
    ('frame_pulse_vipx6', 5), ('nc_ruby', 5), ('ride_yacht_m', 5), ('seat_t_crown_ruby', 5),
    ('bdg_nb_ruby_hero', 5), ('pl_fairy', 5), ('wave_flame', 5), ('fr_g_ruby', 5),
  ],
  [
    ('frame_pulse_svip5', 5), ('nc_galaxy', 7), ('ride_firedragon', 7), ('seat_t_crown_amethyst', 7),
    ('bdg_nb_night_legend', 7), ('pl3_crown', 7), ('wave_galaxy', 7), ('fr_g_royal', 7), ('xchariot_sapphire', 7),
  ],
  [
    ('frame_pulse_svip8', 7), ('nc_royal', 10), ('ride_dragonking', 10), ('ride_rocket', 10), ('seat_sofa_gold', 10),
    ('bdg_nb_midnight_boss', 10), ('pl3_gold_dragon', 10), ('wave_rainbow', 10), ('fr_blackdragon', 10), ('car_jet', 10),
  ],
];
const kOpenerGets = 3;
/// the most coins somebody in the room can get out of each box
const kRainCoins = [500, 2000, 5000, 20000];

/// one thing out of a box: what it is, for how many days (coins: how many)
class BoxPrize {
  final Item item;
  final String slot; // car, frame, seat, wave, badge, plate, ncolor, coins
  final int n;
  const BoxPrize(this.item, this.slot, this.n);

  static BoxPrize of(String key, int days) {
    final pulse = pulseFrameItem(key);
    if (pulse != null) return BoxPrize(pulse, 'frame', days);
    for (final (slot, list) in [('car', kCars), ('frame', kFrames), ('seat', kSeats), ('wave', kWaves), ('badge', kBadges), ('plate', kPlates), ('ncolor', kNameColorItems)]) {
      for (final it in list) {
        if (it.key == key) return BoxPrize(it, slot, days);
      }
    }
    throw ArgumentError('no such prize: $key');
  }

  factory BoxPrize.coins(int n) => BoxPrize(const Item('coins', 'Coins', 'coin', 0), 'coins', n);

  String get kind => const {
        'car': 'Ride', 'frame': 'Frame', 'seat': 'Mic seat', 'wave': 'Mic wave', 'badge': 'Badge', 'plate': 'Nameplate', 'ncolor': 'Name colour', 'coins': 'Coins',
      }[slot]!;
  String get howMuch => slot == 'coins' ? fmt(n) : '$n days';
  String get text => slot == 'coins' ? '${fmt(n)} coins' : '${item.name} for $n days';

  void give() {
    if (slot == 'coins') {
      Me.gold += n;
      return;
    }
    final now = nowSec();
    final cur = Me.bag[item.key] ?? 0;
    Me.bag[item.key] = (cur > now ? cur : now) + n * 86400;
  }

  /// as it looks: the ride, the frame, the own name in the colour, the own name on the plate ...
  Widget art(double s, {bool live = false}) {
    Widget w;
    if (slot == 'ncolor') {
      w = NameColorPreview(item.key, Me.name.isEmpty ? 'Name' : Me.name.characters.take(9).toString(), size: 24);
    } else if (slot == 'plate') {
      w = namePlate(item.pic, Me.name, height: 34);
    } else if (slot == 'wave') {
      w = WaveRing(on: true, size: 46, wave: item.key, child: Avatar(Me.name, pic: Me.thumb, size: 46));
      w = SizedBox(width: 74, height: 74, child: Center(child: w));
    } else if (slot == 'badge') {
      w = badgeArt(item.pic, size: 90);
    } else if (item.key.startsWith('frame_pulse_')) {
      w = live ? ZipAnim('assets/${item.pic}.zip', size: 90) : pic('assets/${item.pic}.png', 90);
    } else if (slot == 'frame') {
      w = FlowFrame(pic: 'assets/${item.pic}.png', size: 90);
    } else {
      w = pic('assets/${item.pic}.png', 90);
    }
    return SizedBox(width: s, height: s, child: FittedBox(child: w));
  }

  /// a small card: picture, what it is, how long
  Widget card(double w, {bool live = false}) => Container(
        width: w,
        padding: EdgeInsets.fromLTRB(2, w * .06, 2, 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF55301C), Color(0xFF2C150D)]),
          border: Border.all(color: const Color(0x99E0B354)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          art(w * .72, live: live),
          const SizedBox(height: 2),
          SizedBox(height: w * .22, child: FittedBox(child: Text(kind, maxLines: 1, style: TextStyle(fontSize: max(8.5, w * .12), color: const Color(0xFFFFE08A), fontWeight: FontWeight.w800)))),
          SizedBox(height: w * .2, child: FittedBox(child: Text(howMuch, maxLines: 1, style: TextStyle(fontSize: max(8, w * .11), color: Colors.white, fontWeight: FontWeight.w700)))),
        ]),
      );
}

List<BoxPrize> boxPrizes(int box) => [for (final (k, d) in kRocketPrizes[box.clamp(0, 3)]) BoxPrize.of(k, d)];

/// [n] different things out of the box, by luck; what I do not have yet comes first
List<BoxPrize> drawPrizes(int box, int n, [Random? r]) {
  final all = boxPrizes(box)..shuffle(r);
  return [...all.where((p) => (Me.bag[p.item.key] ?? 0) <= nowSec()), ...all.where((p) => (Me.bag[p.item.key] ?? 0) > nowSec())].take(n).toList();
}

/// what somebody in the room gets when another person opens the box: one thing of it, now and then coins
BoxPrize drawRain(int box, [Random? r]) {
  final x = r ?? Random();
  if (x.nextInt(100) < 25) {
    final m = kRainCoins[box.clamp(0, 3)] * kCoinX;
    return BoxPrize.coins(m ~/ 2 + x.nextInt(m ~/ 2 + 1));
  }
  return drawPrizes(box, 1, x).first;
}

/// the flight of the rocket of this box over the whole screen (tools/boxrockets, our own films): blue, red, purple, golden king,
/// each bigger than the one before. The picture comes from the internet the first time: when it does not come, the prizes are shown at once.
class RocketFlight {
  static bool _on = false;
  static String film(int box) => 'boxrkt${box.clamp(0, 3) + 1}';

  /// brings the film to the phone before it is needed
  static Future<bool> fetch(int box, [int seconds = 20]) async {
    try {
      await Pack.get('assets/${film(box)}.webp').timeout(Duration(seconds: seconds));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// [mine]: I opened the box, a tap goes on to the prizes. For the others in the room touches go through.
  static Future<void> play(BuildContext context, int box, {bool mine = false}) async {
    if (kVibe || _on) return;
    final ov = Overlay.maybeOf(context, rootOverlay: true);
    if (ov == null) return;
    _on = true;
    final end = Completer<void>();
    void done() {
      if (!end.isCompleted) end.complete();
    }
    final came = ValueNotifier(false);
    final e = OverlayEntry(
      builder: (_) => Positioned.fill(
        child: ValueListenableBuilder<bool>(
          valueListenable: came,
          builder: (_, ok, __) {
            final show = ok ? VideoGiftShow(gift: Gift('Rocket ${box + 1}', film(box), 0), onDone: done) : const SizedBox();
            if (!mine) return IgnorePointer(child: show);
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: done,
              child: Stack(children: [
                Positioned.fill(child: show),
                if (!ok) const Center(child: SizedBox(width: 34, height: 34, child: CircularProgressIndicator(color: kGold, strokeWidth: 3))),
                Positioned(
                  right: 14,
                  top: MediaQuery.viewPaddingOf(context).top + 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(16)),
                    child: const Text('Skip', style: TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.w800, decoration: TextDecoration.none)),
                  ),
                ),
              ]),
            );
          },
        ),
      ),
    );
    ov.insert(e);
    try {
      fetch(box).then((ok) {
        if (end.isCompleted) return;
        ok ? came.value = true : done();
      });
      await end.future.timeout(const Duration(seconds: 45), onTimeout: () {});
    } finally {
      e.remove();
      _on = false;
    }
  }
}

/// the box flies open and shows what I got
Future<void> showBoxPrizes(BuildContext context, int box, List<BoxPrize> got, {String title = 'You got'}) {
  final j = box.clamp(0, 3) + 1; // his creature boxes (lion, panther, phoenix, dragon)
  final w = got.length > 1 ? 92.0 : 116.0;
  return showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => ChestOpenDialog(
      colour: _boxCols[j], art: _boxArt[j], artHue: _boxHue[j], picture: '', title: '', days: 0,
      content: SizedBox(
        width: 312,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFFD45E), shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final p in got)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(children: [
                  p.card(w, live: true),
                  const SizedBox(height: 4),
                  SizedBox(width: w, child: Text(p.slot == 'coins' ? '' : p.item.name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Colors.black, blurRadius: 4)]))),
                ]),
              ),
          ]),
          const SizedBox(height: 4),
          Text(got.any((p) => p.slot != 'coins') ? 'In your Bag now' : 'In your wallet now', style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ]),
      ),
    ),
  );
}

const _r4Hue = [175.0, 85.0, -110.0, 0.0]; // Mehfil: blue, green, purple, gold rocket
const _r4Size = [0.62, 0.74, 0.87, 1.0];

/// which rocket the room is filling now (all four full = the last one)
int rocketStage(int week) {
  final i = kRocket4Goal.indexWhere((g) => week < g);
  return i < 0 ? 3 : i;
}

/// The rocket of one box with its fire burning: our own four AFFI rockets, each bigger than the one before (tools/boxrockets).
/// Mehfil keeps the old launching rocket, recoloured.
Widget rocketLaunch(int i, double h) => SizedBox(
      width: h * 0.62,
      height: h,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: const Color(0xFF0B0820),
          alignment: Alignment.bottomCenter,
          child: kVibe
              ? hueTint(Image.asset('assets/rkt_launch.webp', height: h * _r4Size[i], fit: BoxFit.contain, gaplessPlayback: true), _r4Hue[i] + 22)
              : Image.asset('assets/room_rkt${i + 1}.webp', height: h, fit: BoxFit.contain, gaplessPlayback: true),
        ),
      ),
    );

class RocketTriggers extends StatefulWidget {
  const RocketTriggers({super.key, required this.roomId, required this.week, this.compact = false});
  final String roomId;
  final bool compact; // small box in the room (right half, under the mics)
  final int week; // room gifts this week
  @override
  State<RocketTriggers> createState() => _RocketTriggersState();
}

class _RocketTriggersState extends State<RocketTriggers> with SingleTickerProviderStateMixin {
  Set<int> opened = {};
  late final AnimationController glow = LightLoop(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  String get _k => 'rbox4_${widget.roomId}_${_weekKey()}';

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() => opened = (p.getStringList(_k) ?? const []).map(int.parse).toSet());
      _fetch();
    });
  }

  // boxes that can be opened: their film is on the phone when the finger comes
  int _fetched = -1;
  void _fetch() {
    if (kVibe) return;
    for (var i = _fetched + 1; i < 4 && widget.week >= kRocket4Goal[i]; i++) {
      _fetched = i;
      if (!opened.contains(i)) RocketFlight.fetch(i, 60);
    }
  }

  @override
  void didUpdateWidget(RocketTriggers old) {
    super.didUpdateWidget(old);
    _fetch();
  }

  @override
  void dispose() {
    glow.dispose();
    super.dispose();
  }

  Future<void> _open(int i) async {
    if (widget.week < kRocket4Goal[i]) {
      toastBox(context, 'This box opens when room gifts reach ${_n(kRocket4Goal[i])}');
      return;
    }
    if (opened.contains(i)) {
      toastBox(context, 'Opened this week - available again on Monday');
      return;
    }
    if (_busy) return; // one tap = one opening
    _busy = true;
    try {
      await _launch(i);
    } finally {
      _busy = false;
    }
  }

  bool _busy = false;
  Future<void> _launch(int i) async {
    // mine at once, before the rocket flies: nothing is lost when the app is closed in between
    final got = drawPrizes(i, kOpenerGets);
    for (final p in got) {
      p.give();
    }
    opened.add(i);
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_k, opened.map((e) => '$e').toList());
    await Me.save();
    // everyone sitting in the room gets a share too (their phones see this and add it)
    try {
      Cloud.db.collection('rooms').doc(widget.roomId).update({
        'rocketRain': {'at': FieldValue.serverTimestamp(), 'box': i, 'by': Me.name, 'uid': Cloud.user?.uid ?? ''},
      }).catchError((_) {}); // not waited for: on a slow line the rocket still flies at once
    } catch (_) {}
    if (!mounted) return;
    setState(() {});
    await RocketFlight.play(context, i, mine: true);
    if (!mounted) return;
    await showBoxPrizes(context, i, got);
  }

  late int sel = rocketStage(widget.week); // which rocket's section is open: first the one being filled

  // 4 rockets on top; tap one and its section opens below (progress, what's inside, OPEN)
  @override
  Widget build(BuildContext context) {
    final c = widget.compact;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => sel = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 2),
                padding: const EdgeInsets.fromLTRB(2, 4, 2, 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1A1440), Color(0xFF0B0820)]),
                  border: Border.all(color: sel == i ? const Color(0xFFFFD36A) : Colors.white12, width: sel == i ? 1.6 : 1),
                ),
                child: Column(children: [
                  rocketLaunch(i, c ? 64 : 72),
                  if (sel == i) Container(margin: const EdgeInsets.only(top: 2), width: 18, height: 3, color: const Color(0xFFFFD36A)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      _box(sel),
    ]);
  }

  Widget _box(int i) {
    final goal = kRocket4Goal[i];
    final reached = widget.week >= goal;
    final done = opened.contains(i);
    final prog = (widget.week / goal).clamp(0.0, 1.0).toDouble();
    final list = boxPrizes(i);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text('Rocket ${i + 1}: send gifts to launch', style: const TextStyle(fontSize: 11, color: Colors.white70))),
        Text('${_n(widget.week < goal ? widget.week : goal)}/${_n(goal)}',
            style: const TextStyle(fontSize: 11, color: Color(0xFFFFD36A), fontWeight: FontWeight.w900)),
      ]),
      const SizedBox(height: 4),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ShinyLevelBar(value: (prog).toDouble(), level: 60, height: (7).toDouble()),
      ),
      const SizedBox(height: 8),
      // what's inside: four in a row
      LayoutBuilder(builder: (_, box) {
        final w = (box.maxWidth - 3 * 5) / 4 - .01;
        return Wrap(spacing: 5, runSpacing: 5, children: [for (final p in list) p.card(w)]);
      }),
      const SizedBox(height: 5),
      Text('Who opens it gets $kOpenerGets of these, everyone else in the room gets one too (or up to ${fmt(kRainCoins[i] * kCoinX)} coins)',
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 9.5, color: Colors.white70, height: 1.2)),
      const SizedBox(height: 8),
      GestureDetector(
        onTap: () => _open(i),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: reached && !done ? goldGrad : null,
            color: reached && !done ? null : Colors.black38,
          ),
          child: Text(done ? 'Opened this week' : (reached ? 'OPEN' : 'Locked'),
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12, color: reached && !done ? Colors.black : Colors.white60)),
        ),
      ),
    ]);
  }
}

String _n(int v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(v % 1000000 == 0 ? 0 : 1)}M' : (v >= 1000 ? '${v ~/ 1000}K' : '$v');
