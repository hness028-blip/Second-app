// While a moving picture is on its way, or without internet, its first picture stands there; then the moving one takes over.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/pack.dart';

class _Slow extends PlatformAssetBundle {
  final come = Completer<ByteData>();
  @override
  Future<ByteData> load(String key) async =>
      key.contains('still_p_') || key.contains('AssetManifest') ? ByteData.sublistView(File(key.contains('Asset') ? '' : key).readAsBytesSync()) : await come.future;
  @override
  Future<T> loadStructuredBinaryData<T>(String key, FutureOr<T> Function(ByteData data) parser) => rootBundle.loadStructuredBinaryData(key, parser);
}

void main() {
  for (final ok in [true, false]) {
    testWidgets(ok ? 'still, then moving' : 'no internet: still stays', (t) async {
      final b = _Slow();
      List<String> shown() => [
            for (final e in find.byType(RawImage).evaluate())
              if ((e.widget as RawImage).image != null) '${(e.widget as RawImage).image!.width}x${(e.widget as RawImage).image!.height}'
          ];
      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await t.runAsync(() => Future.delayed(const Duration(milliseconds: 150)));
          await t.pump(const Duration(milliseconds: 40));
        }
      }

      await t.pumpWidget(DefaultAssetBundle(bundle: b, child: const Directionality(textDirection: TextDirection.ltr, child: Center(child: PackPic('assets/np3_7.png', height: 60)))));
      await settle();
      expect(shown(), ['192x92']); // the small first picture
      if (ok) {
        b.come.complete(ByteData.sublistView(Uint8List.fromList(File('assets/top3_rank.webp').readAsBytesSync())));
      } else {
        b.come.completeError(FlutterError('has not arrived yet'));
      }
      await settle();
      expect(shown(), ok ? isNot(['192x92']) : ['192x92']);
      expect(shown(), hasLength(1));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
