// AFFI Ludo: the event of the week. Stones come from playing; hits bring its two dice.
import 'dart:math';

import 'package:flutter/material.dart';

import '../ledger.dart' show Ledger;
import '../state.dart';
import 'art.dart';
import 'dice.dart';
import 'home.dart';
import 'sfx.dart';
import 'skins.dart';
import 'wallet.dart';

const kHitStones = 100, kHitGems = 60, kHitHp = 100;

/// what one hit does: (chance in 100, points)
const kHitOdds = [(35, 0), (40, 2), (20, 5), (5, 12)];

int rollHit(Random r) {
  var x = r.nextInt(100);
  for (final (c, p) in kHitOdds) {
    if (x < c) return p;
    x -= c;
  }
  return 0;
}

class EventsPage extends StatefulWidget {
  const EventsPage({super.key});
  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  final r = Random.secure();
  int pick = 0; // 0 = the dice for stones, 1 = the best one for diamonds
  String said = '';
  int get no => weekNo() % kEvents.length;
  Skin1 get die => kEventDice[(no * 2 + pick) % kEventDice.length];
  String get _k => 'ev${weekKey()}_$pick';
  int get hp => LM.stat(_k);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  void _hit(int times) {
    if (a.isAnimating) return;
    if (LM.has('dice', die.id)) return ludoSay(context, 'You have this one already');
    final gems = pick == 1, cost = (gems ? kHitGems : kHitStones) * times;
    if (gems && !Me.isOwner && Me.gold < cost) return ludoSay(context, 'Not enough diamonds');
    if (!gems && LM.stones < cost) return ludoSay(context, 'Not enough stones - play games to get them');
    if (gems) {
      if (!Me.isOwner) {
        Me.gold -= cost;
        Ledger.log('Store', 'Event hits x$times', coins: -cost);
      }
    } else {
      LM.add('st', -cost);
    }
    var sum = 0, good = 0;
    for (var i = 0; i < times; i++) {
      final p = rollHit(r);
      sum += p;
      if (p > 0) good++;
    }
    LM.m[_k] = min(kHitHp, hp + sum);
    if (hp >= kHitHp) LM.give(die.id);
    Me.save();
    a.forward(from: 0);
    Sfx.play(good > 0 ? 'hit' : 'tap');
    setState(() => said = good == 0 ? 'Missed!' : times == 1 ? 'Hit! +$sum' : '$good of $times hits, +$sum');
    if (hp >= kHitHp) {
      Sfx.play('win');
      ludoSay(context, '${die.name} dice is yours!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final (name, icon, ca, cb) = kEvents[no];
    final locked = LM.level < 5, have = LM.has('dice', die.id), part = have ? 1.0 : hp / kHitHp;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: RadialGradient(center: const Alignment(0, -.35), radius: 1.15, colors: [ca, Color.lerp(ca, cb, .7)!, cb])),
      child: SafeArea(
        bottom: false,
        child: ListView(padding: EdgeInsets.only(bottom: 100 + MediaQuery.of(context).padding.bottom), children: [
          const TopBar3(),
          Center(child: GT(name, size: 36)),
          Center(child: Text('Ends in ${leftText(weekLeft())}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
          const SizedBox(height: 6),
          SizedBox(
            height: 230,
            child: Stack(alignment: Alignment.center, children: [
              Opacity(opacity: .35, child: pic3d(icon, 230)),
              AnimatedBuilder(
                animation: a,
                builder: (_, c) => Transform.translate(offset: Offset(sin(a.value * pi * 7) * 9 * (1 - a.value), 0), child: Transform.scale(scale: 1 - .1 * sin(a.value * pi), child: c)),
                child: Floating(child: DieCube(die, size: 150, glow: have)),
              ),
              AnimatedBuilder(
                animation: a,
                builder: (_, __) => a.isAnimating ? Transform.translate(offset: Offset(110 - 80 * a.value, -80 + 50 * a.value), child: Transform.rotate(angle: 1 - 1.6 * a.value, child: pic3d('hammer', 92))) : const SizedBox(),
              ),
            ]),
          ),
          Center(child: Text(die.name, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 24))),
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 8, 40, 4),
            child: Stack(alignment: Alignment.center, children: [
              ClipRRect(borderRadius: BorderRadius.circular(12), child: LinearProgressIndicator(value: part, minHeight: 24, color: const Color(0xFF69F0AE), backgroundColor: const Color(0x88000000))),
              Text(have ? 'Yours' : '$hp / $kHitHp', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 15)),
            ]),
          ),
          SizedBox(height: 28, child: Center(child: Text(said, style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 19)))),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final p in const [0, 1])
              GestureDetector(
                onTap: () => setState(() {
                  pick = p;
                  said = '';
                }),
                child: Container(
                  width: 134,
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: pick == p ? const Color(0xAAFFB300) : const Color(0x66000000), border: Border.all(color: pick == p ? Colors.white : Colors.white30, width: 2)),
                  child: Column(children: [DieCube(kEventDice[(no * 2 + p) % kEventDice.length], size: 56), Text(kEventDice[(no * 2 + p) % kEventDice.length].name, style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 15)), Text(p == 0 ? 'with stones' : 'the best, with diamonds', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))]),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          if (locked)
            Panel3(child: Text('Events open at level 5. You are level ${LM.level}.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)))
          else ...[
            if (pick == 0) Row(mainAxisAlignment: MainAxisAlignment.center, children: [pic3d('gem_stone', 24), Text('  My stones: ${short(LM.stones)}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 17))]),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final n in const [1, 10])
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Btn3(
                    a: const Color(0xFFFFC53D), b: const Color(0xFFF0591E), pad: const EdgeInsets.symmetric(horizontal: 26, vertical: 9),
                    onTap: () => _hit(n),
                    child: Column(children: [GT.white('Hit x$n', size: 21, edge: const Color(0xFF7A1E00)), Row(mainAxisSize: MainAxisSize.min, children: [pick == 0 ? pic3d('gem_stone', 16) : gemIcon(16), Text(' ${short((pick == 0 ? kHitStones : kHitGems) * n)}', style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 14))])]),
                  ),
                ),
            ]),
          ],
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Text('Chance of every hit: ${kHitOdds.map((e) => e.$2 == 0 ? 'miss ${e.$1}%' : '+${e.$2}: ${e.$1}%').join(',  ')}.  Stones: win a game 150, lose 60 (online).', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ),
        ]),
      ),
    );
  }
}
