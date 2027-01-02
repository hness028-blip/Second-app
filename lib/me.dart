import 'newyear.dart';
import 'pack.dart' show PackPic;
import 'postframe.dart';
import 'storeframes.dart';
import 'words.dart';
import 'ledger.dart' show Ledger, ReceiptsPage;
import 'salarysend.dart' show SalaryInPage, kSellerPosts;
import 'posts.dart' show ApplyPage, PostRequestsPage;
import 'flavor.dart';
// Me tab + Wallet (Gold / Diamond), Store, Bag, Levels, SVIP and Settings.
import 'launchhue.dart';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'dm.dart' show InboxPage;
import 'banpower.dart' show LentPowersPage;
import 'powerspanel.dart' show PowersPage, havePowers;
import 'official.dart' show OfficialPage, ComplaintsPage;
import 'svippage.dart';
import 'editprofile.dart' show EditProfilePage;
import 'cpcouple.dart' show CoupleHeart, CoupleHeartCard;
import 'cpflow.dart' show askCpWith, pickCpToEnd;
import 'cplevel.dart' show CpPts;
import 'cpfx.dart' show CpDemo, cpLook, showCpDemo;

import 'package:cloud_firestore/cloud_firestore.dart' show GetOptions, Source;
import 'package:flutter/material.dart';

import 'codeentry.dart' show megaEntries;
import 'mega.dart';
import 'package:flutter/services.dart';
import 'roomplus.dart' show shinyRoleBadge, playBig;
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/foundation.dart' show compute;
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud.dart';
import 'fx.dart';
import 'bubbles.dart';
import 'giftanim.dart' show AnimFrame, svipFrameColors;
import 'broadcast.dart' show ownerAnnounce;
import 'ownerpro.dart' show LiveDashboardPage, ReportsPage, ModLogPage, AllBlocksPage, RoomPowersPage, BlockFinderPage;
import 'salary.dart' show MicTimePage, SendSalaryPage, SalaryRequestsPage;
import 'salarypanel.dart' show CenterPage, SalaryPanelPage, SalaryCut, TeamCenter, TeamsPage, centerName, centersOf;
import 'entries.dart' show EntriesPage;
import 'ownertools.dart' show Restrict, OwnerTagsPage;
import 'search.dart' show SearchPage;
import 'social.dart' show myCovers, CoverSlider, picOptions, copyId, showUserCard, myPublic, FullProfilePage, BlockListPage, ShinyId, SpecialIdPill, ShinyName, BigCpCard, wornNameplate;
import 'guard.dart' show Guard;
import 'playbill.dart' show PlayBill;
import 'updater.dart' show kPlayBuild;
import 'owner.dart';
import 'main.dart' show LoginPage;
import 'sheetfx.dart';
import 'ownold.dart' show Old;
import 'state.dart';
import 'rewards.dart' show RewardsPage;
import 'movdp.dart' show isMovingPic;
import 'movingpic.dart';
import 'movingpick.dart';
import 'svga.dart';
import 'ui.dart';
import 'follow.dart' show FollowCounts;
import 'ownerhub.dart' show OwnerHubPage;
import 'vibe.dart';
import 'flowfx.dart';
import 'cropper.dart';
import 'codeentry.dart' show codeEntryIcon;
import 'lvplates.dart';
import 'badgewall.dart';
import 'staffpage.dart' show StaffPowersPage;
import 'ownerplus.dart' show can, ResellerPage, AppCfg;
import 'package:url_launcher/url_launcher.dart';
import 'lightloop.dart';

const kTeal = Color(0xFF19C7B3);
const kInk = Color(0xFF231A14); // dark text on the light pages

class Item {
  final String key;
  final String name;
  final String pic;
  final int _perDay;
  int get perDay => _perDay * kCoinX; // VIBE coins are 10x the number
  const Item(this.key, this.name, this.pic, this._perDay);
}

// only real frame-by-frame animations (no more one picture sliding across the screen)
final kCars = [
  ..._kCars0,
  // 100 new live-drawn entries (owner 20 Dec 9 pm: 1000+ items)
  for (final e in megaEntries()) Item(e[0] as String, e[1] as String, 'code_${(e[0] as String).substring(3)}', e[2] as int),
];
const _kCars0 = [
  if (!kVibe) Item('gxe_flame', 'Flame Supercar', 'gx_flame', 7999),
  if (!kVibe) Item('gxe_pearl', 'White Pearl Limo', 'gx_pearl', 7999),
  if (!kVibe) Item('gxe_storm', 'Gold Storm Jeep', 'gx_storm', 8999),
  if (!kVibe) Item('gxe_king', 'Crown King Car', 'gx_king', 12999),
  if (!kVibe) Item('gxe_volt', 'Thunder Hypercar', 'gx_volt', 9999),
  if (!kVibe) Item('gxe_vintage', 'Silver Classic Car', 'gx_vintage', 8999),
  if (!kVibe) Item('gxe_plane', 'Paper Plane', 'gx_plane', 2999),
  if (!kVibe) Item('gxe_tiger', 'Golden Fire Tiger', 'gx_tiger', 12999),
  if (!kVibe) Item('gxe_macaw', 'Rainbow Macaw', 'gx_macaw', 5999),
  if (!kVibe) Item('gxe_heli', 'Red Helicopter', 'gx_heli', 9999),
  Item('xcar_gold', 'Gold Supercar', 'fx_car_gold_icon', 3999),
  Item('xcar_ruby', 'Ruby Supercar', 'fx_car_ruby_icon', 3999),
  Item('xcar_sapphire', 'Sapphire Supercar', 'fx_car_sapphire_icon', 3999),
  Item('xcar_emerald', 'Emerald Supercar', 'fx_car_emerald_icon', 3999),
  Item('xcar_pink', 'Pink Diamond Supercar', 'fx_car_pink_icon', 3999),
  Item('xcar_black', 'Black Pearl Supercar', 'fx_car_black_icon', 4500),
  Item('xcar_silver', 'Silver Ghost Supercar', 'fx_car_silver_icon', 4500),
  Item('car_jet', 'Golden Private Jet', 'vehicle_jet', 9999),
  Item('car_yacht', 'Royal Yacht', 'vehicle_yacht', 9999),
  Item('syacht_gold', 'Pearl Gold Yacht', 'vehicle_5', 8888),
  Item('syacht_rose', 'Ruby Light Yacht', 'vehicle_6', 8888),
  Item('xchariot_gold', 'Royal Gold Chariot', 'fx_chariot_gold_icon', 7777),
  Item('xchariot_silver', 'Silver Pegasus Chariot', 'fx_chariot_silver_icon', 6666),
  Item('xchariot_rose', 'Rose Pegasus Chariot', 'fx_chariot_rose_icon', 6666),
  Item('xchariot_sapphire', 'Sapphire Pegasus Chariot', 'fx_chariot_sapphire_icon', 6666),
  // his moving lions, dragons and yachts as entry rides too
  Item('ride_lioncub', 'Lion Cub Ride', 'ga_lion_s', 2999),
  Item('ride_lion', 'Golden Lion Ride', 'ga_lion_m', 5999),
  Item('ride_lionrun', 'Running Lion Ride', 'ga_lionrun', 6999),
  Item('ride_lionking', 'Lion King Ride', 'ga_lion_l', 9999),
  Item('ride_babydragon', 'Baby Dragon Ride', 'ga_dragon_s', 3999),
  Item('ride_firedragon', 'Fire Dragon Ride', 'ga_dragon_m', 7999),
  Item('ride_dragonking', 'Dragon King Ride', 'ga_dragon_l', 12999),
  Item('ride_yacht_s', 'Little Yacht Ride', 'ga_yacht_s', 2999),
  Item('ride_yacht_m', 'Silver Yacht Ride', 'ga_yacht_m', 5999),
  Item('ride_rocket_s', 'Mini Rocket Ride', 'ga_rkt_s', 3333),
  Item('ride_rocket_m', 'Silver Rocket Ride', 'ga_rkt_m', 5555),
  Item('ride_rocket_b', 'Crown Rocket Ride', 'ga_rkt_b', 9999),
  Item('ride_rocket', 'Royal Rocket Ride', 'ga_rkt_l', 8888),
  // our own live-drawn entries (lib/codeentry.dart) - owner 20 Dec "make entries"
  Item('xe_comet', 'Golden Comet Entry', 'code_comet', 5555),
  Item('xe_wings', 'Angel Wings Entry', 'code_wings', 6666),
  Item('xe_portal', 'Magic Portal Entry', 'code_portal', 7777),
  Item('xe_thunder', 'Thunder King Entry', 'code_thunder', 8888),
  Item('xe_carpet', 'Royal Carpet Entry', 'code_carpet', 9999),
  Item('xe_galaxy', 'Galaxy Storm Entry', 'code_galaxy', 12999),
];
// the VIP4-8 "badge" frames were removed: they looked like badges and covered the face
final kFrames = [
  ..._kFrames0,
  for (final e in megaFrameItems()) Item(e[0] as String, e[1] as String, e[2] as String, e[3] as int),
];
const _kFrames0 = [
  Item('fr_blackdragon', 'Black Dragon', 'frame_blackdragon', 1500),
  Item('fr_icephoenix', 'Ice Phoenix', 'frame_icephoenix', 1500),
  Item('fr_whitecrown', 'White-Gold Crown', 'frame_whitecrown', 2000),
  Item('fr_emerald2', 'Emerald Crown', 'frame_emerald2', 900),
  Item('fr_p_dragon', 'Golden Dragon', 'frame_p_dragon', 1375),
  // our own gem frames with wings and a crown (tools/make_gem_art.py)
  Item('fr_g_royal', 'Royal Purple Wings', 'frame_g_royal', 1100),
  Item('fr_g_night', 'Night Violet Wings', 'frame_g_night', 1100),
  Item('fr_g_sapphire', 'Sapphire Blue Wings', 'frame_g_sapphire', 1100),
  Item('fr_g_ruby', 'Ruby Red Wings', 'frame_g_ruby', 1100),
  Item('fr_g_emerald', 'Emerald Wings', 'frame_g_emerald', 1000),
  Item('fr_g_midnight', 'Midnight Gold Wings', 'frame_g_midnight', 1300),
  Item('fr_g_rose', 'Rose Pink Wings', 'frame_g_rose', 1000),
  Item('fr_g_ice', 'Ice Crystal Wings', 'frame_g_ice', 1000),
];

/// where the round photo sits inside each moving VIP frame (dx, dy, diameter as parts of the size)
const kFrameHole = {
  // the eight frames out of the owner's video of 1 Jan, without the SVIP wording
  'frame_pulse_v1': [-0.004, 0.03, 0.51],
  'frame_pulse_v2': [0.013, 0.004, 0.623],
  'frame_pulse_v3': [0.009, 0.026, 0.561],
  'frame_pulse_v4': [-0.003, 0.02, 0.501],
  'frame_pulse_v5': [-0.002, 0.031, 0.514],
  'frame_pulse_v6': [0.005, -0.013, 0.581],
  'frame_pulse_v7': [-0.002, 0.031, 0.57],
  'frame_pulse_v8': [0.004, 0.027, 0.537],
  'frame_pulse_vip4': [0.009, 0.022, 0.50],
  'frame_pulse_vip5': [-0.009, 0.054, 0.56],
  'frame_pulse_vip7': [0.0, 0.031, 0.53],
  'frame_pulse_vip8': [0.0, 0.031, 0.50],
  'frame_pulse_vipx1': [0.0, -0.019, 0.802],
  'frame_pulse_vipx2': [0.0, 0.014, 0.57],
  'frame_pulse_vipx3': [0.0, 0.003, 0.702],
  'frame_pulse_vipx4': [0.0, -0.016, 0.529],
  'frame_pulse_vipx5': [0.0, -0.014, 0.66],
  'frame_pulse_vipx6': [0.0, -0.007, 0.682],
  'frame_pulse_vipx7': [0.0, 0.015, 0.546],
  'frame_pulse_vipx8': [0.0, 0.006, 0.538],
  'frame_pulse_svip1': [0.0, 0.0, 0.506],
  'frame_pulse_svip2': [0.0, 0.0, 0.468],
  'frame_pulse_svip3': [0.0, 0.0, 0.483],
  'frame_pulse_svip4': [0.0, 0.0, 0.479],
  'frame_pulse_svip5': [0.0, 0.0, 0.468],
  'frame_pulse_svip6': [0.0, 0.0, 0.470],
  'frame_pulse_svip7': [0.0, 0.0, 0.468],
  'frame_pulse_svip8': [0.0, 0.0, 0.468],
  // one per post (lib/postframe.dart), cut out of the owner's own videos
  'frame_pulse_post_admin': [0.000, 0.041, 0.475],
  'frame_pulse_post_agency': [-0.031, 0.006, 0.569],
  'frame_pulse_post_agent': [-0.002, 0.002, 0.439],
  'frame_pulse_post_bd': [0.006, 0.039, 0.516],
  'frame_pulse_post_ceo': [0.027, -0.012, 0.463],
  'frame_pulse_post_coowner': [0.002, 0.008, 0.467],
  'frame_pulse_post_cs': [0.006, 0.018, 0.544],
  'frame_pulse_post_host': [0.002, -0.012, 0.569],
  'frame_pulse_post_manager': [0.004, -0.012, 0.473],
  'frame_pulse_post_moderator': [-0.002, 0.039, 0.479],
  'frame_pulse_post_official': [0.000, 0.018, 0.492],
  'frame_pulse_post_owner': [0.014, 0.020, 0.504],
  'frame_pulse_post_reseller': [0.008, 0.049, 0.528],
  'frame_pulse_post_sadmin': [0.008, 0.000, 0.569],
  'frame_pulse_post_subreseller': [0.012, 0.014, 0.569],
  'frame_pulse_post_superagency': [0.004, 0.027, 0.455],
  'frame_pulse_post_superbd': [0.002, 0.014, 0.550],
  'frame_pulse_post_superhost': [-0.031, -0.012, 0.569],
  'frame_pulse_post_supermanager': [0.004, -0.010, 0.382],
  'frame_pulse_post_superreseller': [-0.004, 0.037, 0.455],
  'frame_pulse_post_supervisor': [-0.031, 0.018, 0.561],
  'frame_pulse_post_vipreseller': [-0.025, 0.023, 0.536],
  // the other frames of those videos, without a post name: for the Store
  'frame_pulse_x3': [0.004, -0.012, 0.557],
  'frame_pulse_x8': [0.002, 0.043, 0.569],
  'frame_pulse_x9': [0.014, 0.000, 0.569],
  'frame_pulse_x10': [0.031, 0.010, 0.536],
  'frame_pulse_x13': [0.002, -0.012, 0.544],
  'frame_pulse_x14': [0.012, 0.012, 0.569],
  'frame_pulse_x23': [0.000, -0.012, 0.569],
  // eight frames cut out of the owner's video 6058.mp4 (tools/videoframes), for the Store
};
/// a moving frame rented in the Store, or a VIP / SVIP frame as a thing in the Bag (won in a rocket box): 'frame_pulse_svip5' -> 'SVIP5 Frame'
Item? pulseFrameItem(String key) {
  final m = RegExp(r'^frame_pulse_(svip|vipx)([1-8])$').firstMatch(key);
  return m == null ? storeFrameItem(key) : Item(key, '${m.group(1) == 'svip' ? 'SVIP' : 'VIP'}${m.group(2)} Frame', key, 0);
}

const kSeats = [
  // 12 new mixed ones (owner 28 Dec); the four thrones with a mic on them went out, see kSeatGone in state.dart
  Item('seat_t_crown_ruby', 'Ruby Crown Seat', 'seatskin_t_crown_ruby', 999),
  Item('seat_t_crown_sapphire', 'Sapphire Crown Seat', 'seatskin_t_crown_sapphire', 999),
  Item('seat_t_crown_emerald', 'Emerald Crown Seat', 'seatskin_t_crown_emerald', 999),
  Item('seat_t_crown_amethyst', 'Amethyst Crown Seat', 'seatskin_t_crown_amethyst', 999),
  Item('seat_t_diamond_pearl', 'Pearl Diamond Seat', 'seatskin_t_diamond_pearl', 899),
  Item('seat_t_diamond_ocean', 'Ocean Diamond Seat', 'seatskin_t_diamond_ocean', 899),
  Item('seat_t_diamond_noir', 'Black Diamond Seat', 'seatskin_t_diamond_noir', 899),
  Item('seat_t_gold_rose', 'Golden Rose Seat', 'seatskin_t_gold_rose', 799),
  Item('seat_t_gold_teal', 'Golden Teal Seat', 'seatskin_t_gold_teal', 799),
  Item('seat_t_marble_blossom', 'Marble Blossom Seat', 'seatskin_t_marble_blossom', 799),
  Item('seat_t_lavender_bow', 'Lavender Bow Seat', 'seatskin_t_lavender_bow', 699),
  Item('seat_t_pearl_throne', 'Pearl Throne Seat', 'seatskin_t_pearl_throne', 699),
  // his 20 room-theme seat designs + his gold ring sofa (2026-12-20)
  Item('seat_t_pink_diamond', 'Pink Diamond Seat', 'seatskin_t_pink_diamond', 699),
  Item('seat_t_pink_bow', 'Pink Bow Seat', 'seatskin_t_pink_bow', 799),
  Item('seat_t_pink_blossom', 'Pink Blossom Seat', 'seatskin_t_pink_blossom', 899),
  Item('seat_t_blue_throne', 'Blue Throne Seat', 'seatskin_t_blue_throne', 999),
  Item('seat_t_purple_crown', 'Purple Crown Seat', 'seatskin_t_purple_crown', 699),
  Item('seat_t_candy_pink', 'Candy Pink Seat', 'seatskin_t_candy_pink', 799),
  Item('seat_t_black_crown_ring', 'Black Crown Ring Seat', 'seatskin_t_black_crown_ring', 899),
  Item('seat_t_emerald_throne', 'Emerald Throne Seat', 'seatskin_t_emerald_throne', 999),
  Item('seat_t_red_throne', 'Red Throne Seat', 'seatskin_t_red_throne', 699),
  Item('seat_t_crystal_bubble', 'Crystal Bubble Seat', 'seatskin_t_crystal_bubble', 799),
  Item('seat_t_black_gold_ring', 'Black Gold Ring Seat', 'seatskin_t_black_gold_ring', 899),
  Item('seat_t_gold_ring', 'Gold Ring Seat', 'seatskin_t_gold_ring', 999),
  Item('seat_t_emerald_stage', 'Emerald Stage Seat', 'seatskin_t_emerald_stage', 699),
  Item('seat_t_neon_ring', 'Neon Ring Seat', 'seatskin_t_neon_ring', 799),
  Item('seat_t_aurora_bubble', 'Aurora Bubble Seat', 'seatskin_t_aurora_bubble', 899),
  Item('seat_t_galaxy_orbit', 'Galaxy Orbit Seat', 'seatskin_t_galaxy_orbit', 999),
  Item('seat_t_white_marble', 'White Marble Seat', 'seatskin_t_white_marble', 699),
  Item('seat_t_rose_wine', 'Rose Wine Seat', 'seatskin_t_rose_wine', 799),
  Item('seat_t_peach_glass', 'Peach Glass Seat', 'seatskin_t_peach_glass', 899),
  Item('seat_t_mint_glass', 'Mint Glass Seat', 'seatskin_t_mint_glass', 999),
  Item('seat_sofa_gold', 'Gold Ring Sofa Seat', 'seat_sofa_gold', 888),
  Item('seat_armchair', 'Gold Armchair', 'seatskin_armchair', 577),
  Item('seat_armchair_green', 'Emerald Velvet Armchair', 'seatskin_armchair_green', 677),
  Item('seat_armchair_diamond', 'Diamond Pearl Armchair', 'seatskin_armchair_diamond', 1299),
  Item('seat_armchair_crown', 'Red King Armchair', 'seatskin_armchair_crown', 999),
  Item('seat_armchair_rose', 'Rose Armchair', 'seatskin_armchair_rose', 577),
  Item('seat_armchair_silver', 'Silver Armchair', 'seatskin_armchair_silver', 577),
  Item('seat_armchair_sapphire', 'Sapphire Armchair', 'seatskin_armchair_sapphire', 577),
];
final kWaves = [
  // the newest 80 first (owner 23 Dec)
  for (final e in megaWaveItems(kMegaWaveOld)) Item(e[0] as String, e[1] as String, 'ring_wave', e[2] as int),
  ..._kWaves0,
  for (final e in megaWaveItems(0, kMegaWaveOld)) Item(e[0] as String, e[1] as String, 'ring_wave', e[2] as int),
];
const _kWaves0 = [
  Item('wave_gold', 'Golden Ripple', 'ring_wave', 777),
  Item('wave_purple', 'Purple Star Orbit', 'ring_wave', 677),
  Item('wave_peach', 'Soft Peach Ripple', 'ring_wave', 577),
  Item('wave_bars_neon', 'Neon Sound Bars', 'ring_wave', 999),
  Item('wave_bars_fire', 'Fire Sound Bars', 'ring_wave', 999),
  Item('wave_ice', 'Ice Sound Bars', 'ring_wave', 888),
  Item('wave_hearts', 'Flying Hearts', 'ring_wave', 1299),
  Item('wave_stars', 'Star Orbit', 'ring_wave', 1199),
  Item('wave_emerald', 'Emerald Orbit', 'ring_wave', 1199),
  Item('wave_flame', 'Flame Crown', 'ring_wave', 1599),
  Item('wave_rainbow', 'Rainbow Pulse', 'ring_wave', 1799),
  Item('wave_galaxy', 'Galaxy Pulse', 'ring_wave', 1999),
];
final kWaveColor = {
  for (final e in kWaveStyles.entries) e.key: e.value[1] as Color,
};
/// official badges for sale: shown on profile and next to the name in chat
final kBadges = [
  ..._kBadges0,
  for (final e in megaBadgeItems()) Item(e[0] as String, e[1] as String, e[2] as String, e[3] as int),
];
const _kBadges0 = [
  Item('bdg_family', 'Family Gold Badge', 'bd_family', 1500),
  Item('bdg_family_emerald', 'Family Emerald Badge', 'bd_family_emerald', 1800),
  Item('bdg_family_amethyst', 'Family Amethyst Badge', 'bd_family_amethyst', 1800),
  Item('bdg_elite', 'Elite Crown Badge', 'bd_family_elite', 3000),
  Item('bdg_elite_sapphire', 'Elite Sapphire Badge', 'bd_family_elite_sapphire', 3500),
  Item('bdg_elite_amethyst', 'Elite Amethyst Badge', 'bd_family_elite_amethyst', 3500),
  Item('bdg_np_dragon', 'Golden Dragon Plate', 'np_dragon', 5000),
  Item('bdg_np_dragon_blue', 'Blue Dragon Plate', 'np_dragon_blue', 5000),
  Item('bdg_np_dragon_ruby', 'Ruby Dragon Plate', 'np_dragon_ruby', 5500),
  Item('bdg_np_dragon_emerald', 'Emerald Dragon Plate', 'np_dragon_emerald', 5500),
  Item('bdg_np_eagle', 'Golden Eagle Plate', 'np_eagle', 4000),
  Item('bdg_np_eagle_silver', 'Silver Eagle Plate', 'np_eagle_silver', 4000),
  Item('bdg_np_eagle_rose', 'Rose Eagle Plate', 'np_eagle_rose', 4000),
  Item('bdg_np_bronze', 'Bronze Shield Plate', 'np_bronze', 2500),
  Item('bdg_np_bronze_silver', 'Silver Shield Plate', 'np_bronze_silver', 2500),
  Item('bdg_np_bronze_sapphire', 'Sapphire Shield Plate', 'np_bronze_sapphire', 2800),
  Item('bdg_np_bronze_emerald', 'Emerald Shield Plate', 'np_bronze_emerald', 2800),
  Item('bdg_crown', 'Crown Badge', 'badge_crown', 2000),
  Item('bdg_diamond', 'Diamond Badge', 'badge_diamond', 2000),
  Item('bdg_flame', 'Flame Badge', 'badge_flame', 1500),
  Item('bdg_shield', 'Shield Badge', 'badge_shield', 1500),
  // our own gem badges in many colours (tools/make_gem_art.py)
  Item('bdg_nb_royal_king', 'Purple King Badge', 'nb_royal_king', 1800),
  Item('bdg_nb_night_legend', 'Night Legend Badge', 'nb_night_legend', 2200),
  Item('bdg_nb_sapphire_star', 'Blue Star Badge', 'nb_sapphire_star', 1600),
  Item('bdg_nb_ruby_hero', 'Red Hero Badge', 'nb_ruby_hero', 1800),
  Item('bdg_nb_emerald_elite', 'Emerald Elite Badge', 'nb_emerald_elite', 1800),
  Item('bdg_nb_midnight_boss', 'Black Boss Badge', 'nb_midnight_boss', 2500),
  Item('bdg_nb_rose_queen', 'Pink Queen Badge', 'nb_rose_queen', 1800),
  Item('bdg_nb_ice_ace', 'Ice Ace Badge', 'nb_ice_ace', 1600),
];

/// badges that come free with VIP / SVIP (wear them from Me > Badges): key, name, picture, vip, svip
const kVipBadges = [
  ['bdg_nb_royal_vip', 'VIP Purple Star', 'nb_royal_vip', 2, 0],
  ['bdg_nb_sapphire_vip', 'VIP Blue Crown', 'nb_sapphire_vip', 4, 0],
  ['bdg_nb_ruby_vip', 'VIP Red Gem', 'nb_ruby_vip', 6, 0],
  ['bdg_nb_night_svip', 'SVIP Night Crown', 'nb_night_svip', 0, 1],
];

/// a badge picture: our gem badges are pictures with a moving shine, the others play as SVGA
Widget badgeArt(String pic, {double size = 90}) => vibeTurn(_badgeArt(pic, size)); // Mehfil: its own badge colours
Widget _badgeArt(String pic, double size) => pic.startsWith('mb_')
    ? MegaBadge(pic, size: size)
    : pic.startsWith('nb_')
    ? ShineBadge('assets/$pic.png', size: size)
    : SvgaView(pic, placeholder: const Icon(Icons.military_tech_rounded, color: kGold, size: 40));

/// a picture with a soft light that sweeps across it again and again
class ShineBadge extends StatefulWidget {
  final String asset;
  final double size;
  const ShineBadge(this.asset, {super.key, this.size = 90});
  @override
  State<ShineBadge> createState() => _ShineBadgeState();
}

class _ShineBadgeState extends State<ShineBadge> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, child) {
          final t = a.value * 3 - 1; // sweep, then rest
          final s = 1 + 0.04 * (1 - (2 * (a.value - 0.5)).abs());
          return Transform.scale(
            scale: s,
            child: ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(t - 0.4, -1),
                end: Alignment(t + 0.4, 1),
                colors: const [Color(0x00FFFFFF), Color(0x88FFFFFF), Color(0x00FFFFFF)],
              ).createShader(r),
              child: child,
            ),
          );
        },
        child: Image.asset(widget.asset, width: widget.size, height: widget.size, fit: BoxFit.contain),
      );
}

/// name plates for sale (owner's designs): the name is written on the plate
const kPlates = [
  // owner's moving plates (animated, green removed)
  Item('pl3_phoenix', 'Golden Phoenix Plate', 'np3_1', 6000),
  Item('pl3_eagle', 'Emerald Eagle Plate', 'np3_2', 6000),
  Item('pl3_jade_dragon', 'Jade Dragon Plate', 'np3_3', 8000),
  Item('pl3_lion', 'Royal Lion Plate', 'np3_4', 8000),
  Item('pl3_gold_dragon', 'Gold Dragon Plate', 'np3_5', 7000),
  Item('pl3_wolf', 'Night Wolf Plate', 'np3_6', 7000),
  Item('pl3_tiger', 'Tiger King Plate', 'np3_7', 9000),
  Item('pl3_ruby_lion', 'Ruby Lion Plate', 'np3_8', 9000),
  Item('pl3_crown', 'Purple Crown Plate', 'np3_9', 10000),
  Item('pl3_emerald', 'Emerald Gem Plate', 'np3_10', 5000),
  Item('pl3_fire_phoenix', 'Fire Phoenix Plate', 'np3_11', 12000),
  Item('pl3_red_dragon', 'Red Dragon Plate', 'np3_12', 12000),
  Item('pl_crown', 'Black Crown Plate', 'np2_crown', 3000),
  Item('pl_fairy', 'Dark Fairy Plate', 'np2_fairy', 4000),
  Item('pl_flamingo', 'Rose Flamingo Plate', 'np2_flamingo', 2500),
  Item('pl_mermaid', 'Mermaid Plate', 'np2_mermaid', 4000),
  Item('pl_wings', 'Dark Wings Plate', 'np2_wings', 3000),
  Item('pl_lotus', 'Crystal Lotus Plate', 'np2_lotus', 2500),
];

String platePic(String key) {
  for (final b in kPlates) {
    if (b.key == key) return b.pic;
  }
  return '';
}

/// a bought name plate with the name written on it, with a light running across
Widget namePlate(String pic, String name, {double height = 40}) => SizedBox(
      height: height,
      child: AspectRatio(
        aspectRatio: 2.6,
        child: Shine(
          child: Stack(children: [
            Positioned.fill(child: fxOver(PackPic('assets/$pic.png'))),
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: const Alignment(0.55, 0),
                widthFactor: 0.48,
                heightFactor: 0.42,
                child: FittedBox(
                  child: Text(name.isEmpty ? 'Name' : name,
                      maxLines: 1,
                      style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFFFE6A8),
                          shadows: [Shadow(color: Colors.black, blurRadius: 4), Shadow(color: Color(0xFFE0A040), blurRadius: 10)])),
                ),
              ),
            ),
          ]),
        ),
      ),
    );

String badgeSvga(String key) {
  for (final b in kBadges) {
    if (b.key == key) return b.pic;
  }
  for (final b in kVipBadges) {
    if (b[0] == key) return b[2] as String;
  }
  return '';
}

// Three times as much since 2 Jan (owner: "the CP system is very cheap", "make it three times"); Mehfil keeps the old prices.
// [key, name, picture (his moving CP emblem), price, what it does, CP type for the colours]
const kCards = [
  ['card_love', 'Love CP Card', 'assets/cp_love_beat.webp', (kVibe ? 20777 : 62999) * kCoinX, 'Make a Love CP - crystal hearts with an arrow and butterflies move when you sit on mics side by side', 'Couple'],
  ['card_bro', 'Brother Card', 'assets/cp_brother.webp', (kVibe ? 12999 : 38999) * kCoinX, 'Make a Brother CP - a winged handshake with growing green stars moves when you sit on mics side by side', 'Brother'],
  ['card_sis', 'Sister Card', 'assets/cp_sister.webp', (kVibe ? 10999 : 32999) * kCoinX, 'Make a Sister CP - a pink heart with wings moves when you sit on mics side by side', 'Sister'],
  ['card_bff', 'Best Friend Card', 'assets/cp_friend.webp', (kVibe ? 8888 : 26999) * kCoinX, 'Make a Best Friend CP - a handshake badge with wings moves when you sit on mics side by side', 'Best Friend'],
  ['card_cousin', 'Cousin Card', 'assets/cp_cousin.webp', (kVibe ? 6666 : 19999) * kCoinX, 'Make a Cousin CP - a ruby heart with an arrow moves when you sit on mics side by side', 'Cousin'],
  ['card_rel', 'Relative Card', 'assets/cp_relative.webp', (kVibe ? 4999 : 14999) * kCoinX, 'Make a Relative CP - a pink heart with wings moves when you sit on mics side by side', 'Relative'],
  ['card_sep', 'Love Separation Card', 'assets/cp_heart_wings.webp', (kVibe ? 5200 : 15999) * kCoinX, 'Ends your Love CP, nothing else', 'sep'],
  ['card_bsep', 'Relation Separation Card', 'assets/cp_friend.webp', (kVibe ? 2999 : 8999) * kCoinX, 'Ends one Brother / Sister / Friend / Cousin / Relative CP, you choose which', 'sep'],
];

/// the picture of a card; a Separation card is the same emblem in grey, with a broken heart on it
class CardPic extends StatelessWidget {
  final List<Object> c;
  final double size;
  const CardPic(this.c, {super.key, this.size = 44});
  @override
  Widget build(BuildContext context) {
    final p = Image.asset(c[2] as String, width: size, height: size, fit: BoxFit.contain, gaplessPlayback: true);
    if (c[5] != 'sep') return p;
    return Stack(alignment: Alignment.center, children: [
      ColorFiltered(colorFilter: const ColorFilter.matrix([0.33, 0.33, 0.33, 0, 0, 0.33, 0.33, 0.33, 0, 0, 0.33, 0.33, 0.33, 0, 0, 0, 0, 0, 1, 0]), child: p),
      Icon(Icons.heart_broken_rounded, color: const Color(0xFFFF6B6B), size: size * .38),
    ]);
  }
}

const kSvipPrice = [10000 * kCoinX, 28000 * kCoinX, 98000 * kCoinX, 210000 * kCoinX, 350000 * kCoinX, 630000 * kCoinX, 980000 * kCoinX, 1610000 * kCoinX];
// same rate as before (Rs 1,000 = 5,000 gold), shown in US dollars: \$1 = 1,400 gold
const kPacks = [
  [1400 * kCoinX, 1],
  [7000 * kCoinX, 5],
  [14000 * kCoinX, 10],
  [35000 * kCoinX, 25],
  [70000 * kCoinX, 50],
  [140000 * kCoinX, 100],
];

// Room reward: gifts received in your room this week -> gold for the room owner
const kRoomTiers = [
  [50000 * kCoinX, 1000 * kCoinX],
  [200000 * kCoinX, 5000 * kCoinX],
  [1000000 * kCoinX, 30000 * kCoinX],
  [5000000 * kCoinX, 150000 * kCoinX],
  [20000000 * kCoinX, 600000 * kCoinX],
];

const kRoleCol = {
  'OWNER': Color(0xFFCC1414),
  'CEO': Color(0xFFD99A0D),
  'Official': Color(0xFF1A73E8),
  'CS': Color(0xFF16A37F),
  'Manager': Color(0xFF7B3CFF),
  'Reseller': Color(0xFFE07A10),
  'Agent': Color(0xFFB0306A),
  'BD': Color(0xFF9A4A10),
  'Admin': Color(0xFFC2185B),
  'Host': Color(0xFFE91E63),
  'Super Admin': Color(0xFFD4A017),
};

/// Tags shown with my name: the owner (ID 143) gets OWNER, CEO and Official.
List<String> myRoles() {
  if (Me.isOwner) return Me.ownerTags.isEmpty ? ['OWNER', 'CEO', 'Official'] : List<String>.from(Me.ownerTags);
  if (Me.roles.isNotEmpty) return List<String>.from(Me.roles);
  if (Me.role.isNotEmpty) return [Me.role];
  return [];
}

Widget roleTag(String r) => shinyRoleBadge(r);

/// owner 25 Dec: coins and every number short everywhere: 20K, 100K, 1.25M. Cut, never rounded up
/// (nobody sees more than there is).
String fmt(int n) {
  if (n < 0) return '-${fmt(-n)}';
  String cut(int unit) {
    final v = n * 100 ~/ unit; // hundredths
    final w = v ~/ 100, r = v % 100;
    if (r == 0 || w >= 100) return '$w';
    return r % 10 == 0 ? '$w.${r ~/ 10}' : '$w.${r.toString().padLeft(2, '0')}';
  }

  if (n >= 1000000000) return '${cut(1000000000)}B';
  if (n >= 1000000) return '${cut(1000000)}M';
  if (n >= 1000) return '${cut(1000)}K';
  return '$n';
}

void toast(BuildContext c, String t) {
  final m = ScaffoldMessenger.of(c);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
      backgroundColor: kCard2,
      duration: const Duration(milliseconds: 2500),
      content: Text(t, style: const TextStyle(color: kText))));
  // safety: always gone after 3 s, even on phones where it would stay
  Future.delayed(const Duration(seconds: 3), () {
    try {
      m.hideCurrentSnackBar();
    } catch (_) {}
  });
}

/// A worn VIP / SVIP frame never stays below what the person has now: wearing a VIP1 frame while
/// being SVIP8 shows the SVIP8 frame (tier: VIP1-8 = 1-8, SVIP1-8 = 11-18).
int _pulseRank(String fr) {
  final m = RegExp(r'^frame_pulse_(svip|vipx)(\d)').firstMatch(fr);
  if (m == null) return 0;
  return (m.group(1) == 'svip' ? 10 : 0) + int.parse(m.group(2)!);
}

String bestPulseFrame(String fr, int tier) {
  if (tier <= 0) return fr;
  final best = tier > 10 ? 'frame_pulse_svip${(tier - 10).clamp(1, 8)}' : 'frame_pulse_vipx${tier.clamp(1, 8)}';
  return _pulseRank(fr) < _pulseRank(best) ? best : fr;
}

/// My picture (round) with my frame (or my SVIP frame) around it.
class MyAvatar extends StatelessWidget {
  final double size;
  const MyAvatar({super.key, this.size = 90});

  @override
  Widget build(BuildContext context) {
    String? fr;
    if (Me.frame == 'none') {
      fr = null; // frame taken off
    } else if (Me.frame.startsWith('frame_pulse_')) {
      fr = Me.frame; // exactly the VIP / SVIP frame the person picked - nothing else
    } else if (Me.frame.isNotEmpty) {
      final it = kFrames.where((f) => f.key == Me.frame);
      if (it.isNotEmpty) fr = it.first.pic;
    }
    // RULE: only what the person puts on shows - no automatic VIP / SVIP frame or ring on top
    final hole = fr == null ? null : kFrameHole[fr];
    // the picture stays big and clear (about 62% of the box); the frame is drawn larger around it
    // and may spill outside the box, like real apps
    // the picture stays as big with a frame as without; the frame grows around it instead
    final d0 = size * 0.86;
    final fs = fr == null ? size : (d0 / (hole?[2] ?? 0.6)).clamp(size, size * 2.2); // frame size so its hole fits the picture
    // the picture sits inside the frame's hole, never over its design
    final d = fr == null ? d0 : (fs * (hole?[2] ?? 0.6) * 0.96 < d0 ? fs * (hole?[2] ?? 0.6) * 0.96 : d0);
    final moving = fr != null && fr.startsWith('frame_pulse_');
    if (fr != null && kFrameOver.contains(fr)) {
      return HoleFrame(frame: fr, size: size, bigPhoto: true, child: (x) => FittedBox(fit: BoxFit.cover, child: MyPhoto(size: x, ring: false)));
    }
    final box = SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        if (fr != null)
          IgnorePointer(
            child: OverflowBox(
              maxWidth: fs,
              maxHeight: fs,
              child: SizedBox(
                width: fs,
                height: fs,
                child: moving ? ZipAnim('assets/$fr.zip', size: fs) : FlowFrame(pic: 'assets/$fr.png', size: fs),
              ),
            ),
          ),
        // picture ON TOP of the frame: always an exact circle (the frame's oval hole can't cut it)
        Transform.translate(
          offset: Offset((hole?[0] ?? 0) * fs, -(hole?[1] ?? 0) * fs),
          child: fr == null
              ? MyPhoto(size: d, ring: false)
              : Container(
                  width: d,
                  height: d,
                  decoration: const BoxDecoration(shape: BoxShape.circle), // no yellow ring
                  // always an exact circle: the photo is cut round to the same width and height
                  child: ClipOval(child: SizedBox(width: d, height: d, child: FittedBox(fit: BoxFit.cover, child: MyPhoto(size: d, ring: false)))),
                ),
        ),
      ]),
    );
    return box;
  }
}

/// My own picture, always round. A GIF picture moves only for VIP6+ / SVIP6+.
class MyPhoto extends StatelessWidget {
  final double size;
  final bool ring;
  const MyPhoto({super.key, required this.size, this.ring = true});

  @override
  Widget build(BuildContext context) {
    final p = Me.photo;
    final gif = p.toLowerCase().endsWith('.gif');
    if (p.isEmpty || !File(p).existsSync() || (gif && !Me.canGif)) {
      return Avatar(Me.name, pic: Me.thumb, size: size, ring: ring);
    }
    final img = ClipOval(
        child: Image.file(File(p), width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true));
    if (!ring) return img;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: goldGrad),
      child: ClipOval(
          child: Image.file(File(p), width: size - 5, height: size - 5, fit: BoxFit.cover, gaplessPlayback: true)),
    );
  }
}

/// my new profile picture. false = the app owner took this one off me before: it waits for his yes (ownold.dart)
Future<bool> _myDp(BuildContext context, String thumb, String photo) async {
  final e = await Old.picFirst(thumb, photo);
  if (e.isNotEmpty) {
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: kCard,
          title: const Text('Profile picture'),
          content: Text(e),
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
        ),
      );
    }
    return false;
  }
  Me.thumb = thumb;
  Me.photo = photo;
  return true;
}

/// a video from the phone as my moving profile picture
Future<void> _videoDp(BuildContext context, String path) async {
  final b = await videoMoving(context, path, kGifDpMax, where: 'profile picture');
  if (b == null) return;
  final f = await savePic(b, 'my_photo_${DateTime.now().millisecondsSinceEpoch}.gif'); // '.gif' = moves (MyPhoto)
  if (f.isEmpty) {
    if (context.mounted) toast(context, 'Not saved - no free space on this phone');
    return;
  }
  if (!await _myDp(context, base64Encode(b), f)) return;
  await Me.save();
  if (context.mounted) toast(context, 'Moving picture set - everyone sees it move');
}

/// Moving profile picture, a video or a GIF (VIP6+ / every SVIP / owner), from the gallery or from files.
/// It moves for everyone (seats, chat, cards).
Future<void> pickMyGif(BuildContext context) async {
  if (!Me.canGif) {
    toast(context, 'A moving picture (video or GIF) opens at VIP6 or any SVIP');
    return;
  }
  if (Restrict.blocked(context, 'dp', 'profile picture')) return;
  final path0 = await pickMovingFile(context);
  if (path0 == null || !context.mounted) return;
  if (await isVideoFile(path0)) {
    if (context.mounted) await _videoDp(context, path0);
    return;
  }
  if (await File(path0).length() > 40 * 1024 * 1024) {
    if (context.mounted) toast(context, 'GIF too big (max 40 MB)');
    return;
  }
  final data = await File(path0).readAsBytes();
  // any GIF works now, also a big or long one: it is made small on the phone (owner 25 Dec)
  if (!isMovingPic(data)) {
    if (context.mounted) toast(context, 'This file does not move - pick a video or a GIF');
    return;
  }
  if (context.mounted) toast(context, 'Making your moving picture...');
  // everyone else sees a small square moving copy (made smaller until it fits), never a still picture
  Uint8List? small = data.length <= kGifDpMax ? data : await movingSquare(data, kGifDpMax);
  final th = small != null ? base64Encode(small) : await makeThumb(data);
  final path = await savePic(data, 'my_photo_${DateTime.now().millisecondsSinceEpoch}.gif');
  if (!context.mounted || !await _myDp(context, th, path)) return;
  await Me.save();
  if (context.mounted) {
    toast(context, small != null ? 'Moving picture set - everyone sees it move' : 'Moving picture set (this phone could not make it move for others - try another GIF)');
  }
}

/// Pick my picture from the gallery. A video or GIF (moving picture) only for VIP6, VIP7, VIP8 and every SVIP.
Future<void> pickMyPhoto(BuildContext context, {ImageSource source = ImageSource.gallery}) async {
  if (Restrict.blocked(context, 'dp', 'profile picture')) return;
  final x = source == ImageSource.gallery ? await pickGallery() : await ImagePicker().pickImage(source: source, imageQuality: 92);
  if (x == null || !context.mounted) return;
  if (await isVideoFile(x.path)) {
    if (!context.mounted) return;
    return Me.canGif ? _videoDp(context, x.path) : toast(context, 'A moving picture (video or GIF) opens at VIP6 or any SVIP');
  }
  var data = await x.readAsBytes();
  final gif = isMovingPic(data); // looked at inside: the gallery often gives a GIF another name, and it stood still
  if (!context.mounted) return;
  if (gif && !Me.canGif) {
    if (context.mounted) toast(context, 'A moving picture (video or GIF) opens at VIP6 or any SVIP');
    return;
  }
  if (!gif) {
    // crop the picture round before using it
    if (!context.mounted) return;
    final c = await cropPicture(context, data, aspect: 1, outWidth: 512, circle: true);
    if (c == null) return;
    data = c;
  }
  // small copy everyone sees in chat, seats and cards: a GIF stays MOVING for everyone
  Uint8List? small;
  if (gif) small = data.length <= kGifDpMax ? data : await movingSquare(data, kGifDpMax);
  final th = small != null ? base64Encode(small) : await makeThumb(data);
  final path = await savePic(data, 'my_photo_${DateTime.now().millisecondsSinceEpoch}${gif ? '.gif' : '.png'}');
  if (!context.mounted || !await _myDp(context, th, path.isNotEmpty ? path : x.path)) return;
  await Me.save();
  if (context.mounted) toast(context, gif ? 'Moving picture set' : 'Picture set');
}

/// sending (wealth) level = the owner's dark emblem plates; receiving (charm) level = his round-icon pills
// sending (wealth) level a little bigger, receiving (charm) level a little smaller
// Mehfil swaps the two level sets so its level badges never look like Second's
Widget levelPill(int lv, {bool charm = false}) => lv < 0
    ? const SizedBox.shrink() // a hidden level (owner chose to hide it)
    : charm
    ? LvBadge(lv, set: kVibe ? 'lvsend' : 'lvbadge', height: 18)
    : LvBadge(lv, set: kVibe ? 'lvbadge' : 'lvsend', height: 24);
const _kSendY = [0.592, 0.50, 0.483, 0.54, 0.555, 0.468, 0.50, 0.53, 0.495, 0.50, 0.505]; // middle of the plate, where the number stands
const _kSendRatio = [2.06, 2.235, 2.697, 2.185, 2.275, 2.15, 2.33, 1.945, 2.375, 2.28, 2.08];

/// Wealth level badge from the owner's set (one design per 10 levels: star, diamond, crown,
/// medal, red crown, amethyst, mask, winged shield, tiger, lion, dragon). The number is drawn on
/// it, and a light sweeps across - faster and brighter the higher the level.
const _kLvRatio = [2.623, 2.652, 2.743, 2.412, 2.727, 2.682, 2.412, 2.567, 2.581, 2.667, 2.264];
const _kLvY = [0.484, 0.503, 0.494, 0.457, 0.483, 0.447, 0.503, 0.476, 0.489, 0.486, 0.483];

class LvBadge extends StatefulWidget {
  final int lv;
  final double height;
  final String set; // 'lvbadge' (round-icon pills) or 'lvsend' (dark emblem plates)
  const LvBadge(this.lv, {super.key, this.height = 22, this.set = 'lvbadge'});
  @override
  State<LvBadge> createState() => _LvBadgeState();
}

class _LvBadgeState extends State<LvBadge> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(
      vsync: this, duration: Duration(milliseconds: (3200 - widget.lv * 18).clamp(1300, 3200)))
    ..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = (widget.lv < 10 ? 0 : widget.lv ~/ 10).clamp(0, 10);
    final h = widget.height;
    final send = widget.set == 'lvsend';
    final w = h * (send ? _kSendRatio[t] : _kLvRatio[t]);
    final strength = 0.35 + (widget.lv.clamp(0, 100) / 100) * 0.5;
    return SizedBox(
      width: w,
      height: h,
      child: Stack(children: [
        Positioned.fill(child: fxOver(Image.asset('assets/${widget.set}_$t.png', fit: BoxFit.fill), kind: t >= 5 ? 'fx_embers' : 'fx_sparkle')),
        // the light is cut out of the badge's own shape (srcIn), never a box around it
        Positioned.fill(child: GleamPic('assets/${widget.set}_$t.png', a, strength: strength)),
        Positioned(
          left: w * (send ? 0.42 : 0.40),
          right: w * (send ? 0.12 : 0.10),
          top: h * ((send ? _kSendY : _kLvY)[t] - 0.30),
          height: h * 0.60,
          child: FittedBox(
            child: Text('${widget.lv}',
                style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    color: Colors.white,
                    shadows: const [
                      Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(1, 2)),
                      Shadow(color: Color(0x88000000), blurRadius: 1),
                    ])),
          ),
        ),
      ]),
    );
  }
}

/// Wealth / Charm level badge that is alive: a light runs across it, the icon turns like a coin,
/// higher levels get a stronger glow and a crown.
class _LevelPill extends StatefulWidget {
  final int lv;
  final bool charm;
  const _LevelPill({required this.lv, required this.charm});
  @override
  State<_LevelPill> createState() => _LevelPillState();
}

class _LevelPillState extends State<_LevelPill> with SingleTickerProviderStateMixin {
  late final AnimationController a = LightLoop(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();
  static const cols = [
    [Color(0xFF2EC4A6), Color(0xFF0E8C74)], [Color(0xFF29B6F6), Color(0xFF0D6FB8)], [Color(0xFFFF8A3D), Color(0xFFC4501A)],
    [Color(0xFFC04BE0), Color(0xFF7A1F9C)], [Color(0xFFE53950), Color(0xFF9C1428)], [Color(0xFF7B4DFF), Color(0xFF4320B8)],
    [Color(0xFFFFC93C), Color(0xFFC07A00)], [Color(0xFFEC407A), Color(0xFFA0124A)], [Color(0xFF26C6DA), Color(0xFF00838F)],
    [Color(0xFFB03FB0), Color(0xFF6A1B6A)], [Color(0xFFFF5722), Color(0xFFB71C1C)],
  ];
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lv = widget.lv;
    final ci = lv ~/ 10 > cols.length - 1 ? cols.length - 1 : lv ~/ 10;
    final c = cols[ci];
    final strong = lv >= 30;
    return AnimatedBuilder(
      animation: a,
      builder: (_, __) {
        final t = a.value;
        final turn = (t * 2) % 1; // icon turns twice per loop
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(colors: [c[0], c[1]]),
            border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1),
            boxShadow: [
              BoxShadow(
                  color: c[0].withValues(alpha: (0.2 + lv / 120 + (strong ? 0.3 * (0.5 - (t - 0.5).abs()) * 2 : 0)).clamp(0.0, 0.95)),
                  blurRadius: 4 + lv / 8),
              if (lv >= 60) BoxShadow(color: const Color(0xFFFFE08A).withValues(alpha: 0.5 * (0.5 - (t - 0.5).abs()) * 2), blurRadius: 14),
            ],
          ),
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(-2.5 + t * 5, 0),
              end: Alignment(-1.5 + t * 5, 0),
              // the higher the level, the brighter the shine
              colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: (0.15 + lv / 70).clamp(0.15, 0.95)), Colors.white.withValues(alpha: 0)],
            ).createShader(r),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()..rotateY(turn * 6.2832),
                child: Icon(
                    lv >= 50 ? Icons.workspace_premium_rounded : (widget.charm ? Icons.favorite_rounded : Icons.star_rounded),
                    size: 14,
                    color: Colors.white),
              ),
              const SizedBox(width: 3),
              Text('$lv',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: Colors.white,
                      shadows: [Shadow(color: Colors.black38, blurRadius: 2)])),
            ]),
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------------ Me tab
class MeTab extends StatefulWidget {
  const MeTab({super.key});
  @override
  State<MeTab> createState() => _MeTabState();
}

class _MeTabState extends State<MeTab> {
  Future<void> go(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // Yumi style (dark teal, gold edges): header, SVIP banner, 4 shortcuts, clean list
    final items = <List<Object>>[
      // owner 25 Dec 9:05 pm: the whole list stays as it was before - do not take anything out of it
      [Icons.diamond_outlined, 'Level', const LevelsPage()],
      if (Me.isOwner) [Icons.admin_panel_settings_rounded, 'Owner Panel (coins, powers, VIP)', const OwnerHubPage()],
      if (Me.isOwner) [Icons.campaign_rounded, 'Announce to whole app', const _AnnouncePage()],
      if (Me.isOwner) [Icons.sell_rounded, 'My tags (add tags, hide levels)', const OwnerTagsPage()],
      if (Me.isOwner && !kVibe) [Icons.groups_rounded, 'All staff (posts, teams, salary)', const TeamsPage()],
      if (!Me.isOwner) [Icons.receipt_long_rounded, 'My receipts (coins, gifts, everything)', const ReceiptsPage()], // owner: on top of Messages
      [Icons.forum_outlined, 'Messages', const InboxPage()],
      [Icons.edit_outlined, 'Edit profile (name, about me)', const EditProfilePage()],
      [Icons.shopping_bag_outlined, 'Bag', const BagPage()],
      [Icons.filter_frames_outlined, 'My frame (wear / remove)', const MyFramePage()],
      // centers open by themselves with the post (owner 25 Dec)
      if (myRoles().contains('Host') || myRoles().contains('Super Host')) [Icons.mic_rounded, 'Host center (my target)', const SalaryPanelPage()],
      // owner 2 Jan: everything that comes with a post is on one page, Settings > Powers, and nowhere else
      if (kVibe) for (final c in Center2.of(myRoles())) [c.$1, c.$2, c.$3],
      if (!Me.isOwner && !myRoles().any(kChain.containsKey)) [Icons.support_agent_rounded, 'Host, Agency, BD: apply', const _BdCenterPage()],
      if (kVibe && !Me.isOwner && myRoles().any(kChain.containsKey)) [Icons.groups_rounded, 'My team', const MyTeamPage()],
      if (kVibe ? can('resell') : Me.isOwner) [Icons.point_of_sale_rounded, 'Coin Seller', const ResellerPage()],
      [Icons.account_balance_rounded, 'Salary account (your salary is paid here)', const _PayoutPage()],
      [Icons.person_add_alt_1_outlined, 'Invite friends', const _InvitePage()],
      [Icons.image_outlined, 'Upload room theme', const ThemesPage()],
      [Icons.military_tech_outlined, 'Medal gallery', const LevelsPage()],
      [Icons.checkroom_outlined, 'My dress', const BagPage()],
      [Icons.home_outlined, 'Family', const FamilyPage()],
      [Icons.favorite_border_rounded, 'CP', const CpPage()],
      [Icons.directions_car_filled_rounded, 'My entries (use / turn off)', const EntriesPage()],
      if (!kVibe) [Icons.savings_rounded, 'Salary & target (what is done, what is left)', const SalaryPanelPage()],
      [Icons.timer_rounded, 'My mic time (today, days, target)', const MicTimePage()],
      if (kVibe) [Icons.payments_rounded, 'Send salary (to owner / coin seller)', const SendSalaryPage()], // Second: the app counts it (owner 25 Dec)
      [Icons.redeem_rounded, 'Rewards (buying, room, winners)', const RewardsPage()],
      [Icons.task_alt_rounded, 'Tasks & Daily rewards', const DailyPage()],
      [Icons.leaderboard_outlined, 'Leaderboard', const LeaderboardPage()],
      [Icons.verified_user_outlined, 'Official (complaints, direct chat)', const OfficialPage()], // Second: on top of Messages
      [Icons.chat_bubble_outline_rounded, 'Feedback & Help', const _HelpPage()],
      [Icons.settings_outlined, 'Settings', const SettingsPage()], // stays here too, next to the wheel on top (owner 25 Dec)
    ];
    final wl = levelOf(Me.wealth), cl = levelOf(Me.charm);
    const teal = kVibe ? Color(0xFFFFB38A) : Color(0xFF8FC8FF); // Mehfil: rose-gold
    // Wallet / Badges / Store / VIP: each its own small premium badge-card (like the SVIP / VIP cards above),
    // not plain settings icons
    Widget shortcut(IconData ic, String t, Widget page) {
      final cols = switch (t) {
        'Wallet' => kVibe ? const [Color(0xFF8C5A12), Color(0xFF3A1E06)] : const [Color(0xFFC98A1E), Color(0xFF5A3406)],
        'Badges' => kVibe ? const [Color(0xFF19527A), Color(0xFF081E2E)] : const [Color(0xFF7B3CFF), Color(0xFF2A0F66)],
        'Store' => kVibe ? const [Color(0xFF369C80), Color(0xFF0D3A2D)] : const [Color(0xFF1FA3B8), Color(0xFF0A3A4A)],
        _ => kVibe ? const [Color(0xFF0D6E52), Color(0xFF0A1924)] : const [Color(0xFF5B2A9E), Color(0xFF1E0F4A)],
      };
      final edge = kVibe ? const Color(0xFFF3D9A4) : const Color(0xFFFFD45E);
      return Expanded(
        child: GestureDetector(
          onTap: () => go(page),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kVibe ? 20 : 16),
              // light, soft theme (he wants it subtle like the page): see-through colour, thin gold edge
              gradient: LinearGradient(
                  colors: NewYear.on ? [Color.lerp(cols.first, Colors.white, .12)!, Color.lerp(cols.first, cols.last, .55)!] : [cols.first.withValues(alpha: 0.38), cols.last.withValues(alpha: 0.30)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              border: Border.all(color: NewYear.on ? edge : edge.withValues(alpha: 0.45), width: NewYear.on ? 1.5 : 1),
              boxShadow: [BoxShadow(color: cols.first.withValues(alpha: 0.18), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: Column(children: [
              // real 3D pictures (gold dragon coin, gem medal, treasure chest, crown), not flat icons
              SizedBox(
                height: 40,
                child: t == 'Wallet'
                    ? ZipAnim('assets/coin_anim.zip', size: 40, fps: 12)
                    : Image.asset(
                        switch (t) {
                          'Badges' => kVibe ? 'assets/badge_crown.png' : 'assets/badge_diamond.png',
                          'Store' => 'assets/rw_chest.png',
                          _ => kVibe ? 'assets/svga_ruby_crown_gift_icon.png' : 'assets/gift_crown.png',
                        },
                        height: 40,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, __, ___) => Icon(ic, size: 30, color: edge)),
              ),
              const SizedBox(height: 6),
              Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: edge)),
            ]),
          ),
        ),
      );
    }
    final list = _meList(items, shortcut, wl, cl, teal);
    if (NewYear.on) return NyPage(child: SafeArea(bottom: false, child: Column(children: [const NyGap(), Expanded(child: list)])));
    // clean: a soft blue-gold silk picture behind, darkened so the text stays easy to read
    return Container(
      decoration: BoxDecoration(
        image: DecorationImage(image: const AssetImage('assets/bg_couple_blue.jpg'), fit: BoxFit.cover, colorFilter: launchHueFilter()),
      ),
      child: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: kVibe
                ? [const Color(0xFF0C4A38).withValues(alpha: 0.90), const Color(0xFF0A1924).withValues(alpha: 0.93), const Color(0xFF060D0B).withValues(alpha: 0.97)] // Mehfil: royal wine + black
                : [ // a light multi-colour wash that changes every app open (kLaunchWash)
                    Color.lerp(const Color(0xFF0D1B33), kLaunchWash[0], 0.14)!.withValues(alpha: 0.62),
                    Color.lerp(const Color(0xFF13284A), kLaunchWash[1], 0.12)!.withValues(alpha: 0.80),
                    Color.lerp(const Color(0xFF0A1528), kLaunchWash[2], 0.10)!.withValues(alpha: 0.93)]),
      ),
      child: SafeArea(
        child: list,
      ),
      ),
    );
  }

  Widget _meList(List<List<Object>> items, Widget Function(IconData, String, Widget) shortcut, int wl, int cl, Color teal) =>
      ListView(padding: EdgeInsets.fromLTRB(14, 8, 14, MediaQuery.of(context).padding.bottom + 20), children: [
          // AYOME style: big background picture(s) on top (as many as he likes, they slide), the profile lower down
          Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 190,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(kVibe ? 26 : 20),
              child: Stack(fit: StackFit.expand, children: [
                Container(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            colors: kVibe ? const [Color(0xFF0D6E52), Color(0xFF0A1924)] : NewYear.on ? const [Color(0xFFB4C0D2), Color(0xFF55637C)] : const [Color(0xFF2A4C8F), Color(0xFF0D1B33)],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter))),
                if (myCovers().isNotEmpty) CoverSlider(myCovers()),
                // soft fade into the page so the name stays easy to read
                const DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x22000000), Color(0x00000000), Color(0xAA000000)]))),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: IconButton(
                    tooltip: 'Background pictures',
                    onPressed: () => picOptions(context, cover: true, done: () {
                      if (mounted) setState(() {});
                    }),
                    icon: const Icon(Icons.add_photo_alternate_rounded, color: Colors.white),
                  ),
                ),
              ]),
            ),
          ),
          Column(children: [
          Row(children: [
            const SizedBox(width: 10),
            const Text('Me', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.white, shadows: [Shadow(color: Colors.black54, blurRadius: 6)])),
            const Spacer(),
            IconButton(onPressed: () => go(const SettingsPage()), icon: const Icon(Icons.settings_outlined, color: Colors.white)),
          ]),
          SizedBox(height: kVibe ? 60 : 160), // Second: picture, name and ID sit BELOW the background picture, not on it
          // header: framed picture, shiny name, special ID, counts
          // Second: picture left, name on the right.  Mehfil: picture in the middle, name and ID under it
          Builder(builder: (_) {
            final avatar = GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: myPublic()))),
              child: Stack(clipBehavior: Clip.none, children: [
                // the big frame can be ~2.2x the picture: enough room around it so it never runs into the name / ID
                Padding(
                    padding: kVibe ? const EdgeInsets.all(22) : const EdgeInsets.symmetric(horizontal: 34, vertical: 26),
                    child: MyAvatar(size: kVibe ? 110 : 94)),
                Positioned(
                  right: kVibe ? 22 : 34,
                  bottom: kVibe ? 22 : 26,
                  child: GestureDetector(
                    onTap: () => picOptions(context, cover: false, done: () {
                      if (mounted) setState(() {});
                    }),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black87, border: Border.all(color: kGold, width: 1.2)),
                      child: const Icon(Icons.photo_camera_rounded, size: 14, color: kGold),
                    ),
                  ),
                ),
              ]),
            );
            final info = Column(crossAxisAlignment: kVibe ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
                SizedBox(height: kVibe ? 4 : 26),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: myPublic()))),
                  // owner: the same crisp HUNTER-style rainbow name as everywhere else (sharp edges, no blur)
                  child: Me.isOwner
                      ? ShinyName(Me.name, font: Me.nameFont, tier: 0, size: 22)
                      : ShaderMask(
                          shaderCallback: (r) => LinearGradient(colors: kVibe ? const [Color(0xFFF7D9A8), Color(0xFFA3E9D6), Color(0xFFFFE9C4)] : NewYear.on ? const [Color(0xFF0A6CC0), Color(0xFF7A2AD8), Color(0xFFC21543)] : const [Color(0xFF7FE3FF), Color(0xFFB79CFF), Color(0xFFFFE08A)]).createShader(r),
                          child: Text(Me.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.white, fontFamily: Me.nameFont.isEmpty ? 'serif' : Me.nameFont)),
                        ),
                ),
                // change my name: a pencil right under the name (also in Settings > Edit profile)
                // everyone (the owner too) gets the Edit profile button right under the name
                GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfilePage()))
                        .then((_) => setState(() {})),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7), // easy to hit
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.edit_rounded, size: 17, color: NewYear.on ? const Color(0xFFB4123C) : kGold),
                        const SizedBox(width: 5),
                        Text('Edit profile', style: TextStyle(fontSize: 15, color: NewYear.on ? const Color(0xFFB4123C) : kGold, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                const SizedBox(height: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: Me.shownId));
                    toast(context, 'ID copied');
                  },
                  onLongPress: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerPage())),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      // the shining colours of an ordinary ID are made for a dark ground
                      padding: NewYear.on && !Me.isOwner && Me.prettyId.isEmpty ? const EdgeInsets.symmetric(horizontal: 10, vertical: 3) : EdgeInsets.zero,
                      decoration: NewYear.on && !Me.isOwner && Me.prettyId.isEmpty ? BoxDecoration(borderRadius: BorderRadius.circular(14), color: NewYear.ink) : null,
                      child: SpecialIdPill(Me.shownId, special: Me.isOwner || Me.prettyId.isNotEmpty, level: Me.isOwner ? 99 : wl),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.copy_rounded, size: 16, color: NewYear.on ? NewYear.soft : Colors.white54),
                  ]),
                ),
                if (kVibe) ...[const SizedBox(height: 8), FollowCounts(id: Me.shownId)],
              ]);
            if (kVibe) return Column(children: [Center(child: avatar), info]);
            return Column(children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                avatar,
                // a clear gap: the big frame, the name and the ID never touch each other
                const SizedBox(width: 30),
                Expanded(child: info),
              ]),
              // Friends / Following / Followers / Visitors across the full width (they were squeezed together)
              FollowCounts(id: Me.shownId, color: NewYear.on ? NewYear.ink : Colors.white),
              // my CP, gifts received and honor - right on my profile (they open my full profile)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  for (final t in const [['Gifts', Icons.card_giftcard_rounded, Color(0xFFFFC93C)], ['Honor', Icons.military_tech_rounded, Color(0xFF7FD3FF)]])
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => FullProfilePage(data: myPublic()))),
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: NewYear.on ? Colors.white : Colors.white.withValues(alpha: 0.08),
                            border: Border.all(color: (t[2] as Color).withValues(alpha: 0.6)),
                          ),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(t[1] as IconData, color: t[2] as Color, size: 18),
                            const SizedBox(width: 6),
                            Text(t[0] as String, style: const TextStyle(fontWeight: FontWeight.w900)),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ),
            ]);
          }),
          ]),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 5, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            for (final r in myRoles()) roleTag(r),
            levelPill(wl),
            levelPill(cl, charm: true),
            if (Me.svipNow > 0) svipBadge(Me.svipNow),
            if (Me.vipNow > 0) vipBadge(Me.vipNow),
            // family badge right after VIP8 in the same badge line (like the room card), shiny name
            if (Me.family.isNotEmpty && !(Me.isOwner && Me.ownerHide.contains('fam'))) familyBadge(Me.family, height: 26, lv: myFamLevel()),
          ]),
          // my worn nameplate (with my name inside)
          Builder(builder: (_) {
            final np = wornNameplate(context, myPublic(), height: 46);
            return np == null ? const SizedBox.shrink() : Padding(padding: const EdgeInsets.only(top: 8), child: Center(child: np));
          }),
          const SizedBox(height: 12),
          // SVIP + VIP cards: Second side by side, Mehfil one above the other (each app its own look)
          if (kVibe) ...[
            _tierCard(true, false),
            const SizedBox(height: 10),
            _tierCard(false, false),
          ] else
            Row(children: [
              Expanded(child: _tierCard(true, true)),
              const SizedBox(width: 10),
              Expanded(child: _tierCard(false, true)),
            ]),
          const SizedBox(height: 12),
          // Wallet / Badges / Store / VIP
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            // Mehfil: same shortcuts in its own order
            child: Row(children: kVibe
                ? [
                    shortcut(Icons.workspace_premium_outlined, 'VIP', const VipPage()),
                    shortcut(Icons.shopping_basket_outlined, 'Store', const StorePage()),
                    shortcut(Icons.account_balance_wallet_outlined, 'Wallet', const WalletPage()),
                    shortcut(Icons.verified_outlined, 'Badges', const BadgesPage()),
                  ]
                : [
                    shortcut(Icons.account_balance_wallet_rounded, 'Wallet', const WalletPage()),
                    shortcut(Icons.verified_rounded, 'Badges', const BadgesPage()),
                    shortcut(Icons.storefront_rounded, 'Store', const StorePage()),
                    shortcut(Icons.diamond_rounded, 'Level', const LevelsPage()),
                  ]),
          ),
          // then my CP card(s) with Best Friend / Sister / Brother / Cousins / Relatives under it
          // my Love CP: one big card, then Best Friend / Sister / Brother / Cousin / Relative slots under it
          // (owner 21 Dec: like his screenshot of the old Me page)
          ValueListenableBuilder(valueListenable: CpPts.tick, builder: (_, __, ___) {
            final love = [for (final x in Me.cpl) if (x.love) x];
            if (love.isNotEmpty) CpPts.load();
            return Padding(
              padding: const EdgeInsets.only(top: 10),
              child: BigCpCard(
                myName: Me.name,
                myPic: Me.thumb,
                cp: love.isEmpty ? '' : '${love.first.name}|Couple',
                uid: love.isEmpty ? '' : love.first.uid,
                level: love.isEmpty ? 0 : CpPts.level(Cloud.user?.uid ?? '', love.first.uid, love.first.type, love.first.name),
                couple: CoupleHeart.on,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CpPage())).then((_) => setState(() {})),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              for (final t in const [['Best Friend', 'Best Friend'], ['Sister', 'Sister'], ['Brother', 'Brother'], ['Cousin', 'Cousins'], ['Relative', 'Relatives']])
                Expanded(child: Builder(builder: (_) {
                  final mine = [for (final x in Me.cpl) if (x.type == t[0]) x];
                  final partner = mine.isEmpty ? '' : mine.first.name;
                  Widget dot(Widget child) => Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE0B354), width: 1.2)),
                        child: ClipOval(child: child),
                      );
                  return GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CpPage())).then((_) => setState(() {})),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        gradient: const LinearGradient(colors: [Color(0xFF2A1450), Color(0xFF1A0C33)]),
                        border: Border.all(color: const Color(0x66E0B354)),
                      ),
                      child: Column(children: [
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          dot(partner.isEmpty ? const Icon(Icons.add_rounded, size: 18, color: Color(0xFFE0B354)) : Avatar(Me.name, pic: Me.thumb, size: 28, ring: false)),
                          const SizedBox(width: 2),
                          dot(partner.isEmpty ? const Icon(Icons.add_rounded, size: 18, color: Color(0xFFE0B354)) : FutureBuilder<String>(
                              future: _partnerPics[partner] ??= _loadPartnerPic(partner),
                              builder: (_, s) => Avatar(partner, size: 28, ring: false, pic: s.data ?? ''))),
                        ]),
                        const SizedBox(height: 4),
                        FittedBox(child: Text(mine.length > 1 ? '${t[1]} ${mine.length}' : t[1], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white))),
                      ]),
                    ),
                  );
                })),
            ]),
          ),
          const SizedBox(height: 8),
          for (final it in items)
            InkWell(
              onTap: () => go(it[2] as Widget),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 15),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: NewYear.on ? const Color(0x3328304A) : const Color(0x22FFFFFF)))),
                child: Row(children: [
                  Icon(it[0] as IconData, color: NewYear.on ? NyTint.at(items.indexOf(it)).edge : teal, size: 28),
                  const SizedBox(width: 18),
                  Expanded(child: Text(it[1] as String, style: TextStyle(fontSize: 18, color: NewYear.on ? NewYear.ink : Colors.white))),
                  if (it[1] == 'Level') ...[levelPill(wl), const SizedBox(width: 4), levelPill(cl, charm: true)],
                  Icon(Icons.chevron_right_rounded, color: NewYear.on ? NewYear.soft : Colors.white54),
                ]),
              ),
            ),
        ]);

  /// CP partners' pictures for the small slots (read once each, not on every redraw)
  static final Map<String, Future<String>> _partnerPics = {};
  static Future<String> _loadPartnerPic(String name) async {
    try {
      final q = await Cloud.db.collection('pub').where('name', isEqualTo: name).limit(1).get();
      return q.docs.isEmpty ? '' : (q.docs.first.data()['pic'] ?? '').toString();
    } catch (_) {
      return '';
    }
  }

  /// SVIP or VIP card on the Me page: your own moving badge (or a locked one), tap to open its page
  Widget _tierCard(bool svip, bool small) {
    final lv = svip ? Me.svipNow : Me.vipNow;
    final name = svip ? 'SVIP' : 'VIP';
    final cols = svip
        ? (kVibe ? const [Color(0xFF0C4A38), Color(0xFF1D7A60), Color(0xFF09241C)] : const [Color(0xFF182F55), Color(0xFF23407A), Color(0xFF111F3D)])
        : (kVibe ? const [Color(0xFF2E1A0C), Color(0xFF5A3A18), Color(0xFF1C1006)] : const [Color(0xFF2A1450), Color(0xFF4A2490), Color(0xFF1A0C33)]);
    final edge = kVibe ? const Color(0xFFE9C58E) : const Color(0xFFE0B354);
    final badge = lv > 0
        ? (svip
            ? SizedBox(key: ValueKey('mesv$lv'), width: small ? 84 : 130, height: small ? 64 : 100, child: SvgaView('badge_svip$lv', placeholder: pic('assets/frame_svip$lv.png', small ? 60 : 90)))
            : ZipAnim('assets/badge_vipanim$lv.zip', key: ValueKey('mev$lv'), size: small ? 70 : 100, fps: 14))
        : SizedBox(
            width: small ? 70 : 100,
            height: small ? 60 : 90,
            child: Stack(alignment: Alignment.center, children: [
              Opacity(opacity: 0.3, child: svip ? pic('assets/frame_svip1.png', small ? 56 : 84) : ZipAnim('assets/badge_vipanim1.zip', size: small ? 60 : 84)),
              Icon(Icons.lock_rounded, color: edge, size: small ? 22 : 30),
            ]));
    final title = ShaderMask(
      shaderCallback: (r) => LinearGradient(colors: kVibe ? const [Color(0xFFFFF1D6), Color(0xFFA3E9D6)] : const [Color(0xFFFFF1B8), Color(0xFFFFC93C), Color(0xFFC07A00)]).createShader(r),
      child: Text(lv > 0 ? '$name$lv' : name,
          style: TextStyle(fontSize: small ? 24 : 34, fontWeight: FontWeight.w900, color: Colors.white, fontFamily: 'serif')),
    );
    final sub = Text(lv > 0 ? '$name$lv active' : 'Not $name yet',
        style: TextStyle(color: Colors.white70, fontStyle: FontStyle.italic, fontSize: small ? 11 : 13));
    final enter = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: edge)),
      child: Text('Enter >', style: TextStyle(color: kVibe ? const Color(0xFFFFE9C4) : const Color(0xFFFFE08A), fontWeight: FontWeight.w700, fontSize: small ? 12 : 14)),
    );
    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => svip ? const SvipPage() : const VipPage())),
      child: Container(
        height: small ? 150 : 120,
        padding: EdgeInsets.fromLTRB(small ? 12 : 16, 10, 6, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kVibe ? 16 : 22),
          border: Border.all(color: edge, width: 1.4),
          gradient: LinearGradient(colors: cols),
          boxShadow: [BoxShadow(color: edge.withValues(alpha: 0.3), blurRadius: 12)],
        ),
        child: small
            // Second: tall card, badge on top, name and Enter under it
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Center(child: badge)),
                title,
                Row(children: [Expanded(child: sub), enter]),
              ])
            // Mehfil: wide card, name left, badge right
            : Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [title, sub, enter]),
                ),
                badge,
              ]),
      ),
    );
  }

  Widget _bigCard(String title, String sub, String img, List<Color> cols, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          height: 92,
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(colors: cols, begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: [BoxShadow(color: cols.first.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                ShaderMask(
                  shaderCallback: (r) => const LinearGradient(colors: [Color(0xFFFFF1B8), Color(0xFFFFC93C)]).createShader(r),
                  child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, fontStyle: FontStyle.italic, color: Colors.white)),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(14)),
                  child: Text('$sub >', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFFFE08A))),
                ),
              ]),
            ),
            Image.asset(img, width: 70, height: 70, errorBuilder: (_, __, ___) => const SizedBox(width: 70)),
          ]),
        ),
      );

  Widget _wallet(String img, String t, String v, Color c, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(colors: [c, c.withValues(alpha: 0.55)])),
        child: Row(children: [
          pic(img, 34),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: const TextStyle(fontSize: 12)),
            Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          ]),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ helpers
class TabsBar extends StatelessWidget {
  final List<String> tabs;
  final int sel;
  final ValueChanged<int> onTap;
  const TabsBar(this.tabs, this.sel, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => GestureDetector(
          onTap: () => onTap(i),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: sel == i ? const LinearGradient(colors: [(kVibe ? const Color(0xFFA3E9D6) : const Color(0xFF6FA8FF)), kTeal]) : null,
              color: sel == i ? null : kCard2,
            ),
            child: Text(tabs[i],
                style: TextStyle(fontWeight: FontWeight.w800, color: sel == i ? Colors.black : kSub)),
          ),
        ),
      ),
    );
  }
}

Scaffold page(String title, Widget body, {List<Widget>? actions}) => Scaffold(
      appBar: AppBar(
          backgroundColor: kBg,
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
          centerTitle: true,
          actions: actions),
      body: body,
    );

// ------------------------------------------------------------------ wallet
class WalletPage extends StatefulWidget {
  final bool diamond;
  const WalletPage({super.key, this.diamond = false});
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  late int tab = widget.diamond ? 1 : 0;

  // opening the Wallet asks the server at once for gold that was just sent, then shows the new balance
  @override
  void initState() {
    super.initState();
    Guard.check().then((_) {
      if (mounted) setState(() {});
    });
    PlayBill.note.addListener(_payNote);
    PlayBill.products.addListener(_payRefresh);
    if (kPlayBuild && PlayBill.products.value.isEmpty) PlayBill.load();
  }

  @override
  void dispose() {
    PlayBill.note.removeListener(_payNote);
    PlayBill.products.removeListener(_payRefresh);
    super.dispose();
  }

  void _payRefresh() {
    if (mounted) setState(() {});
  }

  void _payNote() {
    if (!mounted || PlayBill.note.value.isEmpty) return;
    setState(() {});
    toast(context, PlayBill.note.value);
  }

  bool _paying = false;
  Future<void> _payGoogle(int gold) async {
    if (_paying) return;
    _paying = true;
    final why = await PlayBill.buy(gold);
    _paying = false;
    if (why.isNotEmpty && mounted) toast(context, why);
  }

  void buy(int gold) {
    // Play Store build: everyone pays with Google Play (Google's rule), never WhatsApp
    if (kPlayBuild && !Me.isOwner) {
      _payGoogle(gold);
      return;
    }
    // no free gold: only the owner can add gold here. Real users recharge through the owner / an official agent.
    if (!Me.isOwner) {
      showDialog(
          context: context,
          builder: (c) => AlertDialog(
                backgroundColor: kCard,
                title: const Text('Recharge'),
                content: const Text('Buy gold from the official team on WhatsApp (app owner ID 143 or an official reseller).'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
                  FilledButton(
                      onPressed: () async {
                        Navigator.pop(c);
                        final ok = await launchUrl(Uri.parse('https://wa.me/12269712554'), mode: LaunchMode.externalApplication)
                            .catchError((_) => false);
                        if (!ok) await Clipboard.setData(const ClipboardData(text: '+1 226 971 2554'));
                      },
                      child: const Text('WhatsApp')),
                ],
              ));
      return;
    }
    var extra = 0;
    if (!Me.firstBonusUsed) {
      extra = gold ~/ 5;
      Me.firstBonusUsed = true;
    }
    setState(() {
      Me.gold += gold + extra;
      Me.recharged += gold;
    });
    Me.save();
    Ledger.log('Coins', 'Bought $gold coins${extra > 0 ? ' + $extra bonus' : ''}', coins: gold + extra);
    toast(context, '+${fmt(gold + extra)} gold${extra > 0 ? ' (bonus +${fmt(extra)})' : ''}');
  }

  /// owner 21 Dec: diamonds give back only a part as gold (30%), else two people can send the same coins round for ever.
  /// config 'exchPct' on the server can change it without a new build.
  int get exchPct => ((AppCfg.c['exchPct'] as num?) ?? 30).toInt().clamp(1, 100);
  int exchGold(int n) => n * exchPct ~/ 100;

  /// owner 24 Dec: the page shows only what can really be exchanged (30% of the diamonds), never the full number,
  /// so what people see is what they get. [g] = gold wanted; the diamonds behind it are taken away.
  int get exchLeft => exchGold(Me.diamonds);
  bool _exBusy = false;
  Future<void> exchange(int g) async {
    if (_exBusy) return;
    _exBusy = true;
    try {
      await _exchange(g);
    } finally {
      _exBusy = false;
    }
  }

  Future<void> _exchange(int g) async {
    final need = (g * 100 + exchPct - 1) ~/ exchPct;
    if (g <= 0 || Me.diamonds < need) {
      toast(context, 'You can exchange up to ${fmt(exchLeft)}');
      return;
    }
    if (!kVibe && !Me.isOwner && (myRoles().contains('Host') || myRoles().contains('Super Host'))) {
      // the diamonds a salary is counted from are paid with the salary: they cannot also become coins
      final held = await SalaryCut.held();
      if (!mounted) return;
      if (held < 0) return toast(context, 'No answer from the server - try again');
      if (Me.diamonds - held < need) {
        return toast(context, '${fmt(held)} diamonds count for your salary - you can exchange ${fmt(exchGold(Me.diamonds > held ? Me.diamonds - held : 0))} now');
      }
    }
    setState(() {
      Me.diaUsed += need;
      Me.gold += g;
    });
    Me.save();
    Ledger.log('Diamonds', '$need diamonds changed into $g coins', coins: g);
    toast(context, '+${fmt(g)} gold');
  }

  // premium wallet card: Second = black + molten gold, Mehfil = royal wine + champagne (own look)
  Widget head(String label, String value, String img, List<Color> cols) {
    final gold = img.contains("coin");
    final bg = !gold
        ? cols
        : kVibe
            ? const [Color(0xFF052A1F), Color(0xFF0D6E52), Color(0xFF42B091)]
            : const [Color(0xFF0E0A04), Color(0xFF3A2408), Color(0xFFC98A1E)];
    final edge = kVibe ? const Color(0xFFF3D9A4) : const Color(0xFFFFD45E);
    final shine = kVibe
        ? const [Color(0xFFFFF3DC), Color(0xFFF3D9A4), Color(0xFF9CE6D1)]
        : const [Color(0xFFFFF6C8), Color(0xFFFFD45E), Color(0xFFC98A1E)];
    return Container(
      height: 150,
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kVibe ? 30 : 22),
        gradient: LinearGradient(colors: bg, begin: Alignment.topLeft, end: Alignment.bottomRight),
        border: Border.all(color: edge.withOpacity(0.85), width: 1.6),
        boxShadow: [BoxShadow(color: edge.withOpacity(0.35), blurRadius: 18, spreadRadius: 1)],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(label.toUpperCase(),
                style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w800, color: edge.withOpacity(0.9))),
            const SizedBox(height: 6),
            ShaderMask(
              shaderCallback: (r) => LinearGradient(colors: shine, begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(r),
              child: Text(value,
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white,
                      shadows: [Shadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2))])),
            ),
          ]),
        ),
        gold ? ZipAnim("assets/coin_anim.zip", size: 118, fps: 12) : pic(img, 100), // the dragon gold coin turns and shines
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return page(
        'Wallet',
        ListView(children: [
          const SizedBox(height: 8),
          TabsBar(const ['Gold', 'Diamond'], tab, (i) => setState(() => tab = i)),
          if (tab == 0) ...[
            ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => head('Gold balance', fmt(Me.goldNow), 'assets/coin_big.png',
                const [Color(0xFFF2A93B), Color(0xFFB8721E)])),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(colors: kVibe
                      ? const [Color(0xFF093A2C), Color(0xFF115E48)]
                      : const [Color(0xFF2A1A06), Color(0xFF4A2E0C)]),
                  border: Border.all(color: kGold, width: 1.2),
                  boxShadow: [BoxShadow(color: kGold.withOpacity(0.25), blurRadius: 10)]),
              child: Row(children: [
                pic('assets/rw_chest.png', 46),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                      Me.firstBonusUsed ? 'Recharge Bonus used - thank you!' : 'Recharge Bonus: first recharge +20% gold',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: kGold)),
                ),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 14, 14, 6),
              child: Text(kPlayBuild ? 'Buy with Google Play. The gold comes to your ID right after the payment.' : kVibe ? 'Buy coins - US \$1 = 14,000 coins. Pay the owner or an official agent; they add the coins to your ID.' : 'Buy gold - US \$1 = 1,400 gold. Pay the owner or an official agent; they add the gold to your ID.', style: TextStyle(color: kSub)),
            ),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.1,
              children: [
                for (final p in kPacks)
                  InkWell(
                    onTap: () => buy(p[0]),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          pic('assets/coin.png', 22),
                          Text(' ${fmt(p[0])}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
                        ]),
                        const SizedBox(height: 4),
                        Text(kPlayBuild ? (PlayBill.products.value[PlayBill.idOf(p[0])]?.price ?? 'US \$${p[1]}') : 'US \$${p[1]}', style: const TextStyle(color: kSub, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
              ],
            ),
            // official coin sellers the owner adds in SHUT UP Control (name, ID, WhatsApp / JazzCash number)
            // (not in the Play Store build: there Google allows only its own payment)
            if (!kPlayBuild) Builder(builder: (_) {
              final list = ((AppCfg.c['sellers'] as List?) ?? const []).whereType<Map>().toList();
              if (list.isEmpty) {
                return ListTile(
                  leading: const Icon(Icons.storefront_rounded, color: kTeal),
                  title: const Text('Agency / coin seller top-up'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => toast(context, 'Buy from an official coin seller - the owner adds gold to your ID'),
                );
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                  child: Text('Official coin sellers', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: kGold)),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text('Pay one of them (JazzCash / Easypaisa / bank) and send your ID - they add the gold.',
                      style: TextStyle(color: kSub, fontSize: 12)),
                ),
                for (final x in list)
                  Container(
                    margin: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                    padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                    decoration: BoxDecoration(
                      color: kCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: kGold.withValues(alpha: 0.45)),
                    ),
                    child: Row(children: [
                      const Icon(Icons.verified_rounded, color: kGold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text((x['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                          Text('ID ${x['id'] ?? ''}${(x['note'] ?? '').toString().isEmpty ? '' : '  ·  ${x['note']}'}',
                              style: const TextStyle(color: kSub, fontSize: 12)),
                          if ((x['phone'] ?? '').toString().isNotEmpty)
                            Text((x['phone'] ?? '').toString(), style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
                        ]),
                      ),
                      if ((x['phone'] ?? '').toString().isNotEmpty) ...[
                        IconButton(
                          tooltip: 'Copy number',
                          icon: const Icon(Icons.copy_rounded, color: kSub),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: (x['phone'] ?? '').toString()));
                            toast(context, 'Number copied');
                          },
                        ),
                        IconButton(
                          tooltip: 'WhatsApp',
                          icon: const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
                          onPressed: () {
                            var d = (x['phone'] ?? '').toString().replaceAll(RegExp(r'[^0-9]'), '');
                            if (d.startsWith('0')) d = '92${d.substring(1)}'; // Pakistan number written as 03xx
                            launchUrl(Uri.parse('https://wa.me/$d?text=${Uri.encodeComponent('Coins chahiye - meri ID ${Me.shownId}')}'),
                                mode: LaunchMode.externalApplication);
                          },
                        ),
                      ],
                    ]),
                  ),
              ]);
            }),
          ] else ...[
            head('Can be exchanged', fmt(exchLeft), 'assets/dia_big.png',
                const [Color(0xFF6FA8FF), Color(0xFF2F5FD0)]),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text('This is your share of the gifts people sent you. All of it can be changed into gold, 1 = 1 gold:',
                  style: const TextStyle(color: kSub)),
            ),
            for (final n in [for (final k in const [50, 100, 500, 1000, 10000, 50000]) if (k != exchLeft) k, if (exchLeft > 0) exchLeft])
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16)),
                child: Row(children: [
                  pic('assets/dia.png', 34),
                  const SizedBox(width: 8),
                  Expanded(child: Text(n == exchLeft ? 'All (${fmt(n)})' : fmt(n), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: exchLeft >= n ? const Color(0xFF3D7BFF) : kCard2),
                    onPressed: () => exchange(n),
                    child: Text('${fmt(n)} gold'),
                  ),
                ]),
              ),
          ],
          const SizedBox(height: 30),
        ]));
  }
}

// ------------------------------------------------------------------ store
class StorePage extends StatefulWidget {
  const StorePage({super.key});
  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  int tab = 0;
  final idCtl = TextEditingController();
  String idMsg = '';
  String idFor = ''; // the ID that was looked up
  int idPrice = 0;

  void rent(Item it, String slot) {
    showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (c) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          slot == 'badge'
              ? SizedBox(height: 120, width: 240, child: badgeArt(it.pic, size: 120))
              : it.pic.startsWith('frame_pulse_')
                  ? HoleFrame(frame: it.pic, size: 190, child: (d) => Avatar(Me.name, pic: Me.thumb, size: d, ring: false))
              : slot == 'frame'
                  ? FlowFrame(pic: 'assets/${it.pic}.png', size: 120)
                  : slot == 'wave'
                      ? WaveRing(on: true, size: 80, wave: it.key, child: Avatar(Me.name, pic: Me.thumb, size: 80))
                      : slot == 'ncolor'
                          ? Padding(padding: const EdgeInsets.all(20), child: NameColorPreview(it.key, Me.name.isEmpty ? 'Your Name' : Me.name, size: 28))
                          : it.pic.startsWith('code_')
                              ? codeEntryIcon(it.pic.substring(5), size: 120)
                              : pic('assets/${it.pic}.png', 120),
          Text(it.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          Text('${fmt(it.perDay)} gold a day', style: const TextStyle(color: kGold)),
          const SizedBox(height: 12),
          Row(children: [
            for (final d in const [7, 15, 30])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: kTeal, padding: const EdgeInsets.all(10)),
                    onPressed: () {
                      Navigator.pop(c);
                      final cost = it.perDay * d;
                      if (!Me.spend(cost, what: '${it.name} for $d days (Store)')) {
                        toast(context, 'Not enough gold - open Wallet');
                        return;
                      }
                      final now = nowSec();
                      final cur = Me.bag[it.key] ?? 0;
                      Me.bag[it.key] = (cur > now ? cur : now) + d * kDay;
                      equip(it.key, slot);
                      Me.save();
                      setState(() {});
                      toast(context, '${it.name} for $d days - wearing it now');
                    },
                    child: Text('$d days\n${fmt(it.perDay * d)}',
                        textAlign: TextAlign.center, style: const TextStyle(color: Colors.black)),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  Widget _storePic(Item it, String slot) => slot == 'ncolor'
      ? Center(child: NameColorPreview(it.key, Me.name.isEmpty ? it.name : Me.name, size: 15))
      : slot == 'wave'
      ? Center(child: WaveRing(on: true, size: 52, wave: it.key, child: Avatar(Me.name, pic: Me.thumb, size: 52)))
      : it.pic.startsWith('frame_pulse_')
          ? Center(child: ShelfFrame(it.pic, size: 90))
      : slot == 'frame'
          ? Center(child: FlowFrame(pic: 'assets/${it.pic}.png', size: 90))
          : slot == 'plate'
              ? Center(child: namePlate(it.pic, Me.name, height: 34))
              : slot == 'badge'
                  ? Center(child: badgeArt(it.pic))
                  : it.pic.startsWith('code_')
                      ? Center(child: codeEntryIcon(it.pic.substring(5), size: 90))
                      : Center(child: pic('assets/${it.pic}.png', 90));

  // long shelves (100+ new items) show 30 at a time so the page stays smooth
  final Map<String, int> _shown = {};
  Widget grid(List<Item> all, String slot, {String? shelf}) {
    final n = _shown[shelf ?? slot] ?? 30;
    final items = all.length > n ? all.sublist(0, n) : all;
    return Column(children: [
      _grid(items, slot),
      if (all.length > n)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextButton.icon(
            onPressed: () => setState(() => _shown[shelf ?? slot] = n + 30),
            icon: const Icon(Icons.expand_more_rounded, color: kGold),
            label: Text('Show more (${all.length - n} more)', style: const TextStyle(color: kGold, fontWeight: FontWeight.w800)),
          ),
        ),
    ]);
  }

  Widget _grid(List<Item> items, String slot) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.72,
        children: [
          // Mehfil's store shows its items in its own order and colours (never the same shelf as Second)
          for (final it in (kVibe ? items.reversed : items))
            InkWell(
              // already mine: one tap = Use / take off (no buying again); not mine: rent sheet
              onTap: () {
                if (!Me.owned(it.key)) return rent(it, slot);
                final on = wearing(it.key, slot);
                equip(on ? '' : it.key, slot);
                Me.save();
                setState(() {});
                toast(context, on ? '${it.name} taken off' : 'Now using ${it.name}');
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kVibe ? 10 : 16),
                  gradient: LinearGradient(
                      colors: kVibe ? const [Color(0xFF103A2D), Color(0xFF060F16)] : const [Color(0xFF2A2236), Color(0xFF16131D)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter),
                  border: Border.all(color: Me.owned(it.key) ? kTeal : Colors.white10),
                ),
                child: Stack(fit: StackFit.expand, children: [
                  Column(children: [
                  Expanded(
                    child: slot == 'ride' || slot == 'car' ? vibeTurn(_storePic(it, slot)) : _storePic(it, slot), // frames turn by themselves (FlowFrame)
                  ),
                  if (false)
                  Expanded(
                    child: slot == 'wave'
                        ? Center(child: WaveRing(on: true, size: 52, wave: it.key, child: Avatar(Me.name, pic: Me.thumb, size: 52)))
                        : slot == 'frame'
                            ? Center(child: FlowFrame(pic: 'assets/${it.pic}.png', size: 90))
                            : slot == 'plate'
                                ? Center(child: namePlate(it.pic, Me.name, height: 34))
                            : slot == 'badge'
                                ? Center(child: SvgaView(it.pic, placeholder: const Icon(Icons.military_tech_rounded, color: kGold, size: 40)))
                                : Center(child: pic('assets/${it.pic}.png', 90)),
                  ),
                  Text(it.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  if (Me.owned(it.key))
                    // mine: a Use / In use button instead of days
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: wearing(it.key, slot) ? kTeal : Colors.transparent,
                        border: Border.all(color: kTeal, width: 1.4),
                      ),
                      child: Text(wearing(it.key, slot) ? 'In use' : 'Use',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: wearing(it.key, slot) ? Colors.black : kTeal)),
                    )
                  else
                    Text('${fmt(it.perDay)}/day',
                        style: const TextStyle(fontSize: 12, color: Color(0xFFFFA62B), fontWeight: FontWeight.w800)),
                  ]),
                  // play button: see the item's animation before buying
                  Positioned(
                    top: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: () => previewItem(context, it, slot),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(colors: [Color(0xFFFFD86B), Color(0xFFE08A00)]),
                          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6)],
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.black, size: 22),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
        ],
      );

  // chat bubble skins: free ones, gold ones, and VIP / SVIP ones (richer with the level); tap = use
  Widget bubbles() {
    Widget section(String t, List<BubbleSkin> l) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 6), child: Text(t, style: const TextStyle(color: kGold, fontWeight: FontWeight.w900))),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.45,
            children: [for (final b in l) _bubbleCard(b)],
          ),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      section('New', kBubbleSkins.where((b) => b.id.startsWith('n_')).toList()),
      section('100 bubbles', kBubbleSkins.where((b) => b.id.startsWith('m_')).toList()),
      section('Unique', kBubbleSkins.where((b) => b.fx.isNotEmpty && !b.id.startsWith('m_') && !b.id.startsWith('n_')).toList()),
      section('Free', kBubbleSkins.where((b) => b.price == 0 && b.vip == 0 && b.svip == 0).toList()),
      section('Gold', kBubbleSkins.where((b) => b.price > 0 && b.fx.isEmpty && !b.id.startsWith('m_')).toList()),
      section('VIP', kBubbleSkins.where((b) => b.vip > 0).toList()),
      section('SVIP', kBubbleSkins.where((b) => b.svip > 0 && b.fx.isEmpty).toList()),
      Padding(
        padding: const EdgeInsets.all(14),
        child: OutlinedButton(
          onPressed: () {
            Me.bubble = '';
            Me.save();
            setState(() {});
            toast(context, 'Back to your normal (VIP) bubble');
          },
          child: const Text('Use normal bubble'),
        ),
      ),
    ]);
  }

  Widget _bubbleCard(BubbleSkin b) {
    final own = b.price == 0 || Me.owned('bub_${b.id}');
    final locked = !Me.isOwner && ((b.vip > 0 && Me.vipNow < b.vip && Me.svipNow == 0) || (b.svip > 0 && Me.svipNow < b.svip));
    final inUse = Me.bubble == b.id;
    final price = b.price * kCoinX;
    return GestureDetector(
      onTap: () {
        if (locked) {
          toast(context, b.svip > 0 ? 'Needs SVIP${b.svip}' : 'Needs VIP${b.vip}');
          return;
        }
        if (!own && b.vip == 0 && b.svip == 0) {
          if (!Me.spend(price, what: 'Chat bubble ${b.id} (Store)')) {
            toast(context, 'Not enough gold - open Wallet');
            return;
          }
          Me.bag['bub_${b.id}'] = nowSec() + 3650 * kDay; // bought bubbles are yours for good
        }
        Me.bubble = b.id;
        Me.save();
        setState(() {});
        toast(context, '${b.name} bubble in use');
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: inUse ? kGold : Colors.white12, width: inUse ? 1.6 : 1),
        ),
        child: Column(children: [
          Expanded(
            child: Center(
              child: Opacity(
                opacity: locked ? 0.45 : 1,
                child: VipBubble(tier: 0, skin: b.id, child: const Text('Hello~', style: TextStyle(fontSize: 13, color: Colors.white))),
              ),
            ),
          ),
          Row(children: [
            Expanded(child: Text(b.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
            Text(
                inUse
                    ? 'IN USE'
                    : locked
                        ? (b.svip > 0 ? 'SVIP${b.svip}' : 'VIP${b.vip}')
                        : (own ? 'Use' : fmt(price)),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: inUse ? kGold : (locked ? Colors.white54 : kTeal))),
          ]),
        ]),
      ),
    );
  }

  // CP cards as a grid of real cards (2 per row): big moving emblem, name, what it does, price button
  Widget cards() => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
        children: [
          for (final c in kCards)
            Builder(builder: (_) {
              final sep = c[5] == 'sep';
              final hi = sep ? Colors.white24 : (cpLook(c[5] as String)[1] as Color);
              final lo = sep ? const Color(0xFF2A2A33) : (cpLook(c[5] as String)[0] as Color);
              final have = Me.cards(c[0] as String);
              return Container(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kVibe ? 14 : 20),
                  gradient: LinearGradient(
                      colors: sep ? const [Color(0xFF2A2A33), Color(0xFF15151C)] : [lo.withValues(alpha: 0.75), const Color(0xFF1A1424)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter),
                  border: Border.all(color: hi.withValues(alpha: 0.8), width: 1.3),
                  boxShadow: [BoxShadow(color: hi.withValues(alpha: 0.25), blurRadius: 10)],
                ),
                child: Stack(children: [
                  Column(children: [
                    Expanded(
                      child: Center(
                        child: sep
                            ? CardPic(c, size: 90)
                            : FittedBox(child: CpDemo(type: c[5] as String, name: Me.name, pic: Me.thumb)), // what it really looks like on the mics
                      ),
                    ),
                    Text(c[1] as String, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(c[4] as String, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kSub, fontSize: 11)),
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 34,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: kVibe ? kGold : kTeal, padding: EdgeInsets.zero),
                        onPressed: () {
                          if (!Me.spend(c[3] as int, what: '${c[1]} card (Store)')) {
                            toast(context, 'Not enough gold - open Wallet');
                            return;
                          }
                          Me.bag[c[0] as String] = have + 1;
                          Me.save();
                          setState(() {});
                          toast(context, '${c[1]} is in your Bag');
                        },
                        child: Text(fmt(c[3] as int), style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                      ),
                    ),
                  ]),
                  // play: the card's moving emblem big, in its own colours
                  Positioned(
                    left: 0,
                    top: 0,
                    child: GestureDetector(
                      onTap: () => !sep ? showCpDemo(context, type: c[5] as String, name: Me.name, pic: Me.thumb) : showDialog(
                        context: context,
                        barrierColor: Colors.black87,
                        builder: (d) => GestureDetector(
                          onTap: () => Navigator.pop(d),
                          child: Center(
                            child: Container(
                              width: 300,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                gradient: LinearGradient(colors: [lo, const Color(0xFF120A18)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
                                border: Border.all(color: hi, width: 1.6),
                                boxShadow: [BoxShadow(color: hi.withValues(alpha: 0.5), blurRadius: 30)],
                              ),
                              child: Column(mainAxisSize: MainAxisSize.min, children: [
                                Image.asset(c[2] as String, width: 240, gaplessPlayback: true),
                                const SizedBox(height: 8),
                                Text(c[1] as String, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: hi, decoration: TextDecoration.none)),
                              ]),
                            ),
                          ),
                        ),
                      ),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black54, border: Border.all(color: hi)),
                        child: Icon(Icons.play_arrow_rounded, size: 18, color: hi),
                      ),
                    ),
                  ),
                  if (have > 0)
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                        child: Text('x$have', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: kGold)),
                      ),
                    ),
                ]),
              );
            }),
        ],
      );

  int priceFor(String t) => _priceFor(t) * kCoinX;
  int _priceFor(String t) {
    if (t.split('').toSet().length == 1) return 900000;
    switch (t.length) {
      case 1:
        return 2000000;
      case 2:
        return 1000000;
      case 3:
        return 500000;
      case 4:
        return 200000;
      case 5:
        return 80000;
    }
    return 30000;
  }

  Widget uniqueId() => Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: kTeal)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Custom ID${Me.prettyId.isNotEmpty ? '   (yours: ${Me.prettyId})' : ''}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: idCtl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: kText),
                decoration: InputDecoration(
                    hintText: 'Please enter ID',
                    hintStyle: const TextStyle(color: kSub),
                    filled: true,
                    fillColor: kCard2,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kTeal),
              onPressed: () async {
                final t = idCtl.text.trim();
                if (!RegExp(r'^[0-9]{1,9}$').hasMatch(t)) {
                  return setState(() {
                    idMsg = 'Enter 1 to 9 numbers';
                    idPrice = 0;
                  });
                }
                setState(() {
                  idMsg = 'Looking ...';
                  idPrice = 0;
                });
                final no = await specialIdTaken(t);
                if (!mounted) return;
                setState(() {
                  idFor = t;
                  idPrice = no.isEmpty ? priceFor(t) : 0;
                  idMsg = no.isEmpty ? 'ID $t is available - ${fmt(idPrice)} gold' : no;
                });
              },
              child: const Text('Search', style: TextStyle(color: Colors.black)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(idMsg, style: const TextStyle(color: kGold)),
          if (idPrice > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GoldButton('Buy ID $idFor', height: 46, onTap: () async {
                final t = idFor, cost = idPrice; // only the ID that was looked up, for its own price
                if (Me.prettyId == '143') {
                  toast(context, 'You are the owner - your ID stays 143');
                  return;
                }
                if (Me.goldNow < cost) {
                  toast(context, 'Not enough gold - open Wallet');
                  return;
                }
                setState(() => idPrice = 0); // one tap = one purchase
                final no = await specialIdTake(t);
                if (!mounted) return;
                if (no.isNotEmpty) {
                  setState(() => idMsg = no);
                  return;
                }
                if (!Me.spend(cost, what: 'Special ID $t')) {
                  toast(context, 'Not enough gold - open Wallet');
                  return;
                }
                Me.prettyId = t;
                Me.save();
                setState(() => idMsg = '');
                toast(context, 'Your new ID is ${Me.prettyId}');
              }),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final tabs = ['Car', 'Frame', if (!kVibe) 'Room Frame', 'Seat Frame', 'Mic Wave', 'Badge', 'Nameplate', 'Special', 'Unique ID', 'Bubbles', 'Name Colour'];
    Widget body;
    switch (tabs[tab]) {
      case 'Car':
        body = grid(kCars, 'car');
        break;
      case 'Frame':
        Widget head(String t) => Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Align(alignment: Alignment.centerLeft, child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900))));
        body = Column(children: [
          if (!kVibe && kStoreFrames.isNotEmpty) ...[head('New moving frames'), grid(kStoreFrames, 'frame', shelf: 'move'), head('More frames')],
          grid(kFrames, 'frame'),
          vipFramesGallery(context),
        ]);
        break;
      case 'Room Frame':
        body = const RoomFrameShelf();
        break;
      case 'Seat Frame':
        body = grid(kSeats, 'seat');
        break;
      case 'Mic Wave':
        body = grid(kWaves, 'wave');
        break;
      case 'Badge':
        body = grid(kBadges, 'badge');
        break;
      case 'Nameplate':
        body = grid(kPlates, 'plate');
        break;
      case 'Special':
        body = Column(children: [const Padding(padding: EdgeInsets.fromLTRB(12, 10, 12, 0), child: CoupleHeartCard()), cards()]);
        break;
      case 'Bubbles':
        body = bubbles();
        break;
      case 'Name Colour':
        body = grid(kNameColorItems, 'ncolor');
        break;
      default:
        body = Column(children: [uniqueId(), const RoomIdCard()]);
    }
    return page(
        'Store',
        ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
            child: Row(children: [
              pic('assets/coin.png', 20),
              ValueListenableBuilder<int>(valueListenable: Held.tick, builder: (_, __, ___) => Text(' ${fmt(Me.goldNow)}', style: const TextStyle(color: kGold, fontWeight: FontWeight.w900))),
            ]),
          ),
          TabsBar(tabs, tab, (i) => setState(() => tab = i)),
          body,
        ]),
        actions: [
          IconButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BagPage())),
              icon: const Icon(Icons.backpack_rounded, color: kGold))
        ]);
  }
}

/// is this item the one I wear now in that slot
bool wearing(String key, String slot) =>
    (slot == 'car' && Me.car == key) ||
    (slot == 'frame' && Me.frame == key) ||
    (slot == 'seat' && Me.seat == key) ||
    (slot == 'wave' && Me.wave == key) ||
    (slot == 'badge' && Me.badge == key) ||
    (slot == 'plate' && Me.plate == key) ||
    (slot == 'ncolor' && Me.nameColor == key);

void equip(String key, String slot) {
  // taking off the car / frame = 'none': the free VIP/SVIP car or frame never comes back by itself
  if (key.isEmpty && (slot == 'car' || slot == 'frame')) key = 'none';
  if (slot == 'car') Me.car = key;
  if (slot == 'frame') Me.frame = key;
  if (slot == 'seat') Me.seat = key;
  if (slot == 'wave') Me.wave = key;
  if (slot == 'badge') Me.badge = key;
  if (slot == 'plate') Me.plate = key;
  if (slot == 'ncolor') Me.nameColor = key;
}

// ------------------------------------------------------------------ bag
class BagPage extends StatefulWidget {
  const BagPage({super.key});
  @override
  State<BagPage> createState() => _BagPageState();
}

class _BagPageState extends State<BagPage> {
  int tab = 0;
  static const tabs = ['Car', 'Frame', 'Seat Frame', 'Mic Wave', 'Badge', 'Nameplate', 'Cards', 'Name Colour'];
  static const slots = ['car', 'frame', 'seat', 'wave', 'badge', 'plate', '', 'ncolor'];

  List<Item> _items(int t) => t == 7 ? kNameColorItems : [kCars, kFrames, kSeats, kWaves, kBadges, kPlates][t];

  @override
  Widget build(BuildContext context) {
    Me.expireCheck();
    final worn = {Me.car, Me.frame, Me.seat, Me.wave, Me.badge, Me.plate, Me.nameColor};
    Widget body;
    if (tab == 6) {
      final cards = kCards.where((c) => Me.cards(c[0] as String) > 0).toList();
      body = cards.isEmpty
          ? const Center(child: Text('No CP cards and no Separation cards yet', style: TextStyle(color: kSub)))
          : ListView(padding: const EdgeInsets.all(12), children: [
              for (final c in cards)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    tileColor: kCard,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    leading: CardPic(c),
                    title: Text('${c[1]}  x${Me.cards(c[0] as String)}'),
                    subtitle: Text(c[4] as String, style: const TextStyle(color: kSub)),
                    // a Separation card asks which CP shall end, a CP card asks with whom
                    trailing: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c[5] == 'sep' ? const Color(0xFFFF6B6B) : kGold),
                      onPressed: () async {
                        await (c[5] == 'sep' ? pickCpToEnd(context, c[0] as String) : askCpWith(context, c[5] as String));
                        if (mounted) setState(() {});
                      },
                      child: const Text('Use', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
            ]);
    } else {
      final slot = slots[tab];
      final mine = _items(tab).where((it) => Me.owned(it.key)).toList();
      // Frame tab: the VIP / SVIP frames that come FREE with my VIP / SVIP are in my Bag too
      if (slot == 'frame') {
        final sv = Me.isOwner ? 8 : Me.svipNow, v = Me.isOwner ? 8 : Me.vipNow;
        mine.insertAll(0, [
          if (sv > 0) Item('frame_pulse_svip$sv', 'SVIP$sv Frame (free)', 'frame_pulse_svip$sv', 0),
          if (v > 0) Item('frame_pulse_vipx$v', 'VIP$v Frame (free)', 'frame_pulse_vipx$v', 0),
          for (final (r, k) in postFramesOf(myRoles())) Item(k, '$r Frame (my post)', k, 0),
          if (Me.isOwner && !kVibe) ...kStoreFrames, // his without buying; for everybody else the Bag says what is rented
          // won ones (Treasure Rocket) stand here too, as long as their days last
          for (final k in Me.bag.keys)
            if (!(Me.isOwner && storeFrameItem(k) != null) && (Me.bag[k] ?? 0) > nowSec() && k != 'frame_pulse_svip$sv' && k != 'frame_pulse_vipx$v' && pulseFrameItem(k) != null) pulseFrameItem(k)!,
        ]);
      }
      body = mine.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(30),
                child: Text('No ${tabs[tab].toLowerCase()} yet.\nWhat you buy, win or get as a gift comes here.',
                    textAlign: TextAlign.center, style: const TextStyle(color: kSub)),
              ),
            )
          : GridView.count(
              crossAxisCount: 3,
              padding: const EdgeInsets.all(12),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.66,
              children: [for (final it in mine) _card(it, slot, worn.contains(it.key))],
            );
    }
    return page(
        'My Bag',
        Column(children: [
          TabsBar(tabs, tab, (i) => setState(() => tab = i)),
          Expanded(child: body),
        ]));
  }

  /// one thing I own: big moving preview, name, how long it stays, and a clear Use / In use button
  Widget _card(Item it, String slot, bool inUse) {
    final days = Me.daysLeft(it.key);
    Widget preview;
    if (slot == 'badge') {
      preview = badgeArt(it.pic, size: 80);
    } else if (slot == 'wave') {
      preview = Center(child: WaveRing(on: true, size: 54, wave: it.key, color: kTeal, child: Avatar(Me.name, pic: Me.thumb, size: 54, ring: false)));
    } else if (slot == 'frame' && it.key.startsWith('frame_pulse_')) {
      preview = Center(child: ShelfFrame(it.pic, size: 92)); // moving VIP / SVIP frame
    } else if (slot == 'frame') {
      preview = Center(child: FlowFrame(pic: 'assets/${it.pic}.png', size: 92));
    } else if (slot == 'ncolor') {
      preview = Center(child: NameColorPreview(it.key, Me.name.isEmpty ? it.name : Me.name, size: 15));
    } else if (it.pic.startsWith('code_')) {
      preview = Center(child: codeEntryIcon(it.pic.substring(5), size: 88));
    } else {
      preview = Center(child: pic('assets/${it.pic}.png', 88));
    }
    return GestureDetector(
      onTap: () {
        equip(inUse ? '' : it.key, slot);
        Me.save();
        setState(() {});
        toast(context, inUse ? '${it.name} taken off' : 'Now using ${it.name}');
      },
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A2440), Color(0xFF15121F)]),
          border: Border.all(color: inUse ? kGold : Colors.white10, width: inUse ? 2 : 1),
          boxShadow: inUse ? [BoxShadow(color: kGold.withValues(alpha: 0.35), blurRadius: 12)] : null,
        ),
        child: Stack(children: [
          Column(children: [
            const SizedBox(height: 8),
            Expanded(child: preview),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            ),
            Text(Me.isOwner ? 'Free - Forever' : (days > 0 ? '$days days left' : 'Free with VIP'), style: const TextStyle(fontSize: 11, color: kTeal)),
            const SizedBox(height: 6),
            Container(
              margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              padding: const EdgeInsets.symmetric(vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: inUse ? null : const LinearGradient(colors: [Color(0xFFFFE08A), Color(0xFFE09E1A)]),
                color: inUse ? Colors.white12 : null,
              ),
              child: Text(inUse ? 'In use  ✓' : 'Use',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: inUse ? kGold : Colors.black)),
            ),
          ]),
          if (inUse)
            Positioned(
              left: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: const BoxDecoration(
                    color: kGold, borderRadius: BorderRadius.only(topLeft: Radius.circular(15), bottomRight: Radius.circular(10))),
                child: const Text('IN USE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.black)),
              ),
            ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ levels
class LevelsPage extends StatefulWidget {
  const LevelsPage({super.key});
  @override
  State<LevelsPage> createState() => _LevelsPageState();
}

class _LevelsPageState extends State<LevelsPage> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final x = tab == 0 ? Me.wealth : Me.charm;
    final lv = levelOf(x);
    final lo = needFor(lv), hi = needFor(lv >= 100 ? 100 : lv + 1);
    final double prog = lv >= 100 ? 1.0 : ((x - lo) / (hi - lo <= 0 ? 1 : hi - lo)).clamp(0.0, 1.0).toDouble();
    final int left = hi - x < 0 ? 0 : hi - x;
    const ranges = [
      [1, 9], [10, 19], [20, 29], [30, 39], [40, 49], [50, 59], [60, 64], [65, 69], [70, 74],
      [75, 79], [80, 84], [85, 89], [90, 94], [95, 99], [100, 100]
    ];
    return page(
        'Levels',
        ListView(padding: const EdgeInsets.all(12), children: [
          TabsBar(const ['Wealth', 'Charm'], tab, (i) => setState(() => tab = i)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                  colors: tab == 0
                      ? const [Color(0xFFF2B54A), Color(0xFFB8721E)]
                      : const [Color(0xFFEC5A9A), Color(0xFF9C2A6B)]),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('${tab == 0 ? 'Wealth' : 'Charm'} Lv.$lv',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                const Spacer(),
                levelPill(lv, charm: tab == 1),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ShinyLevelBar(value: (prog).toDouble(), level: 60, height: (10).toDouble()),
              ),
              const SizedBox(height: 8),
              Text(
                  tab == 0
                      ? 'Spend gold (gifts, store) to grow. Next level: ${fmt(left)} more'
                      : 'Get gifts to grow. Next level: ${fmt(left)} more',
                  style: const TextStyle(fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 10),
          // level nameplates: Wealth = dark set, Charm = flower set
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              Text('${tab == 0 ? 'Wealth' : 'Charm'} nameplates',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: kGold)),
              const SizedBox(height: 4),
              const Text('A new moving nameplate every 10 levels', style: TextStyle(fontSize: 12, color: kSub)),
              const SizedBox(height: 10),
              lvPlatesGallery(lv, Me.name, charm: tab == 1),
            ]),
          ),
          const SizedBox(height: 10),
          for (final r in ranges)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: lv >= r[0] && lv <= r[1] ? const Color(0x33F5C04A) : kCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: lv >= r[0] && lv <= r[1] ? kGold : Colors.transparent),
              ),
              child: Row(children: [
                Text(r[0] == r[1] ? 'Lv.${r[0]}' : 'Lv.${r[0]}-${r[1]}',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: lv >= r[0] && lv <= r[1] ? kGold : kSub)),
                const SizedBox(width: 10),
                // how much gold this level needs (sent for Wealth, received for Charm)
                Expanded(
                  child: Text('from ${fmt(needFor(r[0]))} gold ${tab == 0 ? 'sent' : 'received'}',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: kSub)),
                ),
                levelPill(r[0], charm: tab == 1),
              ]),
            ),
        ]));
  }
}

// ------------------------------------------------------------------ SVIP
// ------------------------------------------------------------------ settings
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _linking = false;

  /// owner only: join the Gmail to ID 143 (it was an old guest login), so 143 comes back on any phone
  Future<void> _linkGmail() async {
    if (_linking) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('Join your Gmail to ID 143'),
        content: const Text('Your ID 143 is not joined to any Gmail yet. Without it, uninstall or log out loses this ID.\n\nChoose hness028@gmail.com on the next screen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Join Gmail')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    _linking = true;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Joining your Gmail...')));
    final err = await Cloud.linkOwnerGmail('hness028@gmail.com');
    _linking = false;
    if (!mounted) return;
    setState(() {});
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: Text(err.isEmpty ? 'Done' : 'Not finished'),
        content: Text(err.isEmpty ? 'ID 143 is now joined to hness028@gmail.com and backed up. It comes back on any phone with this Gmail.' : err),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );
  }

  // ShutUp-style cards: dark, rounded, purple edge, small text, section headers
  // Mehfil: its own settings look (wine cards, champagne edge), Second keeps the purple one
  static const _edge = kVibe ? Color(0xFFE9C58E) : Color(0xFF9B3CFF);
  static const _fill = kVibe ? Color(0xFF0B241C) : Color(0xFF12081F);
  static const _sub = kVibe ? Color(0xFFA1D9CE) : Color(0xFFB79CE0);

  Widget card(String t, String sub, VoidCallback f, {Widget? right, Color? color}) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(kVibe ? 12 : 22),
            onTap: f,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: kVibe ? 12 : 9),
              decoration: BoxDecoration(
                color: _fill,
                borderRadius: BorderRadius.circular(kVibe ? 12 : 22),
                border: kVibe
                    ? Border(left: const BorderSide(color: _edge, width: 3), top: BorderSide(color: _edge.withOpacity(0.25)),
                        right: BorderSide(color: _edge.withOpacity(0.25)), bottom: BorderSide(color: _edge.withOpacity(0.25)))
                    : Border.all(color: _edge.withOpacity(0.85), width: 1.2),
                boxShadow: [BoxShadow(color: _edge.withOpacity(0.18), blurRadius: 10)],
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: color ?? Colors.white)),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(sub, style: const TextStyle(fontSize: 11, color: _sub)),
                    ],
                  ]),
                ),
                right ?? const Text('>', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _sub)),
              ]),
            ),
          ),
        ),
      );

  Widget head(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
        child: Text(t, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: kVibe ? Color(0xFFA3E9D6) : Color(0xFFE040FB), letterSpacing: 0.5)),
      );

  Widget sw(String key, String title, String sub) {
    final on = Me.opts[key] ?? true;
    void flip() {
      setState(() => Me.opts[key] = !on);
      Me.save();
    }
    return card(title, sub, flip,
        right: Transform.scale(scale: 0.8, child: Switch(value: on, activeColor: _edge, onChanged: (_) => flip())));
  }

  Widget row(String t, VoidCallback f, {String sub = '', String right = '', Color? color}) => card(t, sub, f,
      color: color,
      right: Text(right.isEmpty ? '>' : '$right  >',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _sub)));

  @override
  Widget build(BuildContext context) {
    return page(
        'Settings',
        ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          if (!kVibe && havePowers) ...[
            head('MY POSTS'),
            row('Powers', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PowersPage())), sub: 'Everything your tags allow, on one page'),
          ],
          head('GENERAL'),
          row('Language', () => _language(context), sub: 'App language', right: 'English'),
          sw('bgAudio', 'Audio play outside', 'Room voice keeps playing in the background'),
          row('Clean cache', () => _cleanCache(context), sub: 'Free up space'),
          head('PRIVACY'),
          sw('dmFriends', 'Messages', 'Only people I follow can message me'),
          sw('showLevels', 'Show my levels', 'Others can see my Wealth and Charm'),
          row('Block list', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockListPage())), sub: 'People you blocked'),
          // owner only: his extra settings (not like normal users)
          if (Me.isOwner) ...[
            head('OWNER (ONLY YOU)'),
            card('Hidden mode', 'Nobody sees you in rooms, member lists, seats or counts', () {
              setState(() => Me.hideMe = !Me.hideMe);
              Me.save();
            }, right: Transform.scale(scale: 0.8, child: Switch(value: Me.hideMe, activeColor: _edge, onChanged: (v) {
              setState(() => Me.hideMe = v);
              Me.save();
            }))),
            card('My message over my mic', 'What you type in a room also shows over your mic for 8 seconds', () {
              setState(() => Me.opts['micBubble'] = Me.opts['micBubble'] != true);
              Me.save();
            }, right: Transform.scale(scale: 0.8, child: Switch(value: Me.opts['micBubble'] == true, activeColor: _edge, onChanged: (v) {
              setState(() => Me.opts['micBubble'] = v);
              Me.save();
            }))),
            row('My tags', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerTagsPage())),
                sub: 'Add any tags to your name, hide levels / VIP / SVIP / family'),
            row('Edit profile and name font', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfilePage())),
                sub: 'Name, picture, backgrounds, font'),
            head('  GIVE: VIP, COINS, BADGES, POWERS'),
            row('Requests for posts', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PostRequestsPage())),
                sub: 'Who wants to be Host, Agent, BD, Manager ... - approve or refuse'),
            row('Owner Panel', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerHubPage())),
                sub: 'Coins, VIP, powers, delete / block IDs, check chats'),
            row('People with powers', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StaffPowersPage())),
                sub: 'Every BD, reseller, supervisor... with ID, name, Gmail - keep, change or end'),
            row('Special powers: ban, approve', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LentPowersPage())),
                sub: 'Tick what somebody may do in your place: ban / unban, approve hosts, agencies, BDs ...'),
            row('Find any person or room', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchPage())),
                sub: 'Open anyone\'s card: move mic, mic off, kick, Owner tools'),
            head('  AGENCIES, BDs, SALARY'),
            if (!kVibe) row('Salary & target of everyone', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalaryPanelPage())),
                sub: 'Hosts, agents, BDs: gifts, mic hours, what is left, salary to pay - open a person to mark paid'),
            row(kVibe ? 'Teams: who has whom' : 'All staff: teams, salary, posts', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TeamsPage())),
                sub: 'Every manager, BD, agency ... and how many people are in the team'),
            if (kVibe) row('Salary requests', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SalaryRequestsPage())),
                sub: 'Who sent how many diamonds to whom - mark paid'),
            head('  SECURITY: BLOCKS, ID CHECK'),
            row('Find blocks by ID', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockFinderPage())),
                sub: 'Type an ID: every room / app / phone block on it, and Unblock each one'),
            row('All blocks', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AllBlocksPage())),
                sub: 'Everyone blocked / kicked / mic off in ANY room + everyone stopped in the whole app'),
            row('Room powers & blocks', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RoomPowersPage())),
                sub: 'Who is admin / supervisor in whose room, who is blacklisted / kicked where - with date and time'),
            row('Complaints and reports', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ComplaintsPage())),
                sub: 'Everything people complained about, in one list - answer, warn or mark solved'),
            row('Reports inbox', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsPage())),
                sub: 'Complaints from users - warn or stop from here'),
            row('Admin actions log', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ModLogPage())),
                sub: 'Who kicked / muted / warned / banned whom, when and where (your warnings too)'),
            head('  APP: LIVE + ANNOUNCE'),
            row('Live dashboard', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LiveDashboardPage())),
                sub: 'How many people are online and which rooms are full right now'),
            row('Announce to whole app', () => ownerAnnounce(context), sub: 'A message on every phone in the app'),
          ],
          head('HOSTS, AGENTS, BDs, STAFF'),
          if (!Me.isOwner) row('Apply for a post', () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApplyPage())), sub: 'Host, Agent, Agency, BD - the owner approves'),
          head('ACCOUNT'),
          // About only shows the app info. The owner door is a long press (no more "tap 7 times" for everyone)
          GestureDetector(
            onLongPress: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerPage())),
            child: row('About', () => _about(context), sub: '$kAppName - voice rooms & live', right: 'v0.3'),
          ),
          // which Gmail / number this ID is logged in with (each ID shows its own)
          // users never see their Gmail; only the owner sees which account he is on
          if (Me.isOwner) Builder(builder: (_) {
            final u = Cloud.user;
            final mail = Cloud.linkedEmail;
            final who = mail.isNotEmpty ? mail : ((u?.phoneNumber ?? '').isNotEmpty ? u!.phoneNumber! : 'Not linked - tap to join your Gmail');
            return row('Logged in with', () {
              if (u != null && u.isAnonymous) _linkGmail();
            }, sub: who, right: 'ID ${Me.shownId}');
          }),
          row('Log out', () {
            // the owner's old guest login has no Gmail: logging out would lose ID 143 for ever
            if (Me.isOwner && (Cloud.user?.isAnonymous ?? false)) {
              _linkGmail();
              return;
            }
            showDialog(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Log out?'),
                content: const Text('You leave this account on this phone. Log in again any time with your Gmail.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                  TextButton(
                    onPressed: () async {
                      Navigator.pop(c);
                      await Owner.setPass('');        // owner login also ends on this phone
                      await Cloud.logoutFully();       // out at once; next login asks for the Gmail / number again
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginPage()), (r) => false);
                    },
                    child: const Text('Log out'),
                  ),
                ],
              ),
            );
          }, sub: 'Leave this account on this phone'),
          row('Delete account', () {
            showDialog(
              context: context,
              builder: (c) => AlertDialog(
                backgroundColor: kCard,
                title: const Text('Delete account?'),
                content: const Text('Your ID, gold, items and data are deleted for ever, right now. This cannot be undone.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
                  TextButton(
                    onPressed: () async {
                      Navigator.pop(c);
                      await Owner.setPass('');
                      await Cloud.logoutFully(delete: true); // the account is removed right now
                      if (!context.mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (r) => false);
                    },
                    child: const Text('Delete', style: TextStyle(color: Color(0xFFFF6B6B))),
                  ),
                ],
              ),
            );
          }, sub: 'Removes all your data from this phone', color: const Color(0xFFFF6B6B)),
        ]));
  }
}


// ------------------------------------------------------------------ room reward
class RoomRewardPage extends StatefulWidget {
  const RoomRewardPage({super.key});
  @override
  State<RoomRewardPage> createState() => _RoomRewardPageState();
}

class _RoomRewardPageState extends State<RoomRewardPage> {
  @override
  Widget build(BuildContext context) {
    Me.weekCheck();
    final g = Me.roomGifts;
    final now = DateTime.now();
    final left = 7 - now.weekday;
    return page(
        'Room Reward',
        ListView(padding: const EdgeInsets.all(12), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              image: const DecorationImage(image: AssetImage('assets/bg_palace.jpg'), fit: BoxFit.cover, opacity: 0.45),
              gradient: const LinearGradient(colors: [Color(0xFF5A3A0A), Color(0xFF2A1A06)]),
              border: Border.all(color: kGold),
            ),
            child: Column(children: [
              const GoldText('My room this week', size: 20),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.emoji_events_rounded, color: kGold, size: 34),
                Text(' ${fmt(g)}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
              ]),
              const SizedBox(height: 4),
              Text('Gifts received in your room. Resets every Monday ($left days left).',
                  textAlign: TextAlign.center, style: const TextStyle(color: kSub, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < kRoomTiers.length; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: g >= kRoomTiers[i][0] ? kGold : Colors.white10),
              ),
              child: Row(children: [
                pic('assets/rw_chest.png', 46),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Reach ${fmt(kRoomTiers[i][0])} room gifts', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: ShinyLevelBar(value: ((g / kRoomTiers[i][0]).clamp(0.0, 1.0).toDouble()).toDouble(), level: 60, height: (7).toDouble()),
                    ),
                    const SizedBox(height: 4),
                    Row(children: [
                      pic('assets/coin.png', 16),
                      Text(' ${fmt(kRoomTiers[i][1])} gold reward', style: const TextStyle(color: kGold, fontSize: 12)),
                    ]),
                  ]),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: Me.roomClaimed.contains(i) ? kCard2 : (g >= kRoomTiers[i][0] ? kGold : kCard2)),
                  onPressed: () {
                    if (Me.roomClaimed.contains(i)) return;
                    if (g < kRoomTiers[i][0]) {
                      toast(context, 'Not reached yet');
                      return;
                    }
                    setState(() {
                      Me.roomClaimed.add(i);
                      Me.gold += kRoomTiers[i][1];
                    });
                    Me.save();
                    Ledger.log('Reward', 'Room reward', coins: kRoomTiers[i][1]);
                    toast(context, '+${fmt(kRoomTiers[i][1])} gold');
                  },
                  child: Text(Me.roomClaimed.contains(i) ? 'Claimed' : 'Claim',
                      style: TextStyle(color: g >= kRoomTiers[i][0] && !Me.roomClaimed.contains(i) ? Colors.black : kSub)),
                ),
              ]),
            ),
        ]));
  }
}


// ------------------------------------------------------------------ item preview (play button)
void previewItem(BuildContext context, Item it, String slot, {String? svga}) {
  final fx = slot == 'car' ? entrySheet(it.key, 0) : null;
  if (slot == 'badge' && !it.pic.startsWith('nb_')) svga ??= it.pic;
  if (svga == null && slot == 'seat' && it.pic.startsWith('seatskin_') && !it.pic.endsWith('_on')) {
    svga = 'seat_${it.pic.substring(9)}';
  }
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
              width: MediaQuery.of(c).size.width,
              height: 300,
              child: svga != null
                  ? SvgaView(svga, placeholder: Image.asset('assets/${it.pic}.png'))
                  : fx != null
                      ? _LoopFx(name: fx)
                      : slot == 'badge'
                      ? Center(child: badgeArt(it.pic, size: 240))
                      : slot == 'frame' && !it.pic.startsWith('frame_pulse_')
                      ? Center(child: FlowFrame(pic: 'assets/${it.pic}.png', size: 240))
                      : slot == 'frame'
                      ? Center(child: HoleFrame(frame: it.pic, size: 260, child: (d) => Avatar(Me.name, pic: Me.thumb, size: d, ring: false)))
                      : slot == 'wave'
                      ? Center(child: WaveRing(on: true, size: 150, wave: it.key, child: Avatar(Me.name, pic: Me.thumb, size: 150)))
                      : PulsePreview(pic: 'assets/${it.pic}.png', tint: slot == 'wave' ? kWaveColor[it.key] : null,
                          ring: slot == 'wave' || slot == 'seat'),
            ),
            const SizedBox(height: 10),
            Text(it.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFFFFE9A8))),
            const SizedBox(height: 4),
            const Text('Tap anywhere to close', style: TextStyle(color: Colors.white54, fontSize: 12)),
          ]),
        ),
      ),
    ),
  );
}

/// plays an entry effect again and again while the preview is open
class _LoopFx extends StatefulWidget {
  final String name;
  const _LoopFx({required this.name});
  @override
  State<_LoopFx> createState() => _LoopFxState();
}

class _LoopFxState extends State<_LoopFx> {
  int n = 0;
  @override
  Widget build(BuildContext context) => SheetFx(
      key: ValueKey(n),
      name: widget.name,
      onDone: () => Future.delayed(const Duration(milliseconds: 400), () {
            if (mounted) setState(() => n++);
          }));
}

/// frames, seats, waves, badges: shine, breathe, glow rings
class PulsePreview extends StatefulWidget {
  final String pic;
  final Color? tint;
  final bool ring;
  const PulsePreview({super.key, required this.pic, this.tint, this.ring = false});
  @override
  State<PulsePreview> createState() => _PulsePreviewState();
}

class _PulsePreviewState extends State<PulsePreview> with SingleTickerProviderStateMixin {
  late final AnimationController a =
      LightLoop(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  @override
  void dispose() {
    a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: a,
        builder: (_, __) {
          final t = a.value;
          final s = 1.0 + 0.06 * (0.5 - (t - 0.5).abs()) * 2;
          Widget img = Image.asset(widget.pic, width: 220, height: 220, fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox(width: 220, height: 220));
          if (widget.tint != null) {
            img = ColorFiltered(colorFilter: ColorFilter.mode(widget.tint!, BlendMode.modulate), child: img);
          }
          return Stack(alignment: Alignment.center, children: [
            if (widget.ring)
              for (var k = 0; k < 3; k++)
                Opacity(
                  opacity: (1 - ((t + k / 3) % 1)).clamp(0.0, 1.0) * 0.7,
                  child: Container(
                    width: 120 + 200 * ((t + k / 3) % 1),
                    height: 120 + 200 * ((t + k / 3) % 1),
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: widget.tint ?? const Color(0xFFFFD86B), width: 4)),
                  ),
                ),
            Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
                BoxShadow(
                    color: (widget.tint ?? const Color(0xFFFFC94A)).withOpacity(0.25 + 0.25 * s.clamp(0, 1)),
                    blurRadius: 60,
                    spreadRadius: 4)
              ]),
            ),
            Transform.scale(scale: s, child: img),
            // shine sweep
            Positioned.fill(
              child: IgnorePointer(
                child: ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (r) => LinearGradient(
                    begin: Alignment(-1.5 + 3 * t, -1),
                    end: Alignment(-0.9 + 3 * t, 1),
                    colors: const [Colors.transparent, Colors.white38, Colors.transparent],
                  ).createShader(r),
                  child: Center(child: Transform.scale(scale: s, child: img)),
                ),
              ),
            ),
          ]);
        },
      );
}


// ------------------------------------------------------------------ settings actions
void _about(BuildContext context) => showDialog(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('About $kAppName'),
        content: const Text('$kAppName - voice rooms, live, gifts and families.\nVersion 0.3\n\nHelp: contact an official agent in the app.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
      ),
    );

void _language(BuildContext context) => showModalBottomSheet(
      context: context,
      backgroundColor: kCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(padding: EdgeInsets.all(14), child: Text('App language', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16))),
          ListTile(
              title: const Text('English'),
              trailing: const Icon(Icons.check_circle_rounded, color: kTeal),
              onTap: () => Navigator.pop(c)),
          for (final l in const ['Urdu', 'Hindi', 'Arabic'])
            ListTile(
              title: Text(l),
              subtitle: const Text('Coming in the next update', style: TextStyle(color: kSub, fontSize: 12)),
              onTap: () {
                Navigator.pop(c);
                toast(context, '$l will come in the next update');
              },
            ),
        ]),
      ),
    );

Future<void> _cleanCache(BuildContext context) async {
  var bytes = 0;
  try {
    final dir = Directory.systemTemp;
    for (final f in dir.listSync()) {
      if (f is File && (f.path.contains('svga_') || f.path.contains('my_photo_') == false && f.path.endsWith('.tmp'))) {
        bytes += await f.length();
        await f.delete();
      }
    }
  } catch (_) {}
  PaintingBinding.instance.imageCache.clear();
  PaintingBinding.instance.imageCache.clearLiveImages();
  if (context.mounted) toast(context, 'Cache cleaned - ${(bytes / 1048576).toStringAsFixed(1)} MB freed');
}

// ------------------------------------------------------------------ small pages of the Me list
class _BdCenterPage extends StatelessWidget {
  const _BdCenterPage();
  @override
  Widget build(BuildContext context) => page(
      'BD center',
      ListView(padding: const EdgeInsets.all(16), children: [
        const Text('BD, Agency and Host team', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        const Text('Hosts get diamonds from the gifts people send them. Agencies and BDs bring hosts and earn with them. '
            'Apply below - the owner checks every request.', style: TextStyle(color: kSub, fontSize: 15)),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ApplyPage())),
            child: const Text('Apply to be Host, Agent, BD ...')),
      ]));
}

class _InvitePage extends StatelessWidget {
  const _InvitePage();
  @override
  Widget build(BuildContext context) {
    final text = 'Join me on $kAppName - voice rooms and live! My ID: ${Me.shownId}\nDownload: ${kPlayBuild ? 'https://play.google.com/store/apps/details?id=com.shutup.second' : 'https://shutup.hness028.workers.dev/second'}';
    return page(
        'Invite friends',
        ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Send this to your friends', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 10),
          Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(14)),
              child: SelectableText(text, style: const TextStyle(fontSize: 15))),
          const SizedBox(height: 12),
          FilledButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: text));
                toast(context, 'Copied - paste it in WhatsApp');
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy invite')),
        ]));
  }
}

class _HelpPage extends StatelessWidget {
  const _HelpPage();
  @override
  Widget build(BuildContext context) {
    // official WhatsApp numbers the owner puts in Owner Panel > App control
    final list = ((AppCfg.c['contacts'] as List?) ?? const []).map((e) => e.toString()).where((e) => e.contains('|')).toList();
    // the owner's own number is always the main one, on top
    if (!list.any((e) => e.replaceAll(RegExp(r'[^0-9]'), '').endsWith('2269712554'))) list.insert(0, 'Official (Main)|+1 226 971 2554');
    return page(
        'Feedback & Help',
        ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Official help', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text(kPlayBuild ? 'Talk to the official team on WhatsApp.' : 'Talk to the official team on WhatsApp. Gold top-up only from these numbers.',
              style: TextStyle(color: kSub, fontSize: 14)),
          const SizedBox(height: 10),
          if (list.isEmpty)
            const Text('Numbers will be added soon.', style: TextStyle(color: kSub)),
          for (final x in list)
            Card(
              color: kCard2,
              child: ListTile(
                leading: const CircleAvatar(backgroundColor: Color(0xFF25D366), child: Icon(Icons.chat_rounded, color: Colors.white)),
                title: Text(x.split('|').first, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('WhatsApp ${x.split('|')[1]}', style: const TextStyle(color: kSub)),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () async {
                  final num = x.split('|')[1].replaceAll(RegExp(r'[^0-9]'), '');
                  final ok = await launchUrl(Uri.parse('https://wa.me/$num'), mode: LaunchMode.externalApplication)
                      .catchError((_) => false);
                  if (!ok) {
                    await Clipboard.setData(ClipboardData(text: x.split('|')[1]));
                    if (context.mounted) toast(context, 'Number copied - open WhatsApp and paste');
                  }
                },
              ),
            ),
        ]));
  }
}



/// A moving frame (zip of pictures) with a picture placed exactly in its hole.
class HoleFrame extends StatelessWidget {
  final String frame; // e.g. frame_pulse_svip6
  final double size;
  final Widget Function(double d) child;
  final bool bigPhoto; // true: the picture fills the box and the frame is drawn bigger around it
  const HoleFrame({super.key, required this.frame, required this.size, required this.child, this.bigPhoto = false});
  @override
  Widget build(BuildContext context) {
    final h0 = kFrameHole[frame] ?? const [0.0, 0.0, 0.5];
    if (bigPhoto) {
      final d = size * 0.86;
      final fs = (d / h0[2]).clamp(size, size * 2.0);
      if (kFrameOver.contains(frame)) {
        final dd = fs * h0[2];
        return SizedBox(
          width: size,
          height: size,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            ClipOval(child: SizedBox(width: dd, height: dd, child: child(dd))),
            IgnorePointer(
              child: OverflowBox(
                maxWidth: fs,
                maxHeight: fs,
                child: Transform.translate(
                  offset: Offset(-h0[0] * fs, h0[1] * fs),
                  child: SizedBox(width: fs, height: fs, child: ZipAnim('assets/$frame.zip', size: fs, fps: 12)),
                ),
              ),
            ),
          ]),
        );
      }
      return SizedBox(
        width: size,
        height: size,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          IgnorePointer(
            child: OverflowBox(
              maxWidth: fs,
              maxHeight: fs,
              child: SizedBox(width: fs, height: fs, child: ZipAnim('assets/$frame.zip', size: fs, fps: 12)),
            ),
          ),
          Transform.translate(
            offset: Offset(h0[0] * fs, -h0[1] * fs),
            child: Container(
                width: d,
                height: d,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFFD36A), width: 1.6), boxShadow: const [BoxShadow(color: Color(0x66FFC83A), blurRadius: 8)]),
                child: ClipOval(child: SizedBox(width: d, height: d, child: child(d)))),
          ),
        ]),
      );
    }
    final h = h0;
    final d = size * h[2];
    return SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: [
        if (kFrameOver.contains(frame))
          Positioned(
              left: size / 2 - d / 2 + h[0] * size,
              top: size / 2 - d / 2 - h[1] * size,
              child: ClipOval(child: SizedBox(width: d, height: d, child: child(d)))),
        Positioned.fill(child: IgnorePointer(child: ZipAnim('assets/$frame.zip', size: size, fps: 12))),
        // picture on top, always a perfect circle (the frame's hole can't cut it)
        if (!kFrameOver.contains(frame)) Positioned(
            left: size / 2 - d / 2 + h[0] * size,
            top: size / 2 - d / 2 - h[1] * size,
            child: Container(
                width: d,
                height: d,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFFFD36A), width: 1.6), boxShadow: const [BoxShadow(color: Color(0x66FFC83A), blurRadius: 8)]),
                child: ClipOval(child: SizedBox(width: d, height: d, child: child(d))))),
      ]),
    );
  }
}


/// Big moving preview of a VIP / SVIP frame with my picture inside, and Wear / Remove at the top.
void showFramePreview(BuildContext context, String fr, String label, bool have) {
  showModalBottomSheet(
    context: context,
    backgroundColor: const Color(0xFF15121F),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        // the level's own frame counts as worn until it is taken off
        final auto = Me.svipNow > 0 ? 'frame_pulse_svip${Me.svipNow}' : (Me.vipNow > 0 ? 'frame_pulse_vipx${Me.vipNow}' : '');
        final worn = Me.frame == fr || (Me.frame.isEmpty && fr == auto);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                GoldText(label, size: 22),
                const Spacer(),
                if (have)
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: worn ? const Color(0xFFE04848) : kTeal),
                    onPressed: () {
                      Me.frame = worn ? 'none' : fr; // Remove = no frame at all (seat, profile, Me)
                      Me.save();
                      set(() {});
                      toast(context, worn ? 'Frame removed' : '$label frame worn - everyone sees it on your seat');
                    },
                    child: Text(worn ? 'Remove' : 'Wear',
                        style: TextStyle(color: worn ? Colors.white : Colors.black, fontWeight: FontWeight.w900)),
                  )
                else
                  Text('Unlocks at $label', style: const TextStyle(color: kSub)),
              ]),
              const SizedBox(height: 10),
              HoleFrame(frame: fr, size: 240, child: (d) => Avatar(Me.name, pic: Me.thumb, size: d, ring: false)),
            ]),
          ),
        );
      },
    ),
  );
}

/// All VIP1-8 and SVIP1-8 moving frames: everyone can see them; tap one to play it and wear it.
Widget vipFramesGallery(BuildContext context) {
  Widget cell(String fr, String label, bool have) => Column(children: [
        Expanded(child: Center(child: ShelfFrame(fr, size: 92))), // moves only while it is on the screen: 16 at once took 170 MB and 16 downloads
        Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: kGold)),
        Text(Me.frame == fr ? 'Wearing' : (have ? 'Yours - tap to wear' : 'Locked'), style: TextStyle(fontSize: 11, color: have ? kTeal : kSub)),
        const SizedBox(height: 2),
        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.play_circle_fill_rounded, size: 16, color: kGold),
          SizedBox(width: 3),
          Text('Play', style: TextStyle(fontSize: 11, color: kGold, fontWeight: FontWeight.w800)),
        ]),
      ]);
  Widget sec(String t, bool svip) {
    final mine = svip ? Me.svipNow : Me.vipNow;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
        child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
      ),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
        children: [
          for (var i = 1; i <= 8; i++)
            InkWell(
              // tap: big moving preview with my picture inside (Play) + Wear / Remove on top
              onTap: () => showFramePreview(context, svip ? 'frame_pulse_svip$i' : 'frame_pulse_vipx$i', '${svip ? 'SVIP' : 'VIP'}$i', mine >= i || Me.owned(svip ? 'frame_pulse_svip$i' : 'frame_pulse_vipx$i')),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: const Color(0xFF1C1726),
                  border: Border.all(color: mine == i ? kTeal : Colors.white10),
                ),
                child: cell(svip ? 'frame_pulse_svip$i' : 'frame_pulse_vipx$i', '${svip ? 'SVIP' : 'VIP'}$i', mine >= i),
              ),
            ),
        ],
      ),
    ]);
  }

  final posts = postFramesOf(myRoles());
  return Column(children: [
    if (posts.isNotEmpty)
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(14, 14, 14, 4),
          child: Text('My post frames (moving)', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.78,
          children: [
            for (final (r, fr) in posts)
              InkWell(
                onTap: () => showFramePreview(context, fr, r, true),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: const Color(0xFF1C1726), border: Border.all(color: kTeal)),
                  child: cell(fr, r, true),
                ),
              ),
          ],
        ),
      ]),
    sec('VIP frames (moving)', false),
    sec('SVIP frames (moving)', true),
  ]);
}


/// Wear or take off my frame (VIP / SVIP frames, or none at all)
class MyFramePage extends StatefulWidget {
  const MyFramePage({super.key});
  @override
  State<MyFramePage> createState() => _MyFramePageState();
}

class _MyFramePageState extends State<MyFramePage> {
  @override
  Widget build(BuildContext context) {
    final none = Me.frame == 'none';
    return Scaffold(
      appBar: AppBar(title: const Text('My frame')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Center(child: MyAvatar(key: ValueKey('mf${Me.frame}'), size: 150)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: none ? kTeal : const Color(0xFFE04848)),
              onPressed: () {
                setState(() => Me.frame = none ? frameAgain(myRoles()) : 'none');
                Me.save();
                toast(context, none ? 'Your frame is back' : 'Frame removed - everyone sees you without a frame');
              },
              icon: Icon(none ? Icons.check_rounded : Icons.block_rounded, color: none ? Colors.black : Colors.white),
              label: Text(none ? 'Wear my frame again' : 'Remove frame',
                  style: TextStyle(fontWeight: FontWeight.w900, color: none ? Colors.black : Colors.white)),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        const Text('Tap a frame to see it big, then Wear or Remove', style: TextStyle(color: kSub, fontSize: 12)),
        const SizedBox(height: 8),
        StatefulBuilder(builder: (_, __) => vipFramesGallery(context)),
      ]),
    );
  }
}


/// Special Room ID: a room owner buys a custom ID for their room - numbers or letters (e.g. 777, VIP, KING1)
class RoomIdCard extends StatefulWidget {
  const RoomIdCard({super.key});
  @override
  State<RoomIdCard> createState() => _RoomIdCardState();
}

class _RoomIdCardState extends State<RoomIdCard> {
  final ctl = TextEditingController();
  String msg = '';
  int price = 0;
  String? roomId; // my room's doc id
  String roomSid = '';

  @override
  void initState() {
    super.initState();
    final me = Cloud.user?.uid;
    if (me != null) {
      Cloud.db.collection('rooms').where('ownerId', isEqualTo: me).limit(1).get().then((q) {
        if (!mounted || q.docs.isEmpty) return;
        setState(() {
          roomId = q.docs.first.id;
          roomSid = (q.docs.first.data()['sid'] ?? '').toString();
        });
      }).catchError((_) {});
    }
  }

  static int priceOf(String t) {
    int p;
    if (t.split('').toSet().length == 1) {
      p = 900000;
    } else {
      p = const {1: 2000000, 2: 1000000, 3: 500000, 4: 200000, 5: 80000}[t.length] ?? 30000;
    }
    if (RegExp(r'[A-Z]').hasMatch(t)) p = p * 3 ~/ 2; // a name in letters is a bit more
    return p * kCoinX;
  }

  String sidFor = ''; // the ID that was looked up

  Future<void> _check() async {
    final t = ctl.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{1,10}$').hasMatch(t)) {
      return setState(() {
        msg = 'Use 1 to 10 letters or numbers (A-Z, 0-9)';
        price = 0;
      });
    }
    if (!Me.isOwner && _ownersOnly(t)) {
      return setState(() {
        msg = 'Room ID $t belongs to the owner - choose another';
        price = 0;
      });
    }
    final q = await Cloud.db.collection('rooms').where('sid', isEqualTo: t).limit(1).get();
    if (!mounted) return;
    setState(() {
      if (q.docs.isNotEmpty) {
        msg = 'Room ID $t is already taken';
        price = 0;
      } else {
        price = priceOf(t);
        sidFor = t;
        msg = 'Room ID $t is available - ${fmt(price)} $kCoinName';
      }
    });
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: kGold)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Special Room ID${roomSid.isNotEmpty ? '   (your room: $roomSid)' : ''}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text('Numbers or letters - 777, VIP, KING1 ...', style: TextStyle(color: kSub, fontSize: 12)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: TextField(
                controller: ctl,
                textCapitalization: TextCapitalization.characters,
                style: const TextStyle(color: kText),
                decoration: InputDecoration(
                    hintText: 'Room ID you want',
                    hintStyle: const TextStyle(color: kSub),
                    filled: true,
                    fillColor: kCard2,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kGold),
              onPressed: _check,
              child: const Text('Search', style: TextStyle(color: Colors.black)),
            ),
          ]),
          const SizedBox(height: 8),
          Text(msg, style: const TextStyle(color: kGold)),
          if (price > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GoldButton('Buy room ID $sidFor', height: 46, onTap: () async {
                final t = sidFor, cost = price; // only the ID that was looked up, for its own price
                if (roomId == null) return toast(context, 'Make your room first (Home > My room), then buy its ID');
                final q = await Cloud.db.collection('rooms').where('sid', isEqualTo: t).limit(1).get();
                if (!mounted) return;
                if (q.docs.isNotEmpty) return toast(context, 'Someone just took $t - try another');
                if (Me.goldNow < cost) return toast(context, 'Not enough $kCoinName - open Wallet');
                setState(() => price = 0); // one tap = one purchase
                try {
                  await Cloud.db.collection('rooms').doc(roomId).update({'sid': t, 'prettySid': true}).timeout(const Duration(seconds: 12));
                } catch (_) {
                  if (mounted) toast(context, 'No answer from the server - nothing was taken');
                  return;
                }
                Me.spend(cost, what: 'Special room ID $t'); // paid only after the room really has it
                Me.save();
                if (Words.hasOfficial(t)) Words.tell(t, where: 'As the ID of a room', what: 'the word "official"');
                if (!mounted) return;
                setState(() {
                  roomSid = t;
                  price = 0;
                });
                toast(context, 'Your room ID is now $t');
              }),
            ),
        ]),
      );
}


/// Host's salary account: where the weekly salary is sent (owner sees it in SHUT UP Control > Salary accounts)
class _PayoutPage extends StatefulWidget {
  const _PayoutPage();
  @override
  State<_PayoutPage> createState() => _PayoutPageState();
}

class _PayoutPageState extends State<_PayoutPage> {
  static const methods = ['JazzCash', 'Easypaisa', 'Bank account', 'USDT (TRC20)', 'Other'];
  String method = 'JazzCash';
  final acc = TextEditingController(), holder = TextEditingController();
  String note = '';
  bool busy = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() {
        method = p.getString('payMethod') ?? method;
        acc.text = p.getString('payAcc') ?? '';
        holder.text = p.getString('payHolder') ?? '';
      });
    });
  }

  Future<void> _save() async {
    if (acc.text.trim().isEmpty) {
      setState(() => note = 'Enter number / account');
      return;
    }
    setState(() => busy = true);
    final r = await Guard.post('/ban/payout',
        {'id': Me.shownId, 'name': Me.name, 'method': method, 'account': acc.text.trim(), 'holder': holder.text.trim()});
    final p = await SharedPreferences.getInstance();
    await p.setString('payMethod', method);
    await p.setString('payAcc', acc.text.trim());
    await p.setString('payHolder', holder.text.trim());
    if (!mounted) return;
    setState(() {
      busy = false;
      note = r['ok'] == true ? 'Saved - salary isi account pe aayegi' : 'Save nahi hua, phir try karo';
    });
  }

  @override
  Widget build(BuildContext context) => page(
        'Salary account',
        ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Enter where your salary should be sent (agents and hosts: weekly, BD: monthly). Only the owner can see this.',
              style: TextStyle(color: kSub)),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in methods)
              ChoiceChip(label: Text(m), selected: method == m, onSelected: (_) => setState(() => method = m)),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: acc,
            keyboardType: method == 'Bank account' || method.startsWith('USDT') ? TextInputType.text : TextInputType.phone,
            decoration: InputDecoration(
                labelText: method == 'Bank account' ? 'IBAN / account number + bank' : (method.startsWith('USDT') ? 'USDT TRC20 address' : 'Number (03xx...)'),
                filled: true),
          ),
          const SizedBox(height: 10),
          TextField(controller: holder, decoration: const InputDecoration(labelText: 'Account holder name', filled: true)),
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : _save, child: Text(busy ? 'Saving...' : 'Save')),
          if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(note, style: const TextStyle(color: kGold))),
        ]),
      );
}

/// most bytes of a moving DP (every phone downloads it once, see movdp.dart)
const kGifDpMax = 260 * 1024;

/// moving DPs set before 25 Dec were grainy small GIFs: made again, clear, from the GIF still on this phone (once)
Future<void> freshenGifDp() async {
  try {
    if (!Me.canGif || !Me.photo.toLowerCase().endsWith('.gif') || !Me.thumb.startsWith('R0lG')) return;
    final f = File(Me.photo);
    if (!f.existsSync() || f.lengthSync() <= 180 * 1024) return;
    final was = Me.photo;
    final n = await movingSmall(await f.readAsBytes(), kGifDpMax);
    if (n == null || Me.photo != was) return;
    Me.thumb = base64Encode(n);
    await Me.save();
  } catch (_) {}
}



/// colour names for sale (Store > Name Colour): bought with gold, worn like the other items
final kNameColorItems = [
  for (final e in nameColorItems()) Item(e[0] as String, e[1] as String, e[2] as String, e[3] as int),
];


/// menu lines of the centers these posts open: icon, name, page
class Center2 {
  static List<(IconData, String, Widget)> of(List<String> roles) => [
        for (final c in centersOf(roles))
          (
            switch (c) { TeamCenter.agency => Icons.storefront_rounded, TeamCenter.bd => Icons.support_agent_rounded, TeamCenter.manager => Icons.manage_accounts_rounded, TeamCenter.reseller => Icons.point_of_sale_rounded },
            centerName(c),
            CenterPage(c)
          )
      ];
}


/// "SHUTUP" in any spelling and 143 (also 0143) are the owner's alone, also as a bought ID or room ID (owner 25 Dec)
bool _ownersOnly(String t) => int.tryParse(t) == 143 || Words.hasMine(t) || Words.hasMine(t.replaceAll('5', 'S').replaceAll('7', 'T'));

/// may this number be bought as an ID? '' = yes, else the reason. (It was never looked up before: an ID somebody already
/// had could be bought too.)
Future<String> specialIdTaken(String t) async {
  if (_ownersOnly(t) || t.startsWith('0')) return 'ID $t is not available';
  try {
    const net = GetOptions(source: Source.server);
    final me = Cloud.user?.uid ?? '';
    final a = await Cloud.db.collection('ids').doc(t).get(net).timeout(const Duration(seconds: 10));
    if (a.exists) return a.data()?['uid'] == me ? 'ID $t is yours already' : 'ID $t is already taken';
    final b = await Cloud.db.collection('pub').doc(t).get(net).timeout(const Duration(seconds: 10));
    if (b.exists && (b.data()?['uid'] ?? '').toString() != me) return 'ID $t is already taken';
    return '';
  } catch (_) {
    return 'No answer from the server - try again';
  }
}

/// writes the number on my account in one step, so two people never get the same one. '' = it is mine
Future<String> specialIdTake(String t) async {
  final no = await specialIdTaken(t);
  if (no.isNotEmpty) return no;
  final me = Cloud.user?.uid ?? '';
  if (me.isEmpty) return 'Log in first';
  try {
    final ref = Cloud.db.collection('ids').doc(t);
    final ok = await Cloud.db.runTransaction<bool>((x) async {
      final d = await x.get(ref);
      if (d.exists) return d.data()?['uid'] == me;
      x.set(ref, {'uid': me, 'sp': true});
      return true;
    }).timeout(const Duration(seconds: 12));
    return ok ? '' : 'Someone just took $t - try another';
  } catch (_) {
    return 'No answer from the server - nothing was taken';
  }
}

/// owner: opens the announce box at once and comes back
class _AnnouncePage extends StatefulWidget {
  const _AnnouncePage();
  @override
  State<_AnnouncePage> createState() => _AnnouncePageState();
}

class _AnnouncePageState extends State<_AnnouncePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await ownerAnnounce(context);
      if (mounted) Navigator.pop(context);
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: SizedBox());
}
