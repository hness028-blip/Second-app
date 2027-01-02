// Owner Panel, made simple: one section per job. Type the ID, then pick what to do.
// Every action goes to the ShutUp server with the owner password; the phone of that ID
// picks it up within 2 minutes.
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'posts.dart' show PostRequestsPage;
import 'cloud.dart';
import 'famcontrol.dart' show FamControlPage;
import 'flavor.dart';
import 'guard.dart';
import 'me.dart' show fmt;
import 'owner.dart' show Owner;
import 'ownerplus.dart';
import 'resellers.dart' show ResellerTab;
import 'powers.dart' show PowerPicker;
import 'staffpage.dart' show StaffPowersPage;
import 'gamescontrol.dart' show GamesControlPage;
import 'picguard.dart' show PicReportsPage;
import 'chatcheck.dart' show ChatCheckPage;
import 'savebtn.dart';
import 'state.dart';
import 'ui.dart';

class OwnerHubPage extends StatefulWidget {
  const OwnerHubPage({super.key});
  @override
  State<OwnerHubPage> createState() => _OwnerHubPageState();
}

class _OwnerHubPageState extends State<OwnerHubPage> {
  final pass = TextEditingController();
  bool? passOk;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      pass.text = p.getString('banPass') ?? Owner.pass;
      _checkPass();
    });
  }

  Future<void> _checkPass() async {
    if (pass.text.isEmpty) {
      setState(() => passOk = false);
      return;
    }
    setState(() => passOk = null);
    var ok = false;
    try {
      final r = await Guard.post('/ban/staff', {'pass': pass.text}).timeout(const Duration(seconds: 15));
      ok = r['ok'] == true;
    } catch (_) {
      // no answer from the server (slow net): the owner's own saved password still opens the sections
      ok = Me.isOwner && pass.text == Owner.pass && Owner.pass.isNotEmpty;
      if (!ok && mounted) toastMsg(context, 'Server not answering - check internet and tap Check again');
    }
    // show the answer at once; the saving below runs in the background (it must never keep "Checking" on screen)
    if (mounted) setState(() => passOk = ok);
    if (ok) {
      () async {
        try {
          (await SharedPreferences.getInstance()).setString('banPass', pass.text);
          await Owner.setPass(pass.text).timeout(const Duration(seconds: 5));
          Me.prettyId = '143';
          await Me.save().timeout(const Duration(seconds: 5));
          await Cloud.markOwner().timeout(const Duration(seconds: 8));
        } catch (_) {}
      }();
    }
  }

  void _open(String title, Widget body) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body)));

  @override
  Widget build(BuildContext context) {
    Widget section(IconData ic, Color c, String t, String sub, VoidCallback go) => Card(
          color: kCard2,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            leading: CircleAvatar(radius: 24, backgroundColor: c, child: Icon(ic, color: Colors.white)),
            title: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: kText)),
            subtitle: Text(sub, style: const TextStyle(color: kSub)),
            trailing: const Icon(Icons.chevron_right_rounded, color: kSub),
            onTap: passOk == true ? go : () => toastMsg(context, 'First put the owner password and tap Check'),
          ),
        );
    final p = pass.text;
    return Scaffold(
      appBar: AppBar(title: const Text('Owner Panel')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: pass,
              obscureText: true,
              style: const TextStyle(color: kText),
              decoration: _dec('Owner password (ShutUp admin password)'),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(onPressed: _checkPass, child: const Text('Check')),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            passOk == null ? 'Checking password...' : (passOk! ? '✅ Password OK - all sections open' : '❌ Wrong password - nothing will work until it is right'),
            style: TextStyle(color: passOk == true ? const Color(0xFF4CD964) : const Color(0xFFFF6B6B), fontWeight: FontWeight.w700),
          ),
        ),
        Card(
          color: kCard2,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 4),
            child: Setting<bool>(
              value: Me.hidden,
              save: (v) async {
                Me.opts['hidden'] = v;
                Me.hideMe = v;
                final e = await Cloud.saveMe();
                if (mounted) setState(() {});
                return e;
              },
              builder: (_, v, set) => SwitchListTile(
                secondary: const Icon(Icons.visibility_off_rounded, color: kGold),
                title: const Text('Hide my ID (invisible)', style: TextStyle(fontWeight: FontWeight.w800)),
                subtitle: const Text('Fully invisible everywhere: no name, no Mystery, no ID, no picture - your mic seat looks empty, no join message, not in member lists or visitors', style: TextStyle(color: kSub)),
                value: v,
                onChanged: set,
              ),
            ),
          ),
        ),
        section(Icons.monetization_on_rounded, const Color(0xFFE0A100), 'Send coins', 'Enter an ID, send or take back coins',
            () => _open('Send coins', _CoinsBox(pass: p))),
        section(Icons.sports_esports_rounded, const Color(0xFFE0602A), 'Games control', 'Luck, on/off, chips, played and won, leaderboard',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => GamesControlPage(pass: p)))),
        section(Icons.shield_rounded, const Color(0xFF1E6B4E), 'Families', 'Change a dirty name, remove a picture or a whole family',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FamControlPage()))),
        section(Icons.workspace_premium_rounded, const Color(0xFF7B4DFF), 'Give power', 'Enter an ID, then pick Reseller, Admin, BD...',
            () => _open('Give power', _PowerBox(pass: p))),
        section(Icons.how_to_reg_rounded, const Color(0xFFB8860B), 'Requests for posts', 'Who wants to be Host, Agent, BD, Manager ... - approve or refuse',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostRequestsPage()))),
        section(Icons.badge_rounded, const Color(0xFF0F9D8A), 'People with powers', 'Every BD, reseller, supervisor... with ID, name, Gmail - keep, change or end',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => StaffPowersPage(pass: p)))),
        section(Icons.diamond_rounded, const Color(0xFFE2408A), 'VIP / SVIP', 'Enter an ID, give VIP1-8 or SVIP1-8 (30 days) or remove',
            () => _open('VIP / SVIP', _VipBox(pass: p))),
        section(Icons.block_rounded, const Color(0xFFD9443B), 'Block / Unblock', 'Block an ID or its phones',
            () => _open('Block / Unblock', _BlockBox(pass: p))),
        section(Icons.point_of_sale_rounded, const Color(0xFF2E9E6B), 'Resellers', 'Stock, PIN, freeze, take back, log',
            () => _open('Resellers', ResellerTab(pass: p))),
        section(Icons.payments_rounded, const Color(0xFF3B82F6), 'Salaries', 'Staff salary (US\$), mark as paid',
            () => _open('Salaries', SalaryTab(pass: p))),
        section(Icons.tune_rounded, const Color(0xFF8B5CF6), 'App control', 'Games, gifts on/off, notice, maintenance, WhatsApp',
            () => _open('App control', AppControlTab(pass: p))),
        section(Icons.no_photography_rounded, const Color(0xFFE04848), 'Dirty pictures', 'IDs that tried to send dirty pictures (room / PM)',
            () => _open('Dirty pictures', const PicReportsPage())),
        section(Icons.forum_rounded, const Color(0xFF0EA5E9), 'Check chats', 'Enter the reported ID and read its PMs (read only)',
            () => _open('Check chats', const ChatCheckPage())),
        section(Icons.groups_rounded, const Color(0xFF64748B), 'Staff list & phones', 'All staff, new phones, host requests',
            () => Navigator.push(context, MaterialPageRoute(builder: (_) => BansPage(pass: p)))),
      ]),
    );
  }
}

InputDecoration _dec(String h) => InputDecoration(
    hintText: h,
    hintStyle: const TextStyle(color: kSub),
    filled: true,
    fillColor: kCard2,
    isDense: true,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none));

void toastMsg(BuildContext c, String t) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(t)));

/// shared: the ID box + a result line
abstract class _IdBoxState<T extends StatefulWidget> extends State<T> {
  final id = TextEditingController();
  String note = '';
  bool busy = false;
  String get pass;

  Future<void> run(String path, Map<String, dynamic> body, String okText) async {
    final who = id.text.trim();
    if (who.isEmpty) {
      setState(() => note = 'Enter an ID first');
      return;
    }
    setState(() => busy = true);
    final r = await Guard.post(path, {'pass': pass, 'id': who, ...body});
    if (!mounted) return;
    setState(() {
      busy = false;
      note = r['ok'] == true ? '✅ $okText (us ke phone pe chand second mein, app khuli ho to)' : '❌ ${r['error'] ?? 'Error'}';
    });
  }

  List<Widget> head() => [
        TextField(
            controller: id,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: kText, fontSize: 18),
            decoration: _dec('User ID')),
        const SizedBox(height: 12),
      ];

  Widget foot() => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: busy
            ? const Center(child: CircularProgressIndicator())
            : Text(note, style: const TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.w600)),
      );
}

class _CoinsBox extends StatefulWidget {
  final String pass;
  const _CoinsBox({required this.pass});
  @override
  State<_CoinsBox> createState() => _CoinsBoxState();
}

/// money value of coins: 1,400 coins = US$1; the owner's own rupee rate per US$1 (saved, Control > Salary & coin rates)
const kCoinsPerUsd = 1400;
/// less than this for US$1 is a half typed number, not a rate (1 Jan: a saved "1" made every profit minus)
const kMinPkr = 50;
Future<double> pkrRate() async {
  final v = (await SharedPreferences.getInstance()).getDouble('pkrRate');
  // owner 21 Dec: the rate is Rs 285 now (old saved 185 is moved up by itself)
  return (v == null || v == 185 || v < kMinPkr) ? 285 : v;
}
Future<void> setPkrRate(double r) async => (await SharedPreferences.getInstance()).setDouble('pkrRate', r);
String coinMoney(int coins, double pkr) {
  String g(num v) {
    final t = v.round().toString();
    final b = StringBuffer();
    for (var i = 0; i < t.length; i++) {
      if (i > 0 && (t.length - i) % 3 == 0) b.write(',');
      b.write(t[i]);
    }
    return b.toString();
  }
  final usd = coins / kCoinsPerUsd;
  return '\$${usd >= 100 ? g(usd) : usd.toStringAsFixed(2)}  =  Rs ${g(usd * pkr)}';
}

class _CoinsBoxState extends _IdBoxState<_CoinsBox> {
  final amt = TextEditingController();
  bool toReseller = false; // user wallet  OR  a reseller's stock
  double pkr = 285;
  @override
  String get pass => widget.pass;

  @override
  void initState() {
    super.initState();
    pkrRate().then((v) {
      if (mounted) setState(() => pkr = v);
    });
    amt.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _go(int sign) {
    final n = int.tryParse(amt.text.replaceAll(',', '').trim()) ?? 0;
    if (n <= 0) {
      setState(() => note = 'How many coins? Enter a number');
      return;
    }
    if (toReseller) {
      // reseller stock: the reseller then sells from it (every send is logged)
      run('/ban/rstock', {'rid': id.text.trim(), 'add': n * sign},
          sign > 0 ? '$n coins added to reseller ${id.text.trim()} stock  (${coinMoney(n, pkr)})' : '$n coins taken back from the reseller stock  (${coinMoney(n, pkr)})');
      return;
    }
    final money = coinMoney(n, pkr);
    run('/ban/gold', {'gold': n * sign}, sign > 0 ? '$n coins sent to ID ${id.text.trim()}  ($money)' : '$n coins taken back  ($money)');
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        // who gets the coins: a normal user (wallet) or a reseller (his selling stock)
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('User'), icon: Icon(Icons.person_rounded)),
            ButtonSegment(value: true, label: Text('Reseller stock'), icon: Icon(Icons.storefront_rounded)),
          ],
          selected: {toReseller},
          onSelectionChanged: (v) => setState(() => toReseller = v.first),
        ),
        const SizedBox(height: 10),
        ...head(),
        TextField(controller: amt, keyboardType: TextInputType.number, style: const TextStyle(color: kText, fontSize: 18), decoration: _dec('Coins (jaise 100000)')),
        // what these coins are worth in money (his rate: Control > Salary & coin rates)
        Builder(builder: (_) {
          final c = int.tryParse(amt.text.replaceAll(',', '').trim()) ?? 0;
          if (c <= 0) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${fmt(c)} coins = ${coinMoney(c, pkr)}   (US\$1 = Rs ${pkr.toStringAsFixed(0)})',
                style: const TextStyle(color: kGold, fontWeight: FontWeight.w800, fontSize: 15)),
          );
        }),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          for (final q in [10000, 100000, 1000000, 10000000])
            ActionChip(label: Text(q >= 1000000 ? '${q ~/ 1000000}M' : '${q ~/ 1000}K'), onPressed: () => setState(() => amt.text = '$q')),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: FilledButton.icon(onPressed: () => _go(1), icon: const Icon(Icons.send_rounded), label: const Text('Send coins'))),
          const SizedBox(width: 8),
          Expanded(
              child: OutlinedButton.icon(
                  onPressed: () => _go(-1), icon: const Icon(Icons.remove_circle_outline_rounded), label: const Text('Take back'))),
        ]),
        foot(),
      ]);
}

class _PowerBox extends StatefulWidget {
  final String pass;
  const _PowerBox({required this.pass});
  @override
  State<_PowerBox> createState() => _PowerBoxState();
}

class _PowerBoxState extends _IdBoxState<_PowerBox> {
  @override
  String get pass => widget.pass;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        ...head(),
        PowerPicker(idCtl: id, pass: () => pass),
      ]);
}

class _VipBox extends StatefulWidget {
  final String pass;
  const _VipBox({required this.pass});
  @override
  State<_VipBox> createState() => _VipBoxState();
}

class _VipBoxState extends _IdBoxState<_VipBox> {
  @override
  String get pass => widget.pass;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        ...head(),
        const Text('VIP (30 din)', style: TextStyle(color: kSub)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var v = 1; v <= 8; v++)
            FilledButton.tonal(onPressed: () => run('/ban/vip', {'vip': v, 'svip': 0, 'days': 30}, 'VIP$v given'), child: Text('VIP$v')),
        ]),
        const SizedBox(height: 12),
        const Text('SVIP (30 din)', style: TextStyle(color: kSub)),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (var v = 1; v <= 8; v++)
            FilledButton.tonal(onPressed: () => run('/ban/vip', {'vip': 0, 'svip': v, 'days': 30}, 'SVIP$v given'), child: Text('SVIP$v')),
        ]),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: () => run('/ban/vip', {'vip': 0, 'svip': 0}, 'VIP/SVIP removed'), child: const Text('Remove VIP / SVIP')),
        foot(),
      ]);
}

class _BlockBox extends StatefulWidget {
  final String pass;
  const _BlockBox({required this.pass});
  @override
  State<_BlockBox> createState() => _BlockBoxState();
}

class _BlockBoxState extends _IdBoxState<_BlockBox> {
  @override
  String get pass => widget.pass;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        ...head(),
        FilledButton.icon(
            onPressed: () => run('/ban/set', {'on': true}, 'ID block ho gayi'), icon: const Icon(Icons.block_rounded), label: const Text('Block ID')),
        const SizedBox(height: 8),
        FilledButton.icon(
            onPressed: () => run('/ban/set', {'on': true, 'devices': true}, 'ID aur us ke sab phones block'),
            icon: const Icon(Icons.phonelink_lock_rounded),
            label: const Text('Block ID + all its phones')),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: () => run('/ban/set', {'on': false, 'devices': true}, 'Unblock ho gayi'),
            icon: const Icon(Icons.lock_open_rounded),
            label: const Text('Unblock')),
        foot(),
      ]);
}

/// Send coins on its own page (SHUT UP Control: first tile) - user wallet or reseller stock, plus / minus.
class CoinsPage extends StatelessWidget {
  final String pass;
  const CoinsPage({super.key, required this.pass});
  @override
  Widget build(BuildContext context) => _CoinsBox(pass: pass);
}
