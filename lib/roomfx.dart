// Sound and animation switches of a room (owner 1 Jan 2027): each person for the own phone, and the people who run the room
// for everybody in it. A thing plays only when both say yes. Everything is on until somebody switches it off.
import 'package:flutter/material.dart';

import 'flavor.dart';
import 'me.dart' show toast;
import 'state.dart';
import 'ui.dart';

/// one switch; [me] / [room] = on which page it stands
class FxSwitch {
  final String id, title;
  final IconData icon;
  final bool me, room;
  const FxSwitch(this.id, this.title, this.icon, {this.me = true, this.room = true});
}

const kFxSound = [FxSwitch('giftSound', 'Gift sounds', Icons.music_note_rounded)];

/// first line = the main switch of the group
const kFxFloat = [
  FxSwitch('float', 'All banners', Icons.view_stream_rounded),
  FxSwitch('fGift', 'Gift banner', Icons.card_giftcard_rounded),
  FxSwitch('fWorld', 'Worldwide gift banner', Icons.public_rounded),
  FxSwitch('fLucky', 'Lucky Gift win', Icons.auto_awesome_rounded),
  FxSwitch('fGame', 'Game win banner', Icons.sports_esports_rounded),
  FxSwitch('fJoin', 'Entry strip', Icons.waving_hand_rounded),
];
const kFxAnim = [
  FxSwitch('anim', 'All animations', Icons.animation_rounded),
  FxSwitch('aMine', 'My gifts', Icons.redeem_rounded, room: false),
  FxSwitch('aOthers', "Other people's gifts", Icons.groups_rounded, room: false),
  FxSwitch('aGift', 'Gifts', Icons.redeem_rounded, me: false),
  FxSwitch('aWorld', 'Worldwide gifts from other rooms', Icons.public_rounded),
  FxSwitch('aCar', 'Cars and entries', Icons.directions_car_rounded),
  FxSwitch('aRocket', 'Treasure Rocket', Icons.rocket_launch_rounded),
  FxSwitch('aCp', 'CP love shows', Icons.favorite_rounded),
];

/// the room can stop the animations of gifts under one of these prices
const kFxMin = [200000, 100000, 20000];

class RoomFx {
  /// what the room I am in has switched (rooms/<id>.fx); empty outside a room
  static final room = ValueNotifier<Map<String, dynamic>>(const {});

  static void setRoom(Object? fx) {
    final m = fx is Map ? Map<String, dynamic>.from(fx) : const <String, dynamic>{};
    if (m.length == room.value.length && m.entries.every((e) => room.value[e.key] == e.value)) return;
    room.value = m;
  }

  static String _main(String id) => kFxFloat.any((s) => s.id == id) ? 'float' : (kFxAnim.any((s) => s.id == id) ? 'anim' : id);

  static bool mine(String id) => Me.opts['fx_$id'] != false;
  static bool rooms(String id) => room.value[id] != false;
  static bool roomOn(String id) => rooms(_main(id)) && rooms(id);

  /// does [id] play / show on this phone now?
  static bool on(String id) => mine(_main(id)) && mine(id) && roomOn(id);

  static int get min => room.value['min'] is num ? (room.value['min'] as num).toInt() : 0;

  /// the animation of a gift of this [price], sent by me or by somebody else
  static bool gift(int price, {required bool byMe}) => on(byMe ? 'aMine' : 'aOthers') && rooms('aGift') && price >= min;
}

/// The panel. [hear] / [setHear]: the room's whole sound on this phone. [save] writes one thing for the whole room and answers
/// whether it was saved; null = this person does not run the room, so that page is not there.
Future<void> showRoomFx(BuildContext context, {required bool Function() hear, required VoidCallback setHear, required VoidCallback changed, Future<bool> Function(String id, Object v)? save}) =>
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RoomFxPanel(hear: hear, setHear: setHear, changed: changed, save: save),
    );

class RoomFxPanel extends StatefulWidget {
  final bool Function() hear;
  final VoidCallback setHear, changed;
  final Future<bool> Function(String id, Object v)? save;
  const RoomFxPanel({super.key, required this.hear, required this.setHear, required this.changed, this.save});
  @override
  State<RoomFxPanel> createState() => _RoomFxPanelState();
}

class _RoomFxPanelState extends State<RoomFxPanel> {
  bool _all = false; // false = only for me, true = for the whole room
  final _wait = <String, Object>{}; // tapped, the room has not answered yet

  bool get _run => widget.save != null;

  Future<void> _put(String id, Object v) async {
    setState(() => _wait[id] = v);
    final ok = await widget.save!(id, v);
    if (!mounted) return;
    setState(() => _wait.remove(id));
    if (!ok) toast(context, 'Not saved - check the internet and try again');
  }

  bool _val(String id) => _all ? (_wait[id] ?? RoomFx.rooms(id)) == true : RoomFx.mine(id);

  void _flip(String id) {
    if (_all) {
      _put(id, !_val(id));
      return;
    }
    setState(() => Me.opts['fx_$id'] = !RoomFx.mine(id));
    Me.save();
    widget.changed();
  }

  Widget _row(String title, IconData icon, bool v, VoidCallback? tap, {String note = '', bool main = false, Key? key}) => InkWell(
        key: key,
        onTap: tap,
        child: Opacity(
          opacity: tap == null ? .42 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: main ? goldGrad : null,
                  color: main ? null : kGold.withValues(alpha: .13),
                ),
                child: Icon(icon, size: 19, color: main ? const Color(0xFF2A1A00) : kGold),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(color: kText, fontSize: 15, fontWeight: main ? FontWeight.w900 : FontWeight.w700)),
                  if (note.isNotEmpty) Text(note, style: const TextStyle(color: kSub, fontSize: 11.5)),
                ]),
              ),
              const SizedBox(width: 8),
              FxToggle(v),
            ]),
          ),
        ),
      );

  Widget _card(String head, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 7),
          child: Text(head, style: const TextStyle(color: kGold, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: .4)),
        ),
        Material(
          color: Colors.white.withValues(alpha: .055),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: kGold.withValues(alpha: .22))),
          clipBehavior: Clip.antiAlias,
          child: Column(children: [
            for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: 1, thickness: 1, indent: 60, color: Color(0x14FFFFFF)), r],
          ]),
        ),
      ]);

  List<Widget> _group(List<FxSwitch> l) {
    final main = l.first.id, open = _val(main);
    return [
      for (final s in l)
        if (_all ? s.room : s.me)
          () {
            // the room has it off: my own switch cannot bring it back
            final off = !_all && !(RoomFx.roomOn(s.id) && (s.id != 'aMine' && s.id != 'aOthers' || RoomFx.rooms('aGift')));
            return _row(s.title, s.icon, _val(s.id) && (s.id == main || open) && !off, off || (s.id != main && !open) ? null : () => _flip(s.id),
                main: s.id == main, note: off ? 'Off for the whole room' : '', key: ValueKey(s.id));
          }(),
      if (_all && main == 'anim')
        for (final n in kFxMin)
          () {
            final cur = (_wait['min'] as int?) ?? RoomFx.min, can = open && _val('aGift');
            return _row('No animation for gifts under ${n ~/ 1000},000 $kCoinName', Icons.filter_alt_rounded, can && cur == n,
                can ? () => _put('min', cur == n ? 0 : n) : null, key: ValueKey('min$n'));
          }(),
    ];
  }

  Widget _tab(String t, IconData i, bool all) {
    final on = _all == all;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _all = all),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 40,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: on ? goldGrad : null),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, size: 17, color: on ? const Color(0xFF2A1A00) : kSub),
            const SizedBox(width: 6),
            Flexible(child: Text(t, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: on ? const Color(0xFF2A1A00) : kSub))),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: RoomFx.room,
        builder: (_, __, ___) => Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .8),
          decoration: BoxDecoration(
            color: kVibe ? const Color(0xF2082A20) : const Color(0xF2120F22),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: kGold.withValues(alpha: .7), width: 1.4)),
          ),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 9),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 11),
              const GoldText('Sound and Animation', size: 19),
              const SizedBox(height: 12),
              if (_run)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(23), border: Border.all(color: kGold.withValues(alpha: .3))),
                  child: Row(children: [_tab('Only for me', Icons.person_rounded, false), _tab('Whole room', Icons.groups_rounded, true)]),
                ),
              Flexible(
                child: ListView(
                  key: ValueKey(_all),
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
                  children: [
                    _card('SOUND', [
                      if (!_all)
                        _row('Room sound', Icons.volume_up_rounded, widget.hear(), () {
                          widget.setHear();
                          setState(() {});
                        }, main: true, note: 'Voices, music and gifts of this room', key: const ValueKey('hear')),
                      for (final s in kFxSound)
                        () {
                          final off = !_all && (!RoomFx.rooms(s.id) || !widget.hear());
                          return _row(s.title, s.icon, _val(s.id) && !off, off ? null : () => _flip(s.id),
                              note: !_all && !RoomFx.rooms(s.id) ? 'Off for the whole room' : '', key: ValueKey(s.id));
                        }(),
                    ]),
                    _card('BANNERS', _group(kFxFloat)),
                    _card('ANIMATIONS', _group(kFxAnim)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );
}

/// ON / OFF switch in the app's gold
class FxToggle extends StatelessWidget {
  final bool on;
  const FxToggle(this.on, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 58,
          height: 28,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: on ? goldGrad : const LinearGradient(colors: [Color(0xFF34303F), Color(0xFF26232F)]),
          ),
          child: Stack(alignment: Alignment.center, children: [
            Align(
              alignment: on ? const Alignment(-.75, 0) : const Alignment(.75, 0),
              child: Text(on ? 'ON' : 'OFF', textScaler: TextScaler.noScaling, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: on ? const Color(0xFF2A1A00) : Colors.white60)),
            ),
            AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              alignment: on ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(width: 22, height: 22, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? Colors.white : Colors.white54, boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3)])),
            ),
          ]),
        ),
      );
}
