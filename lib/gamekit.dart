// Shared bits for the in-room games (Carrom, Domino, Colour Cards):
// live game doc at rooms/{roomId}/game/{name}, transactions, join/leave/start, players row, buttons.
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'cloud.dart';
import 'social.dart' show myPublic;
import 'ui.dart';

typedef GameDocRef = DocumentReference<Map<String, dynamic>>;

void openRoomGame(BuildContext context, Widget Function() view) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF15121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (_) => SizedBox(height: MediaQuery.of(context).size.height * 0.9, child: view()),
  );
}

List<Map<String, dynamic>> gamePlayers(Map<String, dynamic> d) =>
    ((d['players'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String get gameMe => Cloud.user?.uid ?? '';

/// Runs [change] on the live game doc inside a transaction. Returns an error text or ''.
Future<String> gameTx(GameDocRef doc, void Function(Map<String, dynamic> d) change) async {
  try {
    await FirebaseFirestore.instance.runTransaction((t) async {
      final s = await t.get(doc);
      final d = Map<String, dynamic>.from(s.data() ?? {});
      change(d);
      d['at'] = FieldValue.serverTimestamp();
      t.set(doc, d);
    });
    return '';
  } catch (e) {
    return e.toString().contains('PERMISSION') ? 'Server rules block games - owner must allow rooms/*/game' : '$e';
  }
}

/// Adds me to the waiting list (max [maxPlayers]).
void gameJoin(Map<String, dynamic> d, int maxPlayers) {
  if (d['state'] == 'play') return;
  final ps = gamePlayers(d);
  if (ps.any((p) => p['uid'] == gameMe) || ps.length >= maxPlayers) return;
  final pub = myPublic();
  ps.add({'uid': gameMe, 'name': pub['name'] ?? '', 'pic': pub['pic'] ?? ''});
  d['players'] = ps;
  if (d['state'] != 'done') d['state'] = 'wait';
  d['host'] ??= gameMe;
}

/// Base state for a live game sheet: listens to the doc, passes idle turns after 40 s.
abstract class LiveGameState<T extends StatefulWidget> extends State<T> with TickerProviderStateMixin<T> {
  GameDocRef get doc;
  Map<String, dynamic> g = {};
  StreamSubscription? _sub;
  Timer? _tick;
  String err = '';
  late final AnimationController pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  List<Map<String, dynamic>> get players => gamePlayers(g);
  int get myIdx => players.indexWhere((p) => p['uid'] == gameMe);
  int get turn => (g['turn'] is int) ? g['turn'] as int : 0;
  String get state => (g['state'] ?? 'wait').toString();
  bool get myTurn => state == 'play' && myIdx >= 0 && myIdx == turn;

  /// Called when a new snapshot arrives (before setState).
  void onDoc(Map<String, dynamic> old, Map<String, dynamic> now) {}

  /// What happens to the doc when the player whose turn it is walks away.
  void passIdle(Map<String, dynamic> d, int stuck) {
    final ps = gamePlayers(d);
    d['turn'] = (stuck + 1) % ps.length;
    d['log'] = '${ps[stuck]['name']} took too long - turn passed';
  }

  @override
  void initState() {
    super.initState();
    _sub = doc.snapshots().listen((s) {
      if (!mounted) return;
      final now = s.data() ?? {};
      onDoc(g, now);
      setState(() => g = now);
    }, onError: (e) {
      if (mounted) setState(() => err = 'Game could not load: $e');
    });
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _skipIfIdle());
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tick?.cancel();
    pulse.dispose();
    super.dispose();
  }

  Future<void> tx(void Function(Map<String, dynamic> d) change) async {
    final e = await gameTx(doc, change);
    if (mounted && e != err) setState(() => err = e);
  }

  void _skipIfIdle() {
    if (state != 'play' || myIdx < 0 || myTurn) return;
    final at = g['at'];
    if (at is! Timestamp || DateTime.now().difference(at.toDate()).inSeconds < 40) return;
    final stuck = turn;
    tx((d) {
      final a = d['at'];
      if (d['state'] != 'play' || d['turn'] != stuck || a is! Timestamp) return;
      if (DateTime.now().difference(a.toDate()).inSeconds < 40) return;
      passIdle(d, stuck);
    });
  }

  void leave() => tx((d) {
        final ps = gamePlayers(d);
        final i = ps.indexWhere((p) => p['uid'] == gameMe);
        if (i < 0) return;
        ps.removeAt(i);
        d['players'] = ps;
        if (ps.isEmpty) {
          d.clear();
          d['state'] = 'wait';
          d['players'] = [];
          return;
        }
        if (d['state'] == 'play') {
          if (ps.length < 2) {
            d['state'] = 'done';
            d['winner'] = ps.first['name'];
            d['log'] = '${ps.first['name']} wins - the other player left';
          } else {
            onLeaveDuringPlay(d, i);
            final t = d['turn'] as int? ?? 0;
            d['turn'] = (t > i ? t - 1 : t) % ps.length;
          }
        }
        if (d['host'] == gameMe) d['host'] = ps.first['uid'];
      });

  /// Clean up the leaving player's things (cards, tiles...) while a game runs.
  void onLeaveDuringPlay(Map<String, dynamic> d, int idx) {}

  void reset() => tx((d) {
        d.clear();
        d['state'] = 'wait';
        d['players'] = [];
      });

  Widget playersRow({Color Function(int i)? colorOf, String Function(int i)? sub}) {
    final ps = players;
    if (ps.isEmpty) return const Text('No players yet - tap Join', style: TextStyle(color: kSub));
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 0; i < ps.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: AnimatedBuilder(
              animation: pulse,
              builder: (_, __) {
                final active = state == 'play' && i == turn;
                final c = colorOf?.call(i) ?? kGold;
                return Column(children: [
                  Container(
                    padding: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: active ? c : Colors.white24, boxShadow: [
                      if (active) BoxShadow(color: c.withOpacity(0.5 + 0.4 * pulse.value), blurRadius: 8 + 10 * pulse.value),
                    ]),
                    child: Avatar((ps[i]['name'] ?? '?').toString(), pic: (ps[i]['pic'] ?? '').toString(), size: 40, ring: false),
                  ),
                  const SizedBox(height: 3),
                  SizedBox(
                    width: 72,
                    child: Text((ps[i]['name'] ?? '').toString(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, color: active ? kGold : kSub, fontWeight: FontWeight.w800)),
                  ),
                  if (sub != null)
                    Text(sub(i), style: const TextStyle(fontSize: 10, color: kText, fontWeight: FontWeight.w700)),
                ]);
              },
            ),
          ),
      ]),
    );
  }

  /// Join / Leave / Start row shown when no game is running.
  Widget lobbyBar({required int minPlayers, required int maxPlayers, required void Function(Map<String, dynamic> d) start, bool roomOwner = false}) {
    final ps = players;
    final inGame = myIdx >= 0;
    final host = g['host'] == gameMe || roomOwner;
    return Row(children: [
      if (!inGame && ps.length < maxPlayers) Expanded(child: gameBtn('Join game', kGold, Colors.black, () => tx((d) => gameJoin(d, maxPlayers)))),
      if (inGame) Expanded(child: gameBtn('Leave', kCard2, kText, leave)),
      if (inGame && host && ps.length >= minPlayers) ...[
        const SizedBox(width: 10),
        Expanded(
            child: gameBtn(state == 'done' ? 'Play again' : 'Start', kGold, Colors.black, () => tx((d) {
                  if (gamePlayers(d).length < minPlayers || d['state'] == 'play') return;
                  start(d);
                }))),
      ],
      if (inGame && ps.length < minPlayers)
        Padding(
          padding: const EdgeInsets.only(left: 10),
          child: Text('Need $minPlayers players', style: const TextStyle(color: kSub, fontSize: 12)),
        ),
    ]);
  }

  Widget header(String title) => Column(children: [
        const SizedBox(height: 10),
        Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 8),
        Row(children: [
          const SizedBox(width: 48),
          Expanded(child: Center(child: GoldText(title, size: 24))),
          SizedBox(
            width: 48,
            child: state != 'wait'
                ? IconButton(onPressed: reset, icon: const Icon(Icons.restart_alt_rounded, color: kSub), tooltip: 'New game')
                : null,
          ),
        ]),
      ]);

  Widget footerInfo() => Column(mainAxisSize: MainAxisSize.min, children: [
        if ((g['log'] ?? '').toString().isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Text(g['log'].toString(), textAlign: TextAlign.center, style: const TextStyle(color: kText, fontWeight: FontWeight.w700)),
          ),
        if (state == 'done' && g['winner'] != null)
          Padding(padding: const EdgeInsets.only(top: 4), child: GoldText('🏆 ${g['winner']} wins!', size: 20)),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.all(6), child: Text(err, style: const TextStyle(color: kPink, fontSize: 12))),
      ]);
}

Widget gameBtn(String t, Color bg, Color fg, VoidCallback? onTap) => ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          minimumSize: const Size.fromHeight(46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
      child: Text(t, style: const TextStyle(fontWeight: FontWeight.w900)),
    );
