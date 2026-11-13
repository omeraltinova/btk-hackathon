import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';

const List<Category> _categories = <Category>[
  Category(id: 'c-market', name: 'Market'),
  Category(id: 'c-maas', name: 'Maaş'),
  Category(id: 'c-ozel', name: 'Hobi', userId: 'u-1'),
];

List<String?> _labels(List<DropdownMenuItem<String?>> items) =>
    items.map((item) => (item.child as Text).data).toList(growable: false);

void main() {
  test('receipts list every category, income ones included, after Kategori seçme', () {
    final menu = allCategoryMenuItems(categories: _categories, selectedId: null);

    expect(_labels(menu.items), <String?>['Kategori seçme', 'Market', 'Maaş', 'Hobi · özel']);
    expect(menu.value, isNull);
  });

  test('a receipt keeps the income category it was filed under', () {
    final menu = allCategoryMenuItems(categories: _categories, selectedId: 'c-maas');

    expect(menu.value, 'c-maas');
  });

  test('the transaction forms still list only the type they save', () {
    final menu = categoryMenuItems(categories: _categories, type: 'expense', selectedId: null);

    expect(_labels(menu.items), isNot(contains('Maaş')));
    expect(_labels(menu.items), contains('Market'));
  });
}
