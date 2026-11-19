import 'package:cuzdan_kocu/models/auth_models.dart';

/// Family members and parent-only household financial overview models.
class FamilyMemberModel extends AuthUser {
  const FamilyMemberModel({
    required super.id,
    required super.email,
    required super.name,
    required super.role,
    required super.financeLevel,
    required super.isDemo,
    required this.createdAt,
    required this.updatedAt,
    super.parentId,
    super.familyId,
    super.birthDate,
    super.age,
    super.ageStatus,
  });

  final String createdAt;
  final String updatedAt;

  factory FamilyMemberModel.fromJson(Map<String, dynamic> json) {
    final base = AuthUser.fromJson(json);
    return FamilyMemberModel(
      id: base.id,
      email: base.email,
      name: base.name,
      role: base.role,
      parentId: base.parentId,
      familyId: base.familyId,
      birthDate: base.birthDate,
      age: base.age,
      ageStatus: base.ageStatus,
      financeLevel: base.financeLevel,
      isDemo: base.isDemo,
      createdAt: (json['created_at'] as String?) ?? '',
      updatedAt: (json['updated_at'] as String?) ?? '',
    );
  }
}

class FamilyMemberCategoryBreakdown {
  const FamilyMemberCategoryBreakdown({
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
    this.categoryId,
  });

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;

  factory FamilyMemberCategoryBreakdown.fromJson(Map<String, dynamic> json) {
    return FamilyMemberCategoryBreakdown(
      categoryId: json['category_id'] as String?,
      categoryName: json['category_name'] as String,
      amount: json['amount'].toString(),
      sharePercent: json['share_percent'].toString(),
    );
  }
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
  final String role; // 'parent' | 'child'
  final String? birthDate;
  final int? age;
  final String? ageStatus;
  final String income;
  final String expense;
  final String balance;
  final String expenseSharePercent;
  final String recurringMonthly;
  final int recurringCount;
  final int transactionCount;
  final int receiptTransactionCount;
  final String? latestTransactionAt;
  final String? latestTransactionMerchant;
  final String? latestTransactionAmount;
  final String? latestTransactionType;
  final List<FamilyMemberCategoryBreakdown> categoryBreakdown;

  factory FamilyMemberFinance.fromJson(Map<String, dynamic> json) {
    return FamilyMemberFinance(
      userId: json['user_id'] as String,
      name: json['name'] as String,
      role: json['role'] as String,
      birthDate: json['birth_date'] as String?,
      age: (json['age'] as num?)?.toInt(),
      ageStatus: json['age_status'] as String?,
      income: json['income'].toString(),
      expense: json['expense'].toString(),
      balance: json['balance'].toString(),
      expenseSharePercent: json['expense_share_percent'].toString(),
      recurringMonthly: json['recurring_monthly'].toString(),
      recurringCount: (json['recurring_count'] as num?)?.toInt() ?? 0,
      transactionCount: (json['transaction_count'] as num?)?.toInt() ?? 0,
      receiptTransactionCount:
          (json['receipt_transaction_count'] as num?)?.toInt() ?? 0,
      latestTransactionAt: json['latest_transaction_at'] as String?,
      latestTransactionMerchant: json['latest_transaction_merchant'] as String?,
      latestTransactionAmount: json['latest_transaction_amount']?.toString(),
      latestTransactionType: json['latest_transaction_type'] as String?,
      categoryBreakdown:
          (json['category_breakdown'] as List<dynamic>? ?? const [])
              .map(
                (e) => FamilyMemberCategoryBreakdown.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(),
    );
  }
}

class FamilyOverviewModel {
  const FamilyOverviewModel({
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

  factory FamilyOverviewModel.fromJson(Map<String, dynamic> json) {
    return FamilyOverviewModel(
      periodStart: json['period_start'] as String,
      periodEnd: json['period_end'] as String,
      totalIncome: json['total_income'].toString(),
      totalExpense: json['total_expense'].toString(),
      totalBalance: json['total_balance'].toString(),
      totalRecurringMonthly: json['total_recurring_monthly'].toString(),
      members: (json['members'] as List<dynamic>? ?? const [])
          .map((e) => FamilyMemberFinance.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
