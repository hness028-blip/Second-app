// CP requests (owner 20 Dec): a CP card is a REQUEST. The other person gets an Accept / Reject box
// wherever they are in the app (even if they left the room). Accept = both get the CP;
// Reject = the sender gets the card back. Firestore 'cpreq' docs: {from, fromName, to, toName, type,
// card, st: wait|yes|no, seen, at}.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'notes.dart' show Sec, sendNote;
import 'state.dart';
import 'roomplus.dart' show navKey;
import 'ui.dart' show Avatar;

class CpReq {
  static StreamSubscription? _in, _out;
  static String _for = '';
  static final Set<String> _shown = {};

  static Future<void> send({required String toUid, required String toName, required String type, required String card, String toId = ''}) async {
    final me = Cloud.user?.uid ?? '';
    if (me.isEmpty || toUid.isEmpty) return;
    await Cloud.db.collection('cpreq').add({
      'from': me, 'fromName': Me.name, 'fromPic': Me.pic, 'to': toUid, 'toName': toName,
      'type': type, 'card': card, 'st': 'wait', 'seen': false, 'at': FieldValue.serverTimestamp(),
    });
    unawaited(tellOwner(toName, toId, type, '$toName says yes or no'));
  }

  /// the owner sees every CP (1 Jan: who applied for what, with whom)
  static Future<void> tellOwner(String toName, String toId, String type, String more) =>
      sendNote(Sec.cp, '143', '', '${Me.name} (ID ${Me.shownId}) wants a $type CP with $toName${toId.isEmpty ? '' : ' (ID $toId)'}\n$more', quiet: true);

  /// start listening (safe to call again and again; it only starts once per signed-in user)
  static void start() {
    final me = Cloud.user?.uid ?? '';
    if (me.isEmpty || _for == me) return;
    _for = me;
    _in?.cancel();
    _out?.cancel();
    // requests sent to me
    _in = Cloud.db.collection('cpreq').where('to', isEqualTo: me).where('st', isEqualTo: 'wait').snapshots().listen((q) {
      for (final d in q.docs) {
        if (_shown.add(d.id)) _ask(d.reference, d.data());
      }
    }, onError: (_) {});
    // answers to my requests
    _out = Cloud.db.collection('cpreq').where('from', isEqualTo: me).where('seen', isEqualTo: false).snapshots().listen((q) {
      for (final d in q.docs) {
        final m = d.data();
        final st = (m['st'] ?? '').toString();
        if (st == 'wait') continue;
        final name = (m['toName'] ?? '').toString();
        final type = (m['type'] ?? 'Couple').toString();
        if (st == 'yes') {
          Me.cps[name] = type;
          _toast('$name accepted - you are now $type CP!');
        } else {
          final card = (m['card'] ?? '').toString();
          if (card.isNotEmpty) Me.bag[card] = Me.cards(card) + 1; // card back
          _toast('$name did not accept the CP card - your card is back in your Bag');
        }
        Me.save();
        d.reference.update({'seen': true}).catchError((_) {});
      }
    }, onError: (_) {});
  }

  static void _toast(String t) {
    final c = navKey.currentContext;
    if (c == null) return;
    ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(content: Text(t)));
  }

  static void _ask(DocumentReference ref, Map<String, dynamic> m) {
    final c = navKey.currentContext;
    if (c == null) return;
    final from = (m['fromName'] ?? '').toString();
    final type = (m['type'] ?? 'Couple').toString();
    showDialog(
      context: c,
      barrierDismissible: false,
      builder: (x) => AlertDialog(
        backgroundColor: const Color(0xFF2A0F2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: Color(0xFFFF7EB6))),
        title: const Text('CP request', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFFB3D1), fontWeight: FontWeight.w900)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.favorite_rounded, color: Color(0xFFFF3D7F), size: 56),
          const SizedBox(height: 8),
          Text('$from sent you a $type CP card.\nDo you accept?',
              textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        ]),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(x);
              ref.update({'st': 'no'}).catchError((_) {});
            },
            child: const Text('Reject', style: TextStyle(color: Colors.white60)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF3D7F)),
            onPressed: () {
              Navigator.pop(x);
              if (type == 'Couple' && hasLoveCp() && !Me.cps.containsKey(from)) {
                _toast('You already have a love CP - only one love CP is allowed');
                ref.update({'st': 'no'}).catchError((_) {});
                return;
              }
              Me.cps[from] = type;
              Me.save();
              ref.update({'st': 'yes'}).catchError((_) {});
              _toast('You and $from are now $type CP!');
              onAccepted?.call(m);
            },
            child: const Text('Accept'),
          ),
        ],
      ),
    );
  }

  /// the room I am in can show the CP celebration + chat line when I accept
  static void Function(Map<String, dynamic> req)? onAccepted;
}

/// only ONE love (Couple) CP per person; Brother / Sister / Best Friend ... are unlimited
bool hasLoveCp() => Me.cps.values.any((t) => t == 'Couple');

/// The love card that shows on everyone's screen in the room when a CP card is played
/// (both pictures, hearts, "waiting for an answer").
class CpLoveCard extends StatefulWidget {
  final String fromName, fromPic, toName, toPic, type;
  final VoidCallback onDone;
  const CpLoveCard({super.key, required this.fromName, required this.fromPic, required this.toName, required this.toPic,
      required this.type, required this.onDone});
  @override
  State<CpLoveCard> createState() => _CpLoveCardState();
}

class _CpLoveCardState extends State<CpLoveCard> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 6000))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget _dp(String name, String pic) => Container(
        padding: const EdgeInsets.all(3),
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFFE9A8), Color(0xFFFF7EB6)])),
        child: Avatar(name, pic: pic, size: 68, ring: false),
      );

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final t = a.value;
            final pop = Curves.elasticOut.transform((t / 0.2).clamp(0.0, 1.0));
            final out = t > 0.88 ? (1 - t) / 0.12 : 1.0;
            final beat = 1 + 0.12 * (0.5 + 0.5 * (t * 30 % 2 < 1 ? (t * 30 % 1) : 1 - (t * 30 % 1)));
            return Center(
              child: Opacity(
                opacity: out.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.3 + 0.7 * pop,
                  child: Container(
                    width: 300,
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color(0xFFFF7EB6), Color(0xFFB0145A), Color(0xFF4A0B2C)]),
                      border: Border.all(color: const Color(0xFFFFE9A8), width: 2),
                      boxShadow: const [BoxShadow(color: Color(0xAAFF3D7F), blurRadius: 30, spreadRadius: 2)],
                    ),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${widget.type} CP Card', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8),
                          shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
                      const SizedBox(height: 12),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                        _dp(widget.fromName, widget.fromPic),
                        Transform.scale(scale: beat, child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 44,
                            shadows: [Shadow(color: Color(0xFFFF3D7F), blurRadius: 18)])),
                        _dp(widget.toName, widget.toPic),
                      ]),
                      const SizedBox(height: 10),
                      Text('${widget.fromName}  ❤  ${widget.toName}', maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 15)),
                      const SizedBox(height: 4),
                      const Text('waiting for the answer...', style: TextStyle(color: Color(0xFFFFE9A8), fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            );
          },
        ),
      );
}

/// CP level-up show for the whole room: "A & B reached CP Lv.5" with a beating heart and sparkles
class CpLevelUp extends StatefulWidget {
  final String couple;
  final int level;
  final VoidCallback onDone;
  const CpLevelUp({super.key, required this.couple, required this.level, required this.onDone});
  @override
  State<CpLevelUp> createState() => _CpLevelUpState();
}

class _CpLevelUpState extends State<CpLevelUp> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 5000))
    ..forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: a,
          builder: (_, __) {
            final t = a.value;
            final pop = Curves.elasticOut.transform((t / 0.25).clamp(0.0, 1.0));
            final out = t > 0.85 ? (1 - t) / 0.15 : 1.0;
            return Align(
              alignment: const Alignment(0, -0.15),
              child: Opacity(
                opacity: out.clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.3 + 0.7 * pop,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Transform.scale(
                      scale: 1 + 0.15 * (0.5 + 0.5 * (t * 12 % 1)),
                      child: const Icon(Icons.favorite_rounded, size: 96, color: Color(0xFFFF3D7F),
                          shadows: [Shadow(color: Color(0xFFFF7EB6), blurRadius: 30)]),
                    ),
                    Text('CP Lv.${widget.level}', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8),
                        shadows: [Shadow(color: Color(0xFFB0145A), blurRadius: 14), Shadow(color: Colors.black, blurRadius: 4)])),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: const LinearGradient(colors: [Color(0xEEFF7EB6), Color(0xEEB0145A)]),
                        border: Border.all(color: const Color(0xFFFFE9A8)),
                      ),
                      child: Text('${widget.couple} reached CP Lv.${widget.level}!',
                          style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 15)),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      );
}
