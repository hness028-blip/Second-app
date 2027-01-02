// Gifts as real SVGA animations that play big in the room and then fly to the mic
// of every person they were sent to (one person, yourself, or All mic).
import 'dart:math';

import 'package:flutter/material.dart';

import 'giftsound.dart';
import 'gxshow.dart' show GxShow;
import 'sheetfx.dart' show sheetForPic;
import 'svga.dart';
import 'flavor.dart';
import 'rocketbox.dart' show hueTint;
import 'ui.dart';
import 'gifts100.dart' show isGift3d, Gift3dShow, goldenGift;
import 'swirlshow.dart';
import 'worldgift.dart' show kWorldGiftPrice;

/// SVGA file name of a gift (every gift has one, small or big).
String giftSvga(Gift g) {
  final sh = sheetForPic(g.pic);
  if (sh != null && sh.startsWith('svga:')) return sh.substring(5);
  final p = g.pic.endsWith('.gif') ? g.pic.substring(0, g.pic.length - 4) : g.pic;
  return p;
}

bool giftIsLuxury(Gift g) => sheetForPic(g.pic) != null;

/// Gifts that have his real moving animation (MP4s keyed to animated WebP).
const kGiftAnim = {'gift_v_teddy', 'gift_heart', 'gift_rose'};
/// the first golden lucky gifts: their videos were cut out badly (dark, with holes), the clean pictures are used instead
const _stillOnly = {'lk_peacock', 'lk_clover', 'lk_bell', 'lk_moon', 'lk_diamond', 'lk_rose', 'lk_orb', 'lk_heart', 'lk_lamp'};
String? giftAnimPath(Gift g) => _stillOnly.contains(g.pic)
    ? 'assets/still_${g.pic}.webp'
    : kGiftAnim.contains(g.pic)
    ? 'assets/${g.pic}_anim.webp'
    : (g.pic.startsWith('gift_box_')
        ? 'assets/box_${g.pic.substring(9)}.webp' // his moving creature boxes
        : (g.pic.startsWith('ga_') || g.pic.startsWith('cp_') || g.pic.startsWith('lk_') ? 'assets/${g.pic}.webp' : null)); // his yacht / lion / dragon / jet gifts, CP hearts, his lucky gifts

/// tall gifts from his art that play across the whole screen
const kFullGift = {'ga_lionrun', 'ga_rkt_l'};

/// owner 28 Dec: small gifts go to the people like the lucky ones; only the big ones (his films, the yachts, the dear ones)
/// play over the whole room like the lion
bool isSmallGift(Gift g) =>
    g.tab != 'Lucky' && g.tab != 'Custom' && !g.pic.startsWith('gx_') && g.price < kWorldGiftPrice && !kVideoGift.containsKey(g.pic) && !kTallGift.containsKey(g.pic) && !kFullGift.contains(g.pic);

/// one clear big picture for the stream of gifts (lucky gifts: the clean ones of AFFI Ludo), else the usual one
String giftStill(Gift g) => g.pic.startsWith('lk_') ? 'assets/still_${g.pic}.webp' : giftAnimPath(g) ?? g.path;

bool _hasStill(Gift g) => (g.tab != 'Old' || kGoneGifts.contains(g.name)) && g.tab != 'Custom' && !g.pic.startsWith('f3d/');

/// the moving picture; until it has arrived on this phone the gift's still one (never an empty place)
Widget _orStill(Gift g, String path, double size) {
  Widget still() => path == g.path || g.pic.startsWith('cp_')
      ? Image.asset('assets/still_g_${g.pic}.webp', width: size, height: size, gaplessPlayback: true, errorBuilder: (_, __, ___) => SizedBox(width: size, height: size))
      : pic(g.path, size);
  return Image.asset(path, width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true,
      frameBuilder: (_, child, n, sync) => sync || n != null ? child : still(), errorBuilder: (_, __, ___) => still());
}

/// The gift's picture: moving version when there is one.
Widget giftPic(Gift g, double size, {bool moving = false}) {
  // small (lists, chat, strips): one bright picture with a golden light round it, large in its place, so everybody sees which
  // gift it is (owner 28 Dec); it moves when it is big or picked in the panel (the long videos only when big: they start with an empty picture)
  if (size < 100 && !kVibe && _hasStill(g) && (!moving || kVideoGift.containsKey(g.pic) || g.pic == kWholeScreenGift)) {
    return Image.asset('assets/still_g_${g.pic}.webp', width: size, height: size, gaplessPlayback: true, filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => pic(g.path, size));
  }
  final a = giftAnimPath(g);
  // Mehfil: same moving gifts with the colours turned a little, so the two apps look different
  if (a != null) return hueTint(_orStill(g, a, size), kVibe ? 22 : 0);
  if (g.tab == 'Lucky' && g.pic.startsWith('f3d/')) return goldenGift(pic(g.path, size));
  return pic(g.path, size);
}

/// The small plate "name → name  x1" with the gift's picture. Long names get dots, the number always stays readable.
class GiftLabel extends StatelessWidget {
  static const height = 28.0;
  final Gift gift;
  final String label;
  const GiftLabel({super.key, required this.gift, required this.label});
  @override
  Widget build(BuildContext context) {
    const st = TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 13);
    final cut = label.lastIndexOf(RegExp(r'  x\d'));
    return LayoutBuilder(builder: (_, box) => Align(
      alignment: Alignment.centerLeft,
      heightFactor: 1,
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(5, 2, 12, 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: const LinearGradient(colors: [Color(0xF2B9770E), Color(0xE65B2A86)]),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6)],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          giftPic(gift, 24),
          const SizedBox(width: 5),
          Flexible(child: Text(cut < 0 ? label : label.substring(0, cut), maxLines: 1, overflow: TextOverflow.ellipsis, style: st)),
          if (cut >= 0)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: max(40, box.maxWidth - 76)),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(label.substring(cut), maxLines: 1, style: st)),
            ),
        ]),
      ),
    ));
  }
}

/// The big show, then the flight to the seats.
class GiftFly extends StatefulWidget {
  final Gift gift;
  final String label;
  final Offset show; // centre of the big show (in the overlay)
  final List<Offset> targets; // seat centres (in the overlay)
  final VoidCallback onDone;
  final double scale; // lucky line: each next gift in the line a little smaller
  final double top; // the shows play below this line (under the mics)
  final Offset? line; // who sent what: starts here, in the free place right of the All / Chat / Gifts tabs (middle of that row)
  final bool showLabel; // false: something else already says who sent it
  final bool quick; // boost / fast plays: no big show again, the gift flies straight away (many make a line)
  const GiftFly(
      {super.key,
      required this.gift,
      required this.label,
      required this.show,
      required this.targets,
      required this.onDone,
      this.scale = 1,
      this.top = 0,
      this.line,
      this.showLabel = true,
      this.quick = false});
  @override
  State<GiftFly> createState() => _GiftFlyState();
}

class _GiftFlyState extends State<GiftFly> with TickerProviderStateMixin {
  late bool flying = widget.quick;
  // slow and clear: the gift travels to the person in ~2.6 s, shrinking from full size to the DP size
  late final AnimationController fly =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  double _startSize = 200;
  late final AnimationController label =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 450))..forward();
  final rnd = Random();
  late final List<double> bends = [for (final _ in widget.targets) (rnd.nextDouble() - 0.5) * 120];

  void _showDone() {
    if (!mounted) return;
    if (widget.targets.isEmpty) {
      widget.onDone();
      return;
    }
    setState(() => flying = true);
    fly.forward().whenComplete(widget.onDone);
  }

  @override
  void initState() {
    super.initState();
    // his videos start their sound themselves, together with the picture
    if (!kVideoGift.containsKey(widget.gift.pic) && !kTallGift.containsKey(widget.gift.pic)) GiftSound.play(widget.gift, small: widget.quick);
    if (widget.quick) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.targets.isEmpty) {
          widget.onDone();
        } else {
          fly.forward().whenComplete(widget.onDone);
        }
      });
    }
  }

  @override
  void dispose() {
    fly.dispose();
    label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lux = giftIsLuxury(widget.gift);
    return IgnorePointer(
      child: LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : 360.0;
        // every gift plays big, across the whole screen width
        final showW = w * (lux ? 1.15 : 1.0);
        final showH = lux ? w : showW;
        _startSize = min(w * 0.62, 260.0) * widget.scale; // the flight starts at the gift's full shown size
        return Stack(clipBehavior: Clip.none, children: [
          // his moving gifts play over the WHOLE room like a real effect (rocket into space, jet across,
          // yacht on waves, lion / dragon charging in) - not a small picture
          // the 100+ 3D gifts: each its own full-room show
          // his gift videos (rose, heart): played over the room as they are
          if (!flying && widget.gift.pic.startsWith('gx_'))
            Positioned(left: 0, right: 0, bottom: 0, top: widget.top, child: GxShow(name: widget.gift.pic.substring(3), onDone: _showDone))
          else if (!flying && kTallGift.containsKey(widget.gift.pic))
            Positioned.fill(child: VideoGiftShow(gift: widget.gift, onDone: _showDone))
          else if (!flying && kVideoGift.containsKey(widget.gift.pic))
            Positioned.fill(child: VideoGiftShow(gift: widget.gift, onDone: _showDone))
          // every other gift: the same show as his videos - golden swirl, grows, bursts over the room
          // (lucky gifts keep their lucky show; lion run / rocket keep their own full-room ride)
          else if (!flying && widget.gift.tab != 'Lucky' && !kFullGift.contains(widget.gift.pic))
            Positioned.fill(child: SwirlBurstShow(gift: widget.gift, onDone: _showDone))
          else if (!flying && isGift3d(widget.gift))
            Positioned(left: 0, right: 0, bottom: 0, top: widget.top, child: Gift3dShow(gift: widget.gift, onDone: _showDone))
          else if (!flying && (giftAnimPath(widget.gift) != null || kFullGift.contains(widget.gift.pic)))
            Positioned.fill(child: BigGiftShow(gift: widget.gift, onDone: _showDone))
          else if (!flying)
            Positioned(
              left: widget.show.dx - showW / 2,
              top: widget.show.dy - showH / 2,
              width: showW,
              height: showH,
              child: giftAnimPath(widget.gift) != null
                  // his moving gift: shown big for 3 s, then it flies
                  ? _TimedShow(seconds: 3, style: widget.gift.name.hashCode.abs() % 6, onDone: _showDone, child: Center(child: giftPic(widget.gift, showW * 0.7)))
                  : SvgaView(giftSvga(widget.gift),
                      loops: 1,
                      onDone: _showDone,
                      placeholder: Center(child: pic(widget.gift.path, showW * 0.55))),
            ),
          if (!flying && widget.showLabel)
            // who sent it to whom: on the row of All / Chat / Gifts, in the free place right of them (owner 1 Jan: it covered
            // seats 1 and 2), so neither a seat nor a message is covered
            Positioned(
              left: widget.line?.dx ?? 6,
              right: 6,
              top: widget.line != null ? widget.line!.dy - GiftLabel.height / 2 : (box.maxHeight.isFinite ? box.maxHeight : MediaQuery.of(context).size.height) * .15,
              child: SlideTransition(
                position: Tween(begin: const Offset(1.1, 0), end: Offset.zero).animate(CurvedAnimation(parent: label, curve: Curves.easeOutCubic)),
                child: GiftLabel(gift: widget.gift, label: widget.label),
              ),
            ),
          if (flying)
            AnimatedBuilder(
              animation: fly,
              builder: (_, __) {
                final v = fly.value;
                final kids = <Widget>[];
                for (var k = 0; k < widget.targets.length; k++) {
                  kids.addAll(_flight(widget.show, widget.targets[k], bends[k], v));
                }
                return Stack(clipBehavior: Clip.none, children: kids);
              },
            ),
        ]);
      }),
    );
  }

  /// straight line from the show point to the person's seat
  Offset _at(Offset a, Offset b, double bend, double t) => Offset.lerp(a, b, t)!;

  List<Widget> _flight(Offset a, Offset b, double bend, double v) {
    final out = <Widget>[];
    final t = Curves.easeInOutSine.transform((v / 0.8).clamp(0.0, 1.0));
    // no sparkle trail (it looked like many lines): only the gifts themselves fly
    for (var i = 1; i <= 0; i++) {
      final tt = (t - i * 0.03).clamp(0.0, 1.0);
      if (t >= 1 || tt <= 0) continue;
      final p = _at(a, b, bend, tt);
      final s = 12.0 - i;
      out.add(Positioned(
        left: p.dx - s / 2,
        top: p.dy - s / 2,
        child: Container(
          width: s,
          height: s,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFE9A8).withValues(alpha: 1 - i / 11),
            boxShadow: [BoxShadow(color: const Color(0xFFFFC94D).withValues(alpha: 0.8), blurRadius: 8)],
          ),
        ),
      ));
    }
    // every play sends TWO gifts one after the other on the same straight line, with a clear gap
    const gap = 0.22;
    final t2 = Curves.easeInOutSine.transform(((v - gap) / 0.8).clamp(0.0, 1.0));
    if (v > gap && t2 < 1) {
      final p2 = _at(a, b, bend, t2);
      final s2 = (_startSize + (54 - _startSize) * Curves.easeIn.transform(t2)) * 0.85;
      out.add(Positioned(
        left: p2.dx - s2 / 2,
        top: p2.dy - s2 / 2,
        child: Opacity(opacity: 0.95, child: giftPic(widget.gift, s2)),
      ));
    }
    if (v < 0.8) {
      final p = _at(a, b, bend, t);
      // big -> small: from full size down to the size of the DP it lands on
      final size = _startSize + (54 - _startSize) * Curves.easeIn.transform(t);
      // soft glow behind the gift while it travels
      out.add(Positioned(
        left: p.dx - size * 0.6,
        top: p.dy - size * 0.6,
        child: Container(
          width: size * 1.2,
          height: size * 1.2,
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: const Color(0xFFFFD45E).withValues(alpha: 0.35), blurRadius: size * 0.4, spreadRadius: 2),
          ]),
        ),
      ));
      out.add(Positioned(
        left: p.dx - size / 2,
        top: p.dy - size / 2,
        child: Transform.rotate(
            angle: sin(t * pi * 2) * 0.12, child: giftPic(widget.gift, size)),
      ));
    } else {
      // landing: the gift pops on the mic with a gold ring burst
      final u = ((v - 0.8) / 0.2).clamp(0.0, 1.0);
      final ring = 40 + 70 * u;
      out.add(Positioned(
        left: b.dx - ring / 2,
        top: b.dy - ring / 2,
        child: Container(
          width: ring,
          height: ring,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD45E).withValues(alpha: 1 - u), width: 4 * (1 - u) + 1),
          ),
        ),
      ));
      final s = 50 * (1 + 0.3 * sin(u * pi)) * (1 - u * 0.4);
      out.add(Positioned(
        left: b.dx - s / 2,
        top: b.dy - s / 2,
        child: Opacity(opacity: (1 - u).clamp(0.0, 1.0), child: giftPic(widget.gift, s)),
      ));
      for (var i = 0; i < 8; i++) {
        final ang = i * pi / 4;
        final d = 20 + 45 * u;
        out.add(Positioned(
          left: b.dx + cos(ang) * d - 3,
          top: b.dy + sin(ang) * d - 3,
          child: Opacity(
            opacity: (1 - u).clamp(0.0, 1.0),
            child: Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFE9A8))),
          ),
        ));
      }
    }
    return out;
  }
}

/// Where the BOOST button stands: low on the left (owner 2 Jan), never on the right where the Send button is. While one
/// types ([keep] = keyboard + typing line) it is smaller and stands above the line and the lucky plate. Mehfil has its
/// games on the left, so there it goes left only while one types.
Widget comboSpot({required double keep, required Widget child}) {
  final typing = keep > 0, right = kVibe && !typing;
  return Positioned(
    left: right ? null : (typing ? 6 : 10),
    right: right ? 10 : null,
    bottom: typing ? keep + 72 : 64,
    child: typing ? Transform.scale(scale: .72, alignment: Alignment.bottomLeft, child: child) : child,
  );
}

/// Round BOOST button that appears after a gift is sent: tap again and again to send the
/// same gift to the same people (combo). Disappears after 5 s without a tap.
class ComboButton extends StatelessWidget {
  final Gift gift;
  final int combo;
  final int tick; // changes on every send to restart the countdown
  final VoidCallback onTap;
  final VoidCallback onEnd;
  const ComboButton(
      {super.key,
      required this.gift,
      required this.combo,
      required this.tick,
      required this.onTap,
      required this.onEnd});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(tick),
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(seconds: 5),
        onEnd: onEnd,
        builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, children: [
          if (combo > 1)
            TweenAnimationBuilder<double>(
              key: ValueKey('c$tick'),
              tween: Tween(begin: 1.6, end: 1),
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOutBack,
              builder: (_, s, __) => Transform.scale(
                scale: s,
                child: Text('x$combo',
                    style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        fontStyle: FontStyle.italic,
                        color: Color(0xFFFFD45E),
                        shadows: [Shadow(color: Color(0xFFFF3D7F), blurRadius: 10)])),
              ),
            ),
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox(
                width: 78,
                height: 78,
                child: CircularProgressIndicator(
                    value: v, strokeWidth: 4, color: const Color(0xFFFFD45E), backgroundColor: Colors.white12),
              ),
              Container(
                width: 66,
                height: 66,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0xFFFF6FA5), Color(0xFFB0124F)]),
                  boxShadow: [BoxShadow(color: Color(0x99FF3D7F), blurRadius: 14)],
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  giftPic(gift, 34),
                  const Text('BOOST',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}


class _TimedShow extends StatefulWidget {
  const _TimedShow({required this.seconds, required this.onDone, required this.child, this.style = 0, this.plain = false});
  final int seconds;
  /// entrance per gift so no two look the same: 0 pop, 1 from left, 2 from right, 3 from below, 4 spin-zoom, 5 drop from top
  final int style;
  final bool plain; // full-screen art that already moves by itself: no glow ring
  final VoidCallback onDone;
  final Widget child;
  @override
  State<_TimedShow> createState() => _TimedShowState();
}

class _TimedShowState extends State<_TimedShow> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(seconds: widget.seconds), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        // big entrance: pops in with a bounce, then floats with a turning golden glow and sparkles
        tween: Tween(begin: 0.0, end: 1),
        duration: Duration(milliseconds: widget.seconds * 1000),
        builder: (_, v, c) {
          final pop = Curves.elasticOut.transform((v * 3).clamp(0.0, 1.0));
          final out = v > 0.9 ? (1 - (v - 0.9) / 0.1) : 1.0;
          final t = v * widget.seconds * 2 * pi / 1.6;
          final inV = Curves.easeOutBack.transform((v * 3).clamp(0.0, 1.0));
          final sw = MediaQuery.of(context).size.width;
          final sh = MediaQuery.of(context).size.height;
          var enter = Offset.zero;
          var turn = 0.0;
          var sc = 0.2 + 0.8 * pop;
          switch (widget.style % 6) {
            case 1: enter = Offset(-sw * (1 - inV), 0); sc = 1; break;
            case 2: enter = Offset(sw * (1 - inV), 0); sc = 1; break;
            case 3: enter = Offset(0, sh * 0.5 * (1 - inV)); sc = 0.6 + 0.4 * inV; break;
            case 4: turn = (1 - inV) * 2 * pi; sc = 0.1 + 0.9 * inV; break;
            case 5: enter = Offset(0, -sh * 0.5 * (1 - Curves.bounceOut.transform((v * 3).clamp(0.0, 1.0)))); sc = 1; break;
          }
          if (widget.plain) { enter = Offset.zero; turn = 0; sc = 1; }
          return Opacity(
            opacity: out.clamp(0.0, 1.0),
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              if (!widget.plain)
              Transform.rotate(
                angle: t * 0.25,
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [
                      const Color(0xFFFFE08A).withValues(alpha: 0.45 * pop),
                      const Color(0xFFFFA726).withValues(alpha: 0.15 * pop),
                      Colors.transparent,
                    ]),
                  ),
                ),
              ),
              for (var k = 0; k < (widget.plain ? 0 : 10); k++)
                Transform.translate(
                  offset: Offset(cos(t * 0.6 + k * 0.63) * 120 * pop, sin(t * 0.6 + k * 0.63) * 120 * pop),
                  child: Icon(Icons.auto_awesome, size: 10 + 6 * sin(t * 2 + k).abs(), color: const Color(0xFFFFE9A8)),
                ),
              Transform.translate(
                offset: enter + Offset(0, widget.plain ? 0 : -8 * sin(t)),
                child: Transform.rotate(angle: turn, child: Transform.scale(scale: sc, child: c)),
              ),
            ]),
          );
        },
        child: widget.child,
      );
}

// ---------------------------------------------------------------- full-screen real gift show
/// His moving gifts play over the WHOLE room like a real effect (not a small picture):
/// rockets launch from the bottom into space with flame + smoke and stars rushing past;
/// jets fly across leaving contrails; yachts sail in on light waves; lions / dragons / boxes
/// charge in big with light rays, a flash and a shake. ~4.5 s, then onDone.
class BigGiftShow extends StatefulWidget {
  final Gift gift;
  final VoidCallback onDone;
  const BigGiftShow({super.key, required this.gift, required this.onDone});
  @override
  State<BigGiftShow> createState() => _BigGiftShowState();
}

class _BigGiftShowState extends State<BigGiftShow> with SingleTickerProviderStateMixin {
  late final String pic = widget.gift.pic;
  late final bool rocket = pic.contains('rkt') || widget.gift.name.toLowerCase().contains('rocket');
  late final bool jet = pic.contains('jet');
  late final bool yacht = pic.contains('yacht');
  late final AnimationController a =
      AnimationController(vsync: this, duration: Duration(milliseconds: rocket ? 4600 : 4400))
        ..forward().whenComplete(() {
          if (mounted) widget.onDone();
        });
  final rnd = Random(7);
  late final List<List<double>> stars = [for (var i = 0; i < 60; i++) [rnd.nextDouble(), rnd.nextDouble(), 0.5 + rnd.nextDouble()]];

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget _art(double size) {
    final p = giftAnimPath(widget.gift);
    final img = p != null
        ? _orStill(widget.gift, p, size)
        : pic.isEmpty
            ? const SizedBox()
            : giftPic(widget.gift, size);
    return hueTint(img, kVibe ? 22 : 0);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final w = box.maxWidth.isFinite ? box.maxWidth : MediaQuery.of(context).size.width;
        final h = box.maxHeight.isFinite ? box.maxHeight : MediaQuery.of(context).size.height;
        return AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final v = a.value;
            final fadeIn = (v / 0.08).clamp(0.0, 1.0), fadeOut = v > 0.88 ? (1 - (v - 0.88) / 0.12) : 1.0;
            final dim = (fadeIn * fadeOut).clamp(0.0, 1.0);
            final kids = <Widget>[
              // the room gets darker like the lights went down
              Positioned.fill(child: Container(color: Colors.black.withValues(alpha: 0.45 * dim))),
            ];
            if (rocket) {
              kids.addAll(_rocket(v, w, h, dim));
            } else {
              kids.addAll(_creature(v, w, h - giftFloor(context), dim)); // above the button bar
            }
            return IgnorePointer(child: Stack(clipBehavior: Clip.hardEdge, children: kids));
          },
        );
      });

  // ---- rocket: bottom -> into space
  List<Widget> _rocket(double v, double w, double h, double dim) {
    final size = w * 0.62;
    // slow lift-off, then faster and faster
    final lift = Curves.easeInCubic.transform(((v - 0.1) / 0.8).clamp(0.0, 1.0));
    final y = h + size * 0.2 - lift * (h + size * 1.4);
    final shake = v < 0.35 ? sin(v * 220) * 4 * (1 - v / 0.35) : 0.0;
    final cx = w / 2 + shake;
    final out = <Widget>[];
    // space: stars rushing down faster as it climbs
    out.add(Positioned.fill(
        child: Opacity(
            opacity: dim,
            child: CustomPaint(painter: _StarRush(stars, v, lift)))));
    // smoke clouds left behind (grow and fade)
    for (var i = 0; i < 14; i++) {
      final t0 = i / 14 * 0.9;
      if (v < t0 + 0.08) continue;
      final age = ((v - t0) / 0.5).clamp(0.0, 1.0);
      final ly = h + size * 0.2 - Curves.easeInCubic.transform(((t0 - 0.1) / 0.8).clamp(0.0, 1.0)) * (h + size * 1.4) + size * 0.45;
      final r = 40 + 120 * age;
      out.add(Positioned(
        left: cx - r + sin(i * 1.7) * 30 * age,
        top: ly - r / 2,
        child: Opacity(
          opacity: ((1 - age) * 0.55 * dim).clamp(0.0, 1.0),
          child: Container(
              width: r * 2,
              height: r,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(r),
                  gradient: const RadialGradient(colors: [Color(0xFFEDE6DC), Color(0x00BDB3A6)]))),
        ),
      ));
    }
    // flame under the rocket
    final fl = 0.8 + 0.2 * sin(v * 90);
    out.add(Positioned(
      left: cx - size * 0.16,
      top: y + size * 0.78,
      child: Container(
        width: size * 0.32,
        height: size * 0.75 * fl * (0.6 + lift),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size),
          gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFFFFF), Color(0xFFFFE08A), Color(0xFFFF8A1E), Color(0x00FF3D00)]),
          boxShadow: const [BoxShadow(color: Color(0xAAFF9A1E), blurRadius: 40, spreadRadius: 8)],
        ),
      ),
    ));
    out.add(Positioned(left: cx - size / 2, top: y, child: _art(size)));
    // flash + gold burst when it leaves the top
    if (v > 0.82) {
      final b = ((v - 0.82) / 0.18).clamp(0.0, 1.0);
      out.add(Positioned.fill(
          child: CustomPaint(painter: _Burst(Offset(w / 2, h * 0.12), b, const Color(0xFFFFD45E)))));
    }
    return out;
  }

  // ---- jets / yachts / lions / dragons / boxes
  List<Widget> _creature(double v, double w, double h, double dim) {
    final out = <Widget>[];
    final size = min(w * (jet ? 1.05 : 1.15), h * 1.2);
    final inV = Curves.easeOutBack.transform((v / 0.22).clamp(0.0, 1.0));
    final t = v * 4.4 * 2 * pi;
    // turning light rays behind
    out.add(Positioned.fill(
        child: Opacity(opacity: 0.85 * dim, child: CustomPaint(painter: _Rays(t * 0.08, Offset(w / 2, h * 0.42))))));
    double x, y, sc = 1, rot = 0;
    if (jet) {
      // flies in from bottom-left, crosses the room and leaves top-right
      final p = Curves.easeInOutSine.transform(v);
      x = -size * 0.6 + p * (w + size * 1.2) - size / 2;
      y = h * 0.62 - p * h * 0.42 - size / 2;
      rot = -0.18;
      // contrails
      for (var i = 0; i < 18; i++) {
        final pp = (p - i * 0.018).clamp(0.0, 1.0);
        final tx = -size * 0.6 + pp * (w + size * 1.2) - size * 0.25;
        final ty = h * 0.62 - pp * h * 0.42 + size * 0.05;
        out.add(Positioned(
            left: tx,
            top: ty,
            child: Opacity(
                opacity: ((1 - i / 18) * 0.5 * dim).clamp(0.0, 1.0),
                child: Container(width: 26, height: 10, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8))))));
      }
    } else if (yacht) {
      // sails in from the left on glowing waves, rests, sails out right
      final p = v < 0.35 ? Curves.easeOutCubic.transform(v / 0.35) : (v > 0.78 ? 1 + Curves.easeInCubic.transform((v - 0.78) / 0.22) : 1.0);
      x = -size + p * (w / 2 + size / 2) - size / 2 + size / 2;
      x = (-size) + p * ((w - size) / 2 + size);
      y = h * 0.42 - size / 2 + sin(t * 0.5) * 10;
      rot = sin(t * 0.5) * 0.03;
      out.add(Positioned(
          left: 0,
          right: 0,
          top: h * 0.42 + size * 0.28,
          child: Opacity(
              opacity: 0.7 * dim,
              child: CustomPaint(size: Size(w, 60), painter: _Waves(t)))));
    } else {
      // charges in big from far away, holds with a breathing glow, a flash + shake on arrival
      x = (w - size) / 2;
      y = h * 0.42 - size / 2;
      sc = 0.15 + 0.85 * inV + 0.03 * sin(t);
      final shake = v > 0.18 && v < 0.3 ? sin(v * 300) * 6 : 0.0;
      x += shake;
      if (v > 0.16 && v < 0.34) {
        final b = ((v - 0.16) / 0.18).clamp(0.0, 1.0);
        out.add(Positioned.fill(child: CustomPaint(painter: _Burst(Offset(w / 2, h * 0.42), b, const Color(0xFFFFE08A)))));
      }
    }
    out.add(Positioned(
      left: x,
      top: y,
      child: Transform.rotate(angle: rot, child: Transform.scale(scale: sc, child: _art(size))),
    ));
    // falling gold sparkles over everything
    out.add(Positioned.fill(child: Opacity(opacity: dim, child: CustomPaint(painter: _Sparkle(stars, v)))));
    return out;
  }
}

class _StarRush extends CustomPainter {
  final List<List<double>> s;
  final double v, speed;
  _StarRush(this.s, this.v, this.speed);
  @override
  void paint(Canvas c, Size z) {
    final p = Paint()..strokeCap = StrokeCap.round;
    for (final st in s) {
      final y = ((st[1] + v * (0.6 + 3 * speed) * st[2]) % 1.0) * z.height;
      final len = 4 + 90 * speed * st[2];
      p
        ..color = Colors.white.withValues(alpha: 0.35 + 0.5 * st[2] / 1.5)
        ..strokeWidth = 1.2 + st[2];
      c.drawLine(Offset(st[0] * z.width, y), Offset(st[0] * z.width, y - len), p);
    }
  }

  @override
  bool shouldRepaint(_StarRush o) => true;
}

class _Burst extends CustomPainter {
  final Offset c0;
  final double b;
  final Color col;
  _Burst(this.c0, this.b, this.col);
  @override
  void paint(Canvas c, Size z) {
    final p = Paint();
    c.drawCircle(c0, 30 + 260 * b,
        p..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.7 * (1 - b)), col.withValues(alpha: 0.4 * (1 - b)), Colors.transparent]).createShader(Rect.fromCircle(center: c0, radius: 30 + 260 * b)));
    final dot = Paint()..color = col.withValues(alpha: 1 - b);
    for (var i = 0; i < 28; i++) {
      final ang = i / 28 * 2 * pi;
      final r = 20 + 220 * Curves.easeOut.transform(b);
      c.drawCircle(c0 + Offset(cos(ang) * r, sin(ang) * r), 3.5 * (1 - b) + 1, dot);
    }
  }

  @override
  bool shouldRepaint(_Burst o) => true;
}

class _Rays extends CustomPainter {
  final double t;
  final Offset c0;
  _Rays(this.t, this.c0);
  @override
  void paint(Canvas c, Size z) {
    final r = z.longestSide;
    for (var i = 0; i < 14; i++) {
      final a0 = t + i * 2 * pi / 14;
      final path = Path()
        ..moveTo(c0.dx, c0.dy)
        ..lineTo(c0.dx + cos(a0) * r, c0.dy + sin(a0) * r)
        ..lineTo(c0.dx + cos(a0 + 0.12) * r, c0.dy + sin(a0 + 0.12) * r)
        ..close();
      c.drawPath(
          path,
          Paint()
            ..shader = RadialGradient(colors: const [Color(0x66FFE08A), Color(0x00FFE08A)])
                .createShader(Rect.fromCircle(center: c0, radius: r * 0.7)));
    }
  }

  @override
  bool shouldRepaint(_Rays o) => true;
}

class _Waves extends CustomPainter {
  final double t;
  _Waves(this.t);
  @override
  void paint(Canvas c, Size z) {
    for (var k = 0; k < 3; k++) {
      final path = Path()..moveTo(0, z.height);
      for (var x = 0.0; x <= z.width; x += 6) {
        path.lineTo(x, 14 + k * 12 + sin(x / 38 + t * 0.8 + k) * 7);
      }
      path
        ..lineTo(z.width, z.height)
        ..close();
      c.drawPath(path, Paint()..color = const Color(0xFF4FC3F7).withValues(alpha: 0.18 + 0.1 * k));
    }
  }

  @override
  bool shouldRepaint(_Waves o) => true;
}

class _Sparkle extends CustomPainter {
  final List<List<double>> s;
  final double v;
  _Sparkle(this.s, this.v);
  @override
  void paint(Canvas c, Size z) {
    final p = Paint();
    for (final st in s) {
      final y = ((st[1] + v * 0.5 * st[2]) % 1.0) * z.height;
      final tw = 0.5 + 0.5 * sin(v * 40 + st[0] * 20);
      p.color = const Color(0xFFFFE9A8).withValues(alpha: 0.8 * tw);
      c.drawCircle(Offset(st[0] * z.width, y), 1.5 + 2 * st[2] * tw, p);
    }
  }

  @override
  bool shouldRepaint(_Sparkle o) => true;
}
