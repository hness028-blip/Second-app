// Proof of coins (owner 23 Dec): every time coins are put in or taken from an ID, that person gets a message,
// and the owner gets one too - given, NOT given (with the reason), and "arrived" from the person's own phone.
// The owner's ones are all in one chat in Messages: "Coin receipts".
import 'dart:async';

import 'cloud.dart';
import 'ledger.dart' show Ledger;
import 'dm.dart' show sendPmAs;
import 'me.dart' show fmt;
import 'state.dart';

const kReceiptId = 'COINS';
const kReceiptName = 'Coin receipts';

/// 20K, 1.25M; when the short number leaves something out, the exact one stands behind it (this is the proof of coins)
String _n(num v) {
  final n = v.abs().round(), k = fmt(n);
  final whole = n < 1000 || n % (n >= 1000000 ? 10000 : 10) == 0 && n < 100000000;
  return whole && !(n >= 100000 && n < 1000000 && n % 1000 != 0) && !(n >= 100000000 && n % 1000000 != 0) ? k : '$k ($n)';
}

String _now() {
  final d = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

class Receipts {
  static Future<String> _name(String id) async {
    try {
      return ((await Cloud.db.collection('pub').doc(id).get().timeout(const Duration(seconds: 8))).data()?['name'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  static Future<void> _owner(String text, {String to = '', int coins = 0}) {
    Ledger.log('Coins', text, coins: coins, who: [to]); // stays for ever, also when a chat is gone
    return sendPmAs(kReceiptId, kReceiptName, '143', '', text);
  }

  /// after an order to the server; r = its answer, null = no answer came
  static void order(String path, Map<String, dynamic> body, Map<String, dynamic>? r) {
    if (Cloud.user != null) _other(path, body, r);
    final sell = path == '/ban/rsend', stock = path == '/ban/rstock';
    if (!sell && !stock && path != '/ban/gold') return;
    if (Cloud.user == null) return;
    final raw = stock ? body['add'] : body['gold'];
    final n = raw is num ? raw : num.tryParse('$raw') ?? 0;
    final to = (stock ? body['rid'] : (body['to'] ?? body['id']))?.toString().trim() ?? '';
    if (n == 0 || to.isEmpty || to.contains('/')) return;
    unawaited(_order(sell, stock, n, to, r));
  }

  /// VIP, stock, posts and blocks: a receipt too, also when somebody with a power (not the owner) did it, and when the
  /// server said no
  static void _other(String path, Map<String, dynamic> body, Map<String, dynamic>? r) {
    final to = '${body['to'] ?? body['sub'] ?? body['id'] ?? ''}'.trim();
    final what = switch (path) {
      '/ban/vip' => '${body['vip']}' != '0' ? 'VIP${body['vip']} for ${body['days'] ?? 30} days' : '${body['svip']}' != '0' ? 'SVIP${body['svip']} for ${body['days'] ?? 30} days' : 'VIP / SVIP removed',
      '/ban/rvsend' => '${body['kind']}'.toUpperCase() + '${body['lv']} for 30 days',
      '/ban/rgive' => body['frozen'] != null ? (body['frozen'] == true ? 'Reseller frozen' : 'Reseller opened again') : '${body['gold']}' == '0' && body['subPin'] != null ? 'Reseller PIN set' : '${body['gold']} coins into the seller stock',
      '/ban/role' => 'Posts now: ${body['roles'] is List ? ((body['roles'] as List).isEmpty ? 'none (taken away)' : (body['roles'] as List).join(', ')) : body['role']}',
      '/ban/set' => body['on'] == true ? 'BLOCKED in the app' : 'Unblocked in the app',
      _ => '',
    };
    if (what.isEmpty || to.isEmpty) return;
    final by = Me.isOwner ? 'Owner (ID 143)' : '${Me.name} (ID ${Me.shownId})';
    final state = r == null ? 'NO ANSWER FROM THE SERVER - check this ID' : r['ok'] == true ? 'DONE' : 'NOT DONE: ${r['error'] ?? 'error'}';
    final text = '$what\nTo: ID $to\nBy: $by\n$state';
    Ledger.log(path.contains('role') || path.contains('set') ? 'Post' : 'Coins', text, who: [to]);
    if (!Me.isOwner) unawaited(sendPmAs(kReceiptId, kReceiptName, '143', '', '$text\n${_now()}').catchError((_) {}));
  }

  static Future<void> _order(bool sell, bool stock, num n, String to, Map<String, dynamic>? r) async {
    try {
      final name = await _name(to);
      final who = '${name.isEmpty ? '' : '$name '}(ID $to)';
      final by = sell ? 'Reseller ${Me.name} (ID ${Me.shownId})' : 'Owner (ID 143)';
      final what = '${_n(n)} coins${stock ? ' in the reseller stock' : ''}';
      if (r?['ok'] == true) {
        await _owner('${n > 0 ? '✅ GIVEN' : '➖ TAKEN BACK'}: $what\n${n > 0 ? 'To' : 'From'}: $who\nBy: $by\n${_now()}', to: to);
        if (to != '143') {
          final text = n > 0 ? '🪙 ${_n(n)} coins were added to your ${stock ? 'reseller stock' : 'account'}.' : '➖ ${_n(n)} coins were taken back from your ${stock ? 'reseller stock' : 'account'}.';
          await sendPmAs(sell ? Me.shownId : '143', sell ? Me.name : '', to, name, '$text\nBy: $by\nYour ID: $to\n${_now()}');
        }
      } else {
        await _owner('${r == null ? '❓ NO ANSWER FROM THE SERVER - check this ID' : '❌ NOT GIVEN'}: $what\nTo: $who\nBy: $by'
            '${r == null ? '' : '\nReason: ${r['error'] ?? 'error'}'}\n${_now()}', to: to);
      }
    } catch (_) {}
  }

  /// on the person's own phone: the coins are really in the account now
  static void arrived(int n) {
    if (Cloud.user == null || Me.isOwner || Me.shownId.isEmpty) return;
    unawaited(_owner('📥 ARRIVED: ${_n(n)} coins\nIn: ${Me.name} (ID ${Me.shownId})\nBalance now: ${_n(Me.gold)}\n${_now()}', coins: n).catchError((_) {}));
  }
}
