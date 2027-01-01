// Owner 28 + 31 Dec: a post sees and gives only the posts below it - checked for every post.
import 'package:flutter_test/flutter_test.dart';
import 'package:second/famjoin.dart' show famOf;
import 'package:second/notes.dart';
import 'package:second/owner.dart' show kStaffRoles;
import 'package:second/posts.dart' show Posts;
import 'package:second/powers.dart';

/// higher number = higher post
const rank = {
  'CEO': 100, 'Official': 99, 'Co-Owner': 98, 'Super Admin': 90, 'Super Manager': 85, 'Manager': 80, 'Admin': 75, 'Supervisor': 74, 'Moderator': 73, 'CS': 72,
  'Super Reseller': 71, 'Reseller': 70, 'VIP Reseller': 69, 'Sub Reseller': 68,
  'Super BD': 60, 'BD': 50, 'Super Agency': 45, 'Agency': 40, 'Agent': 39, 'Super Host': 20, 'Host': 10,
};

void main() {
  test('every post: never the same post, a higher one, CEO, Co-Owner or Official', () {
    expect(rank.keys.toSet(), kStaffRoles.toSet());
    for (final r in kStaffRoles) {
      // the post alone, and with everything the owner's Approve puts on the ID together with it
      for (final mine in [{r}, Posts.full([r])]) {
        final may = postsBelow(mine);
        for (final x in may) {
          expect(x == 'Host' || rank[x]! < rank[r]!, true, reason: '$mine sees $x');
        }
        expect(may.intersection({'CEO', 'Co-Owner', 'Official'}), isEmpty);
        for (final x in kStaffRoles.where((x) => !may.contains(x))) {
          expect(mayGive(mine, x, const []), isNotEmpty, reason: '$r gives $x');
        }
        // nothing for an ID that has the same or a higher post
        for (final h in kStaffRoles.where((h) => h != 'Host' && rank[h]! >= rank[r]!)) {
          expect(mayGive(mine, 'Host', [h]), isNotEmpty, reason: '$r touches a $h');
        }
      }
    }
  });

  test('Manager: exactly the smaller posts', () {
    expect(postsBelow(['Manager']), {'Super BD', 'BD', 'Super Agency', 'Agency', 'Agent', 'Host'});
    expect(mayGive(['Manager'], 'BD', ['Host']), '');
    expect(postsBelow(['Moderator']), {'Host'});
  });

  test('no post: only the first small posts for himself, nothing for others; an unknown post counts as the smallest', () {
    expect(postsBelow(const []), {'Host', 'Agent', 'Agency', 'BD'});
    expect(postsBelow(const ['']), {'Host', 'Agent', 'Agency', 'BD'});
    expect(postsBelow(const ['Something new']), {'Host'});
    expect(mayGive(const [], 'Host', const []), isNotEmpty);
  });

  test('the message to the owner says who asked for it, and its first line finds the request', () {
    String t({String by = '5', String name = 'Ali'}) =>
        Posts.askText(name: name, id: '5', role: 'Super BD', up: '9', upName: 'Sara', upRoles: const ['Manager'], by: by, byName: 'Omar', note: 'hi');
    expect(t(), contains('Under: Sara (ID 9, Manager)'));
    expect(t(), isNot(contains('Omar')));
    expect(t(by: '7'), contains('Asked by: Omar (ID 7), not by the person'));
    expect(askOf(Sec.posts, t(), '143'), (Ask.post, '5_SuperBD'));
    expect(askOf(Sec.posts, t(name: 'x (ID 8) wants to be Host'), '143'), (Ask.post, '5_SuperBD'), reason: 'a name can not point to another request');
  });

  test('lines with a request, older ones too, and lines without one', () {
    expect(askOf(Sec.posts, 'affi (ID 396418) wants to be Host\nUnder: x (ID 5, BD)\nOpen Me > All staff', '143'), (Ask.post, '396418_Host'));
    expect(askOf(Sec.posts, 'a (ID 5) wants to leave the team of ID 6\n"why"', '143'), (Ask.leave, '5_6'));
    expect(askOf(Sec.posts, 'a (ID 5) should leave the team of ID 6\nAsked by: b (ID 6), not by the person', '143'), (Ask.leave, '5_6'));
    expect(askOf(Sec.family, 'a (ID 5) wants to join your family Lions', '77'), (Ask.family, '5_77'));
    expect(askOf(Sec.family, 'a (ID 5) asked to join the family Lions', '143'), null, reason: 'the owner only sees it');
    expect(askOf(Sec.posts, '✅ Your request is approved: you are Host now.', '5'), null);
    expect(askOf(Sec.coins, 'a (ID 5) wants to be Host', '143'), null);
  });

  test('the family I am in comes only from a yes', () {
    expect(famOf(const [{'st': 'wait'}, {'st': 'no'}, {'st': 'left'}]), null);
    expect(famOf(const [{'st': 'left', 'fam': 'A'}, {'st': 'ok', 'fam': 'B'}])!['fam'], 'B');
  });
}
