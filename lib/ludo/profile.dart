// AFFI Ludo: my profile with the games I won, and the settings.
import 'package:flutter/material.dart';

import '../cloud.dart';
import '../editprofile.dart' show EditProfilePage;
import '../fx.dart' show svipBadge, vipBadge;
import '../main.dart' show LoginPage;
import '../me.dart' show BagPage, MeTab, SettingsPage, StorePage;
import '../owner.dart' show Owner;
import '../state.dart';
import 'art.dart';
import 'home.dart';
import 'play.dart' show HowTo, LudoDialog;
import 'shop.dart';
import 'skins.dart';
import 'wallet.dart';

class LudoProfile extends StatefulWidget {
  const LudoProfile({super.key});
  @override
  State<LudoProfile> createState() => _LudoProfileState();
}

class _LudoProfileState extends State<LudoProfile> {
  Future<void> _go(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    if (mounted) setState(() {});
  }

  bool room = false; // false = Ludo (his bright design), true = the voice rooms (his neon design)

  @override
  Widget build(BuildContext context) {
    final g = LM.stat('g'), w = LM.stat('w');
    final ink = room ? Colors.white : const Color(0xFF241A66), soft = room ? const Color(0xFFB9C8FF) : const Color(0xFF5A4F9A);
    Widget box(Widget child, {EdgeInsets pad = const EdgeInsets.all(14)}) => room
        ? NeonBox(pad: pad, child: child)
        : Container(
            padding: pad,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFFFF), Color(0xFFEDE6FF), Color(0xFFE3EBFF)]),
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [BoxShadow(color: Color(0xFFB9A6EE), offset: Offset(0, 6)), BoxShadow(color: Color(0x55321A7A), blurRadius: 16, offset: Offset(0, 12))],
            ),
            child: child,
          );
    const tint = [Color(0xFFFFB3D4), Color(0xFFFFE08A), Color(0xFFB2F0D4), Color(0xFFAFD8FF), Color(0xFFD8C2FF), Color(0xFFFFCDA8), Color(0xFFFFB3D4), Color(0xFFB2F0D4), Color(0xFFFFE08A), Color(0xFFAFD8FF), Color(0xFFD8C2FF), Color(0xFFFFB3D4)];
    Widget tile(int i, String pic, String t, String v) => Container(
          padding: const EdgeInsets.fromLTRB(5, 4, 5, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: room ? const [Color(0xFF14225E), Color(0xFF080D30)] : [Color.lerp(tint[i % 12], Colors.white, .35)!, tint[i % 12]]),
            border: Border.all(color: room ? (i.isEven ? const Color(0xFF35B6FF) : const Color(0xFFA45CFF)) : Colors.white, width: 1.8),
            boxShadow: [BoxShadow(color: room ? const Color(0x664C6BFF) : Color.lerp(tint[i % 12], Colors.black, .22)!, blurRadius: room ? 7 : 0, offset: Offset(0, room ? 0 : 3))],
          ),
          child: Row(children: [
            Image.asset('assets/ludo/$pic.webp', width: 36, height: 36, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
            const SizedBox(width: 4),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(child: Text(v, style: TextStyle(fontFamily: kFont, color: ink, fontSize: 19, height: 1.1))),
                FittedBox(child: Text(t, style: TextStyle(color: soft, fontSize: 11, fontWeight: FontWeight.w800))),
              ]),
            ),
          ]),
        );
    Widget tiles(List<(String, String, String)> l) => GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 9, crossAxisSpacing: 7, childAspectRatio: 1.95, children: [for (var i = 0; i < l.length; i++) tile(i, l[i].$1, l[i].$2, l[i].$3)]);
    Widget btn(String t, String pic, Color a, Color b, Widget Function() to) => Expanded(
          child: Btn3(
            a: a, b: b, edge: room ? Color.lerp(a, Colors.white, .5)! : Colors.white, r: 18, deep: 5, pad: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            onTap: () => _go(to()),
            child: SizedBox(height: 30, child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [pic.startsWith('b_') ? Image.asset('assets/ludo/$pic.webp', width: 28, height: 28) : pic3d(pic, 28), const SizedBox(width: 6), GT.white(t, size: 18, edge: Color.lerp(b, Colors.black, .55)!)]))),
          ),
        );
    Widget money(Widget i, String n) => Expanded(
          child: Container(
            height: 38,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: room ? const Color(0xAA050A2A) : Colors.white, border: Border.all(color: room ? const Color(0xFFFFC23C) : const Color(0xFFDDD2FA), width: 1.8)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [i, const SizedBox(width: 7), Flexible(child: FittedBox(child: Text(n, style: TextStyle(fontFamily: kFont, color: ink, fontSize: 20))))]),
          ),
        );
    final wealth = levelOf(Me.sent), charm = levelOf(Me.received);
    return Scaffold(
      body: ThemeBg(
        room ? 'neon' : 'candy',
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
              child: Row(children: [
                Btn3(a: const Color(0xFF9C6BFF), b: const Color(0xFF4A1BB0), edge: Colors.white, r: 16, deep: 4, pad: const EdgeInsets.all(9), onTap: () => Navigator.maybePop(context), child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 24)),
                const Expanded(child: Center(child: GT('Profile', size: 34))),
                const SizedBox(width: 44),
              ]),
            ),
            Pick3(const [('ludo', 'Ludo'), ('room', 'Voice room')], room ? 'room' : 'ludo', (v) => setState(() => room = v == 'room')),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 30), children: [
                box(Column(children: [
                  SizedBox(height: LM.worn('crown').isEmpty ? 18 : 74),
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: room ? const [Color(0xFFFF3AD0), Color(0xFF35D6FF), Color(0xFF9A5CFF)] : const [Color(0xFFFFD23C), Color(0xFFFFA8D4), Color(0xFFFFD23C)]), boxShadow: [BoxShadow(color: room ? const Color(0xCC7A3AFF) : const Color(0x88FFB3D4), blurRadius: 18)]),
                    child: Face(Me.name, Me.thumb, size: 104, crown: LM.worn('crown'), ring: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(child: GT(Me.name, size: 30)),
                  const SizedBox(height: 4),
                  Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3), decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: room ? const Color(0x66000000) : Colors.white), child: Text('ID ${Me.shownId}', style: TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 16))),
                  const SizedBox(height: 8),
                  if (LM.worn('crown').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: CrownBadge(LM.worn('crown'), h: 32)),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [if (Me.vipNow > 0) Transform.scale(scale: 1.35, child: vipBadge(Me.vipNow)), if (Me.svipNow > 0) ...[const SizedBox(width: 34), Transform.scale(scale: 1.35, child: svipBadge(Me.svipNow))]]),
                  const SizedBox(height: 14),
                  if (!room)
                    Row(children: [
                      LevelStar(LM.level, size: 48),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(LM.title, style: TextStyle(fontFamily: kFont, color: ink, fontSize: 18)),
                          const SizedBox(height: 4),
                          Container(
                            height: 17,
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFF3A3580), border: Border.all(color: Colors.white, width: 2)),
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(widthFactor: LM.levelPart.clamp(.05, 1.0), child: Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFA8F56B), Color(0xFF2EAE3A)])))),
                          ),
                        ]),
                      ),
                    ]),
                  if (!room) const SizedBox(height: 12),
                  Row(children: [if (!room) money(coinIcon(27), short(LM.coins)), money(gemIcon(29), short(LM.diamonds)), if (room) money(pic3d('red_heart', 25), short(Me.diamonds))]),
                ])),
                const SizedBox(height: 16),
                box(
                  room
                      ? tiles([
                          ('w_9', 'Wealth level', '$wealth'), ('w_6', 'Charm level', '$charm'), ('w_1', 'VIP', '${Me.vipNow}'), //
                          ('w_4', 'Diamonds sent', short(Me.sent)), ('w_3', 'Charm got', short(Me.received)), ('w_5', 'SVIP', '${Me.svipNow}'),
                        ])
                      : tiles([
                          ('q_0', 'Games', '$g'), ('q_1', 'Wins', '$w'), ('w_2', 'Win rate', g == 0 ? '-' : '${w * 100 ~/ g}%'), //
                          ('q_3', '2 player wins', '${LM.stat('w2')}'), ('q_4', '4 player wins', '${LM.stat('w4')}'), ('q_5', 'Team wins', '${LM.stat('wt')}'), //
                          ('q_6', 'With friends', '${LM.stat('wp')}'), ('q_7', 'Tokens killed', '${LM.stat('kills')}'), ('q_8', 'Best row', '${LM.stat('best')}'), //
                          ('q_9', 'Biggest win', short(LM.stat('big'))), ('q_10', 'Week points', '${LM.weekPoints}'), ('q_11', 'Dice', '${kDice.where((d) => LM.has('dice', d.id)).length}/${kDice.length}'),
                        ]),
                  pad: const EdgeInsets.all(10),
                ),
                const SizedBox(height: 18),
                Row(children: [
                  btn('Edit', 'b_edit', const Color(0xFF7BE04B), const Color(0xFF2E9E1E), () => const EditProfilePage()),
                  const SizedBox(width: 9),
                  if (room) btn('Frames', 'wrapped_gift', const Color(0xFFFFC53D), const Color(0xFFF0591E), () => const StorePage()) else btn('Crowns', 'crown', const Color(0xFFFFC53D), const Color(0xFFF0591E), () => const StylePage(shelf: 'crown')),
                  const SizedBox(width: 9),
                  if (room) btn('My bag', 'b_style', const Color(0xFFB08CFF), const Color(0xFF5A22C4), () => const BagPage()) else btn('My style', 'b_style', const Color(0xFFB08CFF), const Color(0xFF5A22C4), () => const StylePage()),
                ]),
                const SizedBox(height: 14),
                Row(children: [btn(Me.isOwner ? 'Owner control' : 'More', 'b_owner', const Color(0xFF4CB4FF), const Color(0xFF1558C9), () => Scaffold(appBar: AppBar(title: const Text('Me')), body: const MeTab()))]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class SettingsBox extends StatefulWidget {
  const SettingsBox({super.key});
  @override
  State<SettingsBox> createState() => _SettingsBoxState();
}

class _SettingsBoxState extends State<SettingsBox> {
  Future<void> _out() async {
    final guest = Cloud.user?.isAnonymous ?? true;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => LudoDialog(
        title: 'Log out?',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(guest ? 'This is a guest ID. After logging out it is gone for ever: coins, diamonds and everything on it.' : 'Log in again any time with your Gmail.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Btn3(a: const Color(0xFFFF6B6B), b: const Color(0xFFC62828), onTap: () => Navigator.pop(c, true), child: const Center(child: GT.white('Log out', size: 17, edge: Color(0xFF5C0A0A))))),
            const SizedBox(width: 12),
            Expanded(child: Btn3(onTap: () => Navigator.pop(c), child: const Center(child: GT.white('Stay', size: 17, edge: Color(0xFF14480A))))),
          ]),
        ]),
      ),
    );
    if (yes != true || !mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    try {
      await Owner.setPass('');
      await Cloud.logoutFully().timeout(const Duration(seconds: 12));
    } catch (_) {
      await Me.reset();
    }
    nav.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (r) => false);
  }

  Widget _sw(String t, String k, IconData i) => SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        secondary: Icon(i, color: Colors.white),
        title: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        value: LM.opt(k),
        activeThumbColor: lGold,
        onChanged: (v) => setState(() => LM.setOpt(k, v)),
      );
  @override
  Widget build(BuildContext context) => LudoDialog(
        title: 'Settings',
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _sw('Sounds', 'sound', Icons.volume_up_rounded),
          _sw('Shake', 'vib', Icons.vibration_rounded),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Btn3(a: const Color(0xFF7B9BFF), b: const Color(0xFF2B3F9E), onTap: () => showDialog(context: context, builder: (_) => const HowTo('ludo', 'classic')), child: const Center(child: GT.white('Rules')))),
            const SizedBox(width: 10),
            Expanded(child: Btn3(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())), child: const Center(child: GT.white('Account', edge: Color(0xFF14480A))))),
          ]),
          const SizedBox(height: 14),
          Btn3(a: const Color(0xFFFF7A7A), b: const Color(0xFFC62828), pad: const EdgeInsets.symmetric(horizontal: 34, vertical: 10), onTap: _out, child: const GT.white('Log out', size: 18, edge: Color(0xFF5C0A0A))),
          const SizedBox(height: 12),
          const Text('For players 18+. Coins and diamonds have no money value and cannot be cashed out. Winning here does not mean winning at real-money games.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 11.5)),
        ]),
      );
}
