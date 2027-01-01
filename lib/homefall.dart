// Small balloons, gold stars and party poppers fall once over Home when the app opens (owner 1 Jan 2027: once from
// top to bottom and then it is over; 2 seconds in all was "very fast, they should come slowly"). Second only. Our own 3D art: tools/homefall/art.py, assets/home_fall_*.webp.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'flavor.dart';

class HomeFall extends StatefulWidget {
  /// Home is the page on the screen
  final bool on;
  const HomeFall({super.key, required this.on});

  /// from the first one at the top until the last one is gone
  static const time = Duration(milliseconds: 5500);

  /// Back only hides the app; away longer than this counts as opening it again (a photo picker or a call does not)
  static const away = Duration(minutes: 5);

  @override
  State<HomeFall> createState() => _HomeFallState();
}

class _HomeFallState extends State<HomeFall> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _pics = [AssetImage('assets/home_fall_balloons.webp'), AssetImage('assets/home_fall_star.webp'), AssetImage('assets/home_fall_popper.webp')];
  late final _c = AnimationController(vsync: this, duration: HomeFall.time);
  List<_Bit> _bits = const [];
  DateTime? _left;

  @override
  void initState() {
    super.initState();
    if (kVibe) return;
    WidgetsBinding.instance.addObserver(this);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _bits = const []);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    if (!mounted) return;
    // the pictures first, then a moment for the page itself to come in
    await Future.wait([for (final p in _pics) precacheImage(p, context), Future.delayed(const Duration(milliseconds: 450))]);
    if (!mounted || !widget.on || ModalRoute.of(context)?.isCurrent == false) return;
    setState(() => _bits = _Bit.rain(math.Random()));
    _c.forward(from: 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      _left = DateTime.now();
    } else if (s == AppLifecycleState.resumed) {
      final l = _left;
      _left = null;
      if (l != null && DateTime.now().difference(l) >= HomeFall.away) _start();
    }
  }

  @override
  void didUpdateWidget(HomeFall old) {
    super.didUpdateWidget(old);
    if (!widget.on && _bits.isNotEmpty) {
      _c.stop();
      _bits = const [];
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_bits.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: LayoutBuilder(
            builder: (_, box) => Stack(clipBehavior: Clip.hardEdge, children: [
              for (final b in _bits)
                AnimatedBuilder(
                  animation: _c,
                  builder: (_, child) {
                    final t = ((_c.value - b.from) / b.span).clamp(0.0, 1.0);
                    // one even, slow speed, swinging softly
                    final y = -b.size + (box.maxHeight + b.size * 2) * t;
                    final swing = math.sin(t * math.pi * 2 * b.swings + b.phase);
                    return Positioned(
                      left: b.x * box.maxWidth - b.size / 2 + swing * 12,
                      top: y,
                      width: b.size,
                      height: b.size,
                      child: Transform.rotate(angle: swing * b.tilt + b.turn * t, child: child),
                    );
                  },
                  child: Image(image: _pics[b.pic], fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Bit {
  final int pic;
  final double x, size, from, span, phase, swings, tilt, turn;
  const _Bit(this.pic, this.x, this.size, this.from, this.span, this.phase, this.swings, this.tilt, this.turn);

  /// 18 of them, six of each, spread over the whole width and never all at one height
  static List<_Bit> rain(math.Random r) {
    const n = 18;
    final cols = [for (var i = 0; i < n; i++) i]..shuffle(r);
    return [
      for (var i = 0; i < n; i++)
        () {
          final pic = i % 3, span = .68 + r.nextDouble() * .08;
          return _Bit(
            pic,
            (cols[i] + .2 + r.nextDouble() * .6) / n,
            (pic == 0 ? 38 : 34) + r.nextDouble() * 8,
            (1 - span) * i / (n - 1),
            span,
            r.nextDouble() * math.pi * 2,
            .6 + r.nextDouble() * .5,
            pic == 0 ? .12 : .25, // balloons stay upright
            pic == 1 ? (r.nextBool() ? 1.2 : -1.2) : 0, // stars turn
          );
        }(),
    ];
  }
}
