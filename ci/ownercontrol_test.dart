// The owner's control over what people make (owner 1 Jan): a new name reaches the phone once, a CP ends on both sides.
import 'package:flutter_test/flutter_test.dart';
import 'package:second/ownertools.dart';

void main() {
  test('a CP ends for both: each phone finds a note with its own name', () {
    final l = cpEndNotes('Ali', 'Sara');
    for (final (me, other) in const [('Ali', 'Sara'), ('Sara', 'Ali')]) {
      final cps = {other: 'Couple', 'Omar': 'Brother'};
      l.where((n) => n['to'] == me).forEach((n) => cps.remove(n['from'])); // what cpEnds does
      expect(cps, {'Omar': 'Brother'});
    }
    // two kinds between them: an older app gets no name, or it would end both
    for (final n in cpEndNotes('Ali', 'Sara', ua: 'u1', ub: 'u2', type: 'Couple', last: false)) {
      expect((n['to'], n['type'], n['toUid'] != n['fromUid']), (null, 'Couple', true));
    }
  });
}
