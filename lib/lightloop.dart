// Light and smooth (owner 26 Dec: "bilkul light weight"). Shining names, IDs, badges, bubbles, room backgrounds and
// frames move without end. Each one asked for a new screen 60-120 times a second, on every page, so the phone never
// rested and everything else (scrolling, voice, opening a room) had to wait. Now all endless movements share ONE clock
// of 24 pictures a second, stand still on pages that are not on the screen, and stop when the app is not in front.
// Gift shows, games and anything that runs once keep the full speed.
import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class _Catch implements TickerProvider {
  final TickerProvider real;
  Ticker? ticker;
  _Catch(this.real);
  @override
  Ticker createTicker(TickerCallback onTick) => ticker = real.createTicker(onTick);
}

class LightLoop extends AnimationController {
  static const _step = Duration(milliseconds: 42);
  static final _all = <LightLoop>{};
  static final _clock = Stopwatch()..start();
  static Timer? _timer;

  final _Catch _k;
  bool _on = false, _setting = false, _mirror = false;
  int _from = 0;

  LightLoop._(this._k, Duration? duration) : super(vsync: _k, duration: duration);
  factory LightLoop({required TickerProvider vsync, Duration? duration}) => LightLoop._(_Catch(vsync), duration);

  static void _beat(Timer _) {
    final st = WidgetsBinding.instance.lifecycleState;
    if (st != null && st != AppLifecycleState.resumed && st != AppLifecycleState.inactive) return;
    final now = _clock.elapsedMilliseconds;
    for (final l in _all.toList()) {
      if (l._on && !(l._k.ticker?.muted ?? false)) l._move(now);
    }
  }

  void _move(int now) {
    final ms = duration?.inMilliseconds ?? 0;
    if (ms <= 0) return;
    var v = (now - _from) / ms;
    if (_mirror) {
      v %= 2;
      if (v > 1) v = 2 - v;
    } else {
      v %= 1;
    }
    _setting = true;
    try {
      value = v.clamp(0.00001, 0.99999);
    } finally {
      _setting = false;
    }
  }

  @override
  TickerFuture repeat({double? min, double? max, bool reverse = false, Duration? period, int? count}) {
    _mirror = reverse;
    _from = _clock.elapsedMilliseconds;
    _on = true;
    _all.add(this);
    _timer ??= Timer.periodic(_step, _beat);
    return TickerFuture.complete();
  }

  void _off() {
    _on = false;
    _all.remove(this);
    if (_all.isEmpty) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  bool get isAnimating => _on || super.isAnimating;

  @override
  void stop({bool canceled = true}) {
    if (_setting) return; // only the next picture of the loop
    _off();
    super.stop(canceled: canceled);
  }

  @override
  void dispose() {
    _off();
    super.dispose();
  }
}
