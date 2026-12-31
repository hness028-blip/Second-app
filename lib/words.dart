// The owner's name "Shut Up" and his ID 143 belong to him alone (owner 25 Dec): what anybody else writes turns into stars,
// and so does the word "official" (owner 31 Dec).
// When somebody writes them - or "official" - in a public place (room chat, live comments, room / family / own name ...),
// the owner gets a message in his chat "Alerts". Private messages only get the stars: nothing of them is sent to anybody.
import 'dart:async';

import 'cloud.dart';
import 'dm.dart' show sendPmAs;
import 'state.dart';

const kAlertId = 'ALERTS';
const kAlertName = 'Alerts';

class Words {
  static const _s = r'[\s\p{P}\p{S}\p{Cf}_]*'; // spaces, dots, dashes, emojis between the letters make no difference

  static final _name = RegExp(
      '(?<!@)(?:'
      '[s\$5]+${_s}h+${_s}[uv]+${_s}t+${_s}[uv]+${_s}p+' // shut up, SHUTUP, sh.ut up, $hut up
      '|[शस]${_s}ट$_s[्]?$_s[अआा]?${_s}प' // Hindi
      '|ش$_sٹ$_s[اآ]?$_sپ' // Urdu
      ')',
      caseSensitive: false, unicode: true);

  /// 143 alone; 1430, 5143, 1,143, 143,000, 1.43, 143K stay
  static final _id = RegExp(r'(?<![0-9०-९۰-۹٠-٩])(?<![0-9][.,])[1१۱١][\s\-_*.]*[4४۴٤][\s\-_*.]*[3३۳٣](?![0-9०-९۰-۹٠-٩])(?![.,][0-9])(?!\s?[kKmM]\b)', unicode: true);
  static final _price = RegExp(r'^[1१۱١]\.[4४۴٤]'); // 1.43 is a number, not the ID

  static final _official = RegExp('o+${_s}f+$_s(?:f+$_s)?i+${_s}[cs]h?${_s}i*$_s[ae]+${_s}l+|[ऑआओ]$_s[फ]़?${_s}[िी]?${_s}[शस]${_s}[िी]?$_s[यअ]?${_s}ल|آ$_sف$_s[یي]?$_sش$_s[یي]?${_s}ل', caseSensitive: false, unicode: true);

  // "official" with spaces or signs inside counts only when all its letters are there: "office le jao", "off, I call" stay
  static final _offFull = RegExp(r'^(?:o+f+i+[cs]h?i+[ae]+l+|[ऑआओ]फ़?[िी]?[शस][िी][यअ]?ल|آف[یي]?ش[یي]?ل)$', caseSensitive: false, unicode: true);
  static final _gap = RegExp(r'[\s\p{P}\p{S}\p{Cf}_]+', unicode: true);
  static bool _isOff(String m) => !_gap.hasMatch(m) || _offFull.hasMatch(m.replaceAll(_gap, ''));

  static bool _hasId(String t) => _id.allMatches(t).any((m) => !_price.hasMatch(m[0]!));
  static bool hasMine(String t) => _name.hasMatch(t) || _hasId(t);
  static bool hasOfficial(String t) => _official.allMatches(t).any((m) => _isOff(m[0]!));

  /// the text the way everybody sees it
  static String stars(String t) {
    if (Me.isOwner || t.isEmpty) return t;
    return t
        .replaceAllMapped(_name, (m) => '*' * m[0]!.length.clamp(3, 10).toInt())
        .replaceAllMapped(_id, (m) => _price.hasMatch(m[0]!) ? m[0]! : '***')
        .replaceAllMapped(_official, (m) => _isOff(m[0]!) ? '*' * m[0]!.length.clamp(3, 10).toInt() : m[0]!);
  }

  static String _last = '';
  static DateTime _at = DateTime(2000);

  /// something written where everybody can read it: stars, and the owner is told
  static String open(String t, {required String where}) {
    if (Me.isOwner || t.isEmpty) return t;
    final mine = hasMine(t);
    if (mine || hasOfficial(t)) tell(t, where: where, what: mine ? 'your name / ID' : 'the word "official"');
    return stars(t);
  }

  static void tell(String t, {required String where, required String what}) {
    if (Me.isOwner || Cloud.user == null) return;
    final now = DateTime.now();
    if (t == _last && now.difference(_at).inSeconds < 60) return; // the same line again and again: told once a minute
    _last = t;
    _at = now;
    unawaited(sendPmAs(kAlertId, kAlertName, '143', '',
            '${Me.name} (ID ${Me.shownId}) wrote $what\n$where\n\n"${t.length > 300 ? t.substring(0, 300) : t}"')
        .catchError((_) {}));
  }
}
