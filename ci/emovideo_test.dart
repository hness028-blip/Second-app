// The moving emojis of the owner's video: every one has its still and its moving picture, takes no extra room on the mic,
// shows the still one without internet, and starts at its first frame each time.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/roommenu.dart';

class _Files extends PlatformAssetBundle {
  _Files(this.net);
  final bool net;
  int moving = 0;
  Future<ByteData> _read(String key) async {
    if (key.startsWith('assets/emo_v_')) {
      moving++;
      if (!net) throw FlutterError('not arrived');
    }
    final f = File(key);
    if (!f.existsSync()) throw FlutterError('no $key');
    return ByteData.sublistView(f.readAsBytesSync());
  }

  @override
  Future<ByteData> load(String key) => _read(key);
  @override
  Future<ui.ImmutableBuffer> loadBuffer(String key) async => ui.ImmutableBuffer.fromUint8List((await _read(key)).buffer.asUint8List());
  @override
  Future<T> loadStructuredBinaryData<T>(String key, FutureOr<T> Function(ByteData data) parser) => rootBundle.loadStructuredBinaryData(key, parser);
}

void main() {
  test('files: a loop of 2.1 s, 20 pictures a second (equal ones are stored as one longer frame); a still one each', () async {
    for (final e in kEmoVideo) {
      final c = await ui.instantiateImageCodec(File('assets/emo_$e.webp').readAsBytesSync());
      expect(c.frameCount, inInclusiveRange(38, 42), reason: e);
      var ms = 0;
      for (var i = 0; i < c.frameCount; i++) {
        final d = (await c.getNextFrame()).duration.inMilliseconds;
        expect(d % 50, 0, reason: e);
        ms += d;
      }
      expect(ms, 2100, reason: e);
      final s = await ui.instantiateImageCodec(File('assets/emo_vs_${e.substring(2)}.webp').readAsBytesSync());
      expect(s.frameCount, 1, reason: e);
    }
    expect(kEmoVideo, containsAll(['v_kissl', 'v_kissr']));
  });

  for (final net in [true, false]) {
    testWidgets(net ? 'moving on the mic, fresh every time' : 'no internet: the still one', (t) async {
      final b = _Files(net);
      Widget seat(bool on) => DefaultAssetBundle(
          bundle: b,
          child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                Stack(key: const Key('seat'), alignment: Alignment.center, clipBehavior: Clip.none, children: [
                  const SizedBox(width: 60, height: 60),
                  if (on) const EmoVideoPop('v_kissr', size: 51),
                ])
              ]))));
      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await t.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
          await t.pump(const Duration(milliseconds: 20));
        }
      }

      List<int> shown() => [
            for (final e in find.byType(RawImage).evaluate())
              if ((e.widget as RawImage).image != null) (e.widget as RawImage).image!.width
          ];
      for (var turn = 1; turn <= 2; turn++) {
        await t.pumpWidget(seat(true));
        await settle();
        expect(shown(), [net ? 256 : 192]);
        expect(t.getSize(find.byKey(const Key('seat'))), const Size(60, 60));
        if (net) expect(b.moving, turn); // read again = starts at its first frame
        await t.pumpWidget(seat(false));
        await settle();
        expect(shown(), isEmpty);
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
