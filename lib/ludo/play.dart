// AFFI Ludo: the screen while playing. Players, their dice, emojis, chat and voice are the same for every game;
// the middle is the game itself (games.dart).
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../noto_list.dart' show kNoto;
import '../roommenu.dart' show emoPic;
import '../roomplus.dart' show MiniRoom;
import '../rtc.dart';
import '../words.dart';
import 'art.dart';
import 'games.dart';
import 'sfx.dart';
import 'skins.dart';
import 'table.dart';
import 'wallet.dart';

const kPhrases = ['Salam!', 'Jaldi khelo', 'Wah!', 'Kya baat hai', 'Good game', 'Haha', 'Mar diya!', 'Bach gaya!', 'Sorry', 'Aik aur game?', 'Shabash', 'Khuda hafiz'];

class PlayPage extends StatefulWidget {
  const PlayPage(this.table, {super.key, this.friends = false});
  final LTable table;
  final bool friends;
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> with TickerProviderStateMixin {
  LTable get t => widget.table;
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 650))..repeat(reverse: true);
  Timer? _sec;
  bool _paid = false, _ended = false, _out = false;
  int kills = 0;
  int? _lastSeq;
  final log = <(String, String)>[]; // chat of this game: name, words
  final _saidAt = <String, int>{};
  bool talk = false, inVoice = false, voiceBusy = false;

  @override
  void initState() {
    super.initState();
    for (final e in t.says.entries) {
      _saidAt[e.key] = ((e.value as Map)['n'] as num?)?.toInt() ?? 0;
    }
    t.addListener(_change);
    _sec = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
    _change();
  }

  @override
  void dispose() {
    t.removeListener(_change);
    _sec?.cancel();
    pulse.dispose();
    if (inVoice) Rtc.leave();
    t.leave();
    super.dispose();
  }

  void _change() {
    if (!mounted) return;
    if (t.st == 'play' && !_paid) {
      _paid = true;
      if (t.want.bet > 0) LM.add('c', -t.want.bet);
      Sfx.play('open');
    }
    if (t.s['seq'] != _lastSeq) {
      _lastSeq = t.s['seq'] as int?;
      final h = t.s['hit'];
      if (h is Map && h['by'] == t.mySeat && !t.passPhone) kills++;
    }
    // new words over somebody's picture
    t.says.forEach((k, v) {
      final n = ((v as Map)['n'] as num?)?.toInt() ?? 0;
      if (n <= (_saidAt[k] ?? 0)) return;
      _saidAt[k] = n;
      final i = int.tryParse(k) ?? -1;
      if (!'${v['x']}'.contains(':') && i >= 0 && i < t.seats.length) log.add(('${t.seats[i]['name']}', '${v['x']}'));
      _pop[k] = ('${v['x']}', DateTime.now());
      if (i != t.mySeat) Sfx.play('tap');
    });
    if ((t.st == 'done' || t.s['over'] == true) && !_ended) {
      _ended = true;
      final wait = t.want.game == 'carrom' || t.want.game == 'pool' ? 3600 : 1700;
      Future.delayed(Duration(milliseconds: wait), _finish);
    }
    if (t.st == 'gone' && !_ended) {
      _ended = true;
      Navigator.of(context).maybePop();
    }
    setState(() {});
  }

  final _pop = <String, (String, DateTime)>{};

  void _finish() {
    if (_out) return;
    final me = max(0, t.mySeat);
    final won = t.rules.winners(t.s).contains(me);
    final pays = t.want.bet > 0 ? t.rules.pays(t.s, t.want.bet) : List<int>.filled(t.seats.length, 0);
    final pay = me < pays.length ? pays[me] : 0;
    final before = LM.level;
    if (!t.passPhone) {
      LM.result(game: t.want.game, won: won, pay: pay, bet: t.want.bet, kills: kills, seats: t.seats.length, mode: widget.friends ? 'friends' : t.want.mode, online: t.online);
    }
    if (!mounted) return;
    Sfx.play(won ? 'win' : 'lose');
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xCC050818),
      transitionDuration: const Duration(milliseconds: 420),
      transitionBuilder: (_, a, __, c) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
      pageBuilder: (c, _, __) => _ResultCard(t: t, won: won, pays: pays, level: LM.level > before ? LM.level : 0, onDone: () {
        Navigator.pop(c);
        _out = true;
        Navigator.of(context).pop();
      }),
    );
  }

  Future<void> _askLeave() async {
    if (_ended || t.st != 'play') {
      _out = true;
      Navigator.of(context).pop();
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => LudoDialog(
        title: 'Leave the game?',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t.want.bet > 0 ? 'You lose the ${short(t.want.bet)} coins of this table.' : 'This game will be lost.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 15)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Btn3(a: const Color(0xFFFF6B6B), b: const Color(0xFFC62828), onTap: () => Navigator.pop(c, true), child: const GT.white('Leave', edge: Color(0xFF5C0A0A)))),
            const SizedBox(width: 12),
            Expanded(child: Btn3(onTap: () => Navigator.pop(c, false), child: const GT.white('Stay', edge: Color(0xFF14480A)))),
          ]),
        ]),
      ),
    );
    if (yes != true || !mounted) return;
    if (!t.passPhone) LM.result(game: t.want.game, won: false, pay: 0, bet: t.want.bet, kills: kills, seats: t.seats.length, mode: t.want.mode, online: t.online);
    _ended = _out = true;
    Navigator.of(context).pop();
  }

  // ---- voice at the table
  Future<void> _voice() async {
    if (voiceBusy) return;
    if (!t.online) return;
    setState(() => voiceBusy = true);
    if (!inVoice) {
      if (MiniRoom.now.value != null) MiniRoom.close(); // one voice at a time
      final why = await Rtc.joinVoice(Rtc.chan('table', t.ref!.id), onSeat: true);
      if (why == null) {
        inVoice = true;
        await Rtc.mute(false);
        talk = true;
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(why)));
      }
    } else {
      talk = !talk;
      await Rtc.mute(!talk);
    }
    if (mounted) setState(() => voiceBusy = false);
  }

  void _emojis() => showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xF2141C4A),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (c) {
          final list = [for (final n in kNoto.take(40)) 'n:$n', if (kNoto.isEmpty) ...const ['f:grinning_face', 'f:red_heart', 'f:fire', 'f:clown_face']];
          return SafeArea(
            child: SizedBox(
              height: 300,
              child: GridView.count(
                crossAxisCount: 6,
                padding: const EdgeInsets.all(12),
                children: [
                  for (final e in list)
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(c);
                        t.say(e);
                      },
                      child: Center(child: emoPic(e, 40)),
                    ),
                ],
              ),
            ),
          );
        },
      );

  void _chat() {
    final ctl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xF2141C4A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) {
        void send(String x) {
          final w = x.trim();
          Navigator.pop(c);
          if (w.isEmpty) return;
          t.say(Words.open(w.length > 60 ? w.substring(0, 60) : w, where: 'Ludo table').replaceAll(':', ' '));
        }

        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
          child: SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (log.isNotEmpty)
                SizedBox(
                  height: 120,
                  child: ListView(reverse: true, padding: const EdgeInsets.all(12), children: [
                    for (final l in log.reversed.take(40))
                      Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('${l.$1}: ${l.$2}', style: const TextStyle(color: Colors.white, fontSize: 14))),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final p in kPhrases)
                    GestureDetector(
                      onTap: () => send(p),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(color: const Color(0xFF2B4BB8), borderRadius: BorderRadius.circular(18)),
                        child: Text(p, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: ctl,
                      maxLength: 60,
                      onSubmitted: send,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(counterText: '', hintText: 'Write...', hintStyle: const TextStyle(color: Colors.white54), filled: true, fillColor: const Color(0xFF0E1436), border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Btn3(pad: const EdgeInsets.all(11), onTap: () => send(ctl.text), child: const Icon(Icons.send_rounded, color: Colors.white)),
                ]),
              ),
            ]),
          ),
        );
      },
    );
  }

  // ---- players
  Widget seatChip(int i, {bool right = false, double size = 50, Widget? extra}) {
    if (i < 0 || i >= t.seats.length) return const SizedBox.shrink();
    final p = t.seats[i];
    final on = t.st == 'play' && t.turn == i && t.s['over'] != true;
    final here = t.rules.inGame(t.s, i);
    final part = on && t.online ? t.left / LTable.turnSecs : (on ? 1.0 : 0.0);
    final col = kGameSeatColour(t, i);
    final pop = _pop['$i'];
    final fresh = pop != null && DateTime.now().difference(pop.$2).inMilliseconds < 3800;
    final face = GestureDetector(
      onTap: () => showPlayer(context, p, t),
      child: SizedBox(
        width: size + 12,
        height: size + 12,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          if (on) SizedBox(width: size + 10, height: size + 10, child: CircularProgressIndicator(value: part, strokeWidth: 4, color: part < .3 ? const Color(0xFFFF5252) : const Color(0xFF69F0AE), backgroundColor: Colors.white24)),
          Opacity(opacity: here ? 1 : .35, child: Face('${p['name']}', '${p['pic'] ?? ''}', size: size, crown: '${p['crn'] ?? ''}', ring: size == 58 ? col : lGold, bot: p['bot'] == true, level: ((p['lv'] as num?) ?? 0).toInt())),
          if (fresh && pop.$1.contains(':')) _PopIn(key: ValueKey('${pop.$2}'), child: emoPic(pop.$1, size * 1.15)),
          if (!here) const Icon(Icons.logout_rounded, color: Colors.white, size: 26),
        ]),
      ),
    );
    if (size == 58) {
      // his design: a coloured card, the picture stands out on top
      final dark = Color.lerp(col, const Color(0xFF0A1036), .55)!;
      return Stack(clipBehavior: Clip.none, children: [
        Container(
          width: 104,
          margin: const EdgeInsets.only(top: 34),
          padding: const EdgeInsets.fromLTRB(5, 36, 5, 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(col, Colors.white, .1)!, dark]),
            border: Border.all(color: Color.lerp(col, Colors.white, on ? .75 : .4)!, width: 2.4),
            boxShadow: [BoxShadow(color: on ? col.withValues(alpha: .95) : const Color(0x66000000), blurRadius: on ? 18 : 8, spreadRadius: on ? 1 : 0)],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              decoration: BoxDecoration(color: const Color(0xAA0A1036), borderRadius: BorderRadius.circular(8)),
              child: Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(height: 4),
            if (p['c'] != null)
              Row(mainAxisSize: MainAxisSize.min, children: [coinIcon(16), const SizedBox(width: 4), Text(short((p['c'] as num).toInt()), style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 15))])
            else
              const SizedBox(height: 16),
          ]),
        ),
        Positioned(left: 17, top: 0, child: face),
        if (extra != null) Positioned(left: right ? -46 : null, right: right ? null : -46, top: 44, child: extra),
        if (fresh && !pop.$1.contains(':'))
          Positioned(
            left: right ? null : 60,
            right: right ? 60 : null,
            top: -6,
            child: _PopIn(
              key: ValueKey('${pop.$2}'),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 170),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6)]),
                child: Text(pop.$1, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF1B1B2A), fontWeight: FontWeight.w800, fontSize: 13)),
              ),
            ),
          ),
      ]);
    }
    final card = SizedBox(
      width: 98,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        face,
        Transform.translate(
          offset: const Offset(0, -6),
          child: Plate3(
            pad: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: SizedBox(
              width: 82,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${p['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w900)),
                if (p['c'] != null) Row(mainAxisSize: MainAxisSize.min, children: [coinIcon(14), const SizedBox(width: 3), Text(short((p['c'] as num).toInt()), style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 13))]),
              ]),
            ),
          ),
        ),
      ]),
    );
    final row = [card, if (extra != null) ...[const SizedBox(width: 2), extra]];
    return Stack(clipBehavior: Clip.none, children: [
      Row(mainAxisSize: MainAxisSize.min, children: right ? row.reversed.toList() : row),
      if (fresh && !pop.$1.contains(':'))
        Positioned(
          left: right ? null : size * .7,
          right: right ? size * .7 : null,
          top: -16,
          child: _PopIn(
            key: ValueKey('${pop.$2}'),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 170),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 6)]),
              child: Text(pop.$1, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF1B1B2A), fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final w = t.want;
    final mode = w.game == 'ludo' ? '  ${kModeNames[w.mode] ?? ''}' : '';
    return PopScope(
      canPop: _out,
      onPopInvokedWithResult: (did, _) {
        if (!did) _askLeave();
      },
      child: Scaffold(
        backgroundColor: lDeep,
        body: ThemeBg(
          switch (w.game) { 'ludo' => boardBg(t.seats.isEmpty ? LM.worn('board') : t.skin('board').id), 'domino' => 'home', _ => w.game },
          child: SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
                child: Row(children: [
                  Btn3(a: const Color(0xFF5B7BE8), b: const Color(0xFF2B3F9E), r: 14, deep: 4, pad: const EdgeInsets.all(7), onTap: _askLeave, child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: const {'carrom', 'pool', 'patti', 'snakes'}.contains(w.game)
                        ? SizedBox(height: 62, child: Image.asset('assets/ludo/ti_${w.game}.webp', fit: BoxFit.contain, filterQuality: FilterQuality.medium))
                        : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: GT('${kGameNames[w.game]}$mode', size: 19)),
                  ),
                  if (w.bet > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xAA0A0F2E), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x66FFD54F))),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [coinIcon(20), const SizedBox(width: 5), Text(short(w.game == 'patti' ? ((t.s['pot'] as int?) ?? 0) : w.bet * w.n), style: const TextStyle(fontFamily: kFont, color: Colors.white, fontSize: 16))]),
                    ),
                  const SizedBox(width: 8),
                  Btn3(
                    a: const Color(0xFF5B7BE8), b: const Color(0xFF2B3F9E), r: 14, deep: 4, pad: const EdgeInsets.all(7),
                    onTap: () => showDialog(context: context, builder: (_) => HowTo(w.game, w.mode)),
                    child: const Icon(Icons.question_mark_rounded, color: Colors.white, size: 20),
                  ),
                ]),
              ),
              if (t.err.isNotEmpty) Text(t.err, style: const TextStyle(color: Color(0xFFFFB74D), fontSize: 12)),
              Expanded(
                child: t.s.isEmpty || t.seats.isEmpty
                    ? const Center(child: CircularProgressIndicator(color: lGold))
                    : GameView(table: t, pulse: pulse, chip: seatChip),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  if (t.online)
                    _round(voiceBusy ? Icons.hourglass_top_rounded : inVoice ? (talk ? Icons.mic_rounded : Icons.mic_off_rounded) : Icons.headset_mic_rounded, inVoice && talk ? const Color(0xFF43D17A) : const Color(0xFF5B7BE8), _voice, inVoice ? (talk ? 'Mic on' : 'Mic off') : 'Voice'),
                  _round(Icons.emoji_emotions_rounded, const Color(0xFF9A4DFF), _emojis, 'Emoji'),
                  _round(Icons.chat_bubble_rounded, const Color(0xFF29B6F6), _chat, 'Chat'),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _round(IconData i, Color c, VoidCallback f, String l) => Btn3(
        a: Color.lerp(c, Colors.white, .2)!, b: Color.lerp(c, Colors.black, .3)!, edge: const Color(0xFFFFC23C), r: 24, deep: 5, pad: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: f,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (l == 'Emoji') pic3d('grinning_face_with_smiling_eyes', 28) else Icon(i, color: Colors.white, size: 24),
          const SizedBox(width: 7),
          GT.white(l, size: 17, edge: Color.lerp(c, Colors.black, .65)!),
        ]),
      );
}

class _PopIn extends StatelessWidget {
  const _PopIn({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 380), curve: Curves.elasticOut, builder: (_, v, c) => Transform.scale(scale: v, child: c), child: child),
      );
}

/// blue box with a gold edge and a ribbon, used for every small window
class LudoDialog extends StatelessWidget {
  const LudoDialog({super.key, required this.title, required this.child, this.close = true, this.neon = false});
  final String title;
  final Widget child;
  final bool close, neon;
  @override
  Widget build(BuildContext context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
          Container(
            margin: const EdgeInsets.only(top: 22),
            padding: const EdgeInsets.fromLTRB(18, 34, 18, 20),
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: neon ? const [Color(0xF2101A5A), Color(0xF2070A2A)] : const [Color(0xFF2C7BE5), Color(0xFF123A94)]),
              border: Border.all(color: neon ? const Color(0xFF4CC9FF) : lGold, width: 3),
              boxShadow: [BoxShadow(color: neon ? const Color(0xAA7A3AFF) : const Color(0xAA000000), blurRadius: 24, offset: Offset(0, neon ? 0 : 10))],
            ),
            child: child,
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB24BFF), Color(0xFF6A1BC9)]),
              border: Border.all(color: lGold, width: 2.4),
            ),
            child: GT.white(title, size: 20, edge: const Color(0xFF34086B)),
          ),
          if (close)
            Positioned(
              right: -8,
              top: 8,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(width: 36, height: 36, decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFE53935), border: Border.all(color: Colors.white, width: 2.4)), child: const Icon(Icons.close_rounded, color: Colors.white, size: 21)),
              ),
            ),
        ]),
      );
}

class _ResultCard extends StatefulWidget {
  const _ResultCard({required this.t, required this.won, required this.pays, required this.level, required this.onDone});
  final LTable t;
  final bool won;
  final List<int> pays;
  final int level;
  final VoidCallback onDone;
  @override
  State<_ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends State<_ResultCard> with SingleTickerProviderStateMixin {
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.t, rank = [for (final x in (t.s['rank'] as List?) ?? const []) (x as num).toInt()];
    final win = t.rules.winners(t.s);
    return Material(
      type: MaterialType.transparency,
      child: Stack(alignment: Alignment.center, children: [
        if (widget.won) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: Confetti(a)))),
        SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            pic3d(widget.won ? 'trophy' : 'crying_face', 120),
            GT(widget.won ? 'You win!' : t.passPhone ? '${t.seats[rank.isEmpty ? 0 : rank.first]['name']} wins!' : 'You lost', size: 42),
            const SizedBox(height: 14),
            Container(
              width: 310,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: const Color(0xEE1A3A94), border: Border.all(color: lGold, width: 2.5)),
              child: Column(children: [
                for (final i in rank)
                  if (i < t.seats.length)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(children: [
                        SizedBox(width: 30, child: win.contains(i) ? pic3d('1st_place_medal', 28) : Text('${rank.indexOf(i) + 1}', textAlign: TextAlign.center, style: const TextStyle(fontFamily: kFont, color: Colors.white70, fontSize: 18))),
                        const SizedBox(width: 6),
                        Face('${t.seats[i]['name']}', '${t.seats[i]['pic'] ?? ''}', size: 38, crown: '${t.seats[i]['crn'] ?? ''}', bot: t.seats[i]['bot'] == true),
                        const SizedBox(width: 10),
                        Expanded(child: Text('${t.seats[i]['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
                        if (t.want.bet > 0 && i < widget.pays.length) ...[coinIcon(18), const SizedBox(width: 4), Text(short(widget.pays[i]), style: const TextStyle(fontFamily: kFont, color: lGold, fontSize: 17))],
                      ]),
                    ),
              ]),
            ),
            if (widget.level > 0) ...[const SizedBox(height: 12), GT('Level ${widget.level}!', size: 26)],
            const SizedBox(height: 18),
            Btn3(pad: const EdgeInsets.symmetric(horizontal: 54, vertical: 13), onTap: widget.onDone, child: const GT.white('OK', size: 24, edge: Color(0xFF14480A))),
          ]),
        ),
      ]),
    );
  }
}

class Confetti extends CustomPainter {
  Confetti(this.a) : super(repaint: a);
  final Animation<double> a;
  @override
  void paint(Canvas c, Size z) {
    final r = Random(3);
    const cols = [Color(0xFFFF5252), Color(0xFFFFD740), Color(0xFF69F0AE), Color(0xFF40C4FF), Color(0xFFE040FB)];
    for (var i = 0; i < 70; i++) {
      final x = r.nextDouble() * z.width, sp = 1 + r.nextInt(2), y0 = r.nextDouble();
      final y = ((y0 + a.value * sp) % 1.0) * (z.height + 40) - 20;
      c.save();
      c.translate(x + sin((a.value * sp + y0) * 2 * pi) * 18, y);
      c.rotate((a.value * 4 * sp + y0) * 2 * pi);
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: 9, height: 5 + 4 * cos(a.value * 12 * pi + i)), Paint()..color = cols[i % 5]);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class HowTo extends StatelessWidget {
  const HowTo(this.game, this.mode, {super.key});
  final String game, mode;
  static const _t = {
    'ludo': 'Roll the dice and take your four tokens round the board into the middle. A 6 brings a token out and gives another roll; three 6 in a row lose the turn. Stop on another player\'s token to send it home (not on a star, and not when two stand together). A kill or a token at home gives another roll.',
    'snakes': 'Roll and walk from 1 to 100. A ladder takes you up, a snake takes you down. You need the exact number for 100. A 6 gives another roll.',
    'domino': 'Lay a tile that fits one of the two ends. No tile fits? Take one from the pile. The first with no tiles wins. If nobody can play, the fewest dots win.',
    'patti': 'Everybody gets three cards. Play blind, or see your cards (then you pay double). Chaal = go on, Raise = double, Pack = give up, Show = open the cards when two are left. Trail > Pure sequence > Sequence > Colour > Pair > High card.\n\nCoins have no value and can never be changed into money.',
    'carrom': 'Slide the striker on your line, pull back on the board and let go. Pot all your coins (white starts at the bottom). The red queen must be covered with one of your coins. The striker in a hole is a foul.',
    'pool': 'Hold the stick behind the white ball, aim, pull it back and let go: the further back, the harder. A tap on a ball points the stick at it. The first ball you pot decides: full or striped. Pot all of yours, then the black 8. The white ball in a hole, or touching a wrong ball first, is a foul: the other one may place the white ball.',
  };
  static const _m = {
    'quick': '\n\nQuick: one token starts outside, and the first token at home wins the game.',
    'arrow': '\n\nQuick Arrow: like Quick, and a purple arrow carries you on to the next arrow.',
    'team': '\n\nTeam up: you and the player opposite are partners. Partners never kill each other, and both must bring all tokens home.',
  };
  @override
  Widget build(BuildContext context) => LudoDialog(
        title: 'How to play',
        child: SingleChildScrollView(child: Text('${_t[game] ?? ''}${game == 'ludo' ? _m[mode] ?? '' : ''}', style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.4))),
      );
}
