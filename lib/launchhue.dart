// Owner 20 Dec 11:13 pm: the Home header, the bottom bar and the Me page background change
// colour a little every time the app opens (same art, slightly different shade each launch).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'flavor.dart';

/// picked once per app start: a small hue turn, never (almost) zero so the change is visible
final double kLaunchHue = () {
  final r = math.Random();
  final a = 0.10 + r.nextDouble() * 0.20; // 6..17 degrees - a light change only
  return r.nextBool() ? a : -a;
}();

/// the golden Home look turns a little only towards orange and red (towards green the gold looks dirty)
final double kGoldHue = -kLaunchHue.abs() * .35;
Widget goldTint(Widget child) => ColorFiltered(colorFilter: launchHueFilter(kGoldHue), child: child);

ColorFilter launchHueFilter([double? turn]) {
  final a = turn ?? kLaunchHue;
  final c = math.cos(a), sn = math.sin(a);
  const lr = 0.213, lg = 0.715, lb = 0.072;
  return ColorFilter.matrix(<double>[
    lr + c * (1 - lr) + sn * (-lr), lg + c * (-lg) + sn * (-lg), lb + c * (-lb) + sn * (1 - lb), 0, 0,
    lr + c * (-lr) + sn * 0.143, lg + c * (1 - lg) + sn * 0.140, lb + c * (-lb) + sn * (-0.283), 0, 0,
    lr + c * (-lr) + sn * (-(1 - lr)), lg + c * (-lg) + sn * lg, lb + c * (1 - lb) + sn * lb, 0, 0,
    0, 0, 0, 1, 0,
  ]);
}

Widget launchTint(Widget child) => ColorFiltered(colorFilter: launchHueFilter(), child: child);

/// a soft multi-colour wash, also picked once per app start (very see-through, only the
/// background's look changes - nothing moves, every button stays in its place)
const _kWash = [
  kVibe ? Color(0xFFFFD36A) : Color(0xFFFF6FB5), Color(0xFF7C5CFF), Color(0xFF34D6C8), Color(0xFFFFB347),
  Color(0xFF5AA9FF), Color(0xFFB0FF6A), Color(0xFFFF5E5E), Color(0xFFE0A8FF),
];
final List<Color> kLaunchWash = () {
  final r = math.Random();
  final l = [..._kWash]..shuffle(r);
  return l.take(3).toList();
}();
final Alignment kLaunchWashFrom = [Alignment.topLeft, Alignment.topRight, Alignment.topCenter, Alignment.centerLeft][math.Random().nextInt(4)];

BoxDecoration launchWash({double alpha = 0.12}) => BoxDecoration(
      gradient: LinearGradient(
        begin: kLaunchWashFrom,
        end: -kLaunchWashFrom,
        colors: [for (final c in kLaunchWash) c.withOpacity(alpha)],
      ),
    );
