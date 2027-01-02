// Everybody I have a CP with (owner 2 Jan): ONE Love CP, as many of the other kinds as I like, also several kinds with the
// same person. A new CP never ends another one; each ends only with its own Separation card. Nothing but the rules, no screen.
// Before, a CP was 'name -> kind': a second kind with the same person replaced the first, and a new name lost it.
// Older apps still read 'cps' ('name|kind') and know nothing of the rest:
//   cpu  next to cps, the same order: 'uid|kind', or 'uid|kind|0' when it is switched off for the mics
//   cpx  what I ended: 'uid|kind'. It counts also while the other person's phone is off and still says we have it.

const kCpOrder = ['Couple', 'Brother', 'Sister', 'Best Friend', 'Cousin', 'Relative'];
int _place(String type) => kCpOrder.contains(type) ? kCpOrder.indexOf(type) : kCpOrder.length;

class Cp {
  String uid; // '' = not looked up yet (a CP from an older app)
  String name;
  final String type;
  int at; // when it was asked for, by the server's clock; 0 = from an older app
  bool off; // not between the mics
  bool fresh; // the board of the levels does not know yet that it begins at zero (CpPts.begin)
  List<String> was; // the names before this one
  Cp({this.uid = '', required this.name, required this.type, this.at = 0, this.off = false, this.fresh = false, List<String>? was}) : was = was ?? [];

  factory Cp.of(Map m) => Cp(
      uid: '${m['u'] ?? ''}', name: '${m['n'] ?? ''}', type: '${m['t'] ?? 'Couple'}', at: m['a'] is num ? (m['a'] as num).toInt() : 0,
      off: m['o'] == true, fresh: m['f'] == true, was: [for (final x in (m['w'] as List?) ?? const []) '$x']);
  Map<String, dynamic> get map => {'u': uid, 'n': name, 't': type, 'a': at, if (off) 'o': true, if (fresh) 'f': true, if (was.isNotEmpty) 'w': was};

  bool get love => type == 'Couple';
  bool isWith(String u, String n) => uid.isNotEmpty && u.isNotEmpty ? uid == u : n.isNotEmpty && (name == n || was.contains(n));

  /// he has a new name
  void rename(String n) {
    if (n.isEmpty || n == name) return;
    was = [name, ...was.where((x) => x != name && x != n)].take(4).toList();
    name = n;
  }
}

/// Love first, then in the order they were made
List<Cp> cpSorted(Iterable<Cp> l) => [for (final x in l) if (x.love) x, for (final x in l) if (!x.love) x];

/// what older apps keep: one kind for a name
Map<String, String> cpOld(Iterable<Cp> l) {
  final m = <String, String>{};
  for (final x in cpSorted(l)) {
    m.putIfAbsent(x.name, () => x.type);
  }
  return m;
}

/// My CPs out of the saved state. [old] is newer than [list] when an older app saved last: what it ended is gone, what it made is there.
List<Cp> cpLoad(Object? list, Object? old, [Map? opts]) {
  final l = [for (final x in list is List ? list : const []) if (x is Map && '${x['n'] ?? ''}'.isNotEmpty) Cp.of(x)];
  final o = {if (old is Map) for (final e in old.entries) '${e.key}': '${e.value}'}, mine = cpOld(l);
  if (o.length == mine.length && o.entries.every((e) => mine[e.key] == e.value)) return l;
  l.removeWhere((x) => !o.containsKey(x.name));
  for (final e in o.entries) {
    if (!l.any((x) => x.name == e.key && x.type == e.value)) l.add(Cp(name: e.key, type: e.value, off: opts?['cpOff_${e.key}'] == true));
  }
  return l;
}

/// one more CP. Nothing that is there goes. Twice the same = one.
void cpAdd(List<Cp> l, Cp n) {
  for (final x in l) {
    if (x.type == n.type && x.isWith(n.uid, n.name)) {
      if (x.uid.isEmpty) x.uid = n.uid;
      x.rename(n.name);
      if (n.at > x.at) x.at = n.at; // made again before I heard that the old one ended
      x.fresh = x.fresh || n.fresh;
      return;
    }
  }
  l.add(n);
}

/// The note of the one who ended it (cpend/..): which of mine end. Without a kind (an older app) everything with that person.
/// A CP that was asked for after the note stays.
List<Cp> cpEnded(List<Cp> l, Map<String, dynamic> note, int noteAt) {
  final u = '${note['fromUid'] ?? ''}', n = '${note['from'] ?? note['fromName'] ?? ''}', t = '${note['type'] ?? ''}';
  return [for (final x in l) if (x.isWith(u, n) && (t.isEmpty || x.type == t) && (noteAt == 0 || x.at <= noteAt)) x];
}

/// what goes with my seat, my public card and my lines
Map<String, dynamic> cpTags(List<Cp> mine, List<String> ended) {
  final l = cpSorted(mine), names = {for (final x in l) x.name};
  return {
    'cp': l.isEmpty ? '' : '${l.first.name}|${l.first.type}',
    'cps': [for (final x in l) '${x.name}|${x.type}'],
    'cpOff': [for (final n in names) if (l.every((x) => x.name != n || x.off)) n],
    'cpu': [for (final x in l) '${x.uid}|${x.type}${x.off ? '|0' : ''}'],
    'cpx': [for (final x in ended) x.split('|').take(2).join('|')],
  };
}

/// the CPs on somebody's seat or public card
List<Cp> cpsIn(Map<String, dynamic> d) {
  List<String> list(String k) => [for (final x in d[k] is List ? d[k] as List : const []) '$x'];
  final raw = list('cps'), u = list('cpu'), off = list('cpOff'), out = <Cp>[];
  if (raw.isEmpty && '${d['cp'] ?? ''}'.contains('|')) raw.add('${d['cp']}');
  for (var k = 0; k < raw.length; k++) {
    final i = raw[k].lastIndexOf('|');
    if (i <= 0) continue;
    final name = raw[k].substring(0, i), type = raw[k].substring(i + 1);
    final p = k < u.length ? u[k].split('|') : const <String>[], same = p.length > 1 && p[1] == type; // the two lists belong together
    if (out.any((x) => x.name == name && x.type == type)) continue;
    out.add(Cp(uid: same ? p[0] : '', name: name, type: type, off: same ? p.length > 2 : off.contains(name)));
  }
  return cpSorted(out);
}

bool cpIsOver(Map<String, dynamic> by, String otherUid, String type) =>
    otherUid.isNotEmpty && by['cpx'] is List && (by['cpx'] as List).contains('$otherUid|$type');

/// The kind shown between these two, or null. One of them saying it is enough, unless one of them ended it or switched it off.
/// Several kinds: Love first, then the order of the CP page; one design has room between two mics.
String? cpOfTwo(Map<String, dynamic> a, Map<String, dynamic> b) {
  final on = <String>{}, off = <String>{};
  for (final (me, other) in [(a, b), (b, a)]) {
    for (final x in cpsIn(me)) {
      if (!x.isWith('${other['uid'] ?? ''}', '${other['name'] ?? ''}')) continue;
      (x.off ? off : on).add(x.type);
    }
    // an older app says only the name
    if (me['cpu'] == null && me['cpOff'] is List && (me['cpOff'] as List).contains(other['name'])) off.addAll(kCpOrder);
  }
  final l = [for (final t in on) if (!off.contains(t) && !cpIsOver(a, '${b['uid']}', t) && !cpIsOver(b, '${a['uid']}', t)) t]
    ..sort((x, y) => _place(x).compareTo(_place(y)));
  return l.isEmpty ? null : l.first;
}

/// somebody's public card or seat without the CP that ended: what changes on it
Map<String, dynamic> cpCut(Map<String, dynamic> d, String uid, String name, String type) =>
    (cpTags([for (final x in cpsIn(d)) if (x.type != type || !x.isWith(uid, name)) x], const [])..remove('cpx'));

/// The CP tag on a chat line, as it is now, not as it was when the line was written. [now] = the seats first, then the
/// newer lines: what the same person says there counts, and what their partner ended is gone.
String cpOnLine(Map<String, dynamic> m, Iterable<Map<String, dynamic>> now) {
  final u = '${m['uid'] ?? ''}';
  var d = m;
  if (u.isNotEmpty) {
    for (final x in now) {
      if (x['uid'] == u && x['cps'] is List) {
        d = x;
        break;
      }
    }
  }
  for (final x in cpsIn(d)) {
    if (!now.any((o) => x.isWith('${o['uid'] ?? ''}', '${o['name'] ?? ''}') && cpIsOver(o, u, x.type))) return '${x.name}|${x.type}';
  }
  return '';
}
