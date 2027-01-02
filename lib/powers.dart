// Give powers to an ID: tick as many as you want, then Save (owner 21 Dec: one tap used to send at once, no Save).
// Used by every owner page where powers are given. The ticks show what the ID has now.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'banpower.dart' show BanPowerSwitch, kSmallPower;
import 'cloud.dart';
import 'guard.dart' show Guard;
import 'owner.dart' show kStaffRoles;
import 'ui.dart';

const _groups = [
  ['TOP STAFF', 'Co-Owner', 'CEO', 'Super Admin', 'Admin', 'Supervisor', 'Super Manager', 'Manager', 'Moderator', 'CS', 'Official'],
  ['SELLERS', 'Super Reseller', 'Reseller', 'VIP Reseller', 'Sub Reseller'],
  ['BD / AGENCY', 'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent'],
  ['HOSTS', 'Super Host', 'Host'],
];

/// one press on a power ticks everything under it too (owner 21 Dec); any of them can be unticked before Save
const _top = ['Super Admin', 'Super Manager', 'Manager', 'Admin', 'Supervisor', 'Moderator', 'CS', 'Super Reseller', 'Reseller',
  'VIP Reseller', 'Sub Reseller', 'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Super Host', 'Host'];
const kPowersBelow = <String, List<String>>{
  'CEO': ['Co-Owner', 'Official', ..._top],
  'Co-Owner': _top,
  'Super Admin': ['Manager', 'Admin', 'Supervisor', 'Moderator', 'CS', 'Reseller', 'Super BD', 'BD', 'Agency', 'Agent', 'Host'],
  'Super Manager': ['Manager', 'Reseller', 'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Host'],
  'Manager': ['Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Host'],
  'Super Reseller': ['Reseller', 'Sub Reseller'],
  'Super BD': ['BD', 'Super Agency', 'Agency', 'Agent', 'Host'],
  'BD': ['Agency', 'Agent', 'Host'],
  'Super Agency': ['Agency', 'Host'],
  'Agency': ['Host'],
  'Super Host': ['Host'],
};

/// what somebody without any post can apply for; everything bigger only the owner gives
const kFirstPosts = {'Host', 'Agent', 'Agency', 'BD'};

/// Owner 28 Dec: everybody with a post sees and gives only the posts BELOW his own, never the same or a higher one.
/// Without a post: only the first small ones ([kFirstPosts]); nobody is shown the big posts (owner 31 Dec). A post this app
/// does not know counts as the smallest one, never as "no post".
Set<String> postsBelow(Iterable<String> mine) {
  final m = mine.map((r) => r.trim()).where((r) => r.isNotEmpty).toSet();
  if (m.isEmpty) return kFirstPosts;
  return {'Host', for (final r in m) ...?kPowersBelow[r]}..removeAll(const {'CEO', 'Co-Owner', 'Official'});
}

/// may somebody with the posts [giver] ask for [role] for an ID that has the posts [has] now? '' = yes, else why not.
/// Never the same or a higher post, and nothing at all for an ID whose post is not below his (owner 28 + 31 Dec).
String mayGive(Iterable<String> giver, String role, Iterable<String> has) {
  final may = giver.every((r) => r.trim().isEmpty) ? const <String>{} : postsBelow(giver);
  if (!may.contains(role)) return '$role is not below this post - only the owner gives it';
  for (final h in has) {
    if (h.trim().isNotEmpty && !may.contains(h.trim())) return 'this ID is already $h. $kSmallPower';
  }
  return '';
}

void tickPower(Set<String> sel, String r, bool on) {
  if (!on) {
    sel.remove(r); // only this one: the others stay as they are
    return;
  }
  sel
    ..add(r)
    ..addAll(kPowersBelow[r] ?? const <String>[])
    ..add('Host'); // every post goes on hosting too (owner 25 Dec); can be unticked before Save
}

class PowerPicker extends StatefulWidget {
  final TextEditingController idCtl;
  final String Function() pass;
  final VoidCallback? onSaved;
  const PowerPicker({super.key, required this.idCtl, required this.pass, this.onSaved});
  @override
  State<PowerPicker> createState() => _PowerPickerState();
}

class _PowerPickerState extends State<PowerPicker> {
  final Set<String> sel = {};
  Set<String> had = {};
  String loaded = ''; // the ID whose powers are ticked now (Save works only for this one)
  String note = '';
  bool busy = false;
  Timer? _t;

  String get _id => widget.idCtl.text.trim();

  @override
  void initState() {
    super.initState();
    widget.idCtl.addListener(_typed);
    if (_id.isNotEmpty) _load();
  }

  @override
  void dispose() {
    _t?.cancel();
    widget.idCtl.removeListener(_typed);
    super.dispose();
  }

  void _typed() {
    if (_id == loaded) return;
    setState(() {
      loaded = '';
      sel.clear();
      had = {};
      note = '';
    });
    _t?.cancel();
    if (_id.length >= 3) _t = Timer(const Duration(milliseconds: 700), _load);
  }

  Future<void> _load() async {
    final id = _id;
    if (id.isEmpty) return;
    setState(() => busy = true);
    try {
      final r = await Guard.post('/ban/staff', {'pass': widget.pass()}).timeout(const Duration(seconds: 12));
      if (!mounted || id != _id) return;
      if (r['ok'] != true) {
        note = '❌ ${r['error'] ?? 'Error'}';
      } else {
        final now = ((r['staff'] as Map?) ?? const {})[id]?.toString() ?? '';
        had = now.split(', ').where(kStaffRoles.contains).toSet();
        sel
          ..clear()
          ..addAll(had);
        loaded = id;
        note = had.isEmpty ? 'ID $id has no power yet' : 'ID $id has now: ${had.join(', ')}';
      }
    } catch (_) {
      note = '❌ Server not answering - tap Load again';
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _save() async {
    final id = loaded;
    if (id.isEmpty || id != _id) return;
    final list = [for (final r in kStaffRoles) if (sel.contains(r)) r];
    setState(() => busy = true);
    try {
      final r = await Guard.post('/ban/role', {'pass': widget.pass(), 'id': id, 'roles': list});
      if (r['ok'] == true) {
        had = list.toSet();
        // the public card changes at once, also when that person's app is closed
        try {
          await Cloud.db.collection('pub').doc(id).set({'roles': list}, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
        } catch (_) {}
        note = list.isEmpty ? '✅ Saved - ID $id has no power now' : '✅ Saved - ID $id: ${list.join(', ')}';
        widget.onSaved?.call();
      } else {
        note = '❌ Not saved: ${r['error'] ?? 'Error'}';
      }
    } catch (_) {
      note = '❌ Not saved - no internet';
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final ready = loaded.isNotEmpty && loaded == _id;
    final changed = ready && (sel.length != had.length || !sel.containsAll(had));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(ready ? 'Tick a power: everything under it is ticked too. Untick what you don\'t want to give, then Save' : 'Write the ID - its powers load by themselves', style: const TextStyle(color: kSub)),
      for (final g in _groups) ...[
        Padding(
            padding: const EdgeInsets.fromLTRB(2, 12, 2, 6),
            child: Text(g[0], style: const TextStyle(color: kGold, fontWeight: FontWeight.w900, letterSpacing: 1))),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final r in g.skip(1))
            FilterChip(
              label: Text(r),
              selected: sel.contains(r),
              onSelected: ready && !busy ? (v) => setState(() => tickPower(sel, r, v)) : null,
            ),
        ]),
      ],
      const SizedBox(height: 14),
      SizedBox(
        height: 50,
        child: FilledButton.icon(
          onPressed: busy ? null : (ready ? (changed ? _save : null) : (_id.isEmpty ? null : _load)),
          icon: busy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(ready ? Icons.save_rounded : Icons.refresh_rounded),
          label: Text(ready ? (changed ? 'SAVE powers' : 'Saved') : 'Load', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
      ),
      if (ready && sel.isNotEmpty)
        TextButton.icon(
          onPressed: busy ? null : () => setState(sel.clear),
          icon: const Icon(Icons.person_remove_rounded, color: Color(0xFFFF6B6B)),
          label: const Text('Untick all (then Save)'),
        ),
      // separate from the posts: the owner lends it to whom he wants, with its own Save (owner 2 Jan)
      if (ready && loaded != '143') BanPowerSwitch(key: ValueKey('ban$loaded'), sid: loaded, pass: () async => widget.pass()),
      if (note.isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: 10), child: Text(note, style: const TextStyle(color: kText, fontSize: 15, fontWeight: FontWeight.w600))),
    ]);
  }
}
