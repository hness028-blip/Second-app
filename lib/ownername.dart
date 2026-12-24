// The app owner's name belongs to him alone (owner 23 Dec): whatever name he sets, nobody else can take it - and when
// he changes it, the old one is free again. He himself can always take any name. "SHUT UP" stays reserved for good.
import 'package:cloud_firestore/cloud_firestore.dart';

import 'cloud.dart';
import 'state.dart';

class OwnerName {
  static String _now = '';

  /// letters of every alphabet only: spaces, dots, numbers, emojis and big / small letters make no difference
  static String _key(String n) => n.toLowerCase().replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');

  static bool _same(String n) {
    final k = _key(n);
    if (k.isEmpty) return false;
    return k.replaceAll(RegExp(r'[^a-z]'), '').contains('shutup') || (_now.isNotEmpty && k == _key(_now));
  }

  /// asks for the owner's newest name first; without internet the last known one counts
  static Future<bool> taken(String n) async {
    if (Me.isOwner) return false;
    try {
      final d = await Cloud.db.collection('pub').doc('143').get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 6));
      final v = (d.data()?['name'] ?? '').toString();
      if (v.isNotEmpty) _now = v;
    } catch (_) {}
    return _same(n);
  }
}
