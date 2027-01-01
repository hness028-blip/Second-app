// Owner control center: app switches (games, gifts, notice, maintenance), gold + resellers
// with full logs (fraud control), salaries, and the power ladder (a higher role gets
// every feature of the roles below it automatically).
import 'newyear.dart';
import 'flavor.dart' show kVibe;
import 'package:flutter/material.dart';

import 'guard.dart' show Guard;
import 'fx.dart' show AppCfgLevels;
import 'state.dart';
import 'ui.dart';
import 'pinbox.dart';
import 'me.dart' show kTeal, fmt;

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
  'resell': 40, // send gold from reseller stock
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

/// true if my role (or any role above it) has this feature
bool can(String feature) => myPower() >= (kFeatureLevel[feature] ?? 999);

String featuresOf(String role) {
  final p = kRolePower[role] ?? 0;
  return kFeatureLevel.entries.where((e) => p >= e.value).map((e) => e.key).join(', ');
}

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
      }
      final el = c['entryLevels'];
      if (el is List) AppCfgLevels.levels = [for (final x in el) if (x is num) x.toInt()];
    } catch (_) {}
  }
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
  String note = '';

  @override
  void initState() {
    super.initState();
    AppCfg.pull().then((_) {
      if (!mounted) return;
      setState(() {
        c = Map<String, dynamic>.from(AppCfg.c);
        notice.text = (c['notice'] ?? '').toString();
      });
    });
  }

  Future<void> _save(Map<String, dynamic> part) async {
    final r = await Guard.post('/ban/setconfig', {'pass': widget.pass, 'config': part});
    if (!mounted) return;
    setState(() {
      if (r['ok'] == true) {
        c = Map<String, dynamic>.from(r['config'] as Map);
        AppCfg.c = c;
        NewYear.apply(c);
        note = 'Saved - every phone gets it within 2 minutes';
      } else {
        note = (r['error'] ?? 'error').toString();
      }
    });
  }

  List<String> _list(String k) => ((c[k] as List?) ?? const []).map((e) => e.toString()).toList();

  void _toggle(String k, String name, bool on) {
    final l = _list(k);
    on ? l.remove(name) : l.add(name);
    _save({k: l});
  }

  @override
  Widget build(BuildContext context) {
    final gamesOff = _list('gamesOff'), giftsOff = _list('giftsOff');
    return ListView(padding: const EdgeInsets.all(14), children: [
      if (note.isNotEmpty) Text(note, style: const TextStyle(color: kGold)),
      _h('Whole app'),
      SwitchListTile(
        value: c['maintenance'] == true,
        title: const Text('Maintenance (app closed for everyone except you)'),
        onChanged: (v) => _save({'maintenance': v}),
      ),
      SwitchListTile(
        value: c['freeGold'] == true,
        title: const Text('Free gold from games / daily / spin / lucky box (OFF = nobody can take free gold)'),
        onChanged: (v) => _save({'freeGold': v}),
      ),
      if (!kVibe)
        SwitchListTile(
          value: c['newYearOff'] != true,
          title: const Text('New Year look: pearl white, fireworks (OFF = the warm look; ends by itself on 15 January)'),
          onChanged: (v) => _save({'newYearOff': !v}),
        ),
      // how many IDs one phone may make (0 = no limit); per phone the owner can allow more in Users
      ListTile(
        leading: const Icon(Icons.phone_android_rounded),
        title: const Text('IDs allowed per phone'),
        subtitle: Text(((c['idsPerPhone'] as num?) ?? 0) == 0 ? 'No limit' : '${c['idsPerPhone']} ID(s) - more only if you allow that phone'),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
              onPressed: () => _save({'idsPerPhone': (((c['idsPerPhone'] as num?) ?? 0).toInt() - 1).clamp(0, 20)}),
              icon: const Icon(Icons.remove_circle_outline)),
          Text('${((c['idsPerPhone'] as num?) ?? 0).toInt()}'),
          IconButton(
              onPressed: () => _save({'idsPerPhone': (((c['idsPerPhone'] as num?) ?? 0).toInt() + 1).clamp(0, 20)}),
              icon: const Icon(Icons.add_circle_outline)),
        ]),
      ),
      SwitchListTile(
        value: c['walletOff'] == true,
        title: const Text('Hide gold prices in Wallet'),
        onChanged: (v) => _save({'walletOff': v}),
      ),
      Row(children: [
        Expanded(child: TextField(controller: notice, style: const TextStyle(color: kText), decoration: _dec('Notice banner for all users'))),
        const SizedBox(width: 8),
        FilledButton(onPressed: () => _save({'notice': notice.text.trim()}), child: const Text('Save')),
      ]),
      _h('Official WhatsApp numbers (shown in Me > Feedback & Help)'),
      for (final x in _list('contacts'))
        ListTile(
          dense: true,
          leading: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
          title: Text(x.split('|').first),
          subtitle: Text(x.contains('|') ? x.split('|')[1] : '', style: const TextStyle(color: kSub)),
          trailing: IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _save({'contacts': _list('contacts')..remove(x)})),
        ),
      Row(children: [
        Expanded(child: TextField(controller: cName, style: const TextStyle(color: kText), decoration: _dec('Name (e.g. Official, Reseller Ali)'))),
        const SizedBox(width: 6),
        Expanded(child: TextField(controller: cNum, keyboardType: TextInputType.phone, style: const TextStyle(color: kText), decoration: _dec('+92 3xx xxxxxxx'))),
        const SizedBox(width: 6),
        FilledButton(
            onPressed: () {
              if (cName.text.trim().isEmpty || cNum.text.trim().isEmpty) return;
              _save({'contacts': [..._list('contacts'), '${cName.text.trim()}|${cNum.text.trim()}']});
              cName.clear();
              cNum.clear();
            },
            child: const Text('Add')),
      ]),
      _h('Games (off = hidden for everyone)'),
      for (final g in kGameNames)
        SwitchListTile(dense: true, value: !gamesOff.contains(g), title: Text(g), onChanged: (v) => _toggle('gamesOff', g, v)),
      _h('Gifts (off = removed from the gift panel)'),
      for (final g in kGifts.where((g) => g.tab != 'Old'))
        SwitchListTile(
          dense: true,
          value: !giftsOff.contains(g.name),
          secondary: Image.asset(g.path, width: 32, height: 32, errorBuilder: (_, __, ___) => const SizedBox(width: 32)),
          title: Text(g.name),
          subtitle: Text('${fmt(g.price)} gold - ${g.tab}', style: const TextStyle(color: kSub, fontSize: 11)),
          onChanged: (v) => _toggle('giftsOff', g.name, v),
        ),
    ]);
  }
}

/// Resellers: stock, PIN, freeze, take back, and every send they made (who, to whom, how much, when).
class ResellerTab extends StatefulWidget {
  final String pass;
  const ResellerTab({super.key, required this.pass});
  @override
  State<ResellerTab> createState() => _ResellerTabState();
}

class _ResellerTabState extends State<ResellerTab> {
  final rid = TextEditingController(), amt = TextEditingController();
  List rs = [], log = [], goldlog = [];
  String note = '', filter = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    Map<String, dynamic> r;
    try {
      r = await Guard.post('/ban/rall', {'pass': widget.pass});
    } catch (_) {
      r = {'error': 'List not loaded - pull down to try again'};
    }
    if (!mounted) return;
    setState(() {
      if (r['ok'] == true) {
        rs = (r['resellers'] as List?) ?? [];
        log = (r['log'] as List?) ?? [];
        goldlog = (r['goldlog'] as List?) ?? [];
      } else {
        note = (r['error'] ?? 'error').toString();
      }
    });
  }

  Future<void> _stock(Map<String, dynamic> what) async {
    final id = rid.text.trim();
    if (id.isEmpty) {
      setState(() => note = 'Type the reseller ID');
      return;
    }
    if (what['add'] == 0) {
      setState(() => note = 'Type how much gold');
      return;
    }
    if (busy) return; // a second tap must not give the stock twice
    busy = true;
    try {
      final r = await Guard.post('/ban/rstock', {'pass': widget.pass, 'rid': id, ...what});
      if (mounted) setState(() => note = r['ok'] == true ? 'Done for reseller $id' : 'Not done: ${r['error'] ?? 'error'}');
    } catch (_) {
      if (mounted) setState(() => note = 'No answer from the server - look at the list below before you try again');
    } finally {
      busy = false;
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final shown = filter.isEmpty ? log : log.where((x) => x['rid'].toString() == filter || x['to'].toString() == filter).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        const Text('Give a reseller gold stock. They send it to users with their PIN. Every send is written below, so nobody can cheat.',
            style: TextStyle(color: kSub, fontSize: 12)),
        const SizedBox(height: 8),
        TextField(controller: rid, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('Reseller ID')),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextField(controller: amt, keyboardType: TextInputType.number, style: const TextStyle(color: kText), decoration: _dec('Gold (minus = take back)'))),
          const SizedBox(width: 6),
          FilledButton(onPressed: () => _stock({'add': int.tryParse(amt.text.trim()) ?? 0}), child: const Text('Stock')),
        ]),
        const SizedBox(height: 6),
        ResellerPinBox(
          rid: rid,
          hasPin: (id) {
            for (final r in rs) {
              if ('${r['rid']}' == id) return r['hasPin'] == true;
            }
            return null;
          },
          save: (id, pin) => Guard.post('/ban/rstock', {'pass': widget.pass, 'rid': id, 'pin': pin}),
          onSaved: (_) => _load(),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 8, children: [
          ActionChip(label: const Text('Freeze reseller'), onPressed: () => _stock({'frozen': true})),
          ActionChip(label: const Text('Unfreeze'), onPressed: () => _stock({'frozen': false})),
          ActionChip(label: const Text('Make SUPER reseller'), onPressed: () => _stock({'super': true})),
          ActionChip(label: const Text('Remove super'), onPressed: () => _stock({'super': false})),
          ActionChip(label: const Text('Show only this ID'), onPressed: () => setState(() => filter = rid.text.trim())),
          if (filter.isNotEmpty) ActionChip(label: const Text('Show all'), onPressed: () => setState(() => filter = '')),
        ]),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(note, style: const TextStyle(color: kGold))),
        _h('Resellers'),
        for (final r in rs)
          Card(
            color: kCard2,
            child: ListTile(
              dense: true,
              leading: Icon(r['frozen'] == true ? Icons.ac_unit_rounded : Icons.storefront_rounded,
                  color: r['frozen'] == true ? Colors.lightBlueAccent : kGold),
              title: Text('ID ${r['rid']}${r['super'] == true ? '  ★ SUPER' : ''}${r['frozen'] == true ? '  (FROZEN)' : ''}', style: const TextStyle(color: kText)),
              subtitle: Text('Stock ${r['stock']}  |  sent ${r['sent']}  |  given ${r['given']}'
                  '${r['super'] == true ? '  |  passed ${r['passed']} to ${r['subs']} resellers' : ''}'
                  '${(r['parent'] ?? '').toString().isNotEmpty ? '  |  under super ${r['parent']} (got ${r['got']})' : ''}'
                  '${r['hasPin'] == true ? '  |  PIN is set' : '  |  no PIN yet'}',
                  style: const TextStyle(color: kSub, fontSize: 12)),
              onTap: () => setState(() => rid.text = r['rid'].toString()),
            ),
          ),
        _h('Reseller sends (newest first)'),
        for (final x in shown.take(200))
          ListTile(
            dense: true,
            leading: const Icon(Icons.swap_horiz_rounded, color: kTeal),
            title: Text('${x['rid']} -> ${x['to']} : ${x['n']} gold', style: const TextStyle(color: kText)),
            subtitle: Text('${_ago((x['at'] as num?)?.toInt() ?? 0)}  ${x['note'] ?? ''}', style: const TextStyle(color: kSub, fontSize: 11)),
          ),
        _h('Gold you sent yourself'),
        for (final x in goldlog.take(100))
          ListTile(
            dense: true,
            leading: const Icon(Icons.monetization_on_rounded, color: kGold),
            title: Text('To ${x['id']} : ${x['n']} gold', style: const TextStyle(color: kText)),
            subtitle: Text(_ago((x['at'] as num?)?.toInt() ?? 0), style: const TextStyle(color: kSub, fontSize: 11)),
          ),
      ]),
    );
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
