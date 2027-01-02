import 'package:cloud_firestore/cloud_firestore.dart';
// VIBE WORLD voice-chat features inside Second: Family, CP, daily reward,
// missions, leaderboard and free games (no coin betting).
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'words.dart';
import 'ledger.dart' show Ledger;
import 'fx.dart' show ShinyLevelBar;
import 'package:image_picker/image_picker.dart';
import 'picguard.dart' show pictureIsClean;
import 'ownerplus.dart' show AppCfg;
import 'cpcouple.dart' show CoupleHeartCard;
import 'cpfx.dart';
import 'cpreq.dart' show CpReq;
import 'famcontrol.dart' show FamCut;
import 'famjoin.dart';
import 'gifpic.dart' show photoJpeg;
import 'package:shared_preferences/shared_preferences.dart';

import 'me.dart' show fmt, toast;
import 'state.dart';
import 'lvkeep.dart' show LvKeep;
import 'cloud.dart';
import 'svga.dart';
import 'toplist.dart' show ranked;
import 'ui.dart';

// ------------------------------------------------------------------ small saved store
class VStore {
  static Map<String, dynamic> d = {};
  static bool _loaded = false;

  static Future<void> load() async {
    // another login on this phone never gets this one's family points
    Me.onReset = () => d.removeWhere((k, _) => k.startsWith('fam'));
    if (_loaded) return _keepFam();
    final p = await SharedPreferences.getInstance();
    try {
      d = Map<String, dynamic>.from(jsonDecode(p.getString('vibe') ?? '{}') as Map);
    } catch (_) {
      d = {};
    }
    _loaded = true;
    await _keepFam();
  }

  /// my family's points go to the highest totals of my login
  static Future<void> _keepFam() async {
    if (Me.family.isEmpty || LvKeep.uid.isEmpty || LvKeep.uid != Me.authUid) return;
    if (LvKeep.famName == Me.family && LvKeep.fam >= famExpNow()) return;
    LvKeep.family(Me.family, famExpNow());
    await LvKeep.store(await SharedPreferences.getInstance());
  }

  static Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('vibe', jsonEncode(d));
  }

  static String today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }
}

String _famOf = '', _famSmall = '';

/// my family's picture, small, for the Family TOP (it lived only on this phone: everybody saw just a letter); '' = none
Future<String> famThumb() async {
  try {
    await VStore.load();
    final p = (VStore.d['famPic'] ?? '').toString();
    if (p.isEmpty) return '';
    if (p != _famOf) {
      final j = await compute(photoJpeg, (base64Decode(p), 160, 12 * 1024));
      _famSmall = j == null ? '' : base64Encode(j);
      _famOf = p;
    }
    if (FamCut.noPic(Me.family, _famSmall)) {
      // the owner took this picture off: it goes from this phone too
      VStore.d.remove('famPic');
      await VStore.save();
      return '';
    }
    return _famSmall;
  } catch (_) {
    return ''; // the points count without the picture too
  }
}

/// Free gold from games, daily rewards, spin, lucky box, family: CLOSED. Gold only comes from the
/// owner or a reseller. The owner can open it again in Owner Panel > App control ("Free gold").
bool get freeGoldOn => Me.isOwner || AppCfg.c['freeGold'] == true;
void addGold(int n) {
  if (!freeGoldOn) return;
  Me.gold += n;
  Me.save();
  Ledger.log('Reward', 'Free coins (daily, tasks, box)', coins: n);
}

Widget vCard({required Widget child, EdgeInsets pad = const EdgeInsets.all(14)}) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: pad,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
            colors: [Color(0xFF2A2238), Color(0xFF16131D)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        border: Border.all(color: kGold.withValues(alpha: 0.18)),
      ),
      child: child,
    );

class VPage extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const VPage(this.title, this.children, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(backgroundColor: kBg, title: GoldText(title, size: 20)),
        body: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 30), children: children),
      );
}

// ------------------------------------------------------------------ Family
class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key});
  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

/// my family's level (1 + family exp / 1000), for the family shield next to my name
int myFamLevel() => 1 + famExpNow() ~/ 1000;

/// my family's points: what this phone has, never less than they already were (they lived only on the phone)
int famExpNow() => max((VStore.d['famExp'] ?? 0) as int, LvKeep.famName == Me.family ? LvKeep.fam : 0);

class _FamilyPageState extends State<FamilyPage> {
  final ctl = TextEditingController();

  @override
  void initState() {
    super.initState();
    VStore.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  int get exp => famExpNow();
  int get level => 1 + exp ~/ 1000;

  static const perks = [
    [1, 'Family badge on your profile'],
    [3, 'Family nameplate in rooms'],
    [5, 'Daily check-in gives 2x gold'],
    [8, 'Family entry banner'],
    [10, 'Gold family frame'],
  ];

  List<String> get members {
    final m = List<String>.from((VStore.d['famMembers'] ?? []) as List);
    if (m.isEmpty) m.add(Me.name.isEmpty ? 'Me' : Me.name);
    return m;
  }

  Future<void> _create() async {
    final n = ctl.text.trim();
    if (n.length < 2) {
      toast(context, 'Write a family name (2+ letters)');
      return;
    }
    if (FamCut.hidden(n)) {
      toast(context, 'The app owner does not allow this family name - choose another one');
      return;
    }
    // a family can be made only from this wealth level (owner can change it: config famLevel)
    final need = (AppCfg.c['famLevel'] as num?)?.toInt() ?? 20;
    if (!Me.isOwner && levelOf(Me.wealth) < need) {
      toast(context, 'You can make a family from wealth level $need (you are Lv.${levelOf(Me.wealth)})');
      return;
    }
    final e = await FamJoin.cancelMine();
    if (!mounted) return;
    if (e.isNotEmpty) return toast(context, e);
    if (!Me.spend(5000, what: 'Made a family')) {
      toast(context, 'Making a family costs 5,000 gold');
      return;
    }
    Me.family = Words.open(n, where: 'Family name');
    await Me.save();
    VStore.d['famRenamed'] = DateTime.now().millisecondsSinceEpoch;
    VStore.d['famExp'] = 0;
    LvKeep.family(Me.family, 0, fresh: true);
    await Me.save();
    VStore.d['famMembers'] = [Me.name];
    await VStore.save();
    if (mounted) setState(() {});
  }

  /// leader edits the family: name, notice and picture
  Future<void> _edit() async {
    final name = TextEditingController(text: Me.family), note = TextEditingController(text: (VStore.d['famNote'] ?? '').toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Edit family'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, maxLength: 20, decoration: const InputDecoration(hintText: 'Family name')),
          TextField(controller: note, maxLength: 120, maxLines: 3, decoration: const InputDecoration(hintText: 'Family notice (members see it)')),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () async {
              final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 320, maxHeight: 320, imageQuality: 80);
              if (f == null) return;
              final b = await f.readAsBytes();
              if (!x.mounted) return;
              if (!await pictureIsClean(x, b, where: 'family picture')) return;
              VStore.d['famPic'] = base64Encode(b);
              await VStore.save();
              if (x.mounted) toast(x, 'Family picture changed');
            },
            icon: const Icon(Icons.photo_library_rounded),
            label: const Text('Change family picture'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true) {
      final n = name.text.trim();
      if (n.length >= 2 && n != Me.family) {
        // the family name can change once a week
        final last = (VStore.d['famRenamed'] as num?)?.toInt() ?? 0;
        final left = last + 7 * 86400000 - DateTime.now().millisecondsSinceEpoch;
        if (FamCut.hidden(n)) {
          if (mounted) toast(context, 'The app owner does not allow this family name - choose another one');
        } else if (!Me.isOwner && left > 0) {
          if (mounted) toast(context, 'Name can change once a week - wait ${(left / 86400000).ceil()} more day(s)');
        } else {
          final pts = exp;
          Me.family = Words.open(n, where: 'Family name');
          LvKeep.family(Me.family, pts);
          unawaited(FamJoin.changed(Me.family).catchError((_) {}));
          VStore.d['famRenamed'] = DateTime.now().millisecondsSinceEpoch;
        }
      }
      VStore.d['famNote'] = Words.open(note.text.trim(), where: 'Family note');
      await Me.save();
      await VStore.save();
    }
    if (mounted) setState(() {});
  }

  Future<void> _checkIn() async {
    if (VStore.d['famCheck'] == VStore.today() && !Me.isOwner) {
      toast(context, 'Already checked in today');
      return;
    }
    VStore.d['famCheck'] = VStore.today();
    VStore.d['famExp'] = exp + 120;
    LvKeep.family(Me.family, exp);
    await Me.save();
    await VStore.save();
    final g = level >= 5 ? 400 : 200;
    addGold(g);
    if (mounted) {
      toast(context, '+120 family EXP, +$g gold');
      setState(() {});
    }
  }

  Future<void> _invite() async {
    final c = TextEditingController();
    final id = await showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Invite by ID'),
        content: TextField(controller: c, keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: 'User ID')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(x, c.text.trim()), child: const Text('Invite')),
        ],
      ),
    );
    if (id == null || id.isEmpty) return;
    final m = members..add('ID $id');
    VStore.d['famMembers'] = m;
    await VStore.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (Me.family.isEmpty) {
      return VPage('Family', [
        const FamWaiting(),
        vCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Make your own family', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('Members check in daily, gain EXP together and unlock family perks.',
                style: TextStyle(color: kSub)),
            const SizedBox(height: 12),
            TextField(controller: ctl, decoration: const InputDecoration(hintText: 'Family name')),
            const SizedBox(height: 12),
            Text('Needs wealth level ${(AppCfg.c['famLevel'] as num?)?.toInt() ?? 20}+. The name can change once a week.',
                style: const TextStyle(color: kSub, fontSize: 12)),
            const SizedBox(height: 8),
            GoldButton('Create family - 5,000 gold', onTap: _create, height: 46),
          ]),
        ),
        const Text('Family shields', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final l in kFamShieldLv)
            Column(mainAxisSize: MainAxisSize.min, children: [famShield(l, size: 64), Text('Lv.$l', style: const TextStyle(color: kSub, fontSize: 12))]),
        ]),
        const SizedBox(height: 14),
        const Text('Perks by level', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        for (final p in perks)
          ListTile(leading: Pill('Lv.${p[0]}', const Color(0xFF7B3CFF)), title: Text(p[1] as String)),
      ]);
    }
    final need = level * 1000;
    final joined = FamJoin.up.isNotEmpty; // somebody else's family: only its maker changes it
    return VPage('Family', [
      vCard(
        child: Row(children: [
          famShield(level, size: 70),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: joined ? null : _edit,
            child: Container(
              width: 64,
              height: 64,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: goldGrad),
              child: (VStore.d['famPic'] ?? '').toString().isNotEmpty
                  ? Image.memory(base64Decode(VStore.d['famPic'].toString()), width: 64, height: 64, fit: BoxFit.cover)
                  : Text(Me.family.characters.first.toUpperCase(),
                      style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF2A1A00))),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(Me.family, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                if (!joined) IconButton(onPressed: _edit, tooltip: 'Edit family', visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_rounded, size: 18, color: kGold)),
              ]),
              if ((VStore.d['famNote'] ?? '').toString().isNotEmpty)
                Text(VStore.d['famNote'].toString(), style: const TextStyle(color: kSub, fontSize: 12)),
              const SizedBox(height: 4),
              Row(children: [
                Pill('Family Lv.$level', const Color(0xFF7B3CFF)),
                const SizedBox(width: 6),
                if (joined) Text('Family owner: ID ${FamJoin.up}', style: const TextStyle(color: kSub, fontSize: 12)),
              ]),
              const SizedBox(height: 8),
              ShinyLevelBar(value: ((exp % 1000) / 1000).toDouble(), level: 60, height: (6).toDouble()),
              const SizedBox(height: 3),
              Text('EXP ${fmt(exp)} / ${fmt(need)}', style: const TextStyle(color: kSub, fontSize: 11)),
            ]),
          ),
        ]),
      ),
      Row(children: [
        Expanded(child: GoldButton('Daily check-in', onTap: _checkIn, height: 44)),
        if (!joined) ...[
          const SizedBox(width: 10),
          Expanded(child: GoldButton('Invite', onTap: _invite, height: 44)),
          const SizedBox(width: 10),
          Expanded(child: GoldButton('Edit', onTap: _edit, height: 44)),
        ],
      ]),
      const SizedBox(height: 8),
      // the owner's choice: show this family under the name of my room (off = not shown)
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: Me.opts['famOnRoom'] == true,
        onChanged: (v) async {
          Me.opts['famOnRoom'] = v;
          await Me.save();
          if (mounted) setState(() {});
        },
        title: const Text('Show family on my room', style: TextStyle(fontWeight: FontWeight.w800)),
        subtitle: const Text('Family name + badge under your room name (shows next time you open your room)', style: TextStyle(color: kSub, fontSize: 12)),
      ),
      const SizedBox(height: 6),
      const Text('Family Stars', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      vCard(
        child: Column(children: [
          if (!joined) for (var i = 0; i < members.length; i++)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Avatar(members[i], size: 40, ring: i == 0),
              title: Text(members[i], style: const TextStyle(fontWeight: FontWeight.w800)),
              trailing: i == 0 ? const Pill('Leader', kPink) : const Pill('Member', kCard2),
            ),
          const FamPeople(),
        ]),
      ),
      const Text('Perks', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
      for (final p in perks)
        ListTile(
          leading: Icon(level >= (p[0] as int) ? Icons.lock_open_rounded : Icons.lock_rounded,
              color: level >= (p[0] as int) ? kGold : kSub),
          title: Text(p[1] as String),
          trailing: Text('Lv.${p[0]}', style: const TextStyle(color: kSub)),
        ),
      const SizedBox(height: 10),
      TextButton(
        onPressed: () async {
          final ok = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              backgroundColor: kCard,
              title: const Text('Leave family?'),
              content: Text(joined ? 'You are out of ${Me.family} at once.' : 'This is your own family: it ends for everybody who joined it.'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Leave')),
              ],
            ),
          );
          if (ok != true) return;
          var e = '';
          if (joined) {
            e = await FamJoin.out(Me.shownId, FamJoin.up);
          } else {
            try {
              await FamJoin.changed('');
              Me.family = '';
              await Me.save();
              VStore.d.remove('famMembers');
              await VStore.save();
            } catch (_) {
              e = 'No answer from the server - try again';
            }
          }
          if (!mounted) return;
          if (e.isNotEmpty) toast(this.context, e);
          setState(() {});
        },
        child: const Text('Leave family', style: TextStyle(color: Color(0xFFFF6B6B))),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ CP
const kCpTypes = [
  ['Couple', Icons.favorite_rounded, Color(0xFFFF3D7F)],
  ['Brother', Icons.sports_martial_arts_rounded, Color(0xFF3D8BFF)],
  ['Sister', Icons.local_florist_rounded, Color(0xFFFF8AD8)],
  ['Best Friend', Icons.handshake_rounded, Color(0xFF2FC24A)],
  ['Cousin', Icons.groups_rounded, Color(0xFFFFB13D)],
  ['Relative', Icons.family_restroom_rounded, Color(0xFF9B6BFF)],
];

class CpPage extends StatefulWidget {
  const CpPage({super.key});
  @override
  State<CpPage> createState() => _CpPageState();
}

class _CpPageState extends State<CpPage> {
  Future<void> _make(String type) async {
    final c = TextEditingController();
    final who = await showDialog<String>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        title: Text('Make a $type CP'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'Name or ID')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(x, c.text.trim()), child: const Text('Send request')),
        ],
      ),
    );
    if (who == null || who.isEmpty) return;
    // the card bought in the Store for this CP type makes it without paying coins
    final free = const {
          'Couple': 'card_love',
          'Brother': 'card_bro',
          'Sister': 'card_sis',
          'Best Friend': 'card_bff',
          'Cousin': 'card_cousin',
          'Relative': 'card_rel',
        }[type] ??
        'card_bro';
    if (Me.cards(free) > 0) {
      Me.bag[free] = Me.cards(free) - 1;
    } else if (!Me.spend(const {'Couple': 20777, 'Brother': 12999, 'Sister': 10999, 'Best Friend': 8888, 'Cousin': 6666, 'Relative': 4999}[type] ?? 9999, what: '$type with $who')) {
      if (mounted) toast(context, 'Not enough gold - buy the $type card in the Store or top up');
      return;
    }
    Me.cps[who] = type;
    await Me.save();
    unawaited(CpReq.tellOwner(who, '', type, 'Made on the CP page'));
    if (mounted) {
      setState(() {});
      showCpCelebration(context, Me.name, who, type); // big CP effect
    }
  }

  @override
  Widget build(BuildContext context) {
    return VPage('CP', [
      vCard(
        child: const Text(
            'Make a CP with someone special. Relationship gifts (Couple / Relation tab) can only be sent to your CP.',
            style: TextStyle(color: kSub)),
      ),
      // every CP with its real moving design, as it will be on the mics; a tap shows it big
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.25,
        children: [
          for (final t in kCpTypes)
            InkWell(
              onTap: () => showCpDemo(context, type: t[0] as String, name: Me.name, pic: Me.thumb, button: 'Make CP', make: () => _make(t[0] as String)),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(colors: [(t[2] as Color).withValues(alpha: 0.35), const Color(0xFF1A1424)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                  border: Border.all(color: (t[2] as Color).withValues(alpha: 0.7)),
                ),
                child: Column(children: [
                  Expanded(child: FittedBox(child: CpDemo(type: t[0] as String, name: Me.name, pic: Me.thumb))),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(t[1] as IconData, color: t[2] as Color, size: 18),
                    const SizedBox(width: 5),
                    Flexible(child: Text(t[0] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                  ]),
                ]),
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      const CoupleHeartCard(),
      const SizedBox(height: 12),
      const Text('My CPs', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
      if (Me.cps.isEmpty)
        const Padding(padding: EdgeInsets.all(16), child: Text('No CP yet', style: TextStyle(color: kSub))),
      for (final e in Me.cps.entries)
        vCard(
          child: Row(children: [
            Avatar(e.key, size: 42),
            const SizedBox(width: 8),
            CpHeart(type: e.value),
            const SizedBox(width: 8),
            Avatar(Me.name, pic: Me.thumb, size: 42),
            const SizedBox(width: 10),
            Expanded(
                child: Text('${e.key}\n${e.value} CP',
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            IconButton(
              tooltip: 'Play CP effect',
              onPressed: () => showCpCelebration(context, Me.name, e.key, e.value),
              icon: const Icon(Icons.play_circle_fill_rounded, color: kGold),
            ),
            // ON = this CP shows between the mics, OFF = hidden on the mics
            Column(mainAxisSize: MainAxisSize.min, children: [
              Transform.scale(
                scale: 0.75,
                child: Switch(
                  value: Me.opts['cpOff_${e.key}'] != true,
                  activeColor: kGold,
                  onChanged: (v) {
                    setState(() => v ? Me.opts.remove('cpOff_${e.key}') : Me.opts['cpOff_${e.key}'] = true);
                    Me.save();
                  },
                ),
              ),
              const Text('Mic', style: TextStyle(fontSize: 10, color: kSub)),
            ]),
            TextButton(
              onPressed: () async {
                // ending a CP needs a Separation card from the Store (cheap): Love -> Love Separation,
                // any other CP -> Relation Separation
                final card = e.value == 'Couple' ? 'card_sep' : 'card_bsep';
                if (Me.cards(card) <= 0) {
                  toast(context, 'Buy a ${e.value == 'Couple' ? 'Love' : 'Relation'} Separation Card in Store > Cards first');
                  return;
                }
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (x) => AlertDialog(
                    backgroundColor: kCard,
                    title: Text('End ${e.value} CP with ${e.key}?'),
                    content: const Text('Your Separation Card will be used. This cannot be undone.', style: TextStyle(color: kSub)),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')),
                      TextButton(onPressed: () => Navigator.pop(x, true), child: const Text('End CP', style: TextStyle(color: Color(0xFFFF6B6B)))),
                    ],
                  ),
                );
                if (ok != true) return;
                Me.bag[card] = Me.cards(card) - 1;
                Me.cps.remove(e.key);
                await Me.save();
                // tell the other person's app so the CP ends on both sides
                try {
                  await Cloud.db.collection('cpend').add({'to': e.key, 'from': Me.name, 'at': FieldValue.serverTimestamp()});
                } catch (_) {}
                if (mounted) setState(() {});
              },
              child: const Text('End', style: TextStyle(color: Color(0xFFFF6B6B))),
            ),
          ]),
        ),
    ]);
  }
}

// ------------------------------------------------------------------ Daily reward + missions
class DailyPage extends StatefulWidget {
  const DailyPage({super.key});
  @override
  State<DailyPage> createState() => _DailyPageState();
}

class _DailyPageState extends State<DailyPage> {
  static const rewards = [500, 800, 1200, 1500, 2000, 3000, 8000];
  static const missions = [
    ['join', 'Join 3 rooms', 3, 300],
    ['gift', 'Send 5 gifts', 5, 500],
    ['mic', 'Sit on the mic', 1, 200],
    ['chat', 'Send 10 chat messages', 10, 200],
    ['game', 'Play 2 games', 2, 300],
  ];

  @override
  void initState() {
    super.initState();
    VStore.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  int get streak => (VStore.d['streak'] ?? 0) as int;
  bool get claimedToday => VStore.d['lastClaim'] == VStore.today();

  Future<void> _claim() async {
    if (claimedToday && !Me.isOwner) {
      toast(context, 'Come back tomorrow');
      return;
    }
    final y = DateTime.now().subtract(const Duration(days: 1));
    final yd = '${y.year}-${y.month}-${y.day}';
    var s = VStore.d['lastClaim'] == yd ? streak : 0;
    final g = rewards[s % 7];
    s = (s + 1) % 7;
    VStore.d['streak'] = s;
    VStore.d['lastClaim'] = VStore.today();
    await VStore.save();
    addGold(g);
    if (mounted) {
      toast(context, '+${fmt(g)} gold');
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final prog = Map<String, dynamic>.from((VStore.d['m_${VStore.today()}'] ?? {}) as Map);
    return VPage('Daily Rewards', [
      vCard(
        child: Column(children: [
          const Text('7-day check-in', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            for (var i = 0; i < 7; i++)
              Container(
                width: 70,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: i < streak ? goldGrad : null,
                  color: i < streak ? null : kCard2,
                ),
                child: Column(children: [
                  Text('Day ${i + 1}',
                      style: TextStyle(
                          fontSize: 11, color: i < streak ? const Color(0xFF2A1A00) : kSub)),
                  const SizedBox(height: 4),
                  Icon(Icons.monetization_on_rounded,
                      color: i < streak ? const Color(0xFF2A1A00) : kGold, size: 22),
                  Text(fmt(rewards[i]),
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: i < streak ? const Color(0xFF2A1A00) : kText)),
                ]),
              ),
          ]),
          const SizedBox(height: 12),
          GoldButton(claimedToday ? 'Claimed today' : 'Claim', onTap: _claim, height: 44),
        ]),
      ),
      const Text('Daily missions', style: TextStyle(color: kSub, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (final m in missions)
        vCard(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m[1] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                ShinyLevelBar(value: (min(1.0, ((prog[m[0]] ?? 0) as int) / (m[2] as int))).toDouble(), level: 60, height: (8).toDouble()),
              ]),
            ),
            const SizedBox(width: 10),
            Pill('+${m[3]}', const Color(0xFF7B3CFF)),
          ]),
        ),
    ]);
  }
}

/// Count a mission step (call from rooms / games).
Future<void> missionStep(String key) async {
  await VStore.load();
  final k = 'm_${VStore.today()}';
  final prog = Map<String, dynamic>.from((VStore.d[k] ?? {}) as Map);
  prog[key] = ((prog[key] ?? 0) as int) + 1;
  VStore.d[k] = prog;
  await VStore.save();
}

// ------------------------------------------------------------------ Leaderboard
class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key});
  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    // real users only (tops/wealth = gifts sent, tops/charm = gifts received), no made-up names
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: Cloud.user == null ? null : Cloud.db.collection('tops').doc(tab == 0 ? 'wealth' : 'charm').snapshots(),
        builder: (context, snap) {
    final rows = <List<Object>>[
      for (final e in ranked(snap.data?.data())) // the same order as the cards of Home
        [(e['name'] ?? '').toString(), e['v'] is num ? (e['v'] as num).toInt() : 0, (e['pic'] ?? '').toString(), (e['sid'] ?? '').toString()],
    ];
    if (rows.length > 50) rows.removeRange(50, rows.length);
    return VPage('Leaderboard', [
      Row(children: [
        for (final t in const ['Wealth', 'Charm'])
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => tab = t == 'Wealth' ? 0 : 1),
              child: Container(
                margin: const EdgeInsets.all(4),
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: (t == 'Wealth') == (tab == 0) ? goldGrad : null,
                  color: (t == 'Wealth') == (tab == 0) ? null : kCard2,
                ),
                child: Text(t,
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: (t == 'Wealth') == (tab == 0) ? const Color(0xFF2A1A00) : kText)),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 8),
      for (var i = 0; i < rows.length; i++)
        vCard(
          pad: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            SizedBox(
                width: 30,
                child: Text('${i + 1}',
                    style: TextStyle(
                        fontWeight: FontWeight.w900, fontSize: 16, color: i < 3 ? kGold : kSub))),
            Avatar(rows[i][0] as String, size: 38, ring: i < 3, pic: rows[i][2] as String),
            const SizedBox(width: 10),
            Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rows[i][0] as String, style: const TextStyle(fontWeight: FontWeight.w800)),
              if ((rows[i][3] as String).isNotEmpty) Text('ID ${rows[i][3]}', style: const TextStyle(color: kSub, fontSize: 11)),
            ])),
            Text(fmt(rows[i][1] as int), style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
          ]),
        ),
      if (rows.isEmpty)
        const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('No one yet - send gifts to get on the board', style: TextStyle(color: kSub)))),
    ]);
        });
  }
}

// ------------------------------------------------------------------ Games (free, no betting)
class VibeGamesTab extends StatelessWidget {
  const VibeGamesTab({super.key});

  @override
  Widget build(BuildContext context) {
    void go(Widget w) {
      missionStep('game');
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    }

    final games = <List<Object>>[
      [Icons.grid_3x3_rounded, 'Tic Tac Toe', 'Beat the bot', const Color(0xFF3D8BFF), const TicTacToePage()],
      [Icons.quiz_rounded, 'Quiz Battle', '10 quick questions', const Color(0xFF19C7B3), const QuizPage()],
      [Icons.spellcheck_rounded, 'Word Challenge', 'Unscramble the word', const Color(0xFFFF8A3D), const WordPage()],
      [Icons.casino_rounded, 'Daily Spin', 'One free spin a day', const Color(0xFFFF3D7F), const SpinPage()],
      [Icons.card_giftcard_rounded, 'Lucky Box', 'Free every 4 hours', const Color(0xFF9B6BFF), const LuckyBoxPage()],
    ];
    return SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 10, 14, 90), children: [
        const GoldText('Game Center', size: 24),
        const SizedBox(height: 4),
        const Text('Free games - win gold, no betting', style: TextStyle(color: kSub)),
        const SizedBox(height: 12),
        for (final g in games.where((g) => AppCfg.gameOn(g[1] as String)))
          GestureDetector(
            onTap: () => go(g[4] as Widget),
            child: vCard(
              child: Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(colors: [(g[3] as Color), (g[3] as Color).withValues(alpha: 0.5)]),
                  ),
                  child: Icon(g[0] as IconData, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g[1] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                    Text(g[2] as String, style: const TextStyle(color: kSub, fontSize: 12)),
                  ]),
                ),
                const Icon(Icons.play_circle_fill_rounded, color: kGold, size: 30),
              ]),
            ),
          ),
        vCard(
          child: Row(children: const [
            Icon(Icons.casino_rounded, color: kGold),
            SizedBox(width: 10),
            Expanded(child: Text('Ludo, Carrom, Domino and Colour Cards: open any room > Menu and play live with people on the mic', style: TextStyle(color: kSub))),
          ]),
        ),
      ]),
    );
  }
}

class TicTacToePage extends StatefulWidget {
  const TicTacToePage({super.key});
  @override
  State<TicTacToePage> createState() => _TicTacToePageState();
}

class _TicTacToePageState extends State<TicTacToePage> {
  var b = List<String>.filled(9, '');
  String msg = 'Your turn (X)';
  bool over = false;
  static const lines = [
    [0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]
  ];

  String? _win() {
    for (final l in lines) {
      if (b[l[0]].isNotEmpty && b[l[0]] == b[l[1]] && b[l[1]] == b[l[2]]) return b[l[0]];
    }
    return b.contains('') ? null : 'draw';
  }

  int _botMove() {
    for (final who in ['O', 'X']) {
      for (final l in lines) {
        final v = l.map((i) => b[i]).toList();
        if (v.where((x) => x == who).length == 2 && v.contains('')) return l[v.indexOf('')];
      }
    }
    if (b[4].isEmpty) return 4;
    final free = [for (var i = 0; i < 9; i++) if (b[i].isEmpty) i];
    return free[Random().nextInt(free.length)];
  }

  void _end(String w) {
    over = true;
    if (w == 'X') {
      msg = freeGoldOn ? 'You win! +200 gold' : 'You win!';
      addGold(200);
      showWin(context, freeGoldOn ? 'You win!\n+200 gold' : 'You win!');
    } else if (w == 'O') {
      msg = 'Bot wins - try again';
    } else {
      msg = 'Draw! +50 gold';
      addGold(50);
    }
  }

  void _tap(int i) {
    if (over || b[i].isNotEmpty) return;
    setState(() {
      b[i] = 'X';
      var w = _win();
      if (w != null) {
        _end(w);
        return;
      }
      b[_botMove()] = 'O';
      w = _win();
      if (w != null) _end(w);
    });
  }

  @override
  Widget build(BuildContext context) {
    return VPage('Tic Tac Toe', [
      Center(child: Text(msg, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
      const SizedBox(height: 14),
      AspectRatio(
        aspectRatio: 1,
        child: GridView.count(
          crossAxisCount: 3,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (var i = 0; i < 9; i++)
              GestureDetector(
                onTap: () => _tap(i),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(16)),
                  child: Text(b[i],
                      style: TextStyle(
                          fontSize: 48,
                          fontWeight: FontWeight.w900,
                          color: b[i] == 'X' ? kGold : kPink)),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      GoldButton('New game', onTap: () => setState(() {
            b = List<String>.filled(9, '');
            over = false;
            msg = 'Your turn (X)';
          }), height: 46),
    ]);
  }
}

class QuizPage extends StatefulWidget {
  const QuizPage({super.key});
  @override
  State<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends State<QuizPage> {
  static const qs = [
    ['Capital of Pakistan?', 'Islamabad', 'Lahore', 'Karachi', 'Peshawar'],
    ['How many days in a week?', '7', '5', '6', '8'],
    ['Biggest planet?', 'Jupiter', 'Mars', 'Earth', 'Venus'],
    ['Water freezes at?', '0 C', '10 C', '50 C', '100 C'],
    ['Taj Mahal is in?', 'Agra', 'Delhi', 'Lahore', 'Mumbai'],
    ['How many legs does a spider have?', '8', '6', '10', '4'],
    ['Fastest land animal?', 'Cheetah', 'Horse', 'Lion', 'Dog'],
    ['Colours in a rainbow?', '7', '5', '6', '9'],
    ['K2 is a famous...?', 'Mountain', 'River', 'Lake', 'City'],
    ['Hours in a day?', '24', '12', '20', '36'],
    ['Biggest ocean?', 'Pacific', 'Atlantic', 'Indian', 'Arctic'],
    ['Cricket team has how many players?', '11', '9', '10', '12'],
  ];
  late final List<int> order = (List.generate(qs.length, (i) => i)..shuffle()).take(10).toList();
  int i = 0, score = 0;
  List<String> opts = [];

  @override
  void initState() {
    super.initState();
    _opts();
  }

  void _opts() {
    if (i >= order.length) return;
    opts = qs[order[i]].sublist(1)..shuffle();
  }

  void _pick(String a) {
    setState(() {
      if (a == qs[order[i]][1]) score++;
      i++;
      if (i >= order.length) {
        addGold(score * 30);
      } else {
        _opts();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (i >= order.length) {
      return VPage('Quiz Battle', [
        vCard(
          child: Column(children: [
            Text('Score $score / ${order.length}', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text('+${score * 30} gold', style: const TextStyle(color: kGold, fontSize: 18)),
          ]),
        ),
        GoldButton('Play again', onTap: () => Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const QuizPage())), height: 46),
      ]);
    }
    return VPage('Quiz Battle', [
      Text('Question ${i + 1} / ${order.length}', style: const TextStyle(color: kSub)),
      const SizedBox(height: 8),
      vCard(child: Text(qs[order[i]][0], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
      for (final o in opts)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: GoldButton(o, onTap: () => _pick(o), height: 48),
        ),
    ]);
  }
}

class WordPage extends StatefulWidget {
  const WordPage({super.key});
  @override
  State<WordPage> createState() => _WordPageState();
}

class _WordPageState extends State<WordPage> {
  static const words = ['MUSIC', 'PARTY', 'FRIEND', 'SINGER', 'ROCKET', 'CASTLE', 'FAMILY', 'DIAMOND', 'GOLDEN', 'PLANET'];
  late String word;
  late String mixed;
  final ctl = TextEditingController();
  String msg = '';

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    word = words[Random().nextInt(words.length)];
    var m = word;
    while (m == word) {
      final l = word.split('')..shuffle();
      m = l.join();
    }
    mixed = m;
    ctl.clear();
    msg = '';
  }

  @override
  Widget build(BuildContext context) {
    return VPage('Word Challenge', [
      vCard(
        child: Center(
          child: Text(mixed.split('').join(' '),
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2, color: kGold)),
        ),
      ),
      TextField(
        controller: ctl,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(hintText: 'Your answer'),
      ),
      const SizedBox(height: 12),
      GoldButton('Check', onTap: () {
        setState(() {
          if (ctl.text.trim().toUpperCase() == word) {
            addGold(100);
            msg = 'Correct! +100 gold';
            Timer(const Duration(milliseconds: 900), () {
              if (mounted) setState(_next);
            });
          } else {
            msg = 'Not right - try again';
          }
        });
      }, height: 46),
      const SizedBox(height: 10),
      Center(child: Text(msg, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
      TextButton(onPressed: () => setState(_next), child: const Text('Skip')),
    ]);
  }
}

class SpinPage extends StatefulWidget {
  const SpinPage({super.key});
  @override
  State<SpinPage> createState() => _SpinPageState();
}

class _SpinPageState extends State<SpinPage> with SingleTickerProviderStateMixin {
  static const prizes = [100, 200, 300, 500, 800, 1000, 2000, 5000];
  static const odds = [30, 25, 18, 12, 7, 5, 2, 1]; // out of 100
  late final AnimationController ac =
      AnimationController(vsync: this, duration: const Duration(seconds: 3));
  double turns = 0;
  String msg = '';

  @override
  void initState() {
    super.initState();
    VStore.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    ac.dispose();
    super.dispose();
  }

  bool get used => !Me.isOwner && VStore.d['spin'] == VStore.today();

  Future<void> _spin() async {
    if (used) {
      toast(context, 'One free spin a day - come back tomorrow');
      return;
    }
    var r = Random().nextInt(100), k = 0;
    while (r >= odds[k]) {
      r -= odds[k];
      k++;
    }
    VStore.d['spin'] = VStore.today();
    await VStore.save();
    final start = turns;
    final end = start + 5 + (k + 0.5) / prizes.length;
    ac.reset();
    final anim = Tween<double>(begin: start, end: end).animate(CurvedAnimation(parent: ac, curve: Curves.easeOutCubic));
    anim.addListener(() {
      if (mounted) setState(() => turns = anim.value);
    });
    await ac.forward();
    addGold(prizes[k]);
    if (mounted) setState(() => msg = 'You won ${fmt(prizes[k])} gold!');
    if (mounted) showWin(context, 'You won\n${fmt(prizes[k])} gold!', purple: true);
  }

  @override
  Widget build(BuildContext context) {
    return VPage('Daily Spin', [
      const SizedBox(height: 10),
      Center(
        child: SizedBox(
          width: 280,
          height: 280,
          child: Stack(alignment: Alignment.center, children: [
            Transform.rotate(
              angle: -turns * 2 * pi,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: kGold, width: 4),
                  gradient: const SweepGradient(colors: [
                    Color(0xFF7B3CFF), Color(0xFFFF3D7F), Color(0xFFFFB13D), Color(0xFF19C7B3),
                    Color(0xFF3D8BFF), Color(0xFF9B6BFF), Color(0xFFFF8A3D), Color(0xFF2EC27E), Color(0xFF7B3CFF)
                  ]),
                ),
                child: Stack(children: [
                  for (var i = 0; i < prizes.length; i++)
                    Align(
                      alignment: Alignment(sin((i + 0.5) / prizes.length * 2 * pi) * 0.7,
                          -cos((i + 0.5) / prizes.length * 2 * pi) * 0.7),
                      child: Text(fmt(prizes[i]),
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                    ),
                ]),
              ),
            ),
            const Align(
                alignment: Alignment.topCenter,
                child: Icon(Icons.arrow_drop_down_rounded, color: Colors.white, size: 48)),
            Container(
              width: 54,
              height: 54,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: goldGrad),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 18),
      GoldButton(used ? 'Spin used today' : 'Spin', onTap: _spin, height: 48),
      const SizedBox(height: 10),
      Center(child: Text(msg, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kGold))),
      const SizedBox(height: 10),
      const Text('Chances: 100 (30%), 200 (25%), 300 (18%), 500 (12%), 800 (7%), 1,000 (5%), 2,000 (2%), 5,000 (1%)',
          style: TextStyle(color: kSub, fontSize: 11)),
    ]);
  }
}

class LuckyBoxPage extends StatefulWidget {
  const LuckyBoxPage({super.key});
  @override
  State<LuckyBoxPage> createState() => _LuckyBoxPageState();
}

class _LuckyBoxPageState extends State<LuckyBoxPage> {
  Timer? t;
  String msg = '';

  @override
  void initState() {
    super.initState();
    VStore.load().then((_) {
      if (mounted) setState(() {});
    });
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  int get left => Me.isOwner ? 0 : max(0, ((VStore.d['box'] ?? 0) as int) + 4 * 3600 - nowSec());

  @override
  Widget build(BuildContext context) {
    final l = left;
    final h = l ~/ 3600, m = (l % 3600) ~/ 60, s = l % 60;
    return VPage('Lucky Box', [
      const SizedBox(height: 20),
      Center(
        child: Icon(Icons.card_giftcard_rounded, size: 140, color: l == 0 ? kGold : kSub),
      ),
      const SizedBox(height: 16),
      GoldButton(
          l == 0 ? 'Open' : 'Next box in ${h}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s',
          onTap: () async {
        if (left > 0) return;
        final g = [100, 200, 300, 500, 1000][Random().nextInt(5)];
        VStore.d['box'] = nowSec();
        await VStore.save();
        addGold(g);
        setState(() => msg = '+${fmt(g)} gold');
      }, height: 50),
      const SizedBox(height: 14),
      Center(child: Text(msg, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kGold))),
    ]);
  }
}
