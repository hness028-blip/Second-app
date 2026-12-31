// The whole-screen gift films: each one in the list once, with its picture, its sound and the right length.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:second/giftfly.dart';
import 'package:second/giftsound.dart';
import 'package:second/swirlshow.dart';
import 'package:second/ui.dart';

void main() {
  test('every gift in the list has a sound of its own', () {
    final by = <String, String>{}, bytes = <int, String>{};
    for (final g in kGifts.where((g) => g.tab != 'Old')) {
      final f = GiftSound.of(g), file = File('assets/snd/$f.mp3');
      expect(file.existsSync(), true, reason: '${g.name}: $f');
      expect(by[f], null, reason: '${g.name} sounds like ${by[f]}: $f');
      by[f] = g.name;
      final h = Object.hashAll(file.readAsBytesSync());
      expect(bytes[h], null, reason: '$f is the same file as ${bytes[h]}');
      bytes[h] = f;
    }
    for (final g in kGifts) {
      expect(File('assets/snd/${GiftSound.of(g)}.mp3').existsSync(), true, reason: g.name);
    }
    // ignore: avoid_print
    print('${by.length} gifts, ${by.length} sounds: $by');
  });
  testWidgets('whole-screen gift films', (t) async {
    await t.runAsync(() async {
      for (final e in kTallGift.entries) {
        final all = kGifts.where((g) => g.pic == e.key).toList();
        expect(all.length, 1, reason: e.key);
        final g = all.first;
        expect(kGifts.where((x) => x.name == g.name).length, 1, reason: g.name);
        expect(isSmallGift(g), false, reason: g.name);
        expect(File('assets/snd/${GiftSound.of(g)}.mp3').existsSync(), true, reason: '${g.name} sound');
        expect(File(g.path).existsSync(), true, reason: '${g.name} icon');
        final f = File('assets/${g.pic}.webp');
        if (!f.existsSync()) continue; // already in the pack
        final c = await ui.instantiateImageCodec(f.readAsBytesSync());
        var ms = 0;
        for (var i = 0; i < c.frameCount; i++) {
          final n = await c.getNextFrame();
          ms += n.duration.inMilliseconds;
          n.image.dispose();
        }
        // ignore: avoid_print
        print('${g.tab} ${g.price} ${g.name}: ${c.frameCount} pictures, $ms ms, shown ${e.value} ms');
        expect(e.value <= ms, true, reason: '${g.name} would start again');
      }
    });
  }, timeout: const Timeout(Duration(minutes: 4)));
}
