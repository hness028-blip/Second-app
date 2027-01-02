import 'posts.dart';
import 'svga.dart' show SvgaView;
import 'dart:math';
// Owner-only area: unlocked with the owner password (checked by the second-ai server).
// Inside: chat with Claude AI. Nobody else sees or can use it.
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show SetOptions;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'guard.dart';
import 'me.dart' show myRoles;
import 'postframe.dart' show postFrameCheck;
import 'powers.dart' show PowerPicker, mayGive, postsBelow;
import 'state.dart';
import 'ui.dart';
import 'ownerhub.dart' show OwnerHubPage;

const kAiServer = 'https://second-ai.hness028.workers.dev';

class Owner {
  static String pass = '';
  static int _taps = 0;

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    pass = p.getString('ownerPass') ?? '';
  }

  static Future<void> setPass(String v) async {
    pass = v;
    final p = await SharedPreferences.getInstance();
    await p.setString('ownerPass', v);
  }

  /// Hidden door: tap "About" 7 times.
  static void tap(BuildContext context, VoidCallback normal) {
    _taps++;
    if (_taps >= 7) {
      _taps = 0;
      Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerPage()));
    } else {
      normal();
    }
  }

  static Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await c.postUrl(Uri.parse('$kAiServer$path'));
      req.headers.contentType = ContentType.json;
      req.headers.set('User-Agent', 'Second-App');
      req.write(jsonEncode(body));
      final res = await req.close().timeout(const Duration(seconds: 90));
      final txt = await res.transform(utf8.decoder).join();
      try {
        return jsonDecode(txt) as Map<String, dynamic>;
      } catch (_) {
        return {'error': 'HTTP ${res.statusCode}'};
      }
    } finally {
      c.close();
    }
  }
}

class OwnerPage extends StatefulWidget {
  const OwnerPage({super.key});
  @override
  State<OwnerPage> createState() => _OwnerPageState();
}

class _OwnerPageState extends State<OwnerPage> {
  final passCtl = TextEditingController();
  final msgCtl = TextEditingController();
  final scroll = ScrollController();
  final chat = <Map<String, String>>[];
  bool open = false;
  bool busy = false;
  String note = '';

  @override
  void initState() {
    super.initState();
    Owner.load().then((_) {
      // the owner who already unlocked before: open straight away (no waiting on "Checking...")
      if (Owner.pass.isNotEmpty && Me.isOwner) {
        if (mounted) setState(() => open = true);
        return;
      }
      if (Owner.pass.isNotEmpty) _check(Owner.pass);
    });
  }

  Future<void> _check(String p) async {
    setState(() {
      busy = true;
      note = 'Checking...';
    });
    try {
      var r = await Owner.post('/owner', {'pass': p}).timeout(const Duration(seconds: 12), onTimeout: () => <String, dynamic>{});
      if (r['ok'] != true) {
        // the second-ai server may not have /owner yet (HTTP 404): check the same
        // password on the ShutUp server instead (one owner password for all apps)
        try {
          final c = HttpClient()..connectionTimeout = const Duration(seconds: 12);
          final req = await c.getUrl(Uri.parse('https://shutup.hness028.workers.dev/owner?pass=${Uri.encodeQueryComponent(p)}'));
          req.headers.set('User-Agent', 'Second-App');
          final res = await req.close().timeout(const Duration(seconds: 12));
          final txt = (await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 8))).trim();
          c.close();
          if (txt == 'ok') r = {'ok': true};
        } catch (_) {}
      }
      if (r['ok'] == true) {
        await Owner.setPass(p);
        // the owner's ID is always 143, with OWNER / CEO / Official tags
        Me.prettyId = '143';
        await Me.save();
        await Cloud.markOwner();
        open = true;
        note = '';
      } else {
        // keep the saved password (a bad network must not take away the owner's ID 143)
        // (an 'HTTP 404' here only meant the second-ai server has no owner check; the real answer is the password)
        note = 'Wrong password - use the ShutUp admin password';
      }
    } catch (e) {
      note = 'Server: $e';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _send() async {
    final t = msgCtl.text.trim();
    if (t.isEmpty || busy) return;
    msgCtl.clear();
    setState(() {
      chat.add({'role': 'user', 'content': t});
      busy = true;
    });
    _down();
    try {
      final r = await Owner.post('/ai', {'pass': Owner.pass, 'messages': chat});
      final text = (r['text'] ?? '').toString();
      final err = (r['error'] ?? 'no answer').toString();
      chat.add({
        'role': 'assistant',
        'content': text.isNotEmpty
            ? text
            : (err.contains('404') ? 'AI chat is not set up on the server yet. Owner Panel (shield icon above) works normally.' : 'Error: $err')
      });
    } catch (e) {
      chat.add({'role': 'assistant', 'content': 'Error: $e'});
    }
    if (mounted) setState(() => busy = false);
    _down();
  }

  void _down() => Future.delayed(const Duration(milliseconds: 120), () {
        if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(open ? 'Owner - Claude AI' : 'Owner'),
        actions: [
          if (open)
            IconButton(
              tooltip: 'Owner Panel: powers, VIP, blocks',
              icon: const Icon(Icons.admin_panel_settings_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerHubPage())),
            ),
          if (open)
            IconButton(
              tooltip: 'Roles',
              icon: const Icon(Icons.badge_rounded),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RolesPage())),
            ),
          if (open)
            IconButton(
              tooltip: 'Lock',
              icon: const Icon(Icons.lock_rounded),
              onPressed: () async {
                await Owner.setPass('');
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: Column(children: [
        // moving gold-crown OWNER PANEL banner
        const SizedBox(height: 150, child: SvgaView('owner_banner')),
        Expanded(child: open ? _chat() : _lock()),
      ]),
    );
  }

  Widget _lock() => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Icon(Icons.admin_panel_settings_rounded, size: 70, color: kGold),
          const SizedBox(height: 16),
          TextField(
            controller: passCtl,
            obscureText: true,
            style: const TextStyle(color: kText),
            decoration: InputDecoration(
              hintText: 'Owner password',
              hintStyle: const TextStyle(color: kSub),
              filled: true,
              fillColor: kCard2,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 14),
          if (busy)
            const CircularProgressIndicator(color: kGold)
          else
            GoldButton('Open', onTap: () => _check(passCtl.text.trim())),
          const SizedBox(height: 12),
          Text(note, style: const TextStyle(color: kSub)),
        ]),
      );

  Widget _chat() => Column(children: [
        Expanded(
          child: ListView.builder(
            controller: scroll,
            padding: const EdgeInsets.all(12),
            itemCount: chat.length + (busy ? 1 : 0),
            itemBuilder: (_, i) {
              if (i >= chat.length) {
                return const Padding(
                    padding: EdgeInsets.all(8), child: Text('Claude is typing...', style: TextStyle(color: kSub)));
              }
              final m = chat[i];
              final me = m['role'] == 'user';
              return Align(
                alignment: me ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
                  decoration: BoxDecoration(
                    color: me ? const Color(0xFF6A3DE8) : kCard2,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: SelectableText(m['content'] ?? '', style: const TextStyle(color: kText)),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: msgCtl,
                  minLines: 1,
                  maxLines: 5,
                  style: const TextStyle(color: kText),
                  decoration: InputDecoration(
                    hintText: 'Ask Claude...',
                    hintStyle: const TextStyle(color: kSub),
                    filled: true,
                    fillColor: kCard2,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: busy ? null : _send, icon: const Icon(Icons.send_rounded)),
            ]),
          ),
        ),
      ]);
}


/// Asks the server which role this phone's ID has, so the tag shows everywhere.
Future<void> refreshMyRole() async {
  try {
    if (Me.isOwner) return;
    final r = await Owner.post('/role', {'id': Me.shownId, 'sec': await staffSec()});
    final role = (r['role'] ?? '').toString();
    // the shutup server (Owner Panel / team) is the real source; an empty answer here must not wipe it
    if (role.isNotEmpty && Me.role.isEmpty) {
      Me.role = role;
      await Me.save();
    }
  } catch (_) {}
}

// every power in one place (Give power): top staff, sellers, BD / agency chain, hosts, helpers
const kStaffRoles = ['Co-Owner', 'CEO', 'Super Admin', 'Admin', 'Supervisor', 'Super Manager', 'Manager', 'Moderator', 'Super Reseller', 'Reseller', 'VIP Reseller', 'Sub Reseller',
  'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Super Host', 'Host', 'CS', 'Official'];

/// Who can give which role (the chain). Every grant waits for the owner's approval.
const kChain = {
  'CEO': ['Co-Owner', 'Super Admin', 'Super Manager', 'Manager', 'Admin', 'Moderator', 'CS', 'Official', 'Super Reseller', 'Reseller', 'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Super Host', 'Host'],
  'Co-Owner': ['Super Admin', 'Super Manager', 'Manager', 'Admin', 'Moderator', 'CS', 'Super Reseller', 'Reseller', 'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Super Host', 'Host'],
  'Super Admin': ['Manager', 'Admin', 'Moderator', 'CS', 'Reseller', 'Super BD', 'BD', 'Agency', 'Agent', 'Host'],
  'Super Manager': ['Manager', 'Reseller'],
  'Super Reseller': ['Reseller', 'Sub Reseller'],
  'Super Agency': ['Agency', 'Host'],
  'Manager': ['Reseller'],
  'Reseller': ['Super BD'],
  'Super BD': ['BD'],
  'BD': ['Agency', 'Agent'],
  'Agency': ['Host'],
};

/// A secret made once on this phone; proves to the server that requests come from this ID's phone.
Future<String> staffSec() async {
  final p = await SharedPreferences.getInstance();
  var s = p.getString('staffSec') ?? '';
  if (s.length < 16) {
    final r = Random.secure();
    s = List.generate(32, (_) => 'abcdefghijkmnpqrstuvwxyz23456789'[r.nextInt(32)]).join();
    await p.setString('staffSec', s);
  }
  return s;
}

/// Staff page: give the next role in the chain to any ID (no limit), see your team.
class MyTeamPage extends StatefulWidget {
  /// only the sections, inside Settings > Powers (powerspanel.dart)
  final bool embed;
  const MyTeamPage({super.key, this.embed = false});
  @override
  State<MyTeamPage> createState() => _MyTeamPageState();
}

class _MyTeamPageState extends State<MyTeamPage> {
  final ids = <String, TextEditingController>{}; // one line for every post
  List team = [], pending = [];
  String note = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Guard.post('/ban/team', _who());
      if (r['ok'] == true) {
        team = [...(r['team'] as List?) ?? const []];
        final lk = await Posts.link(Me.shownId);
        team.removeWhere((x) => lk.$2.contains('${x['id']}'));
        for (final id in lk.$1) {
          if (team.any((x) => '${x['id']}' == id)) continue;
          final roles = ((await Posts.card(id).catchError((_) => null))?['roles'] as List?) ?? const [];
          if (roles.isNotEmpty) team.add({'id': id, 'role': roles.join(', '), 'app': true});
        }
        try {
          pending = [
            for (final d in (await Posts.all.where('up', isEqualTo: Me.shownId).get().timeout(const Duration(seconds: 8))).docs)
              if (d.data()['st'] == 'wait') d.data()
          ];
        } catch (_) {}
        final role = (r['role'] ?? '').toString(), roles = [for (final x in (r['roles'] as List?) ?? const []) '$x'];
        if (role != Me.role || roles.join('|') != Me.roles.join('|')) {
          Me.role = role; // also when a post was taken away: the list below follows at once
          Me.roles = roles;
          postFrameCheck(myRoles());
          await Me.save();
        }
      } else {
        note = (r['error'] ?? '').toString();
      }
    } catch (e) {
      note = 'Server: $e';
    }
    if (mounted) setState(() {});
  }

  Map<String, dynamic> _who() => {'dev': Guard.dev, 'id': Me.uid, 'sid': Me.shownId};

  Future<void> _remove(String id) async {
    try {
      final r = await Guard.post('/ban/team', {..._who(), 'give': id, 'role': ''});
      note = r['ok'] == true ? 'Power removed from ID $id' : (r['error'] ?? 'error').toString();
    } catch (e) {
      note = 'Server: $e';
    }
    await _load();
  }

  /// owner 25 Dec: nobody puts a post on an ID any more except the owner - this sends him the request
  Future<void> _give(String role, String id) async {
    if (id.isEmpty) {
      setState(() => note = 'Write the user ID');
      return;
    }
    setState(() => note = 'Sending...');
    final e = await Posts.ask(id: id, role: role, up: Me.shownId, byUp: true);
    note = e.isEmpty ? 'Sent: ID $id to be $role. The owner has to approve it.' : e;
    await _load();
  }

  /// the post a person stands under: the highest one that I can give; '' = none of them
  static String _under(String roles, List<String> can) {
    final l = roles.split(', ');
    return can.firstWhere(l.contains, orElse: () => '');
  }

  Widget _person(Map x, List<String> mine) {
    final id = '${x['id']}', roles = '${x['role']}'.split(', ').where((r) => r.isNotEmpty);
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text('ID $id', style: const TextStyle(color: kText, fontWeight: FontWeight.w800)),
      subtitle: Text('${x['role']}', style: const TextStyle(color: kGold)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        TextButton(
            onPressed: () async {
              if (await letGo(context, id, 'ID $id', up: Me.shownId)) _load();
            },
            child: const Text('Give leave')),
        if (x['app'] != true)
          TextButton(
              onPressed: () {
                // a smaller power can do nothing to the same or a bigger one, and is told so (owner 2 Jan)
                final no = mayGive(mine, 'Host', roles);
                no.isEmpty ? _remove(id) : setState(() => note = 'Not done: $no');
              },
              child: const Text('Remove', style: TextStyle(color: Colors.redAccent))),
      ]),
    );
  }

  Widget _post(String r, List people, List wait, List<String> mine) {
    final ctl = ids.putIfAbsent(r, TextEditingController.new);
    return Card(
      color: kCard2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: PageStorageKey('post $r'),
        shape: const Border(),
        title: Text(r, style: const TextStyle(color: kText, fontWeight: FontWeight.w900)),
        trailing: Text('${people.length}${wait.isEmpty ? '' : ' + ${wait.length} waiting'}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900)),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        children: [
          Row(children: [
            Expanded(
              child: TextField(
                controller: ctl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: kText),
                decoration: InputDecoration(
                    hintText: 'User ID', hintStyle: const TextStyle(color: kSub), isDense: true, filled: true, fillColor: kCard, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => _give(r, ctl.text.trim()), child: Text('Make $r')),
          ]),
          for (final q in wait) ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('ID ${q['id']}', style: const TextStyle(color: kText)), trailing: const Text('waiting for the owner', style: TextStyle(color: kSub))),
          for (final x in people) _person(x as Map, mine),
          if (people.isEmpty && wait.isEmpty) const Padding(padding: EdgeInsets.only(top: 10), child: Text('Nobody yet', style: TextStyle(color: kSub))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mine = Me.roles.isNotEmpty ? Me.roles : [Me.role];
    final below = mine.every((r) => r.isEmpty) ? const <String>{} : postsBelow(mine);
    final can = [for (final r in kStaffRoles) if (below.contains(r)) r]; // only the posts below mine (owner 28 Dec)
    final rest = [for (final x in team) if (_under('${x['role']}', can).isEmpty) x];
    final body = <Widget>[
      Text(can.isEmpty ? 'Your role cannot give roles.' : 'Open a post: give it to an ID, or take it away. The owner approves every post.', style: const TextStyle(color: kSub)),
      if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(note, style: const TextStyle(color: kGold, fontWeight: FontWeight.w800))),
      const SizedBox(height: 8),
      for (final r in can)
        _post(r, [for (final x in team) if (_under('${x['role']}', can) == r) x], [for (final q in pending) if ('${q['role']}' == r) q], mine),
      if (rest.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text('Others in my team (${rest.length})', style: const TextStyle(color: kText, fontWeight: FontWeight.w800)),
        for (final x in rest) _person(x as Map, mine),
      ],
      const SizedBox(height: 10),
      const LeaveList(),
      OutlinedButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApplyPage())), child: const Text('Apply for a post for myself')),
    ];
    if (widget.embed) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body);
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, title: Text('My Team (${mine.join(', ')})')),
      body: ListView(padding: const EdgeInsets.all(16), children: body),
    );
  }
}

/// Owner gives roles (Super Admin, Admin, Reseller ...) to any ID.
class RolesPage extends StatefulWidget {
  const RolesPage({super.key});
  @override
  State<RolesPage> createState() => _RolesPageState();
}

class _RolesPageState extends State<RolesPage> {
  final idCtl = TextEditingController();
  List staff = [];
  List reqs = [];
  String note = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      // same server as Owner Panel (shutup): roles given here reach the phone within a minute
      final q = await Guard.post('/ban/teamlog', {'pass': Owner.pass});
      if (q['ok'] == true) reqs = (q['log'] as List?) ?? [];
      final r = await Guard.post('/ban/staff', {'pass': Owner.pass});
      if (r['ok'] == true) {
        final m = (r['staff'] as Map?) ?? {};
        staff = [for (final e in m.entries) {'id': e.key, 'role': e.value}];
      } else {
        note = (r['error'] ?? '').toString();
      }
    } catch (e) {
      note = 'Server: $e';
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, title: const Text('Roles')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
          controller: idCtl,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: kText),
          decoration: InputDecoration(
            hintText: 'User ID',
            hintStyle: const TextStyle(color: kSub),
            filled: true,
            fillColor: kCard2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 12),
        PowerPicker(idCtl: idCtl, pass: () => Owner.pass, onSaved: _load),
        const SizedBox(height: 10),
        Text(note, style: const TextStyle(color: kGold)),
        const SizedBox(height: 16),
        Text('Team log - who gave whom (${reqs.length})', style: const TextStyle(color: kText, fontSize: 16, fontWeight: FontWeight.w800)),
        for (final q in reqs.take(100))
          ListTile(
            dense: true,
            title: Text('${q['byRole']} ${q['by']} -> ID ${q['id']}: ${(q['role'] ?? '').toString().isEmpty ? 'removed' : q['role']}',
                style: const TextStyle(color: kText)),
            subtitle: Text(DateTime.fromMillisecondsSinceEpoch((q['at'] as num?)?.toInt() ?? 0).toString().substring(0, 16),
                style: const TextStyle(color: kSub, fontSize: 11)),
            onTap: () => idCtl.text = '${q['id']}',
          ),
        const SizedBox(height: 16),
        const Text('Staff', style: TextStyle(color: kText, fontSize: 16, fontWeight: FontWeight.w800)),
        for (final x in staff)
          ListTile(
            dense: true,
            title: Text('ID ${x['id']}', style: const TextStyle(color: kText)),
            trailing: Text('${x['role']}', style: const TextStyle(color: kGold)),
            onTap: () => idCtl.text = '${x['id']}',
          ),
      ]),
    );
  }
}
