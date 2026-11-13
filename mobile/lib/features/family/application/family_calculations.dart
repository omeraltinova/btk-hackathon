import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/models/family_models.dart';

/// One highlight card: the top member for a metric, or an empty note.
class FamilyHighlight {
  const FamilyHighlight({required this.label, required this.name, required this.detail});

  final String label;
  final String name;
  final String detail;
}

/// Income and expense of one member for the comparison chart, in kuruş (never negative).
class FamilyBarPoint {
  const FamilyBarPoint({required this.name, required this.income, required this.expense});

  final String name;
  final int income;
  final int expense;
}

/// One member's share of the family expense, in kuruş.
class FamilyExpenseSlice {
  const FamilyExpenseSlice({required this.name, required this.amount});

  final String name;
  final int amount;
}

/// Top income, top expense and top saver (largest positive balance), as on the web.
List<FamilyHighlight> buildHighlights(List<FamilyMemberFinance> members) {
  final topIncome = _topMember(members, (member) => Money.fromApi(member.income));
  final topExpense = _topMember(members, (member) => Money.fromApi(member.expense));
  final topSaver = _topMember(members, (member) => Money.fromApi(member.balance));
  return <FamilyHighlight>[
    _highlight('En yüksek gelir', topIncome, topIncome?.income, 'Bu ay gelir kaydı yok.'),
    _highlight('En yüksek gider', topExpense, topExpense?.expense, 'Bu ay gider kaydı yok.'),
    _highlight('En çok biriktiren', topSaver, topSaver?.balance, 'Bu ay pozitif net durum yok.'),
  ];
}

/// Income and expense bars per member. Negative values are clamped to zero, as on the web.
List<FamilyBarPoint> buildBarPoints(List<FamilyMemberFinance> members) => <FamilyBarPoint>[
  for (final member in members)
    FamilyBarPoint(
      name: member.name,
      income: _nonNegative(Money.fromApi(member.income)),
      expense: _nonNegative(Money.fromApi(member.expense)),
    ),
];

/// Pie slices for the members who spent money this month.
List<FamilyExpenseSlice> buildExpenseSlices(List<FamilyBarPoint> bars) => <FamilyExpenseSlice>[
  for (final bar in bars)
    if (bar.expense > 0) FamilyExpenseSlice(name: bar.name, amount: bar.expense),
];

/// Whole years between a `yyyy-MM-dd` birth date and [today], or null when unparseable.
int? ageOn(String birthDate, DateTime today) {
  final born = DateTime.tryParse(birthDate.trim());
  if (born == null) return null;
  var age = today.year - born.year;
  final hadBirthday =
      today.month > born.month || (today.month == born.month && today.day >= born.day);
  if (!hadBirthday) age -= 1;
  return age < 0 ? 0 : age;
}

/// Under-18 birth dates preselect the child finance level; everyone else gets beginner.
String suggestedFinanceLevel(String birthDate, DateTime today) {
  final age = ageOn(birthDate, today);
  return age != null && age < 18 ? 'child' : 'beginner';
}

/// The member with the largest positive amount. The first member wins a tie, which matches
/// the web's stable sort.
FamilyMemberFinance? _topMember(
  List<FamilyMemberFinance> members,
  int Function(FamilyMemberFinance member) amountOf,
) {
  FamilyMemberFinance? top;
  var topAmount = 0;
  for (final member in members) {
    final amount = amountOf(member);
    if (amount > topAmount) {
      top = member;
      topAmount = amount;
    }
  }
  return top;
}

FamilyHighlight _highlight(
  String label,
  FamilyMemberFinance? member,
  String? amount,
  String emptyDetail,
) => FamilyHighlight(
  label: label,
  name: member?.name ?? 'Henüz veri yok',
  detail: amount == null ? emptyDetail : '${Money.formatApi(amount)} / ${lowerTr(label)}',
);

int _nonNegative(int kurus) => kurus < 0 ? 0 : kurus;
