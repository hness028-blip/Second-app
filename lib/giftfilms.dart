// Gift films are on the phone before somebody plays them (owner 1 Jan: a gift must be on the screen at once, not a minute later).
// On Wi-Fi the films of all gifts in the list come by themselves, one after another and slowly, the worldwide ones first.
// On paid mobile data nothing comes ahead: only the gift that is picked in the panel or played (pack.dart rush).
import 'dart:async';

import 'package:flutter/services.dart';

import 'flavor.dart';
import 'giftfly.dart' show giftAnimPath, giftIsLuxury, giftSvga;
import 'lightloop.dart' show appHidden;
import 'pack.dart';
import 'swirlshow.dart' show kWorldGifts;
import 'ui.dart';

class GiftFilms {
  static const _phone = MethodChannel('second/keepalive');
  static Timer? _t;
  static bool _busy = false;

  /// the moving picture a gift plays
  static String? film(Gift g) => g.tab == 'Custom' || g.tab == 'Old' ? null : giftAnimPath(g) ?? (giftIsLuxury(g) ? 'assets/svga/${giftSvga(g)}.svga' : null);

  /// all of them, the worldwide ones first
  static List<String> get all => {
        for (final w in const [true, false])
          for (final g in kGifts)
            if (kWorldGifts.contains(g.pic) == w && film(g) != null) film(g)!,
      }.toList();

  static void start() {
    if (_t != null || kVibe) return;
    _t = Timer(const Duration(seconds: 15), _go);
  }

  static void soon(Gift g) {
    final f = film(g);
    if (f != null) unawaited(Pack.rush(f));
  }

  static Future<bool> _free() async {
    try {
      return !appHidden && await _phone.invokeMethod<bool>('wifi') == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _go() async {
    if (_busy) return;
    _busy = true;
    var left = false;
    try {
      for (final f in all) {
        if (await Pack.here(f)) continue;
        if (!await _free()) {
          left = true;
          break;
        }
        try {
          await Pack.get(f, calm: true);
        } catch (_) {
          left = true;
        }
        if (!await Pack.here(f)) {
          left = true; // no place on the phone or no internet: not the whole list again and again
          break;
        }
      }
    } finally {
      _busy = false;
    }
    if (left) _t = Timer(const Duration(minutes: 5), _go);
  }
}
