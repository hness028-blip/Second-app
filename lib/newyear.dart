// The New Year look (owner 31 Dec: "like this picture, the borders like that, but our own colours"). Second only.
// Pearl white with silver (his choice of 31 Dec, after orange, pink, blue and purple were turned down). Our own palace with coloured fireworks and lanterns on top, and every card glossy in its own colour, gold only on
// the edges (owner 31 Dec: "not everything gold, nice colours").
// Everything stands still (no work for the phone). It ends by itself on 15 January; the owner can switch it off
// earlier in Owner center > App control. Off = exactly the look from before.
// Art: tools/newyear/ and assets/ny_*.webp.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'flavor.dart';
import 'ui.dart' show kSub;

class NewYear {
  static final _end = DateTime(2027, 1, 15);
  static bool _off = false;

  /// tells Home when the owner's switch turned
  static final tick = ValueNotifier<int>(0);

  static bool get on => !kVibe && !_off && DateTime.now().isBefore(_end);

  /// the switch as this phone last saw it, before the server answers
  static Future<void> load() async {
    if (kVibe) return;
    try {
      _off = (await SharedPreferences.getInstance()).getBool('newYearOff') ?? false;
    } catch (_) {}
  }

  /// the owner's settings arrived
  static void apply(Map<String, dynamic> cfg) {
    final off = cfg['newYearOff'] == true;
    if (kVibe || off == _off) return;
    _off = off;
    tick.value++;
    SharedPreferences.getInstance().then((p) => p.setBool('newYearOff', off)).catchError((_) => false);
  }

  /// round buttons and the chosen chip / tab: ruby
  static const btn = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF59AAE), Color(0xFFDA4163), Color(0xFFCB2850), Color(0xFFB4123C)], stops: [0, .46, .5, 1]);

  /// every page: pearl white with silver (Affi picked it 31 Dec)
  static const page = LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white, Color(0xFFF1F4F9), Color(0xFFFBFCFE), Color(0xFFE9EEF5)], stops: [.26, .45, .7, 1]);

  /// the two inks on it
  static const ink = Color(0xFF28304A), soft = Color(0xFF544A60);

  /// words on the picture
  static const glow = [Shadow(color: Colors.white, blurRadius: 5), Shadow(color: Colors.white, blurRadius: 10)];

  static const _gold = [Color(0xFFFFF6C8), Color(0xFFF0B32C), Color(0xFFFFF3B0), Color(0xFFB8720C), Color(0xFFFFD866), Color(0xFFB06A08)];
  static const _silver = [Colors.white, Color(0xFFA9B6C8), Colors.white, Color(0xFF7D8BA0), Color(0xFFE8EEF6), Color(0xFF8492A8)];
  static const _bronze = [Color(0xFFFFE9DA), Color(0xFFD08A62), Color(0xFFFFE0CC), Color(0xFF91502E), Color(0xFFF0B494), Color(0xFF8C4A2A)];

  /// shining metal edge: 1 gold, 2 silver, 3 bronze
  static LinearGradient metal(int rank) => LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight, colors: rank == 2 ? _silver : rank == 3 ? _bronze : _gold, stops: const [0, .25, .45, .65, .85, 1]);
}

/// the quiet text colour of a line that stands on a pearl or on a dark page
Color get nySub => NewYear.on ? NewYear.soft : kSub;

/// the colours the cards take in turn
enum NyTint {
  rose(Color(0xFFFFF0F6), Color(0xFFFFC4DC), Color(0xFFF0408A), Color(0xFFC02870), Color(0xFF7A1656)),
  blue(Color(0xFFF0F7FF), Color(0xFFBFDCFF), Color(0xFF2C80F0), Color(0xFF2A62D0), Color(0xFF1A2F86)),
  green(Color(0xFFF1FFF8), Color(0xFFB4F0D2), Color(0xFF10A06A), Color(0xFF129060), Color(0xFF0A4E46)),
  violet(Color(0xFFF7F1FF), Color(0xFFD6C0FF), Color(0xFF8A40F0), Color(0xFF8038D8), Color(0xFF42187E)),
  orange(Color(0xFFFFF6EA), Color(0xFFFFD8A4), Color(0xFFE8720C), Color(0xFFD06020), Color(0xFF742A2A));

  final Color top, low, edge, dark, dark2;
  const NyTint(this.top, this.low, this.edge, this.dark, this.dark2);
  static NyTint at(int i) => values[i % values.length];

  /// a room's card has the colour of its picture frame
  static NyTint frame(String f) => switch (f) { 'rose' => rose, 'crystal' => blue, 'emerald' => green, 'amethyst' => violet, _ => orange };
}

/// the picture behind the top of a page: as wide as the page, fades out below
class NyHeader extends StatelessWidget {
  const NyHeader({super.key});
  @override
  Widget build(BuildContext context) => Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: IgnorePointer(child: Image.asset('assets/ny_header.webp', fit: BoxFit.fitWidth, gaplessPlayback: true)));
}

/// room for the words "Happy New Year", put first inside a SafeArea
class NyGap extends StatelessWidget {
  const NyGap({super.key});
  @override
  Widget build(BuildContext context) {
    final q = MediaQueryData.fromView(View.of(context)); // SafeArea has taken the top away below it
    return SizedBox(height: math.max(0.0, q.size.width * .215 - q.padding.top));
  }
}

/// pearl page with the picture on top; everything on it writes in dark ink
class NyPage extends StatelessWidget {
  final Widget child;
  const NyPage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(gradient: NewYear.page),
        child: Stack(fit: StackFit.expand, children: [const NyHeader(), NyInk(child: child)]),
      );
}

/// dark ink for texts, icons and lines that have no colour of their own
class NyInk extends StatelessWidget {
  final Widget child;
  const NyInk({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Theme(
        data: ThemeData(
            brightness: Brightness.light,
            useMaterial3: true,
            fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
            fontFamilyFallback: Theme.of(context).textTheme.bodyMedium?.fontFamilyFallback,
            colorScheme: const ColorScheme.light(primary: Color(0xFFC21543), onSurface: NewYear.ink)),
        child: Material(
            type: MaterialType.transparency,
            child: DefaultTextStyle.merge(style: const TextStyle(color: NewYear.ink), child: IconTheme.merge(data: const IconThemeData(color: NewYear.ink), child: child))),
      );
}

/// glossy card with a shining edge, in one of the colours; light for Home and Games, else dark
class NyCard extends StatelessWidget {
  final Widget? child;
  final NyTint tint;
  final bool light;
  final double radius, line;
  final int rank; // 1, 2, 3: gold, silver, bronze edge
  const NyCard(this.tint, {super.key, this.child, this.light = false, this.radius = 16, this.line = 1.6, this.rank = 0});
  @override
  Widget build(BuildContext context) {
    final e = tint.edge, r = BorderRadius.circular(radius - line);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: rank > 0 ? NewYear.metal(rank) : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.white, e, Color.lerp(e, Colors.white, .6)!, e, const Color(0xFFFFE9A8)],
            stops: const [0, .25, .45, .7, 1]),
        boxShadow: [BoxShadow(color: rank > 0 || !light ? const Color(0x40000000) : e.withValues(alpha: .3), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Padding(
        padding: EdgeInsets.all(line),
        child: DecoratedBox(
          decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                  begin: light ? Alignment.topLeft : Alignment.topCenter,
                  end: light ? Alignment.bottomRight : Alignment.bottomCenter,
                  colors: light ? [Colors.white, tint.top, tint.low] : [Color.lerp(tint.edge, Colors.white, .25)!, tint.dark])),
          child: DecoratedBox(
            decoration: BoxDecoration(
                borderRadius: r,
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: light ? .7 : .3), Colors.white.withValues(alpha: light ? .15 : .05), Colors.white.withValues(alpha: 0)],
                    stops: const [0, .44, .46])),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// glossy button shape with a white edge
BoxDecoration nyButton(double radius) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: NewYear.btn,
    border: Border.all(color: Colors.white, width: 1.4),
    boxShadow: const [BoxShadow(color: Color(0x55601028), blurRadius: 5, offset: Offset(0, 2))]);
