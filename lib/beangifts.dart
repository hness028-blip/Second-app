// Beans gifts (owner 25 Dec): gifts paid with Beans. They play in the room like any gift, but the person who gets them receives
// NOTHING of worth: no diamonds, salary, level, charm, room total or ranking. Never connect them to Cloud.addEarn: Beans are
// won in games, diamonds are paid out in money - that would make the games gambling for money.
import 'fx.dart' show giftByName;
import 'ui.dart';

/// gift name (must exist in kGifts) -> price in Beans
const _kBeanPrice = {
  'Rose Bloom': 100,
  'Love Rose': 100,
  'Heart Burst': 200,
  'Love Heart': 200,
  'Teddy Hug': 500,
  'Little Yacht': 1000,
  'Heart Wings': 1500,
  'Lion Cub': 2000,
  'Baby Dragon': 3000,
  'Beating Hearts': 5000,
  'Silver Yacht': 10000,
  'Golden Lion': 15000,
  'Fire Dragon': 20000,
};

final List<Gift> kBeanGifts = [
  for (final n in _kBeanPrice.keys)
    if (kGifts.any((g) => g.name == n)) giftByName(n)
];

int beanPrice(Gift g) => _kBeanPrice[g.name] ?? 0;
