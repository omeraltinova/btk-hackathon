/// Which side of the ledger the screen shows. [apiValue] is the `type` the API uses.
enum IncomeExpenseType {
  expense('expense'),
  income('income');

  const IncomeExpenseType(this.apiValue);

  final String apiValue;
}
