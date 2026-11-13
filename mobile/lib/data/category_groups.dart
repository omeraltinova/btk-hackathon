/// Category type grouping — mobile port of `frontend/lib/category-groups.ts`.
///
/// System categories are matched by lowercase Turkish name; user categories
/// follow envelope-management rules (closed envelopes excluded from pickers).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';
import 'services.dart';
import 'session.dart';

const _incomeNames = {
  'maaş',
  'harçlık',
  'staj',
  'hediye',
  'freelance',
  'faiz geliri',
  'diğer gelir',
};

const _expenseNames = {
  'market',
  'fatura',
  'ulaşım',
  'kira',
  'eğitim',
  'sağlık',
  'eğlence',
  'giyim',
  'yemek',
  'akaryakıt',
  'telekom',
  'ev',
  'bakım',
  'birikim',
  'diğer',
};

String trLower(String value) => value
    .replaceAll('İ', 'i')
    .replaceAll('I', 'ı')
    .toLowerCase();

/// Categories available for the given transaction type in pickers.
List<Category> categoriesForType(List<Category> categories, String type) {
  final result = <Category>[];
  for (final category in categories) {
    final name = trLower(category.name);
    if (category.userId == null) {
      // System defaults: matched by name + type.
      final isIncome = _incomeNames.contains(name);
      final isExpense = _expenseNames.contains(name);
      if (type == 'income' && isIncome) result.add(category);
      if (type == 'expense' && isExpense) result.add(category);
      continue;
    }
    // User categories.
    final budget = category.budgetMonthly;
    final isEnvelopeManaged = budget != null;
    final budgetKurus = int.tryParse(budget?.replaceAll(',', '.') ?? '') ?? 0;
    final closed = budgetKurus <= 0;
    if (type == 'income') {
      // Income-side user categories: skip envelope-managed (those track
      // expense limits) and skip expense-reserved names.
      if (isEnvelopeManaged) continue;
      if (_expenseNames.contains(name)) continue;
      result.add(category);
    } else {
      if (isEnvelopeManaged && closed) continue;
      if (_incomeNames.contains(name)) continue;
      result.add(category);
    }
  }
  result.sort((a, b) {
    final aCustom = a.userId != null ? 1 : 0;
    final bCustom = b.userId != null ? 1 : 0;
    if (aCustom != bCustom) return aCustom.compareTo(bCustom);
    return a.name.compareTo(b.name);
  });
  return result;
}

/// Returns true when the (system) category name is reserved for the other
/// transaction type — used for the cross-type validation message.
bool isReservedForOtherType(String name, String type) {
  final lower = trLower(name);
  if (type == 'income') return _expenseNames.contains(lower);
  return _incomeNames.contains(lower);
}

final categoriesProvider = FutureProvider.autoDispose<List<Category>>((ref) async {
  final service = ref.watch(categoryServiceProvider);
  final userId = ref.watch(sessionUserIdProvider);
  if (userId == null) return [];
  return service.list();
});

final sessionUserIdProvider = Provider<String?>((ref) {
  final session = ref.watch(sessionProvider);
  return session.isLoggedIn ? session.effectiveUser.id : null;
});
