// Room Menu (like the big apps: Atmosphere + Manage with round shiny icons) and the
// half-screen emoji panel with tabs (glossy picture emojis that bounce on the mic).
import 'pack.dart' show PackPic;
import 'f3d_list.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import 'flavor.dart';
import 'svga.dart' show ZipAnim;
import 'ui.dart';
import 'noto_list.dart';
import 'lightloop.dart';

/// Picture emojis (assets/emo_<name>.png); "zip:" ones are moving stickers.
// removed (looked fake / wrong picture): think, clap, ok, thumb, rose
const kEmoFaces = ['smile', 'lol', 'love', 'cool', 'wow', 'cry', 'angry', 'shy', 'kiss', 'tongue', 'sad', 'shh'];
const kEmoMore = ['heart', 'brokenheart', 'pinkheart', 'hearthands', 'peace', 'party', 'fire', 'star'];
const kEmoStickers = ['zip:bear_cool'];

/// His moving glossy emojis (GIFs keyed out, 2026-12-19).
/// His 3D emojis (green-screen MP4s keyed out, 2026-12-20).
const kEmoHis = ['h_happy', 'h_laugh', 'h_wink', 'h_cool', 'h_shy', 'h_wow', 'h_cry', 'h_angry', 'h_sleepy', 'h_fireface',
    'h_heart', 'h_fingerheart', 'h_rose', 'h_teddy', 'h_rings', 'h_tea'];

const kEmoHisFaces = ['h_happy', 'h_laugh', 'h_wink', 'h_cool', 'h_shy', 'h_wow', 'h_cry', 'h_angry', 'h_sleepy', 'h_fireface'];

/// His 24 little 3D people (picture, assets/emo_b_<name>.webp) + 2 moving ones from his clips (23 Dec 2026).
const kEmoBuddyMove = ['h_hairaan', 'h_party'];
const kEmoBuddy = ['b_cheer', 'b_lolcry', 'b_hearteyes', 'b_thumbsup', 'b_angryhood', 'b_shock', 'b_sleepcap', 'b_sick', 'b_cold', 'b_hot',
    'b_dizzy', 'b_bashful', 'b_cool', 'b_thinking', 'b_sob', 'b_annoyed', 'b_scared', 'b_starry', 'b_partyhat', 'b_melt', 'b_pleading',
    'b_peace', 'b_pout', 'b_heartkiss'];

/// Moving emojis like the owner's video (28 Dec 2026): assets/emo_v_<name>.webp plays on the mic (2.1 s, twice),
/// assets/emo_vs_<name>.webp is its still picture for the panel. The kiss exists to the left and to the right.
const kEmoVideo = ['v_sawal', 'v_kissl', 'v_kissr', 'v_welcome', 'v_hansi', 'v_paisa', 'v_dhol', 'v_guitar', 'v_matha',
  'v_ronahaath', 'v_rona', 'v_gussa', 'v_neend', 'v_taali', 'v_dance', 'v_hairan', 'v_bye', 'v_cool', 'v_sharm', 'v_fkissl', 'v_fkissr'];

const kEmoGlow = ['g_heart', 'g_star', 'g_crown', 'g_mic', 'g_fire', 'g_lips', 'g_laugh', 'g_diamond', 'g_music'];

/// Emojis that have a moving version (assets/emo_<name>.webp, his MP4s keyed out).
const kEmoAnim = {'cool', 'party', 'heart', 'brokenheart', 'kiss', 'fire', ...kEmoGlow, ...kEmoHis, ...kEmoBuddyMove};

Widget emoPic(String e, double size) {
  // real smooth animated emojis (Google Noto, downloaded by the build): 'n:<code>'
  // 3D emojis (Microsoft Fluent, downloaded by the build): 'f:<name>'
  if (e.startsWith('f:')) {
    return Image.asset('assets/f3d/${e.substring(2)}.png', width: size * 1.1, height: size * 1.1, gaplessPlayback: true,
        filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));
  }
  if (e.startsWith('n:')) {
    return PackPic('assets/noto/${e.substring(2)}.webp', width: size * 1.15, height: size * 1.15);
  }
  // in the panel they stand still, on the mic EmoImgPop plays them
  if (e.startsWith('v_')) return _emoStill(e, size * 1.2);
  if (kEmoAnim.contains(e) || e.startsWith('b_')) {
    return Image.asset('assets/emo_$e.webp', width: size * 1.1, height: size * 1.1, gaplessPlayback: true,
        errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));
  }
  if (e.startsWith('zip:')) return ZipAnim('assets/emo_${e.substring(4)}.zip', size: size * 1.25, fps: 10);
  return Image.asset('assets/emo_$e.png', width: size, height: size,
      errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));
}

Widget _emoStill(String e, double size) => Image.asset('assets/emo_vs_${e.substring(2)}.webp', width: size, height: size, gaplessPlayback: true,
    filterQuality: FilterQuality.medium, errorBuilder: (_, __, ___) => SizedBox(width: size, height: size));

/// One of kEmoVideo over a mic: covers the person's picture, moves from its first frame on, and takes no more room than [size].
class EmoVideoPop extends StatefulWidget {
  final String id;
  final double size;
  const EmoVideoPop(this.id, {super.key, required this.size});
  @override
  State<EmoVideoPop> createState() => _EmoVideoPopState();
}

class _EmoVideoPopState extends State<EmoVideoPop> {
  ImageConfiguration _conf = ImageConfiguration.empty;
  String get _path => 'assets/emo_${widget.id}.webp';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _conf = createLocalImageConfiguration(context);
  }

  @override
  void dispose() {
    // out of the picture memory: the next time it starts at its first frame again, not in the middle
    AssetImage(_path).evict(configuration: _conf).catchError((_) => false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size * 1.53; // the ball itself is two thirds of the picture (hearts, sticks and notes fly around it)
    return IgnorePointer(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: OverflowBox(
          minWidth: s, maxWidth: s, minHeight: s, maxHeight: s,
          child: PackPic(_path, width: s, height: s, none: _emoStill(widget.id, s)),
        ),
      ),
    );
  }
}

/// Bouncing picture emoji over a mic seat.
class EmoImgPop extends StatefulWidget {
  final String id;
  final double size;
  const EmoImgPop(this.id, {super.key, this.size = 40});
  @override
  State<EmoImgPop> createState() => _EmoImgPopState();
}

class _EmoImgPopState extends State<EmoImgPop> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat();
  final int _born = DateTime.now().millisecondsSinceEpoch;
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          // moving emojis play by themselves: they pop in once (small -> big -> settle) with a soft glow, no wobble
          if (widget.id.startsWith('n:') || kEmoAnim.contains(widget.id)) {
            final t = (DateTime.now().millisecondsSinceEpoch - _born) / 450.0;
            final k = t >= 1 ? 1.0 : Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
            return Transform.scale(
              scale: 0.3 + 0.75 * k,
              child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x66FFE08A), blurRadius: 18 * k)]),
                child: emoPic(widget.id, widget.size * 1.15),
              ),
            );
          }
          // 3D emojis: pop in, then float gently up and down with a soft breathing glow (no shaking)
          if (widget.id.startsWith('f:') || widget.id.startsWith('b_')) {
            final t = (DateTime.now().millisecondsSinceEpoch - _born) / 450.0;
            final k = t >= 1 ? 1.0 : Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
            final w = sin(a.value * pi * 2);
            return Transform.translate(
              offset: Offset(0, -w * widget.size * 0.08 - (1 - k) * widget.size * 0.4),
              child: Transform.scale(
                scale: (0.3 + 0.75 * k) * (1 + w * 0.04),
                child: DecoratedBox(
                  decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: const Color(0x55FF8AC6), blurRadius: (14 + 6 * w.abs()) * k)]),
                  child: emoPic(widget.id, widget.size * 1.15),
                ),
              ),
            );
          }
          final b = sin(a.value * pi * 2).abs();
          return Transform.translate(
            offset: Offset(0, -b * widget.size * 0.22),
            child: Transform.scale(scale: 0.92 + b * 0.22, child: emoPic(widget.id, widget.size)),
          );
        },
      );
}

bool _isLove(String f) => RegExp(r'heart|kiss|love|rose|cupid|bouquet|tulip|cherry|letter|ring').hasMatch(f);
List<String> get _f3dFaces => [for (final f in kF3d) if (!_isLove(f) && (f.contains('face') || f.contains('cat'))) f];

/// Half-screen emoji panel with tabs.
/// remembered while the app is open: my emojis go over all the mics
bool _emoAllMics = false;

void openEmojiPanel(BuildContext context, void Function(String id, bool all) pick) {
  // Mehfil: its own panel (different order, names, colours and a 4-wide grid of bigger emojis)
  final tabs = kVibe
      ? {'3D': [...kEmoHis, for (final f in kF3d) 'f:$f'], 'New': [...kEmoBuddyMove, ...kEmoBuddy], 'Love': kEmoMore, 'Faces': kEmoFaces, 'Fun': kEmoStickers}
      // Second (owner 20 Dec): the old Moving / Emoji / Love / Stickers tabs are gone - only real 3D emojis,
      // split into 3D (his 16), 3D Faces, 3D Love and 3D More, (the Live tab was removed 23 Dec)
      // his order: Faces, New, Fun (was Love), 3D
      : {
          // his 3D face emojis first (first row), then the other 3D faces
          'Faces': [...kEmoHisFaces, for (final f in _f3dFaces) 'f:$f'],
          // his new ones, right after the first tab; the Live tab is gone (owner 23 Dec), old ones still show in chats
          'New': [...kEmoBuddyMove, ...kEmoBuddy],
          // the love emojis are gone (owner 28 Dec), his moving ones stand in their place; love ones already sent still show
          'Fun': kEmoVideo,
          '3D': [for (final e in kEmoHis) if (!kEmoHisFaces.contains(e)) e],
          // the More tab is gone (owner 23 Dec); emojis already sent from it still show in chats
        };
  var tab = tabs.keys.first;
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: kVibe ? const Color(0xF20B241C) : const Color(0xF0161226),
    shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        side: kVibe ? const BorderSide(color: Color(0x88E9C58E)) : BorderSide.none),
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SizedBox(
        height: MediaQuery.of(c).size.height * 0.42,
        child: Column(children: [
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (final t in tabs.keys)
              GestureDetector(
                onTap: () => set(() => tab = t),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: tab == t ? (kVibe ? const Color(0xFFA3E9D6) : const Color(0xFFFFD45E)) : Colors.white10,
                  ),
                  child: Text(t,
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 13, color: tab == t ? Colors.black : Colors.white70)),
                ),
              ),
          ]),
          // owner 25 Dec: my mic only, or over all the mics
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => set(() => _emoAllMics = !_emoAllMics),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: _emoAllMics ? (kVibe ? const Color(0xFFA3E9D6) : const Color(0xFFFFD45E)) : Colors.white10,
                  border: Border.all(color: _emoAllMics ? Colors.white70 : Colors.white24),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_emoAllMics ? Icons.check_circle_rounded : Icons.groups_rounded, size: 16, color: _emoAllMics ? Colors.black : Colors.white70),
                  const SizedBox(width: 5),
                  Text('All mic', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: _emoAllMics ? Colors.black : Colors.white70)),
                ]),
              ),
            ),
          ),
          Expanded(
            child: GridView.count(
              crossAxisCount: kVibe ? 4 : 5,
              padding: const EdgeInsets.all(14),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (final e in tabs[tab]!)
                  GestureDetector(
                    // the panel stays open: send emoji after emoji; tap anywhere else on the screen to close it
                    onTap: () => pick(e.startsWith('zip:') ? e : 'img:$e', _emoAllMics),
                    child: Center(child: emoPic(e, kVibe ? 54 : 46)),
                  ),
              ],
            ),
          ),
        ]),
      ),
    ),
  );
}

class MenuItem {
  final String title;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;
  final bool dot;
  final String pic; // moving icon (assets/menu_<pic>.webp); empty = drawn icon
  final String state; // 'ON' / 'OFF' shown on the button (empty = none)
  const MenuItem(this.title, this.icon, this.colors, this.onTap, {this.dot = false, this.pic = '', this.state = ''});
}

/// Owner's 3D menu art (21 Dec), by the button's title; no picture = the same blue 3D look drawn from the icon.
const _menu3d = {
  'Lucky Box': 'gift', 'PK': 'bolt', 'Room Theme': 'palette', 'Treasure Rocket': 'rocket', 'On-mic list': 'onmic',
  'Sound': 'sound', 'Mute all mics': 'mutemic', 'Sound and Animation': 'anim', 'Chat freeze': 'freeze', 'Clear chat': 'broom',
  'Share room': 'share', 'Invite': 'invite', 'Edit room': 'edit', 'Administrator': 'admin', 'Seats': 'seat',
  'Seat style': 'sofa', 'Room': 'lock',
};

/// An icon as a shiny blue 3D piece: dark edge below, light-to-royal blue body, a light on top, soft glow.
class Icon3d extends StatelessWidget {
  final IconData icon;
  final double size;
  const Icon3d(this.icon, {super.key, this.size = 52});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          for (final dy in const [3.0, 2.0, 1.0])
            Transform.translate(offset: Offset(0, dy), child: Icon(icon, size: size * 0.9, color: const Color(0xFF0B2F8F))),
          Icon(icon, size: size * 0.9, color: const Color(0xFF2F7BFF), shadows: const [Shadow(color: Color(0x883F7BFF), blurRadius: 12)]),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFBDEBFF), Color(0xFF4DB4FF), Color(0xFF2468F2), Color(0xFF3A3FD6)],
              stops: [0, 0.3, 0.7, 1],
            ).createShader(r),
            child: Icon(icon, size: size * 0.9, color: Colors.white),
          ),
        ]),
      );
}

/// The room Menu: two sections of round, shiny icons.
void showRoomMenu(BuildContext context, List<MenuItem> atmosphere, List<MenuItem> manage, {List<MenuItem> owner = const []}) {
  Widget section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 6),
        child: Row(children: [
          const Expanded(child: Divider(color: Colors.white24, indent: 20, endIndent: 10)),
          Text(t, style: const TextStyle(color: Color(0xFFFFC65C), fontWeight: FontWeight.w800, fontSize: 14)),
          const Expanded(child: Divider(color: Colors.white24, indent: 10, endIndent: 20)),
        ]),
      );
  // clean line icons (like the Me page: Wallet / Badges / Store / VIP), each section on a see-through card
  final iconCol = kVibe ? const Color(0xFFF3D9A4) : const Color(0xFF9CC2FF);
  Widget grid(BuildContext c, List<MenuItem> items) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(kVibe ? 26 : 20),
          border: Border.all(color: kVibe ? iconCol.withValues(alpha: 0.35) : const Color(0xFF6F8BFF).withValues(alpha: 0.75), width: 1.4),
          boxShadow: kVibe ? null : const [BoxShadow(color: Color(0x334A5BFF), blurRadius: 16)],
        ),
        child: GridView.count(
          crossAxisCount: 3, // big buttons, 3 in a row (like the owner's picture)
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: kVibe ? 1.1 : 0.98,
          children: [
            for (final m in items)
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  Navigator.pop(c);
                  m.onTap();
                },
                child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                  Stack(clipBehavior: Clip.none, children: [
                    // his 3D game boards stay as small pictures; everything else a clean line icon
                    if (m.pic.startsWith('game_'))
                      SizedBox(width: kVibe ? 40 : 54, height: kVibe ? 40 : 54, child: Image.asset('assets/${m.pic}.webp', gaplessPlayback: true))
                    else if (!kVibe && _menu3d[m.title.split(':').first] != null)
                      Image.asset('assets/m3_${_menu3d[m.title.split(':').first]}.webp', width: 54, height: 54, filterQuality: FilterQuality.high, gaplessPlayback: true)
                    else if (!kVibe)
                      Icon3d(m.icon)
                    else
                      Icon(m.icon, color: iconCol, size: kVibe ? 34 : 32),
                    if (m.dot)
                      const Positioned(right: -2, top: -2, child: CircleAvatar(radius: 5, backgroundColor: Color(0xFFFF3D7F))),
                    if (m.state.isNotEmpty)
                      Positioned(
                        right: kVibe ? -14 : -8,
                        bottom: kVibe ? -4 : 0,
                        child: Container(
                          padding: kVibe ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1) : const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: m.state == 'ON' ? const Color(0xFF1DB954) : const Color(0xFFE04848),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(m.state, style: const TextStyle(fontSize: kVibe ? 8 : 10, fontWeight: FontWeight.w900, color: Colors.white)),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  Text(m.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(fontSize: kVibe ? 12.5 : 14, height: 1.15, color: Colors.white, fontWeight: kVibe ? FontWeight.w500 : FontWeight.w800)),
                ]),
              ),
          ],
        ),
      );
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: kVibe ? const Color(0xD9082A20) : const Color(0xD914213D), // see-through: Mehfil wine, Second navy
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(
              padding: EdgeInsets.only(left: 12),
              child: Text('Menu', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
            section(kVibe ? 'Fun & Games' : 'Atmosphere'),
            grid(c, atmosphere),
            section(kVibe ? 'Room Controls' : 'Manage'),
            grid(c, manage),
            // app owner only: everything he can do while sitting in a room, as one list (nobody else sees it)
            if (owner.isNotEmpty) ...[
              section('Owner - only you'),
              for (final m in owner)
                if (m.title.startsWith('## '))
                  // a section heading inside the owner list (like a real settings page)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Text(m.title.substring(3).toUpperCase(),
                        style: const TextStyle(color: Color(0xFFFFC93C), fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 1)),
                  )
                else
                ListTile(
                  dense: true,
                  leading: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: m.colors)),
                    child: Icon(m.icon, color: Colors.white, size: 18),
                  ),
                  title: Text(m.state.isEmpty ? m.title : m.title.replaceAll(RegExp(r':\s*(ON|OFF)$'), ''),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  // on / off things: two separate buttons, ON and OFF (the lit one is how it is now)
                  trailing: m.state.isEmpty
                      ? const Icon(Icons.chevron_right_rounded, color: Colors.white54)
                      : Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final st in const ['ON', 'OFF'])
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () {
                                  Navigator.pop(c);
                                  if (m.state != st) m.onTap();
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    color: m.state == st ? (st == 'ON' ? const Color(0xFF1DB954) : const Color(0xFFE04848)) : Colors.white10,
                                    border: Border.all(color: st == 'ON' ? const Color(0xFF1DB954) : const Color(0xFFE04848)),
                                  ),
                                  child: Text(st, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                                ),
                              ),
                            ),
                        ]),
                  onTap: m.state.isNotEmpty
                      ? null
                      : () {
                          Navigator.pop(c);
                          m.onTap();
                        },
                ),
            ],
          ]),
        ),
      ),
    ),
  );
}

/// A simple list sheet (on-mic list, admins, blacklist...).
void showListSheet(BuildContext context, String title, List<Widget> rows) {
  showModalBottomSheet(
    context: context,
    backgroundColor: kCard,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        ),
        if (rows.isEmpty)
          const Padding(padding: EdgeInsets.all(20), child: Text('Nobody here yet', style: TextStyle(color: kSub))),
        Flexible(child: ListView(shrinkWrap: true, children: rows)),
      ]),
    ),
  );
}


/// Menu icon that breathes and has a light sweeping over it (not a flat picture).
class _LiveIcon extends StatefulWidget {
  final Widget child;
  const _LiveIcon({required this.child});
  @override
  State<_LiveIcon> createState() => _LiveIconState();
}

class _LiveIconState extends State<_LiveIcon> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      LightLoop(vsync: this, duration: Duration(milliseconds: 1800 + Random().nextInt(900)))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value;
          return Transform.scale(
            scale: 1 + 0.06 * sin(v * pi * 2),
            child: ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(-1.5 + v * 3, -1),
                end: Alignment(-0.5 + v * 3, 1),
                colors: const [Colors.transparent, Color(0x88FFFFFF), Colors.transparent],
                stops: const [0.35, 0.5, 0.65],
              ).createShader(r),
              child: child,
            ),
          );
        },
        child: widget.child,
      );
}


/// Drawn menu icons made to look like the moving 3D ones: glossy ball with a gold rim, a light that
/// sweeps over it, a ring of sparkles turning around it, and the icon itself gently bouncing.
class _Glossy3D extends StatefulWidget {
  final IconData icon;
  final List<Color> colors;
  const _Glossy3D({required this.icon, required this.colors});
  @override
  State<_Glossy3D> createState() => _Glossy3DState();
}

class _Glossy3DState extends State<_Glossy3D> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      LightLoop(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return SizedBox(
      width: 60,
      height: 60,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final t = a.value * 2 * pi;
          return Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            // glow breathing behind
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(color: c.first.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: 1),
              ]),
            ),
            // the glossy ball (3D: light from top-left, dark bottom-right, gold rim)
            Transform.scale(
              scale: 1 + 0.04 * sin(t),
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.35, -0.45),
                    radius: 0.95,
                    colors: [Color.lerp(c.first, Colors.white, 0.45)!, c.first, c.last, Color.lerp(c.last, Colors.black, 0.45)!],
                    stops: const [0.0, 0.35, 0.75, 1.0],
                  ),
                  border: Border.all(color: const Color(0xFFFFD36A), width: 2.2),
                ),
                child: ClipOval(
                  child: Stack(alignment: Alignment.center, children: [
                    // shiny top highlight
                    Positioned(
                      top: 3,
                      child: Container(
                        width: 34,
                        height: 16,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                              colors: [Color(0x99FFFFFF), Color(0x00FFFFFF)]),
                        ),
                      ),
                    ),
                    // (no moving light sweep: the colour stays the same all the time)
                    // the icon: small bounce + tilt, with a shadow so it looks raised
                    Transform.translate(
                      offset: Offset(0, -2 * sin(t * 2).abs()),
                      child: Transform.rotate(
                        angle: 0.12 * sin(t),
                        child: Icon(widget.icon, color: Colors.white, size: 26,
                            shadows: const [Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(1, 2))]),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            // sparkles turning around the ball
            for (var k = 0; k < 3; k++)
              Transform.translate(
                offset: Offset(cos(t + k * 2.1) * 29, sin(t + k * 2.1) * 29),
                child: Icon(Icons.auto_awesome, size: 8 + 3 * sin(t * 2 + k).abs(), color: const Color(0xFFFFE9A8)),
              ),
          ]);
        },
      ),
    );
  }
}
