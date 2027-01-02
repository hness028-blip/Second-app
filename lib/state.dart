import 'cplist.dart';
import 'flavor.dart';
import 'ledger.dart' show Ledger;
import 'lvkeep.dart' show LvKeep;
// Everything the app remembers about me (saved on the phone).
import 'dart:async' show Timer;
import 'dart:convert';
import 'dart:math' show max;

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

const int kDay = 86400;

int nowSec() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

/// seats taken out of the app (owner 28 Dec) -> the one that takes their place, also for people and rooms that had them
const kSeatGone = {'throne': 't_gold_ring', 'throne_ruby': 't_crown_ruby', 'throne_emerald': 't_crown_emerald', 'throne_violet': 't_crown_amethyst'};
String seatNow(String key) {
  for (final p in const ['seat_', 'seatskin_']) {
    if (key.startsWith(p)) return '$p${kSeatGone[key.substring(p.length)] ?? key.substring(p.length)}';
  }
  return key;
}

/// A win of a coin game that is saved already, while the wheel on the screen still turns (owner 31 Dec: the wallet must not
/// give the result away). It counts in Me.gold / Me.beans at once, so closing the app loses nothing; the screens show
/// Me.goldNow / Me.beansNow, and only what they show can be spent.
class Held {
  static int gold = 0, beans = 0;
  static final day = <String, int>{}; // today's winnings, by game
  static final tick = ValueNotifier<int>(0); // goes up when a held win comes into sight
  static int _gen = 0;

  static void add(String game, {required int gold, required int beans, required int day, required Duration wait}) {
    if (wait <= Duration.zero) return;
    final my = _gen;
    void put(int x) {
      Held.gold += x * gold;
      Held.beans += x * beans;
      Held.day[game] = (Held.day[game] ?? 0) + x * day;
    }

    put(1);
    Timer(wait, () {
      if (my != _gen) return;
      put(-1);
      tick.value++;
    });
  }

  /// another account on this phone
  static void clear() {
    _gen++;
    gold = beans = 0;
    day.clear();
  }
}

class Me {
  static String _name = '';
  // the app owner (ID 143) is always shown as SHUT UP everywhere: seats, chat, cards, rankings
  // the owner shows SHUT UP until he sets his own name in Edit profile (then that name everywhere)
  static String ownerName = '';
  static String nameFont = ''; // font picked for my name in Edit profile
  static List<String> ownerTags = []; // owner: the tags he picked for his name
  static Set<String> ownerHide = {}; // owner: what he hides (wl, cl, vip, sv, fam)
  static String get name => isOwner ? (ownerName.isNotEmpty ? ownerName : 'SHUT UP') : _name;
  static set name(String v) => _name = v;
  static String get realName => _name;
  static String uid = '';
  static String bio = '';
  static String gender = ''; // Male / Female / Other
  static String country = '';
  static String birthday = ''; // yyyy-mm-dd
  static int gold = 0; // a new ID gets its first coins once for each phone: Cloud.startCoins
  static int get goldNow => max(0, gold - Held.gold); // what the screens show and what can be spent
  static int get beansNow => max(0, beans - Held.beans);
  static int received = 0; // gifts I got (charm + diamonds)
  static int sent = 0; // gold I spent (wealth)
  /// what levels are counted from: never less than this account already had (lvkeep.dart)
  static int get wealth => max(sent, LvKeep.sent);
  static int get charm => max(received, LvKeep.recv);
  static int get boughtTop => max(bought, LvKeep.bought);
  static int recharged = 0; // gold I bought
  static int bought = 0; // all gold ever bought from the owner / a reseller (never goes down) -> VIP level
  static int diaUsed = 0;
  static int beans = 0; // won in the wheel games; for playing there and the Beans shop (never gold, gifts, diamonds, salary)
  static int earnSeen = 0; // gift gold others sent me, already added to received
  static bool firstBonusUsed = false;
  static bool demoWiped = false; // free test gold taken back once
  static int svip = 0;
  static int svipUntil = 0;
  static int vip = 0;
  static int vipUntil = 0;
  static int beanVip = 0; // VIP bought with Beans, kept apart so the owner's own VIP grants are never touched
  static int beanVipUntil = 0;
  static String prettyId = '';
  static String car = '';
  static String frame = '';
  static String cardVid = ''; // my own video on my profile card: its id in cardvid/ (procard.dart)
  static String postFr = ''; // the post frames I had last time (postframe.dart): only a new one goes on by itself
  static int ownSeen = 0; // the last change of the app owner that this account took (ownedit.dart)
  static List<String> oldOnes = []; // names and pictures that the app owner took off me (ownold.dart)
  static int rstSeen = 0; // the last reset of the app owner that this account took: never again after a new install
  static String seat = '';
  static String wave = '';
  static String badge = ''; // bought official badge (key)
  static String plate = ''; // bought nameplate (key)
  static String bubble = ''; // chat bubble skin I use (bubbles.dart kBubbleSkins id)
  static String nameColor = ''; // colour name bought in the Store (mega.dart kNameColors id)
  /// my name font + my colour name, the way others receive it ('font|nc_xxx')
  static String get nameFontPub => nameColor.isNotEmpty && owned(nameColor) ? '$nameFont|$nameColor' : nameFont;
  static String thumb = ''; // my picture as it is shown on this phone (a moving DP is up to 260 KB)
  static String light = ''; // the same as a small still picture: only this one travels (movdp.dart)
  static String lightOf = ''; // which thumb it was made from
  static bool lightUp = false; // my moving picture is on the server
  static const lightMax = 12000;
  static String get thumbKey => thumb.length < 200 ? '' : '${thumb.length}|${thumb.substring(thumb.length ~/ 2, thumb.length ~/ 2 + 40)}|${thumb.substring(thumb.length - 40)}';
  /// the picture that goes out to others: never a heavy one
  static String get pic => thumb.length < lightMax
      ? thumb
      : lightOf == thumbKey
          ? light
          : (thumb.length < 90000 ? thumb : '');
  static String photo = ''; // my picture (a GIF moves only for VIP6+ / SVIP6+)
  static String cover = ''; // my profile background picture
  static Map<String, int> bag = {}; // item -> expiry time (sec) or count for cards
  static List<Cp> cpl = []; // everybody I have a CP with (cplist.dart)
  static List<String> cpx = []; // the CPs I ended: 'uid|kind|when'
  /// name -> kind, only to read: one kind for a name, as older apps know it
  static Map<String, String> get cps => Map.unmodifiable(cpOld(cpl));
  static set cps(Map<String, String> m) => cpl = cpLoad(null, m);
  static String family = '';
  static List<String> roles = []; // every power this ID has (role = the highest one)
  static String role = ''; // CS, Manager, Reseller, Agent, BD, Admin, Host (given by the owner)
  static int roomGifts = 0; // gifts received in my room this week
  static String roomWeek = '';
  static List<int> roomClaimed = [];
  static bool get isOwner => uid == '143' || prettyId == '143';
  /// owner's invisible mode: no 'joined' message, no visitor mark, not counted as a viewer
  static bool hideMe = false; // kept in its own key so nothing else can switch it off
  static bool get hidden => isOwner && (hideMe || opts['hidden'] == true);
  static bool get canGif => vipNow >= 6 || svipNow >= 1 || isOwner; // moving GIF DP: VIP6+ and every SVIP
  static Map<String, bool> opts = {'bgAudio': true, 'dmFriends': true, 'showLevels': true};

  static int get diamonds => received - diaUsed < 0 ? 0 : received - diaUsed;
  static String get shownId => prettyId.isNotEmpty ? prettyId : uid;
  // the owner (ID 143) always has VIP8 and SVIP8, forever
  static int get vipNow {
    if (isOwner) return 8;
    final given = (vip > 0 && vipUntil > nowSec()) ? vip : 0;
    final paid = vipFromBought(boughtTop);
    final won = beanVipUntil > nowSec() ? beanVip : 0;
    return max(max(given, paid), won);
  }

  /// VIP by how much gold someone bought in total ($1 = 1,400 gold)
  static const vipSteps = [14000 * kCoinX, 70000 * kCoinX, 140000 * kCoinX, 350000 * kCoinX, 700000 * kCoinX, 1400000 * kCoinX, 3500000 * kCoinX, 7000000 * kCoinX];
  static int vipFromBought(int g) {
    var v = 0;
    for (var i = 0; i < vipSteps.length; i++) {
      if (g >= vipSteps[i]) v = i + 1;
    }
    return v;
  }

  /// mic wave that comes free with each VIP level
  static const vipWave = ['wave_peach', 'wave_gold', 'wave_purple', 'wave_bars_neon', 'wave_hearts', 'wave_flame', 'wave_rainbow', 'wave_galaxy'];
  /// SVIP opens by PLAYING (gold spent on gifts in total), not by buying (owner 20 Dec):
  /// SVIP1 3.2M, SVIP2 11.2M, SVIP3 31.2M, SVIP4 91.2M, SVIP5 251.2M, SVIP6 480M, SVIP7 490M, SVIP8 500M
  /// Mehfil (owner 23 Dec): SVIP8 opens at 10 million coins
  static const svipSteps = kVibe
      ? [100000, 300000, 750000, 1500000, 3000000, 5000000, 7500000, 10000000]
      : [3200000, 11200000, 31200000, 91200000, 251200000, 480000000, 490000000, 500000000];
  static int svipFromPlayed(int g) {
    var v = 0;
    for (var i = 0; i < svipSteps.length; i++) {
      if (g >= svipSteps[i]) v = i + 1;
    }
    return v;
  }

  static int get svipNow {
    if (isOwner) return 8;
    final given = (svip > 0 && svipUntil > nowSec()) ? svip : 0; // given by the owner (Control / card)
    final played = svipFromPlayed(wealth);
    return given > played ? given : played;
  }

  static bool owned(String key) {
    if (isOwner) return true; // the app owner: every store item is his, free, forever
    final w = vipWave.indexOf(key);
    if (w >= 0 && vipNow >= w + 1) return true; // VIP mic wave, yours while you have that VIP
    return _until(key) > nowSec();
  }
  /// till when an item is mine (a seat that took the place of an old one: as long as the old one was paid)
  static int _until(String key) {
    var v = bag[key] ?? 0;
    if (key.startsWith('seat_t_')) {
      for (final e in kSeatGone.entries) {
        final o = 'seat_${e.value}' == key ? (bag['seat_${e.key}'] ?? 0) : 0;
        if (o > v) v = o;
      }
    }
    return v;
  }

  static int daysLeft(String key) {
    final v = _until(key);
    if (v <= nowSec()) return 0;
    return ((v - nowSec()) ~/ kDay) + 1;
  }

  static int cards(String key) {
    final v = bag[key] ?? 0;
    return v < 1000000000 ? v : 0;
  }

  /// [game]: coin games take the owner's coins too (owner 25 Dec: he wants to see what a game really takes and gives)
  /// [what] is written on the receipt; '' = the caller writes a better one itself
  static bool spend(int n, {bool game = false, String what = 'Spent'}) {
    if (isOwner && !game) { // the owner never runs out: everything is free for him
      LvKeep.sent = wealth + n;
      sent += n;
      save();
      if (what.isNotEmpty) Ledger.log('Bought', '$what: $n (free, app owner)');
      return true;
    }
    if (goldNow < n) return false;
    gold -= n;
    LvKeep.sent = wealth + n;
    sent += n;
    save();
    if (what.isNotEmpty) Ledger.log('Bought', '$what: $n', coins: -n);
    return true;
  }

  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    name = p.getString('name') ?? '';
    uid = p.getString('uid') ?? '';
    authUid = p.getString('authUid') ?? '';
    hideMe = p.getBool('ownerHidden') ?? false;
    if (authUid.isNotEmpty) LvKeep.use(p, authUid);
    final raw = p.getString('state');
    if (raw == null) return;
    try {
      final d = jsonDecode(raw) as Map<String, dynamic>;
      savedAt = (d['savedAt'] as num?)?.toInt() ?? 0;
      bio = d['bio'] ?? '';
      ownerName = (d['oname'] ?? '').toString();
      nameFont = (d['nf'] ?? '').toString();
      nameColor = (d['nc'] ?? '').toString();
      ownerTags = ((d['otags'] as List?) ?? const []).map((e) => e.toString()).toList();
      ownerHide = ((d['ohide'] as List?) ?? const []).map((e) => e.toString()).toSet();
      gender = (d['gender'] ?? '').toString();
      country = (d['country'] ?? '').toString();
      birthday = (d['birthday'] ?? '').toString();
      gold = d['gold'] ?? 0;
      received = d['received'] ?? 0;
      sent = d['sent'] ?? 0;
      recharged = d['recharged'] ?? 0;
      bought = d['bought'] ?? 0;
      diaUsed = d['diaUsed'] ?? 0;
      earnSeen = d['earnSeen'] ?? 0;
      beans = d['beans'] ?? 0;
      firstBonusUsed = d['firstBonusUsed'] ?? false;
      demoWiped = d['demoWiped'] ?? false;
      svip = d['svip'] ?? 0;
      svipUntil = d['svipUntil'] ?? 0;
      vip = d['vip'] ?? 0;
      vipUntil = d['vipUntil'] ?? 0;
      beanVip = d['beanVip'] ?? 0;
      beanVipUntil = d['beanVipUntil'] ?? 0;
      prettyId = d['prettyId'] ?? '';
      car = d['car'] ?? '';
      frame = d['frame'] ?? '';
      postFr = (d['postFr'] ?? '').toString();
      cardVid = (d['cardVid'] ?? '').toString();
      ownSeen = d['ownSeen'] ?? 0;
      rstSeen = d['rstSeen'] ?? 0;
      oldOnes = [for (final e in (d['oldOnes'] as List?) ?? const []) '$e'];
      seat = seatNow((d['seat'] ?? '').toString());
      wave = d['wave'] ?? '';
      badge = d['badge'] ?? '';
      plate = d['plate'] ?? '';
      bubble = d['bubble'] ?? '';
      photo = d['photo'] ?? '';
      thumb = d['thumb'] ?? '';
      light = d['light'] ?? '';
      lightOf = d['lightOf'] ?? '';
      lightUp = d['lightUp'] ?? false;
      cover = d['cover'] ?? '';
      family = d['family'] ?? '';
      role = d['role'] ?? '';
      roles = [for (final r in (d['roles'] as List?) ?? const []) r.toString()];
      roomGifts = d['roomGifts'] ?? 0;
      roomWeek = d['roomWeek'] ?? '';
      roomClaimed = List<int>.from((d['roomClaimed'] ?? []) as List);
      bag = Map<String, int>.from((d['bag'] ?? {}) as Map);
      opts = Map<String, bool>.from((d['opts'] ?? opts) as Map);
      cpl = cpLoad(d['cpl'], d['cps'], opts);
      cpx = [for (final x in (d['cpx'] as List?) ?? const []) '$x'];
      if (hideMe) opts['hidden'] = true;
    } catch (_) {}
    // the old Recharge page gave gold for free; take that free gold back once (not from the owner)
    if (!demoWiped && !isOwner) {
      if (recharged > 0) {
        final free = recharged + (firstBonusUsed ? recharged ~/ 5 : 0);
        gold = gold - free < 0 ? 0 : gold - free;
        recharged = 0;
        firstBonusUsed = false;
      }
      demoWiped = true;
      save();
    }
    expireCheck();
  }

  static void expireCheck() {
    if (car.isNotEmpty && car != 'none' && !owned(car)) car = '';
    // 'none' = he took the frame off: keep it off (never put a frame back by itself)
    if (frame.isNotEmpty && frame != 'none' && !frame.startsWith('frame_pulse_') && !owned(frame)) frame = '';
    // a VIP / SVIP frame won for some days (Treasure Rocket) goes off when they are over, unless my own VIP / SVIP reaches it
    final won = RegExp(r'^frame_pulse_(svip|vipx)(\d)').firstMatch(frame);
    if (won != null && (bag[frame] ?? 0) > 0 && !owned(frame) && int.parse(won.group(2)!) > (won.group(1) == 'svip' ? svipNow : vipNow)) frame = '';
    // a moving frame rented in the Store (storeframes.dart) goes off with its last day
    if (RegExp(r'^frame_pulse_[vwx]\d+$').hasMatch(frame) && !owned(frame)) frame = '';
    if (seat.isNotEmpty && seat != 'none' && !owned(seat)) seat = '';
    if (wave.isNotEmpty && wave != 'none' && !owned(wave)) wave = '';
    // badges free with VIP / SVIP stay while the VIP lasts
    if (badge.isNotEmpty && badge != 'none' && !owned(badge) && !(badge.endsWith('_vip') || badge.endsWith('_svip'))) badge = '';
    if (plate.isNotEmpty && plate != 'none' && !owned(plate)) plate = '';
  }

  /// Week number: the room reward starts again every Monday.
  static String thisWeek() {
    final d = DateTime.now();
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return '${monday.year}-${monday.month}-${monday.day}';
  }

  static void weekCheck() {
    final w = thisWeek();
    if (roomWeek != w) {
      roomWeek = w;
      roomGifts = 0;
      roomClaimed = [];
    }
  }

  /// each account's wallet / VIP / items are kept on ITS account in the cloud (Cloud sets this hook),
  /// so a second account on the same phone never gets the first one's VIP, gold or name
  static void Function(Map<String, dynamic> state)? onSaved;
  static void Function()? onReset;
  static String authUid = '';
  static int savedAt = 0; // when this phone last changed my things (to pick the newest copy between phones)

  /// goes up with every save: the room puts my new wave / frame / name on my mic at once
  static final saved = ValueNotifier<int>(0);

  static Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    if (authUid.isNotEmpty) {
      await p.setString('authUid', authUid);
      LvKeep.use(p, authUid);
      LvKeep.take({'s': sent, 'r': received, 'b': bought});
      await LvKeep.store(p);
    }
    await p.setString('name', name);
    await p.setString('uid', uid);
    await p.setBool('ownerHidden', hideMe);
    savedAt = DateTime.now().millisecondsSinceEpoch;
    final st = <String, dynamic>{
          'savedAt': savedAt,
          'bio': bio,
          'oname': ownerName,
          'nf': nameFont,
          'nc': nameColor,
          'otags': ownerTags,
          'ohide': ownerHide.toList(),
          'gender': gender,
          'country': country,
          'birthday': birthday,
          'gold': gold,
          'received': received,
          'sent': sent,
          'recharged': recharged,
          'bought': bought,
          'diaUsed': diaUsed,
          'earnSeen': earnSeen,
          'beans': beans,
          'firstBonusUsed': firstBonusUsed,
          'demoWiped': demoWiped,
          'svip': svip,
          'svipUntil': svipUntil,
          'vip': vip,
          'vipUntil': vipUntil,
          'beanVip': beanVip,
          'beanVipUntil': beanVipUntil,
          'prettyId': prettyId,
          'owner': isOwner, // so every phone shows the owner as SHUT UP / 143 (room owner card, lists)
          'car': car,
          'frame': frame,
          'postFr': postFr,
          'cardVid': cardVid,
          'ownSeen': ownSeen,
          'rstSeen': rstSeen,
          'oldOnes': oldOnes,
          'seat': seat,
          'wave': wave,
          'badge': badge,
          'plate': plate,
          'bubble': bubble,
          'photo': photo,
          'thumb': thumb,
          'light': light,
          'lightOf': lightOf,
          'lightUp': lightUp,
          'cover': cover,
          'family': family,
          'role': role,
          'roles': roles,
          'roomGifts': roomGifts,
          'roomWeek': roomWeek,
          'roomClaimed': roomClaimed,
          'bag': bag,
          'cps': cps,
          'cpl': [for (final x in cpl) x.map],
          'cpx': cpx,
          'opts': opts,
        };
    await p.setString('state', jsonEncode(st));
    saved.value++;
    try {
      onSaved?.call({...st, 'name': name, 'uid': uid});
    } catch (_) {}
  }

  /// put a saved account state (from the cloud) on this phone and load it
  static Future<void> restore(Map<String, dynamic> st) async {
    final p = await SharedPreferences.getInstance();
    if ((st['name'] ?? '').toString().isNotEmpty) await p.setString('name', st['name'].toString());
    if ((st['uid'] ?? '').toString().isNotEmpty) await p.setString('uid', st['uid'].toString());
    await p.setString('state', jsonEncode(st));
    await load();
  }

  static Future<void> reset() async {
    final p = await SharedPreferences.getInstance();
    // the song list belongs to the phone, not to the account: log out / log in must not empty it (owner 23 Dec)
    final mn = p.getStringList('music_names'), mp = p.getStringList('music_paths');
    // the one-time "log in again" of 20 Dec is done on this phone: wiping its mark made people log in again at every start
    final re = p.getBool('relogin_20dec') == true;
    // the highest levels of each login stay too: logging in again never brings a lower one
    final lv = {for (final k in p.getKeys()) if (k.startsWith(LvKeep.key)) k: p.getString(k) ?? ''};
    await p.clear();
    for (final e in lv.entries) {
      await p.setString(e.key, e.value);
    }
    LvKeep.clear();
    onReset?.call();
    if (re) await p.setBool('relogin_20dec', true);
    if (mn != null && mp != null) {
      await p.setStringList('music_names', mn);
      await p.setStringList('music_paths', mp);
    }
    name = '';
    uid = '';
    authUid = '';
    ownerName = nameFont = '';
    ownerTags = [];
    ownerHide = {};
    gold = 0;
    Held.clear();
    received = sent = recharged = bought = diaUsed = svip = svipUntil = vip = vipUntil = beanVip = beanVipUntil = 0;
    firstBonusUsed = false;
    prettyId = car = frame = postFr = cardVid = seat = wave = family = bio = gender = country = birthday = role = roomWeek = photo = thumb = cover = plate = bubble = nameColor = '';
    roomGifts = ownSeen = rstSeen = 0;
    oldOnes = [];
    roomClaimed = [];
    bag = {};
    cpl = [];
    cpx = [];
    roles = [];
    badge = '';
    earnSeen = 0;
    beans = 0;
    demoWiped = true;
    hideMe = false;
    opts = {'bgAudio': true, 'dmFriends': true, 'showLevels': true};
  }
}

// Wealth / Charm level 1..100 from the amount
int levelOf(int x0) {
  final x = x0 ~/ kCoinX; // same levels for the same money in both apps
  if (x <= 0) return 1;
  var lv = 1;
  while (lv < 100 && needFor(lv + 1) <= x) {
    lv++;
  }
  return lv;
}

// ID level 100 = 300 million gold (owner 23 Dec; it was 50 million). Same curve shape, scaled.
int needFor(int lv) => (lv - 1) * (lv - 1) * 300000000 ~/ 9801;
