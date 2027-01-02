// Device + ID blocks. The app reports this phone to the server on start and every
// 2 minutes; a blocked phone (or blocked ID) gets a lock screen. A blocked phone
// can't be used with ANY other ID either. Owner page: Owner > Devices & bans.
import 'cpreq.dart' show CpReq;
import 'famjoin.dart' show FamJoin;
import 'dart:async';
import 'errlog.dart';
import 'powers.dart' show PowerPicker;
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'lightloop.dart';

import 'roomplus.dart' show navKey;
import 'rtc.dart';
import 'me.dart' show myRoles;
import 'postframe.dart' show postFrameCheck;
import 'social.dart' show loadBlocked, showUserCard, publishNow;
import 'ownerplus.dart';
import 'resellers.dart' show ResellerTab;
import 'state.dart';
import 'salary.dart' show flushMicTime;
import 'cloud.dart';
import 'ownertools.dart' show Restrict, takeWarning;
import 'ownedit.dart' show OwnEdit;
import 'rewards.dart' show Rw;
import 'userinfo.dart' show UserInfo;
import 'ui.dart';
import 'receipts.dart';

const kBanServer = 'https://shutup.hness028.workers.dev';

class Guard {
  static const _ch = MethodChannel('second/keepalive');
  /// server time minus this phone's clock (a phone with a wrong clock must not take new gifts for old ones)
  static Duration skew = Duration.zero;

  /// was this written in the last seconds? Old gifts and entries must never play again (owner 25 Dec: gifts ran in a room
  /// where nobody was playing any - old ones came again when the phone got the list a second time)
  static bool justNow(Object? at, [int sec = 40]) => at is! Timestamp || DateTime.now().add(skew).difference(at.toDate()).inSeconds < sec;

  static String dev = '';
  static String model = '';
  static bool blocked = false;
  static Timer? _t;

  /// Orders (power, VIP, gold, block) reach the other phone at once (owner 21 Dec): the server only answers
  /// when a phone asks, so after an order went through, that ID gets a small live signal and asks right away.
  static const _orders = {'/ban/role', '/ban/vip', '/ban/gold', '/ban/set', '/ban/team', '/ban/approve', '/ban/rsend', '/ban/rvsend', '/ban/rgive'};
  static void _signal(String path, Map<String, dynamic> body) {
    if (!_orders.contains(path) || Cloud.user == null) return;
    final to = (path == '/ban/team' || path == '/ban/approve' ? body['give'] : (path == '/ban/rgive' ? body['sub'] : (body['to'] ?? body['id'])))?.toString() ?? '';
    if (to.isEmpty || to.contains('/')) return;
    Cloud.db.collection('ping').doc(to).set({'at': FieldValue.serverTimestamp()}).catchError((_) {});
  }

  static StreamSubscription? _pingSub, _stopSub;
  static String _pingFor = '';
  static void _listenPing() {
    if (Cloud.user == null || Me.shownId.isEmpty || _pingFor == Me.shownId) return;
    _pingSub?.cancel();
    _stopSub?.cancel();
    _pingFor = Me.shownId;
    var first = true;
    _pingSub = Cloud.db.collection('ping').doc(_pingFor).snapshots().listen((s) {
      if (first) {
        first = false; // what was already there: the normal check brings it
        return;
      }
      if (s.metadata.hasPendingWrites) return;
      // the server's store can need up to a minute to show a change everywhere: ask now and twice more
      for (final sec in const [2, 20, 65]) {
        Future.delayed(Duration(seconds: sec), () {
          _n = 0;
          check();
        });
      }
    }, onError: (_) {
      _pingFor = ''; // the next check listens again
    });
    // stops, warnings, ID closed (Owner tools) are written straight to my own doc: act on them the moment they change
    var firstStop = true;
    _stopSub = Cloud.db.collection('restrict').doc(Cloud.user!.uid).snapshots().listen((s) {
      if (firstStop) {
        firstStop = false;
        return;
      }
      _n = 0;
      check();
      // the app owner changed my profile: the server's settings can still be the old ones for up to a minute, so look again soon
      final set = s.data()?['setAt'];
      if (set is num && set > Me.ownSeen) {
        for (final sec in const [5, 10, 16, 24, 34, 46]) {
          Future.delayed(Duration(seconds: sec), () async {
            if (set <= Me.ownSeen) return;
            await AppCfg.pull();
            await OwnEdit.applyMine();
          });
        }
      }
    }, onError: (_) {
      _pingFor = '';
    });
  }

  /// every coin order leaves a message as proof: to the person and to the owner (lib/receipts.dart)
  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    try {
      final r = await _post(path, body);
      Receipts.order(path, body, '${r['error'] ?? ''}'.startsWith('HTTP') ? null : r);
      return r;
    } catch (_) {
      Receipts.order(path, body, null);
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await c.postUrl(Uri.parse('$kBanServer$path'));
      req.headers.contentType = ContentType.json;
      req.headers.set('User-Agent', 'Second-App');
      req.write(jsonEncode({'app': 'second', ...body}));
      final res = await req.close().timeout(const Duration(seconds: 20));
      try {
        skew = HttpDate.parse(res.headers.value('date') ?? '').difference(DateTime.now());
      } catch (_) {}
      final txt = await res.transform(utf8.decoder).join();
      try {
        final j = jsonDecode(txt) as Map<String, dynamic>;
        if (j['ok'] == true) _signal(path, body);
        // a list of every banned ID, so each one can be found and unblocked (All blocks > ID bans)
        final bid = '${body['id'] ?? ''}'.trim();
        if (j['ok'] == true && path == '/ban/set' && bid.isNotEmpty && !bid.contains('/') && Cloud.user != null) {
          Cloud.db.collection('bans').doc(bid).set({'on': body['on'] == true, 'devices': body['devices'] == true, 'by': Me.shownId, 'at': FieldValue.serverTimestamp()}).catchError((_) {});
        }
        // a server 'no' gets written to the problem log (Control > System check shows it)
        if (j['ok'] == false && j['error'] != null && path != '/ban/seen') ErrLog.add('server $path', j['error'].toString());
        return j;
      } catch (_) {
        if (res.statusCode >= 400) ErrLog.add('server $path', 'HTTP ${res.statusCode} ${txt.length > 120 ? txt.substring(0, 120) : txt}');
        return {'error': 'HTTP ${res.statusCode}'};
      }
    } finally {
      c.close();
    }
  }

  /// Call once after login; keeps checking every minute (sent gold arrives within ~1 min, or at once when the Wallet opens).
  static void start() {
    loadBlocked();
    unawaited(flushMicTime()); // mic minutes from before the app was closed
    check();
    _t?.cancel();
    // battery: every minute while the app is open, every 5 minutes behind other apps, at once when it is opened again
    var skip = 0;
    _t = Timer.periodic(const Duration(minutes: 1), (_) {
      if (appHidden && ++skip % 5 != 0) return;
      check();
    });
    _life ??= AppLifecycleListener(onShow: check);
  }

  static AppLifecycleListener? _life;
  static int _n = 0;
  /// the phone's own id (the same for every ID that logs in on it)
  static Future<String> phoneId() async {
    if (dev.isEmpty) {
      final m = await _ch.invokeMethod('device');
      if (m is Map) dev = (m['id'] ?? '').toString();
    }
    return dev;
  }

  static bool _checking = false; // never two checks at once (sent gold must be counted only once)
  static Future<void> check() async {
    _listenPing();
    CpReq.start(); // CP card requests reach me anywhere in the app
    FamJoin.start(); // a yes of a family's owner too
    if (_checking) return;
    _checking = true;
    try {
      if (dev.isEmpty) {
        final m = await _ch.invokeMethod('device');
        if (m is Map) {
          dev = (m['id'] ?? '').toString();
          model = (m['model'] ?? '').toString();
        }
      }
      await AppCfg.pull(); // owner's switches: games, gifts, notice, maintenance
      // Firebase free limit: these two Firestore reads every 3 min (not every minute); first check always
      if (_n++ % 3 == 0) {
        await Cloud.pullEarn(); // gift gold people sent me -> my exchange
        await Restrict.pull(); // what the app owner stopped for me
      }
      unawaited(OwnEdit.applyMine()); // what the app owner changed on my profile
      unawaited(UserInfo.tick()); // owner-only user info (Gmail, phone, city if allowed)
      final warn = takeWarning();
      final wctx = navKey.currentContext;
      if (warn != null && wctx != null) {
        showDialog(
          context: wctx,
          builder: (c) => AlertDialog(
            title: const Text('Official warning'),
            content: Text(warn),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK, I understand'))],
          ),
        );
      }
      if (Restrict.on('ban') && !blocked) {
        blocked = true;
        navKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => BlockedPage(why: Restrict.banText)),
            (_) => false);
        return;
      }
      if (AppCfg.maintenance && !blocked) {
        blocked = true;
        navKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const BlockedPage(why: 'The app is under maintenance. Please open it again later.')),
            (_) => false);
        return;
      }
      if (dev.isEmpty) return;
      final r = await post('/ban/seen', {'dev': dev, 'id': Me.uid, 'sid': Me.shownId, 'name': Me.name, 'model': model});
      // VIP / SVIP the owner gave this ID (owner panel: Devices & bans > Give VIP)
      final g = r['grant'];
      if (g is Map) {
        final until = (g['until'] is num) ? (g['until'] as num).toInt() : 0;
        final v = (g['vip'] is num) ? (g['vip'] as num).toInt() : 0;
        final sv = (g['svip'] is num) ? (g['svip'] as num).toInt() : 0;
        var changed = false;
        if (v > 0 && (Me.vip != v || Me.vipUntil < until)) {
          Me.vip = v;
          Me.vipUntil = until;
          changed = true;
        }
        if (sv > 0 && (Me.svip != sv || Me.svipUntil < until)) {
          Me.svip = sv;
          Me.svipUntil = until;
          changed = true;
        }
        if (changed) await Me.save();
      }
      // gold the owner / a reseller sent to this ID (handed over once by the server)
      final gl = r['gold'];
      if (gl is num && gl > 0) {
        Me.gold += gl.toInt();
        if (!Me.isOwner) {
          Me.bought += gl.toInt(); // counts towards VIP
          Rw.addBought(gl.toInt()); // weekly / monthly buying rewards
        }
        await Me.save();
        goldIn.value = gl.toInt();
        Receipts.arrived(gl.toInt());
      }
      // staff power the owner gave this ID (Owner Panel)
      if (r.containsKey('role') && !Me.isOwner) {
        final role = (r['role'] ?? '').toString();
        final all = r['roles'] is List ? [for (final x in r['roles'] as List) x.toString()] : <String>[if (role.isNotEmpty) role];
        if (role != Me.role || all.join('|') != Me.roles.join('|')) {
          Me.role = role;
          Me.roles = all;
          await Me.save();
          unawaited(publishNow()); // everyone sees the new badges right away
        }
      }
      // the frame that comes with a post: on with a new post, gone when the post is taken away
      if (postFrameCheck(myRoles())) {
        await Me.save();
        unawaited(publishNow());
      }
      if (r['blocked'] == true && !blocked) {
        blocked = true;
        await Rtc.leave();
        navKey.currentState?.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => BlockedPage(why: (r['why'] ?? 'Blocked').toString())), (_) => false);
      }
    } catch (_) {
      // no internet: try again next time
    } finally {
      _checking = false;
    }
  }
}

class BlockedPage extends StatelessWidget {
  final String why;
  const BlockedPage({super.key, required this.why});
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: const Color(0xFF0B0A12),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.block_rounded, size: 80, color: Color(0xFFFF5A5A)),
                const SizedBox(height: 16),
                Text(why, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                const Text('Contact support if you think this is a mistake.',
                    textAlign: TextAlign.center, style: TextStyle(color: kSub)),
              ]),
            ),
          ),
        ),
      );
}

/// Owner: see the phones of any ID and block / unblock a phone or an ID.
/// last gold amount that arrived from the owner (pages can show a message)
final ValueNotifier<int> goldIn = ValueNotifier(0);

class BansPage extends StatefulWidget {
  final String pass;
  const BansPage({super.key, required this.pass});
  @override
  State<BansPage> createState() => _BansPageState();
}

class _BansPageState extends State<BansPage> {
  final idCtl = TextEditingController();
  final goldCtl = TextEditingController();
  List hostReq = [];
  late final passCtl = TextEditingController(text: widget.pass);
  List devices = [];
  bool idBlocked = false;
  String note = '';

  @override
  void initState() {
    super.initState();
    _load();
    _loadStaff();
    _hosts();
  }

  Future<void> _hosts([String done = '']) async {
    final r = await Guard.post('/ban/hostlist', {'pass': passCtl.text, if (done.isNotEmpty) 'done': done});
    if (r['ok'] == true && mounted) setState(() => hostReq = (r['list'] as List?) ?? []);
  }

  Future<void> _gold(String id) async {
    final n = int.tryParse(goldCtl.text.replaceAll(',', '').trim()) ?? 0;
    if (n <= 0) {
      setState(() => note = 'Type how much gold');
      return;
    }
    final r = await Guard.post('/ban/gold', {'pass': passCtl.text, 'id': id, 'gold': n});
    setState(() => note = r['ok'] == true ? '$n gold sent to ID $id (arrives in a few seconds)' : (r['error'] ?? 'error').toString());
    if (r['ok'] == true) goldCtl.clear();
  }

  Future<void> _load() async {
    final r = await Guard.post('/ban/list', {'pass': passCtl.text, if (idCtl.text.trim().isNotEmpty) 'id': idCtl.text.trim()});
    setState(() {
      if (r['ok'] == true) {
        devices = (r['devices'] as List?) ?? [];
        idBlocked = r['idBlocked'] == true;
        note = idCtl.text.trim().isEmpty ? 'Newest phones' : 'Phones used by ID ${idCtl.text.trim()}';
      } else {
        note = (r['error'] ?? 'error').toString();
      }
    });
  }

  Future<void> _set(Map<String, dynamic> what, bool on) async {
    final r = await Guard.post('/ban/set', {'pass': passCtl.text, ...what, 'on': on});
    setState(() => note = r['ok'] == true ? (on ? 'Blocked' : 'Unblocked') : (r['error'] ?? 'error').toString());
    await _load();
  }

  Future<void> _allow(Map d) async {
    final ctl = TextEditingController(text: '${d['allow'] ?? (d['ids'] as List).length + 1}');
    final n = await showDialog<int>(
      context: context,
      builder: (x) => AlertDialog(
        title: Text('IDs allowed on ${d['model']}'),
        content: TextField(controller: ctl, keyboardType: TextInputType.number, decoration: const InputDecoration(helperText: '0 = no limit')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(x, int.tryParse(ctl.text.trim()) ?? 0), child: const Text('Save')),
        ],
      ),
    );
    if (n == null) return;
    final r = await Guard.post('/ban/allow', {'pass': passCtl.text, 'dev': d['dev'], 'n': n});
    setState(() => note = r['ok'] == true ? 'This phone: ${n == 0 ? 'no limit' : '$n IDs'} allowed' : (r['error'] ?? 'error').toString());
    await _load();
  }

  Future<void> _role(String id, String role) async {
    final r = await Guard.post('/ban/role', {'pass': passCtl.text, 'id': id, 'role': role});
    setState(() => note = r['ok'] == true
        ? (role.isEmpty ? 'Power removed from $id' : 'ID $id is now $role (shows in a few seconds)')
        : (r['error'] ?? 'error').toString());
    await _loadStaff();
  }

  Map staff = {};
  Future<void> _loadStaff() async {
    final r = await Guard.post('/ban/staff', {'pass': passCtl.text});
    if (r['ok'] == true && mounted) setState(() => staff = (r['staff'] as Map?) ?? {});
  }

  Future<void> _vip(String id, int vip, int svip) async {
    final r = await Guard.post('/ban/vip', {'pass': passCtl.text, 'id': id, 'vip': vip, 'svip': svip, 'days': 30});
    setState(() => note = r['ok'] == true
        ? (vip + svip == 0 ? 'VIP removed from $id' : 'ID $id now has ${vip > 0 ? 'VIP$vip' : 'SVIP$svip'} for 30 days (shows in a few seconds)')
        : (r['error'] ?? 'error').toString());
  }

  String _ago(int ms) {
    if (ms == 0) return '';
    final m = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ms)).inMinutes;
    return m < 60 ? '${m}m ago' : (m < 1440 ? '${m ~/ 60}h ago' : '${m ~/ 1440}d ago');
  }

  @override
  Widget build(BuildContext context) {
    final id = idCtl.text.trim();
    InputDecoration dec(String h) => InputDecoration(
        hintText: h,
        hintStyle: const TextStyle(color: kSub),
        filled: true,
        fillColor: kCard2,
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none));
    return DefaultTabController(
      length: 5,
      child: Scaffold(
      appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: const Text('Owner Panel'),
          bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: 'Users'),
            Tab(text: 'Gold & Resellers'),
            Tab(text: 'Salaries'),
            Tab(text: 'App control'),
            Tab(text: 'Powers'),
          ])),
      body: TabBarView(children: [
        ListView(padding: const EdgeInsets.all(14), children: [
        TextField(controller: passCtl, obscureText: true, style: const TextStyle(color: kText), decoration: dec('Owner password (ShutUp admin)')),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: TextField(
                  controller: idCtl,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: kText),
                  decoration: dec('User ID (power, VIP, block)'))),
          IconButton(onPressed: _load, icon: const Icon(Icons.search_rounded)),
        ]),
        if (id.isNotEmpty) ...[
          const Padding(
              padding: EdgeInsets.only(top: 6, bottom: 2),
              child: Text('Give power', style: TextStyle(color: kGold, fontWeight: FontWeight.w800))),
          PowerPicker(idCtl: idCtl, pass: () => passCtl.text, onSaved: _loadStaff),
          const Padding(
              padding: EdgeInsets.only(top: 6, bottom: 2),
              child: Text('VIP / SVIP', style: TextStyle(color: kGold, fontWeight: FontWeight.w800))),
        ],
        if (id.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final v in [6, 7, 8])
              ActionChip(label: Text('VIP$v 30 days'), onPressed: () => _vip(id, v, 0)),
            for (final v in [6, 7, 8])
              ActionChip(label: Text('SVIP$v 30 days'), onPressed: () => _vip(id, 0, v)),
            ActionChip(label: const Text('Remove VIP'), onPressed: () => _vip(id, 0, 0)),
          ]),
        if (id.isNotEmpty) ...[
          const Padding(
              padding: EdgeInsets.only(top: 6, bottom: 2),
              child: Text('Send gold (after the user pays you)', style: TextStyle(color: kGold, fontWeight: FontWeight.w800))),
          Row(children: [
            Expanded(
                child: TextField(
                    controller: goldCtl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: kText),
                    decoration: dec('Gold, e.g. 14000 for US\$10'))),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => _gold(id), child: const Text('Send')),
          ]),
        ],
        if (id.isNotEmpty)
          Wrap(spacing: 8, children: [
            ActionChip(
                label: Text(idBlocked ? 'Unblock ID $id' : 'Block ID $id'),
                onPressed: () => _set({'id': id}, !idBlocked)),
            ActionChip(
                label: Text('Block ID $id + all its phones'),
                onPressed: () => _set({'id': id, 'devices': true}, true)),
          ]),
        Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(note, style: const TextStyle(color: kGold))),
        if (hostReq.isNotEmpty) ...[
          const Text('Host requests', style: TextStyle(color: kGold, fontWeight: FontWeight.w800)),
          for (final h in hostReq)
            ListTile(
              dense: true,
              leading: const Icon(Icons.mic_external_on_rounded, color: kGold),
              title: Text('${h['name']}  (ID ${h['id']})', style: const TextStyle(color: kText)),
              subtitle: Text('${h['note'] ?? ''}', style: const TextStyle(color: kSub)),
              trailing: Wrap(children: [
                TextButton(
                    onPressed: () async {
                      await _role(h['id'].toString(), 'Host');
                      await _hosts(h['id'].toString());
                    },
                    child: const Text('Make host')),
                TextButton(onPressed: () => _hosts(h['id'].toString()), child: const Text('Reject')),
              ]),
            ),
          const Divider(),
        ],
        if (staff.isNotEmpty) ...[
          const Text('Staff with powers', style: TextStyle(color: kGold, fontWeight: FontWeight.w800)),
          for (final e in staff.entries)
            ListTile(
              dense: true,
              leading: const Icon(Icons.shield_rounded, color: kGold),
              title: Text('ID ${e.key}', style: const TextStyle(color: kText)),
              subtitle: Text('${e.value}', style: const TextStyle(color: kSub)),
              trailing: TextButton(onPressed: () => _role(e.key.toString(), ''), child: const Text('Remove')),
              onTap: () => setState(() => idCtl.text = e.key.toString()),
            ),
          const Divider(),
        ],
        for (final d in devices)
          Card(
            color: kCard2,
            child: ListTile(
              dense: true,
              leading: Icon(Icons.phone_android_rounded, color: d['blocked'] == true ? const Color(0xFFFF5A5A) : kGold),
              title: Text('${d['model']}  ${d['name']}', style: const TextStyle(color: kText)),
              // every ID made on this phone as its own button: tap = that ID's card (no copy / paste)
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  for (final id in (d['ids'] as List))
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => showUserCard(context, {'sid': id.toString(), 'name': (d['name'] ?? '').toString()}),
                      onLongPress: () => setState(() => idCtl.text = id.toString()),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: kGold.withValues(alpha: 0.14),
                          border: Border.all(color: kGold.withValues(alpha: 0.6)),
                        ),
                        child: Text('ID $id', style: const TextStyle(color: kGold, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  // how many IDs this phone may have - tap to change (you can allow as many as you want)
                  InkWell(
                    onTap: () => _allow(d),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.white38)),
                      child: Text(d['allow'] == null ? 'Allowed: default' : (d['allow'] == 0 ? 'Allowed: no limit' : 'Allowed: ${d['allow']} IDs'),
                          style: const TextStyle(color: kText, fontSize: 11)),
                    ),
                  ),
                  if ((d['ids'] as List).length > 1)
                    Text('${(d['ids'] as List).length} IDs on this phone', style: const TextStyle(color: Color(0xFFFF8A65), fontSize: 11, fontWeight: FontWeight.w700)),
                  Text(_ago((d['last'] as num?)?.toInt() ?? 0), style: const TextStyle(color: kSub, fontSize: 12)),
                ]),
              ),
              trailing: TextButton(
                onPressed: () => _set({'dev': d['dev']}, d['blocked'] != true),
                child: Text(d['blocked'] == true ? 'Unblock' : 'Block phone',
                    style: TextStyle(color: d['blocked'] == true ? Colors.greenAccent : const Color(0xFFFF5A5A))),
              ),
            ),
          ),
      ]),
        ResellerTab(pass: passCtl.text),
        SalaryTab(pass: passCtl.text),
        AppControlTab(pass: passCtl.text),
        const PowerLadderTab(),
      ]),
    ),
    );
  }
}
