// Gift sounds (owner 28 Dec: "kisi gift ki awaaz nahi aati"). Short files in assets/snd, all free to use (CC0), only the
// roaring lion has the sound of his own video. Played by the voice engine itself, only on this phone and softer than the
// people talking, so it neither goes out through the mic nor turns the room into a phone call.
import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'rtc.dart';
import 'ui.dart' show Gift;

class GiftSound {
  /// Menu > Sound: OFF in the open room
  static bool on = true;
  static final _path = <String, String>{};
  static DateTime _lastSmall = DateTime(2000);
  static int _id = 0;
  static const _own = {
    'ga_roarlion': 'king', 'ga_lion': 'lion', 'ga_lionrun': 'lionrun', 'ga_lion_l': 'lionking', 'ga_goldrocket': 'goldrocket', 'ga_goldjet': 'goldjet', 'ga_royaljet': 'royaljet',
    'ga_redkiss': 'redkiss', 'ga_loveheart': 'loveheart', 'ga_loveballoon': 'loveballoon', 'ga_lovelock': 'lovelock', 'ga_loveswans': 'loveswans', 'ga_diamondring': 'diamondring', 'ga_treasurechest': 'treasurechest', 'ga_royalcrown': 'royalcrown', 'ga_royalship': 'royalship', 'ga_dreamcastle': 'dreamcastle', 'ga_firephoenix': 'firephoenix',
    'ga_crownluxury': 'rolls', 'ga_bluesports': 'bluesports', 'ga_redsports': 'redsports', 'ga_blacksuv': 'suv', 'ga_sedan': 'sedan', 'ga_vintagecar': 'vintage',
    'gx_king': 'rolls', 'gx_pearl': 'sedan', 'gx_volt': 'bluesports', 'gx_flame': 'redsports', 'gx_storm': 'suv', 'gx_vintage': 'vintage',
    'boxrkt1': 'boxrkt1', 'boxrkt2': 'boxrkt2', 'boxrkt3': 'boxrkt3', 'boxrkt4': 'boxrkt4', // Treasure Rocket boxes
    'svga_yacht_rose_icon': 'sea2', 'ga_rosebloom': 'rose2',
  };
  static const _phone = MethodChannel('second/keepalive');

  /// which file belongs to a gift
  static String of(Gift g) {
    final p = g.pic;
    bool has(List<String> l) => l.any(p.contains);
    // every lion and every car its own voice (owner 28 Dec); the whole-screen lion the heaviest of all
    final own = _own[p];
    if (own != null) return own;
    if (has(const ['tiger', 'panther'])) return 'tiger';
    if (p.contains('dragon')) return 'dragon';
    if (p.contains('phoenix')) return 'fire';
    if (p.contains('lion')) return 'roar';
    if (p.contains('heli')) return 'heli';
    if (p.contains('rkt') || p.contains('rocket')) return 'rocket';
    if (p.contains('yacht')) return 'sea';
    if (has(const ['airplane', 'gx_plane'])) return 'plane';
    if (p.contains('jet')) return 'jet';
    if (has(const ['parrot', 'macaw', 'peacock'])) return 'bird';
    if (has(const ['sedan', 'suv', 'sports', 'vintage', 'luxury', '_car', 'gx_flame', 'gx_pearl', 'gx_storm', 'gx_king', 'gx_volt'])) return 'car';
    if (p.contains('bell')) return 'bell';
    if (has(const ['sack', 'lk_coin', 'horseshoe', 'chest'])) return 'coins';
    if (p.contains('fish')) return 'splash';
    if (has(const ['emerald', 'diamond', 'lk_key'])) return 'glass';
    if (has(const ['lamp', 'lantern', 'orb', 'moon', 'crescent', 'chariot'])) return 'magic';
    if (p.contains('rose')) return 'rose';
    if (has(const ['heart', 'teddy', 'cp_', 'gift_love'])) return 'love';
    return 'sparkle';
  }

  /// [small]: lucky gifts and quick taps, softer and never one over the other
  static Future<void> play(Gift g, {bool small = false}) async {
    if (!on || Rtc.inPhoneCall || Rtc.liveHidden) return;
    final st = WidgetsBinding.instance.lifecycleState;
    if (st != null && st != AppLifecycleState.resumed && st != AppLifecycleState.inactive) return;
    if (small) {
      final now = DateTime.now();
      if (now.difference(_lastSmall).inMilliseconds < 900) return;
      _lastSmall = now;
    }
    final e = Rtc.engine;
    final f = of(g);
    if (e == null) {
      // outside a room (the worldwide lion) there is no voice engine: the phone plays it itself. In a room whose voice waits
      // for a call to end it stays silent (the phone side looks for the call).
      try {
        await _phone.invokeMethod('snd', {'path': 'assets/snd/$f.mp3', 'vol': small ? .35 : (f == 'king' ? 1.0 : .75)});
      } catch (_) {}
      return;
    }
    try {
      final path = _path[f] ??= (await e.getAssetAbsolutePath('assets/snd/$f.mp3')) ?? '';
      if (path.isEmpty) return;
      _id = _id % 6 + 1;
      await e.playEffect(soundId: 7000 + _id, filePath: path, loopCount: 0, pitch: 1, pan: 0, gain: small ? 34 : (f == 'king' ? 100 : 72), publish: false);
    } catch (_) {}
  }
}
