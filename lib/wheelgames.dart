// Wheel games in rooms: Bounty Football, Luxury Car, Speed Racing (owner 21 Dec, like the videos he showed; teams and
// cars are our own designs). Everyone in the app plays the same round. The SERVER picks the result and tells it only
// after the time to play is over, so no phone can know or change it. The chances are fixed and shown under "?".
// Coins played are spent; what is won is BEANS (never gold, diamonds or salary). Owner 25 Dec: a win with coins gives only
// a few Beans (beansFor), a win with Beans gives the full Beans; Beans buy frames, rides, mic waves and VIP days in the Beans shop.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'ledger.dart' show Ledger;
import 'flavor.dart';
import 'svga.dart' show hueFilter;
import 'fx.dart' show vipBadge;
import 'gamesafe.dart' show roundOf, spinTo, spinWait;
import 'guard.dart' show Guard;
import 'codeentry.dart' show codeEntryIcon;
import 'flowfx.dart' show FlowFrame, WaveRing;
import 'me.dart' show Item, badgeArt, fmt, kBadges, kCars, kFrames, kNameColorItems, kPlates, kSeats, kWaves, namePlate, toast;
import 'mega.dart' show NameColorPreview;
import 'ownerplus.dart' show AppCfg;
import 'roomplus.dart' show MiniRoom;
import 'state.dart';
import 'ui.dart' show Avatar;
import 'updater.dart' show Updater;
import 'winstrip.dart' show WinNews;

class WheelItem {
  final String name, art, base; // art = 3D picture (assets/f3d, or wg_...); base = our own badge behind it
  final IconData icon;
  final Color a, b;
  final int x;
  const WheelItem(this.name, this.x, this.icon, this.a, this.b, [this.art = '', this.base = '']);
}

class WheelGame {
  final String key, title, no;
  final List<WheelItem> items;
  final List<int> ring; // which item stands where around the board
  final List<Color> bg;
  final Color rim, board, ringCol;
  final bool shield;
  final String kind, scene; // which board it has, and the picture behind it
  final List<Color> icon;
  const WheelGame(this.key, this.title, this.no, this.items, this.ring, this.bg, this.rim, this.board, this.ringCol, this.shield,
      {this.kind = 'football', this.scene = 'wg_stadium', this.icon = const [Color(0xFF3FBF63), Color(0xFF0E3A8C)]});
}

const _ringA = [9, 1, 2, 0, 6, 5, 4, 3, 8, 0, 5, 3, 7, 4, 2, 1];

// order of the items = order on the board (left, right, next line ...)
const kFootball = WheelGame('bf', 'BOUNTY FOOTBALL', 'football', [
  WheelItem('Lahore', 2, Icons.sports_soccer_rounded, Color(0xFF5AA9FF), Color(0xFF143B8F), '', 'wg_club0'),
  WheelItem('Sharks', 5, Icons.sports_soccer_rounded, Color(0xFFFF7A6B), Color(0xFF9B1420), '', 'wg_club1'),
  WheelItem('Dragons', 8, Icons.sports_soccer_rounded, Color(0xFFFFD24A), Color(0xFFB02A00), '', 'wg_club2'),
  WheelItem('Wings', 18, Icons.sports_soccer_rounded, Color(0xFFB9C7DA), Color(0xFF33445F), '', 'wg_club3'),
  WheelItem('Anchor', 20, Icons.sports_soccer_rounded, Color(0xFF6FF0E0), Color(0xFF00647A), '', 'wg_club4'),
  WheelItem('Owls', 30, Icons.sports_soccer_rounded, Color(0xFF7CF08A), Color(0xFF0C6B35), '', 'wg_club5'),
  WheelItem('Crowns', 50, Icons.sports_soccer_rounded, Color(0xFFFFB3EC), Color(0xFF8A1F8F), '', 'wg_club6'),
  WheelItem('Pigeons', 66, Icons.sports_soccer_rounded, Color(0xFFFFFFFF), Color(0xFF4A4A55), '', 'wg_club7'),
  WheelItem('Doves', 88, Icons.sports_soccer_rounded, Color(0xFFCDB8FF), Color(0xFF4A22A8), '', 'wg_club8'),
  WheelItem('Royals', 100, Icons.sports_soccer_rounded, Color(0xFFFFE79A), Color(0xFFB8860B), '', 'wg_club9'),
], _ringA, [Color(0xFF0B3A8C), Color(0xFF1E7A34), Color(0xFF0E4A1D)], Color(0xFFFFB52E), Color(0xFF3E9A4E), Color(0xFF123F1A), true);

const _cars = [
  ['Volt', Icons.bolt_rounded, Color(0xFF7CC4FF), Color(0xFF0B4FB0)],
  ['Nova', Icons.auto_awesome_rounded, Color(0xFFE8EEF8), Color(0xFF34507A)],
  ['Jet', Icons.flight_rounded, Color(0xFFDDE3EA), Color(0xFF59646F)],
  ['Titan', Icons.shield_rounded, Color(0xFFFF9A9A), Color(0xFF8A1020)],
  ['Terra', Icons.terrain_rounded, Color(0xFF7FE59A), Color(0xFF0B6B32)],
  ['Blaze', Icons.local_fire_department_rounded, Color(0xFFFFC36B), Color(0xFFB53A00)],
  ['Storm', Icons.cyclone_rounded, Color(0xFFC7A6FF), Color(0xFF4B1FA8)],
  ['Falcon', Icons.flutter_dash_rounded, Color(0xFFFFE76B), Color(0xFFB08400)],
  ['Royal', Icons.workspace_premium_rounded, Color(0xFFFFD0F0), Color(0xFF99247A)],
  ['Emperor', Icons.diamond_rounded, Color(0xFFFFF0B0), Color(0xFFD00036)],
];
List<WheelItem> _carItems(List<int> x) =>
    [for (var i = 0; i < 10; i++) WheelItem(_cars[i][0] as String, x[i], _cars[i][1] as IconData, _cars[i][2] as Color, _cars[i][3] as Color, '', 'wg_car$i')];

final kLuxuryCar = WheelGame('lc', 'LUXURY CAR', 'car', _carItems(const [2, 5, 7, 12, 19, 31, 50, 69, 88, 157]), _ringA,
    const [Color(0xFF2A0F5E), Color(0xFF5B1FB0), Color(0xFF1B0A44)], const Color(0xFFE6D6FF), const Color(0xFFA53CF5), const Color(0xFF3C0F78), false,
    kind: 'luxury', scene: 'wg_disco', icon: const [Color(0xFFFFB02E), Color(0xFF7A1AE0)]);
final kSpeedRacing = WheelGame('sr', 'SPEED RACING', 'race', _carItems(const [2, 5, 8, 18, 20, 30, 50, 66, 88, 100]), _ringA,
    const [Color(0xFF1A1038), Color(0xFF3A1B5E), Color(0xFF120A2A)], const Color(0xFF5FA8FF), const Color(0xFFCB4A66), const Color(0xFF9A1C3C), false,
    kind: 'cars', scene: 'wg_race', icon: const [Color(0xFFFF6B8A), Color(0xFF3A1B9E)]);

// eight foods on a big wheel (top first, then clockwise)
const kGreedy = WheelGame('gk', 'GREEDY KING', 'food', [
  WheelItem('Tomato', 5, Icons.eco_rounded, Color(0xFFFF6B5A), Color(0xFFB01414), 'tomato'),
  WheelItem('Broccoli', 5, Icons.eco_rounded, Color(0xFF7FE57A), Color(0xFF0B6B32), 'broccoli'),
  WheelItem('Corn', 5, Icons.eco_rounded, Color(0xFFFFE76B), Color(0xFFB08400), 'ear_of_corn'),
  WheelItem('Carrot', 5, Icons.eco_rounded, Color(0xFFFFB05A), Color(0xFFC25400), 'carrot'),
  WheelItem('Hot dog', 10, Icons.lunch_dining_rounded, Color(0xFFFFC36B), Color(0xFFB53A00), 'hot_dog'),
  WheelItem('Chicken', 15, Icons.lunch_dining_rounded, Color(0xFFFFC36B), Color(0xFF8A4A10), 'poultry_leg'),
  WheelItem('Ham', 25, Icons.lunch_dining_rounded, Color(0xFFFFB0A0), Color(0xFF9A3A2A), 'meat_on_bone'),
  WheelItem('Steak', 45, Icons.lunch_dining_rounded, Color(0xFFFF9AA0), Color(0xFFA01830), 'cut_of_meat'),
], [4, 5, 6, 7, 0, 2, 1, 3], [Color(0xFFFFE552), Color(0xFFC00B2D)], Color(0xFF3F63D8), Color(0xFFFF3A55), Color(0xFFB01038), false,
    kind: 'greedy', scene: 'wg_sky', icon: [Color(0xFFFFE552), Color(0xFFFF6B1A)]);

// a turning wheel with nine places: 4 x watermelon, 4 x grapes, one 77
const kLucky77 = WheelGame('lk', 'LUCKY 77', '77', [
  WheelItem('Watermelon', 2, Icons.eco_rounded, Color(0xFFFF6B7A), Color(0xFF0B6B32), 'watermelon'),
  WheelItem('Lucky 77', 8, Icons.star_rounded, Color(0xFFFF6BF0), Color(0xFF8A1FE0), 'wg_77'),
  WheelItem('Grapes', 2, Icons.eco_rounded, Color(0xFFC7A6FF), Color(0xFF4B1FA8), 'grapes'),
], [0, 2, 0, 2, 1, 0, 2, 0, 2], [Color(0xFF3A1470), Color(0xFF0B0A5A)], Color(0xFFFFC94A), Color(0xFF7A1290), Color(0xFF4A1080), false,
    kind: 'lucky', scene: 'wg_hall', icon: [Color(0xFF7A2BE8), Color(0xFF1A0A5E)]);

// two cards: the higher one wins; the same number = tie
const kDragonTiger = WheelGame('dt', 'DRAGON & TIGER', 'cards', [
  WheelItem('Dragon', 2, Icons.local_fire_department_rounded, Color(0xFFFF7A3A), Color(0xFFA01000), 'wg_cd'),
  WheelItem('Tie', 45, Icons.drag_handle_rounded, Color(0xFFFFD34A), Color(0xFF7A4510), 'wg_cx'),
  WheelItem('Tiger', 2, Icons.ac_unit_rounded, Color(0xFF5AD0FF), Color(0xFF0A2A9A), 'wg_ct'),
], [0, 1, 2], [Color(0xFF7A0A08), Color(0xFF450A08)], Color(0xFFE8B84A), Color(0xFF5A1010), Color(0xFF3A0A10), false,
    kind: 'dragon', scene: 'wg_dt', icon: [Color(0xFFE0301A), Color(0xFF0A2AB0)]);

const kSuper777 = WheelGame('s7', 'SUPER LUCKY 777', '777', [
  WheelItem('Orange', 2, Icons.circle, Color(0xFFFFB05A), Color(0xFFC25400), 'tangerine'),
  WheelItem('Lucky 77', 8, Icons.star_rounded, Color(0xFFFF6B5A), Color(0xFFB01414), 'wg_r77'),
  WheelItem('Grapes', 2, Icons.circle, Color(0xFFC7A6FF), Color(0xFF4B1FA8), 'grapes'),
], [2, 0, 2, 0, 2, 0, 1, 2, 0], [Color(0xFF2A1F8A), Color(0xFF071A4A)], Color(0xFF6AD0FF), Color(0xFF3A08D0), Color(0xFF24107A), false,
    kind: 'super7', scene: 'wg_s7', icon: [Color(0xFFD01AF0), Color(0xFF2A0A7A)]);

// ---- owner 23 Dec: the other games of his Games page, same colours and movement as the games above; names, crests and
// pictures are our own (no real brands). Slot games: chips on the signs, three turning reels, three alike pay.
List<WheelItem> _y(List<(String, int, String)> l) => [for (final (n, x, a) in l) WheelItem(n, x, Icons.star_rounded, const Color(0xFFFFE27A), const Color(0xFFB8650A), 'wg_y_$a')];
const _eight = [0, 1, 2, 3, 4, 5, 6, 7];

final kGemSlot = WheelGame('gs', 'GEM SLOT', 'gems', _y(const [('Emerald', 3, 'gemg'), ('Sapphire', 4, 'gemb'), ('Topaz', 6, 'gemy'), ('Amethyst', 8, 'gemp'), ('Aqua', 12, 'gemc'), ('Ruby', 25, 'gemr'), ('Ring', 50, 'ring'), ('Diamond', 100, 'dia')]), _eight,
    const [Color(0xFF3A1470), Color(0xFF16084A)], const Color(0xFFD98AFF), const Color(0xFF5A1FD0), const Color(0xFF3A1290), false,
    kind: 'slots', scene: 'wg_s_gem', icon: const [Color(0xFFB45CF0), Color(0xFF2A0A7A)]);
final kOriginal777 = WheelGame('o7', 'ORIGINAL 777', '777', _y(const [('Cherries', 3, 'cherry'), ('Lemon', 4, 'lemon'), ('Orange', 6, 'orange'), ('Plum', 8, 'plum'), ('Watermelon', 12, 'melon'), ('Bell', 20, 'bell'), ('Bar', 50, 'bar'), ('Seven', 77, '7r')]), _eight,
    const [Color(0xFF8A0F0F), Color(0xFF3A0508)], const Color(0xFFFFC94A), const Color(0xFFC81A10), const Color(0xFF7A0A10), false,
    kind: 'slots', scene: 'wg_s_red', icon: const [Color(0xFFFF6B3A), Color(0xFF8A0A0A)]);
final kOlympus = WheelGame('ol', 'OLYMPUS', 'gods', _y(const [('Hourglass', 3, 'glass'), ('Coin', 4, 'coin'), ('Cup', 5, 'cup'), ('Ring', 10, 'ring'), ('Helmet', 15, 'helm'), ('Crown', 25, 'crown'), ('Temple', 50, 'temple'), ('Lightning', 100, 'bolt')]), _eight,
    const [Color(0xFF0F3A8A), Color(0xFF06204A)], const Color(0xFF8AD0FF), const Color(0xFF1A4AD0), const Color(0xFF0E2A80), false,
    kind: 'slots', scene: 'wg_s_oly', icon: const [Color(0xFF5AB0FF), Color(0xFF0A2A8A)]);
final kMegaJackpot = WheelGame('mj', 'MEGA JACKPOT', 'jackpot', _y(const [('Cherries', 2, 'cherry'), ('Clover coin', 5, 'coin'), ('Bell', 8, 'bell'), ('Bar', 12, 'bar'), ('Crown', 20, 'crown'), ('Lucky 7', 30, '7p'), ('Diamond', 50, 'dia'), ('Jackpot', 100, 'jack')]), _eight,
    const [Color(0xFF6A0F4A), Color(0xFF2A0524)], const Color(0xFFFFD04A), const Color(0xFFB01A7A), const Color(0xFF6A0A4A), false,
    kind: 'slots', scene: 'wg_s_mj', icon: const [Color(0xFFFF5AA0), Color(0xFF6A0A3A)]);

const _crest = ['Stars', 'Bolts', 'Suns', 'Waves', 'Flames', 'Moons', 'Peaks', 'Arrows', 'Crowns', 'United'];
final kChampions = WheelGame(
    'wc',
    'BOUNTY CHAMPIONS',
    'football',
    [for (var i = 0; i < 10; i++) WheelItem(_crest[i], const [2, 5, 8, 18, 20, 30, 50, 66, 88, 100][i], Icons.sports_soccer_rounded, const Color(0xFFFFFFFF), const Color(0xFF143B8F), '', 'wg_cup$i')],
    _ringA,
    const [Color(0xFF0B3A8C), Color(0xFF1E5AB4), Color(0xFF0A2458)],
    const Color(0xFFFFB52E),
    const Color(0xFF1650C0),
    const Color(0xFF0B2A6E),
    true);
final kFastRacers = WheelGame('fr', 'FAST RACERS', 'race', _carItems(const [2, 5, 8, 18, 20, 30, 50, 66, 88, 100]), _ringA,
    const [Color(0xFF0A1A5A), Color(0xFF1A3AA8), Color(0xFF060E30)], const Color(0xFF5AE0FF), const Color(0xFF1E6AF0), const Color(0xFF0E2E90), false,
    kind: 'cars', scene: 'wg_s_oly', icon: const [Color(0xFF5AB0FF), Color(0xFF0A1A7A)]);

final kFruitTable = WheelGame('ft', 'FRUIT TURNTABLE', 'fruit', _y(const [('Strawberry', 2, 'straw'), ('Lucky 7', 8, '7p'), ('Orange', 2, 'orange')]), const [0, 2, 0, 2, 1, 0, 2, 0, 2],
    const [Color(0xFF3A1470), Color(0xFF0B0A5A)], const Color(0xFFFFC94A), const Color(0xFF7A1290), const Color(0xFF4A1080), false,
    kind: 'lucky', scene: 'wg_s_mj', icon: const [Color(0xFFFFB02E), Color(0xFFE0451A)]);
final kLuckyGem = WheelGame('lg', 'LUCKY GEM', 'gems', _y(const [('Emerald', 2, 'gemg'), ('Diamond', 8, 'dia'), ('Ruby', 2, 'gemr')]), const [2, 0, 2, 0, 2, 0, 1, 2, 0],
    const [Color(0xFF0F3A8A), Color(0xFF071A4A)], const Color(0xFF6AD0FF), const Color(0xFF3A08D0), const Color(0xFF24107A), false,
    kind: 'super7', scene: 'wg_s_gem', icon: const [Color(0xFF14B0D0), Color(0xFF0A2A7A)]);

final kWheelGames = [
  kFootball, kLuxuryCar, kGreedy, kSpeedRacing, kSuper777, kDragonTiger, kLucky77, //
  kGemSlot, kOriginal777, kChampions, kOlympus, kFruitTable, kLuckyGem, kMegaJackpot, kFastRacers,
];

/// Beans for [n] won while playing with coins (owner 25 Dec): 1,000 -> 100, 10,000 -> 300, 50,000 -> 700, 100,000 -> 1,000,
/// above that 1 of every 100. Shown in the game before anybody plays and on the win card. Mehfil keeps the full win.
int beansFor(int n) {
  if (kVibe || n <= 0) return max(0, n);
  const p = [(0, 0), (1000, 100), (10000, 300), (50000, 700), (100000, 1000)];
  if (n >= p.last.$1) return n ~/ 100;
  for (var i = 1; i < p.length; i++) {
    if (n > p[i].$1) continue;
    final a = p[i - 1], b = p[i];
    return max(1, a.$2 + (n - a.$1) * (b.$2 - a.$2) ~/ (b.$1 - a.$1));
  }
  return n ~/ 100;
}

/// a win in the chips it was played with (owner 28 Dec): with Beans "500 Beans", with coins "500 Coins", with both "300 Coins + 200 Beans"
String winText(int all, int beans) => [if (all - beans > 0 || beans <= 0) '${fmt(all - beans)} Coins', if (beans > 0) '${fmt(beans)} Beans'].join(' + ');

const kBeansTable = 'Win 1,000 = 1,000 Coins\nWin 10,000 = 10,000 Coins\nWin 50,000 = 50,000 Coins\nWin 100,000 = 100,000 Coins\nPlus Beans on top: 1 Bean for every 100 won';

/// today's winnings in the wheel games: four chests give extra Beans (500 / 50K / 1M / 10M won in a day)
const _steps = [500 * kCoinX, 50000 * kCoinX, 1000000 * kCoinX, 10000000 * kCoinX];
const _gift = [20 * kCoinX, 500 * kCoinX, 10000 * kCoinX, 100000 * kCoinX];

/// Mehfil: the same games with their scenery in other colours (degrees picked so nothing turns pink)
const _sceneTurn = {'wg_dt': 200, 'wg_hall': 120, 'wg_race': 120, 'wg_disco': 120, 'wg_s7': 200, 'wg_s_gem': 150, 'wg_s_mj': 90, 'wg_s_oly': 320, 'wg_s_red': 90, 'wg_sky': 320, 'wg_stadium': 40};
ColorFilter? _sceneFilter(String s) => kVibe ? hueFilter((_sceneTurn[s] ?? 0) * pi / 180) : null;

class _Day {
  static int won = 0;
  static Set<int> got = {};
  static String _d = '';
  static String get _today => DateTime.now().toIso8601String().substring(0, 10);
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final l = (p.getString('wheelDay_${Me.uid}') ?? '').split('|');
    _d = _today;
    final ok = l.length == 3 && l[0] == _d;
    won = ok ? int.tryParse(l[1]) ?? 0 : 0;
    got = ok ? {for (final x in l[2].split(',')) if (x.isNotEmpty) int.parse(x)} : {};
  }

  static Future<void> _save() async => (await SharedPreferences.getInstance()).setString('wheelDay_${Me.uid}', '$_d|$won|${got.join(',')}');
  /// without a win whose wheel still turns
  static int get seen => max(0, won - Held.day.values.fold(0, (a, b) => a + b));
  static void add(int n) {
    if (_d != _today) {
      _d = _today;
      won = 0;
      got = {};
    }
    won += n;
    _save();
  }
}

/// true chance of an item, the same rule the server uses: 1 / x^luck shared out to 100%. luck 1 = normal; the owner can set
/// it a little up (small wins more often) or down (big wins more often) for everyone - the "?" page always shows it.
double wheelChance(WheelGame g, int i, [double luck = 1]) => pow(g.items[i].x, -luck) / g.items.fold<double>(0, (s, e) => s + pow(e.x, -luck));

/// coins played in rounds whose result is not paid yet (kept on the phone: closing the app never loses a win)
class _Pend {
  static List<Map<String, dynamic>> l = [];
  static bool _read = false;
  static Future<void> load() async {
    if (_read) return;
    _read = true;
    try {
      l = [for (final e in jsonDecode((await SharedPreferences.getInstance()).getString('wheelPend_${Me.uid}') ?? '[]') as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {}
  }

  static Future<void> save() async => (await SharedPreferences.getInstance()).setString('wheelPend_${Me.uid}', jsonEncode(l));
}

@visibleForTesting
void wheelPendForTest(List<Map<String, dynamic>> l) {
  _Pend.l = l;
  _Pend._read = true;
}

Future<void> openWheel(BuildContext context, WheelGame g) async {
  if (!AppCfg.gameOn(_nameOf(g))) {
    toast(context, 'This game is closed right now');
    return;
  }
  final p = await SharedPreferences.getInstance();
  if (p.getBool(kVibe ? 'wheelOk' : 'wheelOk2') != true) { // asked again: the Beans for a win changed (25 Dec)
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Only for 18 and older'),
        content: const Text('This is a game of luck - most rounds are lost.\n\nCoins you play are spent. A win is paid in the chips you played with: with Coins the full win in Coins, plus Beans of 1% of the win on top; with Beans the full win in Beans. '
            '${kVibe ? '' : 'A win with coins gives the full win in Coins, plus a few Beans:\n$kBeansTable\n\n'}'
            'Beans also get you frames, rides, mic waves${kVibe ? '' : ' and VIP'} for some days. They can not be changed into gold, gifts, diamonds or money.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Leave')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('I am 18 or older')),
        ],
      ),
    );
    if (ok != true) return;
    await p.setBool(kVibe ? 'wheelOk' : 'wheelOk2', true);
  }
  if (!context.mounted) return;
  MiniWheel.now.value = null; // a game is open: no little button
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => WheelSheet(g),
  );
}

String _nameOf(WheelGame g) => const {'bf': 'Bounty Football', 'lc': 'Luxury Car', 'sr': 'Speed Racing', 'gk': 'Greedy King', 'lk': 'Lucky 77', 'dt': 'Dragon Tiger', 's7': 'Super Lucky 777',
      'gs': 'Gem Slot', 'o7': 'Original 777', 'wc': 'Bounty Champions', 'ol': 'Olympus', 'ft': 'Fruit Turntable', 'lg': 'Lucky Gem', 'mj': 'Mega Jackpot', 'fr': 'Fast Racers'}[g.key] ?? g.title;
String wheelName(WheelGame g) => _nameOf(g);

/// the round (or shield) sign of a team / car
class WheelSign extends StatelessWidget {
  final WheelItem it;
  final double size;
  final bool shield;
  const WheelSign(this.it, {super.key, required this.size, this.shield = false});
  @override
  Widget build(BuildContext context) {
    final art = it.art.isEmpty
        ? null
        : Image.asset(it.art.startsWith('wg_') ? 'assets/${it.art}.webp' : 'assets/f3d/${it.art}.png',
            width: it.base.isEmpty ? size : size * 0.56, height: it.base.isEmpty ? size : size * 0.56, fit: BoxFit.contain, gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Icon(it.icon, size: size * 0.5, color: it.base.isEmpty ? it.b : Colors.white));
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        if (it.base.isNotEmpty)
          Transform.scale(
              scale: const {'wg_car4', 'wg_car8', 'wg_car9'}.contains(it.base) ? 1.25 : 1, // ovals and wings are wide, not high
              child: Image.asset('assets/${it.base}.webp', width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true, filterQuality: FilterQuality.medium)),
        if (art != null) Transform.translate(offset: Offset(0, it.base.isEmpty ? 0 : -size * 0.13), child: art),
      ]),
    );
  }
}

/// a round without a winning sign: it was played like every other one and paid nothing, so it shows as X0 in the game's own
/// colours (owner 1 Jan: the crossed circle looked as if the round had not been played at all)
class NoWinSign extends StatelessWidget {
  final WheelGame g;
  final double size;
  const NoWinSign(this.g, {super.key, required this.size});
  @override
  Widget build(BuildContext context) => Container(
        width: size * 0.88,
        height: size * 0.88,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [Color.lerp(g.board, Colors.black, 0.35)!, Color.lerp(g.ringCol, Colors.black, 0.55)!]),
          border: Border.all(color: g.rim, width: max(1, size * 0.055)),
        ),
        child: Text('X0', textScaler: TextScaler.noScaling, style: TextStyle(color: Colors.white, fontSize: size * 0.36, height: 1, fontWeight: FontWeight.w900)),
      );
}

class WheelSheet extends StatefulWidget {
  final WheelGame g;
  const WheelSheet(this.g, {super.key});
  @override
  State<WheelSheet> createState() => _WheelSheetState();
}

const _cycle = 45.0, _play = 30.0, _open = 31.0, _stop = 38.0, _seen = _stop + 1.2; // seconds: play 0-30, lights 31-38, result 38-45, _seen = the win card comes up
// the owner chooses in Games control: small or big chips, and the most one person can play in a round
List<int> get _chips => AppCfg.c['wheelBig'] == true
    ? const [500 * kCoinX, 1000 * kCoinX, 5000 * kCoinX, 50000 * kCoinX, 100000 * kCoinX]
    : kVibe
        ? const [20 * kCoinX, 100 * kCoinX, 500 * kCoinX, 1000 * kCoinX, 5000 * kCoinX]
        : const [500, 1000, 5000, 10000, 20000]; // owner 25 Dec: from 500 up to 20K
const _chipCol = [Color(0xFF23A84A), Color(0xFF2476E0), Color(0xFF9333D6), Color(0xFFC98A12), Color(0xFFD42A2A)];
// the car games (owner 28 Dec, from the owner's screenshots)
const _chipCar = [Color(0xFF12A012), Color(0xFF1C62C8), Color(0xFF9A28C8), Color(0xFFC41C1C), Color(0xFFD08A08)];
const _chipLux = [Color(0xFF5FD80C), Color(0xFF1478E8), Color(0xFFE02A20), Color(0xFFE01CD8), Color(0xFFE8A010)];
List<Color> _chipsOf(String kind) => kind == 'luxury' ? _chipLux : (kind == 'cars' ? _chipCar : _chipCol);
int get _maxRound => ((AppCfg.c['wheelMax'] as num?) ?? 100000).toInt() * kCoinX; // 0 = no limit

// remembered while the app is open, so a minimized game comes back as it was
final _lastOf = <String, Map<int, int>>{};
bool? _beansOf;

/// my round, settled already (won = 0: lost); the game can be closed and opened again before its lights stop
class _Win {
  final int round, won, wonB;
  final Map<int, int> mine;
  bool told = false; // the room knows it
  _Win(this.round, this.won, this.wonB, this.mine);
}

final _lastWin = <String, _Win>{};

class _WheelSheetState extends State<WheelSheet> {
  WheelGame get g => widget.g;
  Timer? _t, _flushT;
  StreamSubscription? _sub;
  int? _off; // server clock - phone clock
  int round = -1;
  double t = 0;
  int? result; // of this round, known only after the play time
  bool asking = false;
  DateTime _nextAsk = DateTime(2000);
  int _fails = 0; // answers missed one after the other
  double? _gotAt; // when this round's result came (seconds of the round), if the lights were already running
  List<int> hist = [];
  Map<int, int> mine = {}, last = {}, _send = {};
  Map<int, int> total = {};
  List<Map<String, dynamic>> winners = [];
  int chip = 0, won = 0, wonB = 0, _n = 0; // wonB = the part of [won] that was played with Beans and is paid in Beans
  int face = 0; // what the signs paid this round, before it was changed into Beans
  double luck = 1, wins = 100; // wins = of 100 rounds, how many have a winning sign
  bool beans = false, paid = false;
  String err = '';
  final rnd = Random();
  // coins thrown up on the board (owner 23 Dec): mine from my chip, other people's from the bottom edge
  final _stackKey = GlobalKey();
  final _spots = <int, GlobalKey>{}, _trays = <int, GlobalKey>{};
  GlobalKey _spot(int i) => _spots.putIfAbsent(i, () => GlobalKey());
  GlobalKey _tray(int i) => _trays.putIfAbsent(i, () => GlobalKey());
  final _flyKey = GlobalKey<_CoinThrowState>();
  Map<int, int>? _others; // what other people had on every sign at the last look (null = just opened)

  Offset? _mid(GlobalKey k) {
    final a = k.currentContext?.findRenderObject(), b = _stackKey.currentContext?.findRenderObject();
    if (a is! RenderBox || b is! RenderBox || !a.hasSize || !b.hasSize) return null;
    return a.localToGlobal(a.size.center(Offset.zero), ancestor: b);
  }

  void _throw(int i, int amount, {bool me = false}) {
    if (!mounted) return;
    final to = _mid(_spot(i)), box = _stackKey.currentContext?.findRenderObject();
    if (to == null || box is! RenderBox || !box.hasSize) return;
    var c = 0; // the biggest chip that fits the amount
    for (var k = 0; k < _chips.length; k++) {
      if (_chips[k] <= amount) c = k;
    }
    final n = (amount / _chips[c]).ceil().clamp(1, me ? 4 : 6);
    for (var k = 0; k < n; k++) {
      final from = (me ? _mid(_tray(c)) : null) ?? Offset(box.size.width * (0.08 + rnd.nextDouble() * 0.84), box.size.height + 20);
      _flyKey.currentState?.add(from, to + Offset((rnd.nextDouble() - 0.5) * 34, (rnd.nextDouble() - 0.5) * 16), c, k * 0.09 + (me ? 0 : rnd.nextDouble() * 0.5));
    }
  }

  @override
  void initState() {
    super.initState();
    beans = _beansOf ?? (Me.beansNow >= _chips.first && !Me.isOwner);
    last = Map.of(_lastOf[g.key] ?? const {});
    _Pend.load().then((_) => _ask());
    _Day.load();
    _t = Timer.periodic(const Duration(milliseconds: 33), (_) => _tick());
    _flushT = Timer.periodic(const Duration(seconds: 3), (_) => _flush());
  }

  @override
  void dispose() {
    _t?.cancel();
    _flushT?.cancel();
    _tellLater();
    _flush();
    _sub?.cancel();
    super.dispose();
  }

  DocumentReference<Map<String, dynamic>> _doc(int r) => Cloud.db.collection('wheel').doc('${g.key}_$r');

  /// time + last results + results of rounds I still have coins in
  Future<void> _ask() async {
    if (asking || DateTime.now().isBefore(_nextAsk)) return;
    asking = true;
    _nextAsk = DateTime.now().add(const Duration(milliseconds: 1500));
    try {
      final a = DateTime.now().millisecondsSinceEpoch;
      final want = <int>{if (round >= 0) round, for (final p in _Pend.l) if (p['g'] == g.key) (p['r'] as num).toInt()}.take(20).toList();
      final x = await Guard.post('/ban/wheel', {'g': g.key, 'rounds': want, 'v': 2}).timeout(Duration(seconds: min(15, 5 + 4 * _fails))); // one lost answer must not hold the whole round: ask again (a slow line gets more time)
      final z = DateTime.now().millisecondsSinceEpoch;
      if (x['ok'] != true) throw x['error'] ?? 'Error';
      // a slow answer tells the time badly: it only counts when the clock is unknown or really wrong
      final off = (x['now'] as num).toInt() - (a + z) ~/ 2;
      if (_off == null || z - a < 1500 || (off - _off!).abs() > z - a) _off = off;
      final res = (x['res'] as Map?) ?? const {};
      luck = ((x['luck'] as num?) ?? 1).toDouble();
      wins = ((x['wins'] as num?) ?? 100).toDouble();
      hist = [for (final h in (x['hist'] as List?) ?? const []) (h as num).toInt()];
      if (res['$round'] is num && result == null) {
        if (t > _open) _gotAt = t;
        result = (res['$round'] as num).toInt();
      }
      _pay(res);
      err = '';
      _fails = 0;
    } catch (e) {
      _fails++;
      err = '$e'.contains('update the app') ? 'Please update the app' : 'No connection - trying again...';
    }
    asking = false;
    if (mounted) setState(() {});
  }

  /// one receipt for 10 minutes of a game: what was played, what was won (a win paid in Beans gets its own receipt, named in Beans)
  void _slip({int coins = 0, int won = 0, int chips = 0, bool beans = false}) => Ledger.more(beans ? 'game_${g.key}b' : 'game_${g.key}', 'Game',
      (n, c, w) => beans ? 'Game ${g.key}: won $w Beans' : 'Game ${g.key}: played ${-c} coins ($n taps), won $w Coins', n: chips, coins: coins, gems: won, minutes: 10);

  /// pays every finished round exactly once (this round's win is shown when the lights stop)
  void _pay(Map res) {
    var got = 0, gotB = 0, day = 0, late = 0, lateB = 0;
    final left = <Map<String, dynamic>>[];
    for (final p in _Pend.l) {
      final w = res['${p['r']}'];
      if (p['g'] != g.key || w is! num) {
        left.add(p);
        continue;
      }
      final r = (p['r'] as num).toInt();
      // just opened while the lights of this round run: it is paid a moment later, as the round on the screen
      if (r != round && _till(r, _seen) > Duration.zero) {
        left.add(p);
        continue;
      }
      final i = w.toInt();
      final all = i < 0 ? 0 : (((p['b'] as Map)['$i'] as num?) ?? 0).toInt() * g.items[i].x; // -1 = no-win round
      final cw = i < 0 || p['c'] is! Map ? 0 : (((p['c'] as Map)['$i'] as num?) ?? 0).toInt() * g.items[i].x; // the part of the win played with coins ('c' in the record); the rest was played with Beans
      got += cw; // owner 26 Dec: a win is paid in the chips it was played with - the coins part in coins plus 1% of it in Beans, the Beans part in Beans (below)
      gotB += all - cw;
      day += all;
      if (r == round) {
        won = all;
        wonB = kVibe ? 0 : all - cw;
        face = all;
        final my = {for (final e in (p['b'] as Map).entries) int.parse('${e.key}'): (e.value as num).toInt()};
        // a lost round is kept too: opened again, the game must not say "You did not play this round"
        if (all <= 0) _lastWin[g.key] = _Win(r, 0, 0, my)..told = true;
        if (all > 0) {
          // saved now, seen when the lights have stopped
          Held.add(g.key, gold: cw, beans: all - cw + cw ~/ 100, day: all, wait: _till(r, _seen));
          _lastWin[g.key] = _Win(r, won, wonB, my);
          if (!mounted) _tellLater(); // closed while the answer was on its way
        }
      } else {
        late += all;
        lateB += kVibe ? 0 : all - cw;
      }
    }
    if (left.length == _Pend.l.length) return;
    if (late > 0) _news(late - lateB, lateB);
    _Pend.l = left;
    _Pend.save();
    if (got > 0 || gotB > 0) {
      Me.gold += got;
      Me.beans += gotB + got ~/ 100;
      if (got > 0) _slip(won: got);
      if (gotB > 0) _slip(won: gotB, beans: true);
      _Day.add(day);
      Me.save();
      if (!Me.isOwner && Cloud.user != null) {
        wheelDayDoc(g.key).set({
          'w': FieldValue.increment(got + gotB),
          'u': {Cloud.user!.uid: {'n': Me.name, 'sid': Me.shownId, 'x': FieldValue.increment(got + gotB)}}
        }, SetOptions(merge: true)).catchError((_) {});
      }
    }
    // a round whose result came too late to be shown (weak line, minimized): say that the win is there
    if (late > 0 && mounted) toast(context, 'Your last round won ${winText(late, lateB)}');
    if (won > 0 && Cloud.user != null && !Me.hidden) {
      _doc(round).set({
        'w': {Cloud.user!.uid: {'n': Me.name, 'x': won, 'xb': wonB, 'sid': Me.shownId}} // xb = the Beans part; the DP is looked up by ID (WinDp)
      }, SetOptions(merge: true)).catchError((_) {});
    }
  }

  /// how long until second [at] of round [r]
  Duration _till(int r, double at) => Duration(milliseconds: ((r * _cycle + at) * 1000).round() - DateTime.now().millisecondsSinceEpoch - (_off ?? 0));

  String get _room => Updater.inRoom.isNotEmpty ? Updater.inRoom : MiniRoom.roomId;

  /// the room sees my win on the dragon banner (winstrip.dart)
  void _news(int coins, int beans, [String? room]) =>
      unawaited(WinNews.tell(Cloud.db.collection('rooms'), room ?? _room, g.key, coins: coins, beans: beans));

  /// the room hears of this round's win when I see it myself
  double get _tellAt => g.kind == 'slots' ? _stop + 2.4 : _seen;

  void _tellWin([String? room]) {
    final w = _lastWin[g.key];
    if (w == null || w.told) return;
    w.told = true;
    _news(w.won - w.wonB, w.wonB, room);
  }

  /// the game was closed before its lights stopped: the room still hears of the win only then
  void _tellLater() {
    final w = _lastWin[g.key];
    if (w == null || w.told) return;
    final wait = _till(w.round, _tellAt), room = _room;
    if (wait <= Duration.zero) return _tellWin(room);
    Timer(wait, () {
      if (identical(_lastWin[g.key], w)) _tellWin(room);
    });
  }

  void _tick() {
    if (!mounted) return;
    if (won > 0 && t >= _tellAt) _tellWin();
    // smooth only while the lights / wheel run; otherwise ten times a second is enough
    if (++_n % 3 != 0 && (t < _open - 0.2 || t > _stop + (g.kind == 'slots' ? 2.4 : 0.2))) return;
    if (_off == null) {
      _ask();
      return;
    }
    final now = (DateTime.now().millisecondsSinceEpoch + _off!) / 1000;
    final r = roundOf(now, _cycle, round);
    t = max(0.0, now - r * _cycle);
    if (r != round) {
      _flush();
      final first = round < 0;
      if (mine.isNotEmpty) last = _lastOf[g.key] = Map.of(mine);
      if (result != null && r == round + 1) hist = [result!, ...hist.take(11)];
      round = r;
      result = null;
      _gotAt = null;
      won = wonB = face = 0;
      mine = {};
      // opened again (minimized before): the coins I already have in this round are still there
      if (first) {
        for (final p in _Pend.l) {
          if (p['g'] == g.key && p['r'] == r) mine = {for (final e in (p['b'] as Map).entries) int.parse('${e.key}'): (e.value as num).toInt()};
        }
        final w = _lastWin[g.key];
        if (w != null && w.round == r) {
          mine = Map.of(w.mine);
          won = face = w.won;
          wonB = w.wonB;
        }
      }
      _others = first ? null : {};
      total = {};
      winners = [];
      _sub?.cancel();
      _sub = _doc(r).snapshots().listen((s) {
        final d = s.data() ?? const {};
        final b = (d['b'] as Map?) ?? const {};
        final w = [for (final v in ((d['w'] as Map?) ?? const {}).values) Map<String, dynamic>.from(v as Map)]..sort((p, q) => ((q['x'] ?? 0) as num).compareTo((p['x'] ?? 0) as num));
        if (!mounted) return;
        final now = {for (final e in b.entries) int.parse(e.key.toString()): (e.value as num).toInt()};
        final before = _others, oth = <int, int>{};
        for (final e in now.entries) {
          oth[e.key] = max(0, e.value - ((mine[e.key] ?? 0) - (_send[e.key] ?? 0)));
          final more = oth[e.key]! - (before?[e.key] ?? 0);
          if (before != null && more > 0 && canPlay) _throw(e.key, more);
        }
        _others = oth;
        setState(() {
          total = now;
          winners = w.take(3).toList();
        });
      }, onError: (_) {});
      if (rnd.nextInt(4) == 0) _doc(r - 40).delete().catchError((_) {}); // old rounds are cleaned up
      _nextAsk = DateTime(2000);
      _ask();
    }
    if (t >= _open && result == null) _ask();
    setState(() {});
  }

  bool get canPlay => _off != null && t < _play;

  bool _bet(int i, int n) {
    if (!canPlay) {
      toast(context, 'Wait for the next round');
      return false;
    }
    if (mine.values.fold<int>(0, (a, b) => a + b) + n > _maxRound && _maxRound > 0) {
      toast(context, 'Most ${fmt(_maxRound)} in one round');
      return false;
    }
    if (beans) {
      if (Me.beansNow < n) {
        toast(context, 'Not enough beans - tap the balance to play with $kCoinName');
        return false;
      }
      Me.beans -= n;
    } else if (!Me.spend(n, game: true, what: '')) {
      toast(context, 'Not enough $kCoinName');
      return false;
    }
    _slip(coins: beans ? 0 : -n, chips: 1);
    mine[i] = (mine[i] ?? 0) + n;
    _send[i] = (_send[i] ?? 0) + n;
    var p = _Pend.l.where((e) => e['g'] == g.key && e['r'] == round).firstOrNull;
    if (p == null) {
      p = {'g': g.key, 'r': round, 'b': <String, dynamic>{}};
      _Pend.l.add(p);
    }
    final b = p['b'] as Map;
    b['$i'] = ((b['$i'] as num?) ?? 0) + n;
    if (!beans) {
      final c = (p['c'] ??= <String, dynamic>{}) as Map;
      c['$i'] = ((c['$i'] as num?) ?? 0) + n;
    }
    _Pend.save();
    Me.save();
    _throw(i, n, me: true);
    setState(() {});
    return true;
  }

  void _flush() {
    if (_send.isEmpty || round < 0) return;
    final s = _send;
    _send = {};
    _doc(round).set({
      'b': {for (final e in s.entries) '${e.key}': FieldValue.increment(e.value)}
    }, SetOptions(merge: true)).catchError((_) {});
    if (!Me.isOwner) {
      wheelDayDoc(g.key).set({'p': FieldValue.increment(s.values.fold<int>(0, (a, b) => a + b))}, SetOptions(merge: true)).catchError((_) {});
    }
  }

  void _repeat() {
    if (last.isEmpty) {
      toast(context, 'Nothing played before');
      return;
    }
    if (mine.isNotEmpty) return;
    final all = last.values.fold<int>(0, (a, b) => a + b);
    if ((beans ? Me.beansNow : Me.goldNow) < all) {
      toast(context, 'Not enough ${beans ? 'beans' : kCoinName}');
      return;
    }
    for (final e in last.entries) {
      if (!_bet(e.key, e.value)) break;
    }
  }

  /// the place on the ring where the light stops (a sign that stands there more than once takes turns)
  int _endOf(int item, int r) {
    final l = [for (var k = 0; k < g.ring.length; k++) if (g.ring[k] == item) k];
    return l.isEmpty ? 0 : l[max(0, r) % l.length];
  }

  /// how far the light / wheel has run, in places (null = not running)
  double? get _spin {
    if (t < _open || !_known) return null;
    final n = g.ring.length;
    if (result == null) return spinWait(t, _open, n); // the answer is on its way: the lights keep running
    final end = _endOf(result!, round);
    final miss = result! < 0 ? 0.5 : 0.0; // no win: the turning wheel stops on a line, the light goes out
    if (t >= _stop) return end + miss;
    final at = _gotAt ?? _open;
    return spinTo(t, at, _stop, spinWait(at, _open, n), end + miss, n);
  }

  int? get _light => _spin == null || (result != null && result! < 0 && t >= _stop) ? null : _spin!.floor() % g.ring.length;

  void _rules() {
    final back = [for (var i = 0; i < g.items.length; i++) wheelChance(g, i, luck) * g.items[i].x * wins / 100];
    showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(_nameOf(g)),
          content: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Put chips on one or more signs in 30 seconds. ${g.kind == 'slots' ? 'Three reels turn: three signs alike win' : 'The light stops on one sign'}: chips on it win its X times, all other chips are lost.\n\n'
                  '${kVibe ? '' : 'IMPORTANT - what you get for a win:\nPlayed with coins, the win is paid in Coins:\n$kBeansTable\nPlayed with Beans, you get the full win in Beans.\n\n'}'
                  'The server picks the result by these chances. They are the same for everyone and do not depend on who plays or how much:'),
              const SizedBox(height: 8),
              for (var i = 0; i < g.items.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    WheelSign(g.items[i], size: 24, shield: g.shield),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${g.items[i].name}  x${g.items[i].x}')),
                    Text('${(wheelChance(g, i, luck) * wins).toStringAsFixed(1)}%'),
                  ]),
                ),
              if (wins < 100) Row(children: [NoWinSign(g, size: 26), const SizedBox(width: 8), const Expanded(child: Text('No winning sign: all chips of the round are lost')), Text('${(100 - wins).toStringAsFixed(0)}%')]),
              const SizedBox(height: 8),
              Text('Over a long time about ${(100 * back.reduce(min)).toStringAsFixed(0)}-${(100 * back.reduce(max)).toStringAsFixed(0)} of every 100 played are won${kVibe ? ' as Coins' : ' as shown above'}, by the sign you choose.\n\n'
                  'Beans can not be changed into gold, diamonds or money.${kVibe ? '' : ' Get frames, rides, mic waves and VIP days with them in the Beans shop.'} Only for 18 and older. Play for fun and stop when it is not fun.'),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
  }

  // ------------------------------------------------------------ pieces every game uses
  String _k(int n) => n >= 1000000 ? '${n ~/ 1000000}M' : n >= 1000 ? '${n ~/ 1000}K' : '$n';
  int get _roundNo => round < 0 ? 0 : round % 1920 + 1; // of this day (a new round every 45 s)
  bool get _known => _off != null;

  Widget _rb(IconData i, VoidCallback f, List<Color> c, {double s = 36, bool square = false}) => GestureDetector(
        onTap: f,
        child: Container(
          width: s,
          height: s,
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(square ? s * 0.26 : s),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c),
            border: Border.all(color: square ? const Color(0xFF3A3205) : Colors.white, width: square ? 2 : 1.6),
            boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
          ),
          child: Icon(i, size: s * 0.58, color: square ? const Color(0xFF3A3205) : Colors.white),
        ),
      );

  Widget _money({double size = 15}) => Row(mainAxisSize: MainAxisSize.min, children: [
        BeanCoin(beans: beans, size: size + 7),
        const SizedBox(width: 3),
        Text(fmt(beans ? Me.beansNow : Me.goldNow), style: TextStyle(fontSize: size, fontWeight: FontWeight.w900)),
        Icon(Icons.swap_horiz_rounded, size: size + 2),
      ]);

  void _swap() {
    setState(() => _beansOf = beans = !beans);
    toast(context, beans ? 'Playing with Beans' : 'Playing with $kCoinName');
  }

  void _openShop() => Navigator.push(context, MaterialPageRoute(builder: (_) => const BeansShopPage())).then((_) {
        if (mounted) setState(() {});
      });

  /// today's winners of this game (real players only) + today's chests
  void _ranking() => showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xFF1C1430),
        isScrollControlled: true,
        builder: (c) => SafeArea(
          child: SizedBox(
            height: MediaQuery.of(c).size.height * 0.6,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                Text('${_nameOf(g)} - today\'s winners', style: const TextStyle(color: Color(0xFFFFE27A), fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                const WinChests(),
                const SizedBox(height: 6),
                Expanded(child: WheelRank(g.key)),
                TextButton.icon(
                    onPressed: () {
                      Navigator.pop(c);
                      _openShop();
                    },
                    icon: const Icon(Icons.storefront_rounded, color: Color(0xFFFFC65C)),
                    label: const Text('Beans shop', style: TextStyle(color: Color(0xFFFFC65C)))),
              ]),
            ),
          ),
        ),
      );

  /// alarm clock with the seconds left
  Widget _clock(double s) {
    final left = canPlay ? (_play - t).ceil() : 0;
    final hot = canPlay && left <= 5;
    return SizedBox(
      width: s,
      height: s,
      child: Stack(alignment: Alignment.center, children: [
        for (final x in const [-0.72, 0.72])
          Align(
              alignment: Alignment(x, -0.95),
              child: Container(width: s * 0.3, height: s * 0.24, decoration: BoxDecoration(borderRadius: BorderRadius.circular(s), color: const Color(0xFFFFB02E)))),
        Container(
          width: s * 0.82,
          height: s * 0.82,
          margin: EdgeInsets.only(top: s * 0.12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: hot ? const [Color(0xFFFF6B5A), Color(0xFFB01414)] : const [Color(0xFF5BE05B), Color(0xFF0E8A2A)]),
            border: Border.all(color: const Color(0xFFFFD98A), width: s * 0.07),
          ),
          child: Text(!_known ? '..' : (canPlay ? '$left' : '-'), style: TextStyle(color: Colors.white, fontSize: s * 0.36, fontWeight: FontWeight.w900)),
        ),
      ]),
    );
  }

  Widget _chipW(int i, double s) {
    final lux = g.kind == 'luxury', l = _chipsOf(g.kind), c = l[i % l.length];
    return Container(
      width: s,
      height: s,
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 4, offset: Offset(0, 2))]),
      child: CustomPaint(
        painter: _ChipPaint(c, light: lux, plain: g.kind == 'cars'),
        child: Center(
            child: Text(_k(_chips[i]),
                style: TextStyle(
                    color: lux ? c : Colors.white,
                    fontSize: s * (_chips[i] >= 100000 ? 0.24 : 0.3),
                    fontWeight: FontWeight.w900,
                    shadows: lux ? null : const [Shadow(color: Colors.black54, blurRadius: 2)]))),
      ),
    );
  }

  // the chips and the last results stand still: painted once, not with every step of the lights (the game ran heavy)
  Widget _chipRow(double s, {bool tray = false}) => RepaintBoundary(child: _chipRow0(s, tray));
  Widget _chipRow0(double s, bool tray) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < _chips.length; i++)
          GestureDetector(
            key: _tray(i),
            onTap: () => setState(() => chip = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: EdgeInsets.all(tray ? 7 : 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(tray ? 8 : s),
                color: tray ? const Color(0xCC1B1730) : null,
                border: Border.all(color: chip == i ? const Color(0xFFFFE04A) : (tray ? const Color(0xFF2F7A3A) : Colors.transparent), width: 3),
                boxShadow: chip == i ? const [BoxShadow(color: Color(0xAAFFE04A), blurRadius: 10)] : null,
              ),
              child: _chipW(i, s),
            ),
          ),
      ]);

  bool get _canRepeat => canPlay && mine.isEmpty && last.isNotEmpty;

  /// last results, the newest first with a NEW sign
  Widget _record(double s, {int n = 9}) => RepaintBoundary(child: _record0(s, n));
  Widget _record0(double s, int n) => Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (var i = 0; i < min(n, hist.length); i++)
          Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            if (hist[i] < 0) NoWinSign(g, size: s) else WheelSign(g.items[hist[i]], size: s, shield: g.shield),
            if (i == 0)
              Positioned(
                bottom: -5,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: const Color(0xFF1E90FF)),
                  child: const Text('new', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900, height: 1.25)),
                ),
              ),
          ]),
      ]);

  Widget _white(String a, [Color c = Colors.white, double s = 13]) =>
      Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontSize: s, fontWeight: FontWeight.w700, shadows: const [Shadow(color: Colors.black87, blurRadius: 3)]));

  Widget _stopGo(double d) => _known && t >= _play && t < _open + 0.4
      ? IgnorePointer(
          child: Text(t < _play + 0.8 ? 'STOP' : 'GO!',
              style: TextStyle(
                  fontSize: d * 0.17,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  color: const Color(0xFFFFE96B),
                  shadows: const [Shadow(color: Color(0xFFB85A00), blurRadius: 14)])),
        )
      : const SizedBox.shrink();

  // ------------------------------------------------------------ football + cars: the round board
  bool get _lux => g.kind == 'luxury';
  List<int> get _lay => _lux ? const [0, 1, 2, 3, 9, 8, 7, 6, 5, 4] : const [0, 1, 2, 3, 7, 6, 9, 8, 5, 4]; // which box stands where (left, right, next line ...)

  Widget _board(double d) {
    final light = _light;
    final show = result != null && t >= _stop;
    final pane = d * 0.752, hh = pane / 5;
    // where the sign stands, measured from the middle line (the round edge cuts the first and the last line)
    const far = [0.172, 0.222, 0.256, 0.236, 0.172];
    Widget cell(int pos) {
      final i = _lay[pos];
      final it = g.items[i];
      final left = pos.isEven;
      final my = mine[i] ?? 0, all = max(total[i] ?? 0, my);
      final hit = show && result == i;
      // Bounty Football: signs inside the boxes are small in every game (owner 23 Dec)
      final sz = d * (g.shield ? (pos < 2 || pos > 7 ? 0.077 : 0.092) : (pos < 2 || pos > 7 ? 0.07 : 0.088));
      final shift = pos < 2 ? d * 0.014 : (pos > 7 ? -d * 0.014 : 0.0);
      Widget at(double from, Widget w, double width, double height) => Positioned(
            left: left ? null : from,
            right: left ? from : null,
            top: hh / 2 - height / 2 + shift,
            width: width,
            height: height,
            child: w,
          );
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          key: _spot(i),
          onTap: () => _bet(i, _chips[chip]),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: hit ? const Color(0x88FFE04A) : (my > 0 ? const Color(0x2EFFFFFF) : null),
              border: Border.all(color: hit ? const Color(0xFFFFE04A) : Color.lerp(g.board, Colors.black, 0.35)!.withValues(alpha: 0.55), width: hit ? 2.5 : 0.8),
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              at(d * far[pos ~/ 2] - sz / 2, Opacity(opacity: hit || canPlay ? 1 : 0.8, child: WheelSign(it, size: sz, shield: g.shield)), sz, sz),
              at(
                  d * 0.016,
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: left ? Alignment.centerRight : Alignment.centerLeft,
                    child: Text(_lux ? 'X${it.x}' : 'x${it.x}',
                        style: TextStyle(color: Colors.white.withValues(alpha: hit || canPlay ? 1 : 0.8), fontSize: d * (g.shield ? 0.045 : 0.05), fontWeight: FontWeight.w700, shadows: const [Shadow(color: Colors.black38, blurRadius: 2)])),
                  ),
                  d * (_lux ? 0.125 : 0.115),
                  d * 0.06),
              if (all > 0)
                Positioned(
                  left: left ? null : d * 0.016,
                  right: left ? d * 0.016 : null,
                  // Luxury Car: the number stands over the X, as on the owner's screenshot
                  top: hh / 2 + shift + (_lux ? -d * 0.062 : d * 0.023),
                  child: Text(fmt(my > 0 ? my : all), // one number only (owner 23 Dec): mine in yellow, or everybody's in white
                      maxLines: 1, style: TextStyle(color: my > 0 ? const Color(0xFFFFE04A) : Colors.white, fontSize: d * 0.027, fontWeight: FontWeight.w800)),
                ),
            ]),
          ),
        ),
      );
    }

    final n = g.ring.length;
    final s = d * (_lux ? 0.064 : (g.kind == 'cars' ? 0.074 : 0.079)); // small signs (owner 28 Dec)
    return SizedBox(
      width: d,
      height: d,
      child: Stack(alignment: Alignment.center, children: [
        // Bounty Football: rim bulbs stay steady (owner: the running lights were too much); other games keep the blink
        Positioned.fill(child: CustomPaint(painter: _RimPaint(g.rim, g.ringCol, g.shield, g.shield ? 0 : (t * 2).floor() % 2, white: _lux))),
        SizedBox(
          width: pane,
          height: pane,
          child: ClipOval(
            child: DecoratedBox(
              // deep shiny board with light falling on it
              decoration: BoxDecoration(
                  gradient: RadialGradient(center: const Alignment(0, -0.45), radius: 1.05, colors: [Color.lerp(g.board, Colors.white, 0.16)!, g.board, Color.lerp(g.board, Colors.black, 0.42)!], stops: const [0, 0.45, 1])),
              child: Column(children: [
                for (var r = 0; r < 5; r++) Expanded(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [cell(r * 2), cell(r * 2 + 1)])),
              ]),
            ),
          ),
        ),
        for (var k = 0; k < n; k++)
          Transform.translate(
            offset: Offset(sin(2 * pi * k / n), -cos(2 * pi * k / n)) * (d * 0.417),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // the running light has a tail of three
                boxShadow: light != null && (light - k) % n < (t >= _stop ? 1 : 4)
                    ? [BoxShadow(color: Color.fromRGBO(255, 233, 107, 1 - ((light - k) % n) * 0.24), blurRadius: 10, spreadRadius: 4)]
                    : null,
              ),
              child: WheelSign(g.items[g.ring[k]], size: light == k ? s * 1.15 : s, shield: g.shield),
            ),
          ),
        _stopGo(d),
      ]),
    );
  }

  Widget _repeatRound(double s) => GestureDetector(
        onTap: _canRepeat ? _repeat : null,
        child: Container(
          width: s,
          height: s,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _canRepeat ? const [Color(0xFFFFE27A), Color(0xFFE07A10)] : const [Color(0xFFF2F2F2), Color(0xFF8D8D8D)]),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 5, offset: Offset(0, 3))],
          ),
          child: Text('REPEAT', style: TextStyle(fontSize: s * 0.19, fontWeight: FontWeight.w900, color: _canRepeat ? const Color(0xFF5A2600) : const Color(0xFF5E5E5E))),
        ),
      );

  /// Bounty Football only (added like the owner's videos): the full banner over the board -
  /// START SELECTION while a new round opens, STOP SELECTION once the time to play is over.
  Widget _bfBanner(double d) {
    if (!_known) return const SizedBox.shrink();
    final start = canPlay && t < 2.5;
    final stop = !canPlay && result == null;
    if (!start && !stop) return const SizedBox.shrink();
    return IgnorePointer(
      child: Center(
        child: Container(
          width: d * 0.94,
          padding: EdgeInsets.symmetric(vertical: d * 0.02),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF8A3BE0), Color(0xFF4A10B0), Color(0xFF8A3BE0)]),
            border: Border.all(color: const Color(0xFFFFD98A), width: 1.4),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3))],
          ),
          child: Text(stop ? 'STOP SELECTION' : 'START SELECTION',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Colors.white,
                  fontSize: d * 0.052,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 3)])),
        ),
      ),
    );
  }

  Widget _football(Size sz, int all, int my) {
    final d = min(sz.width * 0.95, sz.height * 0.45);
    const c = [Color(0xFF8CEB7A), Color(0xFF1F9A34), Color(0xFF0F6A22)];
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 8),
      Text(g.title,
          style: const TextStyle(
              fontSize: 25, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white, shadows: [Shadow(color: Color(0xFF12309A), offset: Offset(0, 3), blurRadius: 3)])),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(children: [
          _rb(Icons.reply_rounded, () => Navigator.pop(context), c),
          const Spacer(),
          GestureDetector(
            onTap: _swap,
            child: Container(
              height: 31,
              width: sz.width * 0.47,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9AF08A), Color(0xFF35A845), Color(0xFF14702A)], stops: [0, 0.45, 1]),
                border: Border.all(color: const Color(0xFFA8F5B0), width: 1.1),
                boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4, offset: Offset(0, 2))],
              ),
              child: Row(children: [
                const Text('Balance :', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(width: 5),
                BeanCoin(beans: beans, size: 22),
                Expanded(
                    child: FittedBox(
                        fit: BoxFit.scaleDown, child: Text(fmt(beans ? Me.beansNow : Me.goldNow), style: const TextStyle(color: Color(0xFFFFF03A), fontSize: 17, fontWeight: FontWeight.w800)))),
                const Icon(Icons.swap_horiz_rounded, size: 21, color: Color(0xFFFFF03A)),
              ]),
            ),
          ),
          const Spacer(),
          _rb(Icons.person_search_rounded, _ranking, c),
          _rb(Icons.receipt_long_rounded, _rules, c),
        ]),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: sz.width,
        height: d,
        child: Stack(alignment: Alignment.center, children: [
          _board(d),
          Positioned(left: 0, right: 0, top: d * 0.4, child: _bfBanner(d)),
          Positioned(right: 4, top: 0, child: _clock(sz.width * 0.12)),
          Positioned(right: 14, bottom: 0, child: _repeatRound(sz.width * 0.118)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 2),
        child: Row(children: [_white(err.isNotEmpty ? err : 'Round:$_roundNo')]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 2),
        child: Row(children: [_white('All: ${fmt(all)}'), const Spacer(), _white('Me: ${fmt(my)}', my > 0 ? const Color(0xFFFFF03A) : Colors.white)]),
      ),
      SizedBox(
        width: sz.width,
        height: sz.width * 0.15,
        child: Stack(children: [
          Positioned.fill(child: Image.asset('assets/wg_strip.webp', fit: BoxFit.fill, gaplessPlayback: true)),
          Positioned.fill(left: sz.width * 0.095, right: sz.width * 0.095, child: _record(sz.width * 0.083, n: 8)),
        ]),
      ),
      const SizedBox(height: 14),
      _chipRow(sz.width * 0.115, tray: true),
      const SizedBox(height: 18),
    ]);
  }

  Widget _cars(Size sz, int all, int my) {
    final d = min(sz.width * 0.95, sz.height * 0.43);
    const c = [Color(0xFF7B7BFF), Color(0xFF2B2BB0)];
    final now = DateTime.now();
    Widget panel(Widget w, VoidCallback f) => Expanded(
          child: GestureDetector(
            onTap: f,
            child: Container(
              height: 54,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0xFF4A2E98), border: Border.all(color: const Color(0xFF6A4CC0))),
              child: w,
            ),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _rb(Icons.home_rounded, () => Navigator.pop(context), c),
        Expanded(
          child: Container(
            height: 28,
            alignment: Alignment.center,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0x661B1440), border: Border.all(color: const Color(0xFF6A55B8))),
            child: _white('${now.year} / ${now.month} / ${now.day}   Game $_roundNo', const Color(0xFFD9CCFF)),
          ),
        ),
        _rb(Icons.emoji_events_rounded, _ranking, c),
        _rb(Icons.format_list_bulleted_rounded, _rules, c),
      ]),
      SizedBox(
        width: sz.width,
        height: d + 14,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          _board(d),
          Positioned(left: 6, top: 0, child: _rb(Icons.storefront_rounded, _openShop, const [Color(0xFF5A6BB0), Color(0xFF26306A)], s: 40)),
          Positioned(right: 6, top: 0, child: _clock(sz.width * 0.14)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(children: [_white(err.isNotEmpty ? err : 'total bet  ${fmt(all)}'), const Spacer(), _white('my total bet  ${fmt(my)}')]),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A3BB0), Color(0xFF2A1C60)]),
        ),
        child: Column(children: [
          Row(children: [
            Expanded(child: _chipRow(sz.width * 0.105)),
            GestureDetector(
              onTap: _canRepeat ? _repeat : null,
              child: Container(
                height: 38,
                width: sz.width * 0.21,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(colors: _canRepeat ? const [Color(0xFFFF8A2A), Color(0xFFD8451A)] : const [Color(0xFFC8622A), Color(0xFF9A3A18)]),
                  border: Border.all(color: const Color(0xFFD5D8E8), width: 2),
                ),
                child: _white('Renew', Colors.white, 15),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            panel(
                Row(children: [
                  Avatar(Me.name, pic: Me.thumb, size: 40),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      _white(Me.name),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: DefaultTextStyle.merge(
                              style: const TextStyle(color: Colors.white), child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: _money(size: 14)))),
                    ]),
                  ),
                ]),
                _swap),
            panel(Row(mainAxisAlignment: MainAxisAlignment.center, children: [_white('Ranking', Colors.white, 15), const Icon(Icons.chevron_right_rounded, color: Colors.white70)]), _ranking),
          ]),
          Container(
            height: 48,
            margin: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0xFF211548), border: Border.all(color: const Color(0xFF3D2C80))),
            child: Row(children: [_white('record'), Expanded(child: _record(32, n: 8))]),
          ),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------ Luxury Car: the purple hall (owner 28 Dec, from the owner's screenshot)
  Widget _luxury(Size sz, int all, int my) {
    final w = sz.width, d = min(w * 0.775, sz.height * 0.38);
    const c = [Color(0xFF8A4AF0), Color(0xFF3A1290)];
    final now = DateTime.now();
    const edge = Color(0xFF8E6AE0);
    Widget pill(String a, int n, Color col) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0x99301470), border: Border.all(color: edge)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [_white('$a  ', const Color(0xFFBBA2F5)), _white(fmt(n), col)]),
        );
    Widget panel(Widget x, VoidCallback f) => Expanded(
          child: GestureDetector(
            onTap: f,
            child: Container(
              height: 54,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6A3FC8), Color(0xFF7A52D8)]),
                  border: Border.all(color: const Color(0xFF9A78EC))),
              child: x,
            ),
          ),
        );
    Widget bar(Widget x) => Container(
          height: 20,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), color: const Color(0xFF46209C)),
          child: FittedBox(fit: BoxFit.scaleDown, child: x),
        );
    final hit = result != null && result! >= 0 && t >= _stop ? g.items[result!] : null;
    final left = canPlay ? (_play - t).ceil() : 0;
    final rec = w * 0.082;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        const SizedBox(width: 6),
        _rb(Icons.home_rounded, () => Navigator.pop(context), c),
        Expanded(
          child: Container(
            height: 28,
            alignment: Alignment.center,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF2A1070), Color(0xFF5A2CC0), Color(0xFF2A1070)]), border: Border.all(color: edge)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _white('${now.year}/${now.month}/${now.day}', const Color(0xFFBBA2F5)),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Icon(Icons.sports_score_rounded, size: 17, color: Color(0xFFBBA2F5))),
              _white('Game $_roundNo'),
            ]),
          ),
        ),
        _rb(Icons.emoji_events_rounded, _ranking, c),
        _rb(Icons.format_list_bulleted_rounded, _rules, c),
        const SizedBox(width: 6),
      ]),
      const SizedBox(height: 6),
      // the board over the wheel: what is going on now
      Container(
        height: w * 0.135,
        margin: EdgeInsets.symmetric(horizontal: w * 0.043),
        alignment: Alignment.center,
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF35108A), Color(0xFF4E1CA8), Color(0xFF3A1290)]), border: Border.all(color: const Color(0xFF5A34B8))),
        child: Stack(alignment: Alignment.center, children: [
          for (var i = 0; i < 4; i++) Align(alignment: Alignment(-0.9 + i * 0.6, 0), child: Icon(Icons.chevron_right_rounded, size: w * 0.135, color: const Color(0x334A2CC0))),
          if (hit != null)
            Row(mainAxisSize: MainAxisSize.min, children: [WheelSign(hit, size: w * 0.09), const SizedBox(width: 8), _white('${hit.name}  X${hit.x}', const Color(0xFFFFE04A), 19)])
          else
            _white(err.isNotEmpty ? err : (canPlay ? 'Choose your cars' : 'Good luck!'), const Color(0xFFE4D6FF), 17),
        ]),
      ),
      const SizedBox(height: 6),
      SizedBox(
        width: w,
        height: d + w * 0.07,
        child: Stack(children: [
          Positioned(left: w * 0.555 - d / 2, bottom: 0, width: d, height: d, child: _board(d)),
          Positioned(left: w * 0.17, top: 0, child: _rb(Icons.storefront_rounded, _openShop, c, s: 38)),
          // the seconds left, as on a race clock
          Positioned(
            right: w * 0.065,
            top: 0,
            child: Container(
              width: w * 0.165,
              height: w * 0.115,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5A2AB8), Color(0xFF30106E)]),
                border: Border.all(color: const Color(0xFF9A5AF0), width: 2),
              ),
              child: Text(!_known ? '..' : left.toString().padLeft(2, '0'),
                  style: TextStyle(
                      color: canPlay && left <= 5 ? const Color(0xFFFF8A8A) : Colors.white,
                      fontSize: w * 0.082,
                      height: 1,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      shadows: const [Shadow(color: Color(0xFFC77AFF), blurRadius: 8)])),
            ),
          ),
          // last results, the newest on top
          Positioned(
            left: w * 0.045,
            bottom: d * 0.14,
            width: rec,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6A5AE8), Color(0xFF3A1A80), Color(0xFF9A3AF0)]),
                border: Border.all(color: edge),
              ),
              child: Column(children: [
                FittedBox(child: _white(' record ', Colors.white, 11)),
                for (var i = 0; i < min(6, hist.length); i++)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 11 : 7),
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                      if (hist[i] < 0) NoWinSign(g, size: rec * 0.76) else WheelSign(g.items[hist[i]], size: rec * 0.76),
                      if (i == 0)
                        Positioned(
                          top: -8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: const Color(0xFFE8303A)),
                            child: const Text('NEW', style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w900, height: 1.25)),
                          ),
                        ),
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(w * 0.07, 4, w * 0.08, 4),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [pill('Total bet', all, Colors.white), pill('My total bet', my, my > 0 ? const Color(0xFFFFF03A) : Colors.white)])),
          GestureDetector(
            onTap: _canRepeat ? _repeat : null,
            child: Container(
              height: 34,
              width: w * 0.195,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _canRepeat ? const [Color(0xFFB26BFF), Color(0xFF5A1AC8)] : const [Color(0xFF4A3478), Color(0xFF1E0F48)]),
                border: Border.all(color: const Color(0xFFCDB8FF), width: 1.6),
              ),
              child: _white('RENEW', _canRepeat ? Colors.white : const Color(0xFFA99BC8), 15),
            ),
          ),
        ]),
      ),
      // the chips stand in the edge of the table
      Stack(alignment: Alignment.topCenter, children: [
        Container(
          margin: EdgeInsets.only(top: w * 0.085, left: w * 0.03, right: w * 0.03),
          padding: EdgeInsets.fromLTRB(8, w * 0.075, 8, 10),
          decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: Color(0xFFB48CFF), width: 2)),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF6B3AD0), Color(0xFF3A1688), Color(0xFF42199A)]),
          ),
          child: Column(children: [
            Row(children: [
              panel(
                  Row(children: [
                    Avatar(Me.name, pic: Me.thumb, size: 38),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
                        _white(Me.name),
                        bar(DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: _money(size: 13)))),
                      ]),
                    ),
                  ]),
                  _swap),
              panel(
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Center(child: _white('Won today')),
                    bar(Text(fmt(_Day.seen), style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900))),
                  ]),
                  _ranking),
            ]),
            const SizedBox(height: 12),
            FittedBox(
              child: Text('LUXURY CAR',
                  style: TextStyle(
                      fontSize: w * 0.125,
                      height: 1.05,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      letterSpacing: 2,
                      color: const Color(0xFF6A3CD0),
                      shadows: const [Shadow(color: Color(0xFF240A5E), offset: Offset(0, 3), blurRadius: 2), Shadow(color: Color(0xFF8A5CF0), offset: Offset(0, -1))])),
            ),
          ]),
        ),
        Padding(padding: EdgeInsets.symmetric(horizontal: w * 0.07), child: _chipRow(w * 0.13)),
      ]),
    ]);
  }

  // ------------------------------------------------------------ Greedy King: food on a big wheel
  Widget _greedy(Size sz, int all, int my) {
    final w = sz.width;
    final h = min(w * 0.94, sz.height * 0.47); // the wheel's place
    final d = h * 0.245; // one food circle
    final r = h * 0.372;
    final light = _light;
    final show = result != null && t >= _stop;
    const c = [Color(0xFFFFFFFF), Color(0xFFFFF3B0)];
    final left = canPlay ? (_play - t).ceil() : 0;
    Widget food(int k) {
      final i = g.ring[k];
      final it = g.items[i];
      final m = mine[i] ?? 0, a = max(total[i] ?? 0, m);
      final on = light == k;
      return Transform.translate(
        offset: Offset(sin(2 * pi * k / 8), -cos(2 * pi * k / 8)) * r,
        child: GestureDetector(
          key: _spot(i),
          onTap: () => _bet(i, _chips[chip]),
          child: AnimatedScale(
            duration: const Duration(milliseconds: 120),
            scale: on ? 1.1 : 1,
            child: Container(
              width: d,
              height: d,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: on ? const Color(0xFFFF2A2A) : (m > 0 ? const Color(0xFFFF8A00) : const Color(0xFF3F63D8)), width: d * 0.06),
                boxShadow: [BoxShadow(color: show && on ? const Color(0xFFFFFFFF) : const Color(0x55103080), blurRadius: show && on ? 16 : 3, spreadRadius: show && on ? 5 : 1)],
              ),
              child: ClipOval(
                child: Column(children: [
                  Expanded(
                    flex: 11,
                    child: Container(
                      width: d,
                      color: Colors.white,
                      child: Stack(alignment: Alignment.center, children: [
                        Transform.translate(offset: Offset(-d * 0.08, d * 0.02), child: WheelSign(it, size: d * 0.38)),
                        Align(
                          alignment: const Alignment(0.72, 0.95),
                          child: Text('${it.x}X',
                              style: TextStyle(fontSize: d * 0.2, fontWeight: FontWeight.w900, color: const Color(0xFFFFE93A), shadows: const [
                                Shadow(color: Colors.black, offset: Offset(1, 1)),
                                Shadow(color: Colors.black, offset: Offset(-1, -1)),
                                Shadow(color: Colors.black, offset: Offset(1, -1)),
                                Shadow(color: Colors.black, offset: Offset(-1, 1)),
                              ])),
                        ),
                      ]),
                    ),
                  ),
                  Expanded(
                    flex: 9,
                    child: Container(
                      width: d,
                      decoration: const BoxDecoration(color: Color(0xFF93E6FF), border: Border(top: BorderSide(color: Colors.black, width: 1))),
                      padding: EdgeInsets.fromLTRB(d * 0.1, 1, d * 0.1, d * 0.06),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text('Total:${fmt(a)}', style: const TextStyle(color: Color(0xFF16324A), fontSize: 12, fontWeight: FontWeight.w600)),
                          Text(m > 0 ? fmt(m) : ' ', style: const TextStyle(color: Color(0xFFD42A2A), fontSize: 13, fontWeight: FontWeight.w900)),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    // one tap = the same chip on four foods (Salad: the four 5X, Pizza: the four big ones)
    Widget four(String name, List<int> ids, String art) => GestureDetector(
          onTap: () {
            for (final i in ids) {
              if (!_bet(i, _chips[chip])) break;
            }
          },
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            WheelSign(WheelItem(name, 0, Icons.restaurant_rounded, Colors.white, Colors.white, art), size: w * 0.115),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: const Color(0xFFFFB800), border: Border.all(color: Colors.black)),
              child: Text(name, style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w800)),
            ),
          ]),
        );
    Widget box(String a, String b) => Container(
          width: w * 0.16,
          padding: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: Colors.white, border: Border.all(color: Colors.black)),
          child: Column(children: [
            Text(a, style: const TextStyle(color: Colors.black87, fontSize: 11)),
            FittedBox(child: Text(b, style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w700))),
          ]),
        );
    Widget pill(String a, Widget b, [VoidCallback? f]) => Expanded(
          child: GestureDetector(
            onTap: f,
            child: Container(
              height: 42,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), color: Colors.white, border: Border.all(color: Colors.black)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(children: [
                  Text(a, style: const TextStyle(color: Colors.black87, fontSize: 12)),
                  DefaultTextStyle.merge(style: const TextStyle(color: Colors.black), child: IconTheme.merge(data: const IconThemeData(color: Colors.black54), child: b)),
                ]),
              ),
            ),
          ),
        );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _rb(Icons.home_rounded, () => Navigator.pop(context), c, square: true),
        _rb(Icons.storefront_rounded, _openShop, c, square: true),
        const SizedBox(width: 6),
        Text('Round:$_roundNo', style: const TextStyle(color: Color(0xFF3A3205), fontSize: 13, fontWeight: FontWeight.w600)),
        const Spacer(),
        _rb(Icons.emoji_events_rounded, _ranking, c, square: true),
        _rb(Icons.question_mark_rounded, _rules, c, square: true),
      ]),
      SizedBox(
        width: w,
        height: h,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: _FerrisPaint(r, h * 0.185, (t * 2).floor() % 2))),
          for (var k = 0; k < 8; k++) food(k),
          IgnorePointer(
            child: SizedBox(
              width: h * 0.31,
              height: h * 0.31,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.restaurant_rounded, color: Colors.white, size: h * 0.095),
                SizedBox(height: h * 0.035),
                Text(!_known ? 'Loading' : (canPlay ? 'Select Time' : (show ? 'Result' : 'Good luck')), style: TextStyle(color: Colors.white, fontSize: h * 0.037, fontWeight: FontWeight.w800)),
                Text(canPlay ? '${left}s' : (show ? (result! < 0 ? 'No win' : '${g.items[result!].x}X') : '...'), style: TextStyle(color: Colors.white, fontSize: h * 0.05, fontWeight: FontWeight.w900)),
              ]),
            ),
          ),
          Positioned(left: 4, bottom: 0, child: four('Salad', const [0, 1, 2, 3], 'green_salad')),
          Positioned(right: 4, bottom: 0, child: four('Pizza', const [4, 5, 6, 7], 'pizza')),
        ]),
      ),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        decoration: BoxDecoration(color: const Color(0xFF2CCBFF), borderRadius: const BorderRadius.vertical(top: Radius.circular(14)), border: Border.all(color: Colors.black, width: 1.4)),
        child: Column(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            for (var i = 0; i < _chips.length; i++)
              GestureDetector(
                onTap: () => setState(() => chip = i),
                child: Container(
                  width: w * 0.155,
                  height: w * 0.145,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: chip == i ? const Color(0xFFEE1B4A) : Colors.white,
                      border: Border.all(color: Colors.black, width: 1.2),
                      boxShadow: const [BoxShadow(color: Colors.black54, offset: Offset(0, 3))]),
                  child: Container(
                    width: w * 0.108,
                    height: w * 0.108,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle, gradient: const RadialGradient(colors: [Color(0xFFFFF27A), Color(0xFFE8C21E)]), border: Border.all(color: const Color(0xFFB08A00), width: 1.5)),
                    child: Text(_k(_chips[i]), style: TextStyle(color: const Color(0xFF0B4A7A), fontSize: w * 0.034, fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 7),
          Row(children: [
            box('Total', fmt(all)),
            Expanded(
                child: Text(err.isNotEmpty ? err : 'Salad and Pizza put your chip on four foods',
                    textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(color: Color(0xFF07364A), fontSize: 11.5, fontWeight: FontWeight.w600))),
            box('Mine', fmt(my)),
          ]),
        ]),
      ),
      Container(
        color: const Color(0xFFC00B2D),
        padding: const EdgeInsets.fromLTRB(6, 7, 6, 10),
        child: Column(children: [
          Row(children: [
            Avatar(Me.name, pic: Me.thumb, size: 38),
            pill('Balance', _money(size: 14), _swap),
            pill('Won today', Text(fmt(_Day.seen), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)), _ranking),
            GestureDetector(
              onTap: _canRepeat ? _repeat : null,
              child: Container(
                height: 40,
                width: w * 0.2,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _canRepeat ? const [Color(0xFFFFC94A), Color(0xFFE07A00)] : const [Color(0xFFE2E2E2), Color(0xFF9C9C9C)])),
                child: _white('Repeat', Colors.white, 16),
              ),
            ),
          ]),
          Container(
            height: 46,
            margin: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0xFFE0405C)),
            child: Row(children: [_white('result'), Expanded(child: _record(30))]),
          ),
          GestureDetector(
            onTap: _ranking,
            child: Container(
              height: 32,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: Colors.white, border: Border.all(color: Colors.black)),
              child: const Row(children: [
                Text('Big Winner', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
                Spacer(),
                Icon(Icons.emoji_events_rounded, color: Color(0xFFFFB02E)),
                Icon(Icons.chevron_right_rounded, color: Colors.black),
              ]),
            ),
          ),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------ Lucky 77: a turning wheel, three boxes
  Widget _lucky(Size sz, int all, int my) {
    final w = sz.width;
    final d = min(w * 0.72, sz.height * 0.35);
    const c = [Color(0xFFF07BFF), Color(0xFF9A12C8)];
    final n = g.ring.length;
    final show = result != null && t >= _stop;
    final left = canPlay ? (_play - t).ceil() : 0;
    // the wheel turns until the result stands at the top; before that it rests on the last result
    final pos = _spin ?? (hist.isEmpty ? 0.0 : _endOf(hist.first, round - 1) + (hist.first < 0 ? 0.5 : 0.0));
    Widget box(int i) {
      final it = g.items[i];
      final m = mine[i] ?? 0, a = max(total[i] ?? 0, m);
      final win = show && result == i;
      return Expanded(
        child: GestureDetector(
          key: _spot(i),
          onTap: () => _bet(i, _chips[chip]),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: win ? const [Color(0xFFFFE04A), Color(0xFFFF7A1A)] : const [Color(0xFF7A1290), Color(0xFFD012B8)]),
              border: Border.all(color: win ? Colors.white : const Color(0xFF1A0630), width: 2),
            ),
            child: Column(children: [
              Container(width: double.infinity, height: 24, color: const Color(0xAA1A1030), alignment: Alignment.center, child: _white(fmt(m > 0 ? m : a), m > 0 ? const Color(0xFFFFF03A) : Colors.white, 15)),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    WheelSign(it, size: 42),
                    const SizedBox(width: 6),
                    Text('x${it.x}', style: const TextStyle(color: Color(0xFFFFB02E), fontSize: 30, fontWeight: FontWeight.w900, shadows: [Shadow(color: Color(0xFF5A1500), offset: Offset(0, 2), blurRadius: 2)])),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _rb(Icons.reply_rounded, () => Navigator.pop(context), c, s: 40),
        const SizedBox(width: 6),
        _white('Round:$_roundNo', const Color(0xFFE6DAF5), 16),
        const Spacer(),
        _rb(Icons.storefront_rounded, _openShop, c, s: 40),
        _rb(Icons.question_mark_rounded, _rules, c, s: 40),
      ]),
      SizedBox(
        width: w,
        height: d * 1.12,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned.fill(child: CustomPaint(painter: _LuckyBack(d, (t * 3).floor() % 2))),
          SizedBox(
            width: d,
            height: d,
            child: Stack(alignment: Alignment.center, children: [
              Transform.rotate(
                angle: -pos * 2 * pi / n,
                child: SizedBox(
                  width: d * 0.89,
                  height: d * 0.89,
                  child: Stack(alignment: Alignment.center, children: [
                    Positioned.fill(child: CustomPaint(painter: _SectorPaint(g.ring))),
                    for (var k = 0; k < n; k++)
                      Transform.rotate(
                        angle: 2 * pi * k / n,
                        child: Transform.translate(offset: Offset(0, -d * 0.31), child: WheelSign(g.items[g.ring[k]], size: d * 0.155)),
                      ),
                  ]),
                ),
              ),
              Positioned.fill(child: CustomPaint(painter: _PointerPaint(n))),
              _white(canPlay ? '$left' : '0', const Color(0xFFFFE9A0), d * 0.075),
              _stopGo(d),
            ]),
          ),
          Positioned(left: 4, top: 0, child: _rb(Icons.emoji_events_rounded, _ranking, const [Color(0xFFFFE27A), Color(0xFFD08A10)], s: 46)),
          Positioned(
            right: 6,
            bottom: 0,
            child: GestureDetector(
              onTap: _canRepeat ? _repeat : null,
              child: Container(
                width: w * 0.17,
                height: w * 0.12,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    gradient: LinearGradient(
                        begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _canRepeat ? const [Color(0xFFE06BFF), Color(0xFFFF0A9A)] : const [Color(0xFF9A7AA8), Color(0xFF6E4A70)])),
                child: _white('Repeat', Colors.white, 15),
              ),
            ),
          ),
        ]),
      ),
      Container(
        height: 46,
        margin: const EdgeInsets.fromLTRB(10, 8, 10, 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), color: const Color(0x99D9D4F0), border: Border.all(color: const Color(0xFF4A4FC0), width: 2.5)),
        child: _record(34),
      ),
      Container(
        height: 104,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: const Color(0xFFB8864A)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [box(0), box(1), box(2)]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
        child: Row(children: [
          GestureDetector(
            onTap: _swap,
            child: Container(
              width: w * 0.35,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: const Color(0x77101040)),
              child: Row(children: [
                Avatar(Me.name, pic: Me.thumb, size: 36),
                const SizedBox(width: 5),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _white(err.isNotEmpty ? 'No net...' : Me.name, Colors.white, 12),
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DefaultTextStyle.merge(style: const TextStyle(color: Colors.white), child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: _money(size: 14)))),
                  ]),
                ),
              ]),
            ),
          ),
          Expanded(child: _chipRow(w * 0.095)),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------ Dragon and Tiger: two cards, the higher one wins
  late final _dayTop = wheelDayDoc(g.key).snapshots();

  /// the two cards that belong to this round's result (the same on every phone)
  ({int a, int b, int sa, int sb}) _cards2() {
    final q = Random(round * 31 + 7);
    final hi = 2 + q.nextInt(12), lo = 1 + q.nextInt(hi - 1); // 1 = A (low) ... 13 = K
    final sa = q.nextInt(4), sb = (sa + 1 + q.nextInt(3)) % 4;
    return switch (result) { 0 => (a: hi, b: lo, sa: sa, sb: sb), 2 => (a: lo, b: hi, sa: sa, sb: sb), 1 => (a: hi, b: hi, sa: sa, sb: sb), _ => (a: 0, b: 0, sa: 0, sb: 1) };
  }

  Widget _face(int v, int suit, double w) {
    final c = suit.isEven ? const Color(0xFFD0142A) : const Color(0xFF16181F);
    final n = v == 0 ? 'JOKER' : const {1: 'A', 11: 'J', 12: 'Q', 13: 'K'}[v] ?? '$v';
    final s = v == 0 ? '\u2605' : const ['\u2665', '\u2660', '\u2666', '\u2663'][suit];
    return Container(
      width: w,
      height: w * 1.47,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(w * 0.08), color: Colors.white, border: Border.all(color: const Color(0xFFC8CCD8))),
      child: Stack(children: [
        Positioned(
            left: w * 0.08,
            top: w * 0.04,
            child: Column(children: [
              Text(n, style: TextStyle(color: c, fontSize: v == 0 ? w * 0.17 : w * 0.32, height: 1.05, fontWeight: FontWeight.w900)),
              if (v > 0) Text(s, style: TextStyle(color: c, fontSize: w * 0.24, height: 1)),
            ])),
        Align(alignment: const Alignment(0.25, 0.45), child: Text(s, style: TextStyle(color: c, fontSize: w * 0.62, height: 1))),
      ]),
    );
  }

  /// a card that turns over in 3D between [from] and [from]+0.9 s
  Widget _flip(bool red, double w, double from, int v, int suit, bool win) {
    final p = result == null ? 0.0 : Curves.easeInOut.transform(((t - from) / 0.9).clamp(0.0, 1.0));
    final front = p > 0.5;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0016)
        ..rotateY(front ? (p - 1) * pi : p * pi),
      child: Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(w * 0.08),
            boxShadow: [BoxShadow(color: win ? const Color(0xFFFFE04A) : Colors.black54, blurRadius: win ? 22 : 8, spreadRadius: win ? 5 : 0, offset: win ? Offset.zero : const Offset(0, 4))]),
        child: front ? _face(v, suit, w) : Image.asset(red ? 'assets/wg_cardr.webp' : 'assets/wg_cardb.webp', width: w, height: w * 1.47, fit: BoxFit.fill, gaplessPlayback: true),
      ),
    );
  }

  Widget _dragon(Size sz, int all, int my) {
    final w = sz.width;
    const c = [Color(0xFF8A2A10), Color(0xFF4A0E08)];
    final show = result != null && t >= _stop;
    final cd = _cards2();
    Widget rb(IconData i, VoidCallback f) => GestureDetector(
          onTap: f,
          child: Container(
            width: 37,
            height: 37,
            margin: const EdgeInsets.all(4),
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c), border: Border.all(color: const Color(0xFFE8B84A), width: 2)),
            child: Icon(i, size: 21, color: const Color(0xFFF0B84A)),
          ),
        );
    Widget area(int i, String name, List<Color> col, String coin, Color ink) {
      final m = mine[i] ?? 0, a = max(total[i] ?? 0, m);
      final win = show && result == i;
      final q = Random(round * 5 + i);
      return Expanded(
        child: GestureDetector(
          key: _spot(i),
          onTap: () => _bet(i, _chips[chip]),
          child: Column(children: [
            SizedBox(
              height: w * 0.385,
              child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                Positioned.fill(
                    left: 4,
                    right: 4,
                    top: 12,
                    bottom: 8,
                    child: CustomPaint(painter: _DtBox(win ? const [Color(0xFFFFD04A), Color(0xFFC06A10)] : col))),
                Opacity(opacity: 0.4, child: Image.asset('assets/$coin.webp', width: w * 0.19, gaplessPlayback: true)),
                // chips: more on the box = more played by everybody (real players only)
                for (var k = 0; k < min(12, a == 0 ? 0 : 1 + (log(a) * 1.4).floor()); k++)
                  Align(
                    alignment: Alignment((q.nextDouble() - 0.5) * 1.05, (q.nextDouble() - 0.45) * 0.95),
                    child: _chipW(k % 3, w * 0.058),
                  ),
                Positioned(
                  top: 0,
                  child: Container(
                    width: 38,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: col.last, border: Border.all(color: const Color(0xFFE8C46A), width: 1.6)),
                    child: FittedBox(child: Padding(padding: const EdgeInsets.all(3), child: Text(name, style: TextStyle(color: ink, fontSize: 13, fontWeight: FontWeight.w800)))),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 1),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: col.last, border: Border.all(color: const Color(0xFFE8C46A), width: 1.4)),
                    child: Text('X${g.items[i].x}', style: TextStyle(color: ink, fontSize: 15, fontWeight: FontWeight.w900)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 3),
            // one number only (owner 23 Dec)
            Text(fmt(m > 0 ? m : a), style: TextStyle(color: m > 0 ? const Color(0xFFFFE04A) : Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
          ]),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: 6),
      Row(children: [
        rb(Icons.reply_rounded, () => Navigator.pop(context)),
        rb(Icons.groups_rounded, _ranking),
        Expanded(
          child: Container(
            height: 54,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: const Color(0x88100820)),
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _dayTop,
              builder: (_, s) {
                final u = ((s.data?.data()?['u'] as Map?) ?? const {}).values.whereType<Map>().toList()..sort((a, b) => ((b['x'] ?? 0) as num).compareTo((a['x'] ?? 0) as num));
                return Column(children: [
                  const Text('TOP 5', style: TextStyle(color: Color(0xFFFFC21A), fontSize: 10, height: 1.3, fontWeight: FontWeight.w900)),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    for (var i = 0; i < 5; i++)
                      SizedBox(
                        width: 30,
                        child: Column(children: [
                          if (i < u.length)
                            WinDp('${u[i]['n'] ?? '?'}', '${u[i]['sid'] ?? ''}', size: 24)
                          else
                            Container(width: 24, height: 24, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white54))),
                          Text(i < u.length ? '${u[i]['n'] ?? ''}' : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 9, height: 1.3)),
                        ]),
                      ),
                  ]),
                ]);
              },
            ),
          ),
        ),
        rb(Icons.storefront_rounded, _openShop),
        rb(Icons.question_mark_rounded, _rules),
      ]),
      SizedBox(height: sz.height * 0.012),
      Image.asset('assets/wg_dttitle.webp', height: sz.height * 0.135, fit: BoxFit.contain, gaplessPlayback: true),
      SizedBox(height: sz.height * 0.022),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _flip(true, w * 0.17, _open + 0.4, cd.a, cd.sa, show && result == 0),
        SizedBox(width: w * 0.2, height: w * 0.24, child: Stack(alignment: Alignment.center, children: [_clock(w * 0.17), _stopGo(w * 0.62)])),
        _flip(false, w * 0.17, _open + 3.2, cd.b, cd.sb, show && result == 2),
      ]),
      SizedBox(height: sz.height * 0.02),
      Container(
        height: 34,
        margin: EdgeInsets.symmetric(horizontal: w * 0.07),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), color: const Color(0x99000000)),
        child: Row(children: [const Text('Result:', style: TextStyle(color: Color(0xFFFF9A5A), fontSize: 14)), Expanded(child: _record(25))]),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(children: [
          area(0, 'Dragon', const [Color(0xCCB8242A), Color(0xEE7A1018)], 'wg_cd', const Color(0xFFFFB0A0)),
          area(1, 'Tie', const [Color(0xCC9A5A1A), Color(0xEE5A300A)], 'wg_cx', const Color(0xFFFFD34A)),
          area(2, 'Tiger', const [Color(0xCC1A3AB8), Color(0xEE0A1C7A)], 'wg_ct', const Color(0xFF9AC4FF)),
        ]),
      ),
      Padding(padding: const EdgeInsets.fromLTRB(8, 4, 8, 4), child: Row(children: [_white(err.isNotEmpty ? err : 'Round:$_roundNo', Colors.white70, 12)])),
      Container(
        decoration: const BoxDecoration(color: Color(0xFF450A08), border: Border(top: BorderSide(color: Color(0xFFE8A85A), width: 2))),
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        child: Column(children: [
          Row(children: [
            GestureDetector(
              onTap: _swap,
              child: Container(
                width: w * 0.2,
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0x99200404)),
                child: Row(children: [
                  BeanCoin(beans: beans, size: 22),
                  const SizedBox(width: 3),
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: Text(fmt(beans ? Me.beansNow : Me.goldNow), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)))),
                ]),
              ),
            ),
            Expanded(child: _chipRow(w * 0.098)),
            GestureDetector(
              onTap: _canRepeat ? _repeat : null,
              child: Container(
                width: w * 0.18,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(17),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF4A4A4A), Color(0xFF1A1A1A)]),
                    border: Border.all(color: const Color(0xFF9A9A9A))),
                child: Text('Repeat', style: TextStyle(color: _canRepeat ? const Color(0xFFFFC94A) : const Color(0xFF9A7A3A), fontSize: 15, fontWeight: FontWeight.w900)),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('Steps: Select amount \u2192 Tap Dragon, Tie or Tiger', style: TextStyle(color: Color(0xFFB87A72), fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------ Super Lucky 777: neon wheel in a hall
  Widget _super7(Size sz, int all, int my) {
    final w = sz.width;
    final d = min(w * 0.76, sz.height * 0.36);
    final n = g.ring.length;
    final show = result != null && t >= _stop;
    final pos = _spin ?? (hist.isEmpty ? 0.0 : _endOf(hist.first, round - 1) + (hist.first < 0 ? 0.5 : 0.0));
    const c = [Color(0xFF2AB8F0), Color(0xFFD02AE0)];
    Widget info(String a) => Expanded(
          child: Container(
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), gradient: const LinearGradient(colors: [Color(0xFF2A5AFF), Color(0xFF1A0AD0), Color(0xFF2A5AFF)])),
            child: FittedBox(child: _white(a, const Color(0xFFE0E4FF), 13)),
          ),
        );
    Widget box(int i) {
      final it = g.items[i];
      final m = mine[i] ?? 0, a = max(total[i] ?? 0, m);
      final win = show && result == i;
      return Expanded(
        child: GestureDetector(
          key: _spot(i),
          onTap: () => _bet(i, _chips[chip]),
          child: CustomPaint(
            foregroundPainter: _BulbFrame((t * 3).floor() % 2, win),
            child: Container(
              margin: const EdgeInsets.all(6),
              height: w * 0.29,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: win ? const [Color(0xFFFFE04A), Color(0xFFFF7A1A)] : const [Color(0xFF3A08D0), Color(0xFF6A10F0)])),
              child: Column(children: [
                Container(
                  height: 22,
                  color: const Color(0xFFB0087A),
                  child: Row(children: [const SizedBox(width: 3), WheelSign(it, size: 18), Expanded(child: Center(child: _white(fmt(m > 0 ? m : a), m > 0 ? const Color(0xFFFFF03A) : Colors.white, 13)))]),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(children: [
                      WheelSign(it, size: 41),
                      Text('X${it.x}', style: const TextStyle(color: Color(0xFFFFE01A), fontSize: 20, height: 1.15, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _rb(Icons.reply_rounded, () => Navigator.pop(context), c, s: 40),
        _rb(Icons.storefront_rounded, _openShop, c, s: 40),
        const Spacer(),
        _rb(Icons.emoji_events_rounded, _ranking, c, s: 40),
        _rb(Icons.format_list_bulleted_rounded, _rules, c, s: 40),
      ]),
      SizedBox(height: sz.height * 0.01),
      SizedBox(
        width: d,
        height: d,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: _NeonRim((t * 3).floor() % 2))),
          Transform.rotate(
            angle: -pos * 2 * pi / n,
            child: SizedBox(
              width: d * 0.8,
              height: d * 0.8,
              child: Stack(alignment: Alignment.center, children: [
                Positioned.fill(child: CustomPaint(painter: _SectorPaint(g.ring, const [Color(0xFF5A1AFF), Color(0xFFFF8A00), Color(0xFFD80AF0)]))),
                for (var k = 0; k < n; k++)
                  Transform.rotate(angle: 2 * pi * k / n, child: Transform.translate(offset: Offset(0, -d * 0.265), child: WheelSign(g.items[g.ring[k]], size: d * 0.145))),
              ]),
            ),
          ),
          Container(
            width: d * 0.21,
            height: d * 0.21,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE9A8), Color(0xFFFFA82A)]),
                border: Border.all(color: const Color(0xFFFF9A1A), width: d * 0.022),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6)]),
            child: Text(!_known ? '..' : (canPlay ? '${(_play - t).ceil()}' : ''), style: TextStyle(color: const Color(0xFF8A3A00), fontSize: d * 0.08, fontWeight: FontWeight.w900)),
          ),
          Align(alignment: Alignment.topCenter, child: CustomPaint(size: Size(d * 0.19, d * 0.15), painter: const _Arrow7())),
          _stopGo(d),
        ]),
      ),
      SizedBox(height: sz.height * 0.03),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Row(children: [info(err.isNotEmpty ? 'No net...' : 'Round:$_roundNo'), info('Total:${fmt(all)}'), info('My:${fmt(my)}')])),
      const SizedBox(height: 6),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(children: [box(0), const SizedBox(width: 6), box(1), const SizedBox(width: 6), box(2)])),
      Container(
        height: 38,
        margin: EdgeInsets.fromLTRB(w * 0.075, 8, w * 0.075, 0),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: const BoxDecoration(
            borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            color: Color(0xE64A0A70),
            border: Border(top: BorderSide(color: Color(0xFFC89A2A)))),
        child: Row(children: [_white('Result', const Color(0xFFE8D0F5), 13), Expanded(child: _record(24))]),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
        decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF3A0AB0), Color(0xFF6A1AF0), Color(0xFF3A0AB0)]),
            border: Border(top: BorderSide(color: Color(0xFFFFA82A), width: 3), bottom: BorderSide(color: Color(0xFFFFA82A), width: 3))),
        child: Row(children: [
          Expanded(
              child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), color: const Color(0xFF101A70), border: Border.all(color: const Color(0xFF5A6AF0))),
                  child: _chipRow(w * 0.095))),
          const SizedBox(width: 6),
          Column(children: [
            GestureDetector(
              onTap: _canRepeat ? _repeat : null,
              child: Container(
                width: w * 0.2,
                height: 31,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _canRepeat ? const [Color(0xFFFFD04A), Color(0xFFF07A00)] : const [Color(0xFFC8C8C8), Color(0xFF7A7A7A)])),
                child: _white('RENEW', Colors.white, 16),
              ),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: _swap,
              child: Container(
                width: w * 0.2,
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: const Color(0xFF1A0A60)),
                child: Row(children: [
                  BeanCoin(beans: beans, size: 18),
                  const SizedBox(width: 3),
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _white(fmt(beans ? Me.beansNow : Me.goldNow), const Color(0xFFFFE8A0), 13))),
                ]),
              ),
            ),
          ]),
        ]),
      ),
      SizedBox(height: sz.height * 0.035),
    ]);
  }

  // ------------------------------------------------------------ slot games: three 3D reels, eight signs to play on
  static const _reelStop = [33.4, 35.6, 37.8]; // the reels stop one after the other

  /// the sign on reel [j] at place [k] of this round's strip: 0 = where it stands before, [end] = where it stops
  int _reelSign(int j, int k, int end) {
    final n = g.items.length;
    int mixed(int res, int r) => res >= 0 ? res : (max(0, r) % n + const [0, 1, 3][j]) % n; // no win = three different signs
    if (k == end && result != null) return mixed(result!, round);
    if (k == 0) return hist.isEmpty ? (j * 3) % n : mixed(hist.first, round - 1);
    return Random(round * 131 + j * 17 + k * 7 + 1000).nextInt(n);
  }

  Widget _reel(int j, double w, double h) {
    final end = 22 + j * 9;
    final wait = _known && result == null && t >= _open; // the answer is on its way: the reels keep turning
    final go = result != null && t >= _open;
    final u = go ? ((t - _open) / (_reelStop[j] - _open)).clamp(0.0, 1.0) : 0.0;
    // runs up fast, slows down, goes a little too far and falls back into its place
    final x = wait ? (t - _open) * 16 : !go ? 0.0 : (u < 0.92 ? Curves.easeOutQuad.transform(u / 0.92) * (end + 0.22) : end + 0.22 * (1 - Curves.easeOut.transform((u - 0.92) / 0.08)));
    final fast = wait || (go && u < 0.72);
    final mid = x.round();
    final win = result != null && result! >= 0 && t >= _stop;
    final s = w * 0.74;
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(alignment: Alignment.center, children: [
          const Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF8A7AA8), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFF8A7AA8)], stops: [0, 0.34, 0.66, 1])))),
          for (var k = mid - 2; k <= mid + 2; k++)
            Builder(builder: (_) {
              final a = (k - x) * 0.62; // the sign's place on the round drum
              if (a.abs() > 1.45) return const SizedBox.shrink();
              final on = win && k == end;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0014)
                  ..translate(0.0, sin(a) * h * 0.56)
                  ..rotateX(-a),
                child: Transform.scale(
                  scale: on ? 1.08 + 0.1 * sin(t * 9) : 1,
                  child: Opacity(opacity: fast ? 0.72 : 1, child: WheelSign(g.items[_reelSign(j, k, end)], size: s)),
                ),
              );
            }),
          // light and shadow of the drum
          const Positioned.fill(
              child: IgnorePointer(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xCC1A0830), Color(0x001A0830), Color(0x00FFFFFF), Color(0xCC1A0830)], stops: [0, 0.3, 0.7, 1]))))),
        ]),
      ),
    );
  }

  Widget _slots(Size sz, int all, int my) {
    final w = sz.width;
    final show = result != null && t >= _stop;
    final win = show && result! >= 0;
    final rw = w * 0.245, rh = min(w * 0.46, sz.height * 0.225);
    final c = [Color.lerp(g.board, Colors.white, 0.35)!, g.ringCol];
    final blink = (t * 3).floor() % 2;
    Widget info(String a) => Expanded(
          child: Container(
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(6), gradient: LinearGradient(colors: [g.board, g.ringCol, g.board]), border: Border.all(color: g.rim.withValues(alpha: 0.5), width: 0.8)),
            child: FittedBox(child: _white(a, Colors.white, 13)),
          ),
        );
    Widget box(int i) {
      final it = g.items[i];
      final m = mine[i] ?? 0, a = max(total[i] ?? 0, m);
      final hit = win && result == i;
      return Expanded(
        child: GestureDetector(
          key: _spot(i),
          onTap: () => _bet(i, _chips[chip]),
          child: CustomPaint(
            foregroundPainter: _BulbFrame(blink, hit),
            child: Container(
              margin: const EdgeInsets.all(6),
              height: w * 0.205,
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: hit ? const [Color(0xFFFFE04A), Color(0xFFFF7A1A)] : (m > 0 ? [Color.lerp(g.board, Colors.white, 0.25)!, g.board] : [g.ringCol, g.board]))),
              child: Column(children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(children: [
                      WheelSign(it, size: 30),
                      const SizedBox(width: 2),
                      Text('x${it.x}', style: const TextStyle(color: Color(0xFFFFE01A), fontSize: 19, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, shadows: [Shadow(color: Colors.black87, blurRadius: 3)])),
                    ]),
                  ),
                ),
                Container(
                  height: 17,
                  width: double.infinity,
                  color: const Color(0x88000000),
                  alignment: Alignment.center,
                  child: FittedBox(child: _white(fmt(m > 0 ? m : a), m > 0 ? const Color(0xFFFFF03A) : Colors.white, 12)),
                ),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        _rb(Icons.reply_rounded, () => Navigator.pop(context), c, s: 40),
        _rb(Icons.storefront_rounded, _openShop, c, s: 40),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(g.title,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Color(0xFFFFE96B), shadows: [Shadow(color: Color(0xFFB03A00), offset: Offset(0, 3), blurRadius: 3)])),
          ),
        ),
        _rb(Icons.emoji_events_rounded, _ranking, c, s: 40),
        _rb(Icons.format_list_bulleted_rounded, _rules, c, s: 40),
      ]),
      SizedBox(height: sz.height * 0.01),
      SizedBox(
        width: w,
        height: rh + 58,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(
            foregroundPainter: _BulbFrame(blink, win),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(g.board, Colors.white, 0.2)!, g.ringCol]),
                boxShadow: [BoxShadow(color: win ? const Color(0xCCFFE04A) : g.rim.withValues(alpha: 0.5), blurRadius: win ? 26 : 14)],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(!_known ? '...' : (canPlay ? 'Play: ${(_play - t).ceil()}s' : (show ? (win ? '${g.items[result!].name}  x${g.items[result!].x}' : 'No win') : 'Good luck!')),
                    style: const TextStyle(color: Color(0xFFFFE96B), fontSize: 15, height: 1.2, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var j = 0; j < 3; j++) Padding(padding: EdgeInsets.only(left: j == 0 ? 0 : 6), child: _reel(j, rw, rh)),
                ]),
              ]),
            ),
          ),
          // the line that counts
          IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.only(top: 23),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (final q in const [0, 2])
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: RotatedBox(quarterTurns: q, child: Icon(Icons.play_arrow_rounded, size: 30, color: win && blink == 0 ? Colors.white : const Color(0xFFFFD04A), shadows: const [Shadow(color: Colors.black, blurRadius: 5)]))),
              ]),
            ),
          ),
          if (win && t < _stop + 2.4) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _CoinRain((t - _stop) / 2.4, round)))),
          _stopGo(w * 0.8),
        ]),
      ),
      const SizedBox(height: 8),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(children: [info(err.isNotEmpty ? 'No net...' : 'Round:$_roundNo'), info('Total:${fmt(all)}'), info('My:${fmt(my)}')])),
      const SizedBox(height: 4),
      for (var q = 0; q < 2; q++) Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: Row(children: [for (var i = 0; i < 4; i++) box(q * 4 + i)])),
      Container(
        height: 38,
        margin: EdgeInsets.fromLTRB(w * 0.05, 6, w * 0.05, 0),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(borderRadius: const BorderRadius.vertical(top: Radius.circular(12)), color: g.ringCol.withValues(alpha: 0.9), border: const Border(top: BorderSide(color: Color(0xFFC89A2A)))),
        child: Row(children: [_white('Result', Colors.white, 13), Expanded(child: _record(25, n: 8))]),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
        decoration: BoxDecoration(
            gradient: LinearGradient(colors: [g.ringCol, g.board, g.ringCol]), border: const Border(top: BorderSide(color: Color(0xFFFFA82A), width: 3), bottom: BorderSide(color: Color(0xFFFFA82A), width: 3))),
        child: Row(children: [
          Expanded(
              child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), color: const Color(0x99000000), border: Border.all(color: g.rim)),
                  child: _chipRow(w * 0.095))),
          const SizedBox(width: 6),
          Column(children: [
            GestureDetector(
              onTap: _canRepeat ? _repeat : null,
              child: Container(
                width: w * 0.2,
                height: 31,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: _canRepeat ? const [Color(0xFFFFD04A), Color(0xFFF07A00)] : const [Color(0xFFC8C8C8), Color(0xFF7A7A7A)])),
                child: _white('REPEAT', Colors.white, 16),
              ),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: _swap,
              child: Container(
                width: w * 0.2,
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(5), color: const Color(0x99000000)),
                child: Row(children: [
                  BeanCoin(beans: beans, size: 18),
                  const SizedBox(width: 3),
                  Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _white(fmt(beans ? Me.beansNow : Me.goldNow), const Color(0xFFFFE8A0), 13))),
                ]),
              ),
            ),
          ]),
        ]),
      ),
      SizedBox(height: sz.height * 0.03),
    ]);
  }

  Widget _resultBox(double h) {
    final it = result! < 0 ? null : g.items[result!];
    final played = mine.isNotEmpty;
    return Container(
      height: h,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [g.ringCol, Colors.black]),
        border: Border.all(color: g.rim, width: 1.4),
      ),
      child: FittedBox(
        child: SizedBox(
          width: 340,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (it == null) NoWinSign(g, size: 64) else WheelSign(it, size: 64, shield: g.shield),
              const SizedBox(width: 14),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it?.name ?? 'No winner', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text(it == null ? 'X0' : 'X${it.x}', style: const TextStyle(color: Color(0xFFFFE04A), fontSize: 30, fontWeight: FontWeight.w900)),
              ]),
            ]),
            const SizedBox(height: 4),
            if (won > 0 && face != won)
              Text('Win ${fmt(face)}  ->  you get', style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w700)),
            Text(won > 0 ? (face != won ? winText(won, wonB) : 'You won ${winText(won, wonB)}!') : (played ? 'You played ${fmt(mine.values.fold<int>(0, (a, b) => a + b))} - no win this time' : 'You did not play this round'),
                style: TextStyle(color: won > 0 ? const Color(0xFF7CFF9A) : Colors.white70, fontSize: won > 0 ? 20 : 14, fontWeight: FontWeight.w900)),
            if (!kVibe && (won - wonB) ~/ 100 > 0) Text('+ ${fmt((won - wonB) ~/ 100)} Beans on top', style: const TextStyle(color: Color(0xFFFFE8A0), fontSize: 13, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            const Text('Top winners of this round', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 4),
            if (winners.isEmpty) const Text('Nobody won this round', style: TextStyle(color: Colors.white54, fontSize: 13)),
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (final w in winners)
                Column(children: [
                  WinDp('${w['n'] ?? '?'}'.isEmpty ? '?' : '${w['n']}', '${w['sid'] ?? ''}', size: 36),
                  SizedBox(width: 90, child: Text('${w['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12))),
                  SizedBox(
                      width: 104,
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(winText(((w['x'] ?? 0) as num).toInt(), ((w['xb'] ?? 0) as num).toInt()), style: const TextStyle(color: Color(0xFFFFE04A), fontWeight: FontWeight.w900, fontSize: 13)))),
                ]),
            ]),
          ]),
        ),
      ),
    );
  }

  /// small bar on top of every game: minimize (the game keeps running as a little round button)
  Widget _topBar() => SizedBox(
        width: double.infinity,
        height: 32,
        child: Stack(alignment: Alignment.center, children: [
          Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(4))),
          // always in sight, before anybody plays: what a win with coins really gives (tap = the whole table)
          if (!kVibe && !beans)
            Positioned(
              left: 8,
              top: 2,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _rules,
                child: Container(
                  height: 27,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0xAA000000), border: Border.all(color: const Color(0xFFFFE04A))),
                  child: const Text('Win 1K = 1,000 Coins  ?', style: TextStyle(color: Color(0xFFFFE04A), fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          Positioned(
            right: 8,
            top: 2,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                MiniWheel.now.value = g;
                Navigator.pop(context);
              },
              child: Container(
                height: 27,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: const Color(0xAA000000), border: Border.all(color: Colors.white70)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.close_fullscreen_rounded, size: 15, color: Colors.white),
                  SizedBox(width: 4),
                  Text('Minimize', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.of(context).size;
    final myAll = mine.values.fold<int>(0, (a, b) => a + b);
    final all = max(total.values.fold<int>(0, (a, b) => a + b), myAll);
    if (chip >= _chips.length) chip = 0;
    final body = switch (g.kind) {
      'greedy' => _greedy(sz, all, myAll),
      'lucky' => _lucky(sz, all, myAll),
      'cars' => _cars(sz, all, myAll),
      'luxury' => _luxury(sz, all, myAll),
      'dragon' => _dragon(sz, all, myAll),
      'super7' => _super7(sz, all, myAll),
      'slots' => _slots(sz, all, myAll),
      _ => _football(sz, all, myAll),
    };
    return SafeArea(
      top: false,
      child: RepaintBoundary(
          child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: Container(
          decoration: BoxDecoration(
            color: g.bg.last,
            image: DecorationImage(image: AssetImage('assets/${g.scene}.webp'), colorFilter: _sceneFilter(g.scene), fit: BoxFit.cover, alignment: Alignment.topCenter),
          ),
          constraints: BoxConstraints(maxHeight: sz.height * 0.94),
          child: Stack(key: _stackKey, alignment: Alignment.bottomCenter, children: [
            // small phones scroll instead of cutting the bottom off
            SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [_topBar(), body])),
            Positioned.fill(child: IgnorePointer(child: _CoinThrow(key: _flyKey, size: sz.width * 0.062, chips: _chipsOf(g.kind)))),
            if (result != null && t >= _seen) _resultBox(sz.height * 0.3),
            // first moment: the name of the game + a loading bar, until the server has answered
            if (!_known)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    color: g.bg.last,
                    image: DecorationImage(image: AssetImage('assets/${g.scene}.webp'), colorFilter: _sceneFilter(g.scene), fit: BoxFit.cover, alignment: Alignment.topCenter),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    WheelIcon(g, size: 130),
                    const SizedBox(height: 14),
                    Text(g.title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 38, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white, shadows: [Shadow(color: Color(0xFF12309A), offset: Offset(0, 4), blurRadius: 3)])),
                    const SizedBox(height: 50),
                    SizedBox(width: sz.width * 0.66, child: const LinearProgressIndicator(minHeight: 9, color: Color(0xFF4FC3E8), backgroundColor: Color(0x66000000))),
                    const SizedBox(height: 14),
                    if (err.isNotEmpty) _white(err, Colors.white, 14),
                    TextButton(onPressed: () => Navigator.pop(context), child: _white('Close', Colors.white, 15)),
                  ]),
                ),
              ),
          ]),
        ),
      )),
    );
  }
}

/// the coins in the air: each flies up in an arc, lands on the sign, rests a moment and fades
class _Coin {
  final Offset from, to;
  final int c;
  final double at, turn;
  const _Coin(this.from, this.to, this.c, this.at, this.turn);
}

class _CoinThrow extends StatefulWidget {
  final double size;
  final List<Color> chips;
  const _CoinThrow({super.key, required this.size, required this.chips});
  @override
  State<_CoinThrow> createState() => _CoinThrowState();
}

class _CoinThrowState extends State<_CoinThrow> with SingleTickerProviderStateMixin {
  static const fly = 0.55, rest = 0.7, fade = 0.35;
  final _l = <_Coin>[];
  final _sw = Stopwatch()..start();
  late final AnimationController a = AnimationController(vsync: this, duration: const Duration(seconds: 1));
  double get _now => _sw.elapsedMicroseconds / 1e6;

  void add(Offset from, Offset to, int c, double wait) {
    if (_l.length > 70) return; // a very busy round must not slow the phone
    _l.add(_Coin(from, to, c, _now + wait, Random().nextDouble() * 6));
    if (!a.isAnimating) a.repeat();
  }

  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  Widget _coin(_Coin c, double now, double s) {
    final x = ((now - c.at) / fly).clamp(0.0, 1.0);
    final e = Curves.easeOut.transform(x);
    final p = Offset.lerp(c.from, c.to, e)! - Offset(0, sin(pi * x) * 70);
    final gone = ((now - c.at - fly - rest) / fade).clamp(0.0, 1.0);
    return Positioned(
      left: p.dx - s / 2,
      top: p.dy - s / 2,
      width: s,
      height: s,
      child: Opacity(
        opacity: 1 - gone,
        child: Transform.rotate(
          angle: c.turn * (1 - e),
          child: Transform.scale(scale: 1.5 - 0.5 * e, child: CustomPaint(painter: _ChipPaint(widget.chips[c.c % widget.chips.length], light: identical(widget.chips, _chipLux), plain: identical(widget.chips, _chipCar)))),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final now = _now, s = widget.size;
          _l.removeWhere((c) => now - c.at > fly + rest + fade);
          if (_l.isEmpty && a.isAnimating) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _l.isEmpty) a.stop();
            });
          }
          return Stack(clipBehavior: Clip.hardEdge, children: [
            for (final c in _l)
              if (now >= c.at) _coin(c, now, s),
          ]);
        },
      );
}

/// a minimized coin game (null = none): a little round button over every page, tap = the game again.
/// Coins already in a round are safe: they are paid as soon as the game is open again.
class MiniWheel {
  static final now = ValueNotifier<WheelGame?>(null);
}

class MiniWheelBubble extends StatefulWidget {
  /// a context below the app's navigator (this button itself stands above it)
  final BuildContext? Function() where;
  const MiniWheelBubble(this.where, {super.key});
  @override
  State<MiniWheelBubble> createState() => _MiniWheelBubbleState();
}

class _MiniWheelBubbleState extends State<MiniWheelBubble> {
  Offset p = const Offset(10, 330); // from the left, from the bottom
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<WheelGame?>(
        valueListenable: MiniWheel.now,
        builder: (_, g, __) {
          if (g == null) return const SizedBox.shrink();
          final sz = MediaQuery.of(context).size;
          return Positioned(
            left: p.dx,
            bottom: p.dy,
            child: Material(
              type: MaterialType.transparency,
              child: GestureDetector(
                onPanUpdate: (d) => setState(() => p = Offset((p.dx + d.delta.dx).clamp(0.0, sz.width - 64), (p.dy - d.delta.dy).clamp(60.0, sz.height - 140))),
                onTap: () {
                  final c = widget.where();
                  if (c != null) openWheel(c, g);
                },
                child: Stack(clipBehavior: Clip.none, children: [
                  Container(
                    width: 58,
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(colors: g.icon),
                      border: Border.all(color: const Color(0xFFFFD36A), width: 2),
                      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3))],
                    ),
                    child: WheelIcon(g, size: 46),
                  ),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: GestureDetector(
                      onTap: () => MiniWheel.now.value = null,
                      child: const CircleAvatar(radius: 11, backgroundColor: Colors.black87, child: Icon(Icons.close_rounded, size: 14, color: Colors.white)),
                    ),
                  ),
                ]),
              ),
            ),
          );
        },
      );
}

/// Room bottom bar > Games: every game played with coins (owner 23 Dec)
void openCoinGames(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xF0151425),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.62),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 12),
            const Text('Games', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFFFFC65C))),
            Flexible(
              child: GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                mainAxisSpacing: 10,
                crossAxisSpacing: 8,
                childAspectRatio: 0.78,
                children: [
                  for (final g in kWheelGames)
                    if (AppCfg.gameOn(_nameOf(g)))
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Navigator.pop(c);
                          openWheel(context, g);
                        },
                        child: Column(children: [
                          Expanded(child: FittedBox(child: WheelIcon(g, size: 70))),
                          const SizedBox(height: 4),
                          Text(_nameOf(g),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );

// ------------------------------------------------------------------ the drawings of the boards
class _ChipPaint extends CustomPainter {
  final Color c;
  final bool light, plain; // light = white in the middle, plain = one colour in a silver edge
  const _ChipPaint(this.c, {this.light = false, this.plain = false});
  @override
  void paint(Canvas k, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    if (plain) {
      final a = Rect.fromCircle(center: o, radius: r);
      k.drawCircle(o, r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF4F6FA), Color(0xFF8E96A6), Color(0xFFE2E6EE)]).createShader(a));
      k.drawCircle(o, r * 0.86, Paint()..color = Color.lerp(c, Colors.black, 0.35)!);
      k.drawCircle(o, r * 0.8, Paint()..shader = RadialGradient(center: const Alignment(0, -0.4), colors: [Color.lerp(c, Colors.white, 0.25)!, c, Color.lerp(c, Colors.black, 0.25)!]).createShader(a));
      return;
    }
    k.drawCircle(o, r, Paint()..color = c);
    final w = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.24;
    for (var i = 0; i < 8; i++) {
      k.drawArc(Rect.fromCircle(center: o, radius: r * 0.87), i * pi / 4, pi / 10, false, w);
    }
    k.drawCircle(
        o,
        r * 0.7,
        Paint()
          ..color = light ? Color.lerp(c, Colors.black, 0.25)! : Colors.white70
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.07);
    k.drawCircle(o, r * 0.64, Paint()..color = light ? const Color(0xFFFDFBF4) : Color.lerp(c, Colors.black, 0.18)!);
  }

  @override
  bool shouldRepaint(_ChipPaint o) => o.c != c || o.light != light;
}

/// the coin picture beside a balance: the app's gold coin or the shiny red bean
class BeanCoin extends StatelessWidget {
  final bool beans;
  final double size;
  const BeanCoin({super.key, this.beans = true, this.size = 22});
  @override
  Widget build(BuildContext context) => Image.asset(beans ? 'assets/wg_bean.webp' : 'assets/coin.png', width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true);
}

class _RimPaint extends CustomPainter {
  final Color rim, ring;
  final bool gold;
  final int blink;
  final bool white; // Luxury Car: one bright white edge
  const _RimPaint(this.rim, this.ring, this.gold, this.blink, {this.white = false});
  @override
  void paint(Canvas k, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    void ringLine(double rad, double w, List<Color> c) => k.drawCircle(
        o,
        rad,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c).createShader(Rect.fromCircle(center: o, radius: rad)));
    k.drawCircle(o, r * 0.96, Paint()..color = ring);
    if (white) {
      k.drawCircle(
          o,
          r * 0.965,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.05
            ..color = const Color(0x88D9B8FF)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.03));
      ringLine(r * 0.972, r * 0.03, const [Color(0xFFFFFFFF), Color(0xFFB9A6E0), Color(0xFFFFFFFF)]);
      ringLine(r * 0.94, r * 0.03, const [Color(0xFF6A3AB0), Color(0xFF2A0A5A)]);
      return;
    }
    if (!gold) {
      k.drawCircle(o, r, Paint()..color = const Color(0xFF3A3768));
      ringLine(r * 0.925, r * 0.05, [Color.lerp(rim, const Color(0xFF101A5A), 0.75)!, Color.lerp(rim, const Color(0xFF101A5A), 0.55)!]);
      ringLine(r * 0.948, r * 0.012, [rim.withValues(alpha: 0.35), rim]);
      k.drawCircle(o, r * 0.9, Paint()..shader = RadialGradient(colors: [ring, ring, Color.lerp(ring, Colors.white, 0.14)!], stops: const [0, 0.86, 1]).createShader(Rect.fromCircle(center: o, radius: r * 0.9)));
      // pink light on four sides, as on the owner's screenshot
      k.save();
      k.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: r * 0.9)));
      final lit = Paint()
        ..color = Color.lerp(ring, Colors.white, 0.45)!.withValues(alpha: 0.75)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.05);
      for (final x in const [0.82, 2.32, 3.96, 5.46, pi / 2, pi * 1.5]) {
        k.drawCircle(o + Offset(sin(x), -cos(x)) * r * 0.9, r * 0.055, lit);
      }
      k.restore();
      return;
    }
    // soft dark edge inside the ring
    k.drawCircle(
        o,
        r * 0.9,
        Paint()
          ..shader = RadialGradient(colors: [Color.lerp(ring, const Color(0xFF4A9152), 0.45)!, ring, Color.lerp(ring, Colors.black, 0.35)!], stops: const [0.82, 0.9, 1]).createShader(Rect.fromCircle(center: o, radius: r * 0.9)));
    // warm light coming from the ring
    k.drawCircle(
        o,
        r * 0.955,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.1
          ..color = const Color(0x66FF9A1A)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.07));
    ringLine(r * 0.982, r * 0.034, const [Color(0xFFFFE04A), Color(0xFFFFA31A), Color(0xFFFF6A14), Color(0xFFC23A00)]);
    ringLine(r * 0.992, r * 0.008, const [Color(0xFFFFF6B0), Color(0xFFFFD04A), Color(0xFFFF9A5A)]);
    ringLine(r * 0.948, r * 0.03, const [Color(0xFF9A5A10), Color(0xFF7A2A08)]);
    ringLine(r * 0.92, r * 0.028, const [Color(0xFFFFE04A), Color(0xFFFFA31A), Color(0xFFFF6A14), Color(0xFFD8450A)]);
    ringLine(r * 0.905, r * 0.007, const [Color(0xFFFFF9C8), Color(0xFFFFE27A), Color(0xFFFFB07A)]);
    // eight groups of three glowing bulbs
    final glow = Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.035);
    for (var a = 0; a < 8; a++) {
      final on = (a + blink).isEven;
      for (var j = -1; j <= 1; j++) {
        final x = (a + 0.5) * pi / 4 + j * 0.09;
        final p = o + Offset(sin(x), -cos(x)) * r * (0.95 - j.abs() * 0.0);
        k.drawCircle(p, r * 0.075, glow..color = on ? const Color(0xFFFFEFA0) : const Color(0xAAFFB83A));
        k.drawCircle(p, r * 0.031, Paint()..shader = RadialGradient(colors: on ? const [Colors.white, Color(0xFFFFF0A0), Color(0xFFFFC23A)] : const [Color(0xFFFFF6C8), Color(0xFFFFD25A), Color(0xFFE08A1A)]).createShader(Rect.fromCircle(center: p, radius: r * 0.031)));
      }
    }
  }

  @override
  bool shouldRepaint(_RimPaint o) => o.blink != blink || o.rim != rim;
}

class _FerrisPaint extends CustomPainter {
  final double r, hub;
  final int blink;
  const _FerrisPaint(this.r, this.hub, this.blink);
  @override
  void paint(Canvas k, Size s) {
    final o = s.center(Offset.zero);
    final line = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    // the two legs
    for (final m in const [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(o.dx + m * hub * 0.35, o.dy + hub * 0.7)
        ..lineTo(o.dx + m * hub * 0.8, o.dy + hub * 0.6)
        ..lineTo(o.dx + m * hub * 1.75, s.height)
        ..lineTo(o.dx + m * hub * 1.15, s.height)
        ..close();
      k.drawPath(p, Paint()..color = const Color(0xFF12A6EE));
      k.drawPath(p, line);
    }
    // eight arms
    for (var i = 0; i < 8; i++) {
      k.save();
      k.translate(o.dx, o.dy);
      k.rotate(i * pi / 4);
      final b = Rect.fromLTRB(-hub * 0.075, -r, hub * 0.075, 0);
      k.drawRect(b, Paint()..color = const Color(0xFF12B4FF));
      k.drawRect(b, line);
      k.restore();
    }
    k.drawCircle(o, hub, Paint()..color = const Color(0xFFFF3A55));
    k.drawCircle(o, hub, line);
    k.drawArc(Rect.fromCircle(center: o, radius: hub * 0.87), pi, pi, true, Paint()..color = const Color(0xFFFFB400));
    for (var i = 0; i < 24; i++) {
      final a = i * pi / 12;
      k.drawCircle(o + Offset(cos(a), sin(a)) * hub * 0.935, hub * 0.03, Paint()..color = (i + blink).isEven ? Colors.white : const Color(0xFFFFD0D6));
    }
  }

  @override
  bool shouldRepaint(_FerrisPaint o) => o.blink != blink || o.r != r;
}

class _SectorPaint extends CustomPainter {
  final List<int> ring;
  final List<Color> cols;
  const _SectorPaint(this.ring, [this.cols = const [Color(0xFF0A93FF), Color(0xFFFF4AF0), Color(0xFF0B66CE)]]);
  @override
  void paint(Canvas k, Size s) {
    final n = ring.length, o = s.center(Offset.zero), r = s.width / 2, a = 2 * pi / n;
    for (var i = 0; i < n; i++) {
      final c = cols[ring[i]];
      final st = -pi / 2 + (i - 0.5) * a;
      k.drawArc(Rect.fromCircle(center: o, radius: r), st, a, true, Paint()..color = c);
      k.drawArc(
          Rect.fromCircle(center: o, radius: r * 0.92),
          st + 0.07,
          a - 0.14,
          false,
          Paint()
            ..color = Colors.white24
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5);
      k.drawLine(o, o + Offset(cos(st), sin(st)) * r, Paint()..color = const Color(0x66400A70));
    }
    k.drawCircle(o, r * 0.36, Paint()..shader = const RadialGradient(colors: [Color(0xEE3A1290), Color(0xAA6A1AB0)]).createShader(Rect.fromCircle(center: o, radius: r * 0.36)));
  }

  @override
  bool shouldRepaint(_SectorPaint o) => false;
}

/// gold frame of the top sector + the middle knob
class _PointerPaint extends CustomPainter {
  final int n;
  const _PointerPaint(this.n);
  @override
  void paint(Canvas k, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    final g = Paint()
      ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFE27A), Color(0xFFC0700A)]).createShader(Offset.zero & s)
      ..strokeWidth = r * 0.045
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    for (final m in const [-1, 1]) {
      final a = m * pi / n;
      k.drawLine(o + Offset(sin(a), -cos(a)) * r * 0.15, o + Offset(sin(a), -cos(a)) * r * 0.9, g);
    }
    k.drawCircle(o, r * 0.15, Paint()..color = const Color(0xFF25104A));
    k.drawCircle(o, r * 0.15, g);
    final t = Offset(o.dx, r * 0.09);
    final d = Path()
      ..moveTo(t.dx, t.dy - r * 0.12)
      ..lineTo(t.dx + r * 0.11, t.dy)
      ..lineTo(t.dx, t.dy + r * 0.13)
      ..lineTo(t.dx - r * 0.11, t.dy)
      ..close();
    k.drawPath(d, Paint()..color = const Color(0xFFB01AF0));
    k.drawPath(d, g);
  }

  @override
  bool shouldRepaint(_PointerPaint o) => false;
}

/// the wheel's gold rim with bulbs, the side steps and the foot
class _LuckyBack extends CustomPainter {
  final double d;
  final int blink;
  const _LuckyBack(this.d, this.blink);
  @override
  void paint(Canvas k, Size s) {
    final r = d / 2, o = Offset(s.width / 2, r);
    final gold = Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFD66A), Color(0xFFB5650F)]).createShader(Offset.zero & s);
    final dark = Paint()..color = const Color(0xFF3A1560);
    for (final m in const [-1.0, 1.0]) {
      for (var i = 0; i < 4; i++) {
        final y = o.dy - r * 0.28 + i * r * 0.27, x = r * (1.3 - i * 0.06) * m;
        Path q(double e) => Path()
          ..moveTo(o.dx + m * r * 0.75, y + r * 0.16 + e)
          ..lineTo(o.dx + x - m * e, y - r * 0.1 + e)
          ..lineTo(o.dx + x * 1.03 - m * e, y + r * 0.12 - e)
          ..lineTo(o.dx + m * r * 0.75, y + r * 0.38 - e)
          ..close();
        k.drawPath(q(0), gold);
        k.drawPath(q(r * 0.035), dark);
      }
    }
    final foot = Path()
      ..moveTo(o.dx - r * 0.45, o.dy + r * 0.85)
      ..lineTo(o.dx + r * 0.45, o.dy + r * 0.85)
      ..lineTo(o.dx + r * 0.8, s.height)
      ..lineTo(o.dx - r * 0.8, s.height)
      ..close();
    k.drawPath(foot, gold);
    k.drawCircle(o, r, gold);
    k.drawCircle(o, r * 0.915, dark);
    for (var i = 0; i < 20; i++) {
      final a = i * pi / 10 + pi / 20;
      final on = (i + blink).isEven;
      final p = o + Offset(sin(a), -cos(a)) * r * 0.957;
      if (on) k.drawCircle(p, r * 0.05, Paint()..color = const Color(0x66FFF6B0));
      k.drawCircle(p, r * 0.026, Paint()..color = on ? const Color(0xFFFFFDE0) : const Color(0xFF8A5210));
    }
  }

  @override
  bool shouldRepaint(_LuckyBack o) => o.blink != blink || o.d != d;
}

class _DtBox extends CustomPainter {
  final List<Color> c;
  const _DtBox(this.c);
  @override
  void paint(Canvas k, Size s) {
    const q = 9.0;
    Path p(double e) => Path()
      ..moveTo(q + e, e)
      ..lineTo(s.width - q - e, e)
      ..quadraticBezierTo(s.width - q - e, q + e, s.width - e, q + e)
      ..lineTo(s.width - e, s.height - q - e)
      ..quadraticBezierTo(s.width - q - e, s.height - q - e, s.width - q - e, s.height - e)
      ..lineTo(q + e, s.height - e)
      ..quadraticBezierTo(q + e, s.height - q - e, e, s.height - q - e)
      ..lineTo(e, q + e)
      ..quadraticBezierTo(q + e, q + e, q + e, e)
      ..close();
    k.drawPath(p(0), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c).createShader(Offset.zero & s));
    final l = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = const Color(0xFFF0CC74);
    k.drawPath(p(0), l);
    k.drawPath(p(5), l..strokeWidth = 0.7);
  }

  @override
  bool shouldRepaint(_DtBox o) => o.c != c;
}

class _NeonRim extends CustomPainter {
  final int blink;
  const _NeonRim(this.blink);
  @override
  void paint(Canvas k, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    final box = Rect.fromCircle(center: o, radius: r);
    k.drawCircle(o, r, Paint()..shader = const SweepGradient(colors: [Color(0xFFC08AF8), Color(0xFF2A1AF0), Color(0xFF8A7AF8), Color(0xFF2AD0FF), Color(0xFF1A7AF8), Color(0xFF6AF0FF), Color(0xFFC08AF8)]).createShader(box));
    final l = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.012
      ..color = Colors.white54;
    k.drawCircle(o, r * 0.965, l);
    k.drawCircle(o, r * 0.9, l);
    k.drawCircle(o, r * 0.868, Paint()..color = const Color(0xFF0A1AA8));
    k.drawCircle(o, r * 0.835, Paint()..color = const Color(0xFF1A4AF8));
    final glow = Paint()..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.04);
    for (var i = 0; i < 12; i++) {
      final a = (i + 0.5) * pi / 6;
      final p = o + Offset(sin(a), -cos(a)) * r * 0.932;
      k.drawCircle(p, r * 0.05, glow..color = (i + blink).isEven ? Colors.white : const Color(0x668AD8FF));
      k.drawCircle(p, r * 0.022, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_NeonRim o) => o.blink != blink;
}

class _Arrow7 extends CustomPainter {
  const _Arrow7();
  @override
  void paint(Canvas k, Size s) {
    final w = s.width, h = s.height;
    final wing = Path()
      ..moveTo(0, h * 0.1)
      ..lineTo(w, h * 0.1)
      ..lineTo(w * 0.7, h * 0.34)
      ..lineTo(w * 0.3, h * 0.34)
      ..close();
    final gold = Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF3A0), Color(0xFFFF8A00)]).createShader(Offset.zero & s);
    k.drawPath(wing, gold);
    Path sh(double e) => Path()
      ..moveTo(w * 0.26 + e, e)
      ..lineTo(w * 0.74 - e, e)
      ..lineTo(w * 0.72 - e, h * 0.5)
      ..lineTo(w * 0.5, h - e * 1.6)
      ..lineTo(w * 0.28 + e, h * 0.5)
      ..close();
    k.drawPath(sh(0), gold);
    k.drawPath(sh(w * 0.1), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFF9A6A), Color(0xFFE02A00)]).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(_Arrow7 o) => false;
}

/// gold coins jumping out of the slot machine on a win ([p] 0..1)
class _CoinRain extends CustomPainter {
  final double p;
  final int seed;
  const _CoinRain(this.p, this.seed);
  @override
  void paint(Canvas k, Size s) {
    final q = Random(seed);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFFB8650A);
    for (var i = 0; i < 34; i++) {
      final from = q.nextDouble() * 0.35, vx = (q.nextDouble() - 0.5) * s.width * 1.1, vy = -s.height * (0.7 + q.nextDouble() * 0.9), r = 5 + q.nextDouble() * 6, sp = 8 + q.nextDouble() * 10;
      final u = (p - from) / 0.65;
      if (u <= 0 || u >= 1) continue;
      final o = Offset(s.width / 2 + vx * u, s.height * 0.6 + vy * u + s.height * 1.9 * u * u);
      final b = Rect.fromCenter(center: o, width: 2 * r * (0.18 + 0.82 * cos(u * sp).abs()), height: 2 * r); // turning in the air
      k.drawOval(b, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF6B8), Color(0xFFFFC832), Color(0xFFD98A10)]).createShader(b));
      k.drawOval(b, edge);
    }
  }

  @override
  bool shouldRepaint(_CoinRain o) => o.p != p;
}

/// gold frame with small lamps all around
class _BulbFrame extends CustomPainter {
  final int blink;
  final bool win;
  const _BulbFrame(this.blink, this.win);
  @override
  void paint(Canvas k, Size s) {
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(3, 3, s.width - 6, s.height - 6), const Radius.circular(8));
    k.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: win ? const [Colors.white, Color(0xFFFFE04A)] : const [Color(0xFFFFB84A), Color(0xFFF07A10)]).createShader(Offset.zero & s));
    final m = (Path()..addRRect(r)).computeMetrics().first;
    final n = (m.length / 17).round();
    for (var i = 0; i < n; i++) {
      final p = m.getTangentForOffset(m.length * i / n)?.position;
      if (p != null) k.drawCircle(p, 2.3, Paint()..color = (i + blink).isEven ? const Color(0xFFFFFF9A) : const Color(0xFFFFD01A));
    }
  }

  @override
  bool shouldRepaint(_BulbFrame o) => o.blink != blink || o.win != win;
}

/// the picture of a game (game center, room menu, loading page)
class WheelIcon extends StatelessWidget {
  final WheelGame g;
  final double size;
  const WheelIcon(this.g, {super.key, required this.size});
  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/wg_g_${g.key}.webp', width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true);
  }
}

/// DP of a winner, by ID. Owner 25 Dec: the win card showed only the first letter of the name.
/// Read once per person and kept for 20 minutes (Firebase reads).
class WinDp extends StatelessWidget {
  final String name, sid;
  final double size;
  const WinDp(this.name, this.sid, {super.key, this.size = 36});

  static final _kept = <String, (DateTime, Future<String>)>{};
  static final _got = <String, String>{};

  static Future<String> _load(String sid) {
    final k = _kept[sid];
    if (k != null && DateTime.now().difference(k.$1).inMinutes < 20) return k.$2;
    final f = Cloud.db.collection('pub').doc(sid).get().timeout(const Duration(seconds: 8)).then((d) {
      return _got[sid] = (d.data()?['pic'] ?? '').toString();
    }).catchError((_) {
      _kept.remove(sid); // no internet: asked again next time
      return _got[sid] ?? '';
    });
    _kept[sid] = (DateTime.now(), f);
    return f;
  }

  @override
  Widget build(BuildContext context) {
    if (sid.isEmpty) return Avatar(name, size: size);
    if (sid == Me.shownId) return Avatar(name, pic: Me.thumb, size: size);
    return FutureBuilder<String>(
      future: _load(sid),
      initialData: _got[sid] ?? '',
      builder: (_, s) => Avatar(name, pic: s.data ?? '', size: size),
    );
  }
}

/// today's players of a game with the most Beans won (key = game)
class WheelRank extends StatelessWidget {
  final String game;
  const WheelRank(this.game, {super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: wheelDayDoc(game).snapshots(),
        builder: (_, s) => ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) {
          final held = Held.day[game] ?? 0; // my own win whose wheel still turns
          final u = [
            for (final e in ((s.data?.data()?['u'] as Map?) ?? const {}).entries)
              if (e.value is Map)
                if (held == 0 || e.key != Cloud.user?.uid) e.value as Map else if (((e.value['x'] ?? 0) as num) > held) {...e.value as Map, 'x': (e.value['x'] as num) - held}
          ]..sort((a, b) => ((b['x'] ?? 0) as num).compareTo((a['x'] ?? 0) as num));
          if (u.isEmpty) return const Center(child: Text('Nobody has won today yet', style: TextStyle(color: Colors.white70)));
          return ListView.builder(
            itemCount: min(u.length, 50),
            itemBuilder: (_, i) => ListTile(
              dense: true,
              leading: CircleAvatar(
                  radius: 15,
                  backgroundColor: i == 0 ? const Color(0xFFFFC21A) : (i == 1 ? const Color(0xFFB8C4D4) : (i == 2 ? const Color(0xFFCD8A4A) : const Color(0xFF3A2E58))),
                  child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13))),
              title: Text('${u[i]['n'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: Text('ID ${u[i]['sid'] ?? ''}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: Text(fmt(((u[i]['x'] ?? 0) as num).toInt()), style: const TextStyle(color: Color(0xFFFFE27A), fontWeight: FontWeight.w900, fontSize: 15)),
            ),
          );
        }),
      );
}

/// what was played and won in one game on one day (UTC): {p, w, u: {uid: {n, sid, x}}}
DocumentReference<Map<String, dynamic>> wheelDayDoc(String game, [int back = 0]) => Cloud.db
    .collection('wheel')
    .doc('day_${game}_${DateTime.now().toUtc().subtract(Duration(days: back)).toIso8601String().substring(0, 10)}');

/// 'Win Golds' + four chests on a line; a full one can be opened once a day
class WinChests extends StatefulWidget {
  final bool light; // on a light page (game center)
  const WinChests({super.key, this.light = false});
  @override
  State<WinChests> createState() => _WinChestsState();
}

class _WinChestsState extends State<WinChests> {
  void _again() => setState(() {});

  @override
  void dispose() {
    Held.tick.removeListener(_again);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    Held.tick.addListener(_again);
    _Day.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 82,
          height: 60,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: Image.asset('assets/wg_win.webp', fit: BoxFit.contain, gaplessPlayback: true)),
            Positioned(
                top: 13,
                width: 32,
                height: 20,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(fmt(_Day.seen), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)))),
            const Positioned(
                bottom: 5, child: Text('Win Golds', style: TextStyle(color: Color(0xFF7A3000), fontSize: 11, height: 1.2, fontWeight: FontWeight.w900))),
          ]),
        ),
        for (var i = 0; i < _steps.length; i++) ...[
          Expanded(
              child: Container(
                  height: 7,
                  margin: const EdgeInsets.only(top: 17),
                  color: _Day.seen >= _steps[i] ? const Color(0xFFFFB02E) : (widget.light ? Colors.black26 : Colors.white24))),
          GestureDetector(
            onTap: () {
              if (_Day.got.contains(i)) return;
              if (_Day.seen < _steps[i]) {
                toast(context, 'Win ${fmt(_steps[i])} in one day: this chest gives ${fmt(_gift[i])} Beans');
                return;
              }
              setState(() {
                _Day.got.add(i);
                Me.beans += _gift[i];
              });
              _Day._save();
              Me.save();
              toast(context, '+${fmt(_gift[i])} Beans');
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Opacity(
                opacity: _Day.got.contains(i) ? 0.4 : 1,
                child: Container(
                    decoration: BoxDecoration(boxShadow: _Day.seen >= _steps[i] && !_Day.got.contains(i) ? const [BoxShadow(color: Color(0xFFFFE04A), blurRadius: 12, spreadRadius: 2)] : null),
                    child: Image.asset('assets/wg_chest.webp', width: 42, height: 38, fit: BoxFit.contain, gaplessPlayback: true)),
              ),
              const SizedBox(height: 2),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const BeanCoin(beans: false, size: 14),
                const SizedBox(width: 2),
                Text(_Day.got.contains(i) ? 'Done' : fmt(_steps[i]), style: TextStyle(color: widget.light ? const Color(0xFF3A2A10) : Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
              ]),
            ]),
          ),
        ],
      ]);
}

/// Beans shop: frames, entry rides and mic waves for some days. Only for the person who won them - nothing here can
/// be sent, sold or changed back.
class BeansShopPage extends StatefulWidget {
  const BeansShopPage({super.key});
  @override
  State<BeansShopPage> createState() => _BeansShopPageState();
}

class _BeansShopPageState extends State<BeansShopPage> {
  Widget _pic(Item it, int kind, double s) {
    if (kind == 0) return FlowFrame(pic: 'assets/${it.pic}.png', size: s);
    if (kind == 3) return NameColorPreview(it.key, Me.name.isEmpty ? it.name : Me.name, size: s * 0.2);
    if (kind == 4) return badgeArt(it.pic, size: s);
    if (kind == 5) return namePlate(it.pic, Me.name, height: s * 0.4);
    if (kind == 2) return WaveRing(on: true, size: s * 0.6, wave: it.key, child: Avatar(Me.name, pic: Me.thumb, size: s * 0.6));
    if (it.pic.startsWith('code_')) return codeEntryIcon(it.pic.substring(5), size: s);
    return Image.asset('assets/${it.pic}.png', width: s, height: s, fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(Icons.directions_car_filled_rounded, size: s * 0.6, color: Colors.white54));
  }

  /// VIP for some days with Beans: one day costs the same number as the 30-day coin price / 30 (rounded)
  static const _vipDay = [100, 300, 500, 1000, 2000, 4000, 8000, 16000];

  /// VIP6, 7 and 8 open with one big amount of Beans: VIP6 for 1 day, VIP7 for 2 days, VIP8 for 3 days
  static const _vipBig = {6: 1000000, 7: 2000000, 8: 4000000};
  static const _bigDays = {6: 1, 7: 2, 8: 3};

  int _vipCost(int lv, int d) => !kVibe && _vipBig.containsKey(lv) ? _vipBig[lv]! : _vipDay[lv - 1] * d;

  void _buyVip(int lv, int d) {
    final now = nowSec();
    final cost = _vipCost(lv, d);
    final on = Me.beanVipUntil > now;
    if (Me.vipNow > lv || (Me.vipNow == lv && !(on && Me.beanVip == lv))) {
      toast(context, 'You already have VIP${Me.vipNow}');
      return;
    }
    if (Me.beansNow < cost) {
      toast(context, 'Not enough Beans');
      return;
    }
    setState(() {
      Me.beans -= cost;
      Me.beanVipUntil = (on && Me.beanVip == lv ? Me.beanVipUntil : now) + d * kDay; // a higher VIP starts today
      Me.beanVip = lv;
    });
    Me.save();
    Ledger.log('Bought', 'VIP$lv for $d days with $cost Beans');
    toast(context, 'You are VIP$lv for $d day${d == 1 ? '' : 's'}');
  }

  void _getVip(int lv) => showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xFF1C1826),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 60, child: FittedBox(child: vipBadge(lv))),
              const SizedBox(height: 8),
              Text('VIP$lv', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              if (Me.beanVipUntil > nowSec() && Me.beanVip < lv)
                Text('Your VIP${Me.beanVip} from Beans ends when you take this one', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
              const SizedBox(height: 12),
              Row(children: [
                for (final d in _vipBig.containsKey(lv) ? [_bigDays[lv]!] : const [1, 3, 7])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(c);
                          _buyVip(lv, d);
                        },
                        child: Text('$d day${d == 1 ? '' : 's'}\n${fmt(_vipCost(lv, d))}', textAlign: TextAlign.center),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      );

  Widget _vipShelf() => GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.35),
        itemCount: 8,
        itemBuilder: (_, i) {
          final mine = Me.beanVipUntil > nowSec() && Me.beanVip == i + 1;
          return InkWell(
            onTap: () => _getVip(i + 1),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A2236), Color(0xFF16131D)]),
                border: Border.all(color: mine ? const Color(0xFF26D7AE) : Colors.white12),
              ),
              child: Column(children: [
                Expanded(child: Center(child: FittedBox(child: vipBadge(i + 1)))),
                Text(mine ? 'VIP${i + 1} - ${(Me.beanVipUntil - nowSec()) ~/ kDay + 1} days left' : 'VIP${i + 1}',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [const BeanCoin(size: 14), const SizedBox(width: 3), Text(_vipBig.containsKey(i + 1) ? '${fmt(_vipBig[i + 1]!)} / ${_bigDays[i + 1]} day${i + 1 == 6 ? '' : 's'}' : '${fmt(_vipDay[i])} / day', style: const TextStyle(color: Color(0xFFFF9A5A), fontSize: 12, fontWeight: FontWeight.w800))]),
              ]),
            ),
          );
        },
      );

  void _get(Item it, int kind) => showModalBottomSheet(
        context: context,
        backgroundColor: const Color(0xFF1C1826),
        builder: (c) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 120, child: Center(child: _pic(it, kind, 110))),
              Text(it.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 12),
              Row(children: [
                for (final d in const [1, 3, 7])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(c);
                          final cost = it.perDay * d;
                          if (Me.beansNow < cost) {
                            toast(context, 'Not enough Beans');
                            return;
                          }
                          final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
                          final cur = Me.bag[it.key] ?? 0;
                          setState(() {
                            Me.beans -= cost;
                            Me.bag[it.key] = (cur > now ? cur : now) + d * 86400;
                          });
                          Me.save();
                          Ledger.log('Bought', '${it.name} for $d days with $cost Beans');
                          toast(context, '${it.name} for $d day${d == 1 ? '' : 's'} - put it on in Me > Bag');
                        },
                        child: Text('$d day${d == 1 ? '' : 's'}\n${fmt(it.perDay * d)}', textAlign: TextAlign.center),
                      ),
                    ),
                  ),
              ]),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    Widget shelf(List<Item> l, int kind) => GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.75),
          itemCount: l.length,
          itemBuilder: (_, i) {
            final it = l[i];
            return InkWell(
              onTap: () => _get(it, kind),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A2236), Color(0xFF16131D)]),
                  border: Border.all(color: (Me.bag[it.key] ?? 0) > now ? const Color(0xFF26D7AE) : Colors.white12),
                ),
                child: Column(children: [
                  Expanded(child: Center(child: FittedBox(child: _pic(it, kind, 84)))),
                  Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [const BeanCoin(size: 14), const SizedBox(width: 3), Text('${fmt(it.perDay)} / day', style: const TextStyle(color: Color(0xFFFF9A5A), fontSize: 12, fontWeight: FontWeight.w800))]),
                ]),
              ),
            );
          },
        );
    return DefaultTabController(
      length: kVibe ? 3 : 8,
      child: Scaffold(
        appBar: AppBar(
          title: Row(children: [const Text('Beans shop'), const SizedBox(width: 12), const BeanCoin(size: 24), const SizedBox(width: 5), ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => Text(fmt(Me.beansNow)))]),
          bottom: const TabBar(isScrollable: !kVibe, tabs: [
            if (!kVibe) Tab(text: 'VIP'),
            Tab(text: 'Frames'),
            Tab(text: kVibe ? 'Rides' : 'Entries'),
            Tab(text: 'Mic waves'),
            if (!kVibe) Tab(text: 'Name colours'),
            if (!kVibe) Tab(text: 'Badges'),
            if (!kVibe) Tab(text: 'Name plates'),
            if (!kVibe) Tab(text: 'Mic seats'),
          ]),
        ),
        body: TabBarView(children: [
          if (!kVibe) _vipShelf(),
          shelf(kFrames, 0),
          shelf(kCars, 1),
          shelf(kWaves, 2),
          if (!kVibe) shelf(kNameColorItems, 3),
          if (!kVibe) shelf(kBadges, 4),
          if (!kVibe) shelf(kPlates, 5),
          if (!kVibe) shelf(kSeats, 6),
        ]),
      ),
    );
  }
}
