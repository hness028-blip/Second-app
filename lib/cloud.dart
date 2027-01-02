import 'dart:async';
import 'flavor.dart';
// Firebase: real login and a fixed 6-digit ID for every user.
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'guard.dart' show Guard;
import 'ledger.dart' show Ledger;
import 'state.dart';
import 'lvkeep.dart' show LvKeep;
import 'saver.dart' show Burst;
import 'salary.dart' show flushMicTime;
import 'ownername.dart' show Names;

class Cloud {
  /// gifts others send me (even while I'm not in that room) land in earn/<myUid>.t; add the new part to my
  /// received gold, so it shows in my exchange / diamonds
  static Future<void> pullEarn() async {
    final u = user?.uid ?? '';
    if (u.isEmpty) return;
    try {
      final s = await db.collection('earn').doc(u).get();
      final t = ((s.data()?['t'] as num?) ?? 0).toInt();
      if (t > Me.earnSeen) {
        Me.received += t - Me.earnSeen;
        Me.earnSeen = t;
        Me.save();
      }
    } catch (_) {}
  }

  /// sender side: put the gift's gold on each receiver's earn doc
  static void addEarn(Iterable<String> uids, int each) {
    if (each <= 0) return;
    for (final u in uids) {
      if (u.isEmpty) continue;
      final n = DateTime.now().toUtc().add(const Duration(hours: 5)); // Pakistan time, like the salary week
      final day = '${n.year}${n.month.toString().padLeft(2, '0')}${n.day.toString().padLeft(2, '0')}';
      // per day, for the salary target. The owner's own gifts are free for him, so they never make a salary.
      _earn.add(u, (each, Me.isOwner ? const {} : {day: each}));
    }
  }

  /// a combo is added up for 3 s: one write for each receiver, not one for every tap
  static final _earn = Burst<(int, Map<String, int>)>((u, s) {
    db.collection('earn').doc(u).set({
      't': FieldValue.increment(s.$1),
      if (s.$2.isNotEmpty) 'dd': {for (final e in s.$2.entries) e.key: FieldValue.increment(e.value)},
    }, SetOptions(merge: true)).catchError((_) {});
  }, (a, b) => (a.$1 + b.$1, {for (final k in {...a.$2.keys, ...b.$2.keys}) k: (a.$2[k] ?? 0) + (b.$2[k] ?? 0)}));

  /// what still waits on the phone is handed over while this login is still open
  static Future<void> _sendWaiting() async {
    Burst.flushAll();
    await flushMicTime().timeout(const Duration(seconds: 2), onTimeout: () {}).catchError((_) {});
  }

  static bool ready = false;
  static String error = '';

  static Future<void> init() async {
    if (ready) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'AIzaSyCeH-8ieLWai0EPxoS_K6TAjg3WWSUZ3Tc',
          appId: '1:101628795280:android:a969a31af8dca0141dbb15',
          messagingSenderId: '101628795280',
          projectId: 'second-641ea',
          storageBucket: 'second-641ea.firebasestorage.app',
        ),
      );
      // bigger store on the phone: rooms seen before show at once on opening (40 MB was too small with all the pictures)
      try {
        FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true, cacheSizeBytes: 200 * 1024 * 1024);
      } catch (_) {}
      ready = true;
    } catch (e) {
      error = '$e';
    }
  }

  static FirebaseAuth get auth => FirebaseAuth.instance;
  /// Second and VIBE WORLD share one Firebase project but keep everything apart:
  /// VIBE's top-level collections start with v_ (v_users, v_rooms ...).
  static AppDb get db => const AppDb();
  static User? get user => ready ? auth.currentUser : null;

  /// A real account = Google or phone. Old quick (anonymous) accounts must log in again.
  static bool get realAccount {
    final u = ready ? auth.currentUser : null;
    return u != null && !u.isAnonymous;
  }

  /// Log in with Google: that Gmail's own account (a new Gmail gets a new ID).
  static Future<void> signInWith(AuthCredential cred) async {
    // every Gmail is its OWN ID (owner 20 Dec): never join a new Gmail onto an old quick (guest) login
    // that was still on this phone - that gave a new Gmail the old ID instead of a new one
    final u = auth.currentUser;
    if (u != null) {
      try {
        await auth.signOut();
      } catch (_) {}
    }
    await auth.signInWithCredential(cred);
  }

  /// The email of the Google account joined to this login ('' = none).
  static String get linkedEmail {
    final u = user;
    if (u == null) return '';
    if ((u.email ?? '').isNotEmpty) return u.email!;
    for (final p in u.providerData) {
      if ((p.email ?? '').isNotEmpty) return p.email!;
    }
    return '';
  }

  /// OWNER ONLY: join his Gmail onto the old quick (guest) login that holds ID 143, keeping the SAME
  /// account (same uid, ID, gold, items). Returns '' when done, else a clear reason. Never signs out.
  static Future<String> linkOwnerGmail(String ownerEmail) async {
    final u = user;
    if (u == null) return 'No connection to server. Check internet and open the app again.';
    if (!Me.isOwner) return 'Only the owner can do this.';
    if (!u.isAnonymous) return 'This ID is already joined to a login.';
    try {
      final gs = GoogleSignIn(
          scopes: const ['email'],
          serverClientId: '101628795280-c3n07mvhajpsn6la7e73sijurqngk50p.apps.googleusercontent.com');
      await gs.signOut().catchError((_) => null); // always let him pick the account
      final acc = await gs.signIn();
      if (acc == null) return 'Cancelled - nothing was changed.';
      if (acc.email.toLowerCase() != ownerEmail) return 'Please choose $ownerEmail (you chose ${acc.email}). Nothing was changed.';
      final ga = await acc.authentication.timeout(const Duration(seconds: 20));
      await u
          .linkWithCredential(GoogleAuthProvider.credential(idToken: ga.idToken, accessToken: ga.accessToken))
          .timeout(const Duration(seconds: 25));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'credential-already-in-use' || e.code == 'email-already-in-use') {
        return 'This Gmail already has ANOTHER ID in Second, so it could not be joined to 143. Nothing was changed. Send this message to Claude.';
      }
      return 'Google: ${e.code}. Nothing was changed.';
    } catch (e) {
      return 'Could not join the Gmail ($e). Nothing was lost - try again.';
    }
    // the login is joined: now make sure the account in the cloud really says owner and has his things
    try {
      final ref = db.collection('users').doc(u.uid);
      await ref.set({'owner': true}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      Me.authUid = u.uid;
      await Me.save();
      await flushWallet().timeout(const Duration(seconds: 12));
      final d = (await ref.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 12))).data() ?? {};
      if (d['owner'] != true || d['shortId'] == null || d['wallet'] is! Map) {
        return 'Gmail joined, but the backup is not complete yet. Do NOT uninstall - send this message to Claude.';
      }
    } catch (e) {
      return 'Gmail joined, but the backup could not be checked ($e). Do NOT uninstall yet - send this message to Claude.';
    }
    return '';
  }

  /// Remember on the account that this login is the app owner (ID 143).
  static Future<void> markOwner() async {
    final u = auth.currentUser;
    if (u == null) return;
    try {
      await db.collection('users').doc(u.uid).set({'owner': true}, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Load my profile from the cloud, or make a new one with a fresh ID.
  /// Returns false when the profile is new and has no name yet.
  static Timer? _walletT;
  static Map<String, dynamic>? _walletPending;
  static DateTime? _fullAt;
  static String _fullFor = '';
  static String? _thumbUp;

  /// every save also goes up to MY account (a few seconds later, once): users/<uid>.wallet
  static void hookWallet() {
    Me.onSaved = (st) {
      final u = ready ? auth.currentUser : null;
      if (u == null || Me.authUid != u.uid) return; // never write one account's things onto another
      _walletPending = st;
      _walletT?.cancel();
      _walletT = Timer(const Duration(seconds: 4), flushWallet);
    };
  }

  /// the levels on my account: the higher ones count (another phone may have grown them)
  static Future<void> takeLevels(Map<String, dynamic>? acc) async {
    if (acc == null || LvKeep.uid.isEmpty || LvKeep.uid != Me.authUid) return;
    final a = LvKeep.take(acc['lvTop']), b = LvKeep.takeWallet(acc['wallet']);
    if (a || b) await LvKeep.store(await SharedPreferences.getInstance());
  }

  /// the owner's Save button for a setting of his own ID: null = it is on the account, not only on this phone
  static Future<String?> saveMe() async {
    await Me.save();
    final u = ready ? auth.currentUser : null;
    if (u == null || Me.authUid != u.uid) return 'this phone is not logged in to your ID.';
    _walletUp = false;
    try {
      await flushWallet().timeout(const Duration(seconds: 15));
    } catch (_) {}
    return _walletUp ? null : 'only this phone has it. Check the internet and press Save again.';
  }

  static bool _walletUp = false; // the last save reached the account

  static List<Object> walletFields(Map<String, dynamic> w, bool lv) =>
      [for (final k in w.keys) FieldPath(['wallet', k]), if (lv) for (final k in LvKeep.map.keys) FieldPath(['lvTop', k]), 'walletAt'];

  static Future<void> flushWallet() async {
    _walletT?.cancel();
    final st = _walletPending;
    final u = ready ? auth.currentUser : null;
    if (st == null || u == null || Me.authUid != u.uid) return;
    _walletPending = null;
    try {
      // never put an older / emptier copy over a richer one from another phone. The whole account (with the DP inside) is
      // read for this at most once in 10 minutes; between, a tiny mark says how far the account is (owner 25 Dec: data)
      final mark = db.collection('wmark').doc(u.uid);
      final sent = (st['sent'] as num?) ?? 0;
      if (_fullAt == null || _fullFor != u.uid || DateTime.now().difference(_fullAt!).inMinutes >= 10) {
        final acc = (await db.collection('users').doc(u.uid).get()).data();
        if (Me.authUid != u.uid) return;
        final cur = acc?['wallet'];
        await takeLevels(acc);
        if (cur is Map && ((cur['sent'] as num?) ?? 0) > sent) {
          // this phone's things are the older ones and stay here, but its levels count
          if (LvKeep.uid == u.uid) await db.collection('users').doc(u.uid).set({'lvTop': LvKeep.map}, SetOptions(merge: true));
          return;
        }
        _thumbUp = cur is Map ? (cur['thumb'] ?? '').toString() : null;
        _fullAt = DateTime.now();
        _fullFor = u.uid;
      } else {
        final m = (await mark.get()).data();
        if (((m?['sent'] as num?) ?? 0) > sent) return;
      }
      // the DP goes up only when it is a new one (it was sent again with every coin)
      final th = (st['thumb'] ?? '').toString();
      final w = Map<String, dynamic>.of(st);
      if (th == _thumbUp) w.remove('thumb');
      // every field of the wallet as a whole (owner 2 Jan): a plain merge also merged the maps in it, so a CP that was ended or
      // a switch that was taken back stayed on the account and came back with the next login. 'thumb' stays when it is not sent
      final lv = LvKeep.uid == u.uid;
      await db.collection('users').doc(u.uid).set({'wallet': w, if (lv) 'lvTop': LvKeep.map, 'walletAt': FieldValue.serverTimestamp()}, SetOptions(mergeFields: walletFields(w, lv)));
      _thumbUp = th;
      _walletUp = true;
      mark.set({'sent': sent}).catchError((_) {});
    } catch (_) {}
  }

  /// true when this old ID still has to make its profile again (see loadOrCreate)
  static bool needProfile = false;

  /// the profile page was filled: save it on the account, never ask again
  static Future<void> profileDone() async {
    needProfile = false;
    final u = user;
    if (u == null) return;
    try {
      await db.collection('users').doc(u.uid).update({'name': Me.name, 'gender': Me.gender, 'country': Me.country,
        'birthday': Me.birthday, 'profileDone': true}).timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  /// the login saved on this phone was ended on the server (ID reset / removed): the server refuses everything,
  /// so no rooms show. true = it was ended and is cleared now, the person logs in again with the same Gmail.
  static Future<bool> dropDeadLogin() async {
    final u = user;
    if (u == null) return false;
    try {
      await u.reload().timeout(const Duration(seconds: 8));
      return false;
    } on FirebaseAuthException catch (e) {
      if (!const {'user-not-found', 'user-token-expired', 'invalid-user-token', 'user-disabled'}.contains(e.code)) return false;
      await logoutFully();
      return true;
    } catch (_) {
      return false; // no internet: keep the login
    }
  }

  static Future<bool> loadOrCreate({String name = '', bool fresh = false}) async {
    final u = auth.currentUser!;
    hookWallet();
    final ref = db.collection('users').doc(u.uid);
    // ask the SERVER (not the phone's cache): a slow / cached answer must never look like "no account"
    // and make a NEW ID for someone who already has one
    DocumentSnapshot<Map<String, dynamic>>? snap;
    // fresh = we just checked a moment ago that this Gmail has no ID yet: go straight to making it
    for (var i = 0; i < 3 && snap == null && !fresh; i++) {
      try {
        snap = await ref.get(i < 2 ? const GetOptions(source: Source.server) : const GetOptions()).timeout(const Duration(seconds: 8));
      } catch (_) {
        await Future.delayed(const Duration(seconds: 1));
      }
    }
    if (snap == null && !fresh) throw Exception('No internet - could not load your ID. Please try again.');
    if (snap != null && snap.exists) {
      final d = snap.data() ?? {};
      // this phone was holding ANOTHER account's things (gold, VIP, items): clear them and bring THIS
      // account's own from the cloud. Same account (or a phone from before this change): keep as it is.
      final w = d['wallet'];
      if (Me.authUid != u.uid) {
        if (Me.authUid.isNotEmpty) await Me.reset();
        // an old copy that cannot be read must never stop the login
        try {
          if (w is Map) await Me.restore(Map<String, dynamic>.from(w));
        } catch (_) {}
        Me.authUid = u.uid;
      } else if (w is Map) {
        // same account on another phone too: take the cloud copy when it is newer and not poorer
        // (gold sent only grows, so a copy with less sent is an old / empty one)
        final cs = ((w['sent'] as num?) ?? 0).toInt();
        final ct = ((w['savedAt'] as num?) ?? 0).toInt();
        try {
          if (ct > Me.savedAt && cs >= Me.sent) await Me.restore(Map<String, dynamic>.from(w));
        } catch (_) {}
      }
      LvKeep.use(await SharedPreferences.getInstance(), u.uid);
      await takeLevels(d);
      Me.name = (d['name'] ?? Me.name).toString();
      var sid = (d['shortId'] ?? '').toString();
      if (sid.isEmpty && d['owner'] != true) {
        // this Gmail had an ID before the reset: its record is still there but without a number, so it never got
        // an ID again (owner 23 Dec). Its own old number if it still has one, else a new one.
        try {
          final had = await db.collection('ids').where('uid', isEqualTo: u.uid).limit(5).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
          final own = [for (final x in had.docs) if (x.data()['sp'] != true) x.id]; // not a bought special ID
          if (own.isNotEmpty) sid = own.first;
        } catch (_) {}
        if (sid.isEmpty) sid = await _claimId(u.uid);
        try {
          await ref.set({'shortId': sid, if (d['createdAt'] == null) 'createdAt': FieldValue.serverTimestamp()}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
        } on TimeoutException {
          // still queued on the phone: it reaches the server by itself
        }
      }
      if (sid.isNotEmpty) Me.uid = sid;
      Me.bio = (d['bio'] ?? Me.bio).toString();
      if ((d['oname'] ?? '').toString().isNotEmpty) Me.ownerName = d['oname'].toString();
      if ((d['nf'] ?? '').toString().isNotEmpty) Me.nameFont = d['nf'].toString().split('|').first;
      Me.gender = (d['gender'] ?? Me.gender).toString();
      Me.country = (d['country'] ?? Me.country).toString();
      Me.birthday = (d['birthday'] ?? Me.birthday).toString();
      // the owner stays the owner on every phone / reinstall (saved on the account, not only on the phone)
      if (d['owner'] == true) Me.prettyId = '143';
      // owner 20 Dec: every old ID (not the owner) makes its profile again once; all its things stay
      needProfile = d['profileDone'] != true && d['owner'] != true && Me.prettyId != '143';
      await Me.save();
      unawaited(startCoins(isNew: false));
      return true;
    }
    if (name.trim().length < 2) return false;
    // a NEW account starts new: nothing from the account that was on this phone before (no VIP, gold, name)
    await Me.reset();
    await LvKeep.forget(u.uid);
    Me.authUid = u.uid;
    // this account already took a number before (profile write failed half way)? use THAT one, never a second ID
    String? id;
    try {
      final had = await db.collection('ids').where('uid', isEqualTo: u.uid).limit(5).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
      final own = [for (final x in had.docs) if (x.data()['sp'] != true) x.id]; // not a bought special ID
      if (own.isNotEmpty) id = own.first;
    } catch (_) {}
    id ??= await _claimId(u.uid);
    // the number is already ours; the profile write is kept by the phone and sent when the internet
    // allows - so a slow answer never stops the login (it used to spin and then fail)
    try {
      await ref.set({
        'name': name.trim(),
        'shortId': id,
        'phone': u.phoneNumber ?? '',
        'profileDone': true,
        'createdAt': FieldValue.serverTimestamp(),
      }).timeout(const Duration(seconds: 12));
    } on TimeoutException {
      // still queued on the phone: it reaches the server by itself
    }
    Me.name = name.trim();
    Me.uid = id;
    await startCoins(isNew: true);
    await Me.save();
    return true;
  }

  /// first coins (owner 27 Dec): 10,000, only once for one phone - not again for a second ID, after deleting the ID or
  /// logging in again. startgift/<phone>: the account that took them. An ID from before marks its phone as used.
  static const kStartCoins = 10000;
  static Future<void> startCoins({required bool isNew}) async {
    final u = user;
    if (u == null) return;
    final wait = Me.opts['startWait'] == true;
    if (!isNew && !wait && Me.opts['startSeen'] == true) return;
    try {
      final dev = await Guard.phoneId();
      if (dev.isEmpty) throw 'no phone id';
      final ref = db.collection('startgift').doc(dev.replaceAll('/', '_'));
      final give = await db.runTransaction<bool>((t) async {
        final d = await t.get(ref);
        // our own first try reached the server but its answer did not reach us: these coins are still ours
        if (d.exists) return wait && !isNew && d.data()?['uid'] == u.uid && d.data()?['old'] != true;
        t.set(ref, {'uid': u.uid, 'id': Me.uid, 'old': !isNew && !wait, 'at': FieldValue.serverTimestamp()});
        return isNew || wait;
      }).timeout(const Duration(seconds: 10));
      if (user?.uid != u.uid) return; // another ID logged in meanwhile
      Me.opts['startSeen'] = true;
      Me.opts['startWait'] = false;
      if (give) {
        Me.gold += kStartCoins;
        Ledger.log('Reward', 'First coins of a new phone', coins: kStartCoins);
      }
    } catch (_) {
      if (user?.uid != u.uid) return;
      if (isNew) Me.opts['startWait'] = true; // no answer: asked again at the next login / start
    }
    if (!isNew) await Me.save();
  }

  /// Takes a free 6-digit number. The rules let each number be taken only once.
  static Future<String> _claimId(String authUid) async {
    final r = Random.secure();
    Object? last;
    for (var i = 0; i < 15; i++) {
      final id = (100000 + r.nextInt(900000)).toString();
      try {
        // never wait for ever (slow internet kept the login spinning)
        await db.collection('ids').doc(id).set({'uid': authUid}).timeout(const Duration(seconds: 12));
        return id;
      } catch (e) {
        last = e;
        final t = '$e';
        // the server said no for every number (daily free limit used up / no internet): stop and say so
        if (t.contains('resource-exhausted') || t.contains('RESOURCE_EXHAUSTED') || t.contains('quota')) {
          throw Exception('Server is busy right now (daily limit). Please try again in a little while.');
        }
        if (e is TimeoutException || t.contains('unavailable')) {
          throw Exception('Internet is slow - please try again.');
        }
        // taken, try another number
      }
    }
    throw Exception('Could not get an ID. Check internet and try again. ($last)');
  }

  static Future<void> saveProfile() async {
    final u = user;
    if (u == null) return;
    try {
      await db.collection('users').doc(u.uid).update({'name': Me.name, 'nf': Me.nameFontPub, if (Me.isOwner) 'oname': Me.ownerName, 'bio': Me.bio, 'gender': Me.gender, 'country': Me.country, 'birthday': Me.birthday});
    } catch (_) {}
  }

  static Future<void> signOut() async {
    await _sendWaiting();
    await flushWallet().timeout(const Duration(seconds: 4), onTimeout: () {}).catchError((_) {}); // my things are safe first
    try {
      // Google forgets the account on this phone: next login asks which Gmail again
      final gs = GoogleSignIn();
      await gs.signOut().timeout(const Duration(seconds: 4));
    } catch (_) {}
    if (ready) await auth.signOut();
  }

  /// Log out at once: nothing of this ID stays on the phone. delete = the account itself is removed too.
  static Future<void> logoutFully({bool delete = false}) async {
    final u = ready ? auth.currentUser : null;
    await _sendWaiting();
    if (delete && u != null) {
      final sid = Me.uid;
      _walletPending = null; // nothing of it is saved again
      await Names.free(Me.name); // the name is open for others again
      try {
        await db.collection('users').doc(u.uid).delete().timeout(const Duration(seconds: 8));
      } catch (_) {}
      try {
        if (sid.isNotEmpty) await db.collection('pub').doc(sid).delete().timeout(const Duration(seconds: 5));
      } catch (_) {}
      try {
        if (sid.isNotEmpty) await db.collection('ids').doc(sid).delete().timeout(const Duration(seconds: 5));
      } catch (_) {}
      try {
        await u.delete().timeout(const Duration(seconds: 8)); // the login itself
      } catch (_) {}
    } else {
      await flushWallet().timeout(const Duration(seconds: 4), onTimeout: () {}).catchError((_) {});
    }
    _walletPending = null;
    _walletT?.cancel();
    Me.onSaved = null;
    try {
      final gs = GoogleSignIn();
      await gs.signOut().timeout(const Duration(seconds: 4));
    } catch (_) {}
    try {
      if (ready) await auth.signOut();
    } catch (_) {}
    await Me.reset(); // nothing of this ID stays on the phone
    if (delete && u != null) await LvKeep.forget(u.uid);
  }
}


/// Firestore with each app's own collections (subcollections stay the same inside).
class AppDb {
  const AppDb();
  /// which app's data: '' = Second, 'v_' = Mehfil (the Control app switches it)
  static String prefix = kVibe ? 'v_' : '';
  CollectionReference<Map<String, dynamic>> collection(String name) =>
      FirebaseFirestore.instance.collection('$prefix$name');
  Future<T> runTransaction<T>(TransactionHandler<T> h) => FirebaseFirestore.instance.runTransaction(h);
  WriteBatch batch() => FirebaseFirestore.instance.batch();
}
