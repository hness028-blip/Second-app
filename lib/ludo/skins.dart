// AFFI Ludo: everything a player can change - dice, tokens, boards, carrom, pool, crowns. All prices are diamonds.
import 'package:flutter/material.dart';

class Skin1 {
  const Skin1(this.id, this.name, this.a, this.b, this.ink, {this.emoji = '', this.price = 0, this.kind = 'basic', this.look = 0});
  final String id, name, emoji; // emoji = a 3D picture from assets/f3d
  final Color a, b, ink;
  final int price;
  final String kind; // basic, craft, event
  final int look; // pattern
}

const _w = Color(0xFFFFFFFF), _k = Color(0xFF1B1B2A);

/// a dice opens with diamonds, or with pieces from the chests (basic 6 pieces, craft 12). Event dice only in their event.
final List<Skin1> kDice = [
  const Skin1('d0', 'Classic', Color(0xFFFFFFFF), Color(0xFFC9D3EA), _k),
  const Skin1('d1', 'Night', Color(0xFF3B4470), Color(0xFF141833), _w, price: 150),
  const Skin1('d2', 'Ruby', Color(0xFFFF5A6E), Color(0xFFA30B24), _w, price: 200),
  const Skin1('d3', 'Emerald', Color(0xFF4BE38A), Color(0xFF07743A), _w, price: 200),
  const Skin1('d4', 'Sapphire', Color(0xFF57A8FF), Color(0xFF0C3FB0), _w, price: 200),
  const Skin1('d5', 'Sunny', Color(0xFFFFE168), Color(0xFFE08A00), _k, price: 200),
  const Skin1('d6', 'Candy', Color(0xFFFF9BD6), Color(0xFFC62A8B), _w, price: 250),
  const Skin1('d7', 'Violet', Color(0xFFB58BFF), Color(0xFF5317B8), _w, price: 250),
  ..._many('b', 'basic', 400, 40, const [
    ('Chai', 'teacup_without_handle', 0xFFE8B27A, 0xFF8A4B1E), ('Mango', 'mango', 0xFFFFD257, 0xFFE07A00), ('Cricket', 'cricket_game', 0xFF7BE07B, 0xFF1C7A33), //
    ('Patang', 'kite', 0xFF7FD6FF, 0xFF1B6FC2), ('Chand', 'crescent_moon', 0xFF5C6BC0, 0xFF1A237E), ('Diya', 'diya_lamp', 0xFFFFB74D, 0xFFB5470B), //
    ('Rose', 'rose', 0xFFFF8A9A, 0xFFB01232), ('Butterfly', 'butterfly', 0xFFB2EBF2, 0xFF00838F), ('Football', 'soccer_ball', 0xFFA5D6A7, 0xFF2E7D32), //
    ('Rocket', 'rocket', 0xFF90A4FF, 0xFF283593), ('Doughnut', 'doughnut', 0xFFFFC1E3, 0xFFAD1457), ('Pizza', 'pizza', 0xFFFFCC80, 0xFFD84315), //
    ('Cherry', 'cherries', 0xFFFFABAB, 0xFFC62828), ('Cactus', 'cactus', 0xFFC5E1A5, 0xFF558B2F), ('Snowman', 'snowman', 0xFFE1F5FE, 0xFF0288D1), //
    ('Guitar', 'guitar', 0xFFFFCCBC, 0xFF6D4C41), ('Bear', 'teddy_bear', 0xFFD7CCC8, 0xFF5D4037), ('Penguin', 'penguin', 0xFFB3E5FC, 0xFF01579B), //
    ('Panda', 'panda', 0xFFEEEEEE, 0xFF37474F), ('Watermelon', 'watermelon', 0xFFB9F6CA, 0xFF1B5E20), ('Star', 'star', 0xFF7E57C2, 0xFF311B92), //
    ('Heart', 'red_heart', 0xFFFFCDD2, 0xFFD50000), ('Clover', 'four_leaf_clover', 0xFFDCEDC8, 0xFF33691E), ('Bell', 'bell', 0xFFFFF59D, 0xFFF57F17), //
  ]),
  ..._many('c', 'craft', 1500, 150, const [
    ('Sher', 'lion', 0xFFFFD180, 0xFFBF360C), ('Cheeta', 'tiger_face', 0xFFFFAB40, 0xFF8D2B00), ('Eagle', 'eagle', 0xFFBCAAA4, 0xFF3E2723), //
    ('Peacock', 'peacock', 0xFF4DD0E1, 0xFF004D66), ('Unicorn', 'unicorn', 0xFFF8BBD0, 0xFF7B1FA2), ('Dragon', 'dragon_face', 0xFF9CCC65, 0xFF1B5E20), //
    ('Shark', 'shark', 0xFF81D4FA, 0xFF0D47A1), ('Octopus', 'octopus', 0xFFF48FB1, 0xFF880E4F), ('Dolphin', 'dolphin', 0xFF80DEEA, 0xFF006064), //
    ('Elephant', 'elephant', 0xFFCFD8DC, 0xFF455A64), ('Camel', 'camel', 0xFFFFE0B2, 0xFFA1662F), ('Horse', 'horse_face', 0xFFD7A574, 0xFF5D2F0E), //
    ('Wolf', 'wolf', 0xFFB0BEC5, 0xFF263238), ('Parrot', 'parrot', 0xFFA5F28A, 0xFF1A7F2E), ('Flamingo', 'flamingo', 0xFFFFC4D6, 0xFFC2185B), //
    ('T-Rex', 't-rex', 0xFFAED581, 0xFF33691E), ('Phoenix', 'phoenix', 0xFFFF8A65, 0xFFB71C1C), ('Scorpion', 'scorpion', 0xFFA1887F, 0xFF3E0E0E), //
    ('Racing', 'racing_car', 0xFFFF7070, 0xFF8E0000), ('Bike', 'motorcycle', 0xFF90A4AE, 0xFF102027), ('Truck', 'articulated_lorry', 0xFFFFD54F, 0xFFC62828), //
    ('Heli', 'helicopter', 0xFF9FA8DA, 0xFF1A237E), ('Jahaz', 'airplane', 0xFFBBDEFB, 0xFF1565C0), ('UFO', 'flying_saucer', 0xFFB388FF, 0xFF1A0050), //
    ('Castle', 'castle', 0xFFD1C4E9, 0xFF4527A0), ('Masjid', 'mosque', 0xFFB2DFDB, 0xFF00695C), ('Volcano', 'volcano', 0xFFFF9E80, 0xFF4E0D00), //
    ('Island', 'desert_island', 0xFF84FFFF, 0xFF00838F), ('Planet', 'ringed_planet', 0xFF9575CD, 0xFF12005E), ('Rainbow', 'rainbow', 0xFFB3E5FC, 0xFF5E35B1), //
    ('Boxing', 'boxing_glove', 0xFFFF8A80, 0xFF9A0007), ('Shield', 'shield', 0xFF90CAF9, 0xFF0D3C78), ('Magic', 'magic_wand', 0xFFCE93D8, 0xFF38006B), //
    ('Crystal', 'crystal_ball', 0xFFD1A3FF, 0xFF4A0072), ('Ghost', 'ghost', 0xFFE8EAF6, 0xFF37306B), ('Skull', 'skull', 0xFFCFCFCF, 0xFF1A1A1A), //
    ('Joker', 'joker', 0xFFFFEB3B, 0xFF6A1B9A), ('Clown', 'clown_face', 0xFFFFCDD2, 0xFF1976D2), ('Robot', 'robot', 0xFF80CBC4, 0xFF004D40), //
    ('Alien', 'alien', 0xFFCCFF90, 0xFF1B3A0A), ('Goblin', 'goblin', 0xFFFF8A80, 0xFF7F0000), ('Pumpkin', 'jack-o-lantern', 0xFFFFB74D, 0xFF4E2600), //
    ('Fireworks', 'fireworks', 0xFF7986CB, 0xFF0A0A3C), ('Dhol', 'long_drum', 0xFFFFCC80, 0xFF8D1B1B), ('Saxophone', 'saxophone', 0xFFFFE082, 0xFF7A4A00), //
    ('Burger', 'hamburger', 0xFFFFE0B2, 0xFF9C4A00), ('Falooda', 'shaved_ice', 0xFFF8BBD0, 0xFF6A1B9A), ('Mithai', 'custard', 0xFFFFF3C4, 0xFFC17900), //
    ('Biryani', 'curry_rice', 0xFFFFE082, 0xFFBF5600), ('Taj', 'crown', 0xFFFFE57F, 0xFF8D5A00), ('Heera', 'gem_stone', 0xFFB3E5FC, 0xFF1A237E), //
    ('Trophy', 'trophy', 0xFFFFF176, 0xFF6D4C00), ('Mehel', 'japanese_castle', 0xFFFFCDD2, 0xFF7B1C2E), ('Jugnu', 'sparkles', 0xFF546E7A, 0xFF0B1B24), //
    ('Bijli', 'high_voltage', 0xFFFFF59D, 0xFF303030), ('Toofan', 'tornado', 0xFFB0BEC5, 0xFF1C313A), ('Lotus', 'lotus', 0xFFF8BBD0, 0xFF00695C), //
    ('Diamond Ring', 'ring', 0xFFE1F5FE, 0xFF4A148C), ('Honey', 'honey_pot', 0xFFFFE082, 0xFFA65A00), ('Turtle', 'turtle', 0xFFC8E6C9, 0xFF2E5D32), //
  ]),
  // two for every event: the first with stones, the second (the best ones) with diamonds
  ..._many('e', 'event', 0, 0, const [
    ('Lava', 'fire', 0xFFFF7043, 0xFF3E0000), ('Lava King', 'volcano', 0xFFFFC400, 0xFF5B0000), //
    ('Ocean', 'water_wave', 0xFF4FC3F7, 0xFF01305C), ('Ocean King', 'spouting_whale', 0xFF18FFFF, 0xFF002B5C), //
    ('Jungle', 'monkey_face', 0xFF9CCC65, 0xFF14401A), ('Jungle King', 'lion_face', 0xFFFFD740, 0xFF1B5E20), //
    ('Space', 'comet', 0xFF7C4DFF, 0xFF0A0030), ('Space King', 'milky_way', 0xFFEA80FC, 0xFF12003B), //
    ('Shahi', 'kimono', 0xFFFF8A80, 0xFF6A0030), ('Shahi Taj', 'crown', 0xFFFFE57F, 0xFF7A0019), //
    ('Ice', 'snowflake', 0xFFE1F5FE, 0xFF0277BD), ('Ice King', 'polar_bear', 0xFFB3FFFF, 0xFF0B3C6E), //
    ('Robot X', 'alien_monster', 0xFF80DEEA, 0xFF1A2A33), ('Robot King', 'robot', 0xFF64FFDA, 0xFF00251A), //
    ('Mela', 'ferris_wheel', 0xFFFFCC80, 0xFF6A1B9A), ('Mela King', 'carousel_horse', 0xFFFF80AB, 0xFF4A0072), //
  ]),
];

List<Skin1> _many(String p, String kind, int from, int step, List<(String, String, int, int)> l) => [
      for (var i = 0; i < l.length; i++)
        Skin1('$p$i', l[i].$1, Color(l[i].$3), Color(l[i].$4), Color(l[i].$4).computeLuminance() > 0.35 ? _k : _w,
            emoji: l[i].$2, price: from + step * i, kind: kind),
    ];

Skin1 diceOf(String id) => kDice.firstWhere((d) => d.id == id, orElse: () => kDice.first);

/// events: name, 3D picture, colours; its two dice are e(2i) and e(2i+1)
const kEvents = <(String, String, Color, Color)>[
  ('Volcano Week', 'volcano', Color(0xFFFF7043), Color(0xFF4A0A12)),
  ('Deep Ocean', 'spouting_whale', Color(0xFF29B6F6), Color(0xFF05305E)),
  ('Jungle Raj', 'lion_face', Color(0xFF8BC34A), Color(0xFF123D1C)),
  ('Space Trip', 'ringed_planet', Color(0xFF7C4DFF), Color(0xFF14043F)),
  ('Shahi Darbar', 'crown', Color(0xFFFFB300), Color(0xFF5E0B2A)),
  ('Ice Land', 'snowflake', Color(0xFF81D4FA), Color(0xFF0B3C6E)),
  ('Robot City', 'robot', Color(0xFF4DB6AC), Color(0xFF0E2A33)),
  ('Mela', 'ferris_wheel', Color(0xFFFF80AB), Color(0xFF3F0A5E)),
];

/// tokens: look 0 = pawn, 1 = coin, 2 = shield, 3 = gem, 4 = crown piece, 5 = ball; the colour stays the seat's colour
const kTokens = <Skin1>[
  Skin1('t0', 'Pawn', _w, _w, _w),
  Skin1('t1', 'Counter', _w, _w, _w, look: 1, price: 300),
  Skin1('t2', 'Shield', _w, _w, _w, look: 2, price: 600),
  Skin1('t3', 'Gem', _w, _w, _w, look: 3, price: 900),
  Skin1('t4', 'Royal', _w, _w, _w, look: 4, price: 1500),
  Skin1('t5', 'Ball', _w, _w, _w, look: 5, price: 500),
  Skin1('t6', 'Gold Pawn', Color(0xFFFFD54F), Color(0xFFB57A00), _w, price: 2500),
  Skin1('t7', 'Gold Gem', Color(0xFFFFD54F), Color(0xFFB57A00), _w, look: 3, price: 4000),
  Skin1('t8', 'Silver Royal', Color(0xFFECEFF1), Color(0xFF78909C), _w, look: 4, price: 3000),
  Skin1('t9', 'Neon Counter', Color(0xFF18FFFF), Color(0xFF006064), _w, look: 1, price: 2000),
  Skin1('t10', 'Smile', _w, _w, _w, look: 6, price: 1200),
  Skin1('t11', 'Star', _w, _w, _w, look: 7, price: 1000),
];

/// ludo boards = a whole theme from his own pictures (28 Dec designs): background bg_<id>, small picture th_<id>.
/// a = frame, b = path, ink = lines; look = colour set of the four houses
const kBoards = <Skin1>[
  Skin1('b0', 'Affi Classic', Color(0xFF7B5CFF), Color(0xFFFFFFFF), Color(0xFFC6CCDA)),
  Skin1('b1', 'Shahi', Color(0xFFE0A93A), Color(0xFFFFF7E8), Color(0xFFCDB58A), look: 1, price: 3000),
  Skin1('b2', 'Neon', Color(0xFF00E5FF), Color(0xFFF3F6FF), Color(0xFFB9C6EE), look: 2, price: 5000),
  Skin1('b3', 'Space', Color(0xFF8E4DFF), Color(0xFFFFF9EF), Color(0xFFD5C9B8), look: 0, price: 2500),
  Skin1('b4', 'Baraf', Color(0xFF63C6F5), Color(0xFFF2FAFF), Color(0xFFB7DAF0), look: 0, price: 2000),
  Skin1('b5', 'Registan', Color(0xFFB06A26), Color(0xFFFFFAF0), Color(0xFFDCC8A4), look: 0, price: 2000),
  Skin1('b6', 'Candy', Color(0xFFFF7FB4), Color(0xFFFFFBFD), Color(0xFFF2C9DC), look: 0, price: 1500),
  Skin1('b7', 'Pink Love', Color(0xFFE65AC8), Color(0xFFFFF6FD), Color(0xFFE8C4E4), look: 0, price: 1500),
  Skin1('b8', 'Black Gold', Color(0xFFD4AF37), Color(0xFFFFFDF6), Color(0xFFD8C68E), look: 3, price: 8000),
  Skin1('b9', 'Samandar', Color(0xFF1E66D0), Color(0xFFF4FAFF), Color(0xFFBBD2EC), look: 0, price: 2000),
  Skin1('b10', 'Green Table', Color(0xFFD9A32B), Color(0xFFFFFEF8), Color(0xFFCFD6BE), look: 0, price: 2500),
  Skin1('b11', 'VIP Galaxy', Color(0xFFFFD54F), Color(0xFF1B1238), Color(0xFF6E50C9), look: 4),
  Skin1('b12', 'Wood', Color(0xFF6B3A14), Color(0xFFF7E2BE), Color(0xFFC79A5C), look: 5, price: 800),
  Skin1('b13', 'Marble', Color(0xFF9FB0BC), Color(0xFFF8FAFB), Color(0xFFC3CDD4), look: 6, price: 800),
];

/// boards without an own picture use one of the others as background
String boardBg(String id) => const {'b11': 'b3', 'b12': 'b5', 'b13': 'b4'}[id] ?? id;

const kHouses = <List<Color>>[
  [Color(0xFFE5232B), Color(0xFF21A83B), Color(0xFFF7B80F), Color(0xFF1470E0)],
  [Color(0xFFC4161F), Color(0xFF16892B), Color(0xFFE3A70B), Color(0xFF0F55C4)],
  [Color(0xFFF01440), Color(0xFF0DB24A), Color(0xFFFFB700), Color(0xFF0B5CFF)],
  [Color(0xFFB80F14), Color(0xFF0E7F24), Color(0xFFD9A00A), Color(0xFF0B4DB0)],
  [Color(0xFFFF2E63), Color(0xFF1DE9B6), Color(0xFFFFD740), Color(0xFF536DFE)],
  [Color(0xFFB23A2E), Color(0xFF5B8C3A), Color(0xFFE0A02E), Color(0xFF3F6E9A)],
  [Color(0xFFD35B5B), Color(0xFF4FA574), Color(0xFFDDB748), Color(0xFF4F7FC6)],
];

/// snakes board: a, b = the two squares
const kSnakeBoards = <Skin1>[
  Skin1('s0', 'Classic', Color(0xFFFFE9B8), Color(0xFFFFC266), Color(0xFF7A3E12)),
  Skin1('s1', 'Ice', Color(0xFFE1F5FE), Color(0xFF90CAF9), Color(0xFF0D47A1), price: 600),
  Skin1('s2', 'Jungle', Color(0xFFDCEDC8), Color(0xFF9CCC65), Color(0xFF1B5E20), price: 800),
  Skin1('s3', 'Candy', Color(0xFFFFE4F0), Color(0xFFFF9EC7), Color(0xFF880E4F), price: 800),
  Skin1('s4', 'Night', Color(0xFF3A4278), Color(0xFF262C57), Color(0xFFFFD54F), price: 1500),
  Skin1('s5', 'Royal', Color(0xFFFFF3C4), Color(0xFFC49A3A), Color(0xFF4A0B1E), price: 2500),
];

/// carrom surface: a = wood, b = frame, ink = lines
const kCarromBoards = <Skin1>[
  Skin1('m0', 'Classic', Color(0xFFF0CD94), Color(0xFF4A2410), Color(0xFF8A2B12)),
  Skin1('m1', 'Walnut', Color(0xFFB9834F), Color(0xFF2B1408), Color(0xFFFFE0B2), price: 600),
  Skin1('m2', 'Green Felt', Color(0xFF2E8B57), Color(0xFF3B1F0B), Color(0xFFFFFFFF), price: 800),
  Skin1('m3', 'Royal Blue', Color(0xFF2B57C4), Color(0xFF141C3D), Color(0xFFFFD54F), price: 1000),
  Skin1('m4', 'Ruby', Color(0xFFB3203A), Color(0xFF2A060D), Color(0xFFFFE57F), price: 1200),
  Skin1('m5', 'Marble', Color(0xFFECEFF1), Color(0xFF546E7A), Color(0xFF37474F), price: 1500),
  Skin1('m6', 'Black Gold', Color(0xFF221F1A), Color(0xFFB8922E), Color(0xFFFFD54F), price: 3000),
  Skin1('m7', 'Neon', Color(0xFF10142B), Color(0xFF00B8D4), Color(0xFF18FFFF), price: 3500),
  Skin1('m8', 'Rose', Color(0xFFF8BBD0), Color(0xFF880E4F), Color(0xFFAD1457), price: 1500),
  Skin1('m9', 'Galaxy', Color(0xFF2A1458), Color(0xFFB388FF), Color(0xFFEA80FC), price: 5000),
];

/// carrom striker and pool cue / cloth
const kStrikers = <Skin1>[
  Skin1('k0', 'Ivory', Color(0xFFFFF8E7), Color(0xFFCBB68A), Color(0xFF8A2B12)),
  Skin1('k1', 'Sky', Color(0xFF64B5F6), Color(0xFF0D47A1), _w, price: 250),
  Skin1('k2', 'Mint', Color(0xFF69F0AE), Color(0xFF00695C), _w, price: 250),
  Skin1('k3', 'Lava', Color(0xFFFF8A65), Color(0xFFBF1F0A), _w, price: 400),
  Skin1('k4', 'Star', Color(0xFFFFE57F), Color(0xFFE08A00), _k, emoji: 'star', price: 700),
  Skin1('k5', 'Crown', Color(0xFFD1A3FF), Color(0xFF4A0072), _w, emoji: 'crown', price: 1200),
  Skin1('k6', 'Heart', Color(0xFFFFCDD2), Color(0xFFC2185B), _w, emoji: 'red_heart', price: 700),
  Skin1('k7', 'Eight', Color(0xFF616161), Color(0xFF111111), _w, emoji: 'pool_8_ball', price: 900),
  Skin1('k8', 'Diamond', Color(0xFFE1F5FE), Color(0xFF0277BD), _w, emoji: 'gem_stone', price: 2000),
  Skin1('k9', 'Sher', Color(0xFFFFD180), Color(0xFF8D4A00), _w, emoji: 'lion', price: 2500),
];
const kCloths = <Skin1>[
  Skin1('p0', 'Green', Color(0xFF1FA35B), Color(0xFF0B5E32), Color(0xFF5D2F0E)),
  Skin1('p1', 'Blue', Color(0xFF2A7DE1), Color(0xFF0E3F87), Color(0xFF3A1E0A), price: 500),
  Skin1('p2', 'Red', Color(0xFFD1364A), Color(0xFF7D1020), Color(0xFF2A0E08), price: 700),
  Skin1('p3', 'Purple', Color(0xFF8E4FE0), Color(0xFF431390), Color(0xFF1E0B33), price: 900),
  Skin1('p4', 'Black', Color(0xFF3A3F4B), Color(0xFF14161C), Color(0xFFB8922E), price: 1500),
  Skin1('p5', 'Pink', Color(0xFFFF7FB4), Color(0xFFB02A66), Color(0xFF4A0A2A), price: 1200),
  Skin1('p6', 'Desert', Color(0xFFD9A85F), Color(0xFF8A5A1E), Color(0xFF3E2208), price: 900),
  Skin1('p7', 'Teal', Color(0xFF1FC7B6), Color(0xFF0A645C), Color(0xFF12302C), price: 900),
];
const kCues = <Skin1>[
  Skin1('q0', 'Wood', Color(0xFFE7C28B), Color(0xFF6B3A14), _w),
  Skin1('q1', 'Red', Color(0xFFFF6B6B), Color(0xFF7F0000), _w, price: 300),
  Skin1('q2', 'Ocean', Color(0xFF80D8FF), Color(0xFF01579B), _w, price: 400),
  Skin1('q3', 'Jungle', Color(0xFFB9F6CA), Color(0xFF1B5E20), _w, price: 400),
  Skin1('q4', 'Gold', Color(0xFFFFE57F), Color(0xFF8D5A00), _w, price: 2500),
  Skin1('q5', 'Neon', Color(0xFF18FFFF), Color(0xFFD500F9), _w, price: 3000),
  Skin1('q6', 'Black', Color(0xFFBDBDBD), Color(0xFF000000), _w, price: 1500),
  Skin1('q7', 'Rainbow', Color(0xFFFFEB3B), Color(0xFFE91E63), _w, price: 4000),
];

/// domino tiles and card backs
const kTiles = <Skin1>[
  Skin1('o0', 'Ivory', Color(0xFFFFFDF5), Color(0xFFE2D8BF), _k),
  Skin1('o1', 'Black', Color(0xFF3A3A3A), Color(0xFF111111), _w, price: 400),
  Skin1('o2', 'Ruby', Color(0xFFFF6B7D), Color(0xFF9C0F26), _w, price: 600),
  Skin1('o3', 'Ocean', Color(0xFF6EC6FF), Color(0xFF0D47A1), _w, price: 600),
  Skin1('o4', 'Mint', Color(0xFFB9F6CA), Color(0xFF2E9E63), _k, price: 600),
  Skin1('o5', 'Gold', Color(0xFFFFE082), Color(0xFFB57A00), _k, price: 2500),
];
const kBacks = <Skin1>[
  Skin1('r0', 'Red', Color(0xFFE53950), Color(0xFF8E0E22), Color(0xFFFFE57F)),
  Skin1('r1', 'Blue', Color(0xFF4C8DFF), Color(0xFF133A8A), Color(0xFFFFE57F), price: 300),
  Skin1('r2', 'Green', Color(0xFF35C173), Color(0xFF0B5E32), Color(0xFFFFFFFF), price: 300),
  Skin1('r3', 'Purple', Color(0xFFA46BFF), Color(0xFF3F0E8A), Color(0xFFFFE57F), price: 500),
  Skin1('r4', 'Black Gold', Color(0xFF3A3530), Color(0xFF0E0C0A), Color(0xFFFFD54F), price: 2000),
];

/// crowns: worn on top of the picture everywhere (games, rooms, profile). Dear on purpose (owner 27 Dec).
const kCrowns = <Skin1>[
  Skin1('n1', 'Bronze Crown', Color(0xFFE8A26B), Color(0xFF8A4A1C), _w, price: 10000),
  Skin1('n2', 'Silver Crown', Color(0xFFF1F5F9), Color(0xFF8495A6), _w, price: 20000),
  Skin1('n3', 'Gold Crown', Color(0xFFFFE57F), Color(0xFFE08A00), _w, price: 40000),
  Skin1('n4', 'Ruby Crown', Color(0xFFFF6B81), Color(0xFF9C0024), _w, price: 70000),
  Skin1('n5', 'Emerald Crown', Color(0xFF6BF2A6), Color(0xFF00733A), _w, price: 100000),
  Skin1('n6', 'Sapphire Crown', Color(0xFF7AB8FF), Color(0xFF0D3FB5), _w, price: 150000),
  Skin1('n7', 'Royal Crown', Color(0xFFD9A3FF), Color(0xFF5A0AA8), _w, price: 250000),
  Skin1('n8', 'Fire Crown', Color(0xFFFFC04D), Color(0xFFD50000), _w, price: 400000, look: 1),
  Skin1('n9', 'Diamond Crown', Color(0xFFE6FBFF), Color(0xFF3FA9F5), _w, price: 700000, look: 1),
  Skin1('n10', 'Emperor Crown', Color(0xFFFFF3B0), Color(0xFFFF2D95), _w, price: 1000000, look: 1),
];

/// shelf -> list; the first one of each is free
final kShelves = <String, List<Skin1>>{
  'dice': kDice, 'token': kTokens, 'board': kBoards, 'snake': kSnakeBoards, 'carrom': kCarromBoards, 'striker': kStrikers,
  'cloth': kCloths, 'cue': kCues, 'tile': kTiles, 'back': kBacks, 'crown': kCrowns,
};
const kShelfNames = <String, String>{
  'dice': 'Dice', 'token': 'Tokens', 'board': 'Ludo board', 'snake': 'Snake board', 'carrom': 'Carrom board', 'striker': 'Striker',
  'cloth': 'Pool table', 'cue': 'Pool cue', 'tile': 'Domino', 'back': 'Cards', 'crown': 'Crowns',
};

Skin1 skinOf(String shelf, String id) {
  final l = kShelves[shelf]!;
  return l.firstWhere((x) => x.id == id, orElse: () => l.first);
}

/// only for VIP 6 and up (owner 27 Dec): free to wear while the VIP lasts, nobody can buy them
const kVipOnly = <String>{'t7', 'b11', 's5', 'm9', 'k9', 'p4', 'q7', 'r4', 'o5', 'c49', 'c50', 'c28'};
const kVipNeed = 6;
