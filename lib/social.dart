import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'dart:math';
import 'movdp.dart' show MoveDp, isMovingPic;
import 'movingpic.dart' show movingSmall;
import 'movingpick.dart';
import 'dm.dart' show openDm;
import 'liveroom.dart' show LiveRoomPage;
// Who-is-who: my public data for rooms/lives, the small bottom user card, ID copy.
import 'package:flutter/material.dart';
import 'mega.dart' show splitNameFont;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'famjoin.dart' show FamApply;
import 'fx.dart';
import 'svippage.dart' show SvipPage;
import 'me.dart' show badgeArt, pickMyGif, myRoles, roleTag, toast, fmt, MyAvatar, levelPill, namePlate, platePic, HoleFrame, pickMyPhoto, MyFramePage;
import 'dart:io';
import 'cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'vibe.dart' show myFamLevel, CpPage, VStore;
import 'flavor.dart';
import 'state.dart';
import 'lvplates.dart';
import 'svga.dart';
import 'ui.dart';
import 'follow.dart';
import 'guard.dart' show Guard;
import 'famcontrol.dart' show FamCut, famNamed, ownerFamSheet;
import 'ownerpro.dart' show reportUser, logMod;
import 'salary.dart' show MicTimePage, SendSalaryPage;
import 'share.dart' show openShareSheet, kAppLink;
import 'owner.dart' show kStaffRoles;
import 'powers.dart' show tickPower;
import 'banpower.dart' show BanPage, BanPower;
import 'ownertools.dart' show ownerStopSheet;
import 'ownerplus.dart' show can, AppCfg;
import 'userinfo.dart' show showUserInfo;
import 'usersettings.dart' show OwnerUserPanel, TheirGifts;
import 'cpcouple.dart' show CoupleHeart;
import 'cplevel.dart' show CpPts, cpCards, cpShown, cpTint;
import 'cplist.dart' show Cp;
import 'cpfx.dart' show cpTag, CpArt, CpHeart, CpSeatArt, cpCoupleOn, cpLook;
import 'giftanim.dart' show AnimFrame, svipFrameColors;
import 'roomplus.dart' show kRole3d, sortRoles, shinyRoleBadge, tapBig;
import 'editprofile.dart' show EditProfilePage;
import 'procard.dart';
import 'lightloop.dart';
import 'track.dart' show trackUser;
import 'lvkeep.dart' show LvKeep, LvSeen;

int ii(Object? v, [int def = 0]) => v is int ? v : (v is num ? v.toInt() : def);

/// My data that goes with every seat, chat line, comment and gift.
/// Hidden mode only hides WHERE he is (seats, members, entries, counts - all skip 'ghost'); his
/// profile, picture, name and badges stay exactly the same everywhere, so nobody can tell he is hidden.
Map<String, dynamic> myPublic() => {
      'uid': Cloud.user?.uid ?? '',
      'name': Me.name,
      'pic': Me.pic,
      'sid': Me.shownId,
      'roles': myRoles(),
      'pretty': Me.prettyId.isNotEmpty, // special (bought) ID: rainbow waving name + ID
      ...myTags(),
      if (Me.hidden) 'ghost': true,
      'cvid': CardVideo.mine, // my own video on my profile card (SVIP)
    };

/// someone with a special (bought) ID, or the owner
bool isSpecialId(Map<String, dynamic> d) => (d['sid'] ?? '').toString() == '143' || d['pretty'] == true;

List<String> rolesOf(Map<String, dynamic> d) =>
    ((d['roles'] ?? const []) as List).map((e) => e.toString()).toList();

Future<void> copyId(BuildContext context, String id, {String what = 'ID'}) async {
  if (id.isEmpty) return;
  await Clipboard.setData(ClipboardData(text: id));
  if (context.mounted) toast(context, '$what $id copied');
}

/// Name + badges in one line (chat, seats, comments).
Widget nameLine(Map<String, dynamic> d, {double size = 13, Color? color}) {
  final roles = rolesOf(d);
  final tier = tierOf(d);
  final c = color ?? (tier > 10 ? const Color(0xFFFF8AC6) : (tier > 0 ? vipColors(tier).first : kGold));
  return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 3, runSpacing: 2, children: [
    for (final r in roles.take(2)) Transform.scale(scale: 0.85, child: roleTag(r)),
    tagsOf(d),
    ShinyName((d['name'] ?? '').toString(), font: (d['nf'] ?? '').toString(), tier: tier, size: size, color: c, roleCols: roleShine(d)),
  ]);
}

/// owner 24 Dec: every VIP and SVIP level has its own bright moving name colours (the same family as its frame).
const _kVipName = [
  [Color(0xFFFF8A3C), Color(0xFFFFD08A), Color(0xFFC8622A), Color(0xFFFFB060), Color(0xFFFF8A3C)], // VIP1
  [Color(0xFF30E8A0), Color(0xFFE8F4FF), Color(0xFF28B8C8), Color(0xFFA8FFD8), Color(0xFF30E8A0)], // VIP2
  [Color(0xFF2F7DFF), Color(0xFF35E0FF), Color(0xFFFFE14A), Color(0xFFFFB52E), Color(0xFF2F7DFF)], // VIP3
  [Color(0xFFFF8A2A), Color(0xFFFF4D8D), Color(0xFFFF8FD0), Color(0xFFFFB35C), Color(0xFFFF8A2A)], // VIP4
  [Color(0xFFFFB020), Color(0xFFFFF04A), Color(0xFF3CFF8E), Color(0xFFFF5A3A), Color(0xFFFFB020)], // VIP5
  [Color(0xFFA24BFF), Color(0xFF35D8FF), Color(0xFFE080FF), Color(0xFF7A5CFF), Color(0xFFA24BFF)], // VIP6
  [Color(0xFF28E1FF), Color(0xFF6E78FF), Color(0xFFCD46FF), Color(0xFFFF9628), Color(0xFFFF3C28), Color(0xFFFFD73C), Color(0xFF28E1FF)], // VIP7
  [Color(0xFFFF2446), Color(0xFFFF8214), Color(0xFFFFE632), Color(0xFF28EE78), Color(0xFF28BEFF), Color(0xFFBE50FF), Color(0xFFFF2446)], // VIP8
];
const _kSvipName = [
  [Color(0xFFFF4D5E), Color(0xFFFFFFFF), Color(0xFFC9D2E4), Color(0xFFFF8A94), Color(0xFFFF4D5E)], // SVIP1
  [Color(0xFFFF7A4A), Color(0xFFFFD0A8), Color(0xFFFF4A3A), Color(0xFFFFB27A), Color(0xFFFF7A4A)], // SVIP2
  [Color(0xFF2F7DFF), Color(0xFF35E0FF), Color(0xFFFFE14A), Color(0xFFFFB52E), Color(0xFF2F7DFF)], // SVIP3
  [Color(0xFFFF8A2A), Color(0xFFFF3D5A), Color(0xFFFF9AC0), Color(0xFFFFD04A), Color(0xFFFF8A2A)], // SVIP4
  [Color(0xFFFFB020), Color(0xFFFFF04A), Color(0xFF3CFF8E), Color(0xFF30D8C8), Color(0xFFFFB020)], // SVIP5
  [Color(0xFFA24BFF), Color(0xFF35D8FF), Color(0xFFE080FF), Color(0xFFFF7AD0), Color(0xFFA24BFF)], // SVIP6
  [Color(0xFF28E1FF), Color(0xFF6E78FF), Color(0xFFCD46FF), Color(0xFFFF9628), Color(0xFFFF3C28), Color(0xFFFFD73C), Color(0xFF28E1FF)], // SVIP7
  [Color(0xFFFF2446), Color(0xFFFF8214), Color(0xFFFFE632), Color(0xFF28EE78), Color(0xFF28BEFF), Color(0xFFBE50FF), Color(0xFFFF2446)], // SVIP8
];

/// The moving name colours of a level. Mehfil keeps its own.
List<Color>? shineColors(int tier) {
  if (!kVibe && tier > 10) return _kSvipName[(tier - 11).clamp(0, 7)];
  if (!kVibe && tier > 0) return _kVipName[(tier - 1).clamp(0, 7)];
  if (tier > 10) return const [Color(0xFFFF4FD8), Color(0xFFFFE8FF), Color(0xFF9B5CFF), Color(0xFFFF4FD8)];
  if (tier >= 8) return const [Color(0xFF00E5FF), Color(0xFFFFFFFF), Color(0xFF7C4DFF), Color(0xFFFF4081), Color(0xFF00E5FF)];
  if (tier == 7) return const [Color(0xFFFF5C8A), Color(0xFFFFF0F5), Color(0xFFFF9A3C), Color(0xFFFF5C8A)];
  if (tier == 6) return const [Color(0xFFFFC93C), Color(0xFFFFFBE6), Color(0xFFFF9800), Color(0xFFFFC93C)];
  return null;
}

/// "ShutUp" (the owner) in any spelling
bool isOwnerName(String n) => n.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '') == 'shutup';

/// dark, shiny colours the owner's name moves through (picked at random, one after another)
const kOwnerCols = [
  // bright, clear colours so the owner's name reads well on dark rooms and chat
  Color(0xFFFF2D55), Color(0xFF2F8CFF), Color(0xFF22E07A), Color(0xFFB05CFF), Color(0xFFFFC21A),
  Color(0xFFFF3FA4), Color(0xFF19D3E6), Color(0xFFFF7A1A), Color(0xFF8C6BFF), Color(0xFFFF4D4D),
];

/// Who is an admin / supervisor in the room I'm in now (set by the room screen).
class RoomRoles {
  static Set<String> admins = {};
  static Set<String> sups = {};
}

/// Name colours that tell at a glance who someone is. App staff colour always wins,
/// even when that person is also made admin in some room.
List<Color>? roleShine(Map<String, dynamic> d) {
  final r = rolesOf(d).map((e) => e.toLowerCase()).toSet();
  List<Color> c(int a, int b) => [Color(a), Color(b), const Color(0xFFFFFFFF), Color(b), Color(a)];
  if (r.contains('super admin')) return c(0xFF004E5C, 0xFF00E5FF); // cyan
  if (r.contains('manager')) return c(0xFF5C2A00, 0xFFFF8A00); // orange
  if (r.contains('admin')) return c(0xFF0B3D00, 0xFF7CFF3A); // lime
  if (r.contains('official')) return c(0xFF001A66, 0xFF3D7BFF); // blue
  if (r.contains('cs')) return c(0xFF5C0033, 0xFFFF4FA3); // pink
  final uid = (d['uid'] ?? '').toString();
  // room supervisor / admin: one plain colour, no moving shine (moving colours are only for VIP / SVIP / staff)
  if (uid.isNotEmpty && RoomRoles.sups.contains(uid)) return const [Color(0xFFC9A4FF), Color(0xFFC9A4FF)]; // purple
  if (uid.isNotEmpty && RoomRoles.admins.contains(uid)) return const [Color(0xFF6FF0C3), Color(0xFF6FF0C3)]; // mint green
  return null;
}

class ShinyName extends StatefulWidget {
  final String text;
  final int tier;
  final double size;
  final Color color;
  final bool special; // special-ID holders: many colours + waving letters
  final List<Color>? roleCols; // staff / room admin / supervisor colour
  final bool royal; // false = normal bold font (names on mic seats in rooms)
  final String font; // the name font the person picked in Edit profile ('' = the normal one)
  const ShinyName(this.text, {super.key, required this.tier, this.size = 14, this.color = kGold, this.special = false, this.roleCols, this.royal = true, this.font = ''});
  @override
  State<ShinyName> createState() => _ShinyNameState();
}

class _ShinyNameState extends State<ShinyName> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2200));
  // the font field may carry a bought colour name too ('font|nc_xxx')
  String get _font => splitNameFont(widget.font).$1;
  List<Color>? get _paid => splitNameFont(widget.font).$2;

  @override
  void initState() {
    super.initState();
    if (shineColors(widget.tier) != null || widget.special || widget.roleCols != null || isOwnerName(widget.text) || _paid != null) a.repeat();
  }

  @override
  void didUpdateWidget(ShinyName o) {
    super.didUpdateWidget(o);
    if ((_paid != null || shineColors(widget.tier) != null) && !a.isAnimating) a.repeat();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // the owner's name is always written big and bold in a stylish font, shining gold
    if (isOwnerName(widget.text)) {
      // slow and smooth: colour changes to a random new dark-shiny colour every few seconds,
      // a soft light passes every 6 s, letters wave gently (one wave every 4 s)
      return AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          // clear bright rainbow letters like "HUNTER" in the reference: cyan, yellow, pink, purple, green,
          // flowing very slowly; no dark shades, no blur
          final ms = DateTime.now().millisecondsSinceEpoch;
          final sh = (ms % 8000) / 8000.0;
          Widget letters(TextStyle st) => Padding(
                padding: EdgeInsets.symmetric(vertical: widget.size * 0.14),
                // one clean steady word (the letter-by-letter shake looked broken under the mic)
                child: Text(widget.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: st),
              );
          final base = _font.isNotEmpty
              ? TextStyle(fontFamily: _font, fontSize: widget.size * 1.2, letterSpacing: 0.8, fontWeight: FontWeight.w900)
              : widget.royal
              ? TextStyle(fontFamily: 'Royal', fontSize: widget.size * 1.25, letterSpacing: 1.2, fontWeight: FontWeight.w900)
              : TextStyle(fontSize: widget.size * 1.1, letterSpacing: 0.6, fontWeight: FontWeight.w900);
          return Stack(children: [
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(-1 - sh * 2, 0),
                end: Alignment(3 - sh * 2, 0),
                tileMode: TileMode.repeated,
                // many shiny colours flowing through his name: purple, pink, gold, green, cyan, blue
                colors: const [Color(0xFF7A35E0), Color(0xFFFF4FA3), Color(0xFFFFC93C), Color(0xFF3DDC84), Color(0xFF00D4FF),
                  Color(0xFF4D7CFF), Color(0xFF7A35E0)],
              ).createShader(r),
              child: letters(base.copyWith(color: Colors.white)),
            ),
            // a bright white light sweeping over the letters every ~2 s (extra shine)
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) {
                final p = (ms % 2200) / 2200.0 * 2.6 - 0.8;
                return LinearGradient(
                  begin: Alignment(p * 2 - 1, -0.6),
                  end: Alignment(p * 2 - 0.4, 0.6),
                  colors: const [Color(0x00FFFFFF), Color(0xCCFFFFFF), Color(0x00FFFFFF)],
                ).createShader(r);
              },
              child: letters(base.copyWith(color: Colors.white)),
            ),
            // hair-thin golden edge on every letter: the corners stay sharp, never blurry
            letters(base.copyWith(
                foreground: Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 0.9
                  ..color = const Color(0xDD1E0A40))),
          ]);
        },
      );
    }
    var cols = _paid ?? widget.roleCols ?? shineColors(widget.tier); // a bought colour name wins
    // special-ID names: many colours flowing through the name
    if (widget.special && _paid == null) {
      // dark 'hacker' shine: deep black-green with a neon green / white flash
      cols = const [Color(0xFF00290F), Color(0xFF00A33C), Color(0xFF39FF7A), Color(0xFFEFFFF4), Color(0xFF39FF7A), Color(0xFF006B27), Color(0xFF00290F)];
    }
    // special-ID names: colours flow but the letters stay still (only the owner's name waves)
    final t = Text(widget.text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontFamily: _font.isEmpty ? null : _font, fontSize: _font.isEmpty ? widget.size : widget.size * 1.1, fontWeight: FontWeight.w900, color: cols == null ? widget.color : Colors.white));
    if (cols == null) return t;
    final cc = cols;
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) {
          final x = a.value * 2 - 0.5;
          return LinearGradient(
            begin: Alignment(-1 + x * 2, 0),
            end: Alignment(1 + x * 2, 0),
            colors: cc,
            tileMode: TileMode.mirror,
          ).createShader(r);
        },
        child: child,
      ),
      child: t,
    );
  }
}

/// Special (pretty / owner) ID: a glowing purple pill with an "ID" crest and a light running across;
/// a normal ID is the hacker-style shining number.
/// Moving multi-colour gradient for unique / VIP IDs (red, gold, green, cyan, blue, pink... flowing).
Shader idRainbow(Rect r, double t) => LinearGradient(
      begin: Alignment(-1.0 - 2 * t, 0),
      end: Alignment(3.0 - 2 * t, 0),
      tileMode: TileMode.repeated,
      colors: const [Color(0xFFB0001E), Color(0xFFD4A017), Color(0xFFFFF3C4), Color(0xFF0B6E4F), Color(0xFF0D3B9E), Color(0xFFE8DDFF), Color(0xFF5E1AA8), Color(0xFFB0001E)],
    ).createShader(r);

class SpecialIdPill extends StatefulWidget {
  final String id;
  final bool special;
  final int level;
  const SpecialIdPill(this.id, {super.key, required this.special, required this.level});
  @override
  State<SpecialIdPill> createState() => _SpecialIdPillState();
}

class _SpecialIdPillState extends State<SpecialIdPill> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.special) return ShinyId(widget.id, level: widget.level, size: 16, plain: Colors.white70);
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) {
        final t = a.value;
        // Second: AYOME style - dark pill with a gold edge, gold "ID" crest, shining deep-red number.
        // Mehfil: its own style - wine pill, champagne crest, rose-gold number.
        final pill = kVibe ? const [Color(0xFF0E3A2D), Color(0xFF061A14)] : const [Color(0xFF2A0606), Color(0xFF120202)];
        final edge = kVibe ? const Color(0xFFE9C58E) : const Color(0xFFFFC94D);
        final crest = kVibe ? const [Color(0xFFFFF1D6), Color(0xFFD9A86C)] : const [Color(0xFFFFF0B3), Color(0xFFE0A12A)];
        final nc = widget.id == '143'
            // the owner's ID: many bright colours flowing (like his name) with white flashes
            ? const [Color(0xFFFF4FA3), Color(0xFFFFC93C), Color(0xFFFFFFFF), Color(0xFF3DDC84), Color(0xFF00D4FF), Color(0xFF9D6BFF), Color(0xFFFF4FA3)]
            : kVibe
                ? const [Color(0xFFC6FFF3), Color(0xFF96F2D9), Color(0xFFFFF3E6), Color(0xFF96F2D9), Color(0xFFC6FFF3)]
                : const [Color(0xFFFF2A2A), Color(0xFFFF7A5C), Color(0xFFFFE0D6), Color(0xFFFF2A2A), Color(0xFFB30000)];
        return Container(
          padding: const EdgeInsets.fromLTRB(3, 2, 12, 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(colors: pill),
            border: Border.all(color: edge, width: 1.2),
            boxShadow: [
              BoxShadow(color: edge.withValues(alpha: 0.25 + 0.35 * (0.5 - (t - 0.5).abs()) * 2), blurRadius: 10),
              // owner: an extra colour glow that changes with the flow
              if (widget.id == '143')
                BoxShadow(color: HSVColor.fromAHSV(1, (t * 360) % 360, 0.7, 1).toColor().withValues(alpha: 0.45), blurRadius: 14),
            ],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              // small "ID" crest so the number is the main thing
              padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), gradient: LinearGradient(colors: crest)),
              child: Text('ID', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: kVibe ? const Color(0xFF0C4A38) : const Color(0xFF5A0A00))),
            ),
            const SizedBox(width: 6),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 0; i < widget.id.length; i++)
                Transform.translate(
                  // only the owner's ID waves; bought special IDs only flow in colours
                  offset: Offset(0, widget.id == '143' ? sin(t * 2 * pi - i * 0.7) * 1.6 : 0),
                  child: Stack(children: [
                    Text(widget.id[i],
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            foreground: Paint()
                              ..style = PaintingStyle.stroke
                              ..strokeWidth = 2.2
                              ..color = kVibe ? const Color(0xFF042A1F) : const Color(0xFF1A0000))),
                    ShaderMask(
                      blendMode: BlendMode.srcIn,
                      shaderCallback: (r) => LinearGradient(
                        begin: Alignment(-1 - t * 2 + i * 0.6, 0),
                        end: Alignment(3 - t * 2 + i * 0.6, 0),
                        tileMode: TileMode.repeated,
                        colors: nc,
                      ).createShader(r),
                      child: Text(widget.id[i],
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.8)),
                    ),
                  ]),
                ),
            ]),
          ]),
        );
      },
    );
  }
}

/// The ID number shines like hacker text: plain at the start, then green matrix, blue, purple,
/// gold and rainbow as the wealth level goes up (faster and brighter each step).
class ShinyId extends StatefulWidget {
  final String id;
  final int level;
  final double size;
  final Color plain;
  const ShinyId(this.id, {super.key, required this.level, this.size = 14, this.plain = kSub});
  @override
  State<ShinyId> createState() => _ShinyIdState();
}

class _ShinyIdState extends State<ShinyId> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(
      vsync: this, duration: Duration(milliseconds: (2600 - widget.level * 20).clamp(900, 2600)))
    ..repeat();
  static List<Color>? cols(int lv) {
    if (lv < 5) return null;
    if (lv < 15) return const [Color(0xFF00FF88), Color(0xFFB9FFD9), Color(0xFF00C46A)];
    if (lv < 25) return const [Color(0xFF00E5FF), Color(0xFFE0FBFF), Color(0xFF2979FF)];
    if (lv < 40) return const [Color(0xFFB388FF), Color(0xFFFFFFFF), Color(0xFF7C4DFF)];
    if (lv < 60) return const [Color(0xFFFFD54A), Color(0xFFFFFFFF), Color(0xFFFF8F00)];
    return const [Color(0xFFFF4081), Color(0xFFFFEB3B), Color(0xFF00E5FF), Color(0xFF76FF03), Color(0xFFE040FB)];
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // AYOME style: from level 5 (and VIP / owner) a gold "ID" crest with a red shining number
    // gold ID crest only for the owner here; bought special IDs use SpecialIdPill / VipIdPill(special)
    if (widget.id == '143') {
      return VipIdPill(widget.id, tier: widget.id == '143' ? 8 : (widget.level ~/ 8 + 1).clamp(1, 8), special: widget.id == '143');
    }
    const List<Color>? c = null; // normal IDs stay plain (no colours) - colours are for special IDs only
    final t = Text('ID ${widget.id}',
        style: TextStyle(
            fontSize: widget.size,
            fontWeight: FontWeight.w900,
            letterSpacing: c == null ? 0 : 1.2,
            fontFamily: c == null ? null : 'monospace',
            color: c == null ? widget.plain : Colors.white));
    if (c == null) return t;
    return AnimatedBuilder(
      animation: a,
      builder: (_, child) => Container(
        decoration: BoxDecoration(boxShadow: [
          BoxShadow(color: c.first.withValues(alpha: (0.15 + widget.level / 150).clamp(0.0, 0.6)), blurRadius: 10),
        ]),
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(-1 + a.value * 4 - 1, 0),
            end: Alignment(1 + a.value * 4 - 1, 0),
            colors: c,
            tileMode: TileMode.mirror,
          ).createShader(r),
          child: child,
        ),
      ),
      child: t,
    );
  }
}

/// Name on top, then the badge row like the big apps: wealth level, receiving level,
/// family plate, VIP/SVIP, then the shiny role badges (Owner, Seller, BD, Agency...).
/// chat-line height of a role badge: Owner biggest, CEO a bit smaller, Official small
double _roleH(String r) {
  final k = r.toLowerCase();
  if (k == 'owner') return 30;
  if (k.contains('ceo')) return 27;
  if (k.contains('official')) return 25;
  return kRole3d.containsKey(r) ? 25 : 23; // the 3D ones have a round sign that stands out above and below
}

Widget badgeName(Map<String, dynamic> d, {double size = 16, Widget? after, double scale = 1}) {
  final tier = tierOf(d);
  final c = tier > 10 ? const Color(0xFFFF8AC6) : (tier > 0 ? vipColors(tier).first : kGold);
  return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
    after == null
        ? ShinyName((d['name'] ?? '').toString(), font: (d['nf'] ?? '').toString(), tier: tier, size: size, color: c, roleCols: roleShine(d))
        // name first, then the room power badge right after it on the same line
        : Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, runSpacing: 2, children: [
            ShinyName((d['name'] ?? '').toString(), font: (d['nf'] ?? '').toString(), tier: tier, size: size, color: c, roleCols: roleShine(d)),
            after,
          ]),
    const SizedBox(height: 3),
    badgeLine(d, scale: scale),
  ]);
}

/// The badges of a person without the name (chat lines, the card on top of a private chat).
Widget badgeLine(Map<String, dynamic> d, {double scale = 1}) {
  final fam = (d['fam'] ?? '').toString();
  final wl = LvSeen.of(d, 'wl');
  final cl = LvSeen.of(d, 'cl');
  // every badge the same height, in one even line that simply continues on the next line
  return Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4 * scale, runSpacing: 3 * scale, children: [
      // same order as the user card: roles (Owner > CEO > Official...), SVIP, VIP,
      // then sending level, family, receiving level. Each kind has its own height:
      // Owner big, CEO a bit smaller, Official small; SVIP big, VIP a bit smaller;
      // sending level (100) as big as the green receiving level
      for (final e in <(double, Widget)>[
        for (final r in sortRoles(rolesOf(d)).take(3)) (_roleH(r), shinyRoleBadge(r, h: 18)), // chat lines: the 3 highest (the card shows all)
        // his order everywhere: roles, sending level, receiving level, SVIP, VIP, then family
        // sending level always BIGGER than the receiving one (owner 20 Dec: in chat they looked the other way round)
        (27.0, levelPill(wl)),
        (19.0, levelPill(cl, charm: true)),
        if (ii(d['sv']) > 0) (26.0, svipBadge(ii(d['sv']))),
        if (ii(d['vip']) > 0) (22.0, vipBadge(ii(d['vip']))),
        if (fam.isNotEmpty) (26.0, familyBadge(fam, height: 26, lv: LvSeen.of(d, 'flv'))), // bigger: it was too small to see
        for (final (x, lv) in cpShown(d).take(1)) (20.0, cpTag(x.name, x.type, size: 10, level: lv)),
      ])
        SizedBox(height: e.$1 * scale, child: FittedBox(fit: BoxFit.contain, child: e.$2)),
    ]);
}

/// Small card at the bottom: who is this. ID gets copied right away.
// ------------------------------------------------------------------ everyone's latest public card
// pub/{shownId} holds my newest VIP / SVIP / levels / badges / frame, so others always see them
// (seats, chat and room rows only keep what was true when they were written).
final Map<String, Map<String, dynamic>> _pubCache = {};
Timer? _pubTimer;
String _pubLast = '';
String _pubWaits = '';

/// before my first card of this login goes up: what the old one says. Levels on it are never pulled down by a phone that knows less
String _cardRead = '';
int _cardMiss = 0;
Future<bool> _myCardFirst() async {
  final u = Cloud.user?.uid ?? '', me = '$u/${Me.shownId}';
  if (_cardRead == me) return true;
  try {
    final p = (await Cloud.db.collection('pub').doc(Me.shownId).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8))).data();
    if ((Cloud.user?.uid ?? '') != u) return false; // another login meanwhile
    if (p != null && LvKeep.uid == u && (p['uid'] == u || Me.isOwner) && LvKeep.take({'s': p['sent'], 'r': p['recv']})) await Me.save();
  } catch (_) {
    if (++_cardMiss < 3) return false; // tried again; after that the card goes up anyway, or nobody finds this ID
  }
  _cardMiss = 0;
  _cardRead = me;
  return true;
}

/// my public card goes up now (new powers) instead of waiting for the next minute
Future<void> publishNow() async {
  if (Cloud.user == null || Me.shownId.isEmpty) return;
  try {
    if (!await _myCardFirst()) return; // the card goes up with the next minute
    await Cloud.db.collection('pub').doc(Me.shownId).set(
        {...Map<String, dynamic>.from(myPublic())..remove('ghost'), 'at': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  } catch (_) {}
}

void startPublishing() {
  _pubTimer?.cancel();
  Future<void> push() async {
    if (Cloud.user == null || Me.shownId.isEmpty) return;
    if (_pubWaits == Cloud.user!.uid) return; // the last card still waits for the server: no second one on top every minute
    await VStore.load(); // my family's points: before, a card went up with family level 1 until a family page was open
    if (!await _myCardFirst()) return;
    final p = Map<String, dynamic>.from(myPublic())..remove('ghost'); // profile stays normal in Hidden mode
    p['hid'] = Me.hidden; // Hidden mode switched on or off: known within a minute, also without entering a room
    if (Me.hidden) p['room'] = '';
    final key = p.toString();
    if (key == _pubLast) return;
    final u = Cloud.user!.uid;
    _pubWaits = u;
    try {
      await Cloud.db.collection('pub').doc(Me.shownId).set({...p, 'at': FieldValue.serverTimestamp()}, SetOptions(merge: true)); // merge: without it the 'in room' mark was wiped and Track found nobody
      _pubLast = key;
    } catch (_) {}
    if (_pubWaits == u) _pubWaits = '';
  }
  MoveDp.start();
  Future.delayed(const Duration(seconds: 4), () {
    push();
  });
  _pubTimer = Timer.periodic(const Duration(seconds: 60), (_) {
    if (appHidden) return;
    push();
  });
}

/// Newest public card of [d]'s person merged over [d] (falls back to [d] when offline).
Future<Map<String, dynamic>> freshPublic(Map<String, dynamic> d) async {
  final id = (d['sid'] ?? '').toString();
  if (id.isEmpty) return d;
  if (id == Me.shownId) return {...d, ...myPublic()};
  try {
    final s = await Cloud.db.collection('pub').doc(id).get().timeout(const Duration(milliseconds: 1800));
    final p = s.data();
    if (p != null) {
      p.remove('at');
      _pubCache[id] = p;
    }
  } catch (_) {}
  final p = _pubCache[id];
  if (p == null) return d;
  // the saved copy fills gaps, but what came in live (from the seat / chat line, refreshed every 15 s) wins:
  // never lose someone's picture, VIP / SVIP, levels, frame or badge because the saved copy is old
  final out = <String, dynamic>{...p};
  d.forEach((k, v) {
    if (v == null) return;
    if (v is String && v.isEmpty) return;
    if (v is List && v.isEmpty) return;
    out[k] = v;
  });
  // powers: the public card is the newest (a seat keeps the ones from when the person sat down)
  if (p['roles'] is List) out['roles'] = p['roles'];
  out['cvid'] = p['cvid']; // the card's own video: taken off = off, also when the seat still says it
  for (final k in const ['vip', 'sv', 'wl', 'cl', 'flv']) {
    final a = (d[k] as num?)?.toInt() ?? 0, b = (p[k] as num?)?.toInt() ?? 0;
    out[k] = a > b ? a : b;
  }
  return out;
}

/// Opens the small card with the person's newest VIP / SVIP / badges.
/// set by the room while it is open: the user card then shows a "Mention" button (puts @Name in the room chat box)
void Function(Map<String, dynamic> d)? cardMentionHook;

Future<void> showUserCard(BuildContext context, Map<String, dynamic> d,
    {VoidCallback? onGift, List<Widget> extra = const []}) async {
  final f = await freshPublic(d);
  if (!context.mounted) return;
  _showUserCard(context, f, onGift: onGift, extra: extra);
}

void _showUserCard(BuildContext context, Map<String, dynamic> d,
    {VoidCallback? onGift, List<Widget> extra = const []}) {
  final id = (d['sid'] ?? '').toString();
  final name = (d['name'] ?? '').toString();
  final roles = rolesOf(d);
  final wl = LvSeen.of(d, 'wl');
  final cl = LvSeen.of(d, 'cl');
  final level = cardKey(d); // every VIP / SVIP level has its own moving card (owner 1 Jan)
  // users' card has no Follow bar any more: opening it still counts as a visit
  if (!Me.isOwner && id.isNotEmpty && id != Me.shownId) Follow.visit({'sid': id, 'name': name});
  // the ID is copied only when you tap the ID itself (not on every tap on a user)
  // 1st tap on a user = this small card; 2nd tap (picture, name or a double tap) = full profile
  void openFull(BuildContext c) {
    Navigator.pop(c);
    Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: d)));
  }
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    // the whole card always fits: it may rise higher and scrolls when it is long (VIP cards were cut at the bottom)
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
      child: GestureDetector(
      onDoubleTap: () => openFull(c),
      child: SingleChildScrollView(child: _cardShell(d, level, name, () => openFull(c),
          Column(mainAxisSize: MainAxisSize.min, children: [
            // special ID / owner: the moving crown-and-wings header with the picture in its ring
            if (level == null && isSpecialId(d))
              GestureDetector(
                onTap: () => openFull(c),
                child: SizedBox(
                  width: 300,
                  height: 166,
                  child: Stack(children: [
                    Positioned(
                      left: 150 - 39,
                      top: 166 * 0.618 - 39,
                      child: Avatar(name.isEmpty ? 'SHUT UP' : name, size: 78, ring: false, pic: (d['pic'] ?? '').toString()),
                    ),
                    Positioned.fill(
                        child: IgnorePointer(
                            child: Image.asset('assets/card_crown_wings.webp', fit: BoxFit.fill, gaplessPlayback: true))),
                  ]),
                ),
              ),
            // everyone's card opens like the owner's: their own VIP / SVIP frame big on top, picture inside it
            if (level == null && !isSpecialId(d))
              GestureDetector(
                onTap: () => openFull(c),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Center(
                    // only the frame the person put on themselves (nothing automatic from their VIP level)
                    child: (d['fr'] ?? '').toString().startsWith('frame_pulse_')
                        ? FloatBob(
                            child: HoleFrame(
                              frame: (d['fr'] ?? '').toString(),
                              size: 190,
                              bigPhoto: true,
                              child: (dd) => Avatar(name, size: dd, pic: (d['pic'] ?? '').toString()),
                            ),
                          )
                        : Avatar(name.isEmpty ? '?' : name, size: 92, ring: false, pic: (d['pic'] ?? '').toString()),
                  ),
                ),
              ),
            Row(children: [
              if (false) GestureDetector(
                onTap: () => openFull(c),
                child: tierOf(d) > 0 || id == '143'
                    // VIP / SVIP: their moving crown frame, floating up and down, picture inside
                    ? FloatBob(
                        child: HoleFrame(
                          frame: id == '143' || tierOf(d) > 10
                              ? 'frame_pulse_svip${id == '143' ? 8 : (tierOf(d) - 10).clamp(1, 8)}'
                              : 'frame_pulse_vipx${tierOf(d).clamp(1, 8)}',
                          size: 104,
                          bigPhoto: true,
                          child: (dd) => Avatar(name, size: dd, pic: (d['pic'] ?? '').toString()),
                        ),
                      )
                    : PulseRing(on: false, size: 62, color: Skin.s.accent, child: Avatar(name, size: 62)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: Me.isOwner && level == null ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
                  _cardWords(level != null, [
                  GestureDetector(
                    onTap: () => openFull(c),
                    child: ShinyName(name.isEmpty ? 'SHUT UP' : name, font: (d['nf'] ?? '').toString(),
                        tier: id == '143' ? 18 : tierOf(d), size: 20, special: isSpecialId(d)),
                  ),
                  GestureDetector(
                    onTap: () => copyId(c, id),
                    child: Row(mainAxisSize: Me.isOwner && level == null ? MainAxisSize.max : MainAxisSize.min, children: [
                      (id == '143' || isSpecialId(d)) // special ID only for those who take one, not for VIP
                          ? SpecialIdPill(id, special: true, level: id == '143' ? 99 : wl) // crisp, like the Me page
                          : ShinyId(id, level: wl, size: 14),
                      const SizedBox(width: 4),
                      const Icon(Icons.copy_rounded, size: 14, color: kSub),
                      const SizedBox(width: 6),
                      if (id.isNotEmpty) const Text('copied', style: TextStyle(fontSize: 11, color: kSub)),
                    ]),
                  ),
                  ]),
                  const SizedBox(height: 6),
                  Wrap(spacing: 4, runSpacing: 4, alignment: Me.isOwner && level == null ? WrapAlignment.start : WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    for (final r in sortRoles(roles)) roleTag(r),
                    // his order: roles, sending level, receiving level, SVIP, VIP, then family + medal
                    levelPill(wl),
                    levelPill(cl, charm: true),
                    if (ii(d['sv']) > 0) svipBadge(ii(d['sv'])),
                    if (ii(d['vip']) > 0) vipBadge(ii(d['vip'])),
                    if ((d['fam'] ?? '').toString().isNotEmpty)
                      familyBadge((d['fam'] ?? '').toString(), height: 22, lv: LvSeen.of(d, 'flv')),
                    idLevelMedal(wl, size: 30),
                    // the nameplate they wear, with their name inside (shows in rooms too)
                    if (wornNameplate(c, d, height: 30) != null) wornNameplate(c, d, height: 30)!,
                    // the badge they wear (bought, or free with VIP)
                    if ((d['bdg'] ?? '').toString().isNotEmpty) SizedBox(width: 60, height: 34, child: badgeArt(d['bdg'].toString(), size: 34)),
                  ]),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            // everybody they have a CP with, the picture in the seat of that CP, its level below (owner 1 Jan)
            if (cpsOf(d).isNotEmpty) ...[
              CardCpRow(d: d, onTap: (p) {
                Navigator.pop(c);
                if (context.mounted) showUserCard(context, p);
              }),
              const SizedBox(height: 10),
            ],
            if (id.isNotEmpty && id == Me.shownId) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(backgroundColor: level == null ? null : const Color(0x73000000), foregroundColor: const Color(0xFFFFD45E), side: const BorderSide(color: Color(0xFFFFD45E)), minimumSize: const Size.fromHeight(42)),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.w800)),
                onPressed: () => {
                  Navigator.pop(c),
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfilePage())),
                },
              ),
              if (CardVideo.may)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: const Icon(Icons.video_library_rounded, size: 18),
                  label: Text(Me.cardVid.isEmpty ? 'Put my video or GIF on this card' : 'Change my card video', style: const TextStyle(fontWeight: FontWeight.w800)),
                  onPressed: () {
                    Navigator.pop(c);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => CardVideoPage(me: myPublic())));
                  },
                ),
              const SizedBox(height: 8),
            ],
            if (!Me.isOwner)
              Row(children: [
                if (id != Me.shownId)
                  Expanded(
                    child: StreamBuilder<bool>(
                      stream: Follow.iFollow(id),
                      builder: (_, fs) => _btn2(c, fs.data == true ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                          fs.data == true ? 'Following' : 'Follow', const Color(0xFFF5C04A), () => Follow.toggle({'sid': id, 'name': name})),
                    ),
                  ),
                if (id != Me.shownId && cardMentionHook != null)
                  Expanded(
                      child: _btn2(c, Icons.alternate_email_rounded, 'Mention', const Color(0xFF26D7AE), () {
                    Navigator.pop(c);
                    cardMentionHook?.call({'name': name.isEmpty ? 'SHUT UP' : name, 'sid': id});
                  })),
                if (id != Me.shownId)
                  Expanded(
                      child: _btn2(c, Icons.chat_rounded, 'Chat', const Color(0xFF2BD15A), () {
                    Navigator.pop(c);
                    openDm(context, id: id, name: name.isEmpty ? 'SHUT UP' : name, pic: (d['pic'] ?? '').toString());
                  })),
                Expanded(
                    child: _btn2(c, Icons.assignment_ind_rounded, 'Profile', const Color(0xFF3FA9F5), () {
                  Navigator.pop(c);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: d)));
                })),
                Expanded(
                    child: _btn2(c, Icons.card_giftcard_rounded, 'Gift', const Color(0xFFFF7A3D),
                        onGift ?? () => toast(c, 'Open a room or live to send gifts'))),
              ]),
            if (!Me.isOwner) ...extra,
            if (Me.isOwner && id != Me.shownId) ...[
              CardFollow(id: id, name: name),
              const SizedBox(height: 8),
            ],
            if (Me.isOwner) Row(children: [
              _btn(c, Icons.card_giftcard_rounded, 'Gift', onGift ?? () => toast(c, 'Open a room or live to send gifts')),
              _btn(c, Icons.chat_bubble_rounded, 'Message', () {
                Navigator.pop(c);
                openDm(context, id: id, name: name.isEmpty ? 'SHUT UP' : name, pic: (d['pic'] ?? '').toString());
              }),
              _btn(c, Icons.badge_rounded, 'Full profile', () {
                Navigator.pop(c);
                Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: d)));
              }),
              if (id.isNotEmpty && id != Me.shownId && id != '143')
                _btn(c, Icons.flag_rounded, 'Report', () {
                  Navigator.pop(c);
                  reportUser(context, d);
                }),
              // Track: go to the room this person is sitting in right now (hidden IDs can't be tracked)
              if (id.isNotEmpty && id != Me.shownId)
                _btn(c, Icons.my_location_rounded, 'Track', () {
                  Navigator.pop(c);
                  trackUser(context, id, name);
                }),
              if (id.isNotEmpty)
                _btn(c, Icons.share_rounded, 'Share ID', () {
                  Navigator.pop(c);
                  openShareSheet(context, what: 'ID', text: 'Find ${name.isEmpty ? 'SHUT UP' : name} on $kAppName - ID $id\n$kAppLink');
                }),
              if (cardMentionHook != null && id.isNotEmpty && id != Me.shownId)
                _btn(c, Icons.alternate_email_rounded, 'Mention', () {
                  Navigator.pop(c);
                  cardMentionHook?.call({'name': name.isEmpty ? 'SHUT UP' : name, 'sid': id});
                }),
              // nobody can block the app owner: no Block button on his card at all
              if (id.isNotEmpty && id != Me.shownId && id != '143')
                _btn(c, Icons.block_rounded, isBlocked(id) ? 'Unblock' : 'Block', () async {
                  Navigator.pop(c);
                  if (isBlocked(id)) {
                    await unblockUser(id);
                    if (context.mounted) toast(context, '$name unblocked');
                  } else {
                    await blockUser(id, name);
                    if (context.mounted) toast(context, '$name blocked - you will not see their messages');
                  }
                }),
            ]),
            // my own seat: Leave mic etc. right under the main buttons (not lost at the bottom)
            if (Me.isOwner) ...extra,
            // owner / resellers: send coins straight from this card (no panel to open)
            if (id.isNotEmpty && id != Me.shownId && (Me.isOwner || can('resell')))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE0A100)),
                    icon: const Icon(Icons.monetization_on_rounded, color: Colors.black),
                    label: Text(Me.isOwner ? 'Send coins to $name' : 'Send coins (reseller)',
                        style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                    onPressed: () => _sendCoinsFromCard(context, id, name),
                  ),
                ),
              ),
            // owner: everything about this ID (Gmail, IDs on same Gmail/phone, city, phone...)
            if (id.isNotEmpty && Me.isOwner && (d['uid'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF0D47A1)),
                    icon: const Icon(Icons.info_rounded, color: Colors.white),
                    label: const Text('User info (Gmail, city, IDs, phone)',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () => showUserInfo(context, d),
                  ),
                ),
              ),
            // owner: somebody's own video off their card
            if (Me.isOwner && id != Me.shownId && CardVideo.idOf(d).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6A1B9A)),
                    icon: const Icon(Icons.videocam_off_rounded, color: Colors.white),
                    label: const Text('Remove their card video', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () async {
                      Navigator.pop(c);
                      final ok = await CardVideo.ownerRemove(d);
                      if (context.mounted) toast(context, ok ? 'The video is off the card of $name' : 'No answer from the server - try again');
                    },
                  ),
                ),
              ),
            // owner: stop ID / gifts / emojis / voice / pictures / PM - on EVERY card (seat, chat line, members, search, profile)
            if (id.isNotEmpty && id != Me.shownId && Me.isOwner && (d['uid'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C)),
                    icon: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white),
                    label: const Text('Owner tools (stop ID / gifts / emojis / voice / pictures / PM)',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                    onPressed: () {
                      Navigator.pop(c);
                      ownerStopSheet(context, (d['uid'] ?? '').toString(), name);
                    },
                  ),
                ),
              ),
            // lent ban power (banpower.dart)
            if (id.isNotEmpty && id != Me.shownId && !Me.isOwner && BanPower.mine)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C)),
                    icon: const Icon(Icons.gavel_rounded, color: Colors.white),
                    label: const Text('Ban / unban this ID', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () {
                      Navigator.pop(c);
                      Navigator.push(context, MaterialPageRoute(builder: (_) => BanPage(sid: id)));
                    },
                  ),
                ),
              ),
            // owner: the family of this person - change its name, remove its picture or the whole family
            if (id.isNotEmpty && Me.isOwner && FamCut.shown((d['fam'] ?? '').toString()).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF1E6B4E)),
                    icon: const Icon(Icons.shield_rounded, color: Colors.white),
                    label: Text('Family "${FamCut.shown((d['fam'] ?? '').toString())}": name, picture, remove',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () async {
                      final up = (d['famUp'] ?? '').toString();
                      final f = await famNamed(FamCut.shown((d['fam'] ?? '').toString()), maker: up.isNotEmpty ? up : id);
                      if (c.mounted) await ownerFamSheet(c, f);
                    },
                  ),
                ),
              ),
            // owner: give / remove VIP or SVIP right here (any level, any number of days)
            if (id.isNotEmpty && id != Me.shownId && Me.isOwner)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF7B3CFF)),
                    icon: const Icon(Icons.workspace_premium_rounded, color: Colors.white),
                    label: Text('Give VIP / SVIP to $name', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () => _giveVipFromCard(context, id, name),
                  ),
                ),
              ),
            // owner: close this ID AND every phone it used (a new ID on that phone won't work either)
            if (id.isNotEmpty && id != Me.shownId && Me.isOwner)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF3A0000)),
                    icon: const Icon(Icons.phonelink_lock_rounded, color: Colors.white),
                    label: Text('Ban ID + phone of $name', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () async {
                      final p = await SharedPreferences.getInstance();
                      final pass = p.getString('banPass') ?? p.getString('ownerPass') ?? '';
                      if (pass.isEmpty) {
                        if (context.mounted) toast(context, 'Open Owner Panel once and put your password');
                        return;
                      }
                      final r = await Guard.post('/ban/set', {'pass': pass, 'id': id, 'devices': true, 'on': true});
                      logMod('banned ID + phone', d);
                      if (context.mounted) toast(context, r['ok'] == true ? '$name and all their phones are banned' : 'Not done: ${r['error'] ?? 'error'}');
                    },
                  ),
                ),
              ),
            // salary straight from the ID: on the owner's card and every official coin seller's card
            if (kVibe && id.isNotEmpty && id != Me.shownId &&
                (id == '143' || ((AppCfg.c['sellers'] as List?) ?? const []).whereType<Map>().any((x) => (x['id'] ?? '').toString() == id)))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E9E6B)),
                    icon: const Icon(Icons.payments_rounded, color: Colors.white),
                    label: Text('Send salary / dollars to $name', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SendSalaryPage())),
                  ),
                ),
              ),
            // owner: anyone's mic time
            if (id.isNotEmpty && Me.isOwner && (d['uid'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.timer_rounded),
                    label: Text('Mic time of $name'),
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MicTimePage(uid: (d['uid'] ?? '').toString(), title: 'Mic time - $name'))),
                  ),
                ),
              ),
            // owner: give / remove a power badge (Official, Admin, Manager, Host ...) right here
            if (id.isNotEmpty && id != Me.shownId && Me.isOwner)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB8860B)),
                    icon: const Icon(Icons.verified_rounded, color: Colors.white),
                    label: Text('Give badge / power to $name', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                    onPressed: () => _giveRoleFromCard(context, id, name),
                  ),
                ),
              ),
          ]))),
      ),
      ),
    ),
  );
}

/// name and ID; on the bright moving cards they stand on a dark strip, so every colour stays easy to read
Widget _cardWords(bool dark, List<Widget> words) {
  final col = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: !dark && Me.isOwner ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: words);
  return !dark
      ? col
      : Container(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
          decoration: BoxDecoration(color: const Color(0x73000000), borderRadius: BorderRadius.circular(18)),
          child: col,
        );
}

/// VIP / SVIP: the moving card of their level (procard.dart); everybody else: the app's own glossy card.
Widget _cardShell(Map<String, dynamic> d, String? level, String name, VoidCallback open, Widget child) => level != null
    ? ProCard(
        level: level,
        d: d,
        onPhoto: open,
        photo: (s) => Avatar(name.isEmpty ? 'SHUT UP' : name, size: s, ring: false, pic: (d['pic'] ?? '').toString()),
        child: child,
      )
    : Container(
        margin: const EdgeInsets.all(10),
        child: Glossy(
          // the app's own colours for everyone (owner 21 Dec evening: no pink card)
          colors: [Skin.s.grad.first, Skin.s.card],
          border: Skin.s.accent.withValues(alpha: 0.5),
          padding: const EdgeInsets.all(14),
          child: child,
        ),
      );

/// Follow / Follow back / Friends + Add friend, on the small card.
class CardFollow extends StatefulWidget {
  final String id;
  final String name;
  const CardFollow({super.key, required this.id, required this.name});
  @override
  State<CardFollow> createState() => _CardFollowState();
}

class _CardFollowState extends State<CardFollow> {
  @override
  void initState() {
    super.initState();
    Follow.visit({'sid': widget.id, 'name': widget.name}); // opening someone's card counts as a visit
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: double.infinity, child: FollowButton(data: {'sid': widget.id, 'name': widget.name}));
}

/// users' card buttons: big coloured icon + label (like his reference card)
Widget _btn2(BuildContext c, IconData i, String t, Color col, VoidCallback f) => InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: f,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(i, color: col, size: 34, shadows: const [Shadow(color: Colors.black38, blurRadius: 6)]),
          const SizedBox(height: 4),
          Text(t, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
        ]),
      ),
    );

Widget _btn(BuildContext c, IconData i, String t, VoidCallback f) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: f,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [
            Icon(i, color: Skin.s.accent),
            const SizedBox(height: 3),
            Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );

/// Second step: the full profile of someone (AYOME style): banner header,
/// big photo, name + ID, badges in order, then follow stats, levels, gift wall.
class FullProfilePage extends StatelessWidget {
  final Map<String, dynamic> data;
  const FullProfilePage({super.key, required this.data});

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: freshPublic(data),
        initialData: data,
        builder: (_, s) => YumiProfile(key: ValueKey(s.connectionState), data: s.data ?? data),
      );

  Widget oldBuild(BuildContext context) {
    final d = data;
    final id = (d['sid'] ?? '').toString();
    final name = (d['name'] ?? '').toString();
    final wl = LvSeen.of(d, 'wl');
    final cl = LvSeen.of(d, 'cl');
    final sv = ii(d['sv']);
    final vip = ii(d['vip']);
    final mine = id == Me.shownId;
    final owner = id == '143';
    final pretty = owner || (mine && Me.prettyId.isNotEmpty);
    final roles = sortRoles(rolesOf(d));
    final medal = wl >= 50 ? 'id_level_high' : (wl >= 20 ? 'id_level_mid' : 'id_level_low');
    final plate = nameplateFor(vip, sv, owner: owner);
    return Scaffold(
      backgroundColor: Skin.s.bg,
      body: ListView(padding: EdgeInsets.zero, children: [
        // banner header with the big photo on its edge
        SizedBox(
          height: 300,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              bottom: 70,
              child: Shine(
                every: const Duration(milliseconds: 3200),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: sv > 0
                          ? const [Color(0xFFFF4FA3), Color(0xFF7B1FA2), Color(0xFF1A0B2E)]
                          : (vip > 0
                              ? [vipColors(vip).first, vipColors(vip).last, const Color(0xFF120E1C)]
                              : [Skin.s.accent, Skin.s.grad.first, Skin.s.bg]),
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios_new_rounded)),
                const Spacer(),
                IconButton(onPressed: () => copyId(context, id), icon: const Icon(Icons.share_rounded)),
              ]),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: mine
                    ? MyAvatar(key: ValueKey(Me.photo + Me.frame), size: 140)
                    : PulseRing(on: tierOf(d) > 0, size: 128, color: Skin.s.accent, child: Avatar(name, size: 128)),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Center(child: nameLine({...d, 'roles': const []}, size: 22)),
        const SizedBox(height: 4),
        Center(
          child: GestureDetector(
            onTap: () => copyId(context, id),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: pretty ? goldGrad : null,
                color: pretty ? null : Colors.white10,
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (pretty) const Icon(Icons.diamond_rounded, size: 14, color: Colors.black),
                pretty
                    ? Text(' ID $id ', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.black))
                    : ShinyId(id, level: owner ? 99 : wl, size: 15),
                Icon(Icons.copy_rounded, size: 13, color: pretty ? Colors.black : kSub),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        // badges in order: special ID, SVIP, VIP, levels, family, then staff roles
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              // rank order and size: Owner > CEO > ... > Official, then SVIP, VIP, then levels
              for (final r in sortRoles(roles)) shinyRoleBadge(r),
              levelPill(wl),
              levelPill(cl, charm: true),
              if (sv > 0) tapBig(context, 'badge_svip${sv.clamp(1, 8)}', svipBadge(sv), title: 'SVIP$sv'),
              if (vip > 0) tapBig(context, 'badge_vip${vip.clamp(1, 8)}', vipBadge(vip), title: 'VIP$vip'),
              tapBig(context, medal, idLevelMedal(wl, size: 30 + (wl / 10).clamp(0, 10).toDouble()), title: 'Level $wl'),
              if (mine && Me.family.isNotEmpty)
                tapBig(context, 'nameplate_leader', familyBadge(Me.family, height: 32, lv: myFamLevel()), title: '${VStore.d['famUp'] ?? ''}'.isEmpty ? 'Family Leader' : 'Family'),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            // nameplate only once someone has VIP / SVIP5+ (or is the owner), always with the name inside
            if (vip > 0 || sv >= 5 || owner)
              tapBig(context, plate, SizedBox(width: 150, height: 50, child: plateWithName(plate, (owner && name.isEmpty ? 'SHUT UP' : name)))),
            if (owner) tapBig(context, 'bd_owner', crest('bd_owner', size: 42), title: 'Owner'),
          ]),
        ),
        const SizedBox(height: 6),
        Center(
          child: Wrap(spacing: 2, children: [
            for (final m in kMedals)
              tapBig(
                context,
                m[0] as String,
                Opacity(
                  opacity: (owner || wl >= (m[1] as int)) ? 1 : 0.25,
                  child: SizedBox(width: 40, height: 40, child: SvgaView(m[0] as String)),
                ),
                title: 'Unlocks at Lv${m[1]}',
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: FollowRow(id: id, name: name),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(children: [
            Expanded(
                child: Glossy(
                    colors: const [Color(0xFF2563EB), Color(0xFF1E3A8A)],
                    child: Column(children: [
                      const Text('Wealth', style: TextStyle(color: Colors.white70)),
                      Text('Lv $wl', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    ]))),
            const SizedBox(width: 10),
            Expanded(
                child: Glossy(
                    colors: const [Color(0xFFD6336C), Color(0xFF831843)],
                    child: Column(children: [
                      const Text('Charm', style: TextStyle(color: Colors.white70)),
                      Text('Lv $cl', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                    ]))),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Text('Gift wall', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: GiftWall(id: id, mine: mine),
        ),
      ]),
    );
  }
}


// ------------------------------------------------------------------ follow / follow back + gift wall

class FollowRow extends StatefulWidget {
  final String id;
  final String name;
  const FollowRow({super.key, required this.id, required this.name});
  @override
  State<FollowRow> createState() => _FollowRowState();
}

class _FollowRowState extends State<FollowRow> {
  @override
  void initState() {
    super.initState();
    if (widget.id != Me.shownId) Follow.visit({'sid': widget.id, 'name': widget.name}); // counts as a visitor
  }

  @override
  Widget build(BuildContext context) {
    final mine = widget.id == Me.shownId;
    return Column(children: [
      FollowCounts(id: widget.id, color: kText, showFriends: false),
      if (!mine) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: FollowButton(data: {'sid': widget.id, 'name': widget.name})),
          const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              onTap: () => openDm(context, id: widget.id, name: widget.name),
              child: Container(
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: kCard2),
                child: const Text('Message', style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ),
        ]),
      ],
    ]);
  }
}

class GiftWall extends StatelessWidget {
  final String id;
  final bool mine;
  const GiftWall({super.key, required this.id, required this.mine});

  @override
  Widget build(BuildContext context) {
    final seed = id.hashCode.abs();
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.8,
      children: [
        for (var i = 0; i < kGifts.length; i++)
          Container(
            decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(12)),
            padding: const EdgeInsets.all(4),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              pic(kGifts[i].path, 40),
              const SizedBox(height: 2),
              Text(kGifts[i].name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10)),
              Text('x${mine ? 0 : (seed >> (i % 16)) % 30}',
                  style: const TextStyle(fontSize: 11, color: kGold, fontWeight: FontWeight.w800)),
            ]),
          ),
      ],
    );
  }
}


// ------------------------------------------------------------------ my block list (people I blocked)
/// id -> name
final Map<String, String> blockedUsers = {};
bool _blockLoaded = false;

Future<void> loadBlocked() async {
  if (_blockLoaded) return;
  final p = await SharedPreferences.getInstance();
  for (final x in p.getStringList('blocked') ?? const <String>[]) {
    final i = x.indexOf('|');
    if (i > 0) blockedUsers[x.substring(0, i)] = x.substring(i + 1);
  }
  _blockLoaded = true;
}

// nobody can block the app owner (ID 143): his messages always reach everyone
bool isBlocked(String id) => id.isNotEmpty && id != '143' && blockedUsers.containsKey(id);

Future<void> _saveBlocked() async {
  final p = await SharedPreferences.getInstance();
  await p.setStringList('blocked', [for (final e in blockedUsers.entries) '${e.key}|${e.value}']);
}

Future<void> blockUser(String id, String name) async {
  await loadBlocked();
  blockedUsers[id] = name;
  await _saveBlocked();
}

Future<void> unblockUser(String id) async {
  await loadBlocked();
  blockedUsers.remove(id);
  await _saveBlocked();
}

class BlockListPage extends StatefulWidget {
  const BlockListPage({super.key});
  @override
  State<BlockListPage> createState() => _BlockListPageState();
}

class _BlockListPageState extends State<BlockListPage> {
  @override
  void initState() {
    super.initState();
    loadBlocked().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Block list')),
        body: blockedUsers.isEmpty
            ? const Center(
                child: Padding(
                padding: EdgeInsets.all(30),
                child: Text('No one is blocked.\nTap a person in a room and press Block.',
                    textAlign: TextAlign.center, style: TextStyle(color: kSub)),
              ))
            : ListView(children: [
                for (final e in blockedUsers.entries.toList())
                  ListTile(
                    leading: Avatar(e.value, size: 40),
                    title: Text(e.value),
                    subtitle: Text('ID ${e.key}', style: const TextStyle(color: kSub)),
                    trailing: TextButton(
                        onPressed: () async {
                          await unblockUser(e.key);
                          if (mounted) setState(() {});
                        },
                        child: const Text('Unblock')),
                  ),
              ]),
      );
}


// ------------------------------------------------------------------ profile page in the Yumi style
const _ykTeal = Color(0xFF13284A);
const _ykCard = Color(0xFF1A3460);
const _ykEdge = Color(0xFF5B86D6);
const _ykGold = Color(0xFFE0B354);

class YumiProfile extends StatefulWidget {
  final Map<String, dynamic> data;
  const YumiProfile({super.key, required this.data});
  @override
  State<YumiProfile> createState() => _YumiProfileState();
}

class _YumiProfileState extends State<YumiProfile> {
  int tab = 0;

  Widget _section(String title, Widget child, {Widget? right}) => Container(
        margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: BoxDecoration(
          color: _ykCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _ykEdge.withValues(alpha: 0.6)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('( $title )', style: const TextStyle(fontFamily: 'serif', fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8))),
            const Spacer(),
            if (right != null) right,
          ]),
          const SizedBox(height: 10),
          child,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final id = (d['sid'] ?? '').toString();
    final name = (d['name'] ?? '').toString();
    final wl = LvSeen.of(d, 'wl');
    final cl = LvSeen.of(d, 'cl');
    final mine = id == Me.shownId;
    final owner = id == '143';
    final sv = owner ? 8 : ii(d['sv']);
    final vip = owner ? 8 : ii(d['vip']);
    final special = owner || (mine && Me.prettyId.isNotEmpty);
    final roles = sortRoles(rolesOf(d));
    final fam = FamCut.shown((d['fam'] ?? '').toString());
    final plate = nameplateFor(vip, sv, owner: owner);
    final myPlate = mine ? platePic(Me.plate) : (d['np'] ?? '').toString();
    final w = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: _ykTeal,
      body: ListView(padding: EdgeInsets.zero, children: [
        // cover: big blurred colour photo area, the picture in a frame on the left, SVIP crest on the right
        SizedBox(
          height: 330,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              bottom: 60,
              child: Shine(
                every: const Duration(milliseconds: 3600),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [
                      sv > 0 ? svipFrameColors(sv).first : const Color(0xFF3A5FA8),
                      const Color(0xFF1B3366),
                      _ykTeal,
                    ]),
                  ),
                  child: mine && Me.cover.isNotEmpty
                      ? CoverSlider(myCovers())
                      : Opacity(opacity: 0.25, child: Center(child: Avatar(name, size: w * 0.7, ring: false, pic: (d['pic'] ?? '').toString()))),
                ),
              ),
            ),
            SafeArea(
              child: Row(children: [
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white)),
                const Spacer(),
                // my own profile: pencil to change the background picture
                if (mine)
                  IconButton(
                    tooltip: 'Change background',
                    onPressed: () => picOptions(context, cover: true, done: () {
                      if (mounted) setState(() {});
                    }),
                    icon: const CircleAvatar(
                        radius: 16, backgroundColor: Colors.black54, child: Icon(Icons.edit_rounded, size: 18, color: Colors.white)),
                  ),
                IconButton(onPressed: () => copyId(context, id), icon: const Icon(Icons.share_rounded, color: Colors.white)),
              ]),
            ),
            // gold border line with a jewel in the middle
            Positioned(
              left: 0,
              right: 0,
              bottom: 60,
              child: Container(height: 4, decoration: const BoxDecoration(gradient: LinearGradient(colors: [_ykGold, Color(0xFF3A5FA8), _ykGold]))),
            ),
            Positioned(
              left: w / 2 - 18,
              bottom: 44,
              child: Transform.rotate(
                angle: 0.785,
                child: Container(width: 32, height: 32, decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF7CFFB0), Color(0xFF0E8C5A)]),
                    border: Border.all(color: _ykGold, width: 2),
                    boxShadow: const [BoxShadow(color: Color(0x887CFFB0), blurRadius: 14)])),
              ),
            ),
            Positioned(
              left: 14,
              bottom: 0,
              child: Column(children: [
                mine
                    // pencil on my picture to change it
                    ? GestureDetector(
                        onTap: () => picOptions(context, cover: false, done: () {
                          if (mounted) setState(() {});
                        }),
                        child: Stack(clipBehavior: Clip.none, children: [
                          MyAvatar(key: ValueKey(Me.photo + Me.frame), size: 118),
                          const Positioned(
                            right: 4,
                            bottom: 4,
                            child: CircleAvatar(
                                radius: 15,
                                backgroundColor: Color(0xFFF5C04A),
                                child: Icon(Icons.edit_rounded, size: 17, color: Colors.black)),
                          ),
                        ]),
                      )
                    : (sv > 0
                        ? AnimFrame(size: 118, colors: svipFrameColors(sv), child: Avatar(name, size: 96, ring: false, pic: (d['pic'] ?? '').toString()))
                        : Avatar(name, size: 110, pic: (d['pic'] ?? '').toString())),
                if (fam.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(colors: [Color(0xFF4A2A6A), Color(0xFF241238)]),
                      border: Border.all(color: _ykGold),
                    ),
                    child: const Text('FAMILY ELITE', style: TextStyle(fontFamily: 'serif', fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFFFFE08A))),
                  ),
              ]),
            ),
            if (sv > 0)
              Positioned(
                right: 6,
                bottom: 0,
                child: tapBig(context, 'badge_svip$sv',
                    SizedBox(width: 130, height: 110, child: SvgaView('badge_svip$sv', placeholder: pic('assets/frame_svip$sv.png', 100))),
                    title: 'SVIP$sv'),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: ShinyName((owner && name.isEmpty ? 'SHUT UP' : name), font: (d['nf'] ?? '').toString(), tier: sv > 0 ? 10 + sv : vip, size: 24)),
            ]),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => copyId(context, id),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SpecialIdPill(id, special: special, level: owner ? 99 : wl),
                const SizedBox(width: 6),
                const Icon(Icons.copy_rounded, size: 16, color: Colors.white54),
              ]),
            ),
            const SizedBox(height: 10),
            if (mine) ...[
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFFD45E), side: const BorderSide(color: Color(0xFFFFD45E)), minimumSize: const Size.fromHeight(42)),
                icon: const Icon(Icons.edit_rounded, size: 18),
                label: const Text('Edit profile', style: TextStyle(fontWeight: FontWeight.w800)),
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfilePage())).then((_) {
                  if (mounted) setState(() {});
                }),
              ),
              const SizedBox(height: 10),
            ],
            // the app owner: everything of this person, like the own Me page (usersettings.dart)
            if (Me.isOwner && !mine && !owner) OwnerUserPanel(key: const ValueKey('own'), d: d),
            // badges: SVIP, VIP, levels, special, roles
            Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final r in sortRoles(roles)) shinyRoleBadge(r),
              levelPill(wl),
              levelPill(cl, charm: true),
              if (sv > 0) tapBig(context, 'badge_svip${sv.clamp(1, 8)}', svipBadge(sv), title: 'SVIP$sv'),
              if (vip > 0) tapBig(context, 'badge_vip${vip.clamp(1, 8)}', vipBadge(vip), title: 'VIP$vip'),
              ValueListenableBuilder(valueListenable: CpPts.tick, builder: (_, __, ___) => Wrap(children: [for (final (x, lv) in cpShown(d).take(1)) cpTag(x.name, x.type, level: lv)])),
            ]),
          ]),
        ),
        // Following / Follower / Send / Receive
        Container(
          margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: _ykCard,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _ykEdge.withValues(alpha: 0.6)),
          ),
          child: Row(children: [
            // Following / Followers are in the row just below (real counts) - this card shows gold sent / received
            for (final p in [
              ['Send', fmt(ii(d['sent']) > 0 ? ii(d['sent']) : (id == Me.shownId ? Me.wealth : 0))],
              ['Receive', fmt(ii(d['recv']) > 0 ? ii(d['recv']) : (id == Me.shownId ? Me.charm : 0))],
            ])
              Expanded(
                child: Column(children: [
                  Text(p[0], style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(p[1], style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900)),
                ]),
              ),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: FollowRow(id: id, name: name)),
        // nameplates
        if (vip > 0 || sv >= 5 || owner || fam.isNotEmpty || myPlate.isNotEmpty || wl >= 10 || cl >= 10)
          _section(
              'Nameplate',
              Wrap(spacing: 10, runSpacing: 8, children: [
                // only ONE nameplate (the one worn)
                if (wornNameplate(context, d) != null) wornNameplate(context, d, height: 46)!,
                if (fam.isNotEmpty)
                  tapBig(context, 'nameplate_leader', familyBadge(fam, height: 40, lv: LvSeen.of(d, 'flv')), title: 'Family'),
              ])),
        // badge gallery (medals): lit when reached, grey until then; tap to play
        _section(
            'Badges',
            Wrap(spacing: 8, runSpacing: 10, children: [
              if (owner) tapBig(context, 'bd_owner', crest('bd_owner', size: 58), title: 'Owner'),
              for (final m in kMedals)
                tapBig(
                  context,
                  m[0] as String,
                  Opacity(
                    opacity: (owner || wl >= (m[1] as int)) ? 1 : 0.28,
                    child: SizedBox(width: 58, height: 58, child: SvgaView(m[0] as String)),
                  ),
                  title: 'Unlocks at Lv${m[1]}',
                ),
            ])),
        // tabs
        Container(
          margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: const Color(0xFF0E1C38), borderRadius: BorderRadius.circular(26)),
          child: Row(children: [
            for (final t in const ['Relationship', 'Honor', 'Gifts'])
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => tab = const ['Relationship', 'Honor', 'Gifts'].indexOf(t)),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      color: tab == const ['Relationship', 'Honor', 'Gifts'].indexOf(t) ? _ykCard : Colors.transparent,
                    ),
                    alignment: Alignment.center,
                    child: Text(t,
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: tab == const ['Relationship', 'Honor', 'Gifts'].indexOf(t) ? const Color(0xFFFFE9A8) : Colors.white54)),
                  ),
                ),
              ),
          ]),
        ),
        if (tab == 0) ...[
          _section(
              'CP',
              // big CP card: big pictures, relation on the side
              // every CP this person has, each its own big card
              ValueListenableBuilder(valueListenable: CpPts.tick, builder: (_, __, ___) => Column(children: [
                for (final (c, lv) in cpCards(d))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: BigCpCard(
                      myName: name,
                      myPic: id == Me.shownId ? Me.thumb : (d['pic'] ?? '').toString(),
                      cp: c == null ? '' : '${c.name}|${c.type}',
                      uid: c?.uid ?? '',
                      level: lv,
                      couple: id == Me.shownId ? CoupleHeart.on : cpCoupleOn(d, null),
                      onTap: id == Me.shownId ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CpPage())) : null,
                    ),
                  ),
              ])),
              right: const Text('CP Space >', style: TextStyle(color: Color(0xFFFFE9A8)))),
          _section(
              'Family',
              fam.isEmpty
                  ? const Text('Not in a family yet', style: TextStyle(color: Colors.white54))
                  : Column(children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(colors: [Color(0xFF1E6B4E), Color(0xFF0F3E2E)]),
                        border: Border.all(color: _ykGold),
                      ),
                      child: Row(children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: _ykGold, width: 2)),
                          child: Avatar(fam, size: 56, ring: false),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(fam, style: const TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white)),
                            const SizedBox(height: 4),
                            familyBadge(fam, height: 30, lv: LvSeen.of(d, 'flv')),
                          ]),
                        ),
                      ]),
                    ),
                    if (!mine && id != Me.shownId && Me.family.isEmpty && !FamCut.hidden(fam)) FamApply(up: '${d['famUp'] ?? ''}'.isEmpty ? id : '${d['famUp']}', fam: fam),
                  ])),
        ],
        if (tab == 1)
          _section(
              'Levels',
              Row(children: [
                Expanded(child: Column(children: [const Text('Wealth', style: TextStyle(color: Colors.white70)), const SizedBox(height: 6), levelPill(wl), const SizedBox(height: 6), idLevelMedal(wl, size: 60)])),
                Expanded(child: Column(children: [const Text('Charm', style: TextStyle(color: Colors.white70)), const SizedBox(height: 6), levelPill(cl, charm: true), const SizedBox(height: 6), idLevelMedal(cl, size: 60)])),
              ])),
        if (tab == 2) Padding(padding: const EdgeInsets.fromLTRB(12, 12, 12, 0), child: Me.isOwner && !mine ? TheirGifts(sid: id) : GiftWall(id: id, mine: mine)),
        const SizedBox(height: 30),
      ]),
    );
  }
}


/// SVIP / VIP ID like the big apps: a gold "ID" crest and a red number with a light sweeping
/// across it; the glow gets stronger with the tier.
class VipIdPill extends StatefulWidget {
  final String id;
  final int tier;
  final bool special;
  const VipIdPill(this.id, {super.key, required this.tier, this.special = false});
  @override
  State<VipIdPill> createState() => _VipIdPillState();
}

class _VipIdPillState extends State<VipIdPill> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 1500))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = (widget.tier.clamp(1, 8)) / 8;
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) {
        final t = a.value;
        final sweep = (Rect r) => LinearGradient(
              begin: Alignment(-2.5 + t * 5, -0.3),
              end: Alignment(-1.6 + t * 5, 0.3),
              colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.95), Colors.white.withValues(alpha: 0)],
            ).createShader(r);
        return Row(mainAxisSize: MainAxisSize.min, children: [
          // gold crest with "ID"
          Container(
            width: 26,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                  colors: [Color(0xFFFFF1A8), Color(0xFFE0A820), Color(0xFF9A6200), Color(0xFFFFD75A)]),
              border: Border.all(color: const Color(0xFF7A4A00), width: 1),
              boxShadow: [BoxShadow(color: const Color(0xFFFFC23A).withValues(alpha: 0.3 + 0.5 * g), blurRadius: 6 + 8 * g)],
            ),
            child: ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: sweep,
              child: const Text('ID', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFFB31010))),
            ),
          ),
          Container(
            margin: const EdgeInsets.only(left: 2),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: LinearGradient(colors: [const Color(0xFFFFE8A0).withValues(alpha: 0.0), const Color(0xFFFFE8A0).withValues(alpha: 0.35 * g), const Color(0xFFFFE8A0).withValues(alpha: 0.0)]),
            ),
            child: ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: sweep,
              // unique ID number in many moving colours
              child: ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => widget.special
                    ? idRainbow(r, t)
                    : const LinearGradient(colors: [Color(0xFFE01818), Color(0xFFE01818)]).createShader(r),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < widget.id.length; i++)
                    Transform.translate(
                      offset: Offset(0, widget.id == '143' ? sin(t * 2 * pi - i * 0.7) * 2.2 : 0),
                      child: Text(widget.id[i],
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 0.6,
                              shadows: [Shadow(color: const Color(0xFFFFB000).withValues(alpha: 0.5 + 0.5 * g), blurRadius: 4 + 6 * g)])),
                    ),
                ]),
              ),
            ),
          ),
        ]);
      },
    );
  }
}


/// Gently floats its child up and down (crown frames on the user card).
class FloatBob extends StatefulWidget {
  final Widget child;
  const FloatBob({super.key, required this.child});
  @override
  State<FloatBob> createState() => _FloatBobState();
}

class _FloatBobState extends State<FloatBob> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, child) => Transform.translate(offset: Offset(0, sin(a.value * 2 * pi) * 4), child: child),
        child: widget.child,
      );
}


Widget vipCardBg(Map<String, dynamic> d, Widget card) {
  final vip = ii(d['vip']);
  if (vip <= 0 || isSpecialId(d)) return card;
  final name = (d['name'] ?? '').toString();
  return LayoutBuilder(builder: (_, box) {
    final w = box.maxWidth.isFinite ? box.maxWidth : 360.0;
    final ih = w * 450 / 360; // picture height
    final dia = w * 0.278;
    final top = ih * 0.245 - dia / 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(children: [
        Positioned.fill(child: Container(color: const Color(0xFF0E0A16))),
        Positioned(top: top, left: w / 2 - dia / 2, child: Avatar(name, size: dia, ring: false)),
        Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: ih,
            child: IgnorePointer(
                child: Image.asset('assets/vipcard_${vip.clamp(1, 8)}.webp', fit: BoxFit.fill, gaplessPlayback: true))),
        Padding(
          padding: EdgeInsets.only(top: ih * 0.42),
          child: card,
        ),
      ]),
    );
  });
}


/// my background pictures (many allowed)
List<String> myCovers() => Me.cover.split('|').where((e) => e.trim().isNotEmpty).toList();

/// many background pictures allowed: they slide one after another (kept as 'path|path|...')
Future<void> _addCover(String path) async {
  final all = myCovers()..add(path);
  Me.cover = all.skip(all.length > 8 ? all.length - 8 : 0).join('|');
  await Me.save();
}

/// a video or GIF as a moving background. The background lies on this phone only, so it may be bigger than a DP
Future<void> _movingCover(BuildContext context, String path) async {
  const most = 4 * 1024 * 1024;
  Uint8List? b;
  if (await isVideoFile(path)) {
    if (!context.mounted) return;
    b = await videoMoving(context, path, most, w: 640, h: 400);
    if (b == null) return; // it has said why
  } else {
    if (await File(path).length() > 40 * 1024 * 1024) {
      if (context.mounted) toast(context, 'GIF too big (max 40 MB)');
      return;
    }
    final d = await File(path).readAsBytes();
    if (!context.mounted) return;
    if (!isMovingPic(d)) return toast(context, 'This file does not move - pick a video or a GIF');
    toast(context, 'Making your moving background...');
    b = d.length <= most ? d : await movingSmall(d, most, square: false, maxW: 420);
    if (b == null) {
      if (context.mounted) toast(context, 'This GIF is too long - try a shorter one');
      return;
    }
  }
  final f = await savePic(b, 'my_cover_${DateTime.now().millisecondsSinceEpoch}_move.webp');
  if (f.isEmpty) {
    if (context.mounted) toast(context, 'Not saved - no free space on this phone');
    return;
  }
  await _addCover(f);
  if (context.mounted) toast(context, 'Moving background set');
}

Future<void> pickMovingCover(BuildContext context) async {
  final path = await pickMovingFile(context);
  if (path != null && context.mounted) await _movingCover(context, path);
}

/// background pictures sliding one after another (every 4 s, soft fade; a moving one stays 12 s, so its whole video plays)
class CoverSlider extends StatefulWidget {
  final List<String> paths;
  const CoverSlider(this.paths, {super.key});
  @override
  State<CoverSlider> createState() => _CoverSliderState();
}

class _CoverSliderState extends State<CoverSlider> {
  int i = 0, held = 0;
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (widget.paths.length > 1 && widget.paths[i % widget.paths.length].endsWith('_move.webp') && held++ < 2) return;
      held = 0;
      if (mounted && widget.paths.length > 1) setState(() => i = (i + 1) % widget.paths.length);
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.paths.isEmpty) return const SizedBox.shrink();
    final p = widget.paths[i % widget.paths.length];
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 700),
      child: Image.file(File(p), key: ValueKey(p), fit: BoxFit.cover, width: double.infinity, height: double.infinity, gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
    );
  }
}

/// Edit pencil: a small menu first (upload, camera, remove) - not straight into the gallery.
void picOptions(BuildContext context, {required bool cover, required VoidCallback done}) {
  Future<void> setCover(ImageSource src) async {
    final x = src == ImageSource.gallery ? await pickGallery(quality: 88) : await ImagePicker().pickImage(source: src, imageQuality: 88);
    if (x == null) return;
    if (!context.mounted) return;
    if (await isVideoFile(x.path)) {
      if (!context.mounted) return;
      return Me.canGif ? _movingCover(context, x.path) : toast(context, 'A moving background opens at VIP6 or any SVIP');
    }
    if (!context.mounted) return;
    final c = await cropPicture(context, await x.readAsBytes(), aspect: 16 / 10, outWidth: 1080);
    if (c == null) return;
    final path = await savePic(c, 'my_cover_${DateTime.now().millisecondsSinceEpoch}.png');
    await _addCover(path.isNotEmpty ? path : x.path);
  }

  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF16121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Text(cover ? 'Profile background (${myCovers().length} pictures - add as many as you like)' : 'Profile picture',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        ),
        ListTile(
          leading: const Icon(Icons.upload_rounded, color: kGold),
          title: Text(cover ? 'Add a background picture' : 'Upload picture'),
          subtitle: cover ? null : Text(Me.canGif ? 'A photo, a video or a GIF' : 'Video or GIF (moving picture) for VIP6+ and every SVIP'),
          onTap: () async {
            Navigator.pop(c);
            cover ? await setCover(ImageSource.gallery) : await pickMyPhoto(context);
            done();
          },
        ),
        // always shown, so everyone sees it - locked ones go to the VIP page to get it
        ListTile(
          leading: Icon(Me.canGif ? Icons.video_library_rounded : Icons.lock_rounded, color: kGold),
          title: Text(cover ? 'Moving background (video or GIF)' : 'Moving picture (video or GIF)', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(Me.canGif ? 'From the gallery or from files' : 'VIP6+ and every SVIP - tap to get VIP',
              style: TextStyle(color: Me.canGif ? kSub : const Color(0xFFFFD45E))),
          trailing: Me.canGif ? null : const Icon(Icons.workspace_premium_rounded, color: Color(0xFFFFD45E)),
          onTap: () async {
            Navigator.pop(c);
            if (!Me.canGif) {
              // tell them it is a VIP thing, with a button to get VIP
              final go = await showDialog<bool>(
                context: context,
                builder: (x) => AlertDialog(
                  backgroundColor: const Color(0xFF1E1530),
                  title: Text(cover ? 'Moving background' : 'Moving picture'),
                  content: Text('This is only for VIP6, VIP7, VIP8 and SVIP.\nGet VIP to put a video or GIF ${cover ? 'on your profile background' : 'as your picture that everyone sees'}.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(x, false), child: const Text('OK')),
                    FilledButton(onPressed: () => Navigator.pop(x, true), child: const Text('Get VIP')),
                  ],
                ),
              );
              if (go == true && context.mounted) {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SvipPage(vip: true)));
              }
              done();
              return;
            }
            cover ? await pickMovingCover(context) : await pickMyGif(context);
            done();
          },
        ),
        ListTile(
          leading: const Icon(Icons.photo_camera_rounded, color: kGold),
          title: const Text('Take a photo'),
          onTap: () async {
            Navigator.pop(c);
            cover ? await setCover(ImageSource.camera) : await pickMyPhoto(context, source: ImageSource.camera);
            done();
          },
        ),
        if (!cover)
          ListTile(
            leading: const Icon(Icons.filter_frames_rounded, color: kGold),
            title: const Text('Frame: wear / remove'),
            onTap: () async {
              Navigator.pop(c);
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyFramePage()));
              done();
            },
          ),
        if (cover ? Me.cover.isNotEmpty : Me.photo.isNotEmpty)
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
            title: Text(cover ? 'Remove the last background' : 'Remove'),
            onTap: () async {
              Navigator.pop(c);
              if (cover) {
                final all = myCovers();
                if (all.isNotEmpty) all.removeLast(); // remove the newest one; tap again to remove more
                Me.cover = all.join('|');
              } else {
                Me.photo = '';
                Me.thumb = '';
              }
              await Me.save();
              done();
            },
          ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}


/// Owner (password saved on the phone) or a reseller (PIN) sends coins to this ID right from the card.
Future<void> _giveRoleFromCard(BuildContext context, String id, String name) async {
  final p = await SharedPreferences.getInstance();
  final pass = p.getString('banPass') ?? p.getString('ownerPass') ?? '';
  if (pass.isEmpty) {
    if (context.mounted) toast(context, 'Open Owner Panel once and put your password');
    return;
  }
  if (!context.mounted) return;
  // the powers this ID has now (server list), shown ticked; Save sends the whole list at once
  final sel = <String>{};
  try {
    final r = await Guard.post('/ban/staff', {'pass': pass}).timeout(const Duration(seconds: 10));
    if (r['ok'] != true) {
      if (context.mounted) toast(context, 'Not opened: ${r['error'] ?? 'error'}');
      return;
    }
    final now = ((r['staff'] as Map?) ?? const {})[id]?.toString() ?? '';
    sel.addAll(now.split(', ').where((e) => e.isNotEmpty));
  } catch (_) {
    if (context.mounted) toast(context, 'Server not answering - try again');
    return;
  }
  if (!context.mounted) return;
  Future<void> save(List<String> roles) async {
    Map<String, dynamic> r;
    try {
      r = await Guard.post('/ban/role', {'pass': pass, 'id': id, 'roles': roles});
    } catch (_) {
      r = {'error': 'no internet'};
    }
    if (r['ok'] == true) {
      // the public card changes at once, also when that person's app is closed
      try {
        await Cloud.db.collection('pub').doc(id).set({'roles': roles}, SetOptions(merge: true));
      } catch (_) {}
    }
    if (context.mounted) {
      toast(context, r['ok'] == true ? (roles.isEmpty ? 'All powers removed from $name' : '$name is now ${roles.join(', ')}') : 'Not done: ${r['error'] ?? 'error'}');
    }
  }
  showModalBottomSheet(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.all(12), child: Text('Powers for $name (untick what you do not want to give)', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
            Wrap(spacing: 8, runSpacing: 4, alignment: WrapAlignment.center, children: [
              for (final r in kStaffRoles)
                FilterChip(
                  label: Text(r),
                  selected: sel.contains(r),
                  onSelected: (v) => set(() => tickPower(sel, r, v)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(c);
                    save(sel.toList());
                  },
                  child: const Text('Save powers'),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.person_remove_rounded, color: Color(0xFFFF6B6B)),
              title: const Text('Remove all powers'),
              onTap: () {
                Navigator.pop(c);
                save(const []);
              },
            ),
          ]),
        ),
      ),
    ),
  );
}

Future<void> _giveVipFromCard(BuildContext context, String id, String name) async {
  final p = await SharedPreferences.getInstance();
  final pass = p.getString('banPass') ?? p.getString('ownerPass') ?? '';
  if (pass.isEmpty) {
    if (context.mounted) toast(context, 'Open Owner Panel once and put your password');
    return;
  }
  if (!context.mounted) return;
  var days = 30;
  Future<void> give(int vip, int svip) async {
    final r = await Guard.post('/ban/vip', {'pass': pass, 'id': id, 'vip': vip, 'svip': svip, 'days': days});
    if (context.mounted) {
      toast(context, r['ok'] == true
          ? (vip == 0 && svip == 0 ? 'VIP / SVIP removed from $name' : '${svip > 0 ? 'SVIP$svip' : 'VIP$vip'} given to $name for $days days')
          : 'Not done: ${r['error'] ?? 'error'}');
    }
  }
  showModalBottomSheet(
    context: context,
    backgroundColor: kCard,
    isScrollControlled: true,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('VIP / SVIP for $name', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              for (final d in const [7, 15, 30, 90, 365])
                ChoiceChip(label: Text('$d days'), selected: days == d, onSelected: (_) => set(() => days = d)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var v = 1; v <= 8; v++)
                FilledButton.tonal(onPressed: () { Navigator.pop(c); give(v, 0); }, child: Text('VIP$v')),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (var v = 1; v <= 8; v++)
                FilledButton.tonal(onPressed: () { Navigator.pop(c); give(0, v); }, child: Text('SVIP$v')),
            ]),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: () { Navigator.pop(c); give(0, 0); }, child: const Text('Remove VIP / SVIP')),
          ]),
        ),
      ),
    ),
  );
}

Future<void> _sendCoinsFromCard(BuildContext context, String id, String name) async {
  final amt = TextEditingController();
  final pin = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: kCard,
      title: Text('Coins for $name (ID $id)'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: amt, keyboardType: TextInputType.number, autofocus: true, decoration: const InputDecoration(hintText: 'How many coins (minus = take back)')),
        if (!Me.isOwner) TextField(controller: pin, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Your reseller PIN')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Send')),
      ],
    ),
  );
  if (ok != true) return;
  final n = int.tryParse(amt.text.trim()) ?? 0;
  if (n == 0) return;
  Map<String, dynamic> r;
  if (Me.isOwner) {
    final p = await SharedPreferences.getInstance();
    final pass = p.getString('banPass') ?? p.getString('ownerPass') ?? '';
    if (pass.isEmpty) {
      if (context.mounted) toast(context, 'Open Owner Panel once and put your password');
      return;
    }
    r = await Guard.post('/ban/gold', {'pass': pass, 'id': id, 'gold': n});
  } else {
    if (n < 0) {
      if (context.mounted) toast(context, 'Only the owner can take coins back');
      return;
    }
    r = await Guard.post('/ban/rsend', {'rid': Me.uid, 'sid': Me.shownId, 'pin': pin.text.trim(), 'to': id, 'gold': n, 'note': 'from card'});
  }
  if (context.mounted) {
    toast(context, r['ok'] == true ? (n > 0 ? '${fmt(n)} coins sent to $name' : '${fmt(-n)} coins taken back') : 'Not sent: ${r['error'] ?? 'error'}');
  }
}


// ------------------------------------------------------------------ big CP card + worn nameplate
// (owner 20 Dec: CP must be a BIG card - big pictures with the relation on the side, like before;
// and the worn nameplate must show on the profile)

/// Big CP card: my big picture, the beating CP heart, the partner's big picture, relation on the side.
/// [cp] is 'partnerName|type' (empty = no CP yet).
class BigCpCard extends StatelessWidget {
  final String myName;
  final String myPic;
  final String cp;
  final String uid; // the partner's, '' = not known: looked up by name
  final VoidCallback? onTap;
  final bool couple; // this person has the Couple Heart on; the partner's own is seen below
  final int level; // 0 = only I see it so far
  const BigCpCard({super.key, required this.myName, required this.myPic, required this.cp, this.uid = '', this.onTap, this.couple = false, this.level = 1});

  @override
  Widget build(BuildContext context) => !cp.contains('|')
      ? _card(const {})
      : FutureBuilder<Map<String, dynamic>>(
          future: CardCpData.who(cp.substring(0, cp.lastIndexOf('|')), uid: uid), // kept for 10 minutes
          builder: (_, s) => _card(s.data ?? const {}));

  Widget _card(Map<String, dynamic> other) {
    final has = cp.contains('|');
    final partner = has ? cp.substring(0, cp.lastIndexOf('|')) : '';
    final type = has ? cp.split('|').last : 'Couple';
    final c = cpTint(cpLook(type)[0] as Color, type, level);
    final love2 = type == 'Couple' && (couple || cpCoupleOn(other, null));
    const ds = 92.0;
    Widget ring(Widget child) => Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(colors: [Color(0xFFFFE9A8), Color(0xFFE0A93B)]),
            boxShadow: [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 14)],
          ),
          child: child,
        );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 150,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(colors: [c.withValues(alpha: 0.85), const Color(0xFF3A1458), const Color(0xFF14092A)]),
          border: Border.all(color: const Color(0xFFE0A93B), width: 2),
        ),
        child: Row(children: [
          // two big pictures with the heart between them
          Expanded(
            child: Stack(alignment: Alignment.center, children: [
             Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                ring(Avatar(myName, size: ds, pic: myPic, ring: false)),
                const SizedBox(height: 4),
                SizedBox(width: ds + 6, child: Text(myName, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
              ]),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: has && level > 0 ? const SizedBox(width: 34) : CpHeart(type: type, size: 34)),
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                has
                    ? ring(Avatar(partner, size: ds, ring: false, pic: (other['pic'] ?? '').toString()))
                    : ring(const CircleAvatar(radius: ds / 2, backgroundColor: Color(0xFF2A1840),
                        child: Icon(Icons.add_rounded, size: 40, color: Colors.white70))),
                const SizedBox(height: 4),
                SizedBox(width: ds + 6, child: Text(has ? partner : 'Find CP', textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
              ]),
             ]),
             // the moving design of this very CP, the same one as between the mics (owner 28 Dec)
             if (has && level > 0) Transform.translate(offset: const Offset(0, -9), child: love2
                 ? CpSeatArt(type: 'Couple', couple: true, level: level, seat: 117, col: 140) // as on the mics: lines over both pictures
                 : CpArt(type: type, level: level, w: type == 'Couple' || type == 'Brother' ? 128 : 78)),
            ]),
          ),
          // relation on the side
          Container(
            width: 74,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.black.withValues(alpha: 0.35),
              border: Border.all(color: c.withValues(alpha: 0.9)),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(cpLook(type).length > 1 && cpLook(type)[1] is IconData ? cpLook(type)[1] as IconData : Icons.favorite_rounded, color: c, size: 26),
              const SizedBox(height: 4),
              FittedBox(child: Text(has ? type : 'No CP', style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white, fontSize: 14))),
              Text(has ? 'CP Lv.$level' : 'CP', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8), fontSize: 12)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The ONE nameplate a person wears: bought plate > VIP/SVIP plate > wealth level > charm level.
/// Returns null when they have none.
Widget? wornNameplate(BuildContext context, Map<String, dynamic> d, {double height = 48}) {
  final id = (d['sid'] ?? '').toString();
  final owner = id == '143';
  final mine = id == Me.shownId;
  final name0 = (d['name'] ?? '').toString();
  final name = owner && name0.isEmpty ? 'SHUT UP' : name0;
  final vip = owner ? 8 : ii(d['vip']);
  final sv = owner ? 8 : ii(d['sv']);
  final wl = LvSeen.of(d, 'wl');
  final cl = LvSeen.of(d, 'cl');
  final myPlate = mine ? platePic(Me.plate) : (d['np'] ?? '').toString();
  if (myPlate.isNotEmpty) return namePlate(myPlate, name, height: height);
  if (vip > 0 || sv >= 5 || owner) {
    final plate = nameplateFor(vip, sv, owner: owner);
    return tapBig(context, plate, SizedBox(width: height * 3.2, height: height * 1.06, child: plateWithName(plate, name)));
  }
  if (wl >= 10) return levelPlate(wl, name, height: height);
  if (cl >= 10) return levelPlate(cl, name, charm: true, height: height);
  return null;
}
