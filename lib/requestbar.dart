// Approve / Refuse right under the message (owner 1 Jan: everything anybody applies for comes to me, I say yes or no).
// What counts is the request itself, not the words of the message: already answered somewhere else = its answer is shown.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'cloud.dart';
import 'famjoin.dart' show FamJoin;
import 'me.dart' show toast;
import 'newyear.dart' show nySub;
import 'notes.dart';
import 'ownold.dart' show Old;
import 'posts.dart' show Posts;
import 'powers.dart' show mayGive;
import 'state.dart';
import 'ui.dart' show Avatar;

class RequestBar extends StatefulWidget {
  final Ask ask;
  final String doc;
  RequestBar(this.ask, this.doc) : super(key: ValueKey('$ask $doc'));

  /// null = nothing to answer in this line, or not by me
  static RequestBar? of(Note n) {
    final a = n.mine ? null : askOf(n.sec, n.text, Me.shownId);
    if (a == null || (a.$1 != Ask.family && !Me.isOwner)) return null;
    return RequestBar(a.$1, a.$2);
  }

  @override
  State<RequestBar> createState() => _RequestBarState();
}

class _RequestBarState extends State<RequestBar> {
  late final DocumentReference<Map<String, dynamic>> ref =
      Cloud.db.collection(const {Ask.post: 'applies', Ask.leave: 'leaves', Ask.family: 'famjoin', Ask.old: Old.col}[widget.ask]!).doc(widget.doc);
  late final _s = ref.snapshots();
  bool busy = false;

  Future<void> _do(Map<String, dynamic> d, bool yes) async {
    if (busy) return;
    setState(() => busy = true);
    final e = switch (widget.ask) {
      Ask.post => await Posts.answer(ref, d, yes),
      Ask.leave => yes ? await Posts.release('${d['id']}', '${d['up']}', name: '${d['name'] ?? ''}') : await Posts.refuseLeave(d),
      Ask.family => await FamJoin.answer(d, yes),
      Ask.old => await Old.answer(ref, d, yes),
    };
    if (!mounted) return;
    setState(() => busy = false);
    toast(context, e.isNotEmpty ? 'Not done: $e' : (yes ? 'Approved' : 'Refused'));
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _s,
        builder: (_, s) {
          final d = s.data?.data();
          if (d == null) return const SizedBox.shrink();
          final st = '${d['st']}';
          if (st != 'wait') {
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(st == 'ok' ? '✅ Approved' : (st == 'no' ? 'Refused' : 'Closed'), style: TextStyle(color: nySub, fontWeight: FontWeight.w800, fontSize: 13)),
            );
          }
          // sent for somebody else, for a post that is not below the sender's own (old apps still let him)
          final no = widget.ask == Ask.post && d['byUp'] == true && '${d['by']}' != '143'
              ? mayGive([for (final r in (d['upRoles'] as List?) ?? const []) '$r'], '${d['role']}', const [])
              : '';
          return Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (no.isNotEmpty) Text('Not allowed: $no', style: const TextStyle(color: Color(0xFFD83A3A), fontWeight: FontWeight.w800, fontSize: 13)),
              // what is asked for now: an older message can stand over a newer wish
              if (widget.ask == Ask.old && !Old.isPic(d['kind']))
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('${d['want'] ?? ''}', textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF8A5A00), fontWeight: FontWeight.w900, fontSize: 18))),
              if (widget.ask == Ask.old && Old.isPic(d['kind'])) Padding(padding: const EdgeInsets.only(bottom: 10), child: Center(child: Avatar('${d['name'] ?? ''}', pic: '${d['want'] ?? ''}', size: 130))),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: busy ? null : () => _do(d, false), child: const Text('Refuse'))),
                const SizedBox(width: 10),
                Expanded(
                    child: FilledButton(
                        onPressed: busy || no.isNotEmpty ? null : () => _do(d, true), child: Text(busy ? '...' : (widget.ask == Ask.leave ? 'Let go now' : 'Approve')))),
              ]),
            ]),
          );
        },
      );
}
