// Shared colours and small widgets.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'pack.dart' show PackPic;
import 'codeentry.dart' show codeEntryIcon;
import 'gifts100.dart' show kMoreGifts;
import 'movdp.dart' show MoveDp;
import 'package:flutter/material.dart';
import 'flavor.dart';

// ------------------------------------------------------------------ colours
// Second: night + gold.  Mehfil: premium royal wine + champagne gold (its own look, not Second's)
const kBg = kVibe ? Color(0xFF07120F) : Color(0xFF0B0A12);
const kCard = kVibe ? Color(0xFF0E1F1A) : Color(0xFF17151F);
const kCard2 = kVibe ? Color(0xFF152C25) : Color(0xFF221E2C);
const kGold = kVibe ? Color(0xFFE9C58E) : Color(0xFFF5C04A);
const kGold2 = kVibe ? Color(0xFFA8784A) : Color(0xFFB8862B);
const kPink = kVibe ? Color(0xFFFF8A2B) : Color(0xFFFF3D7F); // Mehfil has no pink (owner 23 Dec): amber
const kText = Color(0xFFF4F1FA);
const kSub = kVibe ? Color(0xFF9FB7B0) : Color(0xFF9A93AD);

const goldGrad = LinearGradient(
    colors: [Color(0xFFFFE08A), kGold, kGold2],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight);

final rnd = Random();

const kNames = ['Ayesha', 'Zara', 'Hina', 'Sana', 'Ali', 'Bilal', 'Usman', 'Maryam', 'Noor', 'Hamza', 'Iqra', 'Saad'];
const kFlags = ['PK', 'AE', 'SA', 'EG', 'IN', 'GB'];

// ------------------------------------------------------------------ small widgets
class GoldText extends StatelessWidget {
  final String text;
  final double size;
  const GoldText(this.text, {super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => goldGrad.createShader(r),
      child: Text(text,
          style: TextStyle(
              fontSize: size, fontWeight: FontWeight.w900, color: Colors.white, letterSpacing: 1.2)),
    );
  }
}

class GoldButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final double height;
  const GoldButton(this.text, {super.key, required this.onTap, this.height = 52});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: goldGrad,
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: const [BoxShadow(color: Color(0x66F5C04A), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: Text(text,
            style: const TextStyle(color: Color(0xFF2A1A00), fontWeight: FontWeight.w800, fontSize: 16)),
      ),
    );
  }
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  final bool ring;
  final int seed;
  final String pic; // small picture (base64) the person shared; empty = first letter
  const Avatar(this.name, {super.key, this.size = 44, this.ring = true, this.seed = 0, this.pic = ''});

  @override
  Widget build(BuildContext context) {
    final b = picBytes(pic);
    // the moving picture is still on its way: starts to move by itself when it is there
    if (b != null && MoveDp.idOf(b).isNotEmpty) return ValueListenableBuilder<int>(valueListenable: MoveDp.tick, builder: (_, __, ___) => _face());
    return _face();
  }

  Widget _face() {
    final c = Colors.primaries[(name.hashCode + seed).abs() % Colors.primaries.length];
    final bytes = picBytes(pic);
    final letter = _letter(c);
    final inner = bytes != null
        ? ClipOval(child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true,
            // still pictures are opened only as big as they show (moving ones stay as they are)
            cacheWidth: bytes[0] == 0xFF ? pxFor(size, 1.5) : null,
            errorBuilder: (_, __, ___) => letter, // a broken picture shows the letter
            filterQuality: FilterQuality.medium, isAntiAlias: true))
        : letter;
    if (!ring) return inner;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: goldGrad),
      child: inner,
    );
  }

  /// no picture: the first letter - and a person sign while the name is still loading (owner 26 Dec: never "?")
  Widget _letter(MaterialColor c) => Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [c.shade300, c.shade800]),
      ),
      child: name.trim().isEmpty || name.trim() == '?'
          ? Icon(Icons.person_rounded, size: size * 0.62, color: Colors.white)
          : Text(name.trim().characters.first.toUpperCase(),
              style: TextStyle(fontSize: size * 0.42, fontWeight: FontWeight.w800, color: Colors.white)),
    );
}

/// how many real pixels a picture of [size] needs (null = leave it as it is)
int? pxFor(double size, double more) {
  if (!size.isFinite || size <= 0) return null;
  final r = ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 3;
  // steps of 32, so the same picture in nearly the same size is kept only once
  return ((size * r * more / 32).ceil() * 32).clamp(64, 2048);
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
    );
  }
}

void soon(BuildContext c, String what) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(
      backgroundColor: kCard2,
      content: Text('$what - coming in the next build', style: const TextStyle(color: kText))));
}


class Gift {
  final String name;
  final String pic; // asset file
  final int _price;
  int get price => _price * kCoinX; // VIBE WORLD coins are 10x the number
  final String tab; // Popular, Lucky, Couple, Relation, SVIP
  const Gift(this.name, this.pic, this._price, [this.tab = 'Popular']);
  String get path => pic.startsWith('lk_') ? 'assets/still_$pic.webp' : pic.startsWith('cp_') ? 'assets/$pic.webp' : pic.endsWith('.gif') ? 'assets/$pic' : 'assets/$pic.png';
}

// + 100 more 3D gifts with their own shows (lib/gifts100.dart), 4 coins up to 1,000,000
/// owner 28 Dec: gifts that are only a picture (a gleam or a slide is no animation) and the second one of a pair (Rainbow Macaw next to
/// Parrot, the still yachts next to Royal Yacht) are out of the gift list. Names, pictures and shows stay: old lines, received
/// gifts and people with an older app still show them. To bring one back: take its name out here.
const kGoneGifts = {
  // one still picture
  'Peacock Feather', 'Lucky Clover', 'Lucky Bell', 'Lucky Moon', 'Lucky Diamond', 'Lucky Orb', 'Magic Lamp', 'Royal Chariot',
  // the second one of a pair: the same thing with a real animation is in the list (they stay entries in the Store)
  'Rainbow Macaw', 'Paper Plane', 'Golden Fire Tiger', 'Red Helicopter', 'Flame Supercar', 'White Pearl Limo', 'Gold Storm Jeep',
  'Crown King Car', 'Thunder Hypercar', 'Silver Classic Car', 'Little Yacht', 'Lucky Yacht', 'Silver Yacht', 'Royal Mega Yacht',
  // a still picture with a gleam running over it
  'Lion Cub', 'Lucky Cub', 'Golden Lion', 'Lucky Lion', 'Lion King', 'Baby Dragon', 'Lucky Dragon', 'Fire Dragon', 'Dragon King',
  'Private Jet', 'Lucky Jet', 'Mini Rocket', 'Lucky Rocket', 'Silver Rocket', 'Crown Rocket',
  'Lion Box', 'Panther Box', 'Phoenix Box', 'Dragon Box',
};
final List<Gift> kGifts = [
  for (final g in [...kGiftsBase, ...kMoreGifts]) !kVibe && kGoneGifts.contains(g.name) ? Gift(g.name, g.pic, g.price, 'Old') : g
];

/// gifts made by people (lib/customgift.dart): name -> gift, key -> its picture
final Map<String, Gift> kCustomGift = {};
final Map<String, Uint8List> kCustomGiftPic = {};

const kGiftsBase = [
  // only gifts with a real moving animation are sold (flat / fake-looking ones were taken out)
  // Popular: every gift here has a real moving animation
  // Lucky
  Gift('Royal Treasure', 'fx_chest_icon', 9999, 'Old'),
  // Couple
  Gift('Love Burst', 'fx_hearts_icon', 9999, 'Couple'), // full-room hearts (SVGA)
  // Relation
  Gift('Gold Supercar', 'fx_car_gold_icon', 19999, 'Old'),
  Gift('Ruby Supercar', 'fx_car_ruby_icon', 19999, 'Old'),
  Gift('Royal Yacht', 'svga_yacht_real_icon', 49999, 'Relation'),
  Gift('Rose Yacht', 'svga_yacht_rose_icon', 49999, 'Relation'),
  // his own pictures (26 Dec): cars, tiger, macaw, helicopter, paper plane - full-room shows
  if (!kVibe) Gift('Flame Supercar', 'gx_flame', 150000, 'Luxury'),
  if (!kVibe) Gift('White Pearl Limo', 'gx_pearl', 180000, 'Luxury'),
  if (!kVibe) Gift('Gold Storm Jeep', 'gx_storm', 200000, 'Luxury'),
  if (!kVibe) Gift('Crown King Car', 'gx_king', 400000, 'Luxury'),
  if (!kVibe) Gift('Thunder Hypercar', 'gx_volt', 250000, 'Luxury'),
  if (!kVibe) Gift('Silver Classic Car', 'gx_vintage', 220000, 'Luxury'),
  if (!kVibe) Gift('Paper Plane', 'gx_plane', 2999, 'Popular'),
  if (!kVibe) Gift('Golden Fire Tiger', 'gx_tiger', 350000, 'Luxury'),
  if (!kVibe) Gift('Rainbow Macaw', 'gx_macaw', 14999, 'Popular'),
  if (!kVibe) Gift('Red Helicopter', 'gx_heli', 300000, 'Luxury'),
  // Luxury
  Gift('Fire Lion King', 'ga_lionrun', 59999, 'Luxury'),
  Gift('Ice Lion King', 'fx_lion_ice_icon', 59999, 'Old'),
  Gift('Royal Chariot', 'fx_chariot_gold_icon', 129999, 'Luxury'),
  // old still gifts: not in the shop any more, kept so old chat lines still show
  Gift('Rose', 'gift_rose', 10, 'Old'),
  Gift('Heart', 'gift_heart', 50, 'Old'),
  Gift('Royal Rocket', 'ga_rkt_l', 99999, 'Luxury'),
  Gift('Teddy', 'gift_v_teddy', 520, 'Old'),
  // his moving gifts (yacht, lion, dragon, jet): small -> big -> worldwide (19,999 and up = worldwide banner)
  Gift('Little Yacht', 'ga_yacht_s', 999, 'Popular'),
  Gift('Lion Cub', 'ga_lion_s', 1499, 'Popular'),
  Gift('Baby Dragon', 'ga_dragon_s', 1999, 'Popular'),
  Gift('Silver Yacht', 'ga_yacht_m', 9999, 'Popular'),
  Gift('Golden Lion', 'ga_lion_m', 12999, 'Popular'),
  Gift('Fire Dragon', 'ga_dragon_m', 14999, 'Popular'),
  Gift('Private Jet', 'ga_jet', 29999, 'Luxury'),
  Gift('Royal Mega Yacht', 'ga_yacht_l', 39999, 'Luxury'),
  Gift('Lion King', 'ga_lion_l', 49999, 'Luxury'),
  Gift('Dragon King', 'ga_dragon_l', 66666, 'Luxury'),
  // his moving rockets: small -> big
  Gift('Mini Rocket', 'ga_rkt_s', 2999, 'Popular'),
  Gift('Silver Rocket', 'ga_rkt_m', 19999, 'Luxury'),
  Gift('Crown Rocket', 'ga_rkt_b', 79999, 'Luxury'),
  // his small moving 3D gifts: were Lucky until 28 Dec, now with the ordinary gifts (names stay: old lines look them up)
  Gift('Lucky Yacht', 'ga_yacht_s', 99, 'Popular'),
  Gift('Lucky Cub', 'ga_lion_s', 199, 'Popular'),
  Gift('Lucky Dragon', 'ga_dragon_s', 299, 'Popular'),
  Gift('Lucky Lion', 'ga_lion_m', 499, 'Popular'),
  Gift('Lucky Jet', 'ga_jet', 999, 'Popular'),
  Gift('Lucky Rocket', 'ga_rkt_s', 399, 'Popular'),
  // his moving creature gift boxes: big gifts, worldwide banner (19,999 and up)
  Gift('Lion Box', 'gift_box_lion', 29999),
  Gift('Panther Box', 'gift_box_panther', 39999),
  Gift('Phoenix Box', 'gift_box_phoenix', 49999),
  Gift('Dragon Box', 'gift_box_dragon', 66666),
  // Couple / CP: real moving love gifts (CP itself = Store > CP cards, played from the gift panel's Bag)
  Gift('Love Rose', 'gift_rose', 99, 'Couple'),
  Gift('Love Heart', 'gift_heart', 199, 'Couple'),
  Gift('Teddy Hug', 'gift_v_teddy', 520, 'Couple'),
  Gift('Heart Wings', 'cp_heart_wings', 1314, 'Couple'),
  Gift('Beating Hearts', 'cp_love_beat', 5200, 'Couple'),
];

/// A picture from assets, round-clipped if [round].
Widget pic(String path, double size, {bool round = false, BoxFit fit = BoxFit.contain}) {
  // our live-drawn entries have no picture file: show their moving preview
  if (path.startsWith('assets/code_')) return codeEntryIcon(path.substring(12).replaceAll('.png', ''), size: size);
  if (path.startsWith('assets/cg/')) {
    final b = kCustomGiftPic[path.substring(10, path.length - 4)];
    if (b == null) return Icon(Icons.card_giftcard_rounded, size: size * 0.8, color: kGold);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(size * 0.22), border: Border.all(color: const Color(0xFFFFD45E), width: size > 60 ? 3 : 1.2)),
      child: Image.memory(b, fit: BoxFit.cover, gaplessPlayback: true),
    );
  }
  if (path.startsWith('assets/np3_')) return PackPic(path, width: size, height: size, fit: fit, none: Icon(Icons.image_not_supported, size: size * 0.5, color: kSub));
  final im = Image.asset(path, width: size, height: size, fit: fit,
      cacheWidth: path.endsWith('.png') && fit == BoxFit.contain ? pxFor(size, 1.3) : null, // not bigger in memory than it shows
      errorBuilder: (_, __, ___) => Icon(Icons.image_not_supported, size: size * 0.5, color: kSub));
  return round ? ClipOval(child: im) : im;
}


// decoded small pictures, kept so the chat does not decode them again on every frame
final Map<int, Uint8List?> _picCache = {};
final Map<int, String> _picMove = {}; // light pictures that have a moving one (movdp.dart)
Uint8List? picBytes(String b64) {
  if (b64.length < 40) return null;
  // cheap key (length + start + end): hashing a whole 100 KB picture string on every frame made the room stall
  // (a light DP starts with its hidden id, so more of the start is looked at)
  final k = Object.hash(b64.length, b64.substring(0, min(120, b64.length)), b64.substring(b64.length - 48));
  final mv = _picMove[k];
  if (mv != null) {
    final m = MoveDp.get(mv);
    if (m != null) return m; // its moving picture is on this phone
  }
  if (_picCache.containsKey(k)) return _picCache[k];
  Uint8List? out;
  try {
    out = base64Decode(b64);
  } catch (_) {}
  if (out != null) {
    final id = MoveDp.idOf(out);
    if (id.isNotEmpty) {
      _picMove[k] = id;
      final m = MoveDp.get(id);
      if (m != null) return m;
    }
  }
  if (_picCache.length > 300) _picCache.clear();
  return _picCache[k] = out;
}

/// A small round copy of a picture (about 96 px, JPEG-like size) to share with others in chat, seats and cards.
Future<String> makeThumb(Uint8List data, {int px = 160}) async {
  try {
    final codec = await ui.instantiateImageCodec(data, targetWidth: px, targetHeight: px);
    final f = await codec.getNextFrame();
    final bd = await f.image.toByteData(format: ui.ImageByteFormat.png);
    if (bd == null) return '';
    return base64Encode(bd.buffer.asUint8List());
  } catch (_) {
    return '';
  }
}

/// Save my picture / background inside the app's own folder (kept across updates), return its path.
Future<String> savePic(Uint8List data, String name) async {
  final base = Directory.systemTemp.parent.path;
  for (final dir in ['$base/files/pics', '$base/app_flutter/pics', Directory.systemTemp.path]) {
    try {
      final d = Directory(dir);
      if (!d.existsSync()) d.createSync(recursive: true);
      final f = File('$dir/$name');
      await f.writeAsBytes(data, flush: true);
      if (f.existsSync() && f.lengthSync() > 0) return f.path;
    } catch (_) {}
  }
  return '';
}
