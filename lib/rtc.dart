// Real voice and video with Agora. Tokens come from the voicechat server.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'state.dart';

/// App left (home button, other app, screen off): ALL voice stops at once - no sound in, no mic out.
class _BgWatch with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.paused || st == AppLifecycleState.hidden || st == AppLifecycleState.detached) {
      Rtc.goBackground();
    } else if (st == AppLifecycleState.resumed) {
      if (Rtc.liveHidden) {
        Rtc.liveHidden = false;
        Rtc._liveSync(); // the live goes on: camera, mic and sound back as they were
      }
      Rtc.fixAudio(); // another app (a call, voice note, recorder) may have taken the sound away - take it back
      if (Rtc.wasCut) {
        Rtc.wasCut = false;
        Rtc.resumeMic().whenComplete(() => Rtc.cameBack.value++);
      }
    }
  }
}

class Rtc {
  static bool _watching = false;
  static void watchApp() {
    if (_watching) return;
    _watching = true;
    WidgetsBinding.instance.addObserver(_BgWatch());
  }

  /// goes up each time the app went to the background while in a room / live (rooms free the seat)
  static final wentAway = ValueNotifier<int>(0);
  /// goes up when the app is opened again after that (rooms reconnect as a listener, mic stays OFF)
  static final cameBack = ValueNotifier<int>(0);
  static bool wasCut = false;

  /// App left (home button / other app / screen off): stay in the room and keep HEARING it, keep the seat,
  /// but the mic is muted at once (nobody is heard by surprise). Coming back it stays muted: the person
  /// taps the mic to talk again. Video lives still close (Rtc.video).
  static Future<void> goBackground() async {
    if (_e == null && channel == null) return;
    wasCut = true;
    final e = _e;
    if (video) {
      // owner 23 Dec: the live closed again and again (screen went dark / a quick look at another app).
      // Now the live stays: camera, mic and sound stop at once and come back when the app is opened.
      // The live page ends it by itself if the person stays away too long.
      if (liveHidden) return; // 'hidden' and 'paused' both come here
      liveHidden = true;
      wentAway.value++;
      await _liveSync();
      return;
    }
    // the sound route is NOT touched when the app goes to the background: switching speaker off and on
    // again made earbuds / hands-free drop to the phone for a moment (Android sends calls to the right place itself)
    // owner 20 Dec: a screenshot or a quick look at another app made the sound drop to "call" quality and
    // come back (as if the mic was let go and taken again). Now only my voice is silenced at once; the
    // phone's mic is let go (other apps can use it) only if the app stays away for 15 seconds.
    // owner 25 Dec: the mic stays the way it is when the app is minimized - open stays open, muted stays muted.
    // Where the phone does not let this version use the mic in the background, my voice pauses and comes back by itself.
    // (in a call the mic is with the call already; it comes back as it was when the call ends)
    if (_warm) await _cool();
    if (micOpen && !micMuted) {
      if (await _bgMic()) return;
      if (!micOpen || micMuted) return; // changed meanwhile
      _resumeMic = true;
    }
    if (!micOpen && !mixing) {
      // only listening: nothing of ours is open, so nothing is switched and the room plays on
      wentAway.value++;
      return;
    }
    try {
      micOpen = false;
      micMuted = true;
      if (mixing) {
        await e?.muteRecordingSignal(true); // music keeps going to the room, my voice is off
      } else {
        // owner 21 Dec: muted = the phone's mic is let go AT ONCE (other apps can talk); the room sound keeps
        // playing; the ID stays on the seat. Only unmuting takes the mic again.
        _ourSwitch(); // our own recorder closes a moment later: that is not a call
        await e?.muteLocalAudioStream(true);
        await e?.enableLocalAudio(false);
        await _role(); // muted = only listening: full music sound, other apps don't see a voice call
        if (channel != null) keepAlive(true, mic: false);
      }
    } catch (_) {}
    wentAway.value++;
  }

  static bool _resumeMic = false; // my mic was open when the app was left
  static bool? _bgOk;
  @visibleForTesting
  static void forgetBuild() => _bgOk = null;
  static Future<bool> _bgMic() async {
    try {
      return _bgOk ??= (await _keep.invokeMethod('bgMic')) == true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> resumeMic() async {
    if (!_resumeMic) return;
    _resumeMic = false;
    if (channel == null || video) return;
    await mute(false);
  }

  /// a live while the app is not on the screen: camera + mic + sound off, the live itself stays
  static bool liveHidden = false;
  static bool _livePub = false, _liveCamOff = false, _liveSoundOff = false, _liveBusy = false;

  static Future<void> _liveSync() async {
    if (_liveBusy) return; // the running one looks again at the end
    _liveBusy = true;
    try {
      bool? done;
      while (done != liveHidden && video && _e != null) {
        final h = liveHidden;
        await _liveSet(h);
        done = h;
      }
    } finally {
      _liveBusy = false;
    }
  }

  static Future<void> _liveSet(bool hidden) async {
    final e = _e;
    if (e == null) return;
    try {
      await e.muteAllRemoteAudioStreams(hidden || _liveSoundOff);
      if (!_livePub) return;
      final mic = !hidden && !micMuted, cam = !hidden && !_liveCamOff;
      await e.enableLocalAudio(mic);
      await e.muteLocalAudioStream(!mic);
      await e.enableLocalVideo(cam);
      await e.muteLocalVideoStream(!cam);
      if (cam) await e.startPreview();
    } catch (_) {}
  }

  // ---- phone / WhatsApp call while in a room (owner 20 Dec): the room goes silent both ways so the
  // call sounds right, then everything comes back by itself when the call ends
  static Timer? _callTimer;
  static bool inPhoneCall = false;
  static final phoneCall = ValueNotifier<bool>(false);
  static int _callHits = 0, _endHits = 0;
  // owner 21 Dec: entering a room was silent until the mic was tapped on and off. While the voice connects (or the
  // mic switches) the phone counts OUR OWN recorder as "someone is recording" and that was taken for a call, so the
  // room was muted. What appears in the first seconds after our own switch is ours; a call that was already on
  // before entering still counts as a call.
  static int _own = 0;
  static bool _preCall = false;
  static DateTime _settle = DateTime(2000);
  static DateTime _bgSettle = DateTime(2000);
  static void _ourSwitch() {
    _settle = DateTime.now().add(const Duration(seconds: 7));
    _bgSettle = DateTime.now().add(const Duration(seconds: 4));
  }

  static void _watchCalls() {
    _callTimer ??= Timer.periodic(const Duration(milliseconds: 2000), (_) => _look());
  }

  // ---- owner 29 Dec: the phone's mic belongs to this app ONLY while I sit on a mic seat (minimized or not). And while
  // another app records (a WhatsApp voice message ...) the mic is lent to it at once, also on a seat: the seat, the mute
  // state and the room's sound stay, and the mic comes back by itself when the other app is done.
  /// my seat as the voice engine knows it
  static bool get seated => _seat;

  /// another app is recording: the phone's mic is lent to it
  static bool micLent = false;
  static DateTime _lentAt = DateTime(2000);
  static int _lentRec = 0, _freeHits = 0;
  static bool _lentSeen = false;

  /// may (and should) this app hold the phone's mic right now? One rule for every audio room.
  static bool get _hold => _seat && (micOpen || mixing || _warm) && !micLent && !inPhoneCall;

  // ---- owner 31 Dec: "I mute and the room's sound stops". Agora: every opening / closing of the phone's mic interrupts
  // the sound of the others for a moment. So mute only stops MY VOICE (nothing goes out), the mic itself stays with us
  // while the room is on the screen. It is let go when the app is left, when another app records, for a call, off the
  // seat - and at once with Bluetooth earbuds (an open mic makes them sound like a phone call) and on Android 9 and
  // older (no other app could record there).
  /// muted on the seat, the phone's mic still open (nothing is sent)
  static bool _warm = false;
  static bool _bt = false;
  static int _sdk = 0;
  static bool get _mayWarm {
    final st = WidgetsBinding.instance.lifecycleState;
    return _seat && !video && !_bt && _sdk >= 29 && !micLent && !inPhoneCall && (st == null || st == AppLifecycleState.resumed);
  }

  /// the muted mic is really let go
  static Future<void> _cool() async {
    if (!_warm) return;
    _warm = false;
    if (_hold) return;
    _ourSwitch();
    try {
      await _e?.enableLocalAudio(false);
      await _role();
    } catch (_) {}
    await _dropIfNotMine();
  }

  /// what the person wants to hear (Menu > Sound); a call never changes it
  static bool soundOn = true;
  static Future<void> roomSound(bool on) async {
    soundOn = on;
    if (inPhoneCall) return; // the end of the call looks at it
    try {
      await _e?.muteAllRemoteAudioStreams(!hears);
    } catch (_) {}
  }

  // ---- muted by the app owner: no sound of that room on this phone either (owner 1 Jan)
  static String _deafCh = '';
  static int _deafUntil = 0; // ms, 0 = until he opens it again
  static bool _deafOn = false; // what was told last
  static Timer? _deafT;

  /// goes up when it starts or ends
  static final deafTick = ValueNotifier<int>(0);
  static bool deafIn(String ch) => _deafCh.isNotEmpty && _deafCh == ch && (_deafUntil == 0 || _deafUntil > DateTime.now().millisecondsSinceEpoch);

  /// the room I am connected to is silent for me, whatever my own Sound button says
  static bool get deaf => !video && deafIn(channel ?? '');
  static bool get hears => soundOn && !deaf;

  /// what the room says about me: [until] null = I may hear it, 0 = silent until it is opened again, else the end (ms)
  static Future<void> setDeaf(String ch, int? until) async {
    if (until == null && _deafCh != ch) return; // another room's silence is not ended by this one
    final was = _deafOn && _deafCh == ch;
    _deafT?.cancel();
    _deafCh = until == null ? '' : ch;
    _deafUntil = until ?? 0;
    if (until != null && until > 0) {
      // the time is over: the sound comes back by itself (looked at once an hour when it is far away)
      final left = until - DateTime.now().millisecondsSinceEpoch;
      _deafT = Timer(Duration(milliseconds: left.clamp(0, 3600000) + 50), () => setDeaf(ch, deafIn(ch) ? until : null));
    }
    _deafOn = deafIn(ch);
    if (_deafOn == was) return;
    deafTick.value++;
    if (channel == ch && !video) await roomSound(soundOn);
  }

  static bool _looking = false, _lookAgain = false;

  /// Who is using the phone's mic? Every 2 s, and at once when Android reports a change ('rec' from MainActivity).
  static Future<void> _look() async {
    if (_e == null) {
      _callTimer?.cancel();
      _callTimer = null;
      if (inPhoneCall) await _callEnded();
      return;
    }
    if (_looking) {
      _lookAgain = true;
      return;
    }
    _looking = true;
    try {
      final r = await _keep.invokeMethod('callState');
      if (r is Map && r['sdk'] is int) _sdk = r['sdk'] as int;
      if (_e != null && r is Map) await _judge((r['mode'] as int?) ?? 0, _others((r['rec'] as int?) ?? 0, (r['off'] as int?) ?? 0), ((r['src'] as List?) ?? const []).cast<int>());
    } catch (_) {
    } finally {
      _looking = false;
      if (_lookAgain) {
        _lookAgain = false;
        unawaited(_look());
      }
    }
  }

  /// recorders that count: not those the person said are no call; and while we hold no mic, not those Android keeps silent
  static int _others(int rec, int off) {
    if (rec - (_hold ? 1 : 0) < _ign) _ign = max(0, rec - (_hold ? 1 : 0)); // gone: the next one counts again
    return max<int>(0, rec - max<int>(_ign, _hold || video ? 0 : off));
  }

  static void _lookIn(int ms) => Timer(Duration(milliseconds: ms), () {
        if (_e != null) _look();
      });

  /// Two looks prove a call - two looks at different moments. Android sends several reports within a blink when a recorder
  /// opens or closes; they counted as two and our OWN closing mic silenced the room (owner 31 Dec).
  static DateTime _hitAt = DateTime(2000);
  static bool _hit() {
    final now = DateTime.now();
    if (_callHits > 0 && now.difference(_hitAt).inMilliseconds < 900) return false;
    _hitAt = now;
    if (++_callHits >= 2) return true;
    _lookIn(1000);
    return false;
  }

  static Future<void> _judge(int mode, int rec, List<int> src) async {
    final now = DateTime.now();
    final sim = mode == 1 || mode == 2; // ringing / SIM call
    // our mic is let go now, so every recorder is somebody else's. A call (WhatsApp, Claude voice ...) puts the phone in
    // call mode or records as VOICE_COMMUNICATION (7) / VOICE_CALL (4); a voice message does neither.
    final call = _isCall(mode, rec, src);

    if (inPhoneCall) {
      if (sim || rec > 0) {
        _endHits = 0;
      } else if (++_endHits >= 2) {
        await _callEnded();
      }
      return;
    }

    if (micLent) {
      if (now.difference(_lentAt).inMilliseconds < 1000) return; // our own recorder may still be closing
      final first = !_lentSeen;
      _lentSeen = true;
      if (call) {
        _freeHits = 0;
        if (_hit()) {
          micLent = false;
          await _callStarted();
        }
        return;
      }
      _callHits = 0;
      if (rec > 0) {
        _freeHits = 0;
        return;
      }
      // nobody was there at all: this phone counts our own mic twice, don't let go for that again
      if (first) _own = _lentRec;
      if (++_freeHits >= 2) {
        await _takeBack();
      } else {
        _lookIn(700); // a moment between two voice messages is not the end
      }
      return;
    }

    final holding = _hold || video; // a video live holds the mic itself
    final mine = holding ? 1 : 0;
    final st = WidgetsBinding.instance.lifecycleState;
    final front = st == null || st == AppLifecycleState.resumed;
    if (rec <= mine) {
      _own = 0;
      _preCall = false;
    } else if (!sim && !_preCall && front && now.isBefore(_settle)) {
      if (rec > _own) _own = rec;
      _callHits = 0;
      if (mine == 0) await _e?.enableLocalAudio(false); // let our own recorder go: we only listen
      return;
    }
    // left the app a moment ago and we hold no mic: our own recorder may still be closing. Looked at again after that
    if (rec > mine && !sim && !_preCall && !front && mine == 0 && now.isBefore(_bgSettle)) return;
    final other = rec > (mine > _own ? mine : _own);
    // the mic is ours and another app records too. Behind other apps it is let go at once; with our own app on the
    // screen it is looked at twice
    if (other && !sim && _hold) {
      if (front && !_hit()) return;
      _callHits = 0;
      await _lend(rec);
      return;
    }
    // listening / muted: a voice message changes nothing, a call silences the room
    if (sim || (other && (call || video))) {
      if (_hit()) await _callStarted();
    } else {
      _callHits = 0;
    }
  }

  static Future<void> _lend(int rec) async {
    if (_warm) return _cool(); // muted: nothing to bring back later, the next unmute opens it
    micLent = true;
    _lentAt = DateTime.now();
    _lentRec = rec;
    _lentSeen = false;
    _freeHits = _callHits = 0;
    _micRetry?.cancel();
    try {
      // only the phone's mic: the room is still heard, the seat stays, and the background service keeps its microphone
      // type (Android does not give that back while the app is not on the screen)
      await _e?.enableLocalAudio(false);
    } catch (_) {}
    _lookIn(1100);
  }

  static Future<void> _takeBack() async {
    if (!micLent) return;
    micLent = false;
    await _openAgain();
  }

  /// the mic as it was before it was lent / before the call: open stays open, muted stays muted, no seat = no mic
  static Future<void> _openAgain() async {
    final e = _e;
    if (e == null || video || !_hold) return;
    _ourSwitch();
    try {
      await e.enableLocalAudio(true);
      await e.muteLocalAudioStream(false);
      if (mixing) await e.muteRecordingSignal(micMuted);
      await _dropIfNotMine();
    } catch (_) {}
    unawaited(noiseSync());
  }

  /// I left the seat (or muted, or a call began) while the mic was just being opened: let it go again
  static Future<void> _dropIfNotMine() async {
    if (!video && !_hold) await _e?.enableLocalAudio(false);
  }

  static Future<void> _callStarted() async {
    _callHits = _endHits = 0;
    inPhoneCall = true;
    _warm = false;
    phoneCall.value = true;
    final e = _e;
    try {
      await e?.muteAllRemoteAudioStreams(true); // the room can't be heard over the call
      await e?.muteLocalAudioStream(true); // my call is not heard in the room
      if (mixing) await e?.pauseAudioMixing();
      await e?.enableLocalAudio(false); // let go of the phone's mic for the call
    } catch (_) {}
  }

  static Future<void> _callEnded() async {
    _callHits = _endHits = 0;
    inPhoneCall = false;
    phoneCall.value = false;
    final e = _e;
    try {
      await e?.muteAllRemoteAudioStreams(!(video ? !_liveSoundOff && !liveHidden : hears));
      if (mixing) await e?.resumeAudioMixing();
      if (!video) {
        await _openAgain();
      } else if (micOpen && !micMuted && !liveHidden) {
        await e?.enableLocalAudio(true);
        await e?.muteLocalAudioStream(false);
      }
    } catch (_) {}
  }

  static const appId = 'c9f3ba0fb7904dbc95249f297f237b20';
  static const server = 'https://voicechat.hness028.workers.dev';

  static RtcEngine? _e;
  static String? channel;
  static bool video = false;
  static String status = '';

  /// Agora uids talking right now (0 = me).
  static final talking = ValueNotifier<Set<int>>(<int>{});
  static bool _meTalking = false;
  static Set<int> _othersTalking = <int>{};

  /// Remote users in the channel (for live video: the host).
  static final remotes = ValueNotifier<List<int>>(<int>[]);

  static RtcEngine? get engine {
    if (_e != null) _watchCalls();
    return _e;
  }

  // One Agora number per phone for this app run. Built from my ID plus a random tail, so the
  // same ID on two phones (the owner, 143, often is) never knocks the other one off the voice.
  static int? _aid;
  static String _aidFor = '';
  static int get myUid {
    if (_aid != null && _aidFor == Me.uid) return _aid!;
    final n = int.tryParse(Me.uid) ?? 0;
    final tail = Random().nextInt(900) + 100;
    _aid = (n > 0 && n < 4000000) ? n * 1000 + tail : 900000000 + Random().nextInt(99999999);
    _aidFor = Me.uid;
    return _aid!;
  }

  /// slow internet (some countries reach the voice server slowly): try up to 3 times, each wait a bit longer
  static Future<String> _token(String ch, int uid) async {
    Object? last;
    for (final secs in const [12, 20, 30]) {
      try {
        return await _token1(ch, uid, secs);
      } catch (e) {
        last = e;
        await Future.delayed(const Duration(seconds: 1));
      }
    }
    throw last ?? Exception('no token');
  }

  static Future<String> _token1(String ch, int uid, int secs) async {
    final c = HttpClient()..connectionTimeout = Duration(seconds: secs);
    try {
      final req = await c.postUrl(Uri.parse('$server/vc/token'));
      req.headers.contentType = ContentType.json;
      req.headers.set('User-Agent', 'Second-App');
      req.write(jsonEncode({'uid': 'second_${Me.uid}', 'channel': ch, 'agora_uid': uid}));
      final res = await req.close().timeout(Duration(seconds: secs + 5));
      final body = await res.transform(utf8.decoder).join().timeout(Duration(seconds: secs));
      final d = jsonDecode(body) as Map<String, dynamic>;
      final t = (d['token'] ?? '').toString();
      if (t.isEmpty) throw Exception(d['error'] ?? 'no token');
      return t;
    } finally {
      c.close();
    }
  }

  /// tests put a pretend voice engine here
  @visibleForTesting
  static RtcEngine Function()? makeEngine;

  static Future<RtcEngine> _engine() async {
    if (_e != null) return _e!;
    final e = (makeEngine ?? createAgoraRtcEngine)();
    await e.initialize(const RtcEngineContext(
      appId: appId,
      channelProfile: ChannelProfileType.channelProfileLiveBroadcasting,
      // owner 23 Dec, second time: songs still sounded like a phone call. Agora's own table: "Chatroom" ALWAYS plays through
      // the phone's CALL sound, also for listeners; "GameStreaming" plays through the MEDIA sound. Switching in the middle
      // of a room did not take on phones, so the whole app now starts in it and never switches.
      audioScenario: AudioScenarioType.audioScenarioGameStreaming,
    ));
    e.registerEventHandler(RtcEngineEventHandler(
      onAudioRoutingChanged: (int route) {
        // 5 = Bluetooth (call sound), 10 = Bluetooth (music sound)
        _bt = route == 5 || route == 10;
        if (_bt && _warm) unawaited(_cool());
      },
      // slept too long / no internet for 20 minutes / the pass ran out: Agora gives up and the room stayed silent until
      // it was left and opened again. Now it connects again by itself.
      onRequestToken: (RtcConnection c) => _lostLine(e),
      onConnectionStateChanged: (RtcConnection c, ConnectionStateType st, ConnectionChangedReasonType why) {
        if (st == ConnectionStateType.connectionStateFailed &&
            why != ConnectionChangedReasonType.connectionChangedBannedByServer &&
            why != ConnectionChangedReasonType.connectionChangedRejectedByServer &&
            why != ConnectionChangedReasonType.connectionChangedSameUidLogin) {
          _lostLine(e);
        }
      },
      onJoinChannelSuccess: (RtcConnection c, int elapsed) {
        status = 'connected';
        if (!_hold && !video) _e?.enableLocalAudio(false).catchError((_) {});
      },
      onUserJoined: (RtcConnection c, int uid, int elapsed) {
        remotes.value = [...remotes.value.where((x) => x != uid), uid];
      },
      onUserOffline: (RtcConnection c, int uid, UserOfflineReasonType r) {
        remotes.value = remotes.value.where((x) => x != uid).toList();
      },
      onAudioVolumeIndication: (RtcConnection c, List<AudioVolumeInfo> speakers, int n, int total) {
        // Agora sends two separate reports: one for me (uid 0) and one for everyone else.
        // Each used to wipe the other, so the speaking wave on the mics hardly ever showed. Keep both.
        final local = speakers.length == 1 && (speakers.first.uid ?? 0) == 0;
        final s = <int>{};
        for (final sp in speakers) {
          final u = sp.uid ?? 0;
          if ((sp.volume ?? 0) > 8 || (u == 0 && (sp.vad ?? 0) == 1 && (sp.volume ?? 0) > 3)) s.add(u);
        }
        if (local) {
          _meTalking = s.contains(0);
          _gateStep(speakers.first.volume ?? 0, (speakers.first.vad ?? 0) == 1);
        } else {
          _othersTalking = s..remove(0);
        }
        // only when somebody starts or stops: every report (several a second) drew all mics again, also in silence
        final t = {..._othersTalking, if (_meTalking) 0};
        if (!setEquals(t, talking.value)) talking.value = t;
      },
      // the voice / video pass runs out after a while: get a new one, so a long live or room is not cut
      onTokenPrivilegeWillExpire: (RtcConnection c, String old) async {
        final ch = channel;
        if (ch == null) return;
        try {
          final t = await _token(ch, myUid);
          if (channel == ch) await _e?.renewToken(t);
        } catch (_) {}
      },
      onError: (ErrorCodeType err, String msg) => status = 'error ${err.name}',
      // another app grabbed the mic / sound (a call, WhatsApp voice, Claude voice...): when it lets go,
      // the room voice comes back by itself instead of staying silent
      onLocalAudioStateChanged: (c, st, r) {
        final n = '$st $r'.toLowerCase();
        if (n.contains('failed') || n.contains('interrupted') || n.contains('busy')) _retryMic();
      },
    ));
    // no voice detection on MY mic while only listening (it can wake the phone's mic)
    await e.enableAudioVolumeIndication(interval: 400, smooth: 3, reportVad: false);
    // owner 25 Dec (too much data): talking goes out as speech (18 kbit/s instead of 64); songs switch to full music quality in musicOn.
    // clear, clean voice: good voice quality + a light noise filter (outside noise, fans, traffic) for
    // the phone mic, earbuds and hands-free alike - balanced, so the voice itself is not cut
    try {
      await e.setAudioProfile(
          profile: AudioProfileType.audioProfileSpeechStandard, scenario: AudioScenarioType.audioScenarioGameStreaming);
    } catch (_) {}
    try {
      await e.setAINSMode(enabled: false, mode: AudioAinsMode.ainsModeBalanced); // never on: Agora counts it per minute and it costs money (owner 23 Dec)
    } catch (_) {}
    try {
      // echo cancel + automatic level so loud and soft voices come out even
      await e.setParameters('{"che.audio.aec.enable":true}');
      await e.setParameters('{"che.audio.agc.enable":true}');
      await e.setParameters('{"che.audio.ns.enable":true}');
    } catch (_) {}
    _e = e;
    _watchCalls(); // a phone / WhatsApp call silences the room until it ends
    return e;
  }

  // ---- owner 23 Dec: entering a room took the mic away from the call he was on (Claude voice, WhatsApp ...).
  // When a call / another app is using the mic at that moment, the room's voice is NOT connected at all (nothing
  // of ours can touch the mic or the phone's sound). It connects by itself when that call ends, or at once when
  // the person unmutes on a seat. The seat, chat and gifts work as always meanwhile.
  static const waitNote = 'You are on a call - room sound starts when it ends. Not on a call? Tap here';
  static Timer? _waitT;
  static String? _waitCh;
  static bool _waitSeat = false;
  static final joinedLater = ValueNotifier<int>(0); // the room clears its note

  static void _stopWait() {
    _waitT?.cancel();
    _waitT = null;
    _waitCh = null;
  }

  /// The same rule everywhere for "he is on a call": ringing / SIM call, or somebody records AS A CALL. Any recorder used to
  /// count when a room was opened - our own one still closing from the room before, a voice message, "Hey Google" - and the
  /// room stayed silent with "You are on a call" although there was none (owner 31 Dec).
  static bool _isCall(int mode, int rec, List<int> src) =>
      mode == 1 || mode == 2 || (rec > 0 && (mode == 3 || src.contains(7) || src.contains(4)));

  /// The person said "I am not on a call" (tap on the note): this many recorders on this phone are not one.
  static int _ign = 0;
  static Future<void> notOnCall() async {
    try {
      final r = await _keep.invokeMethod('callState');
      _ign = (r is Map ? r['rec'] as int? : null) ?? 0;
      if (_hold) _ign = max(0, _ign - 1); // one of them is ours
    } catch (_) {}
    if (_waitCh != null) {
      await _joinWaiting();
    } else if (inPhoneCall) {
      await _callEnded();
    }
  }

  static Future<bool> _micBusy() async {
    try {
      final r = await _keep.invokeMethod('callState');
      if (r is! Map) return false;
      // nothing of ours records here, so a recorder that Android keeps silent is an app asleep behind the others
      final int all = (r['rec'] as int?) ?? 0, off = (r['off'] as int?) ?? 0;
      final rec = all - max<int>(_ign, off);
      return _isCall((r['mode'] as int?) ?? 0, rec, ((r['src'] as List?) ?? const []).cast<int>());
    } catch (_) {
      return false;
    }
  }

  /// on a call before our own voice starts? Our own mic of the room before closes within a moment: looked at again
  static Future<bool> _onCall() async {
    for (var n = 0; n < 4; n++) {
      if (!await _micBusy()) return false;
      if (n < 3) await Future.delayed(const Duration(milliseconds: 700));
    }
    return true;
  }

  static void _waitForCallEnd(String ch, bool onSeat) {
    _stopWait();
    _waitCh = ch;
    _waitSeat = onSeat;
    keepAlive(true, mic: false); // stay in the room meanwhile
    var free = 0, asking = false;
    _waitT = Timer.periodic(const Duration(milliseconds: 1500), (t) async {
      if (asking) return;
      asking = true;
      final busy = await _micBusy();
      asking = false;
      if (_waitT != t) return; // left the room / joined another way
      free = busy ? 0 : free + 1;
      if (free >= 4) await _joinWaiting(); // 6 s free: a call that only pauses its mic for a moment is still a call
    });
  }

  static Future<void> _joinWaiting() async {
    final ch = _waitCh;
    if (ch == null) return;
    final seat = _waitSeat;
    _stopWait();
    final err = await joinVoice(ch, onSeat: seat, force: true);
    if (err == null) joinedLater.value++;
  }

  static bool _mending = false, _mendSeat = false, _mendOpen = false;
  static int _leaveGo = 0;
  static Future<void> _lostLine(RtcEngine of) async {
    final ch = channel;
    if (_mending || ch == null || video || !identical(of, _e)) return;
    _mending = true;
    _mendSeat = _seat;
    _mendOpen = micOpen && !micMuted; // a tap on the mic / leaving the seat meanwhile changes these two
    final go = _leaveGo;
    try {
      var tried = false;
      for (final wait in const [1, 4, 10, 20, 30, 60]) {
        await Future.delayed(Duration(seconds: wait));
        // left, another room, or connected another way meanwhile
        if (go != _leaveGo || (channel != null && channel != ch) || (_joinCh != null && _joinCh != ch) || (tried && channel == ch)) return;
        tried = true;
        await joinVoice(ch, onSeat: _mendSeat, force: true, again: true);
        if (channel != ch) continue;
        if (_mendSeat) {
          final open = _mendOpen;
          await setSpeaker(true, muted: true);
          if (open) await mute(false);
        }
        if (!soundOn) await roomSound(false);
        return;
      }
    } catch (_) {
    } finally {
      _mending = false;
    }
  }

  // Joining takes a few seconds. A second join of the same room meanwhile (a mic was tapped, back from another app) waits
  // for the first one - before, it tore the first one down and the sound came and went. Leaving meanwhile stops it.
  static int _joinGo = 0;
  static String? _joinCh;
  static Future<String?>? _joining;

  /// Audio room: everyone listens; people on a seat also talk.
  static Future<String?> joinVoice(String ch, {required bool onSeat, bool force = false, bool again = false}) async {
    if (_joinCh == ch && _joining != null) return await _joining;
    if (channel != ch) soundOn = true;
    final go = ++_joinGo;
    _joinCh = ch;
    final f = _joining = _join(ch, go, onSeat: onSeat, force: force, again: again);
    try {
      return await f;
    } finally {
      if (go == _joinGo) {
        _joinCh = null;
        _joining = null;
      }
    }
  }

  static Future<String?> _join(String ch, int go, {required bool onSeat, required bool force, required bool again}) async {
    bool off() => go != _joinGo; // left, or a newer join
    _stopWait();
    try {
      if (!(await Permission.microphone.request()).isGranted) return 'Mic permission is needed';
      Permission.notification.request().catchError((_) => PermissionStatus.denied);
      if (off()) return null;
      if (channel == ch && _e != null && !again) {
        // already in this room's voice (coming back from the bubble / minimize): change NOTHING -
        // switching the mic / scenario here made the song drop to call quality and come back
        return null;
      }
      await _btOk();
      // is a call (phone, WhatsApp ...) on already, before our own voice starts?
      if (_e == null) {
        _preCall = await _onCall();
      } else {
        _preCall = inPhoneCall;
      }
      _own = 0;
      _callHits = _endHits = 0;
      micLent = false;
      inPhoneCall = false; // looked at again from the start for this room
      phoneCall.value = false;
      final busy = _preCall;
      if (off()) return null;
      await _leave(); // frees the old engine first
      if (off()) return null;
      if (busy && !force && !(onSeat && !micMuted)) {
        _waitForCallEnd(ch, onSeat);
        return waitNote;
      }
      // the pass first: without it no engine is needed, and nobody can take the engine away meanwhile
      final uid = myUid;
      final token = await _token(ch, uid);
      if (off()) return null;
      final e = await _engine();
      if (off()) return null;
      _ourSwitch();
      await e.disableVideo();
      await e.enableAudio();
      _bgMic(); // asked early, so the answer is there when the app is minimized
      // the phone's mic is held ONLY while I'm on a seat AND unmuted - a new seat starts muted, so
      // WhatsApp voice notes / calls / other apps keep their mic while I sit muted in a room
      await e.enableLocalAudio(onSeat && !micMuted);
      await e.muteLocalAudioStream(micMuted);
      await e.setDefaultAudioRouteToSpeakerphone(true);
      video = false;
      channel = ch;
      _seat = onSeat;
      _speaker = onSeat && !micMuted;
      remotes.value = [];
      await _joinSafe(e, () => e.joinChannel(
        token: token,
        channelId: ch,
        uid: uid,
        options: ChannelMediaOptions(
          clientRoleType: onSeat && !micMuted ? ClientRoleType.clientRoleBroadcaster : ClientRoleType.clientRoleAudience,
          publishMicrophoneTrack: onSeat && !micMuted,
          publishCameraTrack: false,
          autoSubscribeAudio: true,
          autoSubscribeVideo: false,
        ),
      ));
      // after joining, make sure a listener's phone mic really is off (the join can switch capture on)
      if (!(onSeat && !micMuted)) {
        try {
          await e.enableLocalAudio(false);
          await e.muteLocalAudioStream(true);
        } catch (_) {}
      }
      _ourSwitch();
      if (!_preCall) await e.muteAllRemoteAudioStreams(!hears); // the room is heard right away (not by whoever the owner muted)
      keepAlive(true, mic: onSeat && !micMuted); // the room keeps playing in the background
      return null;
    } catch (e) {
      if (off()) return null;
      channel = null;
      final t = '$e';
      // plain words instead of a technical error on the room screen
      if (t.contains('SocketException') || t.contains('TimeoutException') || t.contains('timed out') || t.contains('HandshakeException')) {
        return 'Voice: internet is slow - could not connect. Close and open the room again.';
      }
      return 'Voice: $e';
    }
  }

  /// Android 12+: without "Nearby devices" (Bluetooth connect) the voice engine cannot use the earbuds
  /// and the sound jumps to the phone speaker. Ask once; earbuds then stay connected in rooms and lives.
  static Future<void> _btOk() async {
    try {
      final st = await Permission.bluetoothConnect.status;
      if (!st.isGranted && !st.isPermanentlyDenied) await Permission.bluetoothConnect.request();
    } catch (_) {}
  }

  static Future<void> setSpeaker(bool onSeat, {bool muted = true}) async {
    final e = _e;
    if (_waitCh != null) {
      _waitSeat = onSeat; // not connected yet (on a call): remember it for later
      micMuted = muted;
      return;
    }
    _seat = _mendSeat = onSeat;
    if (!onSeat || !muted) _warm = false;
    if (!onSeat) {
      _resumeMic = false;
      _micRetry?.cancel();
    }
    if (e == null || channel == null) return;
    _ourSwitch();
    micMuted = muted;
    micOpen = onSeat && !muted;
    if (onSeat) {
      // mute is set FIRST - the mic never sends anything by itself; only the person's own tap unmutes
      await e.muteLocalAudioStream(muted);
      await e.enableAudio();
      // a muted seat does not hold the phone's mic (other apps keep working); it opens when unmuted
      await e.enableLocalAudio(_hold);
      // with room music playing the stream stays open (the song goes out); only my voice is silenced
      await e.muteLocalAudioStream(mixing ? false : muted);
      if (mixing) {
        try {
          await e.muteRecordingSignal(muted);
        } catch (_) {}
      }
    }
    unawaited(noiseSync());
    if (!onSeat) micLent = false;
    await _dropIfNotMine(); // left the mic: let go of the phone's mic
    if (channel != null && !video) keepAlive(true, mic: onSeat && !muted); // background service: microphone type only while my mic is open
    try {
      if (!_gate) {
        _vad = onSeat && !muted;
        await e.enableAudioVolumeIndication(interval: 400, smooth: 3, reportVad: _vad);
      }
    } catch (_) {}
    await _role();
  }

  /// Only listening (not on a mic, or muted): play the room like music, so the phone is NOT put in
  /// call mode - a WhatsApp / phone / Claude voice call keeps its mic and sound. Talking: call mode
  /// (echo cancel etc.).
  /// In a room I am a SPEAKER for Agora only while my mic is open (or my song plays). Sitting muted = listener:
  /// with Bluetooth earbuds a speaker always gets call quality, a listener gets full music quality.
  static bool _seat = false;
  static bool? _speaker;
  static Future<void> _role() async {
    final e = _e;
    if (e == null || channel == null || video) return;
    final sp = _seat && (!micMuted || mixing || _warm);
    if (_speaker == sp) return;
    _speaker = sp;
    try {
      final r = sp ? ClientRoleType.clientRoleBroadcaster : ClientRoleType.clientRoleAudience;
      await e.setClientRole(role: r);
      await e.updateChannelMediaOptions(ChannelMediaOptions(clientRoleType: r, publishMicrophoneTrack: sp));
    } catch (_) {
      _speaker = null;
    }
  }

  /// true while my mic is open (on a seat and unmuted)
  static bool micOpen = false;
  static Timer? _micRetry;

  /// Noise cancelling (owner 23 Dec: too much noise in rooms, and it must be FREE - Agora's AI filter is paid per minute,
  /// it stays off). The usual free filter always runs; on top of it my mic goes low by itself while I am not speaking, so
  /// a room with many open mics does not hum. It comes up again the moment a voice is heard.
  /// Normal = low, Strong = nearly silent, Off = as before (room Menu > Noise cancel).
  static bool _gate = false, _heard = false, _vad = false;
  static int _level = 100, _voiceAt = 0;

  static Future<void> noiseSync() async {
    final e = _e;
    if (e == null) return;
    _gate = micOpen && !micMuted && !mixing && Me.opts['noise'] != false;
    _heard = false; // only after a voice was really recognised on this phone may the mic go low
    _voiceAt = DateTime.now().millisecondsSinceEpoch;
    _setLevel(100);
    if (!_gate) {
      // muted: no voice detection either, it can wake the phone's mic and that looked like a call
      if (_vad) {
        _vad = false;
        try {
          await e.enableAudioVolumeIndication(interval: 400, smooth: 3, reportVad: false);
        } catch (_) {}
      }
      return;
    }
    _vad = true;
    try {
      await e.enableAudioVolumeIndication(interval: 200, smooth: 3, reportVad: true);
    } catch (_) {}
  }

  static void _setLevel(int v) {
    if (_level == v) return;
    _level = v;
    _e?.adjustRecordingSignalVolume(v).catchError((_) {});
  }

  static void _gateStep(int volume, bool voice) {
    if (!_gate || mixing) {
      _setLevel(100);
      return;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (voice) _heard = true;
    if (voice || volume > 60) {
      _voiceAt = now;
      _setLevel(100);
    } else if (_heard && now - _voiceAt > 1500) {
      _setLevel(Me.opts['noiseHard'] == true ? 12 : 40);
    }
  }

  /// mic was taken by another app: try again every 3 s until it works (only while I want to talk)
  static void _retryMic() {
    _micRetry?.cancel();
    var n = 0;
    _micRetry = Timer.periodic(const Duration(seconds: 3), (t) async {
      n++;
      final e = _e;
      if (e == null || !micOpen || n > 40) {
        t.cancel();
        return;
      }
      if (liveHidden || (!video && !_hold)) return; // lent to another app / a call: not taken back from it
      try {
        await e.enableLocalAudio(false);
        await e.enableLocalAudio(true);
        await e.muteLocalAudioStream(false);
        await _dropIfNotMine();
      } catch (_) {}
    });
  }

  /// back in the app: room sound plays again and, if I was talking, my mic opens again
  static Future<void> fixAudio() async {
    final e = _e;
    if (e == null || channel == null || video) return;
    // nothing is restarted (that made earbuds drop and songs change their sound): only make sure the room is heard
    if (!inPhoneCall) await roomSound(soundOn);
    unawaited(_look()); // a call that ended meanwhile: the sound comes back now, not 4 s later
  }

  /// room music is playing from this phone (the mic track must stay open for it)
  static bool mixing = false;

  /// muted = the phone's mic is really released (other apps can use it); unmuted = opened again
  static Future<void> mute(bool m) async {
    _resumeMic = false; // the newest wish counts
    if (_waitCh != null) {
      micMuted = m;
      if (!m) {
        // he unmutes himself while on a call: now he wants to talk in the room - connect at once
        _waitSeat = true;
        await _joinWaiting();
        if (_e != null && channel != null) await mute(false);
      }
      return;
    }
    _mendOpen = !m;
    final e = _e;
    if (e == null) return;
    if (!m && !_seat && !video) return; // not on a mic seat: the phone's mic is never opened
    _ourSwitch();
    final wasOpen = _seat && micOpen && !mixing && !micLent;
    if (!m) micLent = false; // my own tap: I want to talk now
    micOpen = !m;
    micMuted = m;
    unawaited(noiseSync());
    if (mixing) {
      _warm = false;
      // music playing: the room keeps hearing the song; mute only silences my voice
      try {
        await e.enableLocalAudio(_hold);
        await e.muteLocalAudioStream(false);
        await e.muteRecordingSignal(m);
        await _dropIfNotMine();
      } catch (_) {}
      if (channel != null && !video) keepAlive(true, mic: micOpen && _seat); // heard with the app minimized, also over a song
      return;
    }
    if (m) {
      _micRetry?.cancel();
      if (wasOpen && _mayWarm) {
        // only my voice stops; the room's sound is not touched
        _warm = true;
        await e.muteLocalAudioStream(true);
        if (!_mayWarm) await _cool(); // the app was left in that very moment
        if (channel != null) keepAlive(true, mic: false);
        return;
      }
      _warm = false;
      await e.muteLocalAudioStream(true);
      await e.enableLocalAudio(false); // mic let go at once
      await _role();
      if (channel != null) keepAlive(true, mic: false);
    } else if (_warm) {
      _warm = false;
      await e.muteLocalAudioStream(false); // the mic was never closed
      await _dropIfNotMine();
      if (channel != null) keepAlive(true, mic: micOpen && _seat);
    } else {
      try {
        await e.muteRecordingSignal(false);
      } catch (_) {}
      await _role(); // speaker again
      await e.enableLocalAudio(true); // mic taken only now
      await e.muteLocalAudioStream(false);
      await _dropIfNotMine();
      if (channel != null) keepAlive(true, mic: video || (micOpen && _seat));
    }
  }

  /// my mic button state (true = my voice is off)
  static bool micMuted = true;

  /// music started / stopped: the song goes out to the room even while my voice is muted
  static Future<void> musicOn(bool on) async {
    final e = _e;
    mixing = on;
    _warm = false; // the song opens / closes the mic by its own rule
    if (e == null) return;
    unawaited(noiseSync());
    _ourSwitch();
    try {
      // owner 20 Dec: while music plays -> MUSIC mode everywhere (full sound, bass, stereo);
      // only talking, no music -> normal call mode (clear voice, echo cancel)
      if (on) {
        try {
          await e.setAdvancedAudioOptions(options: const AdvancedAudioOptions(audioProcessingChannels: 2)); // real stereo
        } catch (_) {}
        await e.setAudioProfile(profile: AudioProfileType.audioProfileMusicHighQualityStereo);
        await _role(); // the song goes out, also while my voice is muted
        await e.enableLocalAudio(video || _hold); // off the seat (or the mic is lent) a song never opens the phone's mic
        await e.muteLocalAudioStream(false);
        await e.muteRecordingSignal(micMuted);
      } else {
        try {
          await e.setAdvancedAudioOptions(options: const AdvancedAudioOptions(audioProcessingChannels: 1));
        } catch (_) {}
        await e.setAudioProfile(profile: AudioProfileType.audioProfileSpeechStandard);
        await e.muteRecordingSignal(false);
        if (micMuted) {
          await e.muteLocalAudioStream(true);
          await e.enableLocalAudio(false);
        }
        await _role();
      }
    } catch (_) {}
  }

  /// Live video: the host sends camera + mic, viewers watch.
  static Future<String?> joinLive(String ch, {required bool host}) async {
    try {
      if (host) {
        final p = await [Permission.camera, Permission.microphone].request();
        if (!(p[Permission.camera]?.isGranted ?? false) || !(p[Permission.microphone]?.isGranted ?? false)) {
          return 'Camera and mic permission are needed';
        }
      }
      await _btOk();
      await leave(); // frees the old engine first
      final e = await _engine();
      final uid = myUid;
      liveUid = uid;
      _livePub = host;
      _liveCamOff = false;
      _liveSoundOff = false;
      micMuted = !host;
      micOpen = host;
      final token = await _token(ch, uid);
      await e.enableVideo();
      await e.enableAudio();
      await e.setDefaultAudioRouteToSpeakerphone(true);
      if (host) await e.startPreview();
      video = true;
      channel = ch;
      remotes.value = [];
      await _joinSafe(e, () => e.joinChannel(
        token: token,
        channelId: ch,
        uid: uid,
        options: ChannelMediaOptions(
          clientRoleType: host ? ClientRoleType.clientRoleBroadcaster : ClientRoleType.clientRoleAudience,
          publishMicrophoneTrack: host,
          publishCameraTrack: host,
          autoSubscribeAudio: true,
          autoSubscribeVideo: true,
        ),
      ));
      unawaited(noiseSync());
      keepAlive(true, mic: host); // the screen stays on during a live (it went dark and that closed the live)
      return null;
    } catch (e) {
      channel = null;
      return 'Live: $e';
    }
  }

  static Future<void> switchCamera() async => _e?.switchCamera();

  /// my Agora uid in the current live (host or viewer)
  static int liveUid = 0;

  /// host / guest camera off-on (viewers then see the host picture instead)
  static Future<void> camOff(bool off) async {
    _liveCamOff = off;
    final e = _e;
    if (e == null) return;
    try {
      await e.muteLocalVideoStream(off);
      await e.enableLocalVideo(!off);
    } catch (_) {}
  }

  /// viewer: turn all live sound off / on on this phone
  static Future<void> soundOff(bool off) async {
    _liveSoundOff = off;
    try {
      await _e?.muteAllRemoteAudioStreams(off);
    } catch (_) {}
  }

  /// viewer accepted by the host: send camera + mic (guest window), or stop again
  static Future<String?> becomeGuest(bool on) async {
    final e = _e;
    if (e == null || channel == null) return 'Not in a live';
    try {
      if (on) {
        final p = await [Permission.camera, Permission.microphone].request();
        if (!(p[Permission.camera]?.isGranted ?? false) || !(p[Permission.microphone]?.isGranted ?? false)) {
          return 'Camera and mic permission are needed';
        }
        await e.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
        await e.enableLocalVideo(true);
        await e.startPreview();
      }
      _livePub = on;
      _liveCamOff = false;
      micMuted = !on;
      micOpen = on;
      await e.updateChannelMediaOptions(ChannelMediaOptions(
        clientRoleType: on ? ClientRoleType.clientRoleBroadcaster : ClientRoleType.clientRoleAudience,
        publishCameraTrack: on,
        publishMicrophoneTrack: on,
      ));
      if (!on) {
        await e.stopPreview();
        await e.setClientRole(role: ClientRoleType.clientRoleAudience);
      }
      return null;
    } catch (err) {
      return 'Guest: $err';
    }
  }

  /// Join; if Agora says "already in a channel" (-17), leave cleanly, wait a moment and try once more.
  static Future<void> _joinSafe(RtcEngine e, Future<void> Function() join) async {
    try {
      await join();
    } on AgoraRtcException catch (x) {
      if (x.code != -17) rethrow;
      try {
        await e.leaveChannel();
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 900));
      await join();
    }
  }

  /// [room] = only that room's voice: a page that closes late never cuts the room opened since
  static Future<void> leave({String? room}) {
    if (room != null && channel != room && _waitCh != room && _joinCh != room && (channel ?? _waitCh ?? _joinCh) != null) {
      return Future.value();
    }
    if (room == null || _joinCh == null || _joinCh == room) {
      _joinGo++; // a join on its way stops
      _leaveGo++;
      _joinCh = null;
      _joining = null;
    }
    return _leave();
  }

  static Future<void> _leave() async {
    final waited = _waitCh != null;
    _stopWait();
    final e = _e;
    if (e == null) {
      _seat = false;
      micOpen = false;
      micMuted = true;
      _warm = false;
      if (waited) _serviceOff();
      return;
    }
    // always leave, even if we think we are out: a failed join can leave the engine half-inside,
    // and then every next join fails with AgoraRtcException(-17)
    try {
      if (video) await e.stopPreview();
      await e.leaveChannel();
    } catch (_) {}
    // give the mic back to the phone: switch local capture off and free the engine completely,
    // so other apps (calls, WhatsApp, recorder) can use the mic again
    try {
      await e.enableLocalAudio(false);
    } catch (_) {}
    // hand the phone's sound back as it was: speaker flag off, so calls / other apps / earbuds
    // don't stay stuck on the loudspeaker after leaving a room
    try {
      await e.setEnableSpeakerphone(false);
    } catch (_) {}
    try {
      await e.release();
    } catch (_) {}
    // a newer room may already have made a new engine while this one was closing: never wipe that one
    if (identical(_e, e)) {
      _e = null;
      _speaker = null;
      _warm = false;
      _bt = false;
      _seat = false;
      channel = null;
      video = false;
      liveHidden = false;
      _livePub = false;
      // owner 23 Dec: leaving a room while unmuted left "my mic is open" behind, so the NEXT room (or the end
      // of a call) opened the phone's mic by itself. Every room starts with the mic let go.
      _micRetry?.cancel();
      micLent = false;
      micOpen = false;
      micMuted = true;
      remotes.value = [];
      talking.value = <int>{};
    }
    _serviceOff();
  }

  /// the background service ends - not when another room is open or opening by now
  static void _serviceOff() {
    if (channel == null && _joinCh == null && _waitCh == null) keepAlive(false);
  }

  /// Foreground service: the room keeps running (and you stay on the mic) with the app in the background.
  static const _keep = MethodChannel('second/keepalive');

  /// Goes up by one each time "Exit room" is tapped on the notification.
  static final exitRequest = ValueNotifier<int>(0);
  static bool _exitHooked = false;

  static void keepAlive(bool on, {bool mic = false}) {
    if (!_exitHooked) {
      _exitHooked = true;
      _keep.setMethodCallHandler((call) async {
        if (call.method == 'rec') unawaited(_look()); // an app started or stopped recording
        if (call.method == 'exitRoom') {
          exitRequest.value++;
          await leave(); // frees the mic right away
        }
        return null;
      });
    }
    _keep.invokeMethod(on ? 'start' : 'stop', {'mic': mic}).catchError((_) => false);
    // battery (owner 25 Dec): the screen may go dark in a room now, because the mic no longer closes with it. It stays on
    // only during a live, or while I talk on a version that can not use the mic with the screen off.
    _keep.invokeMethod('screenOn', {'on': on && (video || (mic && _bgOk != true))}).catchError((_) => false);
  }

  /// Makes a safe Agora channel name.
  static String chan(String prefix, String raw) {
    final s = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final cut = s.length > 40 ? s.substring(0, 40) : s;
    return '${prefix}_$cut';
  }
}
