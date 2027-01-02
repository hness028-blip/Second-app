// Owner 1 Jan: a post puts its frame on, the person can take it off and put it on again.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:second/me.dart' show kFrameHole;
import 'package:second/ownerplus.dart' show kRolePower;
import 'package:second/postframe.dart';
import 'package:second/state.dart';
import 'package:second/svga.dart' show kFrameOver;

void main() {
  final real = Map.of(kPostFrame);
  kFrameOver.length; // filled from the real list, before setUp changes it
  setUp(() {
    kPostFrame = {'Admin': 'frame_pulse_post_admin', 'Super Admin': 'frame_pulse_post_sadmin', 'Host': 'frame_pulse_post_host'};
    Me.frame = '';
    Me.postFr = '';
  });

  test('a new post puts its frame on, also over a VIP frame', () {
    Me.frame = 'frame_pulse_svip3';
    expect(postFrameCheck(['Admin']), true);
    expect(Me.frame, 'frame_pulse_post_admin');
    expect(postFrameCheck(['Admin']), false); // nothing to save the next time
  });

  test('taken off stays off, and can be worn again', () {
    postFrameCheck(['Admin']);
    Me.frame = 'none';
    expect(postFrameCheck(['Admin']), false);
    expect(Me.frame, 'none');
    expect(frameAgain(['Admin']), 'frame_pulse_post_admin');
  });

  test('a higher post brings its frame, a lower one leaves mine alone', () {
    postFrameCheck(['Admin']);
    postFrameCheck(['Admin', 'Host']);
    expect(Me.frame, 'frame_pulse_post_admin');
    postFrameCheck(['Host', 'Admin', 'Super Admin']);
    expect(Me.frame, 'frame_pulse_post_sadmin');
  });

  test('the post is taken away: its frame goes, the next post stays', () {
    postFrameCheck(['Super Admin', 'Admin']);
    postFrameCheck(['Admin']);
    expect(Me.frame, 'frame_pulse_post_admin');
    postFrameCheck([]);
    expect(Me.frame, '');
  });

  test('taken off, then the higher post goes: still off', () {
    postFrameCheck(['Super Admin', 'Admin']);
    Me.frame = 'none';
    postFrameCheck(['Admin']);
    expect(Me.frame, 'none');
  });

  test('another frame I picked stays when the post goes; no frame without art', () {
    postFrameCheck(['Admin']);
    Me.frame = 'frame_pulse_svip3';
    postFrameCheck([]);
    expect(Me.frame, 'frame_pulse_svip3');
    expect(postFrameCheck(['Manager']), false);
  });

  test('every post has its moving frame: file, still picture, hole and drawn over the photo', () {
    expect(real.length, 22);
    for (final r in kRolePower.keys) {
      if (r != 'none') expect(real.containsKey(r), true, reason: r);
    }
    for (final f in [...real.values, for (final i in [3, 8, 9, 10, 13, 14, 23]) 'frame_pulse_x$i']) {
      expect(File('assets/$f.zip').existsSync(), true, reason: f);
      expect(File('assets/$f.png').existsSync(), true, reason: f);
      expect(kFrameHole.containsKey(f), true, reason: f);
      expect(kFrameOver.contains(f), true, reason: f);
    }
  });
}
