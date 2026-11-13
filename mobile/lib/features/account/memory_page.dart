import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

/// Koç hafızası — list and delete the active profile's agent_memory records.
class MemoryPage extends ConsumerStatefulWidget {
  const MemoryPage({super.key});

  @override
  ConsumerState<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends ConsumerState<MemoryPage> {
  List<MemoryEntry> _entries = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries = await ref.read(memoryServiceProvider).list();
      if (mounted) {
        setState(() {
          _entries = entries;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is ApiException ? e.detail : 'Hafıza kayıtları yüklenemedi.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _delete(MemoryEntry entry) async {
    try {
      await ref.read(memoryServiceProvider).delete(entry.key);
      if (mounted) {
        setState(() => _entries.removeWhere((e) => e.key == entry.key));
        showAppToast(context, 'Hafıza kaydı silindi.');
      }
    } catch (e) {
      if (mounted) {
        showAppToast(
            context, e is ApiException ? e.detail : 'Hafıza kaydı silinemedi.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    ref.listen(sessionProvider.select((s) => s.effectiveUser.id),
        (_, __) => _load());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Koç hafızası'),
                    Text(
                      'Koç senin için neleri hatırlıyor?',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Hesap ayarları'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Cüzdan Koçu, senin onayınla bazı bilgileri kalıcı olarak saklayabilir — örneğin bir tasarruf hedefi veya tercih ettiğin kategori. Aşağıdaki listede aktif profilin tüm kayıtları var; istediğini silebilirsin.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.45,
              color: scheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: Text('Hafıza yükleniyor...'))
              : _error != null
                  ? Center(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [ErrorBanner(message: _error!, onRetry: _load)],
                      ),
                    )
                  : _entries.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(16),
                          children: const [
                            EmptyState(
                              title: 'Henüz kayıt yok',
                              description:
                                  'Koçla bir hedef ya da tercih paylaştığında burada görünür. Veriler yalnızca senin profiline aittir; aile içinde paylaşılmaz.',
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          itemCount: _entries.length,
                          itemBuilder: (context, index) {
                            final entry = _entries[index];
                            final pretty = const JsonEncoder.withIndent('  ')
                                .convert(entry.value);
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: LedgerCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Eyebrow('Anahtar'),
                                    const SizedBox(height: 4),
                                    Text(
                                      entry.key,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14),
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(10),
                                        color: scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.4),
                                      ),
                                      child: Text(
                                        pretty == 'null' || pretty == '{}'
                                            ? '[okunamadı]'
                                            : pretty,
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11.5,
                                          color: scheme.onSurface
                                              .withValues(alpha: 0.75),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Son güncelleme: ${formatDateTr(entry.updatedAt)}',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: scheme.onSurface
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: () => _delete(entry),
                                          child: const Text('Sil'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}
