// Owner control center: app switches (games, gifts, notice, maintenance), gold + resellers
// with full logs (fraud control), salaries, and the power ladder (a higher role gets
// every feature of the roles below it automatically).
import 'dart:async' show unawaited;
import 'dart:convert' show jsonEncode;

import 'famcontrol.dart' show FamCut;
import 'newyear.dart';
import 'flavor.dart' show kVibe;
import 'package:flutter/material.dart';

import 'guard.dart' show Guard;
import 'fx.dart' show AppCfgLevels;
import 'state.dart';
import 'ui.dart';
import 'pinbox.dart';
import 'savebtn.dart';
import 'me.dart' show fmt;

// ------------------------------------------------------------------ power ladder
/// Higher number = more power. A role gets every feature whose level is at or below it.
const kRolePower = {
  'OWNER': 100, 'CEO': 100, 'Co-Owner': 95, 'Super Admin': 90, 'Super Manager': 85, 'Manager': 80, 'Admin': 70, 'Supervisor': 68, 'Moderator': 65,
  'Official': 60, 'CS': 50, 'Super Reseller': 45, 'Reseller': 40, 'VIP Reseller': 40, 'Sub Reseller': 38, 'Super BD': 35, 'BD': 30,
  'Super Agency': 28, 'Agency': 25, 'Agent': 20, 'Super Host': 15, 'Host': 10,
};

/// feature -> lowest role level that has it
const kFeatureLevel = {
  'host': 10, // host tools, diamonds from gifts
  'team': 20, // My team page (give the next role down)
  'resell': 38, // send gold from reseller stock: only a reseller post, see rolesCan
  'kick': 50, // kick from a room (only people below you)
  'mute': 50, // mute someone's mic in any room
  'enterLocked': 70, // enter locked rooms without the PIN
  'closeRoom': 80, // close any room
  'devices': 90, // see devices of users
};

int myPower() {
  if (Me.isOwner) return 100;
  var best = kRolePower[Me.role] ?? 0;
  for (final r in Me.roles) {
    final p = kRolePower[r] ?? 0;
    if (p > best) best = p;
  }
  return best;
}

/// Selling coins is not a matter of power: CS, Official, Manager, CEO... have nothing of it, only the reseller posts (owner 2 Jan).
bool sellsCoins(Iterable<String> roles) => roles.any((r) => r == 'OWNER' || r.contains('Reseller'));

/// true if somebody with these posts has this feature
bool rolesCan(Iterable<String> roles, String feature) => feature == 'resell'
    ? sellsCoins(roles)
    : roles.fold(0, (a, r) => (kRolePower[r] ?? 0) > a ? kRolePower[r]! : a) >= (kFeatureLevel[feature] ?? 999);

/// true if one of my posts has this feature; the app owner has every one
bool can(String feature) => Me.isOwner || rolesCan([Me.role, ...Me.roles], feature);

String featuresOf(String role) => kFeatureLevel.keys.where((f) => rolesCan([role], f)).join(', ');

// ------------------------------------------------------------------ app settings from the owner
class AppCfg {
  static Map<String, dynamic> c = {};
  static bool gameOn(String name) => !(((c['gamesOff'] as List?) ?? const []).contains(name));
  static bool giftOn(String name) => !(((c['giftsOff'] as List?) ?? const []).contains(name));
  static String get notice => (c['notice'] ?? '').toString();
  static bool get maintenance => c['maintenance'] == true && !Me.isOwner;
  static Future<void> pull() async {
    try {
      final r = await Guard.post('/ban/config', {});
      if (r['ok'] == true && r['config'] is Map) {
        c = Map<String, dynamic>.from(r['config'] as Map);
        NewYear.apply(c);
        unawaited(FamCut.applyMine()); // the owner removed my family, its name or its picture
      }
      final el = c['entryLevels'];
      if (el is List) AppCfgLevels.levels = [for (final x in el) if (x is num) x.toInt()];
    } catch (_) {}
  }

  static Future<void>? _last; // the save that is on its way
  static DateTime? _savedAt;

  /// Saves app settings, one after another (the server merges them into one list). [part] gets the newest settings, so a list
  /// like the closed games never loses what was changed a moment before. null = the server answered with exactly these values.
  static Future<String?> store(String pass, Map<String, dynamic> Function(Map<String, dynamic> now) part) {
    final before = _last;
    final job = before == null ? _store(pass, part) : before.then((_) => _store(pass, part));
    late final Future<void> me;
    me = job.then((_) {
      if (identical(_last, me)) _last = null;
    });
    _last = me;
    return job;
  }

  static Future<String?> _store(String pass, Map<String, dynamic> Function(Map<String, dynamic> now) part) async {
    try {
      // right after a save the answer of that save is the newest there is
      if (_savedAt == null || DateTime.now().difference(_savedAt!).inSeconds > 90) {
        final n = await Guard.post('/ban/config', {});
        if (n['ok'] != true || n['config'] is! Map) return '${n['error'] ?? kNoAnswer}';
        c = Map<String, dynamic>.from(n['config'] as Map);
      }
      final p = part(c);
      final r = await Guard.post('/ban/setconfig', {'pass': pass, 'config': p});
      if (r['ok'] != true || r['config'] is! Map) return '${r['error'] ?? kNoAnswer}';
      c = Map<String, dynamic>.from(r['config'] as Map);
      _savedAt = DateTime.now();
      NewYear.apply(c);
      for (final e in p.entries) {
        if (jsonEncode(c[e.key]) != jsonEncode(e.value)) return 'the server kept another value. Press Save again.';
      }
      return null;
    } catch (_) {
      return kNoAnswer;
    }
  }

  static List<String> names(Map<String, dynamic> m, String k) => [for (final x in (m[k] as List?) ?? const []) '$x'];

  /// one name in a list of things that are switched off (games, gifts)
  static Future<String?> storeOff(String pass, String k, String name, bool on) => store(pass, (now) {
        final l = names(now, k)..removeWhere((x) => x == name);
        if (!on) l.add(name);
        return {k: l};
      });
}

const kGameNames = ['Tic Tac Toe', 'Quiz Battle', 'Word Challenge', 'Daily Spin', 'Lucky Box', 'Bounty Football', 'Luxury Car', 'Speed Racing', 'Greedy King', 'Lucky 77', 'Dragon Tiger', 'Super Lucky 777',
  'Gem Slot', 'Original 777', 'Bounty Champions', 'Olympus', 'Fruit Turntable', 'Lucky Gem', 'Mega Jackpot', 'Fast Racers'];

// ------------------------------------------------------------------ owner center pages
InputDecoration _dec(String h) => InputDecoration(
    hintText: h,
    hintStyle: const TextStyle(color: kSub),
    filled: true,
    fillColor: kCard2,
    isDense: true,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none));

String _ago(int ms) {
  if (ms == 0) return '';
  final m = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms)).inMinutes;
  return m < 60 ? '${m}m ago' : (m < 1440 ? '${m ~/ 60}h ago' : '${m ~/ 1440}d ago');
}

Widget _h(String t) =>
    Padding(padding: const EdgeInsets.fromLTRB(2, 12, 2, 6), child: Text(t, style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)));

/// Games, gifts, notice and maintenance switches for the whole app.
class AppControlTab extends StatefulWidget {
  final String pass;
  const AppControlTab({super.key, required this.pass});
  @override
  State<AppControlTab> createState() => _AppControlTabState();
}

class _AppControlTabState extends State<AppControlTab> {
  Map<String, dynamic> c = {};
  final notice = TextEditingController();
  final cName = TextEditingController(), cNum = TextEditingController();
  bool loaded = false, failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    notice.dispose();
    cName.dispose();
    cNum.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (failed) setState(() => failed = false);
    await AppCfg.pull();
    if (!mounted) return;
    setState(() {
      c = AppCfg.c;
      loaded = c.isNotEmpty;
      failed = !loaded;
      notice.text = (c['notice'] ?? '').toString();
    });
  }

  Future<String?> _after(Future<String?> job) async {
    final e = await job;
    if (mounted) setState(() => c = AppCfg.c);
    return e;
  }

  Future<String?> _save(Map<String, dynamic> part) => _after(AppCfg.store(widget.pass, (_) => part));

  List<String> _list(String k) => AppCfg.names(c, k);

  /// a switch with its own Save
  Widget _switch(String k, String title, {bool flip = false}) => Setting<bool>(
        key: ValueKey(k),
        value: (c[k] == true) != flip,
        save: (v) => _save({k: v != flip}),
        builder: (_, v, set) => SwitchListTile(contentPadding: EdgeInsets.zero, value: v, title: Text(title), onChanged: set),
      );

  @override
  Widget build(BuildContext context) {
    if (!loaded) {
      return Center(
          child: failed
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('The settings did not come. Check the internet.', style: TextStyle(color: kSub)),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: _load, child: const Text('Try again')),
                ])
              : const CircularProgressIndicator());
    }
    final gamesOff = _list('gamesOff'), giftsOff = _list('giftsOff');
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('Every setting has its own Save button. After Saved, every phone gets it within 2 minutes.', style: TextStyle(color: kGold)),
      _h('Whole app'),
      _switch('maintenance', 'Maintenance (app closed for everyone except you)'),
      _switch('freeGold', 'Free gold from games / daily / spin / lucky box (OFF = nobody can take free gold)'),
      if (!kVibe) _switch('newYearOff', 'New Year look: pearl white, fireworks (OFF = the warm look; ends by itself on 15 January)', flip: true),
      // how many IDs one phone may make (0 = no limit); per phone the owner can allow more in Users
      Setting<int>(
        key: const ValueKey('idsPerPhone'),
        value: ((c['idsPerPhone'] as num?) ?? 0).toInt(),
        save: (v) => _save({'idsPerPhone': v}),
        builder: (_, v, set) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.phone_android_rounded),
          title: const Text('IDs allowed per phone'),
          subtitle: Text(v == 0 ? 'No limit' : '$v ID(s) - more only if you allow that phone'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(onPressed: v > 0 ? () => set(v - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
            Text('$v'),
            IconButton(onPressed: v < 20 ? () => set(v + 1) : null, icon: const Icon(Icons.add_circle_outline)),
          ]),
        ),
      ),
      _switch('walletOff', 'Hide gold prices in Wallet'),
      Setting<String>(
        key: const ValueKey('notice'),
        value: (c['notice'] ?? '').toString(),
        save: (v) => _save({'notice': v}),
        builder: (_, v, set) => TextField(controller: notice, onChanged: (t) => set(t.trim()), style: const TextStyle(color: kText), decoration: _dec('Notice banner for all users')),
      ),
      _h('Official WhatsApp numbers (shown in Me > Feedback & Help)'),
      // take out or add numbers, then one Save for the list
      Setting<List<String>>(
        key: const ValueKey('contacts'),
        value: _list('contacts'),
        save: (v) => _save({'contacts': v}),
        builder: (_, v, set) => Column(children: [
          for (final x in v)
            ListTile(
              dense: true,
              leading: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
              title: Text(x.split('|').first),
              subtitle: Text(x.contains('|') ? x.split('|')[1] : '', style: const TextStyle(color: kSub)),
              trailing: IconButton(icon: const Icon(Icons.delete_outline_rounded), onPressed: () => set([...v]..remove(x))),
            ),
          Row(children: [
            Expanded(child: TextField(controller: cName, style: const TextStyle(color: kText), decoration: _dec('Name (e.g. Official, Reseller Ali)'))),
            const SizedBox(width: 6),
            Expanded(child: TextField(controller: cNum, keyboardType: TextInputType.phone, style: const TextStyle(color: kText), decoration: _dec('+92 3xx xxxxxxx'))),
            const SizedBox(width: 6),
            OutlinedButton(
                onPressed: () {
                  if (cName.text.trim().isEmpty || cNum.text.trim().isEmpty) return;
                  set([...v, '${cName.text.trim()}|${cNum.text.trim()}']);
                  cName.clear();
                  cNum.clear();
                },
                child: const Text('Add')),
          ]),
        ]),
      ),
      _h('Games (off = hidden for everyone)'),
      for (final g in kGameNames)
        Setting<bool>(
          key: ValueKey('game $g'),
          quiet: true,
          value: !gamesOff.contains(g),
          save: (v) => _after(AppCfg.storeOff(widget.pass, 'gamesOff', g, v)),
          builder: (_, v, set) => SwitchListTile(contentPadding: EdgeInsets.zero, dense: true, value: v, title: Text(g), onChanged: set),
        ),
      _h('Gifts (off = removed from the gift panel)'),
      for (final g in kGifts.where((g) => g.tab != 'Old'))
        Setting<bool>(
          key: ValueKey('gift ${g.name}'),
          quiet: true,
          value: !giftsOff.contains(g.name),
          save: (v) => _after(AppCfg.storeOff(widget.pass, 'giftsOff', g.name, v)),
          builder: (_, v, set) => SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: v,
            secondary: Image.asset(g.path, width: 32, height: 32, errorBuilder: (_, __, ___) => const SizedBox(width: 32)),
            title: Text(g.name),
            subtitle: Text('${fmt(g.price)} gold - ${g.tab}', style: const TextStyle(color: kSub, fontSize: 11)),
            onChanged: set,
          ),
        ),
    ]);
  }
}

/// Salaries: what each host / staff member should get, mark paid.
class SalaryTab extends StatefulWidget {
  final String pass;
  const SalaryTab({super.key, required this.pass});
  @override
  State<SalaryTab> createState() => _SalaryTabState();
}

class _SalaryTabState extends State<SalaryTab> {
  final id = TextEditingController(), usd = TextEditingController(), note = TextEditingController();
  List list = [];
  String msg = '';

  @override
  void initState() {
    super.initState();
    _go({});
  }

  Future<void> _go(Map<String, dynamic> what) async {
    final r = await Guard.post('/ban/salary', {'pass': widget.pass, ...what});
    if (!mounted) return;
    setState(() {
      if (r['ok'] == true) {
        list = (r['list'] as List?) ?? list;
      } else {
        msg = (r['error'] ?? 'error').toString();
      }
    });
    if (what.isNotEmpty && r['list'] == null) _go({});
  }

  @override
  Widget build(BuildContext context) {
    final unpaid = list.where((x) => x['paid'] != true).fold<double>(0, (a, x) => a + ((x['usd'] as num?)?.toDouble() ?? 0));
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        Expanded(child: TextField(controller: id, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('ID'))),
        const SizedBox(width: 6),
        Expanded(child: TextField(controller: usd, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('US \$'))),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(child: TextField(controller: note, style: const TextStyle(color: kText), decoration: _dec('For what (host hours, month...)'))),
        const SizedBox(width: 6),
        FilledButton(
            onPressed: () {
              if (id.text.trim().isEmpty) return;
              _go({'id': id.text.trim(), 'usd': double.tryParse(usd.text.trim()) ?? 0, 'note': note.text.trim()});
              usd.clear();
              note.clear();
            },
            child: const Text('Add')),
      ]),
      if (msg.isNotEmpty) Text(msg, style: const TextStyle(color: kGold)),
      _h('Not paid yet: US \$${unpaid.toStringAsFixed(2)}'),
      for (final x in list)
        Card(
          color: kCard2,
          child: ListTile(
            dense: true,
            leading: Icon(x['paid'] == true ? Icons.check_circle_rounded : Icons.schedule_rounded,
                color: x['paid'] == true ? Colors.greenAccent : kGold),
            title: Text('ID ${x['id']}  -  US \$${x['usd']}', style: const TextStyle(color: kText)),
            subtitle: Text('${x['note'] ?? ''}  ${_ago((x['at'] as num?)?.toInt() ?? 0)}', style: const TextStyle(color: kSub, fontSize: 11)),
            trailing: Wrap(children: [
              if (x['paid'] != true) TextButton(onPressed: () => _go({'paid': x['k']}), child: const Text('Paid')),
              IconButton(onPressed: () => _go({'del': x['k']}), icon: const Icon(Icons.delete_outline_rounded, size: 20)),
            ]),
          ),
        ),
    ]);
  }
}

/// Power ladder: shows which features every role gets (higher role = all features below too).
class PowerLadderTab extends StatelessWidget {
  const PowerLadderTab({super.key});
  @override
  Widget build(BuildContext context) {
    final roles = kRolePower.entries.where((e) => e.key != 'CEO').toList()..sort((a, b) => b.value.compareTo(a.value));
    return ListView(padding: const EdgeInsets.all(14), children: [
      const Text('When you give someone a power, every feature of the roles under it switches on by itself.',
          style: TextStyle(color: kSub, fontSize: 12)),
      for (final e in roles)
        ListTile(
          dense: true,
          leading: Text('${e.value}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)),
          title: Text(e.key, style: const TextStyle(color: kText, fontWeight: FontWeight.w800)),
          subtitle: Text(featuresOf(e.key).isEmpty ? '-' : featuresOf(e.key), style: const TextStyle(color: kSub, fontSize: 12)),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ reseller's own page
class ResellerPage extends StatefulWidget {
  const ResellerPage({super.key});
  @override
  State<ResellerPage> createState() => _ResellerPageState();
}

class _ResellerPageState extends State<ResellerPage> {
  final pin = TextEditingController(), to = TextEditingController(), gold = TextEditingController(), note = TextEditingController();
  int stock = -1, sent = 0;
  bool frozen = false;
  List log = [];
  String msg = '';
  Map<String, int> vst = {}; // VIP / SVIP stock from the owner: vip1..vip8, svip1..svip8
  final vto = TextEditingController();
  // super reseller: passes stock to resellers under them
  bool isSuper = false;
  String parent = '';
  List subs = [];
  final sub = TextEditingController(), subGold = TextEditingController(), subPin = TextEditingController();

  bool pinBusy = false, pinOk = false;
  String pinMsg = '';

  /// a super reseller sets the PIN of a reseller under them, without giving stock
  Future<void> _savePin() async {
    if (pinBusy) return;
    final id = sub.text.trim(), p = subPin.text.trim();
    final bad = id.isEmpty ? 'type the reseller ID first' : pinProblem(p);
    if (bad.isNotEmpty) {
      setState(() {
        pinOk = false;
        pinMsg = 'PIN not saved: $bad';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      pinBusy = true;
      pinMsg = '';
    });
    String why;
    try {
      final r = await Guard.post('/ban/rgive', {'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim(), 'sub': id, 'gold': 0, 'subPin': p});
      why = r['ok'] == true ? '' : '${r['error'] ?? 'error'}';
    } catch (_) {
      why = 'no answer from the server. Check the internet and press Save PIN again';
    }
    if (!mounted) return;
    setState(() {
      pinBusy = false;
      pinOk = why.isEmpty;
      pinMsg = pinOk ? 'PIN saved for reseller $id. It can take 1 minute until it works on their phone.' : 'PIN not saved for reseller $id: $why';
      if (pinOk) subPin.clear();
    });
    if (pinOk) _me();
  }

  Future<void> _give({bool? freeze}) async {
    final newPin = freeze == null ? subPin.text.trim() : '';
    if (newPin.isNotEmpty && pinProblem(newPin).isNotEmpty) {
      setState(() {
        pinOk = false;
        pinMsg = 'Nothing sent: ${pinProblem(newPin)}';
      });
      return;
    }
    final n = int.tryParse(subGold.text.trim()) ?? 0;
    final r = await Guard.post('/ban/rgive', {
      'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim(), 'sub': sub.text.trim(), 'gold': freeze == null ? n : 0,
      if (newPin.isNotEmpty) 'subPin': newPin,
      if (freeze != null) 'frozen': freeze,
    });
    if (!mounted) return;
    if (newPin.isNotEmpty) {
      pinOk = r['ok'] == true;
      pinMsg = pinOk ? 'PIN saved for reseller ${sub.text.trim()}' : 'PIN not saved: ${r['error'] ?? 'error'}';
    }
    setState(() => msg = r['ok'] == true
        ? (freeze != null ? 'Reseller ${sub.text.trim()} ${freeze ? 'frozen' : 'unfrozen'}' : 'Gave $n gold stock to reseller ${sub.text.trim()}')
        : (r['error'] ?? 'error').toString());
    if (r['ok'] == true) {
      subGold.clear();
      subPin.clear();
      _me();
    }
  }

  Future<void> _giveVip(String key) async {
    final kind = key.startsWith('svip') ? 'svip' : 'vip';
    final lv = int.tryParse(key.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
    final r = await Guard.post('/ban/rvsend', {'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim(), 'to': vto.text.trim(), 'kind': kind, 'lv': lv});
    if (!mounted) return;
    setState(() => msg = r['ok'] == true
        ? '${key.toUpperCase()} (30 days) given to ID ${vto.text.trim()} - reaches them within 2 minutes'
        : (r['error'] ?? 'error').toString());
    if (r['ok'] == true) _me();
  }

  Future<void> _me() async {
    final r = await Guard.post('/ban/rme', {'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim()});
    if (!mounted) return;
    setState(() {
      if (r['ok'] == true) {
        stock = (r['stock'] as num).toInt();
        sent = (r['sent'] as num?)?.toInt() ?? 0;
        frozen = r['frozen'] == true;
        log = (r['log'] as List?) ?? [];
        vst = {for (final e in ((r['vst'] as Map?) ?? {}).entries) e.key.toString(): (e.value as num).toInt()};
        isSuper = r['super'] == true;
        parent = (r['parent'] ?? '').toString();
        subs = (r['subs'] as List?) ?? [];
        msg = '';
      } else {
        msg = (r['error'] ?? 'error').toString();
      }
    });
  }

  Future<void> _send() async {
    final n = int.tryParse(gold.text.trim()) ?? 0;
    final r = await Guard.post('/ban/rsend', {'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim(), 'to': to.text.trim(), 'gold': n, 'note': note.text.trim()});
    if (!mounted) return;
    setState(() => msg = r['ok'] == true ? 'Sent $n gold to ID ${to.text.trim()} (arrives within 2 minutes)' : (r['error'] ?? 'error').toString());
    if (r['ok'] == true) {
      gold.clear();
      note.clear();
      _me();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Reseller')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          Text('Your reseller ID: ${Me.uid}', style: const TextStyle(color: kSub)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: pin, obscureText: true, style: const TextStyle(color: kText), decoration: _dec('Your PIN (from the owner)'))),
            const SizedBox(width: 6),
            FilledButton(onPressed: _me, child: const Text('Open')),
          ]),
          if (msg.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg, style: const TextStyle(color: kGold))),
          if (stock >= 0) ...[
            _h('${isSuper ? 'SUPER RESELLER   |   ' : ''}Stock: $stock gold   |   sent: $sent${frozen ? '   |   FROZEN' : ''}'),
            if (parent.isNotEmpty) Text('Your super reseller: ID $parent', style: const TextStyle(color: kSub, fontSize: 12)),
            if (isSuper) ...[
              _h('Give stock to your resellers'),
              const Text('New reseller: type their ID, gold and a PIN for them. They open Me > Coin Seller with that PIN.',
                  style: TextStyle(color: kSub, fontSize: 12)),
              const SizedBox(height: 6),
              TextField(controller: sub, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('Reseller ID')),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: TextField(controller: subGold, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('Gold stock'))),
                const SizedBox(width: 6),
                Expanded(child: TextField(controller: subPin, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('PIN (new reseller)'))),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                FilledButton(onPressed: frozen ? null : () => _give(), child: const Text('Give stock')),
                FilledButton.tonal(onPressed: frozen || pinBusy ? null : _savePin, child: Text(pinBusy ? 'Saving...' : 'Save PIN')),
                ActionChip(label: const Text('Freeze'), onPressed: () => _give(freeze: true)),
                ActionChip(label: const Text('Unfreeze'), onPressed: () => _give(freeze: false)),
              ]),
              if (pinMsg.isNotEmpty) PinResult(ok: pinOk, text: pinMsg),
              _h('Your resellers (${subs.length})'),
              for (final x in subs)
                ListTile(
                  dense: true,
                  leading: Icon(x['frozen'] == true ? Icons.ac_unit_rounded : Icons.storefront_rounded, color: kGold),
                  title: Text('ID ${x['rid']}${x['frozen'] == true ? '  (FROZEN)' : ''}', style: const TextStyle(color: kText)),
                  subtitle: Text('Stock ${x['stock']}  |  got ${x['got']}  |  sent ${x['sent']}', style: const TextStyle(color: kSub, fontSize: 12)),
                  onTap: () => setState(() => sub.text = x['rid'].toString()),
                ),
              _h('Send to a user'),
            ],
            TextField(controller: to, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('User ID to send to')),
            const SizedBox(height: 6),
            TextField(controller: gold, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('Gold (US \$1 = 1,400 gold)')),
            const SizedBox(height: 6),
            TextField(controller: note, style: const TextStyle(color: kText), decoration: _dec('Note (payment method, amount paid)')),
            const SizedBox(height: 8),
            FilledButton(onPressed: frozen ? null : _send, child: const Text('Send gold')),
            // VIP / SVIP the owner gave you to hand out (30 days each)
            if (vst.values.any((v) => v > 0)) ...[
              _h('Give VIP / SVIP'),
              TextField(controller: vto, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('User ID to give VIP to')),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final e in (vst.entries.where((e) => e.value > 0).toList()..sort((a, b) => a.key.compareTo(b.key))))
                  FilledButton.tonal(
                    onPressed: frozen ? null : () => _giveVip(e.key),
                    child: Text('${e.key.toUpperCase()}  (${e.value} left)'),
                  ),
              ]),
            ],
            _h('Your last sends'),
            for (final x in log)
              ListTile(
                dense: true,
                title: Text(x['vip'] != null ? 'To ${x['to']} : ${x['vip'].toString().toUpperCase()}' : 'To ${x['to']} : ${x['n']} gold', style: const TextStyle(color: kText)),
                subtitle: Text('${_ago((x['at'] as num?)?.toInt() ?? 0)}  ${x['note'] ?? ''}', style: const TextStyle(color: kSub, fontSize: 11)),
              ),
          ],
        ]),
      );
}
