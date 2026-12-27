// Problem reporter: the apps write what went wrong (server errors, failed coin sends, crashes) to the
// database, and SHUT UP Control shows it in its System check page with a plain explanation.
import 'package:cloud_firestore/cloud_firestore.dart';

import 'cloud.dart';
import 'flavor.dart';
import 'state.dart';

class ErrLog {
  static final _last = <String, DateTime>{};

  /// write one problem (same place at most once a minute, so a broken thing doesn't flood the log)
  static Future<void> add(String where, String msg) async {
    final now = DateTime.now();
    final l = _last[where];
    if (l != null && now.difference(l).inSeconds < 60) return;
    _last[where] = now;
    try {
      await Cloud.db.collection('errlog').add({
        'app': kLudo ? 'AFFI Ludo' : kVibe ? 'Mehfil' : 'Second', // the inside name, Control lists by it
        'where': where,
        'msg': msg.length > 400 ? msg.substring(0, 400) : msg,
        'id': Me.shownId,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }
}

/// What a problem means, in plain words (Roman Urdu), and what to do.
String explainError(String where, String msg) {
  final m = msg.toLowerCase();
  if (m.contains('limit') || m.contains('quota') || m.contains('1101') || m.contains('daily write')) {
    return 'Cloudflare free plan daily limit reached - the coins/ban server cannot write today. It resets at 7 pm (Toronto), or use Workers Paid (\$5/month).';
  }
  if (m.contains('permission') || m.contains('denied')) {
    return 'Firebase database rules are blocking this - paste the rules again in the Firebase console.';
  }
  if (m.contains('wrong reseller') || m.contains('pin')) return 'Reseller ID or PIN is wrong - check the PIN in Control > VIP resellers / Coins.';
  if (m.contains('password') || m.contains('403') || m.contains('no"') || m == 'no') return 'Owner password ghalat ya purana - Control mein dobara login karo.';
  if (m.contains('http 5') || m.contains('502') || m.contains('500')) return 'The server had an internal error - try again in a while; if it keeps happening the server code needs a look.';
  if (m.contains('socket') || m.contains('timeout') || m.contains('failed host') || m.contains('network')) {
    return 'The phone internet was weak/off or could not reach the server - check the phone connection.';
  }
  if (m.contains('-17') || m.contains('agora')) return 'Voice (Agora) connection got stuck - leaving and re-entering the room fixes it.';
  if (m.contains('not enough stock')) return 'Reseller is out of stock - give stock from Control.';
  if (where.startsWith('crash')) return 'A code error inside the app - note it and send it; it will be fixed in the next update.';
  return 'New problem - send the message below so it can be checked and fixed.';
}
