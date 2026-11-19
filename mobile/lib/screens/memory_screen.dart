import 'package:flutter/material.dart';

import '../core/api_service.dart';
import '../core/models.dart';
import '../widgets/common.dart';

class MemoryScreen extends StatelessWidget {
  const MemoryScreen({super.key, required this.api});
  final ApiService api;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Koç hafızası')),
      body: FutureBuilder<List<MemoryEntry>>(
        future: api.memories(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          if (snap.hasError) return const ErrorView(message: 'Hafıza kayıtları yüklenemedi.');
          final items = snap.data ?? [];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text('Koç senin için neleri hatırlıyor?', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (items.isEmpty) const EmptyView(title: 'Henüz kayıt yok', body: 'Sohbette “bunu hatırla” dersen burada görünecek.'),
            for (final m in items)
              Card(
                child: ListTile(
                  title: Text(m.key),
                  subtitle: Text(m.value),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () async {
                      await api.deleteMemory(m.key);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
