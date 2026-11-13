/// A quick birikim template. [amount] is whole lira, prefilled as the web does.
class GoalTemplate {
  const GoalTemplate({required this.title, required this.amount, required this.label});

  final String title;
  final String amount;
  final String label;
}

const List<GoalTemplate> adultGoalTemplates = <GoalTemplate>[
  GoalTemplate(title: 'Bayram parası', amount: '1000', label: 'Bayram parası — 1.000 ₺'),
  GoalTemplate(title: 'Diş parası', amount: '500', label: 'Diş parası — 500 ₺'),
  GoalTemplate(title: 'Yeni okul', amount: '2500', label: 'Yeni okul — 2.500 ₺'),
  GoalTemplate(
    title: 'Doğum günü hediyesi',
    amount: '750',
    label: 'Doğum günü hediyesi — 750 ₺',
  ),
  GoalTemplate(title: 'Acil durum', amount: '5000', label: 'Acil durum — 5.000 ₺'),
];

const List<GoalTemplate> kidGoalTemplates = <GoalTemplate>[
  GoalTemplate(title: 'Kumbara', amount: '200', label: 'Kumbara — 200 ₺'),
  GoalTemplate(title: 'Bayram param', amount: '300', label: 'Bayram param — 300 ₺'),
  GoalTemplate(title: 'Oyuncak', amount: '500', label: 'Oyuncak — 500 ₺'),
  GoalTemplate(title: 'Dondurma bütçem', amount: '100', label: 'Dondurma bütçem — 100 ₺'),
];
