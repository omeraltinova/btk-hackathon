import 'auth_models.dart';
import 'json_readers.dart';

/// A family profile as returned by `GET /api/family` (AuthUser plus timestamps).
class FamilyMember {
  const FamilyMember({required this.user, required this.createdAt, required this.updatedAt});

  factory FamilyMember.fromJson(JsonMap json) => FamilyMember(
    user: AuthUser.fromJson(json),
    createdAt: readDateTime(json, 'created_at'),
    updatedAt: readDateTime(json, 'updated_at'),
  );

  final AuthUser user;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class FamilyMemberCategoryBreakdown {
  const FamilyMemberCategoryBreakdown({
    required this.categoryName,
    required this.amount,
    required this.sharePercent,
    this.categoryId,
  });

  factory FamilyMemberCategoryBreakdown.fromJson(JsonMap json) => FamilyMemberCategoryBreakdown(
    categoryId: readStringOrNull(json, 'category_id'),
    categoryName: readString(json, 'category_name'),
    amount: readDecimal(json, 'amount'),
    sharePercent: readDecimal(json, 'share_percent'),
  );

  final String? categoryId;
  final String categoryName;
  final String amount;
  final String sharePercent;
}

/// Parent-only finance row per member (`GET /api/family/overview`).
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

  factory FamilyMemberFinance.fromJson(JsonMap json) => FamilyMemberFinance(
    userId: readString(json, 'user_id'),
    name: readString(json, 'name'),
    role: readString(json, 'role', 'child'),
    birthDate: readStringOrNull(json, 'birth_date'),
    age: readIntOrNull(json, 'age'),
    ageStatus: readStringOrNull(json, 'age_status'),
    income: readDecimal(json, 'income'),
    expense: readDecimal(json, 'expense'),
    balance: readDecimal(json, 'balance'),
    expenseSharePercent: readDecimal(json, 'expense_share_percent'),
    recurringMonthly: readDecimal(json, 'recurring_monthly'),
    recurringCount: readInt(json, 'recurring_count'),
    transactionCount: readInt(json, 'transaction_count'),
    receiptTransactionCount: readInt(json, 'receipt_transaction_count'),
    latestTransactionAt: readDateTimeOrNull(json, 'latest_transaction_at'),
    latestTransactionMerchant: readStringOrNull(json, 'latest_transaction_merchant'),
    latestTransactionAmount: readDecimalOrNull(json, 'latest_transaction_amount'),
    latestTransactionType: readStringOrNull(json, 'latest_transaction_type'),
    categoryBreakdown: readJsonList(
      json,
      'category_breakdown',
    ).map(FamilyMemberCategoryBreakdown.fromJson).toList(growable: false),
  );

  final String userId;
  final String name;

  /// `parent` or `child`.
  final String role;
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
  final DateTime? latestTransactionAt;
  final String? latestTransactionMerchant;
  final String? latestTransactionAmount;
  final String? latestTransactionType;
  final List<FamilyMemberCategoryBreakdown> categoryBreakdown;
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

  factory FamilyOverview.fromJson(JsonMap json) => FamilyOverview(
    periodStart: readString(json, 'period_start'),
    periodEnd: readString(json, 'period_end'),
    totalIncome: readDecimal(json, 'total_income'),
    totalExpense: readDecimal(json, 'total_expense'),
    totalBalance: readDecimal(json, 'total_balance'),
    totalRecurringMonthly: readDecimal(json, 'total_recurring_monthly'),
    members: readJsonList(
      json,
      'members',
    ).map(FamilyMemberFinance.fromJson).toList(growable: false),
  );

  final String periodStart;
  final String periodEnd;
  final String totalIncome;
  final String totalExpense;
  final String totalBalance;
  final String totalRecurringMonthly;
  final List<FamilyMemberFinance> members;
}

/// Body of `POST /api/family/children`.
class ChildCreateInput {
  const ChildCreateInput({required this.name, required this.birthDate, required this.financeLevel});

  final String name;

  /// `yyyy-MM-dd`.
  final String birthDate;
  final String financeLevel;

  JsonMap toJson() => <String, dynamic>{
    'name': name,
    'birth_date': birthDate,
    'finance_level': financeLevel,
  };
}

/// Body of `PATCH /api/family/children/{id}`. Only non-null fields are sent.
class ChildUpdateInput {
  const ChildUpdateInput({this.name, this.birthDate, this.financeLevel});

  final String? name;
  final String? birthDate;
  final String? financeLevel;

  JsonMap toJson() => <String, dynamic>{
    if (name != null) 'name': name,
    if (birthDate != null) 'birth_date': birthDate,
    if (financeLevel != null) 'finance_level': financeLevel,
  };
}
