// The phone's mic: only on a mic seat, and lent to any other app that records (owner 29 Dec 2026).
import 'dart:convert';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/liveroom.dart' show deafUntil;
import 'package:second/rtc.dart';

/// A pretend voice engine: remembers whether it holds the phone's mic.
class FakeEngine implements RtcEngine {
  bool mic = false, silent = false, voiceOut = false, everSilent = false;
  int opened = 0, joins = 0;
  int switches = 0; // the phone's mic opened or closed
  RtcEngineEventHandler? handler;
  @override
  dynamic noSuchMethod(Invocation i) {
    final n = i.memberName;
    if (n == #enableLocalAudio) {
      final on = i.positionalArguments.first as bool;
      if (on && !mic) opened++;
      if (on != mic) switches++;
      mic = on;
    }
    if (n == #muteAllRemoteAudioStreams) silent = i.positionalArguments.first as bool;
    if (silent) everSilent = true;
    if (n == #joinChannel) joins++;
    if (n == #muteLocalAudioStream) voiceOut = !(i.positionalArguments.first as bool);
    if (n == #registerEventHandler) {
      handler = i.positionalArguments.first as RtcEngineEventHandler;
      return null;
    }
    return Future<void>.value();
  }
}

const keep = MethodChannel('second/keepalive');
late FakeEngine e;
var others = <int>[]; // sources other apps record with
var mode = 0;
var bg = true; // may this build use the mic behind other apps?
var sdk = 34;
var asleep = 0; // recorders Android keeps silent
var slow = 0; // ms the token server needs
var service = <bool>[]; // microphone type of the background service

Future<void> changed() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    .handlePlatformMessage('second/keepalive', const StandardMethodCodec().encodeMethodCall(const MethodCall('rec')), (_) {});
Future<void> secs(num s) => Future.delayed(Duration(milliseconds: (s * 1000).round()));
void app(AppLifecycleState s) => WidgetsBinding.instance.handleAppLifecycleStateChanged(s);

void main() {
  final b = TestWidgetsFlutterBinding.ensureInitialized();
  late HttpServer srv;

  setUpAll(() async {
    HttpOverrides.global = null;
    Rtc.watchApp(); // the app itself does this at the start
    srv = await HttpServer.bind('127.0.0.1', 0);
    srv.listen((q) async {
      await q.drain();
      if (slow > 0) await Future.delayed(Duration(milliseconds: slow));
      q.response.write(jsonEncode({'token': 't'}));
      await q.response.close();
    });
    HttpOverrides.global = _Local(srv.port);
    final m = b.defaultBinaryMessenger;
    m.setMockMethodCallHandler(keep, (c) async {
      if (c.method == 'callState') return {'mode': mode, 'rec': others.length + (e.mic ? 1 : 0), 'src': [...others, if (e.mic) 1], 'off': asleep, 'sdk': sdk};
      if (c.method == 'bgMic') return bg;
      if (c.method == 'start') service.add((c.arguments as Map)['mic'] == true);
      return true;
    });
    m.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/permissions/methods'), (c) async {
      if (c.method == 'requestPermissions') return {for (final p in c.arguments as List) p: 1};
      return 1;
    });
  });

  setUp(() async {
    others = [];
    mode = 0;
    service = [];
    slow = 0;
    sdk = 34;
    asleep = 0;
    bg = true;
    Rtc.forgetBuild();
    e = FakeEngine();
    Rtc.makeEngine = () => e;
    app(AppLifecycleState.resumed);
    expect(await Rtc.joinVoice('room_t', onSeat: false), isNull);
    expect(e.mic, isFalse, reason: 'entering a room never opens the mic');
  });
  tearDown(() => Rtc.leave());

  Future<void> sit() async {
    await Rtc.setSpeaker(true, muted: true);
    expect(e.mic, isFalse);
    await Rtc.mute(false);
    expect(e.mic, isTrue);
  }

  void minimize() {
    for (final s in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      app(s);
    }
  }

  test('off the seat nothing opens the mic: mute button, song, end of a call', () async {
    await Rtc.mute(false);
    expect(e.mic, isFalse);
    await Rtc.musicOn(true);
    expect(e.mic, isFalse);
    await Rtc.musicOn(false);
    await sit();
    await Rtc.musicOn(true);
    await Rtc.setSpeaker(false);
    expect(e.mic, isFalse);
    await Rtc.musicOn(true); // the next song starts by itself
    expect(e.mic, isFalse);
    expect(service.last, isFalse);
    await Rtc.musicOn(false);
  });

  test('left the seat while the mic was just opening', () async {
    await Rtc.setSpeaker(true, muted: true);
    final a = Rtc.mute(false), c = Rtc.setSpeaker(false);
    await Future.wait([a, c]);
    expect(e.mic, isFalse);
  });

  test('on the seat the mic stays while minimized, also over a song', () async {
    await sit();
    expect(service.last, isTrue);
    minimize();
    await secs(5);
    expect(e.mic, isTrue);
    expect(e.opened, 1);
    app(AppLifecycleState.resumed);
    await Rtc.mute(true);
    expect(e.voiceOut, isFalse);
    await Rtc.musicOn(true);
    await Rtc.mute(false);
    expect(service.last, isTrue, reason: 'heard while minimized with a song on');
    await Rtc.musicOn(false);
    expect(e.mic, isTrue);
  });

  test('WhatsApp voice message while minimized: mic lent at once, room heard, mic back by itself', () async {
    await sit();
    minimize();
    others = [1];
    await changed();
    await secs(.1);
    expect(e.mic, isFalse);
    expect(service.last, isTrue, reason: 'the service keeps its microphone type');
    await secs(6);
    expect(e.mic, isFalse);
    expect(e.silent, isFalse, reason: 'the room is heard meanwhile');
    others = [];
    await changed();
    await secs(1.2);
    expect(e.mic, isTrue);
    expect(e.voiceOut, isTrue);
    expect(Rtc.micMuted, isFalse);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('muted before = muted after; a listener keeps hearing the room', () async {
    await Rtc.setSpeaker(true, muted: true);
    minimize();
    others = [1];
    await changed();
    await secs(5);
    expect(e.silent, isFalse);
    others = [];
    await changed();
    await secs(3);
    expect(e.mic, isFalse);
    expect(Rtc.micMuted, isTrue);
  });

  test('taken off the seat during the voice message: the mic does not come back', () async {
    await sit();
    minimize();
    others = [1];
    await changed();
    await secs(.5);
    await Rtc.setSpeaker(false);
    others = [];
    await changed();
    await secs(4);
    expect(e.mic, isFalse);
  });

  test('a call silences the room until it ends, without grabbing the mic in between', () async {
    await sit();
    minimize();
    others = [7];
    mode = 3;
    await changed();
    await secs(5);
    expect(e.mic, isFalse);
    expect(e.silent, isTrue);
    expect(Rtc.inPhoneCall, isTrue);
    final n = e.opened;
    await secs(9);
    expect(e.opened, n);
    others = [];
    mode = 0;
    await changed();
    await secs(4.5);
    expect(e.silent, isFalse);
    expect(e.mic, isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('SIM call for a listener', () async {
    mode = 2;
    await secs(4.5);
    expect(e.silent, isTrue);
    mode = 0;
    await secs(4.5);
    expect(e.silent, isFalse);
    expect(e.mic, isFalse);
  });

  // ---- owner 31 Dec: "I mute and the room's sound stops", "back from Minimize there is no sound"
  test('muting: the room sound is not touched, my voice is off at once, the mic goes when the app is left', () async {
    await sit();
    final n = e.switches;
    await Rtc.mute(true);
    expect(e.voiceOut, isFalse, reason: 'nobody hears me');
    expect(e.switches, n, reason: 'opening / closing the phone mic interrupts the room sound (Agora)');
    await Rtc.mute(false);
    expect(e.voiceOut, isTrue);
    expect(e.switches, n);
    await Rtc.mute(true);
    minimize();
    await secs(.2);
    expect(e.mic, isFalse, reason: 'other apps get the mic');
    expect(e.silent, isFalse);
  });

  test('our own mic closing slowly behind another app is not a call', () async {
    bg = false; // Play build: the mic closes when the app is left
    Rtc.forgetBuild();
    await sit();
    await secs(7.5);
    minimize();
    others = [7]; // still our own recorder
    mode = 3;
    await changed();
    await secs(.2);
    await changed();
    await secs(.2);
    await changed();
    await secs(2.5);
    expect(e.silent, isFalse);
    others = [];
    mode = 0;
    await secs(2.5);
    app(AppLifecycleState.resumed);
    await secs(.3);
    expect(e.silent, isFalse);
    expect(Rtc.micMuted, isFalse, reason: 'open stays open');
    expect(e.mic, isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('several reports in one moment are one look, not a call', () async {
    await secs(7.5);
    others = [7];
    for (var i = 0; i < 4; i++) {
      await changed();
      await secs(.05);
    }
    others = [];
    await changed();
    await secs(2.5);
    expect(e.everSilent, isFalse);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('a seat taken while the voice is still connecting does not cut the voice', () async {
    await Rtc.leave();
    slow = 600;
    final a = Rtc.joinVoice('room_x', onSeat: false);
    await secs(.2);
    final c = Rtc.joinVoice('room_x', onSeat: true);
    expect(await a, isNull);
    expect(await c, isNull);
    expect(Rtc.channel, 'room_x');
    expect(e.joins, 1 + 1, reason: 'one for room_t, one for room_x');
  });

  test('left while connecting: no voice of a room I am not in', () async {
    await Rtc.leave();
    slow = 600;
    final n = e.joins;
    final a = Rtc.joinVoice('room_x', onSeat: false);
    await secs(.2);
    await Rtc.leave(room: 'room_x');
    await a;
    expect(e.joins, n);
    expect(Rtc.channel, isNull);
  });

  test('an old page that closes late does not cut the new room', () async {
    await Rtc.leave(room: 'room_old');
    expect(Rtc.channel, 'room_t');
  });

  test('the voice line broke for good: it connects again by itself, seat and mic as before', () async {
    await sit();
    final n = e.joins;
    e.handler!.onConnectionStateChanged!(const RtcConnection(), ConnectionStateType.connectionStateFailed,
        ConnectionChangedReasonType.connectionChangedTokenExpired);
    await secs(3);
    expect(e.joins, n + 1);
    expect(Rtc.channel, 'room_t');
    expect(Rtc.seated, isTrue);
    expect(e.mic, isTrue);
  });

  test('Menu > Sound OFF stays off after a call', () async {
    await Rtc.roomSound(false);
    mode = 2;
    await secs(4.5);
    mode = 0;
    await secs(4.5);
    expect(e.silent, isTrue);
    await Rtc.roomSound(true);
    expect(e.silent, isFalse);
  });

  // ---- muted by the app owner = the room is not heard either (owner 1 Jan)
  test('muted by the owner: no room sound, not through the Sound button, a call or a new join; back when opened', () async {
    final ch = Rtc.channel!;
    final now = DateTime.now().millisecondsSinceEpoch;
    await Rtc.setDeaf(ch, now + 600000);
    expect(e.silent, isTrue);
    await Rtc.roomSound(true);
    await Rtc.fixAudio();
    expect(e.silent, isTrue);
    mode = 2;
    await secs(4.5);
    mode = 0;
    await secs(4.5);
    expect(Rtc.inPhoneCall, isFalse);
    expect(e.silent, isTrue);
    await Rtc.setDeaf('room_other', null); // another room says nothing about this one
    expect(e.silent, isTrue);
    e.silent = false;
    await Rtc.joinVoice(ch, onSeat: false, again: true);
    expect(e.silent, isTrue);
    await Rtc.setDeaf(ch, null);
    expect(e.silent, isFalse);
    // Sound OFF by the person himself stays his own choice
    await Rtc.roomSound(false);
    await Rtc.setDeaf(ch, 0);
    await Rtc.setDeaf(ch, null);
    expect(e.silent, isTrue);
    await Rtc.roomSound(true);
  });

  test('muted by the owner for some time: the sound comes back by itself; another room is heard', () async {
    final ch = Rtc.channel!;
    await Rtc.setDeaf(ch, DateTime.now().millisecondsSinceEpoch + 1200);
    expect(e.silent, isTrue);
    await secs(1.6);
    expect(e.silent, isFalse);
    await Rtc.setDeaf(ch, 0);
    await Rtc.leave();
    await Rtc.joinVoice('room_other', onSeat: false);
    expect(e.silent, isFalse);
    await Rtc.leave();
    await Rtc.joinVoice(ch, onSeat: false); // left and came back: still silent
    expect(e.silent, isTrue);
    await Rtc.setDeaf(ch, null);
    expect(e.silent, isFalse);
  });

  test('only a mute of the app owner himself makes silent, and only until its end', () {
    final now = DateTime.now().millisecondsSinceEpoch;
    Map<String, dynamic> r(Map m) => {'mutes': {'a': m}};
    expect(deafUntil(r({'until': 0, 'by': 3, 'deaf': true}), 'a'), 0);
    expect(deafUntil(r({'until': now + 9000, 'by': 3, 'deaf': true}), 'a'), now + 9000);
    expect(deafUntil(r({'until': now - 1, 'by': 3, 'deaf': true}), 'a'), isNull);
    expect(deafUntil(r({'until': 0, 'by': 3}), 'a'), isNull); // a room admin's mute, or one from before
    expect(deafUntil(r({'until': 0, 'deaf': true}), 'b'), isNull);
    expect(deafUntil({}, 'a'), isNull);
  });

  // ---- "You are on a call" without a call
  test('coming in while something records that is no call: the room is heard', () async {
    await Rtc.leave();
    others = [1]; // a voice message, or our own mic of the room before
    expect(await Rtc.joinVoice('room_x', onSeat: false), isNull);
    others = [7];
    asleep = 1; // an app asleep behind the others
    await secs(5);
    expect(e.silent, isFalse);
    expect(await Rtc.joinVoice('room_y', onSeat: false), isNull);
  });

  test('our own mic of the room before is still closing: no call', () async {
    await Rtc.leave();
    others = [7];
    mode = 3;
    Future.delayed(const Duration(milliseconds: 900), () {
      others = [];
      mode = 0;
    });
    expect(await Rtc.joinVoice('room_x', onSeat: false), isNull);
  });

  test('a real call: the room waits; "not on a call" brings the sound and it stays', () async {
    await Rtc.leave();
    others = [7];
    mode = 3;
    expect(await Rtc.joinVoice('room_x', onSeat: false), Rtc.waitNote);
    await Rtc.notOnCall();
    expect(Rtc.channel, 'room_x');
    await secs(9);
    expect(e.silent, isFalse);
    others = [];
    mode = 0;
    await secs(2.5);
    others = [7]; // the next one is a call again
    mode = 3;
    await secs(6);
    expect(e.silent, isTrue);
  }, timeout: const Timeout(Duration(minutes: 1)));

  test('Bluetooth earbuds and old phones: muted = the mic is let go at once', () async {
    await sit();
    e.handler!.onAudioRoutingChanged!(5);
    await Rtc.mute(true);
    expect(e.mic, isFalse);
    e.handler!.onAudioRoutingChanged!(3);
    await Rtc.mute(false);
    await Rtc.mute(true);
    expect(e.mic, isTrue);
    e.handler!.onAudioRoutingChanged!(10); // plugged in while muted
    await secs(.1);
    expect(e.mic, isFalse);
  });
}

class _Local extends HttpOverrides {
  final int port;
  _Local(this.port);
  @override
  HttpClient createHttpClient(SecurityContext? c) => _Client(super.createHttpClient(c), port);
}

class _Client implements HttpClient {
  final HttpClient c;
  final int port;
  _Client(this.c, this.port);
  @override
  set connectionTimeout(Duration? d) => c.connectionTimeout = d;
  @override
  Future<HttpClientRequest> postUrl(Uri u) => c.postUrl(Uri.parse('http://127.0.0.1:$port${u.path}'));
  @override
  void close({bool force = false}) => c.close(force: force);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}
