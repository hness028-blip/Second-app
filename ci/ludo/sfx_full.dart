// Sounds of AFFI Ludo (made by ci/ludo/sounds.py). Low-latency players, one for every sound, so that nothing waits.
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

import 'wallet.dart';

class Sfx {
  static final _p = <String, AudioPlayer>{};
  static const names = ['roll', 'step', 'kill', 'win', 'lose', 'coin', 'tap', 'card', 'hit', 'pot', 'open', 'up'];

  static Future<void> init() async {
    try {
      // plays next to the voice room and next to other music, never stops them
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      for (final n in names) {
        final a = AudioPlayer();
        await a.setReleaseMode(ReleaseMode.stop);
        await a.setPlayerMode(PlayerMode.lowLatency);
        await a.setSource(AssetSource('ludo/s_$n.wav'));
        _p[n] = a;
      }
    } catch (_) {}
  }

  static void play(String name) {
    if (LM.opt('vib')) {
      if (name == 'kill' || name == 'win' || name == 'hit') {
        HapticFeedback.mediumImpact();
      } else if (name == 'roll' || name == 'tap') {
        HapticFeedback.selectionClick();
      }
    }
    if (!LM.opt('sound')) return;
    final a = _p[name];
    if (a == null) return;
    a.stop().then((_) => a.resume()).catchError((_) {});
  }
}
