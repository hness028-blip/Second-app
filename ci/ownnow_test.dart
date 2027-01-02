// A name or picture changed by the app owner shows at once, on every old copy of the person (owner 2 Jan).
import 'package:flutter_test/flutter_test.dart';
import 'package:second/famcontrol.dart';
import 'package:second/ownnow.dart';

void main() {
  Map<String, dynamic> p(String name, String pic) => {'sid': '200300', 'name': name, 'pic': pic};
  (Object?, Object?) show(Map<String, dynamic> d, Object? own) {
    final x = OwnNow.put(d, own);
    return (x['name'], x['pic']);
  }

  test('old copies show the new name and picture, what they pick later stays theirs', () {
    final own = OwnNow.next(null, at: 5, name: 'Acha', pic: 'NEW', oldNames: ['Ganda', 'Ganda'], oldPics: ['OLD', '']);
    expect(show(p('Ganda', 'OLD'), own), ('Acha', 'NEW')); // a mic or a list with the old ones
    expect(show(p('User200300', ''), own), ('Acha', 'NEW')); // an old app wiped them
    expect(show(p('Meri Pasand', 'MINE'), own), ('Meri Pasand', 'MINE'));
    expect(show({...p('User200300', 'OLD'), 'sid': '9'}, own), ('User200300', 'NEW')); // somebody else's wiped name is not meant
    final done = {...own, 'done': true};
    expect(show(p('Ganda', 'OLD'), done), ('Acha', 'NEW'));
    expect(show(p('User200300', ''), done), ('User200300', '')); // their phone knows the change: now it is their own wish
    expect(show(p('Ganda', 'OLD'), null), ('Ganda', 'OLD'));
  });

  test('one change after the other', () {
    var own = OwnNow.next(null, at: 1, name: 'B', oldNames: ['A']);
    expect(show(p('A', 'OLD'), own), ('B', 'OLD')); // only the name was changed
    own = OwnNow.next(own, at: 2, pic: '', oldPics: ['OLD']);
    expect(show(p('A', 'OLD'), own), ('B', ''));
    own = OwnNow.next(own, at: 3, name: 'C', oldNames: ['B']);
    expect((show(p('A', 'x'), own), show(p('B', 'x'), own)), (('C', 'x'), ('C', 'x')));
    own = OwnNow.next(own, at: 4, name: 'A', oldNames: ['C']); // he allows the old one again
    expect((show(p('A', 'x'), own), show(p('C', 'x'), own)), (('A', 'x'), ('A', 'x')));
    expect((own['pw'] as List).single, FamCut.mark('OLD'));
  });
}
