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

/// his dice, in the order in which they open. Nobody can buy a basic or craft dice: boxes from playing open them,
/// one side after the other. Event dice come from the event of the week.
const List<Skin1> kDice = [
  Skin1('d0', 'White', Color(0xFFFFFFFF), Color(0xFFB9C4DC), _k),
  Skin1('pencil', 'Pencil', Color(0xFF5E1FA0), Color(0xFF5E1FA0), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('icecream', 'Ice Cream', Color(0xFFE8E4E0), Color(0xFFE8E4E0), Color(0xFFFF6B85), kind: 'basic'),
  Skin1('donut', 'Donut', Color(0xFFE3CDA6), Color(0xFFE3CDA6), Color(0xFFFF4F7E), kind: 'basic'),
  Skin1('pizza', 'Pizza', Color(0xFFD9600C), Color(0xFFD9600C), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('pineapple', 'Pineapple', Color(0xFFA9BC08), Color(0xFFA9BC08), Color(0xFF0F6B3A), kind: 'basic'),
  Skin1('cactus', 'Cactus', Color(0xFF3A3A3C), Color(0xFF3A3A3C), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('panda', 'Panda', Color(0xFFDADDE2), Color(0xFFDADDE2), Color(0xFF23252B), kind: 'basic'),
  Skin1('ghost', 'Ghost', Color(0xFF9DA3AD), Color(0xFF9DA3AD), Color(0xFF2C3345), kind: 'basic'),
  Skin1('moon', 'Moon Night', Color(0xFF0B6B40), Color(0xFF0B6B40), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('butterfly', 'Butterfly', Color(0xFF2C2F3A), Color(0xFF2C2F3A), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('football', 'Football', Color(0xFF084A36), Color(0xFF084A36), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('butterflies', 'Garden', Color(0xFF0E8E1C), Color(0xFF0E8E1C), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('xmas', 'Winter Tree', Color(0xFF0B4A30), Color(0xFF0B4A30), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('rocket', 'Rocket', Color(0xFF0A2E96), Color(0xFF0A2E96), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('guitar', 'Guitar', Color(0xFFC99A5E), Color(0xFFC99A5E), Color(0xFF5A2810), kind: 'basic'),
  Skin1('santa', 'Santa', Color(0xFFDCD8D4), Color(0xFFDCD8D4), Color(0xFFE02424), kind: 'basic'),
  Skin1('zombie', 'Zombie', Color(0xFF5E6672), Color(0xFF5E6672), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('helmet', 'Racer', Color(0xFF3E3F44), Color(0xFF3E3F44), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('pirate', 'Pirate', Color(0xFF0C0C0E), Color(0xFF0C0C0E), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('joker', 'Joker', Color(0xFF0A0A0C), Color(0xFF0A0A0C), Color(0xFFFFFFFF), kind: 'basic'),
  Skin1('shark', 'Shark', Color(0xFF0A2348), Color(0xFF0A2348), Color(0xFFE8F4FF), kind: 'craft'),
  Skin1('scorpion', 'Scorpion', Color(0xFF5A0A10), Color(0xFF5A0A10), Color(0xFFFFC857), kind: 'craft'),
  Skin1('cobra', 'Cobra', Color(0xFF063A20), Color(0xFF063A20), Color(0xFFFFD15C), kind: 'craft'),
  Skin1('spider', 'Spider', Color(0xFF2A0E5C), Color(0xFF2A0E5C), Color(0xFFFFD15C), kind: 'craft'),
  Skin1('tiger', 'Tiger', Color(0xFF1A0D06), Color(0xFF1A0D06), Color(0xFFFF8A1E), kind: 'craft'),
  Skin1('fire', 'Fire', Color(0xFF0E0806), Color(0xFF0E0806), Color(0xFFFFA01E), kind: 'craft'),
  Skin1('demon', 'Demon', Color(0xFF0A0A0E), Color(0xFF0A0A0E), Color(0xFFFF3B30), kind: 'craft'),
  Skin1('dragon', 'Red Dragon', Color(0xFF0C0606), Color(0xFF0C0606), Color(0xFFFF3A2E), kind: 'craft'),
  Skin1('king', 'King', Color(0xFF0B0906), Color(0xFF0B0906), Color(0xFFFFC857), kind: 'craft'),
  Skin1('volcano', 'Volcano', Color(0xFF2A1E1A), Color(0xFF2A1E1A), Color(0xFFFF7A1E), kind: 'craft'),
  Skin1('gargoyle', 'Gargoyle', Color(0xFF26272B), Color(0xFF26272B), Color(0xFFFF5A2A), kind: 'craft'),
  Skin1('toxic', 'Toxic', Color(0xFF3A322C), Color(0xFF3A322C), Color(0xFF9CFF1E), kind: 'craft'),
  Skin1('warrior', 'Warrior', Color(0xFF3A2E2A), Color(0xFF3A2E2A), Color(0xFFFF4A2A), kind: 'craft'),
  Skin1('machine', 'Machine', Color(0xFF26282C), Color(0xFF26282C), Color(0xFFFF4A3A), kind: 'craft'),
  Skin1('viper', 'Viper', Color(0xFF0C2A18), Color(0xFF0C2A18), Color(0xFF7CFF2E), kind: 'craft'),
  Skin1('lavaskull', 'Lava Skull', Color(0xFF1E1614), Color(0xFF1E1614), Color(0xFFFF7A1E), kind: 'craft'),
  Skin1('chainskull', 'Chain Skull', Color(0xFF241C1C), Color(0xFF241C1C), Color(0xFFFF6A1E), kind: 'craft'),
  Skin1('reaper', 'Reaper', Color(0xFF22222C), Color(0xFF22222C), Color(0xFF9C8BFF), kind: 'craft'),
  Skin1('kraken', 'Kraken', Color(0xFF14141E), Color(0xFF14141E), Color(0xFFC06BFF), kind: 'craft'),
  // two for every event: the first with stones, the second (the best ones) with diamonds
  Skin1('royalspade', 'Emerald Spade', Color(0xFF7A5A10), Color(0xFF7A5A10), Color(0xFFFFD15C), kind: 'event'),
  Skin1('royalruby', 'Ruby Star', Color(0xFF8A1010), Color(0xFF8A1010), Color(0xFFFFD15C), kind: 'event'),
  Skin1('royalclub', 'White Club', Color(0xFFB98A2A), Color(0xFFB98A2A), Color(0xFF1A1A1E), kind: 'event'),
  Skin1('royalgem', 'Violet Gem', Color(0xFF5A2A9A), Color(0xFF5A2A9A), Color(0xFFFFD15C), kind: 'event'),
  Skin1('steam', 'Steam Works', Color(0xFF7A4A1C), Color(0xFF7A4A1C), Color(0xFFFFE0A0), kind: 'event'),
  Skin1('wizard', 'Wizard', Color(0xFF5A2A9A), Color(0xFF5A2A9A), Color(0xFFFFE57F), kind: 'event'),
  Skin1('royallion', 'Blue Lion', Color(0xFF0A3A9A), Color(0xFF0A3A9A), Color(0xFFFFD15C), kind: 'event'),
  Skin1('royalwhite', 'White Crown', Color(0xFFB98A2A), Color(0xFFB98A2A), Color(0xFFD99A1E), kind: 'event'),
  Skin1('unicorn', 'Unicorn', Color(0xFFF0B8CC), Color(0xFFF0B8CC), Color(0xFFF0458A), kind: 'event'),
  Skin1('royalwolf', 'Silver Wolf', Color(0xFF6A6A72), Color(0xFF6A6A72), Color(0xFFF2F4F8), kind: 'event'),
  Skin1('portal', 'Portal', Color(0xFF0A4A58), Color(0xFF0A4A58), Color(0xFF5CF0FF), kind: 'event'),
  Skin1('royalnight', 'Night Royal', Color(0xFF4A1A8A), Color(0xFF4A1A8A), Color(0xFFD98BFF), kind: 'event'),
  Skin1('pharaoh', 'Pharaoh', Color(0xFF14100A), Color(0xFF14100A), Color(0xFFFFC857), kind: 'event'),
  Skin1('royalgold', 'Gold Crown', Color(0xFFB87A10), Color(0xFFB87A10), Color(0xFFFFD15C), kind: 'event'),
  Skin1('royalblack', 'Black Crown', Color(0xFF8A6410), Color(0xFF8A6410), Color(0xFFFFD15C), kind: 'event'),
  Skin1('emperor', 'Emperor', Color(0xFFB87A10), Color(0xFFB87A10), Color(0xFFFFD15C), kind: 'event'),
];

Skin1 diceOf(String id) => kDice.firstWhere((d) => d.id == id, orElse: () => kDice.first);

/// events: name, 3D picture, colours; its two dice are kEventDice[2i] and [2i+1]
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

final List<Skin1> kEventDice = kDice.where((d) => d.kind == 'event').toList();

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
  Skin1('b0', 'Affi Classic', Color(0xFFFFC02E), Color(0xFFFFFFFF), Color(0xFFC6CCDA)),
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

/// tables: six steps, every one nicer than the one before. They open with the level (or earlier with diamonds).
/// look = step, it decides the frame (frames.dart)
const kStepNames = ['Basic', 'Silver', 'Gold', 'Royal', 'Diamond', 'Legend'];
const kStepLevel = [1, 3, 6, 10, 15, 22];

/// snakes: a, b = the two squares, ink = numbers
const kSnakeBoards = <Skin1>[
  Skin1('s0', 'Basic', Color(0xFFFFF1CF), Color(0xFFF3B24A), Color(0xFF5A2C0A), look: 0),
  Skin1('s1', 'Silver', Color(0xFFFFFFFF), Color(0xFF6FA8F0), Color(0xFF12336E), look: 1, price: 800),
  Skin1('s2', 'Gold', Color(0xFFFFF6D8), Color(0xFFF6A81E), Color(0xFF5E1F00), look: 2, price: 1800),
  Skin1('s3', 'Royal', Color(0xFFF4E6FF), Color(0xFFA46BF0), Color(0xFF35086E), look: 3, price: 3500),
  Skin1('s4', 'Diamond', Color(0xFFF2FDFF), Color(0xFF4FC9F5), Color(0xFF06466E), look: 4, price: 6000),
  Skin1('s5', 'Legend', Color(0xFF3A3050), Color(0xFF1C1530), Color(0xFFFFD54F), look: 5, price: 10000),
];

/// carrom: a = wood, b = dark wood, ink = lines
const kCarromBoards = <Skin1>[
  Skin1('m0', 'Basic', Color(0xFFEFCB8E), Color(0xFF5B3012), Color(0xFF7A2A10), look: 0),
  Skin1('m1', 'Silver', Color(0xFFF3D7A4), Color(0xFF46301F), Color(0xFF2E2E38), look: 1, price: 800),
  Skin1('m2', 'Gold', Color(0xFFF6D594), Color(0xFF6B2A10), Color(0xFF8E1420), look: 2, price: 1800),
  Skin1('m3', 'Royal', Color(0xFFE9C6A0), Color(0xFF3D1470), Color(0xFF5A0FA0), look: 3, price: 3500),
  Skin1('m4', 'Diamond', Color(0xFFDDEFFA), Color(0xFF0E3C86), Color(0xFF0B57C4), look: 4, price: 6000),
  Skin1('m5', 'Legend', Color(0xFF2B2230), Color(0xFF120C18), Color(0xFFFFCB4A), look: 5, price: 10000),
];

/// pool: a, b = cloth, ink = wood
const kCloths = <Skin1>[
  Skin1('p0', 'Basic', Color(0xFF1FA35B), Color(0xFF0B5E32), Color(0xFF5D2F0E), look: 0),
  Skin1('p1', 'Silver', Color(0xFF2A7DE1), Color(0xFF0E3F87), Color(0xFF3A2A22), look: 1, price: 800),
  Skin1('p2', 'Gold', Color(0xFFC22F43), Color(0xFF6E0E1C), Color(0xFF5A220A), look: 2, price: 1800),
  Skin1('p3', 'Royal', Color(0xFF7E45D8), Color(0xFF35107E), Color(0xFF2A0E52), look: 3, price: 3500),
  Skin1('p4', 'Diamond', Color(0xFF14B0C8), Color(0xFF075A78), Color(0xFF0B2E66), look: 4, price: 6000),
  Skin1('p5', 'Legend', Color(0xFF2E2A3A), Color(0xFF0E0B16), Color(0xFF14101E), look: 5, price: 10000),
];

/// teen patti: a, b = cloth, ink = wood
const kPattiTables = <Skin1>[
  Skin1('a0', 'Basic', Color(0xFFB5243F), Color(0xFF5A0B1E), Color(0xFF4A2410), look: 0),
  Skin1('a1', 'Silver', Color(0xFF1E7E52), Color(0xFF07402A), Color(0xFF3E3A3A), look: 1, price: 800),
  Skin1('a2', 'Gold', Color(0xFFC2203A), Color(0xFF62081C), Color(0xFF6B2A10), look: 2, price: 1800),
  Skin1('a3', 'Royal', Color(0xFF7A2FD0), Color(0xFF33087A), Color(0xFF2A0E52), look: 3, price: 3500),
  Skin1('a4', 'Diamond', Color(0xFF1C6FE0), Color(0xFF082C7E), Color(0xFF0B2E66), look: 4, price: 6000),
  Skin1('a5', 'Legend', Color(0xFF38202C), Color(0xFF10080E), Color(0xFF14101E), look: 5, price: 10000),
];

/// domino: a, b = cloth, ink = wood
const kDominoTables = <Skin1>[
  Skin1('g0', 'Basic', Color(0xFF1FA06A), Color(0xFF0B5638), Color(0xFF5D2F0E), look: 0),
  Skin1('g1', 'Silver', Color(0xFF2F6FD0), Color(0xFF10356E), Color(0xFF3E3A3A), look: 1, price: 800),
  Skin1('g2', 'Gold', Color(0xFFB86A1E), Color(0xFF5E2C08), Color(0xFF6B2A10), look: 2, price: 1800),
  Skin1('g3', 'Royal', Color(0xFF8A3AD6), Color(0xFF3A0C84), Color(0xFF2A0E52), look: 3, price: 3500),
  Skin1('g4', 'Diamond', Color(0xFF12A6C4), Color(0xFF06506E), Color(0xFF0B2E66), look: 4, price: 6000),
  Skin1('g5', 'Legend', Color(0xFF322A40), Color(0xFF0E0A18), Color(0xFF14101E), look: 5, price: 10000),
];

/// carrom striker and pool cue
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
  'dice': kDice, 'token': kTokens, 'board': kBoards, 'snake': kSnakeBoards, 'carrom': kCarromBoards, 'cloth': kCloths, 'patti': kPattiTables, 'domino': kDominoTables, 'striker': kStrikers,
  'cue': kCues, 'tile': kTiles, 'back': kBacks, 'crown': kCrowns,
};
const kShelfNames = <String, String>{
  'dice': 'Dice', 'token': 'Tokens', 'board': 'Ludo board', 'snake': 'Snakes', 'carrom': 'Carrom', 'cloth': 'Pool table', 'patti': 'Teen Patti', 'domino': 'Domino table', 'striker': 'Striker',
  'cue': 'Pool cue', 'tile': 'Domino tiles', 'back': 'Cards', 'crown': 'Crowns',
};

/// the tables a player opens with his level; 0 = this thing does not open by level
const kTableShelves = {'board', 'snake', 'carrom', 'cloth', 'patti', 'domino'};
int openLevel(String shelf, String id) {
  if (!kTableShelves.contains(shelf) || kVipOnly.contains(id)) return 0;
  final i = kShelves[shelf]!.indexWhere((x) => x.id == id);
  return i < 0 ? 0 : shelf == 'board' ? (i == 0 ? 1 : 1 + i * 2) : kStepLevel[i];
}

Skin1 skinOf(String shelf, String id) {
  final l = kShelves[shelf]!;
  return l.firstWhere((x) => x.id == id, orElse: () => l.first);
}

/// only for VIP 6 and up (owner 27 Dec): free to wear while the VIP lasts, nobody can buy them
const kVipOnly = <String>{'t7', 'b11', 'k9', 'q7', 'r4', 'o5'};
const kVipNeed = 6;
