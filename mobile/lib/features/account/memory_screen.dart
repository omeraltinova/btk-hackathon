import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format/tr_format.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/domain.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/common.dart';

/// Koç hafızası görüntüleyici: agent_memory kayıtlarını listeler, anahtar
/// bazında siler. Yalnızca aktif kullanıcının kendi hafızası (İK-4).
class MemoryScreen extends ConsumerWidget {
  const MemoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LedgerPalette p = context.palette;
    final AsyncValue<List<MemoryEntry>> memory = ref.watch(memoryProvider);

    return Scaffold(
      backgroundColor: p.background,
      body: RefreshIndicator(
        color: p.primary,
        backgroundColor: p.card,
        onRefresh: () async => bumpDataVersion(ref),
        child: memory.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object e, StackTrace st) => ListView(
            children: [
              const SizedBox(height: 80),
              ErrorState(
                message: e is ApiException ? e.detail : 'Hafıza yüklenemedi.',
                onRetry: () => bumpDataVersion(ref),
              ),
            ],
          ),
          data: (List<MemoryEntry> list) {
            if (list.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  EmptyState(
                    icon: Icons.psychology_alt_outlined,
                    title: 'Hafıza henüz boş',
                    message: 'Sohbette "bunu hatırla" dediğinde koçun önemli '
                        'bilgileri burada saklar. Dilediğinde silebilirsin.',
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Text(
                  'Koçun senin hakkında hatırladıkları. Sohbette açıkça onayladığın '
                  'bilgiler burada tutulur; hassas veriler (şifre, IBAN, kart no) '
                  'asla hafızaya alınmaz.',
                  style: TextStyle(fontSize: 12, color: p.mutedForeground, height: 1.45),
                ),
                const SizedBox(height: 14),
                for (final MemoryEntry entry in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: HardShadowCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.memory_outlined, size: 18, color: p.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.key,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: p.primary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  entry.displayValue,
                                  style: TextStyle(fontSize: 13, color: p.foreground, height: 1.4),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Güncelleme: ${TrFormat.dateTime(entry.updatedAt)}',
                                  style: TextStyle(fontSize: 10.5, color: p.mutedForeground),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Sil',
                            icon: Icon(Icons.delete_outline, size: 19, color: p.destructive),
                            onPressed: () => _deleteKey(context, ref, entry),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _deleteKey(BuildContext context, WidgetRef ref, MemoryEntry entry) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hafıza kaydını sil'),
        content: Text('"${entry.key}" kaydı silinecek. Devam edelim mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.palette.destructive),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(memoryRepoProvider).delete(Uri.encodeComponent(entry.key));
      bumpDataVersion(ref);
      if (context.mounted) showToast(context, 'Hafıza kaydı silindi');
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    }
  }
}
