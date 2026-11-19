import 'dart:convert';

import 'package:cuzdan_kocu/core/network/api_error.dart';
import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/utils/format.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _formatPrettyJson(Map<String, dynamic> value) {
  try {
    return const JsonEncoder.withIndent('  ').convert(value);
  } catch (_) {
    return '[okunamadı]';
  }
}

/// Coach Memory viewer screen (`/account/memory`) matching `MemoryViewer.tsx`.
class MemoryScreen extends ConsumerStatefulWidget {
  const MemoryScreen({super.key});

  @override
  ConsumerState<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends ConsumerState<MemoryScreen> {
  List<MemoryEntryModel> _entries = const <MemoryEntryModel>[];
  bool _isLoading = true;
  String? _deletingKey;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final raw = await ref.read(apiClientProvider).getJson('/api/memory');
      final list = (raw as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MemoryEntryModel.fromJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() {
        _entries = list;
        _isLoading = false;
      });
    } on ApiError catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.detail;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Hafıza kayıtları yüklenemedi.';
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteEntry(String key) async {
    setState(() {
      _deletingKey = key;
      _error = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .deleteJson('/api/memory/${Uri.encodeComponent(key)}');
      if (!mounted) return;
      setState(() {
        _entries = _entries.where((e) => e.key != key).toList();
        _deletingKey = null;
      });
      showAppToast(context, 'Hafıza kaydı silindi.');
    } on ApiError catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err.detail;
        _deletingKey = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Hafıza kaydı silinemedi.';
        _deletingKey = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(
      authProvider.select((s) => s.profileVersion),
      (_, _) => _load(),
    );

    final c = context.colors;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'KOÇ HAFIZASI',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.8,
                        color: c.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Koç senin için neleri hatırlıyor?',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Cüzdan Koçu, senin onayınla bazı bilgileri kalıcı olarak saklayabilir — örneğin bir tasarruf hedefi veya tercih ettiğin kategori. Aşağıdaki listede aktif profilin tüm kayıtları var; istediğini silebilirsin.',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: c.mutedForeground, height: 1.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => context.go('/account'),
              icon: const Icon(LucideIcons.arrowLeft, size: 16),
              label: const Text('Hesap ayarları'),
            ),
          ),

          if (_error != null) ...<Widget>[
            const SizedBox(height: 14),
            ErrorCallout(message: _error!),
          ],

          const SizedBox(height: 16),

          if (_isLoading)
            ReceiptTapeCard(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Hafıza yükleniyor...',
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(color: c.mutedForeground),
                  ),
                ],
              ),
            )
          else if (_entries.isEmpty)
            ReceiptTapeCard(
              padding: const EdgeInsets.fromLTRB(20, 30, 20, 30),
              child: Column(
                children: <Widget>[
                  Icon(LucideIcons.brainCircuit, size: 30, color: c.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Henüz kayıt yok',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Koçla bir hedef ya da tercih paylaştığında burada görünür. Veriler yalnızca senin profiline aittir; aile içinde paylaşılmaz.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: c.mutedForeground, height: 1.5),
                  ),
                ],
              ),
            )
          else
            ..._entries.map((entry) {
              final isDeleting = _deletingKey == entry.key;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: LedgerSheet(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'ANAHTAR',
                                  style: Theme.of(context).textTheme.labelSmall
                                      ?.copyWith(
                                        letterSpacing: 1.6,
                                        color: c.mutedForeground,
                                      ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  entry.key,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: c.destructive,
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: isDeleting
                                ? null
                                : () => _deleteEntry(entry.key),
                            icon: isDeleting
                                ? SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.destructive,
                                    ),
                                  )
                                : const Icon(LucideIcons.trash2, size: 15),
                            label: const Text('Sil'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.background.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.border.withValues(alpha: 0.7),
                          ),
                        ),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: SelectableText(
                            _formatPrettyJson(entry.value),
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Son güncelleme: ${formatDateTR(entry.updatedAt)}',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: c.mutedForeground),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
