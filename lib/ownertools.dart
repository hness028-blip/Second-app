// App-owner tools (ID 143 only):
//  - stop a user's ID / gifts / emojis / voice / pictures / private messages for a time or for ever
//  - his own tags: pick any role tags, hide any of his levels / VIP / SVIP / family
// Restrictions live in Firestore restrict/<authUid> as {what: untilMs} (-1 = for ever).
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'ownerpro.dart' show logMod;
import 'roomplus.dart' show kRoleOrder;
import 'savebtn.dart';
import 'state.dart';
import 'ui.dart';

class Restrict {
  static Map<String, dynamic> r = {};
  static int warnSeen = 0;

  /// pull my own restrictions (every minute from Guard.check, and once at start)
  static Future<void> pull() async {
    if (warnSeen == 0) {
      try {
        warnSeen = (await SharedPreferences.getInstance()).getInt('warnSeen') ?? -1;
      } catch (_) {}
    }
    final u = Cloud.user?.uid ?? '';
    if (u.isEmpty || Me.isOwner) {
      r = {};
      return;
    }
    try {
      final s = await Cloud.db.collection('restrict').doc(u).get();
      r = s.data() ?? {};
    } catch (_) {}
    // the app owner reset my name / picture (once per reset)
    final p0 = await SharedPreferences.getInstance();
    for (final k in const ['resetName', 'resetDp', 'resetCard']) {
      final at = r[k];
      if (at is num && at.toInt() > (p0.getInt('seen_$k') ?? 0)) {
        p0.setInt('seen_$k', at.toInt());
        if (k == 'resetName') {
          Me.name = 'User${Me.shownId}';
          Cloud.saveProfile();
        }
        if (k == 'resetCard') Me.cardVid = ''; // their own video off the profile card (procard.dart)
        if (k == 'resetDp') {
          Me.thumb = '';
          Me.photo = '';
        }
        try {
          await Me.save();
        } catch (_) {}
      }
    }
    // the app owner gave me another name (once for each change)
    final nm = (r['setName'] ?? '').toString().trim(), nAt = r['setNameAt'];
    if (nm.isNotEmpty && nAt is num && nAt.toInt() > (p0.getInt('seen_setName') ?? 0)) {
      p0.setInt('seen_setName', nAt.toInt());
      Me.name = nm;
      Cloud.saveProfile();
      try {
        await Me.save();
      } catch (_) {}
    }
    // DP banned: my picture is taken off (everyone sees the plain letter) until the ban ends
    if (on('dp') && (Me.thumb.isNotEmpty || Me.photo.isNotEmpty)) {
      Me.thumb = '';
      Me.photo = '';
      try {
        await Me.save();
      } catch (_) {}
    }
  }

  /// is this thing stopped for me right now ('ban', 'gifts', 'emoji', 'voice', 'pics', 'pm')
  static bool on(String what) {
    if (Me.isOwner) return false;
    final v = r[what];
    if (v is! num) return false;
    return v < 0 || v > DateTime.now().millisecondsSinceEpoch;
  }

  static String untilText(String what) {
    final v = r[what];
    if (v is! num) return '';
    if (v < 0) return 'for ever';
    return 'until ${DateTime.fromMillisecondsSinceEpoch(v.toInt()).toString().substring(0, 16)}';
  }

  /// toast + true when stopped
  static bool blocked(BuildContext context, String what, String label) {
    if (!on(what)) return false;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Your $label is stopped by the app owner (${untilText(what)})')));
    return true;
  }
}

const kStopItems = [
  ['ban', 'Close the whole ID', Icons.block_rounded],
  ['gifts', 'Stop gifts', Icons.card_giftcard_rounded],
  ['emoji', 'Stop emojis', Icons.emoji_emotions_rounded],
  ['voice', 'Stop voice (mic) in every room', Icons.mic_off_rounded],
  ['pics', 'Stop pictures (room + PM)', Icons.image_not_supported_rounded],
  ['pm', 'Stop private messages', Icons.speaker_notes_off_rounded],
  ['posts', 'Stop posts and comments (Home > Video)', Icons.article_rounded],
  ['chat', 'Stop room chat (can\'t type in any room)', Icons.comments_disabled_rounded],
  ['dp', 'Ban DP (picture removed, can\'t put a new one)', Icons.no_photography_rounded],
];

/// Owner: send an official warning that pops up on that person's phone
Future<void> ownerWarn(BuildContext context, String uid, String name) async {
  final ctl = TextEditingController(text: 'Please follow the app rules. Next time your ID will be closed.');
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Official warning to $name'),
      content: TextField(controller: ctl, maxLines: 3, maxLength: 200),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send warning')),
      ],
    ),
  );
  if (ok != true || ctl.text.trim().isEmpty) return;
  try {
    await Cloud.db.collection('restrict').doc(uid).set({'warn': ctl.text.trim(), 'warnAt': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true));
    logMod('warned (${ctl.text.trim()})', {'name': name});
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Warning sent to $name')));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not sent: $e')));
  }
}

/// Owner: gives this person another name. It is on their phone within 3 minutes of the app being open
Future<void> ownerRename(BuildContext context, String uid, String name) async {
  final ctl = TextEditingController(text: name);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('New name for $name'),
      content: TextField(controller: ctl, maxLength: 20),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Change')),
      ],
    ),
  );
  final n = ctl.text.trim();
  if (ok != true || !context.mounted || n == name) return;
  void say(String t) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  if (n.length < 2) return say('Name must have at least 2 letters');
  try {
    // CPs and search go by the name: two people with one name would be mixed up
    final q = await Cloud.db.collection('pub').where('name', isEqualTo: n).limit(2).get().timeout(const Duration(seconds: 10));
    if (q.docs.any((d) => d.data()['uid'] != uid)) return say('Somebody already has the name "$n"');
    await Cloud.db.collection('restrict').doc(uid).set({'setName': n, 'setNameAt': DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
    logMod('changed the name to "$n"', {'name': name, 'uid': uid});
    say('$name is now $n (within 3 minutes on their phone)');
  } catch (_) {
    say('Not changed - check the internet and try again');
  }
}

/// the two notes that end a CP: each phone looks for its own name (cpEnds in social.dart), also in older apps
List<Map<String, String>> cpEndNotes(String a, String b) => [{'to': a, 'from': b}, {'to': b, 'from': a}];

/// Owner: pick one of this person's CPs and end it on both sides
Future<void> ownerEndCp(BuildContext context, String uid, String name) async {
  void say(String t) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  try {
    final q = await Cloud.db.collection('pub').where('uid', isEqualTo: uid).limit(1).get().timeout(const Duration(seconds: 10));
    final d = q.docs.isEmpty ? const <String, dynamic>{} : q.docs.first.data();
    final me = (d['name'] ?? name).toString(), cps = [for (final x in (d['cps'] as List?) ?? const []) if ('$x'.contains('|')) '$x'.split('|')];
    if (!context.mounted) return;
    if (cps.isEmpty) return say('$me has no CP');
    final who = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.all(12), child: Text('End which CP of $me?', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          for (final x in cps) ListTile(leading: const Icon(Icons.favorite_rounded, color: kGold), title: Text(x.first), subtitle: Text(x.last), onTap: () => Navigator.pop(c, x.first)),
        ]),
      ),
    );
    if (who == null || !context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(title: Text('End the CP of $me and $who?'), content: const Text('It ends on both sides.'), actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('End CP')),
      ]),
    );
    if (ok != true) return;
    final b = Cloud.db.batch();
    for (final n in cpEndNotes(me, who)) {
      b.set(Cloud.db.collection('cpend').doc(), {...n, 'at': FieldValue.serverTimestamp()});
    }
    await b.commit().timeout(const Duration(seconds: 12));
    logMod('ended the CP with $who', {'name': me, 'uid': uid});
    say('CP ended - gone on both phones within 2 minutes');
  } catch (_) {
    say('Not done - check the internet and try again');
  }
}

/// a warning from the owner that I have not seen yet (shown once)
String? takeWarning() {
  final at = Restrict.r['warnAt'];
  final t = (Restrict.r['warn'] ?? '').toString();
  if (at is! num || t.isEmpty || at.toInt() <= Restrict.warnSeen) return null;
  Restrict.warnSeen = at.toInt();
  SharedPreferences.getInstance().then((p) => p.setInt('warnSeen', at.toInt())).catchError((_) => false);
  return t;
}

/// Owner: what to stop for this person, then for how long
Future<void> ownerStopSheet(BuildContext context, String uid, String name) async {
  if (uid.isEmpty) return;
  Map<String, dynamic> cur = {};
  try {
    cur = (await Cloud.db.collection('restrict').doc(uid).get()).data() ?? {};
  } catch (_) {}
  if (!context.mounted) return;
  final now = DateTime.now().millisecondsSinceEpoch;
  bool active(String k) {
    final v = cur[k];
    return v is num && (v < 0 || v > now);
  }

  showModalBottomSheet(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: const EdgeInsets.all(12), child: Text('Owner tools - $name', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
        ListTile(
          leading: const Icon(Icons.edit_rounded, color: kGold),
          title: const Text('Change their name'),
          onTap: () {
            Navigator.pop(c);
            ownerRename(context, uid, name);
          },
        ),
        ListTile(
          leading: const Icon(Icons.heart_broken_rounded, color: kGold),
          title: const Text('End a CP of this person'),
          onTap: () {
            Navigator.pop(c);
            ownerEndCp(context, uid, name);
          },
        ),
        for (final rs in const [['resetName', 'Reset their name now', Icons.text_fields_rounded], ['resetDp', 'Remove their picture now', Icons.hide_image_rounded], ['resetCard', 'Remove their card video now', Icons.videocam_off_rounded]])
          ListTile(
            leading: Icon(rs[2] as IconData, color: const Color(0xFFFF6B6B)),
            title: Text(rs[1] as String),
            onTap: () {
              Navigator.pop(c);
              Cloud.db.collection('restrict').doc(uid).set({rs[0] as String: DateTime.now().millisecondsSinceEpoch}, SetOptions(merge: true)).catchError((_) {});
              logMod(rs[1] as String, {'name': name});
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${rs[1]} - done for $name (within a minute)')));
            },
          ),
        ListTile(
          leading: const Icon(Icons.report_rounded, color: Color(0xFFFFC93C)),
          title: const Text('Send official warning (pops up on their phone)'),
          onTap: () {
            Navigator.pop(c);
            ownerWarn(context, uid, name);
          },
        ),
        for (final it in kStopItems)
          ListTile(
            leading: Icon(it[2] as IconData, color: active(it[0] as String) ? const Color(0xFFFF6B6B) : kGold),
            title: Text(it[1] as String),
            subtitle: active(it[0] as String) ? const Text('ON now - tap to change or remove', style: TextStyle(color: Color(0xFFFF6B6B))) : null,
            onTap: () async {
              Navigator.pop(c);
              final pick = await showModalBottomSheet<int>(
                context: context,
                backgroundColor: kCard,
                isScrollControlled: true,
                builder: (c2) => SafeArea(
                  child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: const EdgeInsets.all(12), child: Text(it[1] as String, style: const TextStyle(fontWeight: FontWeight.w900))),
                    for (final o in const [['10 minutes', 10], ['30 minutes', 30], ['1 hour', 60], ['6 hours', 360], ['1 day', 1440], ['2 days', 2880], ['3 days', 4320],
                        ['1 week', 10080], ['2 weeks', 20160], ['1 month', 43200], ['3 months', 129600], ['6 months', 259200], ['1 year', 525600],
                        ['Permanent', -1], ['Remove (allow again)', 0]])
                      ListTile(title: Text(o[0] as String), onTap: () => Navigator.pop(c2, o[1] as int)),
                  ])),
                ),
              );
              if (pick == null) return;
              final k = it[0] as String;
              try {
                await Cloud.db.collection('restrict').doc(uid).set({
                  k: pick == 0 ? FieldValue.delete() : (pick < 0 ? -1 : DateTime.now().millisecondsSinceEpoch + pick * 60000),
                  'name': name, // so the owner's "All blocks" panel can show who it is
                }, SetOptions(merge: true));
                logMod(pick == 0 ? 'allowed again: ${it[1]}' : '${it[1]} (${pick < 0 ? 'permanent' : '$pick min'})', {'name': name});
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(pick == 0 ? '${it[1]}: removed for $name' : '${it[1]}: done for $name (${pick < 0 ? 'permanent' : (pick < 60 ? '$pick min' : pick < 1440 ? '${pick ~/ 60} hour(s)' : '${pick ~/ 1440} day(s)')})')));
                }
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Not saved: $e')));
              }
            },
          ),
      ])),
    ),
  );
}

/// Owner: his own tags - any role tags he wants, and hide any level / VIP / SVIP / family
class OwnerTagsPage extends StatefulWidget {
  const OwnerTagsPage({super.key});
  @override
  State<OwnerTagsPage> createState() => _OwnerTagsPageState();
}

class _OwnerTagsPageState extends State<OwnerTagsPage> {
  static const hides = [
    ['wl', 'Hide sending (wealth) level'],
    ['cl', 'Hide receiving (charm) level'],
    ['vip', 'Hide VIP'],
    ['sv', 'Hide SVIP'],
    ['fam', 'Hide family'],
  ];

  Future<String?> _store(void Function() change) async {
    change();
    final e = await Cloud.saveMe();
    if (mounted) setState(() {});
    return e;
  }

  @override
  Widget build(BuildContext context) {
    final tags = Me.ownerTags.isEmpty ? ['OWNER', 'CEO', 'Official'] : Me.ownerTags;
    return Scaffold(
      appBar: AppBar(title: const Text('My tags')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        const Text('Tags next to my name (pick as many as you like)', style: TextStyle(fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        Setting<List<String>>(
          value: tags,
          save: (v) => _store(() => Me.ownerTags = v),
          builder: (_, v, set) => Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in kRoleOrder) FilterChip(label: Text(r), selected: v.contains(r), onSelected: (on) => set(on ? [...v, r] : ([...v]..remove(r)))),
          ]),
        ),
        const SizedBox(height: 20),
        const Text('Hide from others', style: TextStyle(fontWeight: FontWeight.w900)),
        for (final h in hides)
          Setting<bool>(
            value: Me.ownerHide.contains(h[0]),
            save: (v) => _store(() => v ? Me.ownerHide.add(h[0]) : Me.ownerHide.remove(h[0])),
            builder: (_, v, set) => SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(h[1]), value: v, onChanged: set),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Changes show on your seat, chat lines and card from your next message / seat.', style: TextStyle(color: kSub, fontSize: 12)),
        ),
      ]),
    );
  }
}
