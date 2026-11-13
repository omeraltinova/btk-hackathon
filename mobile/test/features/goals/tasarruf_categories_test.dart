import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/goals/application/goal_categories.dart';

const List<Category> _categories = <Category>[
  Category(id: 'c-maas', name: 'Maaş'),
  Category(id: 'c-market', name: 'Market'),
];

void main() {
  test('a tasarruf goal starts on the first category, income ones included, as on the web', () {
    expect(selectedGoalCategory(_categories, null)?.id, 'c-maas');
  });

  test('the category the user picked stays selected', () {
    expect(selectedGoalCategory(_categories, 'c-market')?.id, 'c-market');
  });

  test('without categories there is nothing to target', () {
    expect(selectedGoalCategory(const <Category>[], null), isNull);
  });
}
