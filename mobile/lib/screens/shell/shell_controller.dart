import 'package:flutter/foundation.dart';

/// Cross-tab navigation requests for the app shell.
///
/// Screens inside the `IndexedStack` stay alive; this controller lets the
/// dashboard/drawer ask the shell to switch tabs and open a specific surface
/// (receipt mode, zarf tab, goal detail) without rebuilding the whole tree.
class ShellController extends ChangeNotifier {
  int index = 0;

  String? transactionsMode;
  int transactionsRequest = 0;

  String? goalsTab;
  String? goalId;
  String? envelopeSlug;
  int goalsRequest = 0;

  void openTab(int value) {
    if (index == value) return;
    index = value;
    notifyListeners();
  }

  void openTransactions({String? mode}) {
    transactionsMode = mode;
    transactionsRequest++;
    index = 1;
    notifyListeners();
  }

  void openGoals({String? tab, String? goalId, String? envelopeSlug}) {
    goalsTab = tab;
    this.goalId = goalId;
    this.envelopeSlug = envelopeSlug;
    goalsRequest++;
    index = 3;
    notifyListeners();
  }

  void openChat() {
    index = 2;
    notifyListeners();
  }
}
