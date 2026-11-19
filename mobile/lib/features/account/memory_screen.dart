import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/format/datetime_tr.dart';
import '../../core/models/models.dart';
import '../../core/network/api_client.dart';
import '../../state/app_state.dart';
import '../../theme/ledger_surfaces.dart';
import '../../theme/ledger_tokens.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  List<MemoryEntry> _entries = const [];
  bool _loading = true;
  String? _error;
  int _lastRevision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (_lastRevision != appState.dataRevision) {
      _lastRevision = appState.dataRevision;
      unawaited(_loadMemory());
    }
  }

  Future<void> _loadMemory() async {
    final appState = context.read<AppState>();
    if (!appState.isAuthenticated) return;
    if (_entries.isEmpty && mounted) setState(() => _loading = true);

    try {
      final list = await appState.api.get<List<MemoryEntry>>(
        '/api/memory',
        (json) => (json as List)
            .map((e) => MemoryEntry.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
      if (!mounted) return;
      setState(() {
        _entries = list;
        _loading = false;
        _error = null;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _error = err is ApiError ? err.detail : 'Hafıza kayıtları yüklenemedi.';
        _loading = false;
      });
    }
  }

  Future<void> _deleteKey(String key) async {
    final appState = context.read<AppState>();
    try {
      await appState.api.delete('/api/memory/${Uri.encodeComponent(key)}');
      await _loadMemory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('"$key" hafızadan silindi.')),
        );
      }
    } catch (err) {
      if (mounted) {
        setState(() => _error = err is ApiError ? err.detail : 'Kayıt silinemedi.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.ledger;

    return RefreshIndicator(
      onRefresh: _loadMemory,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (_error != null) ...[
            ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
            const SizedBox(height: 12),
          ],
          LedgerSheet(
            showBinderHoles: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Koç hafızası'),
                const SizedBox(height: 4),
                Text('Koçun hatırladıkları', style: context.displayStyle(size: 22)),
                const SizedBox(height: 6),
                Text(
                  'Cüzdan Koçu sohbet sırasında sana özel tercihleri ve notları burada saklar. İstediğin kaydı tek dokunuşla silebilirsin.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: palette.mutedForeground),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_loading && _entries.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())
          else if (_entries.isEmpty)
            LedgerSheet(
              child: Text(
                'Henüz kayıtlı bir koç hafızası notu yok.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
              ),
            )
          else
            for (final entry in _entries) ...[
              ReceiptTape(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(entry.key, style: context.displayStyle(size: 16)),
                        ),
                        IconButton(
                          tooltip: 'Unut',
                          onPressed: () => _deleteKey(entry.key),
                          icon: const Icon(Icons.delete_outline_rounded, size: 19),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      const JsonEncoder.withIndent('  ').convert(entry.value),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Güncelleme: ${formatDateTimeTR(entry.updatedAt)}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
