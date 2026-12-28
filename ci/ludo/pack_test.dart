// The way a phone does it: the first look at a big picture brings it from the internet, the second one takes it from the phone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:affiludo/ludo/pack.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  test('gift pictures arrive', () async {
    for (final k in const ['assets/gx_heli_c.webp', 'assets/gx_heli_a.webp', 'assets/rkt_launch.webp', 'assets/svga/rocket_red.svga', 'assets/frame_pulse_svip8.zip']) {
      final w = Stopwatch()..start();
      final a = await packBundle.load(k).timeout(const Duration(seconds: 40));
      final t = w.elapsedMilliseconds;
      final b = await packBundle.load(k).timeout(const Duration(seconds: 5));
      expect(a.lengthInBytes, b.lengthInBytes);
      var n = 0;
      if (k.endsWith('.webp')) n = (await ui.instantiateImageCodec(a.buffer.asUint8List())).frameCount;
      // ignore: avoid_print
      print('PACK $k ${a.lengthInBytes} bytes, first $t ms, again ${w.elapsedMilliseconds - t} ms, pictures $n');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
