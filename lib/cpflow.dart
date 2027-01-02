// What a person taps to make a CP and to end one: in the private chat, on the CP page, in the Bag and in the room (owner 2 Jan).
// Every way goes through here, so the rules are the same everywhere: one Love CP, and one Separation card for each CP that ends.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'cpfx.dart' show CpHeart, cpLook, showCpDemo;
import 'cplist.dart';
import 'cpreq.dart';
import 'me.dart' show fmt, kCards, toast;
import 'state.dart';
import 'ui.dart';

List<Object> _card(String key) => kCards.firstWhere((c) => c[0] == key);
List<Object> cpCard(String type) => kCards.firstWhere((c) => c[5] == type);
String cpEndCard(String type) => type == 'Couple' ? 'card_sep' : 'card_bsep';

/// one card out of the Bag, or bought now. false = not enough coins.
bool _pay(String key, String what) {
  if (Me.cards(key) > 0) {
    Me.bag[key] = Me.cards(key) - 1;
    Me.save();
    return true;
  }
  return Me.spend(_card(key)[3] as int, what: what);
}

Future<bool> _sure(BuildContext context, String title, String text, String button, {bool bad = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (x) => AlertDialog(
        backgroundColor: kCard,
        title: Text(title),
        content: Text(text, style: const TextStyle(color: kSub)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(x, true), child: Text(button, style: TextStyle(color: bad ? const Color(0xFFFF6B6B) : kGold, fontWeight: FontWeight.w900))),
        ],
      ),
    ) ??
    false;

// ------------------------------------------------------------------ ending one

/// Ends this one CP: with a Separation card of the Bag, or one bought right here. true = ended.
/// When the other person has no CP with me any more (an older app ended it only there), it goes without a card.
Future<bool> endCpAsk(BuildContext context, Cp x) async {
  final key = cpEndCard(x.type), c = _card(key), t = cpTitle(x.type);
  Map<String, dynamic>? d;
  try {
    d = await CpReq.person(uid: x.uid, name: x.name);
  } catch (_) {}
  if (!context.mounted) return false;
  final mine = CpReq.have(x.uid, x.name, x.type) != null;
  final free = !mine || (d != null && d['cps'] is List && !cpsIn(d).any((e) => e.isWith(Cloud.user?.uid ?? '', Me.name)));
  final n = Me.cards(key);
  final ok = await _sure(
      context,
      'End your $t with ${x.name}?',
      free
          ? 'This CP is left over: only one of you still has it. It goes away without a card.'
          : '${n > 0 ? 'One ${c[1]} is used (you have $n).' : 'You need a ${c[1]}. It is bought for ${fmt(c[3] as int)} coins and used now.'}\nOnly this CP ends, all your others stay. Its level ends too: a new CP starts from zero. This cannot be undone.',
      free || n > 0 ? 'End CP' : 'Buy and end',
      bad: true);
  if (!ok || !context.mounted) return false;
  if (mine && CpReq.have(x.uid, x.name, x.type) == null) return true; // the other person was faster: no card for it
  if (!free && !_pay(key, '${c[1]} for the $t with ${x.name}')) {
    toast(context, 'Not enough gold - open Wallet');
    return false;
  }
  // without internet it is done on this phone and goes to the others by itself later
  CpReq.end(x.uid.isEmpty && '${d?['uid'] ?? ''}'.isNotEmpty ? Cp(uid: '${d!['uid']}', name: x.name, type: x.type) : x);
  toast(context, 'Your $t with ${x.name} has ended');
  return true;
}

/// A Separation card of the Bag: which CP shall it end?
Future<void> pickCpToEnd(BuildContext context, String key) async {
  final love = key == 'card_sep', l = [for (final x in cpSorted(Me.cpl)) if (x.love == love) x];
  if (l.isEmpty) return toast(context, love ? 'You have no Love CP' : 'You have no Brother, Sister, Friend, Cousin or Relative CP');
  final x = await showModalBottomSheet<Cp>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * .7),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('Which CP do you want to end?', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          Flexible(
              child: ListView(shrinkWrap: true, children: [
            for (final x in l)
              ListTile(leading: CpHeart(type: x.type), title: Text(x.name), subtitle: Text(cpTitle(x.type), style: const TextStyle(color: kSub)), onTap: () => Navigator.pop(c, x)),
          ])),
        ]),
      ),
    ),
  );
  if (x != null && context.mounted) await endCpAsk(context, x);
}

// ------------------------------------------------------------------ offering one

/// Sends a CP card to the person of this card. The card comes from the Bag, or is bought now; a no brings it back.
/// The name of the request; '' = nothing sent and nothing taken (the reason was shown).
Future<String> offerCp(BuildContext context, String type, Map<String, dynamic> d) async {
  final no = CpReq.whyNot(type, d), c = cpCard(type), key = c[0] as String, name = '${d['name'] ?? ''}';
  if (no.isNotEmpty) {
    toast(context, no);
    return '';
  }
  if (await CpReq.waits('${d['uid']}', type)) {
    if (context.mounted) toast(context, '$name has not answered your ${cpTitle(type)} card yet');
    return '';
  }
  if (!context.mounted) return '';
  if (!_pay(key, '${c[1]} for $name')) {
    toast(context, 'Not enough gold - open Wallet');
    return '';
  }
  final id = CpReq.send(toUid: '${d['uid']}', toName: name, type: type, card: key, toId: '${d['sid'] ?? ''}');
  toast(context, 'CP card sent - waiting for $name to accept');
  return id.timeout(const Duration(seconds: 10), onTimeout: () => '');
}

String _cost(String key) => Me.cards(key) > 0 ? 'x${Me.cards(key)} in Bag' : fmt(_card(key)[3] as int);

/// From the CP page and the Bag: asks who, by name or ID, then sends the request.
Future<void> askCpWith(BuildContext context, String type) async {
  final love = CpReq.myLove;
  if (type == 'Couple' && love != null) {
    return toast(context, 'You already have a Love CP with ${love.name}. Only one is allowed - end it with a Love Separation Card first');
  }
  final c = TextEditingController();
  final who = await showDialog<String>(
    context: context,
    builder: (x) => AlertDialog(
      backgroundColor: kCard,
      title: Text('Make a $type CP'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(controller: c, decoration: const InputDecoration(hintText: 'Name or ID')),
        const SizedBox(height: 10),
        Text('Card: ${_cost(cpCard(type)[0] as String)}. The CP starts when they accept; a no brings the card back.', style: const TextStyle(color: kSub, fontSize: 12)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(x), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(x, c.text.trim()), child: const Text('Send request')),
      ],
    ),
  );
  if (who == null || who.isEmpty || !context.mounted) return;
  Map<String, dynamic>? d;
  try {
    if (RegExp(r'^\d+$').hasMatch(who)) {
      final s = await Cloud.db.collection('pub').doc(who).get().timeout(const Duration(seconds: 8));
      if (s.exists) d = {...s.data()!, 'sid': s.id};
    }
    d ??= await CpReq.person(name: who);
  } catch (_) {
    if (context.mounted) toast(context, 'No internet - try again');
    return;
  }
  if (!context.mounted) return;
  if (d == null) return toast(context, 'Nobody found with the name or ID $who');
  await offerCp(context, type, d);
}

/// The CP sheet of a private chat: what we have, each with End, and every kind to offer.
/// [may] = am I allowed to write here (it says why not); [line] puts the offer into the chat.
Future<void> cpSheet(BuildContext context, {required String id, required String name, required Future<bool> Function() may, required Future<void> Function(String text, Map<String, dynamic> extra) line}) async {
  Map<String, dynamic>? d;
  try {
    final s = await Cloud.db.collection('pub').doc(id).get().timeout(const Duration(seconds: 8));
    if (s.exists) d = {...s.data()!, 'sid': id};
  } catch (_) {
    if (context.mounted) toast(context, 'No internet - try again');
    return;
  }
  if (!context.mounted) return;
  if (d == null || '${d['uid'] ?? ''}'.isEmpty) return toast(context, 'This person was not found');
  final who = <String, dynamic>{...d, if ('${d['name'] ?? ''}'.isEmpty) 'name': name};
  await showModalBottomSheet(
    context: context,
    backgroundColor: kBg,
    isScrollControlled: true,
    builder: (c) => CpWithPerson(
      who: who,
      end: (x) async {
        Navigator.pop(c);
        if (await endCpAsk(context, x)) {
          await line('💔 Our ${cpTitle(x.type)} has ended', {'cpType': x.type});
        }
      },
      offer: (t) async {
        Navigator.pop(c);
        if (!await may() || !context.mounted) return;
        final req = await offerCp(context, t, who);
        if (req.isNotEmpty) await line('💞 I sent you a ${cpTitle(t)} card. Do you accept?', {'req': req, 'cpType': t});
      },
    ),
  );
}

/// what I have with this person, also what only they still have (their older app has not heard that it ended)
List<Cp> cpsWith(Map<String, dynamic> who) {
  final uid = '${who['uid'] ?? ''}', name = '${who['name'] ?? ''}', me = Cloud.user?.uid ?? '';
  final l = [for (final x in Me.cpl) if (x.isWith(uid, name)) x];
  for (final x in cpsIn(who)) {
    if (x.isWith(me, Me.name) && !l.any((e) => e.type == x.type)) l.add(Cp(uid: uid, name: name, type: x.type));
  }
  return cpSorted(l);
}

class CpWithPerson extends StatelessWidget {
  final Map<String, dynamic> who;
  final void Function(Cp) end;
  final void Function(String type) offer;
  const CpWithPerson({super.key, required this.who, required this.end, required this.offer});

  @override
  Widget build(BuildContext context) {
    final l = cpsWith(who), name = '${who['name'] ?? ''}';
    Widget head(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 6), child: Text(t, style: const TextStyle(color: kSub, fontWeight: FontWeight.w800)));
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(14, 14, 14, 14), children: [
          Text('CP with $name', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          if (l.isNotEmpty) head('Your CPs'),
          for (final x in l)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: CpHeart(type: x.type, size: 28),
              title: Text(cpTitle(x.type), style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${_card(cpEndCard(x.type))[1]}: ${_cost(cpEndCard(x.type))}', style: const TextStyle(color: kSub, fontSize: 12)),
              trailing: OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFF6B6B), side: const BorderSide(color: Color(0xFFFF6B6B))),
                  onPressed: () => end(x),
                  child: const Text('End')),
            ),
          head('Send a CP card'),
          for (final t in kCpOrder)
            if (!l.any((x) => x.type == t))
              Builder(builder: (_) {
                final no = CpReq.whyNot(t, who), key = cpCard(t)[0] as String;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  enabled: no.isEmpty,
                  leading: Icon(t == 'Couple' ? Icons.favorite_rounded : Icons.handshake_rounded, color: (cpLook(t)[0] as Color).withValues(alpha: no.isEmpty ? 1 : .4), size: 28),
                  title: Text(cpTitle(t), style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text(no.isEmpty ? _cost(key) : no, style: const TextStyle(color: kSub, fontSize: 12)),
                  trailing: no.isNotEmpty
                      ? null
                      : FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: kGold),
                          onPressed: () => offer(t),
                          child: Text(Me.cards(key) > 0 ? 'Send' : 'Buy and send', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900))),
                  onTap: () => showCpDemo(context, type: t, name: Me.name, pic: Me.thumb),
                );
              }),
        ]),
      ),
    );
  }
}

/// A CP card in a private chat: Accept / Reject for the one who got it, and what became of it for both.
class CpChatCard extends StatefulWidget {
  final String req, type, text;
  final bool mine;
  const CpChatCard({super.key, required this.req, required this.type, required this.text, required this.mine});
  @override
  State<CpChatCard> createState() => _CpChatCardState();
}

class _CpChatCardState extends State<CpChatCard> {
  late final ref = Cloud.db.collection('cpreq').doc(widget.req);
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> now = ref.snapshots();
  bool busy = false;

  Future<void> _say(Map<String, dynamic> m, bool yes) async {
    setState(() => busy = true);
    final e = await CpReq.answer(ref, m, yes);
    if (!mounted) return;
    setState(() => busy = false);
    if (e.isNotEmpty) toast(context, e);
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.mine ? Colors.black : kText;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        CpHeart(type: widget.type, size: 26),
        const SizedBox(width: 8),
        Flexible(child: Text(widget.mine ? 'You sent a ${cpTitle(widget.type)} card' : widget.text, style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w700))),
      ]),
      const SizedBox(height: 6),
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: now,
        builder: (_, s) {
          final m = s.data?.data(), st = '${m?['st'] ?? ''}';
          if (m == null) return const SizedBox(height: 18);
          if (st != 'wait' || widget.mine) {
            final t = switch (st) { 'yes' => 'Accepted', 'no' => 'Not accepted - the card went back', _ => 'Waiting for the answer...' };
            return Text(t, style: TextStyle(color: widget.mine ? Colors.black54 : kSub, fontSize: 13, fontWeight: FontWeight.w800));
          }
          return Row(mainAxisSize: MainAxisSize.min, children: [
            FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF3D7F), visualDensity: VisualDensity.compact),
                onPressed: busy ? null : () => _say(m, true),
                child: const Text('Accept', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900))),
            const SizedBox(width: 8),
            TextButton(onPressed: busy ? null : () => _say(m, false), child: const Text('Reject', style: TextStyle(color: kSub))),
          ]);
        },
      ),
    ]);
  }
}
