import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/models/finance_models.dart';

// SHARED API (owned by the transactions feature). Opens the edit form for one
// transaction in a bottom sheet. Resolves true when the row was saved or deleted.
Future<bool?> showTransactionEditSheet(BuildContext context, {required Transaction transaction}) {
  return Future<bool?>.value(null);
}
