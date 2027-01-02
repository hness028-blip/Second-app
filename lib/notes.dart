// Messages the app writes by itself (owner 1 Jan: everything official in ONE place, every kind in its own section, never
// mixed into a chat with a person). Each section is a chat of its own, chats/{myID_COINS}, _SALARY, _POSTS, _COMPLAINTS,
// _ALERTS; 'by' / 'byName' on a line = who did it.
// Older versions wrote these lines into the chat of the two people. Nothing is moved or deleted there: such lines are
// known by their words (secOf) and shown in their section instead of the chat.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'dm.dart' show putPmAs, sendPmAs;
import 'state.dart';

enum Sec {
  complaints('COMPLAINTS', 'Complaints', 'Complaints, reports and the answers', Icons.inbox_rounded, Color(0xFF2476E0)),
  coins('COINS', 'Coin receipts', 'Coins given, taken back, arrived', Icons.monetization_on_rounded, Color(0xFFD9780E)),
  salary('SALARY', 'Salary', 'Salary sent, paid, taken off', Icons.payments_rounded, Color(0xFF1F8A5B)),
  posts('POSTS', 'Posts and team', 'Requests for a post, joining and leaving a team', Icons.groups_rounded, Color(0xFF7B3CFF)),
  family('FAMILY', 'Families', 'Who wants to join which family, and the answers', Icons.diversity_3_rounded, Color(0xFF0F8A8A)),
  cp('CP', 'CP requests', 'Who sent a CP card to whom', Icons.favorite_rounded, Color(0xFFD8337A)),
  alerts('ALERTS', 'Alerts', 'Somebody used your name, ID or "official"', Icons.warning_amber_rounded, Color(0xFFC8324A));

  final String id, title, about;
  final IconData icon;
  final Color color;
  const Sec(this.id, this.title, this.about, this.icon, this.color);

  /// what it is called on my phone: ALERTS of a normal person are the app owner's own notices to that person
  String get head => this == alerts && !Me.isOwner ? 'Notices' : title;
  String get hint => this == alerts && !Me.isOwner ? 'What the app owner changed on your profile' : about;

  static Sec? byId(String id) {
    for (final s in values) {
      if (s.id == id) return s;
    }
    return null;
  }
}

final _words = <Sec, RegExp>{
  Sec.coins: RegExp(r'^(🪙|➖) .+ coins were (added to|taken back from) your (reseller stock|account)\.'),
  Sec.salary: RegExp(r'^(💵 I sent you my salary: |I took back my salary of week |✅ I paid your salary: |✅ Settled: .+ salaries you paid|'
      r'✅ .+ of your salary was given back \(|⚠️ .+ was taken off your salary\.|✅ Your part as .+ was paid: |✅ SALARY PAID: )'),
  Sec.posts: RegExp(r'^(.*\(ID \d+\) wants to (leave the team of ID \d+|be )|✅ You left the team of ID \d+|Your request to leave the team of ID \d+ was not approved\.|'
      r'✅ Your request is approved: you are |Your request to be .+ was not approved\.)'),
  Sec.complaints: RegExp(r'^(✅ Your complaint \(|📩 COMPLAINT: |🚩 REPORT from |.*\(ID \d+\) reported a private message of )'),
};

/// the section these words belong to; null = no words of the app
Sec? secOfText(String t) {
  final line = t.split('\n').first;
  for (final e in _words.entries) {
    if (e.value.hasMatch(line)) return e.key;
  }
  return null;
}

/// a line of a chat between two people. What a person typed always carries 'tier', so nobody can type himself into Official.
Sec? secOf(Map<String, dynamic> m) =>
    m['type'] != 'text' || m.containsKey('tier') || m.containsKey('rq') ? null : secOfText('${m['text'] ?? ''}');

/// the app writes to [to], into the section [s] of that person
/// [quiet]: everyday things the owner only looks at (owner 1 Jan), no alert, so what waits for his yes is not buried
Future<void> sendNote(Sec s, String to, String toName, String text, {bool quiet = false}) async {
  if (to.isEmpty || to == Me.shownId) return;
  try {
    await sendPmAs(s.id, s.title, to, toName, text, {'by': Me.shownId, 'byName': Me.name}, quiet);
  } catch (_) {}
}

/// the same as a part of a bigger step (a request and its message): never the one without the other
void putNote(WriteBatch w, Sec s, String to, String toName, String text, {bool quiet = false}) {
  if (to.isEmpty || to == Me.shownId) return;
  putPmAs(w, s.id, s.title, to, toName, text, {'by': Me.shownId, 'byName': Me.name}, quiet);
}

/// what a line of Official asks for, when it can be answered right there
enum Ask { post, leave, family, old }

final _post = RegExp(r'^.*\(ID (\d+)\) wants to be ([A-Za-z -]+)$'), _leave = RegExp(r'^.*\(ID (\d+)\) (?:wants to|should) leave the team of ID (\d+)$');
final _old = RegExp(r'^.*\(ID (\d+)\) wants the old (name|profile picture|room name|room picture|family name|family picture) back$');
final _fam = RegExp(r'^.*\(ID (\d+)\) wants to join your family ');

/// (kind, name of its document). Lines of older versions say it in the same words. The last ID of the line counts: a person
/// can write "(ID 5) wants to be" into his own name, never after it.
(Ask, String)? askOf(Sec sec, String text, String me) {
  final line = text.split('\n').first;
  if (sec == Sec.posts) {
    final p = _post.firstMatch(line), l = _leave.firstMatch(line);
    if (p != null) return (Ask.post, '${p[1]}_${p[2]!.replaceAll(' ', '')}');
    if (l != null) return (Ask.leave, '${l[1]}_${l[2]}');
  }
  if (sec == Sec.alerts) {
    final o = _old.firstMatch(line);
    if (o != null) return (Ask.old, '${o[1]}_${const {'name': 'name', 'profile picture': 'pic', 'room name': 'rname', 'room picture': 'rpic', 'family name': 'fname', 'family picture': 'fpic'}[o[2]]}');
  }
  final f = sec == Sec.family ? _fam.firstMatch(line) : null;
  return f == null ? null : (Ask.family, '${f[1]}_$me');
}

int _ms(Object? at) => at is Timestamp ? at.millisecondsSinceEpoch : 0;

/// 'I deleted this chat' (owner 2 Jan): everything before this moment is gone from MY Messages only. 0 = never deleted.
/// The messages themselves stay on the server, for the other person and for the owner.
int goneAt(Map<String, dynamic>? card, String me) => _ms((card?['gone'] as Map?)?[me]);

/// the card after [me] deleted the chat with everything up to [upTo] (the newest line seen, 0 = all there is).
/// A message that came in at the same moment was not seen yet, so it stays and so does its unread mark.
({int gone, int unread}) goneCard(Map<String, dynamic> card, String me, {int upTo = 0, int seen = 0}) {
  final at = _ms(card['at']), un = (card['unread'] as Map?)?[me];
  return (gone: (upTo == 0 || '${card['lastFrom']}' == me ? max(at, upTo) : upTo) + 1, unread: max(0, (un is num ? un.toInt() : 0) - seen));
}

class Note {
  final String id, text, who, name; // who / name: the other person
  final bool mine; // I sent it
  final Sec sec;
  final int ms;
  const Note(this.id, this.sec, this.text, this.ms, {this.who = '', this.name = '', this.mine = false});

  /// a line of a section; who it is about comes from 'by', or from the first "name (ID 123456)" in older texts
  factory Note.line(String id, Sec sec, Map<String, dynamic> m) {
    final text = '${m['text'] ?? ''}';
    var who = '${m['by'] ?? ''}', name = '${m['byName'] ?? ''}';
    if (who.isEmpty) {
      for (final x in RegExp(r'([^\n:]*)\(ID (\d+)\)').allMatches(text)) {
        if (x[2] == '143' || x[2] == Me.shownId) continue;
        who = x[2]!;
        name = x[1]!.replaceFirst(RegExp(r'^.*REPORT from '), '').trim();
        break;
      }
    }
    return Note(id, sec, text, m['at'] == null ? DateTime.now().millisecondsSinceEpoch : _ms(m['at']), who: who, name: name);
  }

  Map<String, dynamic> toJson() => {'i': id, 's': sec.id, 't': text, 'm': ms, 'w': who, 'n': name, if (mine) 'o': 1};
  static Note? from(Map j) {
    final s = Sec.byId('${j['s']}');
    return s == null ? null : Note('${j['i']}', s, '${j['t']}', (j['m'] as num).toInt(), who: '${j['w']}', name: '${j['n']}', mine: j['o'] == 1);
  }
}

/// what was found in one chat whose last line is from the app
class Scan {
  final int at; // the 'at' of the chat card then
  final String real; // the newest real line, '' = none
  final int realMs;
  final bool full; // not read to its end
  final Map<Sec, int> unread;
  final List<Note> notes;
  Scan(this.at, {this.real = '', this.realMs = 0, this.full = false, Map<Sec, int>? unread, List<Note>? notes})
      : unread = unread ?? {},
        notes = notes ?? [];

  /// [msgs] newest first. In the ALERTS chat every line is the app's; the ones without other words stay alerts.
  factory Scan.read(Iterable<(String, Map<String, dynamic>)> msgs,
      {required String me, required String other, String name = '', required int at, int unread = 0, bool full = false}) {
    final app = Sec.byId(other) != null;
    final un = <Sec, int>{}, notes = <Note>[];
    var real = '', realMs = 0, n = 0;
    for (final (id, m) in msgs) {
      final mine = '${m['from']}' == me, s = secOf(m);
      if (!mine && n++ < unread && s != null) un[s] = (un[s] ?? 0) + 1;
      if (s != null) {
        if (!app) notes.add(Note(id, s, '${m['text']}', _ms(m['at']), who: other, name: name, mine: mine));
      } else if (real.isEmpty) {
        final t = '${m['text'] ?? ''}';
        real = m['type'] == 'image' ? '📷 Picture' : t.isEmpty ? '...' : app ? t.split('\n').first : t;
        realMs = _ms(m['at']);
      }
    }
    return Scan(at, real: real, realMs: realMs, full: full, unread: un, notes: notes);
  }

  Map<String, dynamic> toJson() => {
        'a': at, 'r': real, 'rm': realMs, if (full) 'f': 1,
        'u': {for (final e in unread.entries) e.key.id: e.value},
        'n': [for (final n in notes) n.toJson()],
      };
  static Scan from(Map j) => Scan((j['a'] as num).toInt(),
      real: '${j['r']}',
      realMs: (j['rm'] as num).toInt(),
      full: j['f'] == 1,
      unread: {for (final e in (j['u'] as Map).entries) if (Sec.byId('${e.key}') != null) Sec.byId('${e.key}')!: (e.value as num).toInt()},
      notes: [for (final n in j['n'] as List) Note.from(n as Map)].nonNulls.toList());
}

class ChatLine {
  final String id, name, pic, last;
  final int ms, unread;
  const ChatLine(this.id, this.name, this.pic, this.last, this.ms, this.unread);
}

class SecInfo {
  int unread = 0, ms = 0;
  String last = '';
  final left = <String, int>{}; // chat -> its unread count once this section was read
  void _see(String t, int at) {
    if (t.isEmpty || at < ms) return;
    ms = at;
    last = t.split('\n').first;
  }
}

/// the list of Messages, taken apart: people, and the sections of Official
class Inbox {
  final people = <ChatLine>[];
  final secs = {for (final s in Sec.values) s: SecInfo()};
  final need = <String>[]; // chats to look into
  int get unread => secs.values.fold(0, (a, s) => a + s.unread);

  /// the newest line that was not read yet; '' once everything is read (owner 2 Jan: a read notice stayed on show for ever)
  String get fresh {
    final l = secs.values.where((s) => s.unread > 0 && s.last.isNotEmpty).toList()..sort((a, b) => b.ms.compareTo(a.ms));
    return l.isEmpty ? '' : l.first.last;
  }

  Inbox(Iterable<(String, Map<String, dynamic>)> chats, Map<String, Scan> scans, String me) {
    void count(Sec s, String chat, int n, int all) {
      if (n <= 0) return;
      secs[s]!.unread += n;
      secs[s]!.left[chat] = all - (secs[s]!.left.containsKey(chat) ? all - secs[s]!.left[chat]! : 0) - n;
    }

    for (final (id, d) in chats) {
      final other = ((d['ids'] as List?) ?? const []).map((e) => '$e').firstWhere((e) => e != me, orElse: () => '');
      if (other.isEmpty) continue;
      final last = '${d['last'] ?? ''}', at = d['at'] == null ? DateTime.now().millisecondsSinceEpoch : _ms(d['at']);
      final un = (d['unread'] as Map?)?[me], all = un is num ? max(0, un.toInt()) : 0;
      final app = Sec.byId(other), words = secOfText(last), scan = scans[id];
      final ok = scan != null && scan.at == at;
      for (final n in scan?.notes ?? const <Note>[]) {
        secs[n.sec]!._see(n.text, n.ms);
      }
      var rest = all;
      final gone = goneAt(d, me);
      void person(String name, String pic, String line, int ms) {
        if (ms >= gone) people.add(ChatLine(other, name, pic, line, ms, rest));
      }

      void noted() {
        for (final e in scan!.unread.entries) {
          final n = min(e.value, rest);
          count(e.key, id, n, all);
          rest -= n;
        }
      }

      if (app != null) {
        final s = app == Sec.alerts ? words ?? app : app;
        secs[s]!._see(last, at);
        if (app == Sec.alerts) {
          if (ok) {
            noted();
            secs[app]!._see(scan.real, scan.realMs);
            count(app, id, rest, all);
            continue;
          }
          if (d['at'] != null) need.add(id);
        }
        count(s, id, rest, all);
        continue;
      }
      final name = '${(d['names'] as Map?)?[other] ?? other}', pic = '${(d['pics'] as Map?)?[other] ?? ''}';
      if (words != null && ok) {
        noted();
        if (scan.real.isEmpty && !scan.full && scan.notes.isNotEmpty) {
          count(scan.notes.first.sec, id, rest, all);
          continue; // nothing but lines of the app: no chat
        }
        if (scan.real.isNotEmpty) {
          person(name, pic, scan.real, scan.realMs);
          continue;
        }
      } else if (words != null && d['at'] != null) {
        need.add(id);
      }
      person(name, pic, last, at);
    }
    people.sort((a, b) => b.ms.compareTo(a.ms));
  }
}

/// what was found, kept on the phone: a chat is looked into once, and again only after a new line of an older app
class NoteStore extends ChangeNotifier {
  static final NoteStore i = NoteStore();
  final scans = <String, Scan>{};
  final _busy = <String>{}, _failed = <String>{};
  final _wait = <String, Map<String, dynamic>>{};
  String _for = '';
  bool _ready = false;
  Timer? _save;

  static String get _key => 'officialNotes_${Me.shownId}';

  Future<void> open() async {
    final me = Me.shownId;
    if (me.isEmpty || _for == me) return;
    _for = me;
    _ready = false;
    scans.clear();
    _busy.clear();
    _failed.clear();
    _wait.clear();
    try {
      final j = jsonDecode((await SharedPreferences.getInstance()).getString(_key) ?? '{}') as Map;
      if (_for != me) return;
      for (final e in j.entries) {
        scans.putIfAbsent('${e.key}', () => Scan.from(e.value as Map));
      }
    } catch (_) {}
    if (_for != me) return;
    _ready = true;
    notifyListeners();
  }

  void _keep() {
    _save?.cancel();
    final me = _for, key = _key;
    _save = Timer(const Duration(seconds: 1), () async {
      if (me != _for) return;
      final t = jsonEncode({for (final e in scans.entries) e.key: e.value.toJson()});
      (await SharedPreferences.getInstance()).setString(key, t);
    });
  }

  void look(Map<String, Map<String, dynamic>> chats) {
    if (!_ready) return;
    _wait.addAll(chats);
    _next();
  }

  void _next() {
    while (_busy.length < 4 && _wait.isNotEmpty) {
      final id = _wait.keys.first, d = _wait.remove(id)!;
      if (_busy.contains(id) || _failed.contains('$id ${_ms(d['at'])}') || scans[id]?.at == _ms(d['at'])) continue;
      _busy.add(id);
      unawaited(_look(id, d));
    }
  }

  Future<void> _look(String id, Map<String, dynamic> d) async {
    final me = _for, at = _ms(d['at']);
    try {
      final other = ((d['ids'] as List?) ?? const []).map((e) => '$e').firstWhere((e) => e != me, orElse: () => '');
      final un = (d['unread'] as Map?)?[me];
      late Scan s;
      for (final max in const [30, 300]) {
        final q = await Cloud.db.collection('chats').doc(id).collection('msgs').orderBy('at', descending: true).limit(max).get().timeout(const Duration(seconds: 15));
        // from the phone's own store without internet: maybe not all of it, so nothing is hidden because of it
        if (q.metadata.isFromCache) throw 'offline';
        s = Scan.read([for (final m in q.docs) (m.id, m.data())],
            me: me, other: other, name: '${(d['names'] as Map?)?[other] ?? ''}', at: at, unread: un is num ? un.toInt() : 0, full: q.docs.length >= max);
        if (!s.full || s.real.isNotEmpty) break;
      }
      if (me != _for) return;
      _merge(s, scans[id]?.notes ?? const []);
      scans[id] = s;
      _keep();
      notifyListeners();
    } catch (_) {
      if (me == _for) _failed.add('$id $at'); // tried again when the app is opened the next time
    } finally {
      if (me == _for) {
        _busy.remove(id);
        _next();
      }
    }
  }

  static bool _merge(Scan s, List<Note> more) {
    final have = {for (final n in s.notes) n.id};
    final add = [for (final n in more) if (!have.contains(n.id)) n];
    if (add.isEmpty) return false;
    s.notes
      ..addAll(add)
      ..sort((a, b) => b.ms.compareTo(a.ms));
    return true;
  }

  /// lines of the app seen in an opened chat
  void add(String chat, List<Note> notes) {
    if (!_ready || notes.isEmpty) return;
    if (_merge(scans[chat] ??= Scan(-1), notes)) {
      _keep();
      notifyListeners();
    }
  }

  /// a section was opened: only its own unread ones are read now
  void read(Sec s, Inbox box) {
    for (final e in box.secs[s]!.left.entries) {
      Cloud.db.collection('chats').doc(e.key).set({'unread': {Me.shownId: max(0, e.value)}}, SetOptions(merge: true)).catchError((_) {});
      final c = scans[e.key];
      if (c == null || c.unread.isEmpty) continue;
      c.unread.remove(s);
      _keep();
    }
  }

  List<Note> of(Sec s) => [for (final c in scans.values) for (final n in c.notes) if (n.sec == s) n];
}

/// the chats of this ID, taken apart; looks into older chats by itself
class InboxBuilder extends StatefulWidget {
  final Widget Function(BuildContext, Inbox?, Object? error) builder;
  const InboxBuilder(this.builder, {super.key});
  @override
  State<InboxBuilder> createState() => _InboxBuilderState();
}

class _InboxBuilderState extends State<InboxBuilder> {
  final me = Me.shownId;
  late final chats = Cloud.db.collection('chats').where('ids', arrayContains: me).snapshots();

  @override
  void initState() {
    super.initState();
    unawaited(NoteStore.i.open());
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: chats,
        builder: (_, s) => ListenableBuilder(
          listenable: NoteStore.i,
          builder: (c, _) {
            if (!s.hasData) return widget.builder(c, null, s.error);
            final docs = {for (final d in s.data!.docs) d.id: d.data()};
            final box = Inbox([for (final e in docs.entries) (e.key, e.value)], NoteStore.i.scans, me);
            if (box.need.isNotEmpty) scheduleMicrotask(() => NoteStore.i.look({for (final id in box.need) id: docs[id]!}));
            return widget.builder(c, box, null);
          },
        ),
      );
}
