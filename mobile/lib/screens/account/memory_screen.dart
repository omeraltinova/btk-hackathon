// ignore_for_file: use_build_context_synchronously

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_exception.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../models/chat.dart';
import '../../state/app_state.dart';
import '../../widgets/ledger.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  bool _loading = true;
  String? _error;
  List<MemoryEntry> _entries = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries = await context.read<AppState>().api.memory();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _delete(MemoryEntry entry) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Hafıza kaydını sil',
      message: '“${entry.key}” kaydı silinsin mi?',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await context.read<AppState>().api.deleteMemory(entry.key);
      if (!mounted) return;
      setState(
        () => _entries = _entries.where((e) => e.key != entry.key).toList(),
      );
      showAppSnack(context, 'Hafıza kaydı silindi.');
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Koç hafızası')),
      body: LedgerBackground(
        child: _loading
            ? const LoadingBlock(label: 'Hafıza yükleniyor...')
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ErrorNote(_error!, onRetry: _load),
                ),
              )
            : RefreshIndicator(
                onRefresh: _load,
                color: palette.primary,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
                  children: [
                    const StampLabel(
                      'Koç hafızası',
                      icon: Icons.psychology_outlined,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Koç senin için neleri hatırlıyor?',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hafıza yalnızca aktif profile aittir; aile içi paylaşım yoktur. '
                      'Şifre, kart, IBAN ve kimlik bilgileri hafızaya yazılmaz.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    if (_entries.isEmpty)
                      const EmptyState(
                        title: 'Henüz kayıt yok',
                        message: 'Sohbette “Bunu hatırla: ...” dersen koç önemli bilgileri burada tutar.',
                        icon: Icons.psychology_outlined,
                      )
                    else
                      ..._entries.map(
                        (entry) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.card,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.key,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Hafıza kaydını sil',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _delete(entry),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      size: 18,
                                      color: palette.destructive,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: palette.muted.withValues(alpha: 0.5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  const JsonEncoder.withIndent('  ')
                                      .convert(entry.value),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(fontFamily: 'monospace'),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Son güncelleme: ${TlFormat.dateTime(entry.updatedAt)}',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
