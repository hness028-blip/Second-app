// Sounds of AFFI Ludo. This one only shakes the phone a little; the AFFI Ludo build puts the real sounds in (ci/ludo/sfx_full.dart).
import 'package:flutter/services.dart';

import 'wallet.dart';

class Sfx {
  static Future<void> init() async {}
  static void play(String name) {
    if (!LM.opt('vib')) return;
    if (name == 'kill' || name == 'win' || name == 'hit') {
      HapticFeedback.mediumImpact();
    } else if (name == 'roll' || name == 'tap') {
      HapticFeedback.selectionClick();
    }
  }
}
