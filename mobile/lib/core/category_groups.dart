import '../data/models/transaction.dart';

/// Category ↔ transaction-type matching, mirroring `frontend/lib/category-groups.ts`.
class CategoryGroups {
  CategoryGroups._();

  static const Set<String> _incomeNames = {
    'maaş', 'harçlık', 'staj', 'hediye', 'freelance', 'faiz geliri', 'diğer gelir',
  };

  static const Set<String> _expenseNames = {
    'market', 'fatura', 'ulaşım', 'kira', 'eğitim', 'sağlık', 'eğlence',
    'giyim', 'yemek', 'akaryakıt', 'telekom', 'ev', 'bakım', 'birikim', 'diğer',
  };

  static String _normalize(String name) => name.trim().toLowerCase();

  static bool _envelopeBudgetIsOpen(Category category) {
    final String? raw = category.budgetMonthly;
    if (raw == null) return false;
    final String normalized =
        raw.contains(',') ? raw.replaceAll('.', '').replaceAll(',', '.') : raw;
    final double? parsed = double.tryParse(normalized);
    return parsed != null && parsed > 0;
  }

  static bool matchesType(Category category, TransactionType type) {
    final String name = _normalize(category.name);
    if (category.userId != null) {
      final bool envelopeManaged = category.budgetMonthly != null;
      if (envelopeManaged && !_envelopeBudgetIsOpen(category)) return false;
      if (type == TransactionType.income) {
        return !envelopeManaged && !_expenseNames.contains(name);
      }
      return !_incomeNames.contains(name) || _expenseNames.contains(name);
    }
    return type == TransactionType.income
        ? _incomeNames.contains(name)
        : _expenseNames.contains(name);
  }

  static List<Category> forType(List<Category> categories, TransactionType type) =>
      categories.where((c) => matchesType(c, type)).toList();

  static bool hasForType(List<Category> categories, String categoryId, TransactionType type) =>
      forType(categories, type).any((c) => c.id == categoryId);
}
