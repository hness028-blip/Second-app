// Room + profile extras: shiny role badges, big badge preview, glass mic seats,
// level entry/exit slides, and the minimized-room bubble.
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'cloud.dart';
import 'chatrule.dart';

import 'package:flutter/material.dart';

import 'fx.dart' show GleamPic, Shine, plateWithName;
import 'state.dart';
import 'rtc.dart';
import 'svga.dart';
import 'flavor.dart';
import 'ui.dart';
import 'lightloop.dart';

// ------------------------------------------------------------------ shiny role badges
/// Order on a profile: Owner tags first, then the staff roles.
const kRoleOrder = [
  'OWNER', 'CEO', 'Co-Owner', 'Official', 'Super Admin', 'Super Manager', 'Manager', 'Admin', 'Supervisor', 'Moderator', 'CS',
  'Super Reseller', 'Reseller', 'VIP Reseller', 'Sub Reseller', 'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Super Host', 'Host',
];

const kRoleLook = <String, List<Object>>{
  'OWNER': [Color(0xFFFF5A5A), Color(0xFF8B0000), Icons.workspace_premium_rounded],
  'CEO': [Color(0xFFFFE08A), Color(0xFFB8860B), Icons.diamond_rounded],
  'Official': [Color(0xFF6FB8FF), Color(0xFF0D47A1), Icons.verified_rounded],
  'Super Admin': [Color(0xFFFFD54F), Color(0xFF8D5A00), Icons.security_rounded],
  'Manager': [Color(0xFFB794FF), Color(0xFF4A148C), Icons.manage_accounts_rounded],
  'Admin': [Color(0xFFFF7FAF), Color(0xFF880E4F), Icons.shield_rounded],
  'CS': [Color(0xFF6FF0C8), Color(0xFF00695C), Icons.support_agent_rounded],
  'Reseller': [Color(0xFFFFB066), Color(0xFFB34700), Icons.storefront_rounded],
  'Super BD': [Color(0xFFFFC46B), Color(0xFF8A3B00), Icons.workspace_premium_rounded],
  'BD': [Color(0xFFE0A070), Color(0xFF6D3A12), Icons.handshake_rounded],
  'Agency': [Color(0xFF80DEEA), Color(0xFF006064), Icons.apartment_rounded],
  'Agent': [Color(0xFFFF8AC2), Color(0xFF7B1648), Icons.badge_rounded],
  'Supervisor': [Color(0xFFA5B4FF), Color(0xFF283593), Icons.visibility_rounded],
  'Host': [Color(0xFFFF8FB1), Color(0xFFC2185B), Icons.mic_rounded],
  // every power its own colour (owner 21 Dec: these had none and all came out black)
  'Co-Owner': [Color(0xFFFF9E57), Color(0xFFC62800), Icons.handshake_rounded],
  'Super Manager': [Color(0xFFE59BFF), Color(0xFF7B00C8), Icons.manage_accounts_rounded],
  'Moderator': [Color(0xFF8DF07A), Color(0xFF1B7F1F), Icons.gavel_rounded],
  'Super Reseller': [Color(0xFFFFE45C), Color(0xFFE06A00), Icons.store_rounded],
  'VIP Reseller': [Color(0xFF7FE9FF), Color(0xFF0068C9), Icons.diamond_rounded],
  'Sub Reseller': [Color(0xFFC9E265), Color(0xFF5F7A00), Icons.shopping_bag_rounded],
  'Super Agency': [Color(0xFF66F2DC), Color(0xFF00867A), Icons.domain_rounded],
  'Super Host': [Color(0xFFFF7A7A), Color(0xFFD0004F), Icons.mic_external_on_rounded],
};

List<String> sortRoles(List<String> roles) {
  final out = [...roles];
  int at(String r) {
    final i = kRoleOrder.indexOf(r);
    return i < 0 ? 99 : i;
  }

  out.sort((a, b) => at(a).compareTo(at(b)));
  return out;
}

/// Small, glossy role badge with a moving shine (not a flat label).
/// owner's moving role badges (green removed)
const kRolePic = {
  'OWNER': 'owner', 'CEO': 'ceo', 'Manager': 'manager', 'Reseller': 'reseller',
  'Super BD': 'superbd', 'BD': 'bd', 'Agent': 'agent', 'Host': 'host',
};

/// the other posts: 3D badges of our own (31 Dec, tools/rolebadges), each its own colour and sign; picture + width for a height of 1
const kRole3d = <String, (String, double)>{
  'Admin': ('admin', 2.267),
  'Agency': ('agency', 2.425),
  'Co-Owner': ('coowner', 2.808),
  'CS': ('cs', 1.658),
  'Moderator': ('moderator', 2.842),
  'Official': ('official', 2.342),
  'Sub Reseller': ('subreseller', 3.092),
  'Super Admin': ('superadmin', 3.183),
  'Super Agency': ('superagency', 3.35),
  'Super Host': ('superhost', 2.875),
  'Super Manager': ('supermanager', 3.55),
  'Super Reseller': ('superreseller', 3.4),
  'Supervisor': ('supervisor', 2.9),
  'VIP Reseller': ('vipreseller', 3.017),
};

/// badge size follows the position: Owner biggest, then CEO, then the rest a little smaller each
double roleScale(String r) {
  final x = r.toLowerCase();
  if (x == 'owner') return 1.0;
  if (x == 'ceo') return 0.92;
  if (x.contains('super admin')) return 0.88;
  if (x.contains('manager')) return 0.85;
  if (x == 'admin') return 0.82;
  if (x.contains('official')) return 0.78;
  return 0.75;
}

Widget shinyRoleBadge(String r, {double h = 22}) {
  h = h * roleScale(r);
  // Mehfil keeps its own role badges (drawn glossy pills in its colours), not Second's moving pictures
  final rp = kVibe ? null : kRolePic[r];
  if (rp != null) {
    return SizedBox(
        height: h * 1.25,
        width: h * 1.25 * 2.5,
        child: Image.asset('assets/role_$rp.webp', fit: BoxFit.contain, gaplessPlayback: true));
  }
  final r3 = kVibe ? null : kRole3d[r];
  if (r3 != null) return Role3dBadge('assets/roleb_${r3.$1}.webp', width: h * 1.36 * r3.$2, height: h * 1.36);
  final look = kRoleLook[r] ?? const [Color(0xFF9E9E9E), Color(0xFF424242), Icons.star_rounded];
  final hi = look[0] as Color;
  final lo = look[1] as Color;
  final ic = look[2] as IconData;
  return Shine(
    child: Container(
      height: h,
      padding: EdgeInsets.fromLTRB(3, 0, h * 0.45, 0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(h / 2),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [hi, lo]),
        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1),
        boxShadow: [BoxShadow(color: lo.withValues(alpha: 0.6), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: h - 6,
          height: h - 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Colors.white, hi]),
          ),
          child: Icon(ic, size: h * 0.55, color: lo),
        ),
        const SizedBox(width: 4),
        Text(r,
            style: TextStyle(
                fontSize: h * 0.48,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                shadows: const [Shadow(color: Colors.black54, blurRadius: 2)])),
      ]),
    ),
  );
}

/// one 3D badge with the light running over it
class Role3dBadge extends StatefulWidget {
  final String asset;
  final double width, height;
  const Role3dBadge(this.asset, {super.key, required this.width, required this.height});
  @override
  State<Role3dBadge> createState() => _Role3dBadgeState();
}

class _Role3dBadgeState extends State<Role3dBadge> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.width,
        height: widget.height,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(widget.asset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true),
          GleamPic(widget.asset, a, strength: 0.5),
        ]),
      );
}

// ------------------------------------------------------------------ big preview of a moving badge
/// Tap any medal / crest / nameplate: it plays big in the middle of the screen.
void playBig(BuildContext context, String svga, {String title = ''}) {
  final w = MediaQuery.of(context).size.width * 0.8;
  showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (c) => GestureDetector(
      onTap: () => Navigator.pop(c),
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
                width: w,
                height: svga.startsWith('np_') ? w * 0.45 : w,
                // a nameplate is shown with my name inside it (never an empty middle)
                child: svga.startsWith('np_') ? plateWithName(svga, Me.name) : SvgaView(svga)),
            if (title.isNotEmpty)
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kGold)),
            const SizedBox(height: 8),
            const Text('Tap to close', style: TextStyle(color: kSub)),
          ]),
        ),
      ),
    ),
  );
}

Widget tapBig(BuildContext context, String svga, Widget child, {String title = ''}) =>
    GestureDetector(onTap: () => playBig(context, svga, title: title), child: child);

// ------------------------------------------------------------------ glass mic seat
/// Empty seat like the big apps: a see-through glass ball with a mic inside.
class GlassSeat extends StatelessWidget {
  final double size;
  final bool locked;
  const GlassSeat({super.key, this.size = 56, this.locked = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 0.9,
          colors: [Colors.white.withValues(alpha: 0.35), Colors.white.withValues(alpha: 0.08), Colors.black.withValues(alpha: 0.15)],
          stops: const [0, 0.6, 1],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.4),
        boxShadow: [BoxShadow(color: const Color(0xFF9FD8FF).withValues(alpha: 0.35), blurRadius: 10)],
      ),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: size * 0.12,
          left: size * 0.2,
          child: Container(
            width: size * 0.3,
            height: size * 0.14,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size),
              color: Colors.white.withValues(alpha: 0.55),
            ),
          ),
        ),
        Icon(locked ? Icons.lock_rounded : Icons.mic_rounded,
            size: size * 0.42, color: Colors.white.withValues(alpha: 0.9)),
      ]),
    );
  }
}

// ------------------------------------------------------------------ entry / exit slide
/// Slide shown when someone enters or leaves. Only from level 20; bigger and
/// shinier as the level goes up (20-39, 40-59, 60-79, 80+).
class LevelSlide extends StatefulWidget {
  final String name;
  final int level;
  final bool leaving;
  final VoidCallback onDone;
  const LevelSlide({super.key, required this.name, required this.level, this.leaving = false, required this.onDone});
  @override
  State<LevelSlide> createState() => _LevelSlideState();
}

class _LevelSlideState extends State<LevelSlide> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3400))..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lv = widget.level;
    final tier = lv >= 80 ? 3 : (lv >= 60 ? 2 : (lv >= 40 ? 1 : 0));
    const cols = [
      [Color(0xFF4FC3F7), Color(0xFF283593)],
      [Color(0xFFB388FF), Color(0xFF4A148C)],
      [Color(0xFFFF80AB), Color(0xFF880E4F)],
      [Color(0xFFFFE082), Color(0xFFB8860B)],
    ];
    final c = cols[tier];
    final h = 40.0 + tier * 7;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final v = a.value;
          final x = v < 0.18 ? (1 - Curves.easeOutCubic.transform(v / 0.18)) : (v > 0.86 ? -(v - 0.86) / 0.14 : 0.0);
          return FractionalTranslation(translation: Offset(x * 1.3, 0), child: child);
        },
        child: Align(
          alignment: Alignment.centerLeft,
          child: Shine(
            every: Duration(milliseconds: 1800 - tier * 300),
            child: Container(
              height: h,
              margin: const EdgeInsets.only(left: 8),
              padding: EdgeInsets.fromLTRB(4, 3, 18 + tier * 4.0, 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(h / 2),
                gradient: LinearGradient(colors: [c[0], c[1], c[1].withValues(alpha: 0.2)]),
                border: Border.all(color: Colors.white.withValues(alpha: 0.4 + tier * 0.15), width: 1 + tier * 0.5),
                boxShadow: [BoxShadow(color: c[0].withValues(alpha: 0.3 + tier * 0.15), blurRadius: 8.0 + tier * 6)],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Avatar(widget.name, size: h - 10, ring: tier >= 2),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(8)),
                  child: Text('Lv$lv',
                      style: TextStyle(fontSize: 11 + tier.toDouble(), fontWeight: FontWeight.w900, color: kGold)),
                ),
                const SizedBox(width: 6),
                Text(widget.name,
                    style: TextStyle(fontSize: 14 + tier.toDouble(), fontWeight: FontWeight.w900, color: Colors.white)),
                Text(widget.leaving ? '  left the room' : '  entered the room',
                    style: TextStyle(fontSize: 12 + tier.toDouble(), color: Colors.white70)),
                if (tier >= 1) ...[
                  const SizedBox(width: 4),
                  Icon(tier >= 3 ? Icons.auto_awesome_rounded : Icons.star_rounded, color: kGold, size: 16.0 + tier * 2),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ minimized room
final navKey = GlobalKey<NavigatorState>();

/// The room that is minimized (still connected), or null.
class MiniRoom {
  static final now = ValueNotifier<MiniInfo?>(null);
  /// What leaving the minimized room must do (free my seat, stop the voice).
  static VoidCallback? onClose;
  /// id of the minimized room (so entering ANOTHER room leaves it first)
  static String roomId = '';

  static void close() {
    now.value = null;
    final f = onClose;
    onClose = null;
    if (f != null) {
      f();
    } else {
      Rtc.leave();
    }
  }
}

class MiniInfo {
  final String title;
  final String owner;
  final Widget Function() open;
  MiniInfo(this.title, this.owner, this.open);
}

/// Floating round bubble over every page while a room is minimized.
class MiniBubble extends StatefulWidget {
  const MiniBubble({super.key});
  @override
  State<MiniBubble> createState() => _MiniBubbleState();
}

class _MiniBubbleState extends State<MiniBubble> with SingleTickerProviderStateMixin {
  late final AnimationController spin = LightLoop(vsync: this, duration: const Duration(seconds: 4))..repeat();
  double top = 420;

  @override
  void initState() {
    super.initState();
    Rtc.exitRequest.addListener(_gone);
  }

  void _gone() {
    if (MiniRoom.now.value != null) MiniRoom.close();
  }

  @override
  void dispose() {
    Rtc.exitRequest.removeListener(_gone);
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MiniInfo?>(
      valueListenable: MiniRoom.now,
      builder: (_, m, __) {
        if (m == null) return const SizedBox.shrink();
        return Positioned(
          right: 10,
          top: top,
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onVerticalDragUpdate: (d) => setState(() => top = max(60.0, top + d.delta.dy)),
              onTap: () {
                MiniRoom.now.value = null;
                navKey.currentState?.push(MaterialPageRoute(builder: (_) => m.open()));
              },
              child: Stack(clipBehavior: Clip.none, children: [
                RotationTransition(
                  turns: spin,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: [kGold, Color(0xFFFF4FA3), Color(0xFF7B3CFF), kGold]),
                      boxShadow: [BoxShadow(color: Colors.black54, blurRadius: 8)],
                    ),
                    child: Avatar(m.owner, size: 52, ring: false),
                  ),
                ),
                const Positioned(
                  bottom: -2,
                  left: 0,
                  right: 0,
                  child: Center(child: Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 18)),
                ),
                // live from inside: how many are in the room, and the newest line
                Positioned(
                  right: 62,
                  top: 6,
                  child: _MiniLive(MiniRoom.roomId),
                ),
                Positioned(
                  top: -6,
                  right: -6,
                  child: GestureDetector(
                    onTap: () {
                      MiniRoom.close();
                    },
                    child: const CircleAvatar(
                        radius: 10, backgroundColor: Colors.black87, child: Icon(Icons.close_rounded, size: 13, color: Colors.white)),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Small live card next to the minimized-room bubble: people inside + what is happening now.
class _MiniLive extends StatelessWidget {
  const _MiniLive(this.roomId);
  final String roomId;
  @override
  Widget build(BuildContext context) {
    if (roomId.isEmpty) return const SizedBox.shrink();
    final room = Cloud.db.collection('rooms').doc(roomId);
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 170),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(12),
            border: Border.all(color: kGold.withValues(alpha: 0.6))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: room.collection('here').snapshots(),
            builder: (_, s) {
              final now = DateTime.now();
              final n = (s.data?.docs ?? const []).where((d) {
                final v = d.data();
                if (v['ghost'] == true) return false;
                final at = v['at'];
                return at is! Timestamp || now.difference(at.toDate()).inMinutes.abs() < 3;
              }).length;
              return Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.people_alt_rounded, size: 13, color: kGold),
                const SizedBox(width: 4),
                Text('$n inside', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
              ]);
            },
          ),
          ValueListenableBuilder<int>(valueListenable: ChatRule.tick, builder: (_, __, ___) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: room.collection('messages').orderBy('at', descending: true).limit(1).snapshots(),
            builder: (_, s) {
              final d = s.data?.docs;
              if (d == null || d.isEmpty) return const SizedBox.shrink();
              final v = d.first.data();
              // cleared chat does not show here either
              if (!ChatRule.shows(roomId, d.first.id, v['at'], owner: Me.isOwner)) return const SizedBox.shrink();
              final who = (v['name'] ?? '').toString();
              final t = (v['text'] ?? '').toString();
              final line = (v['type'] == 'gift') ? '$who sent ${v['gift'] ?? 'a gift'}' : '$who: $t';
              return Text(line, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 10));
            },
          )),
        ]),
      ),
    );
  }
}
