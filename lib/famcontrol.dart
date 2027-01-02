// The owner's control over families (owner 1 Jan: "some keep dirty names, I must be able to remove their family or DP").
// A family is only a name that people wear; its picture and points are on the phone of its maker. So a removal is kept
// in the app settings of the owner (AppCfg 'famCut', the server takes them only with the owner password): every phone gets
// them with its usual check, stops showing that name or picture, and takes it off its own account if it is worn there.
// Coins, diamonds and the levels of the people are never touched.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'flavor.dart' show kVibe;
import 'guard.dart' show Guard;
import 'lvkeep.dart' show LvKeep;
import 'me.dart' show fmt, toast;
import 'notes.dart' show Sec, sendNote;
import 'owner.dart' show Owner;
import 'ownerplus.dart' show AppCfg;
import 'ownerpro.dart' show logMod;
import 'ownold.dart' show Old;
import 'ownplaces.dart' show OldFam;
import 'state.dart';
import 'toplist.dart' show ranked;
import 'ui.dart';
import 'vibe.dart' show VStore, famThumb;

class FamCut {
  /// small and big letters, and more or fewer spaces, make no other family
  static String norm(String n) => n.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static Map get all => AppCfg.c['famCut'] is Map ? AppCfg.c['famCut'] as Map : const {};
  static Map _of(String n) => all[norm(n)] is Map ? all[norm(n)] as Map : const {};

  /// the owner took this name away (the whole family, or only the name): nobody can use it
  static bool hidden(String n) => n.isNotEmpty && const ['gone', 'name'].contains(_of(n)['a']);

  /// the name to show for [n]: itself, the new name the owner gave, or '' when the family was removed
  static String shown(String n) {
    var x = n;
    for (var i = 0; i < 6 && hidden(x); i++) {
      x = _of(x)['a'] == 'name' ? '${_of(x)['to'] ?? ''}' : '';
    }
    return hidden(x) ? '' : x;
  }

  /// a mark for one picture, the same on every phone
  static String mark(String pic) {
    var h = 0x811c9dc5;
    for (final c in pic.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0xffffffff;
    }
    return '${pic.length}_${h.toRadixString(16)}';
  }

  /// this picture of this family was taken off by the owner (a new, clean one is allowed)
  static bool noPic(String n, String pic) => pic.isNotEmpty && _of(n)['p'] is List && (_of(n)['p'] as List).contains(mark(pic));

  /// rows of the family board without what the owner removed
  static List<Map<String, dynamic>> rows(List<Map<String, dynamic>> l) => [
        for (final r in l)
          if (!hidden('${r['name'] ?? ''}')) noPic('${r['name'] ?? ''}', '${r['pic'] ?? ''}') ? {...r, 'pic': ''} : r,
      ];

  static bool _busy = false;

  /// my own phone, after every look at the settings: my family, if the owner removed it or something of it
  static Future<void> applyMine() async {
    if (_busy || Me.family.isEmpty || all.isEmpty) return;
    _busy = true;
    try {
      await VStore.load();
      if (hidden(Me.family)) {
        final to = shown(Me.family);
        Old.add(OldFam.key(Me.family)); // this one, or one much like it, comes back only through the owner
        if (to.isEmpty) {
          Me.family = '';
          VStore.d.removeWhere((k, _) => k.startsWith('fam'));
          LvKeep.family('', 0, fresh: true);
        } else {
          // only the name goes: level, picture and notice of the family stay, and its maker may pick a better name at once
          final pts = LvKeep.famName == Me.family ? LvKeep.fam : 0;
          final had = VStore.d['famExp'] is int ? VStore.d['famExp'] as int : 0;
          Me.family = to;
          LvKeep.family(to, pts > had ? pts : had);
          VStore.d.remove('famRenamed');
        }
        await Me.save();
        await VStore.save();
      }
      if (_of(Me.family)['p'] is List) await famThumb(); // takes the picture off this phone if it is the removed one
    } catch (_) {
    } finally {
      _busy = false;
    }
  }

  /// what the settings are after one step of the owner. [act]: 'gone', 'name', 'pic', 'picok' (this picture is allowed again), or 'free' (the name is)
  static Map<String, dynamic> next(Map old, String name, String act, {String to = '', String pic = '', String id = '', int? at}) {
    final m = <String, dynamic>{for (final e in old.entries) if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map)};
    final k = norm(name), now = at ?? DateTime.now().millisecondsSinceEpoch;
    if (act == 'free') {
      m.remove(k);
      return m;
    }
    if (act == 'picok') {
      final e = Map<String, dynamic>.from(m[k] as Map? ?? {}), p = [...(e['p'] as List? ?? const [])]..remove(mark(pic));
      p.isEmpty ? e.remove('p') : e['p'] = p;
      e['p'] == null && e['a'] == null ? m.remove(k) : m[k] = e;
      return m;
    }
    final e = Map<String, dynamic>.from(m[k] as Map? ?? {})
      ..['n'] = name
      ..['at'] = now;
    if (id.isNotEmpty) e['id'] = id;
    if (act == 'pic') {
      final p = [...(e['p'] as List? ?? const []), mark(pic)];
      e['p'] = p.length > 8 ? p.sublist(p.length - 8) : p;
    } else {
      e['a'] = act;
      act == 'name' ? e['to'] = to : e.remove('to');
    }
    m[k] = e;
    if (act == 'name') {
      // the picture stays removed under the new name too; and the new name itself has to be free
      final t = norm(to), had = Map<String, dynamic>.from(m[t] as Map? ?? {})..remove('a')..remove('to');
      if (e['p'] is List) had['p'] = {...(had['p'] as List? ?? const []), ...(e['p'] as List)}.toList();
      had['p'] == null ? m.remove(t) : m[t] = {...had, 'n': to, 'at': now};
    }
    // every phone reads this: of pictures only the newest 200 are remembered, removed names stay all
    final pics = [for (final x in m.entries) if ((x.value as Map)['a'] == null) x]
      ..sort((a, b) => ((b.value as Map)['at'] as num? ?? 0).compareTo((a.value as Map)['at'] as num? ?? 0));
    for (final x in pics.skip(200)) {
      m.remove(x.key);
    }
    return m;
  }

  /// the owner does it. '' = done, else what went wrong (then nothing was changed)
  static Future<String> doIt(Fam f, String act, {String to = ''}) async {
    if (!Me.isOwner) return 'Only the app owner can do this';
    if (Owner.pass.isEmpty) return 'Open Owner Panel once and put your password';
    Map<String, dynamic> cut;
    try {
      final now = await Guard.post('/ban/config', {}); // the newest list: the server keeps only the last one sent
      if (now['ok'] != true || now['config'] is! Map) return 'No answer from the server - try again';
      final old = (now['config'] as Map)['famCut'];
      cut = next(old is Map ? old : const {}, f.name, act, to: to, pic: f.pic, id: f.maker);
      final r = await Guard.post('/ban/setconfig', {'pass': Owner.pass, 'config': {'famCut': cut}});
      if (r['ok'] != true) return '${r['error'] ?? 'Not saved'}';
      if (r['config'] is Map && (r['config'] as Map)['famCut'] is! Map) return 'The server did not save it';
    } catch (_) {
      return 'No answer from the server - try again';
    }
    AppCfg.c = {...AppCfg.c, 'famCut': cut};
    final what = {'gone': 'removed the family', 'name': 'changed the family name to "$to":', 'pic': 'removed the picture of the family', 'picok': 'allowed the picture again of the family', 'free': 'allowed the family name again:'}[act];
    logMod('$what "${f.name}"', {'name': f.maker.isEmpty ? f.name : 'ID ${f.maker}', 'sid': f.maker});
    await applyMine();
    if (act == 'free' || act == 'picok') return '';
    // what is already on the server, so that phones with an older app see it gone too. Each step for itself: the removal is
    // in force already, and whatever fails here is hidden by the phones
    await _clean(f, act, to);
    if (f.maker.isNotEmpty) {
      sendNote(Sec.family, f.maker, '', {
        'gone': '⚠️ Your family "${f.name}" was removed by the app owner. Your coins, diamonds and levels are not changed.',
        'name': '⚠️ The name of your family was changed by the app owner. It is "$to" now. Please use a clean name.',
        'pic': '⚠️ The picture of your family "${f.name}" was removed by the app owner. Please use a clean picture.',
      }[act]!);
    }
    return '';
  }

  static Future<void> _clean(Fam f, String act, String to) async {
    Future<void> step(Future<void> Function() go) async {
      try {
        await go().timeout(const Duration(seconds: 15));
      } catch (_) {}
    }

    final names = {f.name, ...f.names}.take(30).toList();
    final tops = Cloud.db.collection('tops').doc('family');
    await step(() async {
      final u = (await tops.get()).data()?['u'];
      final ch = <String, dynamic>{};
      num v = 0;
      var pic = '', sid = f.maker;
      for (final e in (u is Map ? u : const {}).entries) {
        if (norm('${e.key}') != norm(f.name) || e.value is! Map) continue;
        final r = e.value as Map;
        if (act == 'pic') {
          if ('${r['pic'] ?? ''}' == f.pic) ch['${e.key}'] = {'pic': ''};
          continue;
        }
        v += r['v'] is num ? r['v'] as num : 0;
        if (pic.isEmpty) pic = '${r['pic'] ?? ''}';
        if (sid.isEmpty) sid = '${r['sid'] ?? ''}';
        ch['${e.key}'] = FieldValue.delete();
      }
      // the points of the family go on under its new name
      if (act == 'name' && v > 0) ch[to] = {'name': to, 'sid': sid, 'v': FieldValue.increment(v), if (pic.isNotEmpty) 'pic': pic};
      if (ch.isNotEmpty) await tops.set({'u': ch}, SetOptions(merge: true));
    });
    if (act == 'pic') return;
    final now = act == 'name' ? to : '';
    Future<void> put(String col, String field, Map<String, dynamic> v) => step(() async {
          final q = await Cloud.db.collection(col).where(field, whereIn: names).limit(400).get();
          if (q.docs.isEmpty) return;
          final b = Cloud.db.batch();
          for (final d in q.docs) {
            b.update(d.reference, v);
          }
          await b.commit();
        });
    await put('pub', 'fam', {'fam': now});
    await put(kVibe ? 'v_rooms' : 'rooms', 'ownerFam', {'ownerFam': now});
    await put('famjoin', 'fam', act == 'name' ? {'fam': to} : {'st': 'left'}); // who applied or joined
  }
}

/// one family, as the owner's list shows it
class Fam {
  final String name;
  String maker, pic;
  num points = 0;
  final names = <String>{}; // the ways it is written
  final people = <String, String>{}; // ID -> name of who wears it
  Fam(this.name, {this.maker = '', this.pic = ''}) {
    names.add(name);
  }

  /// all families: from the board (points, picture) and from the cards of the people
  static List<Fam> list(List<Map<String, dynamic>> board, List<(String, Map<String, dynamic>)> cards) {
    final m = <String, Fam>{};
    Fam of(String n) => (m[FamCut.norm(n)] ??= Fam(n))..names.add(n);
    for (final r in FamCut.rows(board)) {
      final n = '${r['name'] ?? ''}';
      if (n.isEmpty) continue;
      final f = of(n)..points += r['v'] is num ? r['v'] as num : 0;
      if (f.pic.isEmpty) f.pic = '${r['pic'] ?? ''}';
      if (f.maker.isEmpty) f.maker = '${r['sid'] ?? ''}';
    }
    for (final (id, d) in cards) {
      final n = '${d['fam'] ?? ''}';
      if (n.isEmpty || FamCut.hidden(n)) continue;
      final f = of(n)..people[id] = '${d['name'] ?? ''}';
      final up = '${d['famUp'] ?? ''}'; // joined the family of this ID
      if (up.isNotEmpty) f.maker = up;
      if (f.maker.isEmpty) f.maker = id;
    }
    return m.values.toList()
      ..sort((a, b) {
        final c = b.points.compareTo(a.points);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
  }
}

/// one family looked up by its name, for the buttons outside the list
Future<Fam> famNamed(String name, {String maker = ''}) async {
  final f = Fam(name, maker: maker);
  try {
    final got = await Future.wait([
      Cloud.db.collection('tops').doc('family').get(),
      Cloud.db.collection('pub').where('fam', isEqualTo: name).limit(50).get(),
    ]).timeout(const Duration(seconds: 12));
    final l = Fam.list([for (final r in ranked((got[0] as DocumentSnapshot<Map<String, dynamic>>).data())) if (FamCut.norm('${r['name'] ?? ''}') == FamCut.norm(name)) r],
        [for (final d in (got[1] as QuerySnapshot<Map<String, dynamic>>).docs) (d.id, d.data())]);
    if (l.isNotEmpty) return l.first;
  } catch (_) {} // it can be removed by its name alone too
  return f;
}

/// Owner: what to do with this family. Every step asks once. true = something was changed
Future<bool> ownerFamSheet(BuildContext context, Fam f) async {
  if (!Me.isOwner) return false;
  final act = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 14),
          Avatar(f.name, pic: f.pic, size: 72),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
            child: Text(f.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ),
          Text([if (f.maker.isNotEmpty) 'Maker ID ${f.maker}', '${f.people.length} member(s)', '${fmt(f.points.toInt())} points'].join('  -  '),
              style: const TextStyle(color: kSub, fontSize: 12)),
          if (f.people.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Text([for (final p in f.people.entries.take(12)) '${p.value} (${p.key})'].join(', ') + (f.people.length > 12 ? ' ...' : ''),
                  textAlign: TextAlign.center, style: const TextStyle(color: kSub, fontSize: 12)),
            ),
          ListTile(
            leading: const Icon(Icons.text_fields_rounded, color: kGold),
            title: const Text('Change the family name'),
            subtitle: const Text('The family and its level stay. Nobody can use the old name again', style: TextStyle(color: kSub, fontSize: 12)),
            onTap: () => Navigator.pop(c, 'name'),
          ),
          ListTile(
            enabled: f.pic.isNotEmpty,
            leading: const Icon(Icons.hide_image_rounded, color: kGold),
            title: const Text('Remove the family picture (DP)'),
            subtitle: Text(f.pic.isEmpty ? 'This family shows no picture to others' : 'The family stays, everybody sees only its letter', style: const TextStyle(color: kSub, fontSize: 12)),
            onTap: () => Navigator.pop(c, 'pic'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever_rounded, color: Color(0xFFFF6B6B)),
            title: const Text('Remove the whole family', style: TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w800)),
            subtitle: const Text('Coins, diamonds and levels of its members stay', style: TextStyle(color: kSub, fontSize: 12)),
            onTap: () => Navigator.pop(c, 'gone'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
  if (act == null || !context.mounted) return false;
  final ctl = TextEditingController(text: 'Family ${f.maker}'.trim());
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: Text({'name': 'New name for "${f.name}"', 'pic': 'Remove the picture of "${f.name}"?', 'gone': 'Remove the family "${f.name}"?'}[act]!),
      content: act == 'name'
          ? TextField(controller: ctl, maxLength: 20, decoration: const InputDecoration(hintText: 'Family name'))
          : act == 'gone'
              ? Text('${f.people.length > 1 ? 'All ${f.people.length} people with this family name lose it. ' : ''}Nobody can make a family with this name again, until you allow it.')
              : null,
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(act == 'name' ? 'Change' : 'Remove')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final to = ctl.text.trim();
  if (act == 'name' && (to.length < 2 || FamCut.norm(to) == FamCut.norm(f.name))) {
    toast(context, 'Write another name (2+ letters)');
    return false;
  }
  final bad = await FamCut.doIt(f, act, to: to);
  if (context.mounted) toast(context, bad.isEmpty ? 'Done - every phone gets it within 2 minutes' : 'Not done: $bad');
  return bad.isEmpty;
}

/// Owner Panel > Families
class FamControlPage extends StatefulWidget {
  const FamControlPage({super.key});
  @override
  State<FamControlPage> createState() => _FamControlPageState();
}

class _FamControlPageState extends State<FamControlPage> {
  final _find = TextEditingController();
  List<Fam>? _all;
  String _err = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await AppCfg.pull();
      final got = await Future.wait([
        Cloud.db.collection('tops').doc('family').get(),
        Cloud.db.collection('pub').where('fam', isGreaterThan: '').limit(1000).get(),
      ]).timeout(const Duration(seconds: 20));
      final l = Fam.list(ranked((got[0] as DocumentSnapshot<Map<String, dynamic>>).data()),
          [for (final d in (got[1] as QuerySnapshot<Map<String, dynamic>>).docs) (d.id, d.data())]);
      if (!mounted) return;
      setState(() {
        _all = l;
        _err = '';
      });
    } catch (_) {
      if (mounted) setState(() => _err = 'No answer from the server - pull down to try again');
    }
  }

  Future<void> _free(String name) async {
    final bad = await FamCut.doIt(Fam(name), 'free');
    if (!mounted) return;
    toast(context, bad.isEmpty ? '"$name" can be used again' : 'Not done: $bad');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = _find.text.trim().toLowerCase();
    final l = [
      for (final f in _all ?? const <Fam>[])
        if (t.isEmpty || f.name.toLowerCase().contains(t) || f.maker == t || f.people.containsKey(t)) f
    ];
    final cut = [for (final e in FamCut.all.values) if (e is Map && e['a'] != null) e]..sort((a, b) => (b['at'] as num? ?? 0).compareTo(a['at'] as num? ?? 0));
    return Scaffold(
      appBar: AppBar(title: const Text('Families')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(12), physics: const AlwaysScrollableScrollPhysics(), children: [
          TextField(
            controller: _find,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(hintText: 'Family name or user ID', prefixIcon: Icon(Icons.search_rounded)),
          ),
          const SizedBox(height: 8),
          if (_err.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(_err, style: const TextStyle(color: Color(0xFFFF8A65)))),
          if (_all == null && _err.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (_all != null && l.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('No family found', style: TextStyle(color: kSub))),
          for (final f in l)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Avatar(f.name, pic: f.pic, size: 46),
              title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text([if (f.maker.isNotEmpty) 'ID ${f.maker}', '${f.people.length} member(s)', '${fmt(f.points.toInt())} points'].join('  -  '),
                  style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: const Icon(Icons.more_vert_rounded, color: kSub),
              onTap: () async {
                if (await ownerFamSheet(context, f) && mounted) _load();
              },
            ),
          if (cut.isNotEmpty) ...[
            const Padding(padding: EdgeInsets.fromLTRB(4, 18, 4, 4), child: Text('Removed names', style: TextStyle(color: kGold, fontWeight: FontWeight.w900))),
            for (final e in cut)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('${e['n']}', maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text([e['a'] == 'name' ? 'Now "${e['to']}"' : 'Family removed', if ('${e['id'] ?? ''}'.isNotEmpty) 'ID ${e['id']}'].join('  -  '),
                    style: const TextStyle(color: kSub, fontSize: 12)),
                trailing: TextButton(onPressed: () => _free('${e['n']}'), child: const Text('Allow again')),
              ),
          ],
        ]),
      ),
    );
  }
}
