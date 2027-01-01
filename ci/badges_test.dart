// Owner 31 Dec: badges in the room chat never run out of the bubble, and every drawn post has its 3D picture.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/bubbles.dart';
import 'package:second/roomplus.dart';
import 'package:second/social.dart';

void main() {
  test('every post has a picture', () {
    for (final r in kRoleLook.keys) {
      final f = kRolePic[r] != null ? 'role_${kRolePic[r]}' : 'roleb_${kRole3d[r]?.$1}';
      expect(File('assets/$f.webp').existsSync(), true, reason: '$r -> $f');
    }
  });

  for (final w in [320.0, 360.0, 412.0]) {
    testWidgets('all badges stay inside the bubble, phone $w wide', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 800);
      addTearDown(t.view.reset);
      final m = {'name': 'Khakzadi', 'roles': ['OWNER', 'Super Manager', 'Super Reseller'], 'wl': 100, 'cl': 100, 'sv': 8, 'vip': 8};
      await t.pumpWidget(MaterialApp(
          home: Scaffold(
              body: Align(
                  alignment: Alignment.topLeft,
                  child: Container(
                      constraints: BoxConstraints(maxWidth: w * 0.74),
                      child: VipBubble(
                          tier: 18,
                          child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const SizedBox(width: 34, height: 28),
                            Flexible(child: badgeName(m, size: 14, scale: 0.72)),
                          ])))))));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.takeException(), isNull);
      final right = t.getRect(find.byType(VipBubble)).right;
      expect(find.byType(Role3dBadge), findsNWidgets(2));
      for (final e in find.descendant(of: find.byType(Wrap), matching: find.byType(FittedBox)).evaluate()) {
        final b = e.renderObject as RenderBox;
        expect(b.localToGlobal(Offset(b.size.width, 0)).dx, lessThanOrEqualTo(right));
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }
}
