// Owner 20 Dec 11:13 pm: the Home header, the bottom bar and the Me page background change
// colour a little every time the app opens (same art, slightly different shade each launch).
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// picked once per app start: a small hue turn, never (almost) zero so the change is visible
final double kLaunchHue = () {
  final r = math.Random();
  final a = 0.12 + r.nextDouble() * 0.28; // 7..23 degrees
  return r.nextBool() ? a : -a;
}();

ColorFilter launchHueFilter() {
  final a = kLaunchHue;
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
