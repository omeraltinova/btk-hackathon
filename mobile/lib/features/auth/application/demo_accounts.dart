import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/auth_models.dart';

/// Demo accounts for the login picker (`GET /api/auth/demo-accounts`, no token).
/// Auto-disposed, so each visit to the login screen fetches the list again.
final demoAccountsProvider = FutureProvider.autoDispose<List<DemoAccount>>(
  (ref) => ref.watch(authRepositoryProvider).demoAccounts(),
);

/// Sections of the demo picker, in the order the web login shows them.
enum DemoAccountGroupKind { parent, minorChild, adultChild, individual }

class DemoAccountGroup {
  const DemoAccountGroup({required this.kind, required this.accounts});

  final DemoAccountGroupKind kind;
  final List<DemoAccount> accounts;
}

/// Same grouping as `frontend/components/auth/login-form.tsx`: parents, minor
/// children, adult children, then individual accounts. The API order is kept
/// inside each group.
List<DemoAccountGroup> groupDemoAccounts(List<DemoAccount> accounts) {
  final byKind = <DemoAccountGroupKind, List<DemoAccount>>{};
  for (final account in accounts) {
    byKind.putIfAbsent(_kindOf(account), () => <DemoAccount>[]).add(account);
  }
  return <DemoAccountGroup>[
    for (final kind in DemoAccountGroupKind.values)
      if (byKind[kind] case final group?) DemoAccountGroup(kind: kind, accounts: group),
  ];
}

DemoAccountGroupKind _kindOf(DemoAccount account) => switch (account.role) {
  'parent' => DemoAccountGroupKind.parent,
  'child' when account.isMinor => DemoAccountGroupKind.minorChild,
  'child' => DemoAccountGroupKind.adultChild,
  _ => DemoAccountGroupKind.individual,
};
