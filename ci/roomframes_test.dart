// Moving room frames (owner 2 Jan): number 1, 2, 3 only for the three rooms with the most gifts, the others are the room owner's pick.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/homerooms.dart';
import 'package:second/pack.dart';
import 'package:second/roomhome.dart';
import 'package:second/state.dart';

void main() {
  test('the top three are the open rooms with the most gifts', () {
    expect(
        HomeRooms.topOf([
          {'sid': '11', 'giftsAll': 5},
          {'sid': '12', 'giftsAll': 900, 'closed': true},
          {'sid': '13', 'giftsAll': 70},
          {'sid': '14', 'weekGifts': 80},
          {'sid': '15'},
          {'sid': '16', 'giftsAll': 60},
        ]),
        ['14', '13', '16']);
    expect(HomeRooms.topOf([{'sid': '15'}]), isEmpty);
  });

  test('a room that is not on top shows the pick of its owner, never a number', () {
    expect(roomMoveFrame({'sid': '20', 'frame': 'gold'}), '');
    expect(roomMoveFrame({'sid': '20', 'frame': 'gold', 'frame2': 'emerald'}), 'emerald');
    expect(roomMoveFrame({'sid': '20', 'frame2': 'a1', 'topStyle': 'b'}), '');
  });

  test('the three without a number come with VIP4, VIP6, VIP8 and go when that VIP ends', () {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Me.vip = 6;
    Me.vipUntil = now + 1000;
    expect(kMoveFrames.where(canMoveFrame).toSet(), {'emerald', 'star'});
    expect(moveFrameTill('star'), now + 1000);
    Me.vipUntil = now - 1;
    expect(kMoveFrames.where(canMoveFrame), isEmpty);
    Me.vip = Me.vipUntil = 0;
    expect(roomMoveFrame({'sid': '20', 'frame2': 'star', 'frame2Till': now + 50}), 'star');
    expect(roomMoveFrame({'sid': '20', 'frame2': 'star', 'frame2Till': now - 50}), '');
    expect(roomMoveFrame({'sid': '20', 'frame2': 'star', 'frame2Till': 0}), 'star');
  });

  test('every frame has its picture', () {
    for (final f in [...kMoveFrames, for (final s in kTopStyles) for (var i = 1; i <= 3; i++) '$s$i']) {
      expect(File('assets/rf_$f.webp').existsSync(), isTrue, reason: f);
      expect(kMoveHole[f.length == 2 ? f[0] : f], isNotNull, reason: f);
    }
  });

  testWidgets('old frames stay as they were, a moving one lies over the picture', (t) async {
    Future<void> show(Map<String, dynamic> d) => t.pumpWidget(MaterialApp(home: Center(child: RoomPic(d, size: 96))));
    await show({'sid': '20', 'title': 'Room', 'frame': 'rose'});
    expect(find.byType(PackPic), findsNothing);
    await show({'sid': '20', 'title': 'Room', 'frame': 'rose', 'frame2': 'star'});
    expect(t.widget<PackPic>(find.byType(PackPic)).path, 'assets/rf_star.webp');
    expect(t.getSize(find.byType(RoomPic)), const Size(96, 96));
    expect(t.takeException(), isNull);
  });
}
