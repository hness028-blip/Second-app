// Owner-only user info: every ID's private details (inner ID, shown ID, name, Gmail,
// city + area, country, gender, birthday, phone model, app build, first/last seen).
// Saved in 'uinfo/<uid>'. Only the app owner (ID 143) sees it - on the user card
// ("User info" button). Other users never see any of it.
//
// City: the user is asked ONCE with a clear message (only the app team sees it).
// If they allow, the phone's approximate location (coarse, city level) is turned into
// place names (area, city, district, province, country) - no map coordinates are saved.
// If they say no, nothing is taken. Refreshed at most every 6 hours while allowed.
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'flavor.dart' show kAppName;
import 'cloud.dart';
import 'guard.dart' show Guard;
import 'owner.dart' show Owner;
import 'privinfo.dart' show PrivInfo;
import 'roomplus.dart' show navKey;
import 'state.dart';
import 'updater.dart' show kMyBuild;

class UserInfo {
  static DateTime _lastBase = DateTime(2000);
  static bool _asking = false;

  /// Called from Guard.check (every minute): sends the basic info every 30 min,
  /// asks for the city once, refreshes the city every 6 h when allowed.
  static Future<void> tick() async {
    try {
      final u = Cloud.auth.currentUser;
      if (u == null || Me.uid.isEmpty) return;
      final now = DateTime.now();
      if (now.difference(_lastBase).inMinutes >= 30) {
        _lastBase = now;
        await Cloud.db.collection('uinfo').doc(Me.uid).set({
          'uid': Me.uid,
          'sid': Me.shownId,
          'name': Me.name,
          'gender': Me.gender,
          'country': Me.country,
          'birthday': Me.birthday,
          'model': Guard.model,
          'dev': Guard.dev,
          'build': kMyBuild,
          'first': u.metadata.creationTime?.millisecondsSinceEpoch ?? 0,
          'seen': now.millisecondsSinceEpoch,
        }, SetOptions(merge: true));
        await PrivInfo.sendMine(u.email ?? '');
        if (Me.isOwner) unawaited(PrivInfo.sweep(Owner.pass));
      }
      await _city();
    } catch (_) {}
  }

  static Future<void> _city() async {
    final p = await SharedPreferences.getInstance();
    final asked = p.getBool('cityAsked') ?? false;
    if (!asked) {
      if (_asking) return;
      final ctx = navKey.currentContext;
      if (ctx == null) return;
      _asking = true;
      final ok = await showDialog<bool>(
        context: ctx,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          title: const Text('Your city'),
          content: const Text(
              '$kAppName would like to know your city and area (from your phone\'s location) '
              'to keep the app safe.\n\nOnly the app team can see it - other users never see it. '
              'No exact map position is saved.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Allow')),
          ],
        ),
      );
      _asking = false;
      await p.setBool('cityAsked', true);
      if (ok != true) return;
      final st = await Permission.locationWhenInUse.request();
      if (!st.isGranted) return;
      await _saveCity(p);
      return;
    }
    // asked before: only refresh if the user allowed it, every 6 hours
    if (!(await Permission.locationWhenInUse.isGranted)) return;
    final last = p.getInt('cityAt') ?? 0;
    if (DateTime.now().millisecondsSinceEpoch - last < 6 * 3600 * 1000) return;
    await _saveCity(p);
  }

  static Future<void> _saveCity(SharedPreferences p) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final pos = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(accuracy: LocationAccuracy.low))
          .timeout(const Duration(seconds: 25));
      final marks = await placemarkFromCoordinates(pos.latitude, pos.longitude)
          .timeout(const Duration(seconds: 20));
      if (marks.isEmpty) return;
      final m = marks.first;
      String s(String? x) => (x ?? '').trim();
      final sent = await PrivInfo.sendMine(Cloud.auth.currentUser?.email ?? '', {
        'area': s(m.subLocality),
        'city': s(m.locality).isNotEmpty ? s(m.locality) : s(m.subAdministrativeArea),
        'district': s(m.subAdministrativeArea),
        'province': s(m.administrativeArea),
        'locCountry': s(m.country),
        'cityAt': DateTime.now().millisecondsSinceEpoch,
      });
      if (!sent) return;
      await p.setInt('cityAt', DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }
}

String _when(int ms) {
  if (ms <= 0) return '-';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  String t(int x) => x.toString().padLeft(2, '0');
  return '${d.year}-${t(d.month)}-${t(d.day)}  ${t(d.hour)}:${t(d.minute)}';
}

/// Owner only: a sheet with everything about this user.
Future<void> showUserInfo(BuildContext context, Map<String, dynamic> card) async {
  final uid = (card['uid'] ?? '').toString();
  if (uid.isEmpty || !Me.isOwner) return;
  Map<String, dynamic> i = {};
  Map<String, dynamic> u = {};
  try {
    i = (await Cloud.db.collection('uinfo').doc(uid).get()).data() ?? {};
    // the card knows the login ID, the info is kept under the inner ID: find it by the shown ID
    final sid = (card['sid'] ?? '').toString();
    if (i.isEmpty && sid.isNotEmpty) {
      final q = await Cloud.db.collection('uinfo').where('sid', isEqualTo: sid).limit(1).get();
      if (q.docs.isNotEmpty) i = q.docs.first.data();
    }
  } catch (_) {}
  // Gmail + city come from the server (owner password)
  Map<String, Map<String, dynamic>> priv = {};
  try {
    priv = await PrivInfo.all(Owner.pass);
    i = {...i, ...?priv[(i['uid'] ?? uid).toString()]};
  } catch (_) {}
  try {
    u = (await Cloud.db.collection('users').doc(uid).get()).data() ?? {};
  } catch (_) {}
  // every ID on the same Gmail and on the same phone
  List<Map<String, dynamic>> sameMail = [], samePhone = [];
  try {
    final em = (i['email'] ?? '').toString();
    if (em.isNotEmpty) {
      sameMail = [for (final x in priv.values) if ('${x['email'] ?? ''}'.toLowerCase() == em.toLowerCase()) x];
    }
    final dv = (i['dev'] ?? '').toString();
    if (dv.isNotEmpty) {
      samePhone = (await Cloud.db.collection('uinfo').where('dev', isEqualTo: dv).limit(50).get())
          .docs.map((d) => d.data()).toList();
    }
  } catch (_) {}
  String ids(List<Map<String, dynamic>> l) =>
      l.isEmpty ? '-' : '${l.length}:  ' + l.map((x) => '${x['sid'] ?? '?'} (${x['name'] ?? ''})').join(',  ');
  if (!context.mounted) return;
  String v(dynamic x) => (x ?? '').toString().trim().isEmpty ? '-' : x.toString().trim();
  final place = [i['area'], i['city'], i['district'], i['province'], i['locCountry']]
      .map((x) => (x ?? '').toString().trim())
      .where((x) => x.isNotEmpty)
      .toSet()
      .join(', ');
  final rows = <List<String>>[
    ['Name', v(i['name'] ?? card['name'] ?? u['name'])],
    ['Shown ID', v(i['sid'] ?? card['sid'])],
    ['Inner ID', uid],
    ['Gmail', v(i['email'])],
    ['IDs on this Gmail', ids(sameMail)],
    ['IDs on this phone', ids(samePhone)],
    ['City / area', place.isEmpty ? 'Not shared yet' : place],
    ['City updated', _when(((i['cityAt'] ?? 0) as num).toInt())],
    ['Country (profile)', v(i['country'] ?? u['country'])],
    ['Gender', v(i['gender'] ?? u['gender'])],
    ['Birthday', v(i['birthday'] ?? u['birthday'])],
    ['Phone', v(i['model'])],
    ['Phone ID', v(i['dev'])],
    ['App build', v(i['build'])],
    ['First login', _when((i['first'] ?? 0) as int)],
    ['Last seen', _when((i['seen'] ?? 0) as int)],
  ];
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF101826),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('User info (only you see this)',
              style: TextStyle(color: Color(0xFFFFD54F), fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final r in rows)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(r[0], style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  subtitle: Text(r[1],
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  trailing: IconButton(
                    icon: const Icon(Icons.copy_rounded, color: Colors.white38, size: 18),
                    onPressed: () => Clipboard.setData(ClipboardData(text: r[1])),
                  ),
                ),
            ]),
          ),
          if ((i['email'] ?? '').toString().isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.mail_rounded),
                label: const Text('Send email to this user'),
                onPressed: () => launchUrl(Uri(scheme: 'mailto', path: i['email'].toString(),
                    queryParameters: {'subject': '$kAppName - about your ID ${v(i['sid'] ?? card['sid'])}'})),
              ),
            ),
          if (i.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('This ID has not opened the newest app yet - details come after they update.',
                  style: TextStyle(color: Colors.white54, fontSize: 12)),
            ),
        ]),
      ),
    ),
  );
}
