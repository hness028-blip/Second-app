// The phone's mic: only on a mic seat, and lent to any other app that records (owner 29 Dec 2026).
import 'dart:convert';
import 'dart:io';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:second/rtc.dart';

/// A pretend voice engine: remembers whether it holds the phone's mic.
class FakeEngine implements RtcEngine {
  bool mic = false, silent = false, voiceOut = false;
  int opened = 0;
  @override
  dynamic noSuchMethod(Invocation i) {
    final n = i.memberName;
    if (n == #enableLocalAudio) {
      final on = i.positionalArguments.first as bool;
      if (on && !mic) opened++;
      mic = on;
    }
    if (n == #muteAllRemoteAudioStreams) silent = i.positionalArguments.first as bool;
    if (n == #muteLocalAudioStream) voiceOut = !(i.positionalArguments.first as bool);
    if (n == #registerEventHandler) return null;
    return Future<void>.value();
  }
}

const keep = MethodChannel('second/keepalive');
late FakeEngine e;
var others = <int>[]; // sources other apps record with
var mode = 0;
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
    srv = await HttpServer.bind('127.0.0.1', 0);
    srv.listen((q) async {
      await q.drain();
      q.response.write(jsonEncode({'token': 't'}));
      await q.response.close();
    });
    HttpOverrides.global = _Local(srv.port);
    final m = b.defaultBinaryMessenger;
    m.setMockMethodCallHandler(keep, (c) async {
      if (c.method == 'callState') return {'mode': mode, 'rec': others.length + (e.mic ? 1 : 0), 'src': [...others, if (e.mic) 1]};
      if (c.method == 'bgMic') return true;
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
    expect(e.mic, isFalse);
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
