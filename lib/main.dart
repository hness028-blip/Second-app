// Second - live video, audio rooms, gifts.  Stage 1: look + screens (demo data).
import 'words.dart';
import 'launchhue.dart';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;
import 'roomhub.dart';
import 'roomhome.dart';
import 'dart:async';
import 'dm.dart' show InboxPage, PmPopup;
import 'search.dart';
import 'follow.dart' show Follow;

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'flavor.dart';
import 'errlog.dart';
import 'ownerplus.dart' show AppCfg;
import 'updater.dart';
import 'worldgift.dart';
import 'playbill.dart' show PlayBill;
import 'guard.dart';
import 'roomplus.dart' show navKey, MiniBubble, MiniRoom;
import 'wheelgames.dart' show MiniWheelBubble;
import 'sheetfx.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/services.dart';
import 'cloud.dart';
import 'salarypanel.dart' show SalaryCut;
import 'editprofile.dart' as ep show kCountries;
import 'fx.dart';
import 'liveroom.dart';
import 'livefx.dart';
import 'me.dart';
import 'owner.dart' show refreshMyRole, Owner, OwnerPage;
import 'pk.dart';
import 'social.dart';
import 'rtc.dart';
import 'ownername.dart';
import 'bdreward.dart' show BdReward;
import 'salarypanel.dart' show SalaryData;
import 'room.dart';
import 'state.dart';
import 'gamecenter.dart' show GameCenterTab;
import 'ludo/home.dart' show LudoHome;
import 'ludo/pack.dart' show PackScope;
import 'ludo/login.dart' show LudoLogin, LudoSplash;
import 'vibe.dart';
import 'ui.dart';
import 'broadcast.dart' show BroadcastBanner;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light));
  // keep memory low on small phones: many moving pictures (frames, themes, gifts) filled the memory
  // and Android closed the app. Cap the picture memory; old pictures are dropped automatically.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 70 << 20; // 70 MB
  PaintingBinding.instance.imageCache.maximumSize = 500;
  // a broken piece of a screen never turns the whole screen grey / closes the app
  ErrorWidget.builder = (d) => const SizedBox.shrink();
  FlutterError.onError = (d) {
    if (kLudo && '${d.library}'.contains('image')) return; // a gift picture that is still on its way (lib/ludo/pack.dart)
    FlutterError.presentError(d);
    ErrLog.add('crash ${d.library ?? ''}', d.exceptionAsString()); // shows in Control > System check
  };
  PlatformDispatcher.instance.onError = (e, st) {
    ErrLog.add('crash background', '$e');
    return true; // background errors are caught, the app keeps running
  };
  Rtc.watchApp();
  runApp(const PackScope(child: SecondApp()));
}

class SecondApp extends StatelessWidget {
  const SecondApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: Skin.now,
      builder: (_, __, ___) => MaterialApp(
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Skin.s.bg,
          colorScheme: ColorScheme.dark(primary: Skin.s.accent, secondary: kPink, surface: Skin.s.card),
          useMaterial3: true,
          // opening / closing pages and rooms: Second zooms, Mehfil slides in from the side and fades
          pageTransitionsTheme: PageTransitionsTheme(builders: {
            TargetPlatform.android: kVibe ? const CupertinoPageTransitionsBuilder() : const ZoomPageTransitionsBuilder(),
            TargetPlatform.iOS: kVibe ? const CupertinoPageTransitionsBuilder() : const ZoomPageTransitionsBuilder(),
          }),
        ),
        navigatorKey: navKey,
        builder: (c, child) => MediaQuery(
              // smaller, real-app text size everywhere (not big and fake looking)
              // accessibleNavigation off: with an assistant / accessibility app on the phone, Flutter keeps
              // every small message (like '+140K gold') on screen for ever; now they go away by themselves
              data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.12), accessibleNavigation: false),
              child: Stack(children: [
                child ?? const SizedBox.shrink(),
                const MiniBubble(),
                MiniWheelBubble(() => navKey.currentState?.overlay?.context), // a minimized coin game
                const BroadcastBanner(),
                // new private message box on every screen (home, Me, rooms ...), tap = open that chat
                const Positioned(left: 10, bottom: 90, child: Material(type: MaterialType.transparency, child: PmPopup())),
              ]),
            ),
        home: const SplashPage(),
      ),
    );
  }
}

// ------------------------------------------------------------------ splash + login
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 2000), _next);
  }

  Future<void> _next() async {
    await Me.load();
    // people who set a picture before: make the small shared copy once
    if (Me.thumb.isEmpty && Me.photo.isNotEmpty) {
      try {
        final f = File(Me.photo);
        if (f.existsSync()) {
          Me.thumb = await makeThumb(await f.readAsBytes());
          await Me.save();
        }
      } catch (_) {}
    }
    if (!kVibe && !kLudo) Timer.periodic(const Duration(minutes: 10), (_) => SalaryCut.run()); // also when the app is open on Sunday at 12
    if (!kVibe && !kLudo) Timer(const Duration(seconds: 25), SalaryCut.run); // diamonds of a paid salary go off by themselves
    Timer(const Duration(seconds: 12), freshenGifDp); // old grainy moving DP -> clear one
    // the owner (logged in once with the owner password): ID 143 + OWNER / CEO / Official, always
    await Owner.load();
    if (Owner.pass.isNotEmpty && Me.prettyId != '143') {
      Me.prettyId = '143';
      await Me.save();
    }
    await Skin.load();
    await Cloud.init();
    // owner 20 Dec: everyone except the owner logs in again ONE time with their own Gmail
    // (their gold / VIP / level are saved to their account first and come back after login)
    try {
      final sp = await SharedPreferences.getInstance();
      if (!kVibe && !kLudo && sp.getBool('relogin_20dec') != true) { // Second only: Mehfil had no reset
        await sp.setBool('relogin_20dec', true);
        final owner = Owner.pass.isNotEmpty || Me.prettyId == '143';
        if (!owner && Cloud.user != null) await Cloud.logoutFully().timeout(const Duration(seconds: 15));
      }
    } catch (_) {}
    var ok = false;
    // no ID without Google / phone login (owner phone with owner password is allowed)
    final ownerPhone = Owner.pass.isNotEmpty || Me.prettyId == '143';
    if (Cloud.user != null && !ownerPhone) await Cloud.dropDeadLogin().catchError((_) => false);
    if (Cloud.user != null && (Cloud.realAccount || Owner.pass.isNotEmpty)) {
      try {
        ok = await Cloud.loadOrCreate();
      } catch (_) {
        ok = Me.name.isNotEmpty; // no internet: use what is saved on the phone
      }
    }
    // AFFI Ludo: a guest who came in while the server was full gets his ID now
    if (kLudo && Me.name.isNotEmpty && Me.uid.isEmpty) {
      try {
        if (Cloud.user == null) await Cloud.auth.signInAnonymously().timeout(const Duration(seconds: 8));
        await ludoMakeId(Me.name, secs: 15);
      } catch (_) {}
      ok = true;
    }
    unawaited(refreshMyRole().then((_) => kVibe || kLudo || !ok ? null : SalaryData.syncTeam()));
    if (ok) unawaited(Names.keep()); // my name belongs to me in the whole app
    if (ok && !kLudo) unawaited(BdReward.touch().catchError((_) => <String, dynamic>{})); // the month a BD started
    if (!mounted) return;
    if (ok && Cloud.needProfile && Owner.pass.isEmpty) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RedoProfilePage()));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => ok ? const HomePage() : const LoginPage()));
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kLudo) return LudoSplash(a);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
            gradient: RadialGradient(colors: [Color(0xFF2B1D45), kBg], radius: 1.0)),
        child: Center(
          child: ScaleTransition(
            scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.live_tv_rounded, size: 90, color: kGold),
              const SizedBox(height: 14),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: FittedBox(fit: BoxFit.scaleDown, child: GoldText(kAppName.toUpperCase(), size: 40))),
              const SizedBox(height: 6),
              const Text('Live  -  Rooms  -  Gifts', style: TextStyle(color: kSub, letterSpacing: 2)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// AFFI Ludo: a new ID; the owner (his password was right on this phone) stays ID 143 with his name
Future<void> ludoMakeId(String name, {int secs = 45}) async {
  final key = Owner.pass, coins = Map<String, dynamic>.of(Me.lg);
  try {
    await Cloud.loadOrCreate(name: name, fresh: true).timeout(Duration(seconds: secs));
  } finally {
    // a failed try must not empty the phone
    if (Me.name.isEmpty) Me.name = name;
    if (Me.lg.isEmpty) Me.lg = coins;
    if (key.isNotEmpty) {
      await Owner.setPass(key);
      Me.prettyId = '143';
    }
    if (Me.uid.isEmpty) Me.authUid = '';
    await Me.save();
  }
  if (key.isNotEmpty) await Cloud.markOwner();
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final ctl = TextEditingController(text: Me.name);
  bool busy = false;

  void _say(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  String? _checkName() {
    final n = ctl.text.trim();
    if (n.length < 2) return 'Please write your name';
    if (n.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '').contains('shutup')) return 'This name is reserved';
    return null;
  }

  void _goHome() =>
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));

  /// Sign in with a Google account (one ID that comes back on any phone).
  Future<void> _google({bool guest = false}) async {
    if (!Cloud.ready) return _say('No connection to server. Check internet and open the app again.');
    setState(() => busy = true);
    try {
      if (guest) {
        if (Cloud.auth.currentUser == null) await Cloud.auth.signInAnonymously().timeout(const Duration(seconds: 25));
      } else {
      // native Google account picker (the browser way failed with "missing initial state")
      final gs = GoogleSignIn(
          scopes: const ['email'],
          serverClientId: '101628795280-c3n07mvhajpsn6la7e73sijurqngk50p.apps.googleusercontent.com');
      await gs.signOut().catchError((_) => null); // always let them pick the account
      final acc = await gs.signIn();
      if (acc == null) {
        if (mounted) setState(() => busy = false);
        return; // they closed the picker
      }
      // every step has a time limit: the button must never spin for ever
      final ga = await acc.authentication.timeout(const Duration(seconds: 20));
      await Cloud.signInWith(GoogleAuthProvider.credential(idToken: ga.idToken, accessToken: ga.accessToken))
          .timeout(const Duration(seconds: 25));
      }
      final g = Cloud.auth.currentUser;
      bool has;
      try {
        has = await Cloud.loadOrCreate(name: '').timeout(const Duration(seconds: 35));
      } catch (_) {
        if (!guest) rethrow;
        has = false; // server full / no internet: a guest plays anyway, the ID comes later
      }
      if (!has) {
        // the owner's own Google account may use the name ShutUp; everyone else gets
        // their typed name, else their Google name, else the start of their email
        final owner = (g?.email ?? '').toLowerCase() == 'hness028@gmail.com' || (kLudo && Owner.pass.isNotEmpty);
        bool reserved(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '').contains('shutup');
        final cands = [ctl.text.trim(), (g?.displayName ?? '').trim(), 'User']; // never the Gmail address (owner 21 Dec: users must not see their Gmail)
        var nm = cands.firstWhere((x) => x.length >= 2 && (owner || !reserved(x)), orElse: () => 'User');
        if (nm.length > 20) nm = nm.substring(0, 20);
        // a NEW ID: ask their name, gender, country and birthday first (Gmail name is only the suggestion)
        if (!mounted) return;
        setState(() => busy = false);
        final info = await Navigator.of(context).push<Map<String, String>>(MaterialPageRoute(
            builder: (_) => NewProfilePage(suggest: nm, owner: owner)));
        if (info == null) {
          // they went back: no ID is made, the Gmail is logged out again
          await Cloud.signOut().catchError((_) {});
          return;
        }
        if (mounted) setState(() => busy = true);
        // make the ID: tries again by itself (up to 3 times) so a slow moment never sends them back to the start
        Object? err;
        for (var t = 0; t < 3; t++) {
          try {
            kLudo ? await ludoMakeId(info['name']!) : await Cloud.loadOrCreate(name: info['name']!, fresh: true).timeout(const Duration(seconds: 45));
            err = null;
            break;
          } catch (e) {
            err = e;
            if ('$e'.contains('daily limit')) break; // server full for now: no use trying again at once
            await Future.delayed(const Duration(seconds: 2));
          }
        }
        if (err != null && kLudo && guest) {
          // no ID yet: into the game with the name; the next start asks the server again
          Me.name = info['name']!;
          if (Owner.pass.isNotEmpty) Me.prettyId = '143';
          _say('The server is full right now. Offline games work; online play and your ID come when it is free again.');
        } else if (err != null) {
          throw err;
        }
        Me.gender = info['gender'] ?? '';
        Me.country = info['country'] ?? '';
        Me.birthday = info['birthday'] ?? '';
        await Me.save();
        unawaited(Cloud.saveProfile());
      } else if (Cloud.needProfile && Owner.pass.isEmpty && (g?.email ?? '').toLowerCase() != 'hness028@gmail.com') {
        if (mounted) {
          Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const RedoProfilePage()));
          return;
        }
      }
      if (mounted) _goHome();
    } catch (e) {
      final t = '$e';
      _say(kLudo && !guest && t.contains('ApiException: 10')
          ? 'Google login is not switched on for this app yet - please play as guest.'
          : t.contains('operation-not-allowed') || t.contains('OPERATION_NOT_ALLOWED')
          ? 'Google sign-in is not switched on yet.'
          : t.contains('TimeoutException')
              ? 'Internet is slow - Google login took too long. Please tap Google again.'
              : t.startsWith('Exception: ')
                  ? t.substring(11) // our own clear message (server busy / slow internet)
                  : 'Google sign-in failed: $t');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _phone() async {
    final bad = _checkName();
    if (bad != null) return _say('$bad (needed for a new account)');
    if (!Cloud.ready) return _say('No connection to server. Check internet and open the app again.');
    final done = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => PhoneLoginPage(name: ctl.text.trim())));
    if (done == true && mounted) _goHome();
  }

  @override
  Widget build(BuildContext context) {
    if (kLudo) return LudoLogin(busy: busy, google: _google, guest: () => _google(guest: true), owner: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerPage())));
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                colors: [Color(0xFF2B1D45), kBg], begin: Alignment.topCenter, end: Alignment.bottomCenter)),
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: SafeArea(
          child: Column(children: [
            const Spacer(),
            const Icon(Icons.live_tv_rounded, size: 70, color: kGold),
            const SizedBox(height: 10),
            FittedBox(fit: BoxFit.scaleDown, child: GoldText(kAppName.toUpperCase(), size: 34)),
            const SizedBox(height: 40),
            TextField(
              controller: ctl,
              style: const TextStyle(color: kText, fontSize: 17),
              decoration: InputDecoration(
                hintText: 'Your name',
                hintStyle: const TextStyle(color: kSub),
                filled: true,
                fillColor: kCard2,
                prefixIcon: const Icon(Icons.person, color: kGold),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            if (busy) const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: kGold)),
            const Text('Login with your Gmail to get your ID',
                textAlign: TextAlign.center, style: TextStyle(color: kSub, fontSize: 13)),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: busy ? null : _google,
              icon: const Text('G', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF4285F4))),
              label: const Text('Continue with Google', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w800)),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30))),
            ),
            // phone (SMS) login is off: Firebase SMS needs the paid plan (owner 20 Dec). Gmail only.
            const Spacer(),
            const Text('18+ only. By entering you accept the Terms and Privacy Policy.',
                textAlign: TextAlign.center, style: TextStyle(color: kSub, fontSize: 11)),
            const SizedBox(height: 16),
          ]),
        ),
      ),
    );
  }
}

class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key, required this.name});
  final String name;
  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage> {
  final phone = TextEditingController();
  String cc = '+92'; // country code picked from the list (every country works)
  static const countries = [
    ['🇵🇰 Pakistan', '+92'], ['🇮🇳 India', '+91'], ['🇨🇦 Canada', '+1'], ['🇺🇸 USA', '+1'], ['🇬🇧 UK', '+44'],
    ['🇦🇪 UAE', '+971'], ['🇸🇦 Saudi Arabia', '+966'], ['🇶🇦 Qatar', '+974'], ['🇴🇲 Oman', '+968'], ['🇰🇼 Kuwait', '+965'],
    ['🇧🇭 Bahrain', '+973'], ['🇧🇩 Bangladesh', '+880'], ['🇦🇫 Afghanistan', '+93'], ['🇳🇵 Nepal', '+977'], ['🇱🇰 Sri Lanka', '+94'],
    ['🇮🇷 Iran', '+98'], ['🇮🇶 Iraq', '+964'], ['🇹🇷 Turkey', '+90'], ['🇪🇬 Egypt', '+20'], ['🇲🇾 Malaysia', '+60'],
    ['🇮🇩 Indonesia', '+62'], ['🇵🇭 Philippines', '+63'], ['🇨🇳 China', '+86'], ['🇯🇵 Japan', '+81'], ['🇰🇷 South Korea', '+82'],
    ['🇦🇺 Australia', '+61'], ['🇳🇿 New Zealand', '+64'], ['🇩🇪 Germany', '+49'], ['🇫🇷 France', '+33'], ['🇮🇹 Italy', '+39'],
    ['🇪🇸 Spain', '+34'], ['🇳🇱 Netherlands', '+31'], ['🇧🇪 Belgium', '+32'], ['🇸🇪 Sweden', '+46'], ['🇳🇴 Norway', '+47'],
    ['🇩🇰 Denmark', '+45'], ['🇨🇭 Switzerland', '+41'], ['🇦🇹 Austria', '+43'], ['🇬🇷 Greece', '+30'], ['🇵🇹 Portugal', '+351'],
    ['🇮🇪 Ireland', '+353'], ['🇵🇱 Poland', '+48'], ['🇷🇺 Russia', '+7'], ['🇺🇦 Ukraine', '+380'], ['🇿🇦 South Africa', '+27'],
    ['🇳🇬 Nigeria', '+234'], ['🇰🇪 Kenya', '+254'], ['🇲🇦 Morocco', '+212'], ['🇩🇿 Algeria', '+213'], ['🇹🇳 Tunisia', '+216'],
    ['🇯🇴 Jordan', '+962'], ['🇱🇧 Lebanon', '+961'], ['🇸🇾 Syria', '+963'], ['🇾🇪 Yemen', '+967'], ['🇧🇷 Brazil', '+55'],
    ['🇲🇽 Mexico', '+52'], ['🇦🇷 Argentina', '+54'], ['🇸🇬 Singapore', '+65'], ['🇹🇭 Thailand', '+66'], ['🇻🇳 Vietnam', '+84'],
    ['🇺🇿 Uzbekistan', '+998'], ['🇰🇿 Kazakhstan', '+7'], ['🇦🇿 Azerbaijan', '+994'], ['🇲🇻 Maldives', '+960'], ['🇭🇰 Hong Kong', '+852'],
  ];
  final code = TextEditingController();
  String? verId;
  int? resendToken;
  bool busy = false;
  String msg = '';

  Future<void> _finish(PhoneAuthCredential cred) async {
    setState(() {
      busy = true;
      msg = 'Logging in...';
    });
    try {
      await Cloud.signInWith(cred);
      await Cloud.loadOrCreate(name: widget.name);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          msg = 'Login failed: $e';
        });
      }
    }
  }

  Future<void> _send() async {
    // the number as typed: with its own +code, or local (leading 0 dropped) after the picked country code
    var raw = phone.text.replaceAll(RegExp(r'[\s\-()]'), '').trim();
    if (raw.startsWith('00')) raw = '+${raw.substring(2)}';
    final p = raw.startsWith('+') ? raw : '$cc${raw.replaceFirst(RegExp(r'^0+'), '')}';
    if (!RegExp(r'^\+[0-9]{8,15}$').hasMatch(p)) {
      setState(() => msg = 'Pick your country and write your number, like 3001234567');
      return;
    }
    setState(() {
      busy = true;
      msg = 'Sending code...';
    });
    await Cloud.auth.verifyPhoneNumber(
      phoneNumber: p,
      forceResendingToken: resendToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (cred) => _finish(cred),
      verificationFailed: (e) {
        if (mounted) {
          setState(() {
            busy = false;
            msg = 'Could not send code: ${e.message ?? e.code}';
          });
        }
      },
      codeSent: (id, token) {
        if (mounted) {
          setState(() {
            verId = id;
            resendToken = token;
            busy = false;
            msg = 'Code sent by SMS. Write it below.';
          });
        }
      },
      codeAutoRetrievalTimeout: (id) => verId = id,
    );
  }

  void _check() {
    final c = code.text.trim();
    if (verId == null || c.length < 6) {
      setState(() => msg = 'Write the 6-digit code');
      return;
    }
    _finish(PhoneAuthProvider.credential(verificationId: verId!, smsCode: c));
  }

  InputDecoration _box(String hint, IconData icon) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: kSub),
        filled: true,
        fillColor: kCard2,
        prefixIcon: Icon(icon, color: kGold),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Phone login')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Your account stays safe on this number, even on a new phone.',
              style: TextStyle(color: kSub)),
          const SizedBox(height: 20),
          // country (every country) + number
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(30)),
              child: DropdownButton<String>(
                value: countries.indexWhere((c) => c[1] == cc).toString(),
                underline: const SizedBox(),
                dropdownColor: kCard,
                menuMaxHeight: 420,
                items: [
                  for (var i = 0; i < countries.length; i++)
                    DropdownMenuItem(value: '$i', child: Text('${countries[i][0]}  ${countries[i][1]}', style: const TextStyle(color: kText))),
                ],
                selectedItemBuilder: (_) => [for (final c in countries) Center(child: Text(c[1], style: const TextStyle(color: kText, fontSize: 16)))],
                onChanged: (v) => setState(() => cc = countries[int.parse(v ?? '0')][1]),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: phone,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: kText, fontSize: 17),
                decoration: _box('3001234567', Icons.phone_android),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          if (!busy) GoldButton(verId == null ? 'Send code' : 'Send again', onTap: _send),
          if (verId != null) ...[
            const SizedBox(height: 20),
            TextField(
              controller: code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              style: const TextStyle(color: kText, fontSize: 20, letterSpacing: 6),
              decoration: _box('Code', Icons.lock_outline),
            ),
            if (!busy) GoldButton('Login', onTap: _check),
          ],
          if (busy) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: kGold))),
          const SizedBox(height: 14),
          Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: kText)),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ home + tabs
class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  DateTime _lastBack = DateTime(2000);

  @override
  void initState() {
    super.initState();
    Guard.start(); // blocked phone / ID check
    PlayBill.start(); // Play Store build: Google payments (finishes any paid but undelivered pack)
    if (!kLudo) Updater.start(); // 'Update available' when a newer build is out
    // just updated: open the room I was in before the update
    WidgetsBinding.instance.addPostFrameCallback((_) => Future.delayed(const Duration(milliseconds: 600), () => Updater.resume(
        (id) => navKey.currentState?.push(MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id))))));
    startPublishing(); // my newest VIP / SVIP / badges for everyone's cards
    // worldwide gift banners; tapping one opens that room
    WorldGifts.openRoom = (id) => navKey.currentState?.push(MaterialPageRoute(builder: (_) => LiveRoomPage(roomId: id)));
    WorldGifts.start();
  }

  @override
  Widget build(BuildContext context) {
    if (kLudo) return const LudoHome();
    final pages = [const RoomsHome(), const LiveTab(), GameCenterTab(on: tab == 2), const ChatTab(), const MeTab()];
    // Back goes one step at a time: from another tab back to Home first, then a second Back
    // (within 2 s) leaves the app - it never closes in one tap.
    return PopScope(
      canPop: false,
      onPopInvoked: (didPop) {
        if (didPop) return;
        if (tab != 0) {
          setState(() => tab = 0);
          return;
        }
        final now = DateTime.now();
        if (now.difference(_lastBack).inMilliseconds < 2000) {
          // hide the app, don't close it: opening it again comes straight back here
          const MethodChannel('second/keepalive').invokeMethod('toBack').catchError((_) {
            SystemNavigator.pop();
            return null;
          });
        } else {
          _lastBack = now;
          ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Press back again to leave'), duration: Duration(seconds: 2)));
        }
      },
      child: Scaffold(
      // Second: the page shows behind the curved top of the bar (no black strip above it)
      extendBody: !kVibe,
      backgroundColor: !kVibe && tab == 0 ? const Color(0xFFFFF4E8) : null,
      body: IndexedStack(index: tab, children: [
        // pages that are not on the screen stand still
        for (var i = 0; i < pages.length; i++) TickerMode(enabled: i == tab, child: pages[i]),
      ]),
      // premium bottom bar in each app's own colours (Second: night blue + gold, Mehfil: royal wine + champagne)
      // on Second's warm light Home the bar turns warm cream + orange so it matches the page
      bottomNavigationBar: !kVibe
          // Second: his orange palace bar art with his gold 3D icons
          ? SizedBox(
              // a little smaller than before (he liked the curve, wanted it slimmer)
              height: 64 + MediaQuery.of(context).padding.bottom,
              child: Stack(children: [
                Positioned.fill(child: launchTint(Image.asset('assets/home_bar.png', fit: BoxFit.fill, gaplessPlayback: true))),
                Positioned(left: 0, right: 0, bottom: MediaQuery.of(context).padding.bottom, height: 56, child: _navRow()),
              ]),
            )
          : _lightBar
          ? Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF6EA), Color(0xFFFFE6CC)]),
                border: const Border(top: BorderSide(color: Color(0x33E07A2E), width: 0.8)),
                boxShadow: const [BoxShadow(color: Color(0x22E07A2E), blurRadius: 12, offset: Offset(0, -2))],
              ),
              child: SafeArea(top: false, child: SizedBox(height: 62, child: _navRow())),
            )
          // Mehfil: a floating rounded bar
          : Container(
        margin: EdgeInsets.fromLTRB(14, 4, 14, 8 + MediaQuery.of(context).padding.bottom),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: kVibe ? const [Color(0xFF0E3A2D), Color(0xFF060E14)] : const [Color(0xFF16213F), Color(0xFF0A0F1F)],
          ),
          // the soft couple picture shows faintly through the bar (Mehfil tinted wine)
          image: DecorationImage(
            image: const AssetImage('assets/bg_couple_blue.jpg'),
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            opacity: 0.22,
            colorFilter: kVibe ? const ColorFilter.mode(Color(0xFF197A5F), BlendMode.color) : null,
          ),
          border: Border.all(color: kGold.withValues(alpha: 0.55), width: 0.8),
          boxShadow: [BoxShadow(color: kGold.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, -2))],
        ),
        child: SizedBox(height: 58, child: _navRow()),
      ),
    ));
  }

  bool get _lightBar => !kVibe && tab == 0;

  Widget _navRow() => Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              _nav(0, Icons.home_rounded, 'Home'),
              // Mehfil is a voice-chat app only (live video is Second's): no Live tab, no go-live button
              // and its places are its own: Home, Chat, Games, Me
              if (!kVibe) _nav(1, Icons.live_tv_rounded, 'Live'),
              if (!kVibe)
                // go-live button sits inside the bar (small), never floating over the page
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoLivePage())),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: goldGrad,
                        border: Border.all(color: Colors.white70, width: 1),
                        boxShadow: const [BoxShadow(color: Color(0x88F5C04A), blurRadius: 10)]),
                    child: const Icon(Icons.videocam_rounded, size: 20, color: Color(0xFF2A1A00)),
                  ),
                ),
              if (!kVibe) _nav(2, Icons.sports_esports_rounded, 'Games'),
              _nav(3, Icons.chat_bubble_rounded, 'Chat'),
              if (kVibe) _nav(2, Icons.sports_esports_rounded, 'Games'),
              _nav(4, Icons.person_rounded, 'Me'),
            ]);

  Widget _nav(int i, IconData ic, String label) {
    final on = tab == i;
    // the chosen tab sits in a glowing pill in the app's own colours
    final light = _lightBar;
    final pill = kVibe
        ? const [Color(0xFFF3D3A4), Color(0xFF86D9C2)]
        : (light ? const [Color(0xFFFF8A3D), Color(0xFFE0602A)] : const [Color(0xFFFFE08A), Color(0xFFE0A93A)]);
    final off = light ? const Color(0xFF9C7A5E) : kSub;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() => tab = i),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: kVibe ? 68 : 58, // Second has five places + the camera button
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: on && !kVibe
            // Second: soft golden glow behind the chosen icon (no dark box)
            ? const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Color(0x99FFE08A), Color(0x33FFB347), Color(0x00FF8A3D)]),
              )
            : on
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(colors: [pill[0].withValues(alpha: 0.22), pill[1].withValues(alpha: 0.10)]),
                border: Border.all(color: pill[0].withValues(alpha: 0.55), width: 0.8),
              )
            : null,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (!kVibe)
            // his gold icons: the chosen one bigger and bright, the others a bit smaller and softer
            Opacity(
              opacity: on ? 1 : 0.75,
              child: Image.asset('assets/${const {0: 'nav_home', 1: 'nav_live', 2: 'nav_games', 3: 'nav_msg', 4: 'nav_me'}[i] ?? 'nav_games'}.png',
                  width: on ? 30 : 25, height: on ? 30 : 25, gaplessPlayback: true),
            )
          else
          on
              ? ShaderMask(
                  shaderCallback: (r) => LinearGradient(colors: pill).createShader(r),
                  child: Icon(ic, color: Colors.white, size: 25),
                )
              : Icon(ic, color: off.withValues(alpha: 0.85), size: 23),
          const SizedBox(height: 1),
          Text(label, style: TextStyle(fontSize: 11, color: !kVibe ? (on ? Colors.white : Colors.white70) : (on ? pill[light ? 1 : 0] : off), fontWeight: on ? FontWeight.w900 : FontWeight.w600, shadows: kVibe ? null : const [Shadow(color: Colors.black54, blurRadius: 3)])),
        ]),
      ),
    );
  }
}

// demo people

class LiveTab extends StatefulWidget {
  const LiveTab({super.key});
  @override
  State<LiveTab> createState() => _LiveTabState();
}

class _LiveTabState extends State<LiveTab> {
  int sel = 0;
  final cats = const ['Popular', 'New', 'Nearby', 'PK'];
  Stream<QuerySnapshot<Map<String, dynamic>>>? _lives;
  Timer? _look;

  @override
  void initState() {
    super.initState();
    // look again every 30 s: a live whose phone went silent leaves the list by itself
    _look = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _look?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
          child: Row(children: [
            Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(fit: BoxFit.scaleDown, child: GoldText(kAppName.toUpperCase(), size: 24)))),
            IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage())), icon: const Icon(Icons.search, color: kText)),
            IconButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardPage())),
                icon: const Icon(Icons.emoji_events_rounded, color: kGold)),
          ]),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: cats.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(cats[i]),
              selected: sel == i,
              onSelected: (_) => setState(() => sel = i),
              selectedColor: kGold,
              labelStyle: TextStyle(color: sel == i ? Colors.black : kText, fontWeight: FontWeight.w700),
              backgroundColor: kCard2,
              showCheckmark: false,
              shape: const StadiumBorder(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: Cloud.user == null
                ? const Stream.empty()
                : (_lives ??= Cloud.db.collection('lives').orderBy('startedAt', descending: true).limit(30).snapshots()),
            builder: (_, snap) {
              final real = [...?snap.data?.docs].where((d) => liveFresh(d.data())).toList();
              if (real.isEmpty) {
                return const Center(child: Text('No one is live right now', style: TextStyle(color: kSub)));
              }
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.78),
                // only real lives (the made-up demo lives were removed before users come)
                itemCount: real.length,
                itemBuilder: (_, i) => RealLiveCard(data: real[i].data(), id: real[i].id),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class RealLiveCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final String id;
  const RealLiveCard({super.key, required this.data, this.id = ''});

  @override
  Widget build(BuildContext context) {
    final name = (data['name'] ?? 'Live').toString();
    final ch = (data['channel'] ?? '').toString();
    final mine = data['hostId'] == Cloud.user?.uid;
    return GestureDetector(
      onTap: () {
        if (mine || ch.isEmpty) return;
        Navigator.push(context, MaterialPageRoute(builder: (_) => LiveViewPage(host: name, channel: ch, liveId: id)));
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
              colors: [Color(0xFFE0457B), Color(0xFF3A1C71)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: const [BoxShadow(color: Color(0x88E0457B), blurRadius: 14, offset: Offset(0, 6))],
        ),
        padding: const EdgeInsets.all(10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Pill('LIVE NOW', Color(0xFFFF2D55)),
          const Spacer(),
          Center(child: Avatar(name, size: 64, ring: true)),
          const Spacer(),
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900)),
          Text('ID ${data['shortId'] ?? ''}${mine ? '  (you)' : ''}',
              style: const TextStyle(fontSize: 11, color: kSub)),
        ]),
      ),
    );
  }
}

class LiveCard extends StatelessWidget {
  final int index;
  final bool pk;
  const LiveCard({super.key, required this.index, this.pk = false});

  @override
  Widget build(BuildContext context) {
    final name = kNames[index % kNames.length];
    final c = Colors.primaries[(index * 5) % Colors.primaries.length];
    final viewers = 120 + (index * 397) % 4800;
    return GestureDetector(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => LiveViewPage(host: name, seed: index))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(fit: StackFit.expand, children: [
          Container(
              decoration: BoxDecoration(
                  gradient: LinearGradient(
                      colors: [c.shade400, c.shade900], begin: Alignment.topLeft, end: Alignment.bottomRight))),
          Center(child: Icon(Icons.person_rounded, size: 90, color: Colors.white.withValues(alpha: 0.35))),
          Positioned(
              top: 8,
              left: 8,
              child: Pill(pk ? 'PK' : 'LIVE', pk ? const Color(0xFF7B3CFF) : kPink)),
          Positioned(
              top: 8,
              right: 8,
              child: Row(children: [
                const Icon(Icons.remove_red_eye_rounded, size: 14, color: Colors.white),
                const SizedBox(width: 3),
                Text('$viewers', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
              ])),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 18, 10, 8),
              decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Colors.transparent, Color(0xCC000000)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter)),
              child: Row(children: [
                Avatar(name, size: 26),
                const SizedBox(width: 6),
                Expanded(
                    child: Text(name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800))),
                Text(kFlags[index % kFlags.length], style: const TextStyle(fontSize: 11, color: kSub)),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ live view
class LiveViewPage extends StatefulWidget {
  final String host;
  final int seed;
  final bool asHost;
  final String? channel; // set for a real live (viewer)
  final String? liveId; // lives/{id} doc of a real live
  const LiveViewPage({super.key, required this.host, this.seed = 0, this.asHost = false, this.channel, this.liveId});
  @override
  State<LiveViewPage> createState() => _LiveViewPageState();
}

class _LiveViewPageState extends State<LiveViewPage> with SingleTickerProviderStateMixin {
  final msgs = <String>[];
  final ctl = TextEditingController();
  late final AnimationController big =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  Gift? shown;
  Timer? t;
  int score = 0;
  int filter = 0; // colour filter everyone sees (saved on the live)
  Map<String, dynamic> live = {}; // the live's doc (host uid, guests, requests...)
  bool micOff = false, camOff = false, soundOff = false, amGuest = false, ended = false;
  final joiners = <String, Map<String, dynamic>>{}; // who joined (for the viewers list)

  List<int> _ints(Object? v) => (v is List ? v : const []).map((x) => ii(x)).toList();
  List<int> get guests => _ints(live['guests']);
  Map<String, dynamic> get requests =>
      live['req'] is Map ? Map<String, dynamic>.from(live['req'] as Map) : <String, dynamic>{};
  DocumentReference<Map<String, dynamic>>? get _doc => liveId == null ? null : Cloud.db.collection('lives').doc(liveId);

  void _upd(Map<String, dynamic> m) => _doc?.update(m).catchError((_) {});

  void _onLive(Map<String, dynamic>? d) {
    if (d == null) {
      if (!widget.asHost) _end('The live has ended');
      return;
    }
    final me = Rtc.liveUid;
    setState(() {
      live = d;
      filter = ii(d['filter']);
    });
    if (widget.asHost) return;
    final g = guests.contains(me);
    if (g != amGuest) {
      amGuest = g;
      Rtc.becomeGuest(g).then((err) {
        if (err != null && mounted) toast(context, err);
      });
      if (mounted) toast(context, g ? 'You are on the live now!' : 'You left the guest seat');
    }
    if (_ints(d['muted']).contains(me) && !micOff) {
      micOff = true;
      Rtc.mute(true);
    }
    if (_ints(d['kicked']).contains(me) && !ended) {
      _end('The host removed you from this live');
    }
  }
  StreamSubscription? fSub;
  final hearts = GlobalKey<HeartsLayerState>();
  DateTime lastLike = DateTime(2000);

  void _tapLike() {
    hearts.currentState?.burst(3);
    final now = DateTime.now();
    if (now.difference(lastLike).inMilliseconds < 1500) return;
    lastLike = now;
    _comment('like', 'liked the live');
  }

  void _setFilter(int i) {
    setState(() => filter = i);
    final id = liveId;
    if (id != null) Cloud.db.collection('lives').doc(id).update({'filter': i}).catchError((_) {});
  }

  @override
  void initState() {
    Rtc.wentAway.addListener(_away);
    Rtc.cameBack.addListener(_back);
    Rtc.exitRequest.addListener(_exit);
    super.initState();
    msgs.add('Welcome to ${widget.host}\'s live!');
    _startVideo();
    if (widget.liveId != null) {
      _listen(widget.liveId!);
      if (!Me.hidden) _comment('join', 'joined the live', {'car': Me.car, 'agora': Rtc.liveUid});
      return;
    }
    if (widget.asHost) return;
    t = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() {
        msgs.add('${kNames[rnd.nextInt(kNames.length)]}: ${['Hello!', 'Nice', 'Love it', 'Salam', 'Wow'][rnd.nextInt(5)]}');
        if (msgs.length > 40) msgs.removeAt(0);
      });
    });
  }

  String? ch;
  DocumentReference<Map<String, dynamic>>? liveDoc;
  bool videoOn = false;

  Future<void> _startVideo() async {
    if (!widget.asHost && widget.channel == null) return; // demo card
    ch = widget.asHost ? Rtc.chan('live', Me.uid) : widget.channel;
    // a minimized room is left first, or closing its bubble later would cut the live
    if (MiniRoom.now.value != null) {
      MiniRoom.close();
      await Rtc.leave();
    }
    if (!mounted) return;
    final err = await Rtc.joinLive(ch!, host: widget.asHost);
    if (!mounted || ended) {
      if (err == null && Rtc.video && Rtc.channel == ch) Rtc.leave(); // closed while connecting: camera off
      return;
    }
    if (err != null) {
      setState(() => msgs.add('Video not connected: $err'));
      return;
    }
    setState(() => videoOn = true);
    if (widget.asHost) Beauty.apply(); // smooth / fair / rosy camera from the start
    if (widget.asHost && Cloud.user != null) {
      try {
        await dropOldLive().timeout(const Duration(seconds: 5), onTimeout: () {});
        final made = await Cloud.db.collection('lives').add({
          'hostId': Cloud.user!.uid,
          'name': Me.name,
          'pic': Me.pic,
          'shortId': Me.shownId,
          'channel': ch,
          ...myTags(),
          'roles': myPublic()['roles'],
          'filter': filter,
          'hostUid': Rtc.liveUid,
          'viewers': 0,
          'startedAt': FieldValue.serverTimestamp(),
          'hb': FieldValue.serverTimestamp(),
        });
        if (!mounted || ended) {
          made.delete().catchError((_) {}); // closed before it was in the list
          return;
        }
        liveDoc = made;
        rememberLive(made.id).catchError((_) {});
        _hb = Timer.periodic(const Duration(seconds: 45), (_) => _upd({'hb': FieldValue.serverTimestamp()}));
        setState(() => _listen(made.id));
      } catch (e) {
        if (mounted) setState(() => msgs.add('Live list not updated: $e'));
      }
    }
  }

  Widget _video() {
    final e = Rtc.engine;
    if (!videoOn || e == null) {
      return Center(
          child: Icon(widget.asHost ? Icons.videocam_rounded : Icons.person_rounded,
              size: 160, color: Colors.white.withValues(alpha: 0.18)));
    }
    if (widget.asHost) {
      return liveFiltered(
          AgoraVideoView(controller: VideoViewController(rtcEngine: e, canvas: const VideoCanvas(uid: 0))), filter);
    }
    if (live['away'] == true) {
      return const Center(child: Text('The host will be right back...', style: TextStyle(color: kSub)));
    }
    final hostUid = ii(live['hostUid']);
    return ValueListenableBuilder<List<int>>(
      valueListenable: Rtc.remotes,
      builder: (_, all, __) {
        final list = hostUid != 0 && all.contains(hostUid) ? [hostUid] : all.where((u) => !guests.contains(u)).toList();
        return list.isEmpty
          ? const Center(child: Text('Waiting for the host video...', style: TextStyle(color: kSub)))
          : liveFiltered(
              AgoraVideoView(
                  controller: VideoViewController.remote(
                      rtcEngine: e, canvas: VideoCanvas(uid: list.first), connection: RtcConnection(channelId: ch))),
              filter);
      },
    );
  }

  /// small windows on the right for guests the host took on the live
  Widget _guestWindows() {
    final e = Rtc.engine;
    if (e == null || guests.isEmpty) return const SizedBox.shrink();
    final me = Rtc.liveUid;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final g in guests.take(3))
        GestureDetector(
          onTap: widget.asHost ? () => _guestMenu(g) : null,
          child: Container(
            width: 96,
            height: 128,
            margin: const EdgeInsets.only(bottom: 8),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14), border: Border.all(color: kGold, width: 1.5), color: Colors.black54),
            child: g == me && amGuest
                ? AgoraVideoView(controller: VideoViewController(rtcEngine: e, canvas: const VideoCanvas(uid: 0)))
                : AgoraVideoView(
                    controller: VideoViewController.remote(
                        rtcEngine: e, canvas: VideoCanvas(uid: g), connection: RtcConnection(channelId: ch))),
          ),
        ),
    ]);
  }

  void _guestMenu(int g) {
    final muted = _ints(live['muted']).contains(g);
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: Icon(muted ? Icons.mic_rounded : Icons.mic_off_rounded, color: kGold),
              title: Text(muted ? 'Unmute guest' : 'Mute guest'),
              onTap: () {
                Navigator.pop(c);
                _upd({'muted': muted ? FieldValue.arrayRemove([g]) : FieldValue.arrayUnion([g])});
              }),
          ListTile(
              leading: const Icon(Icons.logout_rounded, color: kPink),
              title: const Text('Remove from the live window'),
              onTap: () {
                Navigator.pop(c);
                _upd({'guests': FieldValue.arrayRemove([g])});
              }),
        ]),
      ),
    );
  }

  Widget _opt(IconData i, String label, Color col, VoidCallback onTap, {int badge = 0}) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(colors: [col, col.withValues(alpha: 0.55)]),
                  boxShadow: [BoxShadow(color: col.withValues(alpha: 0.4), blurRadius: 10)]),
              child: Icon(i, color: Colors.white),
            ),
            if (badge > 0)
              Positioned(right: -4, top: -4, child: CircleAvatar(radius: 10, backgroundColor: Colors.red, child: Text('$badge', style: const TextStyle(fontSize: 11, color: Colors.white)))),
          ]),
          const SizedBox(height: 5),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
        ]),
      );

  Timer? _hb, _awayT, _hostT;

  /// app left: camera, mic and sound are off (Rtc.goBackground) but the live stays for 3 minutes
  void _away() {
    if (ended) return;
    if (widget.asHost) _upd({'away': true});
    _awayT?.cancel();
    _awayT = Timer(const Duration(minutes: 3), () => _end('The live ended - the app was away for 3 minutes'));
  }

  /// app opened again: the live goes on
  void _back() {
    _awayT?.cancel();
    if (!ended && widget.asHost) _upd({'away': false, 'hb': FieldValue.serverTimestamp()});
  }

  /// "Exit" on the notification, or the app was swiped away
  void _exit() => _end('');

  /// really over: out of the list at once, camera off, page (and any open sheet) closed
  void _end(String why) {
    if (ended) return;
    ended = true;
    _stopLive();
    Rtc.leave();
    if (!mounted) return;
    if (why.isNotEmpty) toast(context, why);
    final page = ModalRoute.of(context);
    final nav = Navigator.of(context);
    if (page == null || !page.isActive) return;
    nav.popUntil((r) => r == page);
    nav.pop();
  }

  void _stopLive() {
    _hb?.cancel();
    _awayT?.cancel();
    _hostT?.cancel();
    if (liveDoc != null) dropOldLive();
    liveDoc?.delete().catchError((_) {});
    liveDoc = null;
  }

  void _toggleMic() {
    setState(() => micOff = !micOff);
    Rtc.mute(micOff);
    if (!micOff && amGuest) _upd({'muted': FieldValue.arrayRemove([Rtc.liveUid])});
    toast(context, micOff ? 'Mic off' : 'Mic on');
  }

  void _more() {
    final hostId = widget.asHost ? Me.shownId : (live['shortId'] ?? '').toString();
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) {
        void go(VoidCallback f) {
          Navigator.pop(c);
          f();
        }
        final reqN = requests.length;
        final me = Rtc.liveUid;
        final items = widget.asHost
            ? <Widget>[
                _opt(micOff ? Icons.mic_off_rounded : Icons.mic_rounded, micOff ? 'Unmute' : 'Mute', const Color(0xFF7B3CFF), () => go(_toggleMic)),
                _opt(camOff ? Icons.videocam_off_rounded : Icons.videocam_rounded, camOff ? 'Camera on' : 'Camera off',
                    const Color(0xFF2196F3), () => go(() {
                          setState(() => camOff = !camOff);
                          Rtc.camOff(camOff);
                        })),
                _opt(Icons.cameraswitch_rounded, 'Flip', const Color(0xFF00BFA5), () => go(Rtc.switchCamera)),
                _opt(Icons.auto_awesome_rounded, 'Filters\n& beauty', kPink, () => go(() => showLiveTools(context, filter, _setFilter))),
                _opt(Icons.sports_mma_rounded, 'PK', const Color(0xFFFF2D55), () => go(() { if (liveId != null) pickPk(context, liveId!); })),
                _opt(Icons.shuffle_rounded, 'Random\nmatch', const Color(0xFFFF9100), () => go(() { if (liveId != null) randomPk(context, liveId!); })),
                _opt(Icons.how_to_reg_rounded, 'Requests', const Color(0xFF43A047), () => go(_requests), badge: reqN),
                _opt(Icons.people_alt_rounded, 'Guests', const Color(0xFF8E24AA), () => go(() {
                      if (guests.isEmpty) {
                        toast(context, 'No guest on the live - accept a request first');
                      } else {
                        _guestMenu(guests.first);
                      }
                    })),
                _opt(Icons.visibility_rounded, 'Viewers', const Color(0xFF546E7A), () => go(_viewers)),
                _opt(Icons.badge_rounded, 'ID $hostId', kGold, () => go(() => copyId(context, hostId))),
                _opt(Icons.cleaning_services_rounded, 'Clear chat', const Color(0xFF6D4C41), () => go(() => setState(() => msgs..clear()))),
                _opt(Icons.power_settings_new_rounded, 'End live', Colors.red, () => go(() => Navigator.pop(context))),
              ]
            : <Widget>[
                amGuest
                    ? _opt(Icons.logout_rounded, 'Leave\nguest seat', kPink, () => go(() => _upd({'guests': FieldValue.arrayRemove([me])})))
                    : _opt(Icons.front_hand_rounded, requests.containsKey('$me') ? 'Requested' : 'Request\nto join', const Color(0xFF43A047),
                        () => go(() {
                              if (liveId == null) {
                                toast(context, 'Only on a real live');
                                return;
                              }
                              _upd({'req.$me': {'name': Me.name, 'sid': Me.shownId, 'at': DateTime.now().millisecondsSinceEpoch}});
                              toast(context, 'Request sent to the host');
                            })),
                if (amGuest)
                  _opt(micOff ? Icons.mic_off_rounded : Icons.mic_rounded, micOff ? 'Unmute' : 'Mute', const Color(0xFF7B3CFF), () => go(_toggleMic)),
                if (amGuest) _opt(Icons.cameraswitch_rounded, 'Flip', const Color(0xFF00BFA5), () => go(Rtc.switchCamera)),
                _opt(soundOff ? Icons.volume_off_rounded : Icons.volume_up_rounded, soundOff ? 'Sound on' : 'Sound off', const Color(0xFF2196F3),
                    () => go(() {
                          setState(() => soundOff = !soundOff);
                          Rtc.soundOff(soundOff);
                        })),
                _opt(Icons.visibility_rounded, 'Viewers', const Color(0xFF546E7A), () => go(_viewers)),
                _opt(Icons.badge_rounded, 'ID $hostId', kGold, () => go(() => copyId(context, hostId))),
                _opt(Icons.card_giftcard_rounded, 'Gifts', kPink, () => go(openGifts)),
                _opt(Icons.cleaning_services_rounded, 'Clear chat', const Color(0xFF6D4C41), () => go(() => setState(() => msgs..clear()))),
              ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.asHost ? 'Live tools' : 'Options', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 14),
              Wrap(spacing: 14, runSpacing: 14, alignment: WrapAlignment.center, children: [
                for (final w in items) SizedBox(width: 72, child: w),
              ]),
            ]),
          ),
        );
      },
    );
  }

  void _requests() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final r = requests;
          return SafeArea(
            child: ListView(shrinkWrap: true, children: [
              const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Join requests', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
              if (r.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No requests yet', style: TextStyle(color: kSub))),
              for (final k in r.keys)
                ListTile(
                  leading: Avatar(((r[k] as Map)['name'] ?? '?').toString(), size: 40),
                  title: Text(((r[k] as Map)['name'] ?? '').toString()),
                  subtitle: Text('ID ${(r[k] as Map)['sid'] ?? ''}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.redAccent),
                        onPressed: () {
                          Navigator.pop(c);
                          _upd({'req.$k': FieldValue.delete()});
                        }),
                    IconButton(
                        icon: const Icon(Icons.check_circle_rounded, color: Colors.greenAccent),
                        onPressed: () {
                          Navigator.pop(c);
                          if (guests.length >= 3) {
                            toast(context, 'Max 3 guests on the live');
                            return;
                          }
                          _upd({'req.$k': FieldValue.delete(), 'guests': FieldValue.arrayUnion([int.tryParse(k) ?? 0])});
                        }),
                  ]),
                ),
            ]),
          );
        },
      ),
    );
  }

  void _viewers() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
              padding: const EdgeInsets.all(14),
              child: Text('Viewers (${ii(live['viewers']) < 0 ? 0 : ii(live['viewers'])})',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
          if (joiners.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Nobody yet', style: TextStyle(color: kSub))),
          for (final m in joiners.values)
            ListTile(
              leading: Avatar((m['name'] ?? '?').toString(), pic: (m['pic'] ?? '').toString(), size: 40),
              title: Text((m['name'] ?? '').toString()),
              subtitle: Text('ID ${m['sid'] ?? ''}'),
              onTap: () {
                Navigator.pop(c);
                showUserCard(context, m);
              },
              trailing: widget.asHost && m['agora'] != null
                  ? TextButton(
                      onPressed: () {
                        Navigator.pop(c);
                        _upd({'kicked': FieldValue.arrayUnion([ii(m['agora'])])});
                        toast(context, '${m['name'] ?? ''} removed');
                      },
                      child: const Text('Remove', style: TextStyle(color: kPink)))
                  : null,
            ),
        ]),
      ),
    );
  }

  String? liveId;
  StreamSubscription? cSub;
  final seenC = <String>{};
  bool firstC = true;
  final fxs = <Widget>[];
  int fxN = 0;

  void _listen(String id) {
    liveId = id;
    fSub?.cancel();
    fSub = Cloud.db.collection('lives').doc(id).snapshots().listen((d) {
      if (mounted) _onLive(d.exists ? d.data() : null);
    });
    if (!widget.asHost && !Me.hidden) _upd({'viewers': FieldValue.increment(1)});
    if (!widget.asHost) {
      _hostT?.cancel();
      _hostT = Timer.periodic(const Duration(seconds: 30), (_) {
        if (live.isNotEmpty && !liveFresh(live) && Rtc.remotes.value.isEmpty) _end('The live has ended');
      });
    }
    cSub?.cancel();
    cSub = Cloud.db
        .collection('lives')
        .doc(id)
        .collection('comments')
        .orderBy('at', descending: true)
        .limit(50)
        .snapshots()
        .listen((q) {
      if (!mounted) return;
      final fresh = <Map<String, dynamic>>[];
      for (final d in q.docs) {
        if (seenC.add(d.id) && !firstC) fresh.add(d.data());
      }
      firstC = false;
      setState(() {
        msgs
          ..clear()
          ..add('Welcome to ${widget.host}\'s live!');
        for (final d in q.docs.reversed) {
          final m = d.data();
          if (m['type'] == 'join') joiners[(m['sid'] ?? m['name'] ?? '').toString()] = m;
          if (m['type'] == 'like') continue;
          msgs.add('${m['name'] ?? ''}: ${m['text'] ?? ''}');
        }
        score = 0;
        for (final d in q.docs) {
          if (d.data()['type'] == 'gift') score += ii(d.data()['price']);
        }
      });
      for (final m in fresh.reversed) {
        if (m['type'] == 'gift') _fxGift(m);
        if (m['type'] == 'join') _fxJoin(m);
        if (m['type'] == 'like') hearts.currentState?.burst(2);
      }
    });
  }

  void _fxGift(Map<String, dynamic> m) {
    final k = fxN++;
    late Widget w;
    w = GiftFx(
        key: ValueKey('g$k'),
        gift: giftByName((m['gift'] ?? '').toString()),
        from: (m['name'] ?? '').toString(),
        to: widget.host,
        onDone: () {
          if (mounted) setState(() => fxs.remove(w));
        });
    setState(() => fxs.add(w));
  }

  void _fxJoin(Map<String, dynamic> m) {
    final k = fxN++;
    late Widget w;
    w = Align(
      alignment: Alignment.centerLeft,
      child: EntryBanner(
          key: ValueKey('j$k'),
          name: (m['name'] ?? '').toString(),
          tier: tierOf(m),
          onDone: () {
            if (mounted) setState(() => fxs.remove(w));
          }),
    );
    setState(() => fxs.add(w));
    final t = tierOf(m);
    final sh = entrySheet((m['car'] ?? '').toString(), t > 10 ? t - 10 : 0);
    if (sh != null) {
      late Widget e;
      e = SheetFx(
          key: ValueKey('e$k'),
          name: sh,
          label: '${m['name'] ?? ''} arrived',
          onDone: () {
            if (mounted) setState(() => fxs.remove(e));
          });
      setState(() => fxs.add(e));
    }
  }

  Future<void> _comment(String type, String text, [Map<String, dynamic> extra = const {}]) async {
    final id = liveId;
    if (id == null || Cloud.user == null) return;
    try {
      await Cloud.db.collection('lives').doc(id).collection('comments').add({
        ...myPublic(),
        'type': type,
        'text': text.length > 300 ? text.substring(0, 300) : text,
        ...extra,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    Rtc.wentAway.removeListener(_away);
    Rtc.cameBack.removeListener(_back);
    Rtc.exitRequest.removeListener(_exit);
    cSub?.cancel();
    fSub?.cancel();
    if (!widget.asHost && liveId != null) {
      final me = Rtc.liveUid;
      _doc?.update({
        'viewers': FieldValue.increment(Me.hidden ? 0 : -1),
        'guests': FieldValue.arrayRemove([me]),
        'req.$me': FieldValue.delete(),
      }).catchError((_) {});
    }
    _stopLive();
    if (!ended) Rtc.leave(); // _end already did it (never cut a room opened since)
    ended = true;
    t?.cancel();
    big.dispose();
    super.dispose();
  }

  void sendGift(Gift g) {
    if (Me.gold < g.price) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not enough gold')));
      return;
    }
    Me.spend(g.price, what: 'Gift ${g.name} x1 (live)');
    if (liveId != null) {
      _comment('gift', 'sent ${g.name} x1', {'gift': g.name, 'price': g.price, 'count': 1});
      return;
    }
    setState(() {
      score += g.price;
      shown = g;
      msgs.add('${Me.name} sent ${g.name}');
    });
    big.forward(from: 0);
  }

  void openGifts() {
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: const EdgeInsets.all(14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            const Text('Gifts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const Spacer(),
            const Icon(Icons.monetization_on_rounded, color: kGold, size: 18),
            Text(' ${fmt(Me.gold)}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: [
              for (final g in kGifts.where((g) => g.tab != 'Old' && AppCfg.giftOn(g.name)))
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.pop(c);
                    sendGift(g);
                  },
                  child: Container(
                    decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(14)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      pic(g.path, 40),
                      Text(g.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                      Text(fmt(g.price), style: const TextStyle(fontSize: 10, color: kGold)),
                    ]),
                  ),
                ),
            ],
          ),
        ]),
      ),
    );
  }

  void _sendLiveText(String v) {
    if (v.trim().isEmpty) return;
    if (liveId != null) {
      _comment('text', Words.open(v.trim(), where: 'Live comments'));
    } else {
      setState(() => msgs.add('${Me.name}: ${v.trim()}'));
    }
    ctl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = Colors.primaries[(widget.seed * 5) % Colors.primaries.length];
    return Scaffold(
      body: Stack(fit: StackFit.expand, children: [
        Container(
            decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [c.shade700, const Color(0xFF120A1E)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter))),
        GestureDetector(behavior: HitTestBehavior.opaque, onTap: _tapLike, child: _video()),
        HeartsLayer(key: hearts),
        Positioned(right: 10, top: 220, child: SafeArea(child: _guestWindows())),
        if (widget.asHost && videoOn)
          Positioned(
            right: 12,
            top: 110,
            child: SafeArea(
              child: Column(children: [
                IconButton.filled(onPressed: Rtc.switchCamera, icon: const Icon(Icons.cameraswitch_rounded)),
                const SizedBox(height: 8),
                // filters + beauty
                IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: const Color(0xFFFF4FA3)),
                    onPressed: () => showLiveTools(context, filter, _setFilter),
                    icon: const Icon(Icons.auto_awesome_rounded)),
              ]),
            ),
          ),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(30)),
                  child: Row(children: [
                    GestureDetector(
                        onTap: () => showUserCard(context, {
                              'name': widget.host,
                              'sid': '${60000 + widget.host.hashCode.abs() % 39999}',
                              'wl': 12,
                              'cl': 9
                            }),
                        child: Avatar(widget.host, size: 34)),
                    const SizedBox(width: 6),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(widget.host, style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('Gifts $score', style: const TextStyle(fontSize: 11, color: kGold)),
                    ]),
                    const SizedBox(width: 8),
                    if (!widget.asHost)
                      GestureDetector(
                        onTap: () {
                          Follow.toggle({'sid': (widget.liveId ?? widget.host).toString(), 'name': widget.host});
                          toast(context, 'Following ${widget.host}');
                        },
                        child: const Pill('+ Follow', kPink),
                      ),
                  ]),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _viewers,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      const Icon(Icons.visibility_rounded, size: 15),
                      Text(' ${ii(live['viewers']) < 0 ? 0 : ii(live['viewers'])}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
                ),
                IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white)),
              ]),
            ),
            if (liveId != null) PkBar(liveId: liveId!, isHost: widget.asHost),
            if (widget.asHost && liveId != null)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 10, top: 6),
                  child: GestureDetector(
                    onTap: () => pickPk(context, liveId!),
                    child: const Pill('PK battle', Color(0xFFFF2D55)),
                  ),
                ),
              ),
            const Spacer(),
            SizedBox(
              height: 220,
              child: Stack(children: [
                ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: msgs.length,
                itemBuilder: (_, i) {
                  final m = msgs[msgs.length - 1 - i];
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 5),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(14)),
                      child: Text(m, style: const TextStyle(fontSize: 13)),
                    ),
                  );
                },
              ),
                Positioned.fill(child: Stack(alignment: Alignment.center, children: fxs)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: ctl,
                    style: const TextStyle(color: kText),
                    onSubmitted: _sendLiveText,
                    decoration: InputDecoration(
                      hintText: 'Say hi...',
                      hintStyle: const TextStyle(color: kSub),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.send_rounded, color: kGold),
                        onPressed: () => _sendLiveText(ctl.text),
                      ),
                      filled: true,
                      fillColor: Colors.black45,
                      isDense: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (widget.asHost || amGuest)
                  IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: micOff ? Colors.red : Colors.black45),
                      onPressed: _toggleMic,
                      icon: Icon(micOff ? Icons.mic_off_rounded : Icons.mic_rounded)),
                IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: Colors.black45),
                    onPressed: _more,
                    icon: Badge(
                        isLabelVisible: widget.asHost && requests.isNotEmpty,
                        label: Text('${requests.length}'),
                        child: const Icon(Icons.grid_view_rounded))),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: openGifts,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: goldGrad),
                    child: const Icon(Icons.card_giftcard_rounded, color: Color(0xFF2A1A00)),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        if (shown != null)
          IgnorePointer(
            child: Center(
              child: AnimatedBuilder(
                animation: big,
                builder: (_, __) {
                  final v = big.value;
                  final s = v < 0.3 ? v / 0.3 * 1.3 : (v < 0.8 ? 1.3 - (v - 0.3) * 0.6 : 1.0);
                  final o = v < 0.8 ? 1.0 : (1 - (v - 0.8) / 0.2);
                  return Opacity(
                    opacity: o.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: s,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        pic(shown!.path, 220),
                        GoldText('${shown!.name}  x1', size: 26),
                      ]),
                    ),
                  );
                },
              ),
            ),
          ),
      ]),
    );
  }
}

class GoLivePage extends StatefulWidget {
  const GoLivePage({super.key});
  @override
  State<GoLivePage> createState() => _GoLivePageState();
}

class _GoLivePageState extends State<GoLivePage> {
  final ctl = TextEditingController();
  int mode = 0;

  @override
  Widget build(BuildContext context) {
    const modes = ['Video Live', 'Audio Room', 'PK'];
    return Scaffold(
      appBar: AppBar(backgroundColor: kBg, title: const Text('Go Live')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                  color: kCard2,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: kGold.withValues(alpha: 0.4))),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.videocam_rounded, size: 80, color: kSub),
                SizedBox(height: 8),
                Text('Camera preview comes with the video stage', style: TextStyle(color: kSub)),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: ctl,
            style: const TextStyle(color: kText),
            decoration: InputDecoration(
              hintText: 'Live title',
              hintStyle: const TextStyle(color: kSub),
              filled: true,
              fillColor: kCard2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            for (var i = 0; i < modes.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Center(child: Text(modes[i])),
                    selected: mode == i,
                    onSelected: (_) => setState(() => mode = i),
                    selectedColor: kGold,
                    showCheckmark: false,
                    labelStyle: TextStyle(color: mode == i ? Colors.black : kText, fontWeight: FontWeight.w700),
                    backgroundColor: kCard2,
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 14),
          GoldButton('Start', onTap: () {
            if (mode == 1) {
              createRoom(context, ctl.text);
              return;
            }
            Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                    builder: (_) => LiveViewPage(host: Me.name, asHost: true)));
          }),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ audio rooms
class RoomsTab extends StatelessWidget {
  const RoomsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 90), children: [
        Row(children: [
          const GoldText('Audio Rooms', size: 24),
          const Spacer(),
          GestureDetector(
            onTap: () => createRoom(context, ''),
            child: const Pill('+ Create room', Color(0xFF7B3CFF)),
          ),
        ]),
        const SizedBox(height: 12),
        const TopCards(),
        const SizedBox(height: 12),
        const RealRoomsList(),
        const Text('Popular', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (var i = 0; i < 10; i++) _roomCard(context, i),
      ]),
    );
  }

  Widget _roomCard(BuildContext context, int i) {
    final owner = kNames[(i * 3) % kNames.length];
    final title = ['Chill Night', 'Music Lounge', 'Friends Zone', 'Shayari Hour', 'Talk & Laugh'][i % 5];
    final c = Colors.primaries[(i * 7) % Colors.primaries.length];
    return GestureDetector(
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => AudioRoomPage(title: title, owner: owner))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
            color: kCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: kGold.withValues(alpha: 0.15))),
        child: Row(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(colors: [c.shade300, c.shade800])),
            child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 3),
              Text('by $owner   ID ${70000 + i * 131}', style: const TextStyle(color: kSub, fontSize: 12)),
              const SizedBox(height: 5),
              Row(children: [
                Pill('Lv.${3 + i}', const Color(0xFF7B3CFF)),
                const SizedBox(width: 6),
                const Icon(Icons.people_alt_rounded, size: 14, color: kSub),
                Text(' ${8 + i * 5}', style: const TextStyle(color: kSub, fontSize: 12)),
              ]),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: kSub),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ games / chat / me
class GamesTab extends StatelessWidget {
  const GamesTab({super.key});
  @override
  Widget build(BuildContext context) {
    return const SafeArea(
        child: Center(child: Text('Games come in a later stage', style: TextStyle(color: kSub))));
  }
}

class ChatTab extends StatelessWidget {
  const ChatTab({super.key});
  // the real private chats (no demo people)
  @override
  Widget build(BuildContext context) => const InboxPage();
}


/// Shown once when a NEW Gmail makes its ID: name, gender, country, birthday.
class NewProfilePage extends StatefulWidget {
  final String suggest;
  final bool owner;
  final String gender, country, birthday;
  final bool redo;
  final Future<void> Function(Map<String, String>)? onSaved;
  const NewProfilePage({super.key, required this.suggest, this.owner = false, this.gender = '', this.country = '',
      this.birthday = '', this.redo = false, this.onSaved});
  @override
  State<NewProfilePage> createState() => _NewProfilePageState();
}

class _NewProfilePageState extends State<NewProfilePage> {
  late final name = TextEditingController(text: widget.suggest == 'User' ? '' : widget.suggest);
  late String gender = widget.gender == 'Male' || widget.gender == 'Female' ? widget.gender : '';
  late String? country = ep.kCountries.contains(widget.country) ? widget.country : null;
  late DateTime? bday = DateTime.tryParse(widget.birthday);

  // the reason shows in red right above the button (a snackbar was easy to miss / hidden by the keyboard)
  String err = '';
  bool busy = false;
  void _say(String t) {
    setState(() => err = t);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _done() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() => err = '');
    final n = name.text.trim();
    if (n.length < 2) return _say('Please write your name');
    if (n.length > 20) return _say('Name: 20 letters at most');
    if (!widget.owner && n.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '').contains('shutup')) return _say('This name is reserved');
    if (gender.isEmpty) return _say('Please choose Male or Female');
    if (!widget.owner && !(widget.redo && n == Me.name)) {
      setState(() => busy = true);
      final e = await Names.take(n, strict: false, old: widget.redo ? Me.name : '');
      if (!mounted) return;
      setState(() => busy = false);
      if (e.isNotEmpty) return _say(e);
    }
    final out = <String, String>{
      'name': n,
      'gender': gender,
      'country': country ?? '',
      'birthday': bday == null ? '' : '${bday!.year}-${bday!.month.toString().padLeft(2, '0')}-${bday!.day.toString().padLeft(2, '0')}',
    };
    if (widget.onSaved != null) {
      setState(() => busy = true);
      try {
        await widget.onSaved!(out).timeout(const Duration(seconds: 25));
      } catch (_) {
        if (mounted) _say('Slow internet - your profile is saved on the phone. Tap again if it does not open.');
      }
      if (mounted) setState(() => busy = false);
      return;
    }
    Navigator.of(context).pop(out);
  }

  Widget _g(String g, IconData ic) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => gender = g),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: gender == g ? kGold.withOpacity(0.25) : Colors.white10,
              border: Border.all(color: gender == g ? kGold : Colors.white24),
            ),
            child: Column(children: [Icon(ic, color: gender == g ? kGold : Colors.white70), const SizedBox(height: 4), Text(g)]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Make your profile'), automaticallyImplyLeading: !widget.redo),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.redo ? 'Please make your profile again. Your ID, gold, VIP, level and everything else stay the same.'
            : 'Your new ID is almost ready. Tell us about you:', style: const TextStyle(color: kSub)),
        const SizedBox(height: 16),
        TextField(controller: name, maxLength: 20, decoration: const InputDecoration(labelText: 'Your name', prefixIcon: Icon(Icons.person))),
        const SizedBox(height: 10),
        Row(children: [_g('Male', Icons.male), _g('Female', Icons.female)]),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          value: country,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Country (optional)', prefixIcon: Icon(Icons.public)),
          items: [for (final c in ep.kCountries) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (v) => setState(() => country = v),
        ),
        const SizedBox(height: 10),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.cake),
          title: Text(bday == null ? 'Birthday (optional)' : '${bday!.day}-${bday!.month}-${bday!.year}'),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: DateTime(2000), firstDate: DateTime(1940), lastDate: DateTime.now());
            if (d != null) setState(() => bday = d);
          },
        ),
        const SizedBox(height: 24),
        if (gender.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Choose Male or Female above', style: TextStyle(color: Colors.white54)),
          ),
        if (err.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(err, style: const TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w700, fontSize: 15)),
          ),
        FilledButton(
            onPressed: busy ? null : _done,
            child: Padding(
                padding: const EdgeInsets.all(14),
                child: busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : Text(widget.redo ? 'Save my profile' : 'Make my ID'))),
      ]),
    );
  }
}


/// Old IDs (everyone but the owner) fill their profile once more; everything else of theirs stays.
class RedoProfilePage extends StatelessWidget {
  const RedoProfilePage({super.key});
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: NewProfilePage(
        suggest: Me.name, gender: Me.gender, country: Me.country, birthday: Me.birthday, redo: true,
        onSaved: (info) async {
          Me.name = info['name']!;
          Me.gender = info['gender'] ?? '';
          Me.country = info['country'] ?? '';
          Me.birthday = info['birthday'] ?? '';
          await Me.save().timeout(const Duration(seconds: 8)).catchError((_) {});
          await Cloud.profileDone().timeout(const Duration(seconds: 8)).catchError((_) {});
          if (context.mounted) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomePage()));
          }
        },
      ),
    );
  }
}
