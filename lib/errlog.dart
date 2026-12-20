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
        'app': kAppName,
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
    return 'Cloudflare free plan ki roz ki had poori - coins/ban server aaj likh nahi pa raha. Raat 7 baje (Toronto) reset hogi, ya Workers Paid (\$5/mahina) le lo.';
  }
  if (m.contains('permission') || m.contains('denied')) {
    return 'Firebase database rules is kaam ko rok rahe hain - Firebase console mein rules dobara paste karne honge.';
  }
  if (m.contains('wrong reseller') || m.contains('pin')) return 'Reseller ki ID ya PIN ghalat hai - Control > VIP resellers / Coins mein PIN check karo.';
  if (m.contains('password') || m.contains('403') || m.contains('no"') || m == 'no') return 'Owner password ghalat ya purana - Control mein dobara login karo.';
  if (m.contains('http 5') || m.contains('502') || m.contains('500')) return 'Server ne andar error diya - thodi der baad dobara try karo; bar bar ho to server ka code dekhna hoga.';
  if (m.contains('socket') || m.contains('timeout') || m.contains('failed host') || m.contains('network')) {
    return 'Us phone ka internet kamzor/band tha ya server tak pahunch nahi hui - phone ka net check karo.';
  }
  if (m.contains('-17') || m.contains('agora')) return 'Awaaz (Agora) ka connection atka - room se nikal kar dobara aane se theek ho jata hai.';
  if (m.contains('not enough stock')) return 'Reseller ke paas stock khatam - Control se stock do.';
  if (where.startsWith('crash')) return 'App ke andar ek code error - ye note karke bhejo, agle update mein theek kar dunga.';
  return 'Naya masla - neeche likha message bhejo, dekh ke theek kar dunga.';
}
