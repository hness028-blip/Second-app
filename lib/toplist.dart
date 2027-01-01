// The whole list behind the Charm / CP / Family cards of Home (owner 31 Dec: a tap showed nothing; "who is on 1, 2, 3,
// 4, 5" with the IDs). Real people of the app only, the same boards as the cards.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'famcontrol.dart' show FamCut, famNamed, ownerFamSheet;
import 'me.dart' show fmt;
import 'social.dart' show freshPublic, ii, showUserCard;
import 'state.dart';
import 'ui.dart';

const _ink = Color(0xFF2A1A10), _soft = Color(0xFF8A6A4A);
const _boards = ['charm', 'cp2', 'family', 'wealth'], _titles = ['Charm', 'CP', 'Family', 'Wealth'];
const _what = ['Who got the most gifts', 'Couples: gifts to each other', 'Gifts sent by the family, with the ID of its maker', 'Who sent the most gifts'];

/// everybody of a board, biggest first; 'key' = who it is (user, couple or family)
List<Map<String, dynamic>> ranked(Map<String, dynamic>? doc) {
  final u = doc?['u'];
  if (u is! Map) return const [];
  final l = [for (final e in u.entries) if (e.value is Map) <String, dynamic>{...Map<String, dynamic>.from(e.value as Map), 'key': e.key.toString()}];
  num v(Map m) => m['v'] is num ? m['v'] as num : 0;
  // the same points: always the same order on every phone, or the two would swap places by themselves
  l.sort((a, b) {
    final c = v(b).compareTo(v(a));
    return c != 0 ? c : (a['key'] as String).compareTo(b['key'] as String);
  });
  return l;
}

/// A board as the server has it (owner 1 Jan: a place must not change by itself). The phone's own copy is old, or holds only
/// the gift just sent from here: shown first, it put the wrong person on TOP 1 until the server answered.
/// Without an answer for [wait] (no net) the old copy is shown, but never one with gifts that have not reached the server.
Stream<DocumentSnapshot<Map<String, dynamic>>> boardNow(String board) =>
    settled(Cloud.db.collection('tops').doc(board).snapshots(includeMetadataChanges: true));

Stream<DocumentSnapshot<Map<String, dynamic>>> settled(Stream<DocumentSnapshot<Map<String, dynamic>>> from,
    {Duration wait = const Duration(seconds: 4)}) {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? sub;
  Timer? late;
  DocumentSnapshot<Map<String, dynamic>>? old;
  var shown = false, waited = false;
  late final StreamController<DocumentSnapshot<Map<String, dynamic>>> c;
  void give(DocumentSnapshot<Map<String, dynamic>> s) {
    shown = true;
    c.add(s);
  }

  c = StreamController(
    onListen: () {
      late = Timer(wait, () {
        waited = true;
        if (!shown && old != null) give(old!);
      });
      sub = from.listen((s) {
        if (!s.metadata.isFromCache) {
          give(s);
        } else if (!shown && !s.metadata.hasPendingWrites) {
          old = s;
          if (waited) give(s);
        }
      }, onError: c.addError, onDone: c.close);
    },
    onCancel: () {
      late?.cancel();
      return sub?.cancel();
    },
  );
  return c.stream;
}

/// the one or two people of a row: uid, sid, name, pic. [ids] = user or family -> ID, for rows saved before their IDs were
List<Map<String, dynamic>> peopleOf(int kind, Map<String, dynamic> m, Map<String, String> ids) {
  String s(String k) => (m[k] ?? '').toString();
  if (kind == 2) {
    final maker = s('sid').isNotEmpty ? s('sid') : ids[s('key')] ?? '';
    return [{'uid': '', 'sid': maker, 'name': s('name'), 'pic': s('pic')}];
  }
  if (kind != 1) return [{'uid': s('key'), 'sid': s('sid'), 'name': s('name'), 'pic': s('pic')}];
  final uid = s('key').split('_'), name = s('name').split(' & '), sid = s('sid').split(' & ');
  String at(List<String> l, int i) => l.length > i ? l[i] : '';
  return [
    for (var i = 0; i < 2; i++)
      {'uid': at(uid, i), 'sid': at(sid, i).isNotEmpty ? at(sid, i) : ids[at(uid, i)] ?? '', 'name': at(name, i), 'pic': s(i == 0 ? 'pic' : 'pic2')},
  ];
}

/// family -> ID of its maker; two people with the same family name: nobody is shown rather than the wrong one
Map<String, String> makersOf(List<(String, String)> cards) {
  final m = <String, String>{}, two = <String>{};
  for (final (fam, id) in cards) {
    if (m.containsKey(fam) && m[fam] != id) two.add(fam);
    m[fam] = id;
  }
  two.forEach(m.remove);
  return m;
}

class TopListPage extends StatefulWidget {
  final int kind; // 0 Charm, 1 CP, 2 Family, 3 Wealth
  const TopListPage(this.kind, {super.key});
  @override
  State<TopListPage> createState() => _TopListPageState();
}

class _TopListPageState extends State<TopListPage> {
  late int kind = widget.kind;
  late var _doc = _open();
  Map<String, String> _ids = const {}, _makers = const {};

  Stream<DocumentSnapshot<Map<String, dynamic>>>? _open() {
    if (kind == 1 && _ids.isEmpty) _loadIds();
    if (kind == 2 && _makers.isEmpty) _loadMakers();
    return Cloud.user == null ? null : boardNow(_boards[kind]);
  }

  Future<void> _loadIds() async {
    if (Cloud.user == null) return;
    try {
      final got = await Future.wait([for (final b in const ['wealth', 'charm']) Cloud.db.collection('tops').doc(b).get()]);
      final m = <String, String>{for (final d in got) for (final r in ranked(d.data())) if ((r['sid'] ?? '').toString().isNotEmpty) r['key'].toString(): r['sid'].toString()};
      if (mounted) setState(() => _ids = m);
    } catch (_) {} // the list is there without the IDs
  }

  /// families saved before the ID of their maker was: the public cards know who wears the family
  Future<void> _loadMakers() async {
    if (Cloud.user == null) return;
    try {
      final d = await Cloud.db.collection('tops').doc('family').get();
      final need = [for (final r in ranked(d.data()).take(30)) if ((r['sid'] ?? '').toString().isEmpty) r['key'].toString()];
      if (need.isEmpty) return;
      final q = await Cloud.db.collection('pub').where('fam', whereIn: need).limit(60).get();
      final m = makersOf([for (final p in q.docs) (p.data()['fam'].toString(), p.id)]);
      if (mounted) setState(() => _makers = m);
    } catch (_) {} // the list is there without the IDs
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFFFF3E2),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF7A040),
          foregroundColor: _ink,
          elevation: 0,
          title: const Text('Top list', style: TextStyle(color: _ink, fontWeight: FontWeight.w900)),
        ),
        body: Column(children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF7A040), Color(0xFFFFF3E2)])),
            child: Row(children: [
              for (var i = 0; i < _titles.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (kind == i) return;
                      setState(() {
                        kind = i;
                        _doc = _open();
                      });
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: i == kind ? const LinearGradient(colors: [Color(0xFFB3261E), Color(0xFF7A0F0C)]) : null,
                        color: i == kind ? null : const Color(0xCCFFFFFF),
                        border: Border.all(color: const Color(0xFFE9B45A)),
                      ),
                      child: FittedBox(child: Text(_titles[i], style: TextStyle(fontWeight: FontWeight.w900, color: i == kind ? const Color(0xFFFFE39A) : _ink))),
                    ),
                  ),
                ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(_what[kind], textAlign: TextAlign.center, style: const TextStyle(color: _soft, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              key: ValueKey(kind),
              stream: _doc,
              builder: (_, s) => !s.hasData && !s.hasError && _doc != null
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFB3261E)))
                  : s.hasError
                      ? const Center(child: Text('No answer from the server - try again', style: TextStyle(color: _soft)))
                      : TopRows(kind, kind == 2 ? FamCut.rows(ranked(s.data?.data())) : ranked(s.data?.data()), kind == 2 ? _makers : _ids),
            ),
          ),
        ]),
      );
}

class TopRows extends StatelessWidget {
  final int kind;
  final List<Map<String, dynamic>> list;
  final Map<String, String> ids;
  const TopRows(this.kind, this.list, this.ids, {super.key});

  Future<void> _card(BuildContext context, Map<String, dynamic> p) async {
    if (p['sid'] == '') return;
    // the board keeps the name and picture of the last gift: the public card is newer
    final f = await freshPublic({'sid': p['sid'], 'uid': p['uid']});
    // a family row opens its maker: never with the name and picture of the family
    if (context.mounted) await showUserCard(context, {if (kind != 2) ...p, ...f});
  }

  Widget _place(int i) => SizedBox(
        width: 40,
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: i > 2
                ? null
                : BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: const [
                          [Color(0xFFFFE57A), Color(0xFFE09A10)],
                          [Color(0xFFF1F4F8), Color(0xFF9AA6B5)],
                          [Color(0xFFF2BE8E), Color(0xFFB0692E)],
                        ][i])),
            child: FittedBox(child: Text('${i + 1}', style: const TextStyle(color: _ink, fontSize: 16, fontWeight: FontWeight.w900))),
          ),
        ),
      );

  Widget _person(BuildContext context, Map<String, dynamic> p, bool gold) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _card(context, p),
        child: Row(children: [
          Avatar(p['name'] as String, pic: p['pic'] as String, size: kind == 1 ? 38 : 46, ring: gold),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p['name'] as String,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w800)),
              if (p['sid'] != '') Text('ID ${p['sid']}', style: const TextStyle(color: _soft, fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) return const Center(child: Text('Nobody here yet - send gifts to get on the list', style: TextStyle(color: _soft)));
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(12, 4, 12, 16 + MediaQuery.of(context).padding.bottom),
      itemCount: list.length > 100 ? 100 : list.length,
      itemBuilder: (context, i) {
        final people = peopleOf(kind, list[i], ids);
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.fromLTRB(6, 9, 12, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: i < 3 ? const Color(0xFFFFE9BE) : Colors.white,
            border: Border.all(color: i < 3 ? const Color(0xFFE9B45A) : const Color(0xFFF3DFC0)),
          ),
          child: Row(children: [
            _place(i),
            const SizedBox(width: 6),
            Expanded(
              child: Column(children: [
                for (var k = 0; k < people.length; k++) ...[
                  if (k > 0) const SizedBox(height: 6),
                  _person(context, people[k], i < 3),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            Text(fmt(ii(list[i]['v'], 0)), style: const TextStyle(color: Color(0xFFB3261E), fontSize: 14, fontWeight: FontWeight.w900)),
            // the owner: change the name, remove the picture or the family, right from the list
            if (kind == 2 && Me.isOwner)
              IconButton(
                tooltip: 'Family control',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.admin_panel_settings_rounded, color: Color(0xFFB3261E)),
                onPressed: () async {
                  final f = await famNamed('${list[i]['name'] ?? ''}', maker: people.first['sid'] as String);
                  if (context.mounted) await ownerFamSheet(context, f);
                },
              ),
          ]),
        );
      },
    );
  }
}
