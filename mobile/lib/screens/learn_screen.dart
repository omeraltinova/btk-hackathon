// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/content.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';

class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});
  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  Lesson? _selected;
  int? _picked;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      LedgerSheet(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (_selected == null) ...[
            const StampChip(label: 'Finans Okulu'),
            const SizedBox(height: 12),
            Text('Finans Okulu', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 6),
            const Text('Kısa dersler ve haftalık mini quiz. Yatırım tavsiyesi vermez, eğitim amaçlıdır.'),
          ] else ...[
            Text(_selected!.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(_selected!.body),
            const SizedBox(height: 8),
            Text('Örnek: ${_selected!.example}'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _lessonToChat(context),
              icon: const Icon(Icons.chat),
              label: const Text('Koçla derinleş'),
            ),
            TextButton(onPressed: () => setState(() => _selected = null), child: const Text('Dersler')),
          ],
        ]),
      ),
      const SizedBox(height: 16),
      if (_selected == null) ...[
        Text('Dersler', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final l in lessons)
          Card(
            child: ListTile(title: Text(l.title), subtitle: Text(l.level), onTap: () => setState(() => _selected = l)),
          ),
        const SizedBox(height: 16),
        Text('Özel ders', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => _customSheet(context),
          icon: const Icon(Icons.edit),
          label: const Text('Özel ders iste'),
        ),
      ],
      const SizedBox(height: 16),
      Text('Haftalık mini quiz', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 8),
      for (int i = 0; i < weeklyQuiz.length; i++)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(weeklyQuiz[i].question),
              for (int j = 0; j < weeklyQuiz[i].options.length; j++)
                RadioListTile<int>(
                  value: j,
                  groupValue: _picked == i ? j : null,
                  title: Text(weeklyQuiz[i].options[j]),
                  onChanged: (_) => setState(() => _picked = i),
                ),
            ]),
          ),
        ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () {
          int score = 0;
          if (_picked != null && _picked == weeklyQuiz[0].answerIndex) score++;
          showTurkishSnack(context, 'Quiz skoru: $score (eğitim amaçlıdır)');
        },
        child: const Text('Quizi bitir'),
      ),
    ]);
  }

  Future<void> _lessonToChat(BuildContext context) async {
    if (_selected == null) return;
    // Navigation to chat is handled by parent shell tab; here we just show prompt preview.
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(lessonPrompt(_selected!)), const SizedBox(height: 12), const Text('Sohbet sekmesinden bu soruyu gönderebilirsin.')])),
    );
  }

  Future<void> _customSheet(BuildContext context) async {
    final topic = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Özel ders'),
          const SizedBox(height: 12),
          TextField(controller: topic, decoration: const InputDecoration(labelText: 'Konu (örn. faiz, kumbara)')),
          const SizedBox(height: 12),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Sohbetten iste')),
        ]),
      ),
    );
  }
}
