// The 11 golden lucky gifts after the owner's picture 6112 (2 Jan): the only ones in the Lucky tab, prices, pictures that really move.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:second/giftfly.dart';
import 'package:second/ui.dart';

const _new = {
  'Peacock Feather': 10, 'Lucky Star': 20, 'Lucky Clover': 50, 'Lucky Bell': 50, 'Lucky Cat': 50, 'Lucky Moon': 70,
  'Lucky Diamond': 100, 'Golden Rose Bud': 200, 'Lucky Orb': 300, 'Lucky Heart': 399, 'Magic Lamp': 999,
};

void main() {
  test('only the 11 are in Lucky, each name and picture once; the 13 of before are in Popular', () {
    final l = kGifts.where((g) => g.tab == 'Lucky').toList();
    expect([for (final g in l) g.name], _new.keys.toList());
    expect(kGifts.where((g) => g.tab == 'Popular' && g.pic.startsWith('lk_')).length, 13);
    expect(kGifts.where((g) => g.pic.startsWith('lk_')).length, 24);
    for (final g in l) {
      expect(kGifts.where((x) => x.name == g.name).length, 1, reason: g.name);
      expect(kGifts.where((x) => x.pic == g.pic).length, 1, reason: g.pic);
      expect(g.price, _new[g.name], reason: g.name);
    }
  });
  testWidgets('their pictures', (t) async {
    await t.runAsync(() async {
      for (final n in _new.keys) {
        final g = kGifts.firstWhere((x) => x.name == n);
        expect(File(giftStill(g)).existsSync(), true, reason: n);
        expect(File('assets/still_g_${g.pic}.webp').existsSync(), true, reason: n);
        final f = File(giftAnimPath(g)!);
        expect(f.path, 'assets/${g.pic}.webp');
        if (!f.existsSync()) continue; // already in the pack
        expect(f.lengthSync(), lessThan(400 * 1024), reason: n);
        final c = await ui.instantiateImageCodec(f.readAsBytesSync());
        expect(c.frameCount, greaterThan(10), reason: n);
        // never empty: the first and the last picture show the whole gift
        for (var i = 0; i < c.frameCount; i++) {
          final im = (await c.getNextFrame()).image;
          if (i == 0 || i == c.frameCount - 1) {
            final b = (await im.toByteData())!;
            var full = 0;
            for (var p = 3; p < b.lengthInBytes; p += 4) {
              if (b.getUint8(p) > 128) full++;
            }
            expect(full / (im.width * im.height), greaterThan(.1), reason: '$n $i');
          }
          im.dispose();
        }
      }
    });
  });
}
