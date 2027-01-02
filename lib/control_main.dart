// SHUT UP Control: the owner's own app (not for Play Store). One login, then everything of
// Second AND Mehfil in one place: numbers, users, rooms, coin history (hisaab), all owner tools,
// dirty-picture reports, PM checks and every link.
// Built from the same code with:  flutter build apk -t lib/control_main.dart
import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'gmailids.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'chatcheck.dart' show ChatCheckPage;
import 'cloud.dart';
import 'guard.dart' show Guard;
import 'errlog.dart' show explainError;
import 'owner.dart' show Owner;
import 'ownerhub.dart' show OwnerHubPage, CoinsPage, pkrRate, setPkrRate, coinMoney;
import 'resellers.dart' show ResellerTab, pinOf;
import 'pinbox.dart' show ResellerPinBox;
import 'picguard.dart' show PicReportsPage;
import 'official.dart' show ComplaintsPage;
import 'ownerpro.dart' show BlockFinderPage, AllBlocksPage, RoomPowersPage, ReportsPage, ModLogPage, LiveDashboardPage;
import 'ownerplus.dart' show AppCfg;
import 'savebtn.dart';
import 'ui.dart';

// ---- SHUT UP Control look: smooth dark navy, soft lavender accent, normal font
const hkGreen = Color(0xFF9D8CFF); // accent
const hkText = Color(0xFFE9EAF2);
const hkDim = Color(0xFF9AA0B8);
const hkPanel = Color(0xFF1C2030);
const hkBg2 = Color(0xFF151826);
const hkBg = Color(0xFF0F1220);
// the "SHUT UP" title takes the next soft colour every time Control opens (saved, so it always changes)
const _kTitleCols = [Color(0xFF9D8CFF), Color(0xFF5EC8FF), Color(0xFFFF7EB6), Color(0xFFFFC857), Color(0xFF5BE3A8),
  Color(0xFFFF9466), Color(0xFFB794F6), Color(0xFF7DD3FC), Color(0xFFF472B6)];
Color hkTitle = _kTitleCols[0];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final p = await SharedPreferences.getInstance();
    final i = ((p.getInt('titleCol') ?? -1) + 1) % _kTitleCols.length;
    await p.setInt('titleCol', i);
    hkTitle = _kTitleCols[i];
  } catch (_) {}
  ErrorWidget.builder = (d) => const SizedBox.shrink();
  runApp(const ControlApp());
}

const int kCtlBuild = int.fromEnvironment('BUILD', defaultValue: 0);

/// Control updates itself: looks for a newer Control build and offers it (one tap download, then Install)
Future<void> _checkUpdate(BuildContext context) async {
  if (kCtlBuild == 0) return;
  try {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    final req = await c.getUrl(Uri.parse('https://shutup.hness028.workers.dev/control/version?t=${DateTime.now().millisecondsSinceEpoch}'));
    final res = await req.close().timeout(const Duration(seconds: 15));
    final n = int.tryParse((await res.transform(const SystemEncoding().decoder).join()).trim()) ?? 0;
    c.close();
    if (n <= kCtlBuild || !context.mounted) return;
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Update available'),
        content: Text('You have Control build $kCtlBuild. New build $n is ready. Tap Update, then Install.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Later')),
          FilledButton(
            onPressed: () => launchUrl(Uri.parse('https://shutup.hness028.workers.dev/control/apk?b=$n'), mode: LaunchMode.externalApplication),
            child: const Text('Update'),
          ),
        ],
      ),
    );
  } catch (_) {}
}

/// which app is shown right now
final ValueNotifier<String> ctlApp = ValueNotifier('second');

void _setApp(String a) {
  ctlApp.value = a;
  if (a != 'shutup') AppDb.prefix = a == 'mehfil' ? 'v_' : '';
}

final _navKey = GlobalKey<NavigatorState>();

class ControlApp extends StatelessWidget {
  const ControlApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SHUT UP Control',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: hkBg,
          colorScheme: const ColorScheme.dark(primary: hkGreen, onPrimary: Colors.black, secondary: hkGreen, surface: hkBg2, onSurface: hkText),
          appBarTheme: AppBarTheme(
              backgroundColor: hkBg,
              foregroundColor: hkText,
              elevation: 0,
              titleTextStyle: TextStyle(color: hkTitle, fontSize: 19, fontWeight: FontWeight.w800)),
          inputDecorationTheme: const InputDecorationTheme(
              filled: true,
              fillColor: hkPanel,
              hintStyle: TextStyle(color: hkDim),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide(color: Color(0x22FFFFFF))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14)), borderSide: BorderSide(color: hkGreen))),
          cardTheme: const CardThemeData(color: hkPanel, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
          textTheme: const TextTheme().apply(bodyColor: hkText, displayColor: hkText),
          useMaterial3: true,
        ),
        navigatorKey: _navKey,
        home: const _Gate(),
      );
}

// ------------------------------------------------------------------ login (owner password)
class _Gate extends StatefulWidget {
  const _Gate();
  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  final pass = TextEditingController();
  String msg = 'Starting...';
  bool busy = true, ok = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await Cloud.init();
    try {
      if (Cloud.ready && FirebaseAuth.instance.currentUser == null) {
        await FirebaseAuth.instance.signInAnonymously();
      }
    } catch (_) {}
    final p = await SharedPreferences.getInstance();
    pass.text = p.getString('banPass') ?? '';
    if (pass.text.isNotEmpty) {
      await _check();
    } else {
      setState(() {
        busy = false;
        msg = Cloud.ready ? 'Owner password daalo' : 'Firebase error: ${Cloud.error}';
      });
    }
  }

  Future<void> _check() async {
    setState(() {
      busy = true;
      msg = 'Checking...';
    });
    final r = await Guard.post('/ban/staff', {'pass': pass.text.trim()});
    if (r['ok'] == true) {
      final p = await SharedPreferences.getInstance();
      await p.setString('banPass', pass.text.trim());
      await p.setString('ownerPass', pass.text.trim());
      if (!mounted) return;
      Owner.pass = pass.text.trim(); // one owner password for every tool in Control
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ControlHome(pass: pass.text.trim())));
      Future.delayed(const Duration(seconds: 2), () {
        final ctx = _navKey.currentContext;
        if (ctx != null) _checkUpdate(ctx);
      });
      return;
    }
    if (mounted) {
      setState(() {
        busy = false;
        msg = 'Galat password (${r['error'] ?? 'error'})';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.admin_panel_settings_rounded, size: 80, color: hkGreen),
              const SizedBox(height: 10),
              Text('SHUT UP Control', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: hkTitle, shadows: [Shadow(color: hkTitle.withValues(alpha: 0.35), blurRadius: 10)])),
              const Text('Second + Mehfil - sab kuch ek jagah', style: TextStyle(color: hkDim)),
              const SizedBox(height: 28),
              TextField(
                controller: pass,
                obscureText: true,
                style: const TextStyle(color: hkText),
                decoration: const InputDecoration(hintText: 'Owner password', filled: true, fillColor: hkPanel),
                onSubmitted: (_) => _check(),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: busy ? null : _check, child: const Text('Login')),
              ),
              const SizedBox(height: 12),
              Text(msg, style: const TextStyle(color: hkDim)),
            ]),
          ),
        ),
      );
}

// ------------------------------------------------------------------ salary + coin rates (his plan, 19 Dec 2026)
const _posterBase = 'https://raw.githubusercontent.com/hness028-blip/Second-app/main/posters/';

class _RatesPage extends StatefulWidget {
  const _RatesPage();
  @override
  State<_RatesPage> createState() => _RatesPageState();
}

class _RatesPageState extends State<_RatesPage> {
  static const coinsPerUsd = 1400;
  double pkr = 285; // his rupee rate for US$1 (owner 21 Dec: Rs 285, was 185); saved, Coins page uses it too
  final ctl = TextEditingController(text: '285');

  @override
  void initState() {
    super.initState();
    pkrRate().then((v) {
      if (!mounted) return;
      setState(() {
        pkr = v;
        ctl.text = v.toStringAsFixed(0);
      });
    });
  }
  // level: gift target (coins), salary US$ ; every level = 4 hours a day on mic, every day
  // AYOME-style small targets: coins -> salary in Rs (28% of the coins' worth at Rs 285 = US\$1, owner 21 Dec)
  static const second = [[20000, 1150], [50000, 2850], [100000, 5700], [200000, 11400], [500000, 28500], [1000000, 57000], [2000000, 114000], [5000000, 285000], [10000000, 570000], [20000000, 1140000]];
  static const mehfil = [[10000, 550], [30000, 1700], [60000, 3400], [120000, 6800], [300000, 17100], [600000, 34200], [1200000, 68000], [3000000, 171000], [6000000, 342000], [12000000, 684000]];
  static const packs = [[1, 1400], [5, 7000], [10, 14000], [25, 35000], [50, 70000], [100, 140000]];
  static const resell = [[100, 10], [300, 15], [500, 20], [1000, 25]];

  String n(num v) {
    final s = v.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return b.toString();
  }

  String usd(num v) => '\$${v % 1 == 0 ? n(v) : v.toStringAsFixed(2)}';
  String rs(num usdV) => 'Rs ${n(usdV * pkr)}';

  Widget head(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(t, style: TextStyle(color: hkTitle, fontWeight: FontWeight.w900, fontSize: 16)));

  Widget table(List<String> cols, List<List<String>> rows) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingTextStyle: const TextStyle(color: hkGreen, fontWeight: FontWeight.w800, fontSize: 12),
          dataTextStyle: const TextStyle(color: hkText, fontSize: 13),
          columnSpacing: 18,
          headingRowHeight: 36,
          dataRowMinHeight: 34,
          dataRowMaxHeight: 40,
          columns: [for (final c in cols) DataColumn(label: Text(c))],
          rows: [for (final r in rows) DataRow(cells: [for (final c in r) DataCell(Text(c))])],
        ),
      );

  Widget salary(String app, List<List<int>> l) {
    final rows = <List<String>>[];
    for (var i = 0; i < l.length; i++) {
      final rev = l[i][0] / coinsPerUsd; // US$ the gifts are worth
      final salRs = l[i][1].toDouble(); // salary as fixed in Rs
      final keepRs = rev * pkr - salRs - rev * 0.05 * pkr;
      rows.add(['LV ${i + 1}', n(l[i][0]), 'Rs ${n(salRs)}', usd(salRs / pkr), 'Rs ${n(keepRs)}']);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      head('$app - WEEKLY host target (roz 4 ghante mic, salary har hafte)'),
      table(['Level', 'Target coins', 'Salary', 'Salary \$', 'Aapko bachta'], rows),
    ]);
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        Setting<double>(
          value: pkr,
          save: (v) async {
            await setPkrRate(v); // the Coins page shows money with the same rate
            if (await pkrRate() != v) return 'phone ne nahi rakha, dobara Save dabao.';
            if (mounted) setState(() => pkr = v);
            return null;
          },
          builder: (_, v, set) => Row(children: [
            const Expanded(child: Text('US\$1 = kitne Rupay', style: TextStyle(color: hkText, fontWeight: FontWeight.w700))),
            SizedBox(
              width: 110,
              child: TextField(
                controller: ctl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900),
                onChanged: (t) {
                  final r = double.tryParse(t);
                  if (r != null && r > 0) set(r);
                },
              ),
            ),
          ]),
        ),
        const Text('1,400 coins = US\$1. Host ko kamai ka 28%, agency 5%, aapko baaki. Server ka kharcha alag.',
            style: TextStyle(color: hkDim, fontSize: 12)),
        salary('Second', second),
        salary('Mehfil', mehfil),
        head('Coins - users ke liye (dono apps)'),
        table(['US\$', 'Rupay', 'Coins'], [for (final p in packs) [usd(p[0]), rs(p[0]), n(p[1])]]),
        const Text('Pehli recharge pe +20% extra gold.', style: TextStyle(color: hkDim, fontSize: 12)),
        head('Chain: Owner -> Super Reseller -> Reseller -> User  (US\$1,000 pe)'),
        table(['Kaun', 'Coins / \$1', 'Coins / \$1,000', 'Pehli kharid', 'Security'], [
          ['User', '1,400', '14,00,000', '-', '-'],
          ['Reseller', '1,610', '16,10,000', '\$300', 'nahi (abhi)'],
          ['Super reseller', '1,750', '17,50,000', '\$500', 'nahi (abhi)'],
        ]),
        const Text('Super reseller aapse \$1,000 mein 17.5 lakh leta hai, resellers ko 1,610 pe bechta hai (~9%). Reseller users ko 1,400 pe (15%). Aapko har \$1,000 pe \$1,000 pehle milte hain.',
            style: TextStyle(color: hkDim, fontSize: 12)),
        head('Rs 1,000 mein kitne coins (aapke rate se: US\$1 = Rs ${pkr.toStringAsFixed(0)})'),
        table(['Kaun', 'Coins / \$1', 'Rs 1,000 = coins'], [
          ['Super reseller', '1,750', n(1000 / pkr * 1750)],
          ['Reseller', '1,610', n(1000 / pkr * 1610)],
          ['User', '1,400', n(1000 / pkr * 1400)],
        ]),
        Text('Host: LV1 pe 20,000 coins ke gifts = Rs 700. Rs 1,000 kamane ke liye host ko lagbhag ${n(1000 / 700 * 20000)} coins ke gifts chahiye.',
            style: const TextStyle(color: hkDim, fontSize: 12)),
        head('Reseller rates (bonus)'),
        table(['Reseller deta', 'Rupay', 'Bonus', 'Kul coins', 'Aapko (sab hosts ko)', 'Aapko (koi host nahi)'], [
          for (final r in resell)
            () {
              final coins = r[0] * coinsPerUsd * (100 + r[1]) / 100;
              final cost = coins / coinsPerUsd * 0.33; // 28% host + 5% agency when all go to hosts
              return [usd(r[0]), rs(r[0]), '${r[1]}%', n(coins), '${usd(r[0] - cost)} / ${rs(r[0] - cost)}', '${usd(r[0])} / ${rs(r[0])}'];
            }(),
        ]),
        const SizedBox(height: 10),
        const Text('Asal bachat dono ke beech: kuch gifts hosts ko jaate hain, kuch aam users ko.', style: TextStyle(color: hkDim, fontSize: 12)),
        // the pictures he sends to hosts / buyers (kept in the public repo, not inside the app)
        head('Logon ko bhejne wali tasveerein'),
        for (final f in const ['Second-targets', 'Mehfil-targets', 'Second-coin-rates', 'Mehfil-coin-rates', 'Second-coins-simple', 'Mehfil-coins-simple', 'Second-salary-simple', 'Mehfil-salary-simple'])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(f.replaceAll('-', ' '), style: const TextStyle(color: hkText, fontWeight: FontWeight.w700))),
                IconButton(
                  tooltip: 'Kholo / share / save',
                  icon: const Icon(Icons.open_in_new_rounded, color: hkGreen),
                  onPressed: () => launchUrl(Uri.parse('$_posterBase$f.png'), mode: LaunchMode.externalApplication),
                ),
              ]),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network('$_posterBase$f.png',
                    errorBuilder: (_, __, ___) => const Text('Tasveer load nahi hui (internet?)', style: TextStyle(color: hkDim))),
              ),
            ]),
          ),
      ]);
}

// ------------------------------------------------------------------ coin sellers shown in the apps' Wallet
class _SellersPage extends StatefulWidget {
  final String pass;
  const _SellersPage({required this.pass});
  @override
  State<_SellersPage> createState() => _SellersPageState();
}

class _SellersPageState extends State<_SellersPage> {
  List<Map<String, dynamic>> list = [];
  String note = 'Loading...';
  final name = TextEditingController(), id = TextEditingController(), phone = TextEditingController(), extra = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    Map r = const {};
    try {
      r = await Guard.post('/ban/config', {});
    } catch (_) {}
    if (!mounted) return;
    if (r['config'] is! Map) {
      // never show an empty list as if it were the real one: saving it would take everybody out
      setState(() => note = 'Loading...');
      Future.delayed(const Duration(seconds: 4), () {
        if (mounted) _load();
      });
      return;
    }
    setState(() {
      final c = (r['config'] is Map) ? r['config'] as Map : {};
      list = ((c['sellers'] as List?) ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      note = '';
    });
  }

  Future<String?> _save(List<Map<String, dynamic>> v) async {
    final e = await AppCfg.store(widget.pass, (_) => {'sellers': v});
    if (mounted && e == null) setState(() => list = v);
    return e;
  }

  InputDecoration d(String h) => InputDecoration(hintText: h, isDense: true, filled: true, fillColor: hkPanel);

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Yahan jo resellers daaloge, Second aur Mehfil dono ke Wallet mein "Official coin sellers" mein dikhenge - WhatsApp button ke saath.',
            style: TextStyle(color: hkDim, fontSize: 12)),
        const SizedBox(height: 10),
        TextField(controller: name, style: const TextStyle(color: hkText), decoration: d('Naam (jaise Ali Coins)')),
        const SizedBox(height: 6),
        TextField(controller: id, style: const TextStyle(color: hkText), keyboardType: TextInputType.number, decoration: d('App ID')),
        const SizedBox(height: 6),
        TextField(controller: phone, style: const TextStyle(color: hkText), keyboardType: TextInputType.phone, decoration: d('Number (WhatsApp / JazzCash) jaise 03001234567')),
        const SizedBox(height: 6),
        TextField(controller: extra, style: const TextStyle(color: hkText), decoration: d('Note (jaise Super reseller · JazzCash · Easypaisa)')),
        const SizedBox(height: 8),
        // add, move up or take out as many as needed, then one Save for the list
        if (note.isNotEmpty) Text(note, style: const TextStyle(color: hkGreen)),
        if (note != 'Loading...')
          Setting<List<Map<String, dynamic>>>(
            value: list,
            save: _save,
            builder: (_, v, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.add_rounded),
                label: const Text('List mein add karo'),
                onPressed: () {
                  if (name.text.trim().isEmpty || phone.text.trim().isEmpty) {
                    setState(() => note = 'Naam aur number zaroori');
                    return;
                  }
                  setState(() => note = '');
                  set([...v, {'name': name.text.trim(), 'id': id.text.trim(), 'phone': phone.text.trim(), 'note': extra.text.trim()}]);
                  name.clear();
                  id.clear();
                  phone.clear();
                  extra.clear();
                },
              ),
              const SizedBox(height: 12),
              Text('List (${v.length}) - Save ke 1-2 minute baad apps mein', style: TextStyle(color: hkTitle, fontWeight: FontWeight.w900)),
              for (var i = 0; i < v.length; i++)
                ListTile(
                  dense: true,
                  title: Text('${v[i]['name']}  ·  ${v[i]['phone']}', style: const TextStyle(color: hkText, fontWeight: FontWeight.w700)),
                  subtitle: Text('ID ${v[i]['id'] ?? ''}  ${v[i]['note'] ?? ''}', style: const TextStyle(color: hkDim)),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(
                        tooltip: 'Upar',
                        icon: const Icon(Icons.arrow_upward_rounded, color: hkDim),
                        onPressed: i == 0 ? null : () => set([...v]..insert(i - 1, ([...v].removeAt(i)))..removeAt(i + 1))),
                    IconButton(tooltip: 'Hatao', icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent), onPressed: () => set([...v]..removeAt(i))),
                  ]),
                ),
            ]),
          ),
      ]);
}

// ------------------------------------------------------------------ hosts' salary accounts (they fill it in Me > Salary account)
class _PayoutsPage extends StatefulWidget {
  final String pass;
  const _PayoutsPage({required this.pass});
  @override
  State<_PayoutsPage> createState() => _PayoutsPageState();
}

class _PayoutsPageState extends State<_PayoutsPage> {
  Map m = {};
  String note = 'Loading...';
  @override
  void initState() {
    super.initState();
    Guard.post('/ban/payouts', {'pass': widget.pass}).then((r) {
      if (!mounted) return;
      setState(() {
        m = (r['payouts'] is Map) ? r['payouts'] as Map : {};
        note = r['ok'] == true ? (m.isEmpty ? 'Abhi kisi host ne account nahi diya' : '') : 'Error: ${r['error'] ?? r}';
      });
    });
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        if (note.isNotEmpty) Text(note, style: const TextStyle(color: hkDim)),
        for (final e in m.entries)
          ListTile(
            title: Text('ID ${e.key}  ·  ${(e.value as Map)['name'] ?? ''}', style: const TextStyle(color: hkText, fontWeight: FontWeight.w800)),
            subtitle: Text('${e.value['method']}: ${e.value['account']}\n${e.value['holder'] ?? ''}', style: const TextStyle(color: hkGreen)),
            isThreeLine: true,
            trailing: IconButton(
              icon: const Icon(Icons.copy_rounded, color: hkDim),
              onPressed: () => Clipboard.setData(ClipboardData(text: '${e.value['account']}')),
            ),
          ),
      ]);
}

// ------------------------------------------------------------------ account delete requests (Play Store rule)
class _DelReqPage extends StatefulWidget {
  final String pass;
  const _DelReqPage({required this.pass});
  @override
  State<_DelReqPage> createState() => _DelReqPageState();
}

class _DelReqPageState extends State<_DelReqPage> {
  List l = [];
  String note = 'Loading...';
  @override
  void initState() {
    super.initState();
    Guard.post('/ban/delreqs', {'pass': widget.pass}).then((r) {
      if (!mounted) return;
      setState(() {
        l = (r['list'] as List?) ?? [];
        note = r['ok'] == true ? (l.isEmpty ? 'Koi request nahi' : '') : 'Error: ${r['error'] ?? r}';
      });
    });
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Page: shutup.hness028.workers.dev/delete-account  ·  30 din ke andar delete karna hai', style: TextStyle(color: hkDim, fontSize: 12)),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note, style: const TextStyle(color: hkDim))),
        for (final x in l)
          ListTile(
            title: Text('${(x as Map)['kind']}  ·  ${x['app']}  ·  ID ${x['id']}', style: const TextStyle(color: hkText, fontWeight: FontWeight.w800)),
            subtitle: Text('${x['contact']}\n${x['note'] ?? ''}  ${_when((x['at'] as num?)?.toInt() ?? 0)}', style: const TextStyle(color: hkGreen)),
            isThreeLine: true,
          ),
      ]);
}

// ------------------------------------------------------------------ home
class ControlHome extends StatelessWidget {
  final String pass;
  const ControlHome({super.key, required this.pass});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: ctlApp,
        builder: (_, app, __) {
          void open(String t, Widget w) => Navigator.push(
              context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text('$t · ${_appName(app)}')), body: w)));
          Widget tile(IconData ic, Color c, String t, String sub, VoidCallback go) => Card(
                color: hkPanel,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: ListTile(
                  leading: CircleAvatar(radius: 22, backgroundColor: c, child: Icon(ic, color: Colors.white)),
                  title: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, color: hkText)),
                  subtitle: Text(sub, style: const TextStyle(color: hkDim)),
                  trailing: const Icon(Icons.chevron_right_rounded, color: hkDim),
                  onTap: go,
                ),
              );
          FocusManager.instance.primaryFocus?.unfocus(); // a keyboard left open must not eat half the screen
          return Scaffold(
            resizeToAvoidBottomInset: false, // home has no typing: always use the full screen
            appBar: AppBar(title: const Text('> SHUT_UP://control_', style: TextStyle(fontWeight: FontWeight.w900, color: hkGreen))),
            body: ListView(padding: const EdgeInsets.all(14), children: [
              // app switch
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'second', label: Text('Second'), icon: Icon(Icons.mic_rounded)),
                  ButtonSegment(value: 'mehfil', label: Text('Mehfil'), icon: Icon(Icons.celebration_rounded)),
                  ButtonSegment(value: 'shutup', label: Text('ShutUp'), icon: Icon(Icons.smart_toy_rounded)),
                ],
                selected: {app},
                onSelectionChanged: (s) => _setApp(s.first),
              ),
              const SizedBox(height: 12),
              if (app == 'shutup') ...[
                tile(Icons.admin_panel_settings_rounded, const Color(0xFF7B4DFF), 'ShutUp admin panel', 'Plans, users and everything of the ShutUp app',
                    () => open('Admin panel', const _Web('https://shutup.hness028.workers.dev/panel'))),
                tile(Icons.download_rounded, const Color(0xFF2E9E6B), 'ShutUp download page', 'What users see when they get ShutUp',
                    () => open('Download page', const _Web('https://shutup.hness028.workers.dev/'))),
                tile(Icons.android_rounded, const Color(0xFF3B82F6), 'Install newest ShutUp', 'Direct APK',
                    () => launchUrl(Uri.parse('https://shutup.hness028.workers.dev/apk'), mode: LaunchMode.externalApplication)),
                tile(Icons.build_circle_rounded, const Color(0xFF64748B), 'ShutUp builds', 'GitHub Actions of the ShutUp app',
                    () => launchUrl(Uri.parse('https://github.com/hness028-blip/Affi/actions'), mode: LaunchMode.externalApplication)),
              ] else ...[
              // PINNED: the newest Second app, always the latest build (open = install, long press = copy link)
              GestureDetector(
                onLongPress: () {
                  Clipboard.setData(const ClipboardData(text: 'https://shutup.hness028.workers.dev/second/apk'));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Second link copied')));
                },
                child: tile(Icons.push_pin_rounded, const Color(0xFFFFC93C), 'Second - newest update (pinned)',
                    'https://shutup.hness028.workers.dev/second/apk  -  tap to install, hold to copy',
                    () => launchUrl(Uri.parse('https://shutup.hness028.workers.dev/second/apk'), mode: LaunchMode.externalApplication)),
              ),
              _Stats(key: ValueKey(app)),
              const SizedBox(height: 12),
              Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text('GIVE: COINS, VIP, BADGES, POWERS', style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900, letterSpacing: 1))),
              tile(Icons.monetization_on_rounded, const Color(0xFFE0A100), 'Coins bhejo / wapas lo', 'User ke wallet mein ya Reseller ke stock mein',
                  () => open('Coins', CoinsPage(pass: pass))),
              tile(Icons.admin_panel_settings_rounded, const Color(0xFFE0A100), 'Owner tools', 'Coins, power, VIP, block, resellers, salary, app control, staff',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerHubPage()))),
              Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text('AGENCIES, BDs, RESELLERS, SALARY', style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900, letterSpacing: 1))),
              tile(Icons.storefront_rounded, const Color(0xFFFF8A00), 'Resellers & Super resellers', 'Stock, PIN, freeze; "Make SUPER" - super apne resellers ko stock de sakta hai',
                  () => open('Resellers', ResellerTab(pass: pass))),
              tile(Icons.workspace_premium_rounded, const Color(0xFF9B3CFF), 'VIP resellers', 'Kuch logon ko VIP/SVIP stock do - woh aage users ko dein',
                  () => open('VIP resellers', VipResellerPage(pass: pass))),
              tile(Icons.campaign_rounded, const Color(0xFF25D366), 'Coin sellers (app mein ad)', 'Reseller ka naam, ID, JazzCash / WhatsApp number - Wallet mein sab ko dikhta hai',
                  () => open('Coin sellers', _SellersPage(pass: pass))),
              tile(Icons.account_balance_rounded, const Color(0xFF3B82F6), 'Salary accounts (hosts)', 'Har host ne salary ke liye kaunsa JazzCash / Easypaisa / bank / USDT diya',
                  () => open('Salary accounts', _PayoutsPage(pass: pass))),
              tile(Icons.request_quote_rounded, const Color(0xFFE0A100), 'Salary & coin rates', 'Host targets, salary, coin prices, reseller bonus - US\$ aur Rupay, aapka munafa',
                  () => open('Salary & coin rates', const _RatesPage())),
              tile(Icons.receipt_long_rounded, const Color(0xFF2E9E6B), 'Hisaab / History', 'Kis ne kitne coins diye / liye, resellers ka poora log, totals',
                  () => open('Hisaab', _HisaabPage(pass: pass))),
              Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text('SECURITY: BLOCKS, ID CHECK', style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900, letterSpacing: 1))),
              tile(Icons.manage_search_rounded, const Color(0xFFEF4444), 'Find blocks by ID', 'ID likho: har room / app / phone block, har ek ka Unblock',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockFinderPage()))),
              tile(Icons.block_rounded, const Color(0xFFEF4444), 'All blocks', 'Har room ke kick / blacklist / mic off + poori app ke stops, Unblock ke saath',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AllBlocksPage()))),
              tile(Icons.admin_panel_settings_rounded, const Color(0xFF8B5CF6), 'Room powers & blocks', 'Kaun kis room mein admin / supervisor / blacklist - date aur time',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RoomPowersPage()))),
              tile(Icons.support_agent_rounded, const Color(0xFF2476E0), 'Complaints', 'Official ko bheji gayi shikayatein',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ComplaintsPage()))),
              tile(Icons.flag_rounded, const Color(0xFFFF8A00), 'Reports inbox', 'Users ki shikayatein',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsPage()))),
              tile(Icons.history_rounded, const Color(0xFF64748B), 'Admin actions log', 'Kis ne kis ko kick / mute / block kiya, kab, kahan',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ModLogPage()))),
              tile(Icons.people_alt_rounded, const Color(0xFF3B82F6), 'Users', 'Sab IDs: naam, gold, VIP, login type - search bhi',
                  () => open('Users', const _UsersPage())),
              tile(Icons.alternate_email_rounded, const Color(0xFFEA4335), 'Gmail & IDs', 'Har Gmail par kitni IDs bani - ID, naam, phone, city + Send email (sirf aap ko)',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GmailIdsPage()))),
              tile(Icons.no_photography_rounded, const Color(0xFFE04848), 'Dirty pictures', 'Kis ID ne gandi picture bhejni chahi',
                  () => open('Dirty pictures', const PicReportsPage())),
              tile(Icons.forum_rounded, const Color(0xFF0EA5E9), 'Check chats', 'Complaint wali ID ke PM parho',
                  () => open('Check chats', const ChatCheckPage())),
              tile(Icons.person_remove_rounded, const Color(0xFFEF4444), 'Delete requests (Play Store)', 'Log jo /delete-account form se account delete ya sawal bhejte hain',
                  () => open('Delete requests', _DelReqPage(pass: pass))),
              Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6), child: Text('APP: LIVE, ROOMS, UPDATES', style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900, letterSpacing: 1))),
              tile(Icons.monitor_heart_rounded, const Color(0xFF16A34A), 'System check', 'Servers live test + apps ke masle, saaf zubaan mein',
                  () => open('System check', HealthPage(pass: pass))),
              tile(Icons.insights_rounded, const Color(0xFF16A34A), 'Live dashboard', 'Abhi kitne log online, kaunse rooms bhare hain',
                  () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LiveDashboardPage()))),
              tile(Icons.meeting_room_rounded, const Color(0xFF8B5CF6), 'Rooms', 'Sab rooms, owner, level, lock',
                  () => open('Rooms', const _RoomsPage())),
              tile(Icons.system_update_rounded, const Color(0xFFFF5A8A), 'Updates', 'Newest builds; send the update to every phone now; share install links',
                  () => open('Updates', _UpdatesPage(pass: pass))),
              tile(Icons.link_rounded, const Color(0xFF64748B), 'Links', 'Downloads, Firebase, Cloudflare, GitHub, Agora - sab',
                  () => open('Links', const _LinksPage())),
              ],
            ]),
          );
        },
      );
}

String _appName(String a) => a == 'mehfil' ? 'Mehfil' : (a == 'shutup' ? 'ShutUp' : 'Second');

// ------------------------------------------------------------------ numbers
class _Stats extends StatefulWidget {
  const _Stats({super.key});
  @override
  State<_Stats> createState() => _StatsState();
}

class _StatsState extends State<_Stats> {
  final Map<String, String> n = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final dayAgo = Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 1)));
    final q = <String, Query<Map<String, dynamic>>>{
      'Users': Cloud.db.collection('users'),
      'Rooms': Cloud.db.collection('rooms'),
      'Lives': Cloud.db.collection('lives'),
      'Reports': Cloud.db.collection('pic_reports'),
      'PM chats': Cloud.db.collection('chats'),
      'Chats 24h': Cloud.db.collection('chats').where('at', isGreaterThan: dayAgo),
    };
    for (final e in q.entries) {
      try {
        final c = await e.value.count().get();
        n[e.key] = '${c.count ?? 0}';
      } catch (_) {
        n[e.key] = '-';
      }
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final k in ['Users', 'Rooms', 'Lives', 'PM chats', 'Chats 24h', 'Reports'])
          Container(
            width: (MediaQuery.of(context).size.width - 28 - 16) / 3,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: hkPanel, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              Text(n[k] ?? '...', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: hkGreen)),
              Text(k, style: const TextStyle(color: hkDim, fontSize: 12)),
            ]),
          ),
      ]);
}

// ------------------------------------------------------------------ users
class _UsersPage extends StatefulWidget {
  const _UsersPage();
  @override
  State<_UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<_UsersPage> {
  final q = TextEditingController();
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs = [];
  bool busy = true;
  String sort = 'gold';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => busy = true);
    final t = q.text.trim();
    try {
      final col = Cloud.db.collection('users');
      if (t.isEmpty) {
        docs = (await col.orderBy(sort, descending: true).limit(300).get()).docs;
      } else {
        // ID (pretty ID) or name
        // the 6-digit ID is 'shortId' on the user (and ids/<ID> points to the login); also pretty ID and name
        final s0 = await col.where('shortId', isEqualTo: t).limit(5).get();
        final a = await col.where('prettyId', isEqualTo: t).limit(20).get();
        final b = await col.where('name', isEqualTo: t).limit(20).get();
        final c = await col.doc(t).get();
        docs = [...s0.docs, ...a.docs.where((d) => s0.docs.every((x) => x.id != d.id)), ...b.docs];
        if (docs.isEmpty) {
          try {
            final idDoc = await Cloud.db.collection('ids').doc(t).get();
            final au = (idDoc.data()?['uid'] ?? '').toString();
            if (au.isNotEmpty) docs.addAll((await col.where(FieldPath.documentId, isEqualTo: au).get()).docs);
          } catch (_) {}
        }
        if (c.exists && docs.every((d) => d.id != c.id)) {
          final one = await col.where(FieldPath.documentId, isEqualTo: t).get();
          docs.addAll(one.docs);
        }
      }
    } catch (e) {
      docs = [];
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: q,
                style: const TextStyle(color: hkText),
                decoration: const InputDecoration(hintText: 'ID ya naam (khali = sab)', isDense: true, filled: true, fillColor: hkPanel),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: _load, child: const Text('Search')),
          ]),
        ),
        Row(children: [
          const SizedBox(width: 12),
          const Text('Sort:', style: TextStyle(color: hkDim)),
          for (final s in ['gold', 'vip', 'svip'])
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: ChoiceChip(
                label: Text(s.toUpperCase()),
                selected: sort == s,
                onSelected: (_) {
                  sort = s;
                  _load();
                },
              ),
            ),
        ]),
        Expanded(
          child: busy
              ? const Center(child: CircularProgressIndicator())
              : docs.isEmpty
                  ? const Center(child: Text('Kuch nahi mila', style: TextStyle(color: hkDim)))
                  : ListView.builder(
                      itemCount: docs.length,
                      itemBuilder: (_, i) {
                        final d = docs[i].data();
                        return ListTile(
                          leading: CircleAvatar(
                              backgroundColor: hkPanel,
                              child: Text(((d['name'] ?? '?').toString().isEmpty ? '?' : (d['name'] ?? '?').toString()[0]))),
                          title: Text('${d['name'] ?? '(no name)'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'ID ${(d['prettyId'] ?? '').toString().isNotEmpty ? d['prettyId'] : (d['shortId'] ?? docs[i].id)}  ·  gold ${d['gold'] ?? 0}  ·  VIP ${d['vip'] ?? 0} / SVIP ${d['svip'] ?? 0}',
                              style: const TextStyle(color: hkDim, fontSize: 12)),
                          onTap: () => Navigator.push(
                              context, MaterialPageRoute(builder: (_) => _UserPage(id: docs[i].id, data: d))),
                        );
                      },
                    ),
        ),
      ]);
}

class _UserPage extends StatelessWidget {
  final String id;
  final Map<String, dynamic> data;
  const _UserPage({required this.id, required this.data});

  @override
  Widget build(BuildContext context) {
    final keys = data.keys.where((k) => !{'pic', 'thumb', 'photo', 'rpic'}.contains(k)).toList()..sort();
    final sid = (data['prettyId'] ?? '').toString().isNotEmpty ? data['prettyId'].toString() : (data['shortId'] ?? id).toString();
    return Scaffold(
      appBar: AppBar(title: Text('${data['name'] ?? ''} · ID $sid')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton.icon(
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copy ID'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: sid));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ID copied')));
            },
          ),
          // give this user a VIP / SVIP level (30 days) or remove it
          FilledButton.icon(
            icon: const Icon(Icons.workspace_premium_rounded),
            label: const Text('VIP / SVIP do'),
            onPressed: () => showVipPicker(context, sid),
          ),
          // owner: block this ID for ever (and all its phones) and delete its rooms
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
            icon: const Icon(Icons.person_remove_rounded),
            label: const Text('Delete ID'),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text('Delete ID $sid?'),
                  content: const Text('This ID and all its phones are blocked for ever, and its rooms are deleted. (Unblock later from Owner tools.)'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('No')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
                  ],
                ),
              );
              if (ok != true) return;
              final p = (await SharedPreferences.getInstance()).getString('ownerPass') ?? '';
              final r1 = await Guard.post('/ban/set', {'pass': p, 'id': sid, 'devices': true, 'on': true});
              final short = (data['shortId'] ?? '').toString();
              if (short.isNotEmpty && short != sid) await Guard.post('/ban/set', {'pass': p, 'id': short, 'devices': true, 'on': true});
              var rooms = 0;
              try {
                final q = await Cloud.db.collection('rooms').where('ownerId', isEqualTo: id).get();
                for (final x in q.docs) {
                  await x.reference.delete();
                  rooms++;
                }
              } catch (_) {}
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(r1['ok'] == true ? 'ID $sid deleted (blocked + ${r1['devices'] ?? 0} phones), $rooms room(s) removed' : 'Error: ${r1['error'] ?? r1}')));
              }
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.forum_rounded),
            label: const Text('PM check'),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        Scaffold(appBar: AppBar(title: Text('Chats of $sid')), body: ChatCheckPage(startId: sid)))),
          ),
        ]),
        const SizedBox(height: 10),
        for (final k in keys)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 120, child: Text(k, style: const TextStyle(color: hkDim))),
              Expanded(child: SelectableText(_show(data[k]), style: const TextStyle(color: hkText))),
            ]),
          ),
      ]),
    );
  }
}

String _show(dynamic v) {
  if (v is Timestamp) return v.toDate().toString().substring(0, 16);
  final s = v.toString();
  return s.length > 300 ? '${s.substring(0, 300)}...' : s;
}

// ------------------------------------------------------------------ rooms
class _RoomsPage extends StatelessWidget {
  const _RoomsPage();
  @override
  Widget build(BuildContext context) => FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
        future: Cloud.db.collection('rooms').limit(300).get(),
        builder: (_, s) {
          if (s.hasError) return Center(child: Text('${s.error}', style: const TextStyle(color: hkDim)));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Koi room nahi', style: TextStyle(color: hkDim)));
          return ListView(children: [
            for (final d in docs)
              ListTile(
                leading: Icon((d.data()['pin'] ?? '').toString().isNotEmpty ? Icons.lock_rounded : Icons.meeting_room_rounded,
                    color: hkGreen),
                title: Text('${d.data()['title'] ?? 'Room'}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                    'Room ID ${d.data()['sid'] ?? d.id}  ·  owner ${d.data()['ownerName'] ?? d.data()['ownerId'] ?? ''}  ·  admins ${((d.data()['admins'] as List?) ?? const []).length}',
                    style: const TextStyle(color: hkDim, fontSize: 12)),
                onTap: () => _roomActions(context, d),
              ),
          ]);
        },
      );
}

/// owner: everything he can do to any room
void _roomActions(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> d) {
  final r = d.reference;
  void done(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  // fast: deletes in batches of up to 400 (one by one took minutes on a busy room and looked like nothing happened)
  Future<void> wipe(String col) async {
    for (var round = 0; round < 10; round++) {
      final q = await r.collection(col).limit(400).get().catchError((_) => null);
      if (q == null || q.docs.isEmpty) return;
      final b = Cloud.db.batch();
      for (final x in q.docs) {
        b.delete(x.reference);
      }
      await b.commit().catchError((_) {});
      if (q.docs.length < 400) return;
    }
  }

  showModalBottomSheet(
    context: context,
    backgroundColor: hkPanel,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(title: Text('${d.data()['title'] ?? 'Room'}  ·  ID ${d.data()['sid'] ?? d.id}', style: const TextStyle(fontWeight: FontWeight.w800))),
        ListTile(leading: const Icon(Icons.info_outline_rounded), title: const Text('Details'), onTap: () {
          Navigator.pop(c);
          Navigator.push(context, MaterialPageRoute(builder: (_) => _UserPage(id: d.id, data: d.data())));
        }),
        ListTile(leading: const Icon(Icons.lock_open_rounded), title: const Text('Unlock room (remove PIN)'), onTap: () {
          Navigator.pop(c);
          r.update({'pin': '', 'lockType': ''}).then((_) => done('Room unlocked')).catchError((e) => done('$e'));
        }),
        ListTile(leading: const Icon(Icons.mic_off_rounded), title: const Text('Everyone off the mics'), onTap: () async {
          Navigator.pop(c);
          await wipe('seats');
          done('All mics cleared');
        }),
        ListTile(leading: const Icon(Icons.cleaning_services_rounded), title: const Text('Clear room chat (all messages)'), onTap: () async {
          Navigator.pop(c);
          await r.update({'chatClear': FieldValue.serverTimestamp()}).catchError((_) {});
          await wipe('messages');
          done('Chat cleared');
        }),
        ListTile(
          leading: const Icon(Icons.delete_forever_rounded, color: Color(0xFFFF6B6B)),
          title: const Text('Delete room', style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w800)),
          onTap: () async {
            Navigator.pop(c);
            final ok = await showDialog<bool>(
              context: context,
              builder: (x) => AlertDialog(
                title: const Text('Delete this room for ever?'),
                content: Text('${d.data()['title'] ?? 'Room'} (ID ${d.data()['sid'] ?? d.id}) - everyone inside is sent out.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('No')),
                  TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Delete')),
                ],
              ),
            );
            if (ok != true) return;
            // the room goes first (gone for everyone at once), then its mics / people / chat are cleaned up
            try {
              await r.delete().timeout(const Duration(seconds: 15));
              done('Room deleted');
            } catch (e) {
              done('Room NOT deleted: $e');
              return;
            }
            for (final col in ['seats', 'here', 'messages']) {
              unawaited(wipe(col));
            }
          },
        ),
      ]),
    ),
  );
}

// ------------------------------------------------------------------ hisaab (coin history)
class _HisaabPage extends StatefulWidget {
  final String pass;
  const _HisaabPage({required this.pass});
  @override
  State<_HisaabPage> createState() => _HisaabPageState();
}

class _HisaabPageState extends State<_HisaabPage> {
  List log = [], goldlog = [], rs = [];
  String note = 'Loading...', filter = '';
  double pkr = 285; // his rupee rate (Salary & coin rates page)

  @override
  void initState() {
    super.initState();
    pkrRate().then((v) {
      if (mounted) setState(() => pkr = v);
    });
    _load();
  }

  Future<void> _load() async {
    final r = await Guard.post('/ban/rall', {'pass': widget.pass});
    if (!mounted) return;
    setState(() {
      if (r['ok'] == true) {
        rs = (r['resellers'] as List?) ?? [];
        log = (r['log'] as List?) ?? [];
        goldlog = (r['goldlog'] as List?) ?? [];
        note = '';
      } else {
        note = (r['error'] ?? 'error').toString();
      }
    });
  }

  int _sum(List l) => l.fold<int>(0, (a, x) => a + (((x as Map)['n'] as num?)?.toInt() ?? 0));

  @override
  Widget build(BuildContext context) {
    bool hit(Map x) =>
        filter.isEmpty || x['rid'].toString() == filter || x['to'].toString() == filter || x['id'].toString() == filter;
    final l1 = log.where((x) => hit(x as Map)).toList(), l2 = goldlog.where((x) => hit(x as Map)).toList();
    final now = DateTime.now().millisecondsSinceEpoch;
    int since(List l, int ms) =>
        _sum(l.where((x) => (((x as Map)['at'] as num?)?.toInt() ?? 0) > now - ms).toList());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(12), children: [
        if (note.isNotEmpty) Text(note, style: const TextStyle(color: hkDim)),
        TextField(
          style: const TextStyle(color: hkText),
          decoration: const InputDecoration(hintText: 'Sirf is ID ka hisaab (khali = sab)', isDense: true, filled: true, fillColor: hkPanel),
          onChanged: (v) => setState(() => filter = v.trim()),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _box('Resellers ne diye (aaj)', since(l1, 86400000)),
          _box('Resellers ne diye (7 din)', since(l1, 7 * 86400000)),
          _box('Resellers ne diye (sab)', _sum(l1)),
          _box('Owner ne diye (aaj)', since(l2, 86400000)),
          _box('Owner ne diye (7 din)', since(l2, 7 * 86400000)),
          _box('Owner ne diye (sab)', _sum(l2)),
        ]),
        const SizedBox(height: 6),
        Text('Sab milake: ${_k(_sum(l1) + _sum(l2))} gold = ${coinMoney(_sum(l1) + _sum(l2), pkr)}   (US\$1 = Rs ${pkr.toStringAsFixed(0)})',
            style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900)),
        const SizedBox(height: 14),
        Text('Resellers (${rs.length})', style: const TextStyle(fontWeight: FontWeight.w900, color: hkGreen)),
        for (final x in rs)
          ListTile(
            dense: true,
            title: Text('ID ${(x as Map)['rid'] ?? x['id'] ?? ''}  ·  stock ${x['stock'] ?? x['gold'] ?? 0}'),
            subtitle: Text('${x['name'] ?? ''} ${x['frozen'] == true ? '· FROZEN' : ''}', style: const TextStyle(color: hkDim)),
          ),
        const SizedBox(height: 10),
        Text('Reseller -> user (${l1.length})', style: const TextStyle(fontWeight: FontWeight.w900, color: hkGreen)),
        for (final x in l1.take(300))
          ListTile(
            dense: true,
            title: Text('${(x as Map)['rid']} -> ${x['to']} : ${x['n']} gold'),
            subtitle: Text('${coinMoney(((x['n'] as num?) ?? 0).toInt(), pkr)}  ·  ${_when((x['at'] as num?)?.toInt() ?? 0)}  ${x['note'] ?? ''}',
                style: const TextStyle(color: hkDim)),
          ),
        const SizedBox(height: 10),
        Text('Owner -> user (${l2.length})', style: const TextStyle(fontWeight: FontWeight.w900, color: hkGreen)),
        for (final x in l2.take(300))
          ListTile(
            dense: true,
            title: Text('To ${(x as Map)['id']} : ${x['n']} gold'),
            subtitle: Text('${coinMoney(((x['n'] as num?) ?? 0).toInt(), pkr)}  ·  ${_when((x['at'] as num?)?.toInt() ?? 0)}',
                style: const TextStyle(color: hkDim)),
          ),
      ]),
    );
  }

  Widget _box(String t, int v) => Container(
        width: (MediaQuery.of(context).size.width - 24 - 16) / 3,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: hkPanel, borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Text(_k(v), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: hkGreen)),
          // the money these coins are worth, at his rate
          Text(coinMoney(v, pkr), textAlign: TextAlign.center, style: const TextStyle(color: hkText, fontSize: 10.5, fontWeight: FontWeight.w700)),
          Text(t, textAlign: TextAlign.center, style: const TextStyle(color: hkDim, fontSize: 11)),
        ]),
      );
}

String _k(int v) => v >= 1000000 ? '${(v / 1000000).toStringAsFixed(1)}M' : (v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}K' : '$v');

String _when(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day}/${d.month}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

// ------------------------------------------------------------------ links
class _LinksPage extends StatelessWidget {
  const _LinksPage();
  static const links = [
    ['— Play Store —', ''],
    ['Privacy policy (Play Console mein daalo)', 'https://shutup.hness028.workers.dev/privacy'],
    ['Delete account page (Play Console mein daalo)', 'https://shutup.hness028.workers.dev/delete-account'],
    ['Play Store files (Second.aab / Mehfil.aab)', 'https://github.com/hness028-blip/Second-app/releases'],
    ['— Salary & coin papers —', ''],
    ['Host salary paper (aapka poora hisaab)', 'https://claude.ai/artifact/MioMKL6ijWyohVvwGuygB1'],
    ['Host salary sheet (calculator)', 'https://claude.ai/artifact/RvezJJxGTQR4W9zmhgSqkE'],
    ['Pictures folder (salary + coins)', 'https://github.com/hness028-blip/Second-app/tree/main/posters'],
    ['— Download links (give to users) —', ''],
    ['Server health (all apps, live)', 'https://shutup.hness028.workers.dev/health'],
    ['SHUT UP Control (direct APK, only you)', 'https://shutup.hness028.workers.dev/control/apk'],
    ['Second (direct APK)', 'https://shutup.hness028.workers.dev/second/apk'],
    ['Second download page', 'https://shutup.hness028.workers.dev/second'],
    ['Second for old phones', 'https://shutup.hness028.workers.dev/second/old'],
    ['Mehfil (direct APK)', 'https://shutup.hness028.workers.dev/mehfil/apk'],
    ['Mehfil download page', 'https://shutup.hness028.workers.dev/mehfil'],
    ['ShutUp (direct APK)', 'https://shutup.hness028.workers.dev/apk'],
    ['ShutUp page', 'https://shutup.hness028.workers.dev/'],
    ['SHUT UP Control (this app)', 'https://shutup.hness028.workers.dev/control/apk'],
    ['— Admin panels —', ''],
    ['ShutUp admin panel', 'https://shutup.hness028.workers.dev/panel'],
    ['Voice chat admin', 'https://voicechat.hness028.workers.dev/admin'],
    ['— Firebase (logins + database) —', ''],
    ['Firebase project', 'https://console.firebase.google.com/project/second-641ea/overview'],
    ['Firebase users (logins)', 'https://console.firebase.google.com/project/second-641ea/authentication/users'],
    ['Firebase login methods (Google / phone)', 'https://console.firebase.google.com/project/second-641ea/authentication/providers'],
    ['Firebase SMS regions', 'https://console.firebase.google.com/project/second-641ea/authentication/settings'],
    ['Firebase database', 'https://console.firebase.google.com/project/second-641ea/firestore'],
    ['Firebase database rules', 'https://console.firebase.google.com/project/second-641ea/firestore/rules'],
    ['Firebase usage & billing', 'https://console.firebase.google.com/project/second-641ea/usage'],
    ['Firebase app settings (SHA, google-services)', 'https://console.firebase.google.com/project/second-641ea/settings/general'],
    ['— Servers (Cloudflare) —', ''],
    ['Cloudflare dashboard', 'https://dash.cloudflare.com/'],
    ['Cloudflare workers (all servers)', 'https://dash.cloudflare.com/?to=/:account/workers-and-pages'],
    ['Cloudflare KV (coins / bans data)', 'https://dash.cloudflare.com/?to=/:account/workers/kv/namespaces'],
    ['Cloudflare usage (daily limits)', 'https://dash.cloudflare.com/?to=/:account/workers/plans'],
    ['Cloudflare billing', 'https://dash.cloudflare.com/?to=/:account/billing'],
    ['Server: shutup (downloads, coins, bans)', 'https://shutup.hness028.workers.dev/'],
    ['Server: voicechat (voice tokens)', 'https://voicechat.hness028.workers.dev/'],
    ['Server: second-ai (AI, picture check)', 'https://second-ai.hness028.workers.dev/'],
    ['— Agora (voice / video) —', ''],
    ['Agora console', 'https://console.agora.io/'],
    ['Agora usage (minutes)', 'https://console.agora.io/usage'],
    ['Agora billing', 'https://console.agora.io/finance/billing'],
    ['Agora projects / App ID', 'https://console.agora.io/projects'],
    ['— Google Cloud (Firebase billing) —', ''],
    ['Google Cloud billing', 'https://console.cloud.google.com/billing'],
    ['Firebase plan (Spark / Blaze)', 'https://console.firebase.google.com/project/second-641ea/usage/details'],
    ['Google Cloud API keys', 'https://console.cloud.google.com/apis/credentials?project=second-641ea'],
    ['Google Cloud quotas', 'https://console.cloud.google.com/iam-admin/quotas?project=second-641ea'],
    ['— AI (Claude API for second-ai) —', ''],
    ['Claude API console', 'https://console.anthropic.com/'],
    ['Claude API keys', 'https://console.anthropic.com/settings/keys'],
    ['Claude API billing', 'https://console.anthropic.com/settings/billing'],
    ['Claude API usage', 'https://console.anthropic.com/usage'],
    ['— Builds / code (GitHub) —', ''],
    ['Second + Mehfil + Control code (GitHub)', 'https://github.com/hness028-blip/Second-app'],
    ['Builds (GitHub Actions)', 'https://github.com/hness028-blip/Second-app/actions'],
    ['All APKs (GitHub Releases)', 'https://github.com/hness028-blip/Second-app/releases'],
    ['ShutUp / AFFI code + servers (GitHub)', 'https://github.com/hness028-blip/Affi'],
    ['ShutUp builds + server deploys', 'https://github.com/hness028-blip/Affi/actions'],
    ['ShutUp APKs (GitHub Releases)', 'https://github.com/hness028-blip/Affi/releases'],
    ['Second-app secrets (KS_PASS, CF_API_TOKEN)', 'https://github.com/hness028-blip/Second-app/settings/secrets/actions'],
    ['Second-app settings (public/private)', 'https://github.com/hness028-blip/Second-app/settings'],
    ['Affi settings (public/private)', 'https://github.com/hness028-blip/Affi/settings'],
    ['Server deploy runs (shutup worker)', 'https://github.com/hness028-blip/Second-app/actions/workflows/deploy-worker.yml'],
    ['Mehfil build (run by hand: Run workflow)', 'https://github.com/hness028-blip/Second-app/actions/workflows/build-mehfil.yml'],
    ['Old private repo (Second-)', 'https://github.com/hness028-blip/Second-'],
    ['Old voice chat app (GitHub)', 'https://github.com/hness028-blip/Voice-chat-app'],
    ['GitHub billing', 'https://github.com/settings/billing'],
    ['GitHub Actions minutes / budget', 'https://github.com/settings/billing/budgets'],
    ['GitHub tokens', 'https://github.com/settings/personal-access-tokens'],
    ['Cloudflare API tokens', 'https://dash.cloudflare.com/profile/api-tokens'],
    ['— Store / accounts —', ''],
    ['Google Play Console', 'https://play.google.com/console'],
    ['Google Search Console', 'https://search.google.com/search-console/welcome'],
    ['Facebook developers (apps)', 'https://developers.facebook.com/apps'],
  ];
  @override
  Widget build(BuildContext context) => ListView(children: [
        for (final l in links)
          if (l[1].isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(l[0], style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900)),
            )
          else
          ListTile(
            leading: const Icon(Icons.open_in_new_rounded, color: hkGreen),
            title: Text(l[0], style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(l[1], style: const TextStyle(color: hkDim, fontSize: 12)),
            onTap: () => launchUrl(Uri.parse(l[1]), mode: LaunchMode.externalApplication),
            onLongPress: () => Clipboard.setData(ClipboardData(text: l[1])),
            // copy or send (WhatsApp) without opening the site
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 20, color: Colors.white70),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: l[1]));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copy ho gaya')));
                },
              ),
              IconButton(
                icon: const Icon(Icons.send_rounded, size: 20, color: Color(0xFF25D366)),
                onPressed: () => launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(l[1])}'),
                    mode: LaunchMode.externalApplication),
              ),
            ]),
          ),
      ]);
}


/// a web page inside Control (ShutUp admin panel etc.)
class _Web extends StatefulWidget {
  final String url;
  const _Web(this.url);
  @override
  State<_Web> createState() => _WebState();
}

class _WebState extends State<_Web> {
  late final WebViewController c = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..loadRequest(Uri.parse(widget.url));
  @override
  Widget build(BuildContext context) => WebViewWidget(controller: c);
}


/// Updates: newest build of every app, push it to every phone now (the update box opens at once,
/// people tap Install), and the direct install links to share (no page, straight APK).
class _UpdatesPage extends StatefulWidget {
  final String pass;
  const _UpdatesPage({required this.pass});
  @override
  State<_UpdatesPage> createState() => _UpdatesPageState();
}

class _UpdatesPageState extends State<_UpdatesPage> {
  static const base = 'https://shutup.hness028.workers.dev';
  final b = <String, int>{};
  String note = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<int> _ver(String path) async {
    try {
      final c = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final req = await c.getUrl(Uri.parse('$base$path?t=${DateTime.now().millisecondsSinceEpoch}'));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final t = (await res.transform(const SystemEncoding().decoder).join()).trim();
      c.close();
      return int.tryParse(t) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _load() async {
    final r = await Future.wait([_ver('/second/version'), _ver('/mehfil/version'), _ver('/control/version')]);
    if (!mounted) return;
    setState(() {
      b['Second'] = r[0];
      b['Mehfil'] = r[1];
      b['Control'] = r[2];
    });
  }

  Future<void> _pushAll() async {
    final top = [b['Second'] ?? 0, b['Mehfil'] ?? 0].reduce((x, y) => x > y ? x : y);
    final r = await Guard.post('/ban/setconfig', {'pass': widget.pass, 'config': {'updateNow': top, 'updateSecond': b['Second'] ?? 0, 'updateMehfil': b['Mehfil'] ?? 0}});
    if (!mounted) return;
    setState(() => note = r['ok'] == true
        ? 'Sent - every phone gets the update box within ~3 minutes (they tap Update, then Install)'
        : 'Not sent: ${r['error'] ?? 'error'}');
  }

  @override
  Widget build(BuildContext context) {
    Widget appRow(String name, String path) => Card(
          color: hkPanel,
          child: ListTile(
            title: Text('$name  ·  build ${b[name] ?? '...'}', style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('$base$path', style: const TextStyle(color: hkDim, fontSize: 12)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Copy install link',
                icon: const Icon(Icons.copy_rounded),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '$base$path'));
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$name link copied - paste it to anyone')));
                },
              ),
              IconButton(
                tooltip: 'Share on WhatsApp',
                icon: const Icon(Icons.share_rounded),
                onPressed: () => launchUrl(
                    Uri.parse('https://wa.me/?text=${Uri.encodeComponent('Install $name: $base$path')}'),
                    mode: LaunchMode.externalApplication),
              ),
            ]),
          ),
        );
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        appRow('Second', '/second/apk'),
        appRow('Mehfil', '/mehfil/apk'),
        appRow('Control', '/control/apk'),
        const SizedBox(height: 14),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
          icon: const Icon(Icons.campaign_rounded),
          label: const Text('SEND - naya update sab ko bhejo', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          onPressed: _pushAll,
        ),
        const SizedBox(height: 10),
        Text(note, style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        const Text(
            'Phones that already have a build with the update box get every new build by themselves - no link needed. '
            'Android still asks each person to tap Install once per update. Only very old builds need the link one time.',
            style: TextStyle(color: hkDim, fontSize: 12)),
      ]),
    );
  }
}


/// Pick VIP1-8 / SVIP1-8 for one ID (30 days) or remove; uses the owner password saved at login.
void showVipPicker(BuildContext context, String id) {
  Future<void> go(int vip, int svip) async {
    final r = await Guard.post('/ban/vip', {'pass': Owner.pass, 'id': id, 'vip': vip, 'svip': svip, 'days': 30});
    if (!context.mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(r['ok'] == true
            ? (vip + svip == 0 ? 'VIP/SVIP hata diya - ID $id' : '${vip > 0 ? 'VIP$vip' : 'SVIP$svip'} de diya ID $id ko (30 din)')
            : 'Nahi hua: ${r['error'] ?? 'error'}')));
  }

  showModalBottomSheet(
    context: context,
    backgroundColor: hkBg2,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ID $id ko kaun sa?', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: hkText)),
          const SizedBox(height: 10),
          const Text('SVIP', style: TextStyle(color: hkGreen, fontWeight: FontWeight.w800)),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var v = 1; v <= 8; v++) FilledButton.tonal(onPressed: () => go(0, v), child: Text('SVIP$v')),
          ]),
          const SizedBox(height: 10),
          const Text('VIP', style: TextStyle(color: hkGreen, fontWeight: FontWeight.w800)),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var v = 1; v <= 8; v++) FilledButton.tonal(onPressed: () => go(v, 0), child: Text('VIP$v')),
          ]),
          const SizedBox(height: 10),
          OutlinedButton(onPressed: () => go(0, 0), child: const Text('VIP / SVIP hatao')),
        ]),
      ),
    ),
  );
}

/// Owner gives a reseller VIP / SVIP stock; the reseller then hands them out to users from the app.
class VipResellerPage extends StatefulWidget {
  final String pass;
  const VipResellerPage({super.key, required this.pass});
  @override
  State<VipResellerPage> createState() => _VipResellerPageState();
}

class _VipResellerPageState extends State<VipResellerPage> {
  final rid = TextEditingController(), count = TextEditingController(text: '1');
  String kind = 'vip';
  int lv = 1;
  String note = '';
  Map<String, dynamic> vst = {};
  final pins = <String, bool>{}; // who has a PIN

  @override
  void initState() {
    super.initState();
    _pins();
  }

  Future<void> _pins() async {
    try {
      final r = await Guard.post('/ban/rall', {'pass': widget.pass});
      if (!mounted || r['ok'] != true) return;
      setState(() {
        for (final x in (r['resellers'] as List?) ?? const []) {
          pins['${x['rid']}'] = x['hasPin'] == true;
        }
      });
    } catch (_) {}
  }

  Future<void> _go(int sign) async {
    final n = int.tryParse(count.text.trim()) ?? 0;
    if (rid.text.trim().isEmpty || n <= 0) {
      setState(() => note = 'Reseller ID aur kitne - dono likho');
      return;
    }
    final r = await Guard.post('/ban/rvstock', {
      'pass': widget.pass,
      'rid': rid.text.trim(),
      'kind': kind,
      'lv': lv,
      'add': n * sign,
    });
    if (!mounted) return;
    setState(() {
      if (r['ok'] == true) {
        vst = Map<String, dynamic>.from((r['vst'] as Map?) ?? {});
        pins[rid.text.trim()] = r['hasPin'] == true;
        note = sign > 0
            ? '$n x ${kind.toUpperCase()}$lv reseller ${rid.text.trim()} ko de diye${r['hasPin'] == true ? '' : ' - PIN bhi set karo!'}'
            : '$n x ${kind.toUpperCase()}$lv wapas le liye';
      } else {
        note = 'Nahi hua: ${r['error'] ?? 'error'}';
      }
    });
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Kuch logon ko VIP / SVIP do - woh aage users ko 30 din ke liye de sakte hain (app mein Me > Reseller, apne PIN se).',
            style: TextStyle(color: hkDim)),
        const SizedBox(height: 12),
        TextField(controller: rid, keyboardType: TextInputType.number, style: const TextStyle(color: hkText),
            decoration: const InputDecoration(hintText: 'Reseller ki ID', filled: true, fillColor: hkPanel)),
        const SizedBox(height: 8),
        ResellerPinBox(
          rid: rid,
          hasPin: (id) => pins[id],
          save: (id, pin) => Guard.post('/ban/rstock', {'pass': widget.pass, 'rid': id, 'pin': pin}),
          fetch: (id) => pinOf(widget.pass, id),
          onSaved: (id) => setState(() => pins[id] = true),
        ),
        const SizedBox(height: 10),
        SegmentedButton<String>(
          segments: const [ButtonSegment(value: 'vip', label: Text('VIP')), ButtonSegment(value: 'svip', label: Text('SVIP'))],
          selected: {kind},
          onSelectionChanged: (x) => setState(() => kind = x.first),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var v = 1; v <= 8; v++)
            ChoiceChip(label: Text('${kind.toUpperCase()}$v'), selected: lv == v, onSelected: (_) => setState(() => lv = v)),
        ]),
        const SizedBox(height: 8),
        TextField(controller: count, keyboardType: TextInputType.number, style: const TextStyle(color: hkText),
            decoration: const InputDecoration(hintText: 'Kitne (jaise 5)', filled: true, fillColor: hkPanel)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () => _go(1), child: const Text('Stock do'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton(onPressed: () => _go(-1), child: const Text('Wapas lo'))),
        ]),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Text(note, style: const TextStyle(color: hkGreen))),
        if (vst.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('Is reseller ke paas: ${vst.entries.where((e) => (e.value as num) > 0).map((e) => '${e.key.toUpperCase()} x${e.value}').join(', ')}',
              style: const TextStyle(color: hkText)),
        ],
      ]);
}


/// System check: live tests of every server + the problems the apps reported, each explained in plain words.
class HealthPage extends StatefulWidget {
  final String pass;
  const HealthPage({super.key, required this.pass});
  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage> {
  final lines = <List<Object>>[]; // [ok, name, detail]
  List<QueryDocumentSnapshot<Map<String, dynamic>>> errs = [];
  bool busy = false;

  Future<(bool, String)> _get(String url) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    final t0 = DateTime.now();
    try {
      final r = await (await c.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 15));
      final ms = DateTime.now().difference(t0).inMilliseconds;
      return (r.statusCode < 500, 'HTTP ${r.statusCode} · ${ms}ms${ms > 3000 ? ' (slow - load on server)' : ''}');
    } catch (e) {
      return (false, '$e');
    } finally {
      c.close();
    }
  }

  Future<void> _run() async {
    setState(() {
      busy = true;
      lines.clear();
    });
    void add(bool ok, String n, String d) => setState(() => lines.add([ok, n, d]));
    final a = await _get('https://shutup.hness028.workers.dev/second/version');
    add(a.$1, 'Download / update server', a.$2);
    final b = await Guard.post('/ban/config', {}).catchError((e) => <String, dynamic>{'error': '$e'});
    add(b['ok'] == true, 'Coins / ban server', b['ok'] == true ? 'OK' : '${b['error']} -> ${explainError('server', '${b['error']}')}');
    final p = await Guard.post('/ban/staff', {'pass': widget.pass}).catchError((e) => <String, dynamic>{'error': '$e'});
    add(p['ok'] == true, 'Owner password', p['ok'] == true ? 'OK' : 'Password not accepted');
    final v = await _get('https://voicechat.hness028.workers.dev/');
    add(v.$1, 'Voice token server (Agora)', v.$2);
    final ai = await _get('https://second-ai.hness028.workers.dev/');
    add(ai.$1, 'AI / picture check server', ai.$2);
    try {
      final t0 = DateTime.now();
      await Cloud.db.collection('rooms').limit(1).get();
      add(true, 'Firebase database', 'OK · ${DateTime.now().difference(t0).inMilliseconds}ms');
    } catch (e) {
      add(false, 'Firebase database', '$e -> ${explainError('db', '$e')}');
    }
    try {
      final q = await Cloud.db.collection('errlog').orderBy('at', descending: true).limit(80).get();
      errs = q.docs;
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        Row(children: [
          const Expanded(child: Text('> system_check --all', style: TextStyle(color: hkGreen, fontWeight: FontWeight.w900))),
          FilledButton(onPressed: busy ? null : _run, child: Text(busy ? 'checking...' : 'Check again')),
        ]),
        const SizedBox(height: 8),
        for (final l in lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Text('${l[0] == true ? '[ OK ]' : '[FAIL]'} ${l[1]}  ::  ${l[2]}',
                style: TextStyle(color: l[0] == true ? hkGreen : const Color(0xFFFF4D4D), fontSize: 12.5)),
          ),
        const Divider(color: Color(0x5539FF14)),
        Text('> problems reported by the apps (${errs.length})', style: const TextStyle(color: hkGreen, fontWeight: FontWeight.w900)),
        if (errs.isEmpty && !busy) const Text('  no problems reported', style: TextStyle(color: hkDim)),
        for (final e in errs)
          Builder(builder: (_) {
            final d = e.data();
            final at = d['at'] is Timestamp ? (d['at'] as Timestamp).toDate().toString().substring(5, 16) : '';
            return Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(border: Border.all(color: const Color(0x5539FF14)), borderRadius: BorderRadius.circular(6), color: hkPanel),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$at  ${d['app'] ?? ''}  ID ${d['id'] ?? ''}  @ ${d['where'] ?? ''}', style: const TextStyle(color: hkDim, fontSize: 11)),
                Text('${d['msg'] ?? ''}', style: const TextStyle(color: Color(0xFFFF7A7A), fontSize: 12)),
                Text('-> ${explainError((d['where'] ?? '').toString(), (d['msg'] ?? '').toString())}', style: const TextStyle(color: hkText, fontSize: 12)),
              ]),
            );
          }),
      ]);
}
