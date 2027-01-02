// The owner's name "Shut Up" and his ID 143 belong to him alone (owner 25 Dec): what anybody else writes turns into stars,
// and so does the word "official" (owner 31 Dec).
// When somebody writes them - or "official" - in a public place (room chat, live comments, room / family / own name ...),
// (in any font or look-alike letters too, owner 2 Jan: Plain below), the owner gets a message in his chat "Alerts". Private messages only get the stars: nothing of them is sent to anybody.
import 'dart:async';

import 'cloud.dart';
import 'dm.dart' show sendPmAs;
import 'plainletters.dart';
import 'state.dart';

const kAlertId = 'ALERTS';
const kAlertName = 'Alerts';

/// A text in plain letters, and where each of them stood in the text as it was written.
class Plain {
  final String text;
  final List<int> from, to; // for every letter of [text]: its place in the written one
  const Plain._(this.text, this.from, this.to);

  static final Map<int, String> _map = {
    for (final e in kPlainLetters.entries)
      for (final r in e.value.runes) r: e.key,
  };

  /// signs that only sit on or between letters and cannot be seen as a letter of their own
  static bool _nothing(int c) =>
      (c >= 0x300 && c <= 0x36f) || (c >= 0x483 && c <= 0x489) || (c >= 0x1ab0 && c <= 0x1aff) || (c >= 0x1dc0 && c <= 0x1dff) || (c >= 0x20d0 && c <= 0x20ff) ||
      (c >= 0xfe00 && c <= 0xfe0f) || (c >= 0xfe20 && c <= 0xfe2f) || c == 0x640 || (c >= 0x64b && c <= 0x652) || c == 0x34f || c == 0x115f || c == 0x1160 || c == 0x3164 || c == 0xffa0;

  static String _one(int c) {
    if (c < 0xa0) return String.fromCharCode(c);
    String abc(int n) => String.fromCharCode(97 + n);
    if (c >= 0x1d400 && c <= 0x1d6a3) return abc((c - 0x1d400) % 26); // bold, script, gothic, double, mono ...
    if (c >= 0x1d7ce && c <= 0x1d7ff) return '${(c - 0x1d7ce) % 10}';
    for (final a in const [0x1f110, 0x1f130, 0x1f150, 0x1f170, 0x1f1e6]) {
      if (c >= a && c < a + 26) return abc(c - a); // letters in boxes and circles, flag letters
    }
    if (c == 0x1f199) return 'up'; // the UP! button
    if (c >= 0x1fbf0 && c <= 0x1fbf9) return '${c - 0x1fbf0}';
    return _map[c] ?? String.fromCharCode(c);
  }

  factory Plain(String t) {
    final b = StringBuffer(), from = <int>[], to = <int>[];
    var at = 0;
    for (final c in t.runes) {
      final n = c > 0xffff ? 2 : 1;
      if (_nothing(c)) {
        if (to.isNotEmpty) to.last = at + n; // belongs to the letter before it
      } else {
        final s = _one(c);
        b.write(s);
        for (var i = 0; i < s.length; i++) {
          // a sign that stays itself keeps its halves; a letter stands for the whole sign
          from.add(s.length == n && n == 2 && c != 0x1f199 ? at + i : at);
          to.add(s.length == n && n == 2 && c != 0x1f199 ? at + i + 1 : at + n);
        }
      }
      at += n;
    }
    return Plain._(b.toString(), from, to);
  }
}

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

  /// written upside down (dn ʇnɥs): needs the turned t or h, else it is no such thing
  static final _flipped = RegExp('[dԀp]$_s[nuՈ]$_sʇ$_s[nuՈ]$_s[ɥh]$_s[sS]|[dԀp]$_s[nuՈ]${_s}t$_s[nuՈ]$_sɥ$_s[sS]', unicode: true);

  /// the short form of his name (owner 2 Jan): nothing else written but Shut / Sut ...
  static final _alone = RegExp('^[^\\p{L}@]*?((?:[s\$5]+${_s}h+$_s[uv]+|[s\$5]+${_s}u+)${_s}t+|[शस]$_sट[्]?|شٹ)[^\\p{L}]*\$', caseSensitive: false, unicode: true);

  /// ... or Shut as a word of its own ("Shut bhai kahan hai"); "shutter" and the English verb ("shut the door") stay.
  /// Sut counts only alone: in Punjabi it is an ordinary word ("sut de").
  static final _word = RegExp(
      r'(?<![\p{L}@])(?<!\b(?:is|are|was|were|be|been|get|got|keep|kept|stay|door|doors|eyes|eye|mouth|shop|shops|slam|slammed|i|you|we|they|he|she|to|please|just|half|not)\s+)'
      r'[s$5]+h+[uv]+t+(?!\p{L})'
      r"(?!['’]?\s+(?:the|a|down|it|off|out|in|your|ur|my|his|her|our|their|this|that|these|those|them|him|me|us|door|doors|eyes|window|windows|mouth|away|tight|now|with|for|and|by|at|on|when|because)\b)",
      caseSensitive: false, unicode: true);

  /// where the short form stands in the plain text
  static Iterable<(int, int)> _short(String plain) {
    final m = _alone.firstMatch(plain);
    if (m != null) {
      final at = plain.indexOf(m[1]!);
      return [(at, at + m[1]!.length)];
    }
    return [for (final w in _word.allMatches(plain)) (w.start, w.end)];
  }

  static bool _hasId(String plain) => _id.allMatches(plain).any((m) => !_price.hasMatch(m[0]!));
  static bool hasMine(String t) {
    if (_name.hasMatch(t) || _flipped.hasMatch(t)) return true;
    final p = Plain(t).text;
    return _name.hasMatch(p) || _hasId(p) || _short(p).isNotEmpty;
  }

  static bool hasOfficial(String t) => _official.allMatches(Plain(t).text).any((m) => _isOff(m[0]!));

  /// the text the way everybody sees it
  static String stars(String t) {
    if (Me.isOwner || t.isEmpty) return t;
    final p = Plain(t), cut = <(int, int, int)>[]; // from, to, how many stars
    void add(Match m, int n) => cut.add((p.from[m.start], p.to[m.end - 1], n));
    for (final m in [..._name.allMatches(t), ..._flipped.allMatches(t)]) {
      cut.add((m.start, m.end, m[0]!.length.clamp(3, 10).toInt()));
    }
    for (final m in _name.allMatches(p.text)) {
      add(m, m[0]!.length.clamp(3, 10).toInt());
    }
    for (final w in _short(p.text)) {
      cut.add((p.from[w.$1], p.to[w.$2 - 1], (w.$2 - w.$1).clamp(3, 10).toInt()));
    }
    for (final m in _id.allMatches(p.text)) {
      if (!_price.hasMatch(m[0]!)) add(m, 3);
    }
    for (final m in _official.allMatches(p.text)) {
      if (_isOff(m[0]!)) add(m, m[0]!.length.clamp(3, 10).toInt());
    }
    if (cut.isEmpty) return t;
    cut.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : b.$2.compareTo(a.$2));
    final b = StringBuffer();
    var at = 0;
    for (final c in cut) {
      if (c.$1 < at) continue; // already under the stars before it
      b.write(t.substring(at, c.$1));
      b.write('*' * c.$3);
      at = c.$2;
    }
    b.write(t.substring(at));
    return b.toString();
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
