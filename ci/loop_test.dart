import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/lightloop.dart';

void main() {
  testWidgets('one shared clock', (t) async {
    await t.runAsync(() async {
      final a = LightLoop(vsync: const TestVSync(), duration: const Duration(milliseconds: 300))..repeat();
      final b = LightLoop(vsync: const TestVSync(), duration: const Duration(milliseconds: 300))..repeat(reverse: true);
      var n = 0;
      final seen = <String>{};
      a.addListener(() {
        n++;
        seen.add(a.value.toStringAsFixed(2));
      });
      await Future.delayed(const Duration(seconds: 1));
      print('LOOP $n pictures in 1 s, ${seen.length} different, going ${a.isAnimating}');
      expect(n, inInclusiveRange(12, 26));
      expect(seen.length, greaterThan(5));
      a.stop();
      final m = n;
      await Future.delayed(const Duration(milliseconds: 300));
      expect(n, m);
      expect(a.isAnimating, false);
      expect(b.isAnimating, true);
      a.dispose();
      b.dispose();
      print('LOOP OK');
    });
  });
}
