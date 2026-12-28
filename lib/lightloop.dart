// Light and smooth (owner 26 Dec: "bilkul light weight"). Shining names, IDs, badges, bubbles, room backgrounds and
// frames move without end. Each one asked for a new screen 60-120 times a second, on every page, so the phone never
// rested and everything else (scrolling, voice, opening a room) had to wait. Now all endless movements share ONE clock
// of 24 pictures a second, stand still on pages that are not on the screen, and stop when the app is not in front.
// Gift shows, games and anything that runs once keep the full speed.
import 'dart:async';

import 'package:flutter/animation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// the app is not in front (home button, other app, screen off): work that only feeds the screen can wait
bool get appHidden {
  final st = WidgetsBinding.instance.lifecycleState;
  return st != null && st != AppLifecycleState.resumed && st != AppLifecycleState.inactive;
}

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

  // battery (owner 28 Dec): nobody touched the phone for 25 s (listening in a room) = 14 pictures a second instead of 24
  static const _calm = Duration(milliseconds: 71);
  static int _touched = 0;
  static bool _slow = false, _watch = false;
  static void _touch(PointerEvent _) {
    _touched = _clock.elapsedMilliseconds;
    if (_slow) _pace(false);
  }

  static void _pace(bool slow) {
    _slow = slow;
    if (_timer == null) return;
    _timer!.cancel();
    _timer = Timer.periodic(slow ? _calm : _step, _beat);
  }

  final _Catch _k;
  bool _on = false, _setting = false, _mirror = false;
  int _from = 0;

  LightLoop._(this._k, Duration? duration) : super(vsync: _k, duration: duration);
  factory LightLoop({required TickerProvider vsync, Duration? duration}) => LightLoop._(_Catch(vsync), duration);

  static void _beat(Timer _) {
    if (appHidden) return;
    final now = _clock.elapsedMilliseconds;
    if (!_slow && now - _touched > 25000) _pace(true);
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
    if (!_watch) {
      _watch = true;
      _touched = _clock.elapsedMilliseconds;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_touch);
    }
    _timer ??= Timer.periodic(_slow ? _calm : _step, _beat);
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
