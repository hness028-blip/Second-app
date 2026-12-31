// Owner 28 + 31 Dec: a post sees and gives only the posts below it - checked for every post.
import 'package:flutter_test/flutter_test.dart';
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
}
