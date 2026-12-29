// The way a phone does it: the first look at a big picture brings it from the internet, the second one takes it from the phone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:second/pack.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null;
  const home = String.fromEnvironment('PACK_HOME');
  if (home.isNotEmpty) packHome = home;
  test('gift pictures arrive', () async {
    for (final k in const ['assets/gx_heli_c.webp', 'assets/gx_heli_a.webp', 'assets/ga_lion.webp', 'assets/frame_pulse_svip8.zip',
        'assets/np3_7.png', 'assets/fam_shield_7.png', 'assets/noto/1f602.webp']) {
      final a = await packBundle.load(k).timeout(const Duration(seconds: 60));
      final b = await packBundle.load(k).timeout(const Duration(seconds: 5));
      expect(a.lengthInBytes, greaterThan(25000));
      expect(a.lengthInBytes, b.lengthInBytes);
      if (!k.endsWith('.zip')) expect((await ui.instantiateImageCodec(a.buffer.asUint8List())).frameCount, greaterThan(1));
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
