import 'auth.dart';
import 'json.dart';

class FamilyMember {
  const FamilyMember({required this.user, this.createdAt, this.updatedAt});

  final AuthUser user;
  final String? createdAt;
  final String? updatedAt;

  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
    user: AuthUser.fromJson(json),
    createdAt: asStringOrNull(json['created_at']),
    updatedAt: asStringOrNull(json['updated_at']),
  );
}

class FamilyCategoryBreakdown {
  const FamilyCategoryBreakdown({
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
    this.categoryId,
  });

  final String categoryName;
  final String amount;
  final String sharePercent;
  final String? categoryId;

  factory FamilyCategoryBreakdown.fromJson(Map<String, dynamic> json) =>
      FamilyCategoryBreakdown(
        categoryName: asString(json['category_name'], fallback: 'Diğer'),
        amount: asString(json['amount'], fallback: '0'),
        sharePercent: asString(json['share_percent'], fallback: '0'),
        categoryId: asStringOrNull(json['category_id']),
      );
}

class FamilyMemberFinance {
  const FamilyMemberFinance({
    required this.userId,
    required this.name,
    required this.role,
    required this.income,
    required this.expense,
    required this.balance,
    required this.expenseSharePercent,
    required this.recurringMonthly,
    required this.recurringCount,
    required this.transactionCount,
    required this.receiptTransactionCount,
    required this.categoryBreakdown,
    this.birthDate,
    this.age,
    this.ageStatus,
    this.latestTransactionAt,
    this.latestTransactionMerchant,
    this.latestTransactionAmount,
    this.latestTransactionType,
  });

  final String userId;
  final String name;
  final String role;
  final String income;
  final String expense;
  final String balance;
  final String expenseSharePercent;
  final String recurringMonthly;
  final int recurringCount;
  final int transactionCount;
  final int receiptTransactionCount;
  final List<FamilyCategoryBreakdown> categoryBreakdown;
  final String? birthDate;
  final int? age;
  final String? ageStatus;
  final String? latestTransactionAt;
  final String? latestTransactionMerchant;
  final String? latestTransactionAmount;
  final String? latestTransactionType;

  factory FamilyMemberFinance.fromJson(
    Map<String, dynamic> json,
  ) => FamilyMemberFinance(
    userId: asString(json['user_id']),
    name: asString(json['name']),
    role: asString(json['role'], fallback: 'child'),
    income: asString(json['income'], fallback: '0'),
    expense: asString(json['expense'], fallback: '0'),
    balance: asString(json['balance'], fallback: '0'),
    expenseSharePercent: asString(json['expense_share_percent'], fallback: '0'),
    recurringMonthly: asString(json['recurring_monthly'], fallback: '0'),
    recurringCount: asInt(json['recurring_count']),
    transactionCount: asInt(json['transaction_count']),
    receiptTransactionCount: asInt(json['receipt_transaction_count']),
    categoryBreakdown: asMapList(json['category_breakdown'])
        .map(FamilyCategoryBreakdown.fromJson)
        .toList(growable: false),
    birthDate: asStringOrNull(json['birth_date']),
    age: asIntOrNull(json['age']),
    ageStatus: asStringOrNull(json['age_status']),
    latestTransactionAt: asStringOrNull(json['latest_transaction_at']),
    latestTransactionMerchant: asStringOrNull(
      json['latest_transaction_merchant'],
    ),
    latestTransactionAmount: asStringOrNull(json['latest_transaction_amount']),
    latestTransactionType: asStringOrNull(json['latest_transaction_type']),
  );
}

class FamilyOverview {
  const FamilyOverview({
    required this.periodStart,
    required this.periodEnd,
    required this.totalIncome,
    required this.totalExpense,
    required this.totalBalance,
    required this.totalRecurringMonthly,
    required this.members,
  });

  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;

  factory FamilyOverview.fromJson(Map<String, dynamic> json) => FamilyOverview(
    periodStart: asString(json['period_start']),
    periodEnd: asString(json['period_end']),
    totalIncome: asString(json['total_income'], fallback: '0'),
    totalExpense: asString(json['total_expense'], fallback: '0'),
    totalBalance: asString(json['total_balance'], fallback: '0'),
    totalRecurringMonthly: asString(
      json['total_recurring_monthly'],
      fallback: '0',
    ),
    members: asMapList(json['members'])
        .map(FamilyMemberFinance.fromJson)
        .toList(growable: false),
  );
}

class ChildCreateInput {
  const ChildCreateInput({
    required this.name,
    required this.birthDate,
    required this.financeLevel,
  });

  final String name;
  final String birthDate;
  final String financeLevel;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'birth_date': birthDate,
    'finance_level': financeLevel,
  };
}
