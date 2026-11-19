import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

/// Lists and deletes only the active profile's agent memory.
class MemoryPage extends ConsumerStatefulWidget {
  const MemoryPage({super.key});

  @override
  ConsumerState<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends ConsumerState<MemoryPage> {
  List<MemoryEntry> _entries = [];
  bool _loading = true;
  String? _error;
  int _loadGeneration = 0;
  final Set<String> _deleting = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (!mounted) return;
    final generation = ++_loadGeneration;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    setState(() {
      _loading = true;
      _error = null;
      _entries = [];
      _deleting.clear();
    });
    try {
      final entries = await ref.read(memoryServiceProvider).list();
      if (!mounted ||
          generation != _loadGeneration ||
          userId != ref.read(sessionProvider).effectiveUser.id) {
        return;
      }
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } catch (e) {
      if (!mounted ||
          generation != _loadGeneration ||
          userId != ref.read(sessionProvider).effectiveUser.id) {
        return;
      }
      setState(() {
        _error = e is ApiException ? e.detail : 'Hafıza kayıtları yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _delete(MemoryEntry entry) async {
    if (_deleting.contains(entry.key)) return;
    final userId = ref.read(sessionProvider).effectiveUser.id;
    final generation = _loadGeneration;
    setState(() => _deleting.add(entry.key));
    try {
      await ref.read(memoryServiceProvider).delete(entry.key);
      if (!mounted ||
          generation != _loadGeneration ||
          userId != ref.read(sessionProvider).effectiveUser.id) {
        return;
      }
      setState(() => _entries.removeWhere((e) => e.key == entry.key));
      showAppToast(context, 'Hafıza kaydı silindi.');
    } catch (e) {
      if (!mounted ||
          generation != _loadGeneration ||
          userId != ref.read(sessionProvider).effectiveUser.id) {
        return;
      }
      showAppToast(
        context,
        e is ApiException ? e.detail : 'Hafıza kaydı silinemedi.',
      );
    } finally {
      if (mounted &&
          generation == _loadGeneration &&
          userId == ref.read(sessionProvider).effectiveUser.id) {
        setState(() => _deleting.remove(entry.key));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    ref.listen(
      sessionProvider.select((s) => s.effectiveUser.id),
      (_, __) => _load(),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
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
            TextButton.icon(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Hesap ayarları'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Cüzdan Koçu, senin onayınla bazı bilgileri kalıcı olarak saklayabilir — örneğin bir tasarruf hedefi veya tercih ettiğin kategori. Aşağıdaki listede aktif profilin tüm kayıtları var; istediğini silebilirsin.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 12),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Hafıza yükleniyor...'),
            ),
          )
        else if (_error != null)
          ErrorBanner(message: _error!, onRetry: _load)
        else if (_entries.isEmpty)
          const EmptyState(
            title: 'Henüz kayıt yok',
            description:
                'Koçla bir hedef ya da tercih paylaştığında burada görünür. Veriler yalnızca senin profiline aittir; aile içinde paylaşılmaz.',
          )
        else
          ..._entries.map((entry) {
            final pretty = const JsonEncoder.withIndent(
              '  ',
            ).convert(entry.value);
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
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 0.4,
                        ),
                      ),
                      child: Text(
                        pretty == 'null' || pretty == '{}'
                            ? '[okunamadı]'
                            : pretty,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: scheme.onSurface.withValues(alpha: 0.75),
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
                              color: scheme.onSurface.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _deleting.contains(entry.key)
                              ? null
                              : () => _delete(entry),
                          child: Text(
                            _deleting.contains(entry.key)
                                ? 'Siliniyor...'
                                : 'Sil',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
