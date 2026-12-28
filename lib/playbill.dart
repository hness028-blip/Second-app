// Google Play payments (Play Store build only): Wallet packs are bought with Google Play Billing.
// Order: Google takes the money -> our server asks Google if the purchase is real -> gold is added and saved
// -> the purchase is "consumed" so the pack can be bought again. Whatever stops half way (no internet, app
// closed) is picked up at the next start.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'errlog.dart' show ErrLog;
import 'flavor.dart';
import 'ledger.dart' show Ledger;
import 'guard.dart' show Guard;
import 'ludo/owner3.dart' show packBonus;
import 'me.dart' show kPacks;
import 'rewards.dart' show Rw;
import 'state.dart';
import 'updater.dart' show kPlayBuild;

class PlayBill {
  static final _iap = InAppPurchase.instance;
  static StreamSubscription<List<PurchaseDetails>>? _sub;
  static final Set<String> _working = {};

  /// packs as Google has them (price already in the user's own money); empty until loaded
  static final ValueNotifier<Map<String, ProductDetails>> products = ValueNotifier({});

  /// a line for the user (Wallet shows it)
  static final ValueNotifier<String> note = ValueNotifier('');
  static void _say(String s) {
    note.value = '';
    note.value = s;
  }

  static String idOf(int gold) => 'gold_$gold';

  /// after login: listen, then finish purchases that were paid but not delivered yet
  static Future<void> start() async {
    if (!kPlayBuild) return;
    _sub ??= _iap.purchaseStream.listen((l) {
      for (final p in l) {
        unawaited(_handle(p));
      }
    }, onError: (Object e) => ErrLog.add('google pay', e.toString()));
    try {
      if (!await _iap.isAvailable()) return;
      await _iap.restorePurchases();
      await load();
    } catch (e) {
      ErrLog.add('google pay start', e.toString());
    }
  }

  static Future<void> load() async {
    if (!kPlayBuild) return;
    try {
      final r = await _iap.queryProductDetails({for (final p in kPacks) idOf(p[0])});
      products.value = {for (final d in r.productDetails) d.id: d};
      if (r.error != null) ErrLog.add('google pay packs', r.error!.message);
    } catch (e) {
      ErrLog.add('google pay packs', e.toString());
    }
  }

  /// '' = the Google payment sheet opened, else the reason
  static Future<String> buy(int gold) async {
    if (products.value.isEmpty) await load();
    final d = products.value[idOf(gold)];
    if (d == null) return 'This pack is not available on Google Play yet';
    final uid = Me.uid;
    if (uid.isEmpty) return 'Please log in first';
    try {
      // never take money while our server cannot check it
      final r = await Guard.post('/ban/iap', {'check': true});
      if (r['ok'] != true) return (r['error'] ?? 'Payments are not ready. Try again later.').toString();
      final ok = await _iap.buyConsumable(
          purchaseParam: PurchaseParam(productDetails: d, applicationUserName: uid), autoConsume: false);
      return ok ? '' : 'Google Play did not open. Try again.';
    } catch (e) {
      ErrLog.add('google pay buy', e.toString());
      return 'Google Play did not open. Try again.';
    }
  }

  static Future<void> _handle(PurchaseDetails p) async {
    if (p.status == PurchaseStatus.pending) {
      _say('Payment is waiting. Gold comes as soon as Google confirms it.');
      return;
    }
    if (p.status == PurchaseStatus.error) {
      _say('Payment did not go through. No gold was added.');
      ErrLog.add('google pay', p.error?.message ?? 'error');
      return;
    }
    if (p.status == PurchaseStatus.canceled) return;
    final token = p.verificationData.serverVerificationData;
    if (token.isEmpty || !_working.add(token)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      var done = prefs.getStringList('iapDone') ?? <String>[];
      final uid = Me.uid;
      if (uid.isEmpty) return;
      if (!done.contains(token)) {
        final r = await Guard.post('/ban/iap', {
          'pkg': kLudo ? 'com.shutup.affiludo' : kVibe ? 'com.shutup.mehfil' : 'com.shutup.second',
          'product': p.productID,
          'token': token,
          'id': uid,
          'sid': Me.shownId,
        });
        if (r['ok'] != true) {
          _say('${r['error'] ?? 'Could not check the payment'}. It is tried again when the app opens.');
          return;
        }
        if (Me.uid != uid) return; // logged into another ID meanwhile: the next start of the right ID takes it
        final n = (r['gold'] as num?)?.toInt() ?? 0;
        if (r['done'] != true && n > 0) {
          final extra = Me.firstBonusUsed ? 0 : n ~/ 5;
          Me.firstBonusUsed = true;
          Me.demoWiped = true;
          final more = kLudo ? packBonus(n)?.$1 ?? 0 : 0; // the owner's feast bonus (Owner Panel)
          Me.gold += n + extra + more;
          Me.bought += n; // counts towards VIP
          Rw.addBought(n);
          await Me.save();
          Ledger.log('Coins', 'Bought $n coins on Google Play${extra + more > 0 ? ' + ${extra + more} bonus' : ''}', coins: n + extra + more);
          // gold is saved first, then the note "counted": paid gold can never get lost
          done = [token, ...done].take(100).toList();
          await prefs.setStringList('iapDone', done);
          _say('+${n + extra + more} gold${extra > 0 ? ' (first recharge bonus +$extra)' : ''}');
        }
      }
      // tell the server it is delivered, then let the pack be bought again
      final f = await Guard.post('/ban/iap', {'token': token, 'id': uid, 'finish': true});
      if (f['ok'] != true) return;
      await _iap.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>().consumePurchase(p);
    } catch (e) {
      ErrLog.add('google pay', e.toString());
      _say('No connection. Your payment is safe and is tried again when the app opens.');
    } finally {
      _working.remove(token);
    }
  }
}
