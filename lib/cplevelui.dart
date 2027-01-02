// What people see of the CP levels (owner 2 Jan): how far this CP is, and all ten colours of its design. The ones that
// are not reached yet stand there closed with a lock, so that people see them and level up. For the app owner (ID 143)
// all are open, and the owner can give any level to any CP.
import 'dart:async';

import 'package:flutter/material.dart';

import 'cloud.dart';
import 'cpfx.dart';
import 'cplevel.dart';
import 'cplist.dart';
import 'cpreq.dart' show CpReq, cpTitle;
import 'flavor.dart';
import 'me.dart' show fmt, toast;
import 'ownedit.dart' show OwnEdit;
import 'ownerplus.dart' show AppCfg;
import 'ownerpro.dart' show logMod;
import 'state.dart';
import 'ui.dart';

/// the ten colours of a CP design. [lv] = how far these two are
class CpSteps extends StatelessWidget {
  final String type;
  final int lv;
  final bool couple;
  final int? picked; // the owner chooses one
  final void Function(int tier)? onPick;
  final bool still; // in a list: only the colour of now moves
  const CpSteps({super.key, required this.type, required this.lv, this.couple = false, this.picked, this.onPick, this.still = false});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, b) {
        final w = ((b.maxWidth - 4 * 6) / 5).floorToDouble();
        return Wrap(spacing: 6, runSpacing: 6, children: [for (var t = 0; t < (kVibe ? 1 : kCpTiers); t++) _one(t, w, Me.isOwner || lv >= cpTierFrom(t))]);
      });

  Widget _one(int t, double w, bool open) {
    final from = cpTierFrom(t), now = picked == null ? lv > 0 && cpTier(lv) == t : picked == t, c = cpTint(cpLook(type)[0] as Color, type, from);
    return Semantics(
      label: open ? 'Colour from level $from' : 'Opens at level $from',
      child: GestureDetector(
        onTap: onPick == null ? null : () => onPick!(t),
        child: Container(
          width: w,
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withValues(alpha: .28), const Color(0xFF17111F)]),
            border: Border.all(color: now ? const Color(0xFFFFE9A8) : c.withValues(alpha: .5), width: now ? 2 : 1),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: w * .8,
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                Opacity(opacity: open ? 1 : .5, child: TickerMode(enabled: !still || now, child: FittedBox(child: CpArt(type: type, couple: couple, level: from, w: 80)))),
                if (!open)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xB3000000)),
                    child: const Icon(Icons.lock_rounded, size: 15, color: Colors.white),
                  ),
              ]),
            ),
            const SizedBox(height: 3),
            Text('Lv.$from', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: open ? Colors.white : Colors.white70)),
            FittedBox(child: Text(_short(kCpLevelAt[from - 1]), style: const TextStyle(fontSize: 11, color: kSub))),
          ]),
        ),
      ),
    );
  }

  static String _short(int n) => n >= 1000000 ? '${(n / 1000000).toStringAsFixed(1)}M' : '${n ~/ 1000}K';
}

/// one CP of mine: its level, what is missing, its colours
class CpLevelLine extends StatelessWidget {
  final Cp cp;
  final bool couple;
  const CpLevelLine(this.cp, {super.key, this.couple = false});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: CpPts.tick,
      builder: (_, __, ___) {
        final me = Cloud.user?.uid ?? '', pts = CpPts.of(me, cp.uid, cp.type, cp.name), lv = CpPts.level(me, cp.uid, cp.type, cp.name), real = cpLevel(pts);
        final miss = cpMissing(pts), from = real == 0 || kVibe ? 0 : kCpLevelAt[real - 1];
        final c = cpTint(cpLook(cp.type)[0] as Color, cp.type, lv);
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(lv == 0 ? 'Level 0' : 'Level $lv', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(minHeight: 8, value: miss == 0 ? 1 : ((pts - from) / (pts + miss - from)).clamp(0.0, 1.0), color: c, backgroundColor: Colors.white12),
                ),
              ),
            ]),
            const SizedBox(height: 4),
            Text(
                miss == 0
                    ? 'The highest level'
                    : lv == 0
                        ? 'Others see this CP from level 1: ${fmt(miss)} more coins of gifts to each other'
                        : '${fmt(miss)} more coins of gifts to each other for level ${real + 1}',
                style: const TextStyle(color: kSub, fontSize: 13)),
            if (!kVibe) ...[
              const SizedBox(height: 8),
              CpSteps(type: cp.type, lv: lv, couple: couple, still: true, onPick: Me.isOwner ? (t) => ownerCpLevel(context, me, Me.name, cp, tier: t) : null),
            ],
          ]),
        );
      });
}

/// The app owner gives a CP of anybody a level, and so its colour. [x] = the CP of [name] with somebody.
Future<void> ownerCpLevel(BuildContext context, String uid, String name, Cp x, {int? tier}) async {
  if (!Me.isOwner) return;
  await CpPts.load(now: true);
  var other = x.uid;
  if (other.isEmpty) {
    try {
      other = '${(await CpReq.person(name: x.name))?['uid'] ?? ''}';
    } catch (_) {}
  }
  if (!context.mounted) return;
  if (uid.isEmpty || other.isEmpty) return toast(context, 'This person was not found - try again');
  final k = CpPts.key(uid, other), real = cpLevel(CpPts.own(k, x.type));
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (c) => _OwnerLevel(k: k, name: name, x: x, real: real, start: tier != null ? cpTierFrom(tier) : CpPts.given(k, x.type) ?? (real < 1 ? 1 : real)),
  );
}

class _OwnerLevel extends StatefulWidget {
  final String k, name;
  final Cp x;
  final int real, start;
  const _OwnerLevel({required this.k, required this.name, required this.x, required this.real, required this.start});
  @override
  State<_OwnerLevel> createState() => _OwnerLevelState();
}

class _OwnerLevelState extends State<_OwnerLevel> {
  late int lv = widget.start;
  bool busy = false;

  Future<void> _save(int? to) async {
    setState(() => busy = true);
    final pw = await OwnEdit.pass();
    final e = pw.isEmpty
        ? 'open Owner Panel once and put your password'
        : await AppCfg.store(pw, (now) => {CpPts.cfg: CpPts.next(now[CpPts.cfg], widget.k, widget.x.type, to)});
    if (!mounted) return;
    setState(() => busy = false);
    if (e != null) return toast(context, 'Not saved: $e');
    CpPts.tick.value++;
    logMod(to == null ? 'gave the ${widget.x.type} CP with ${widget.x.name} its real level again' : 'set the ${widget.x.type} CP with ${widget.x.name} to level $to', {'name': widget.name});
    toast(context, to == null ? 'Saved: the real level (${widget.real}) counts again' : 'Saved: level $to. Everybody sees it within a minute');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${cpTitle(widget.x.type)}: ${widget.name} & ${widget.x.name}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
            const SizedBox(height: 10),
            CpDemo(type: widget.x.type, name: widget.name, seat: 96, level: lv),
            CpSteps(type: widget.x.type, lv: lv, picked: cpTier(lv), onPick: (t) => setState(() => lv = cpTierFrom(t))),
            const SizedBox(height: 10),
            Text('Level $lv', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: kGold)),
            Slider(value: lv.toDouble(), min: 1, max: kCpTop.toDouble(), divisions: kCpTop - 1, activeColor: kGold, onChanged: busy ? null : (v) => setState(() => lv = v.round())),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kGold, minimumSize: const Size.fromHeight(46)),
                onPressed: busy ? null : () => _save(lv),
                child: Text(busy ? 'Saving...' : 'Save', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
              ),
            ),
            if (CpPts.given(widget.k, widget.x.type) != null)
              TextButton(onPressed: busy ? null : () => _save(null), child: Text('Back to the real level (${widget.real})')),
          ]),
        ),
      );
}

/// Owner tools on a person: which CP, then its level
Future<void> ownerPickCpLevel(BuildContext context, String uid, String name) async {
  Map<String, dynamic>? d;
  try {
    d = await CpReq.person(uid: uid, name: name);
  } catch (_) {}
  if (!context.mounted) return;
  final cps = cpsIn(d ?? const {});
  if (cps.isEmpty) return toast(context, d == null ? 'No answer - check the internet and try again' : '$name has no CP');
  final x = cps.length == 1
      ? cps.first
      : await showModalBottomSheet<Cp>(
          context: context,
          backgroundColor: kCard,
          builder: (c) => SafeArea(
            child: ListView(shrinkWrap: true, children: [
              Padding(padding: const EdgeInsets.all(12), child: Text('Which CP of $name?', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
              for (final x in cps) ListTile(leading: CpHeart(type: x.type), title: Text(x.name), subtitle: Text(cpTitle(x.type)), onTap: () => Navigator.pop(c, x)),
            ]),
          ),
        );
  if (x != null && context.mounted) await ownerCpLevel(context, uid, name, x);
}
