import 'package:cuzdan_kocu/core/models/finance_models.dart';

/// The planning request queued for the chat tab by "Koçtan plan iste".
String coachPlanMessage(SavingGoal goal) {
  final goalType = goal.isAccumulation ? 'birikim' : 'tasarruf';
  return '${goal.title} adlı $goalType hedefim için bütçe koçluğu planı çıkar. Yatırım tavsiyesi verme; harcama alışkanlıkları, haftalık takip ve güvenli katkı önerileriyle açıkla.';
}
