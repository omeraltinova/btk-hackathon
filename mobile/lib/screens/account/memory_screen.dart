import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/format/tl_format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/ledger_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Bellek — `/account/memory` counterpart: what the coach remembers, with
/// per-key delete (same transparency contract as the web).
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  List<MemoryEntry>? _entries;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entries = await context.read<AppState>().api.requestJson(
            '/api/memory',
            fromJson: (j) => (j as List)
                .map((e) =>
                    MemoryEntry.fromJson(Map<String, dynamic>.from(e)))
                .toList(),
          );
      if (mounted) setState(() => _entries = entries);
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.detail);
    }
  }

  Future<void> _delete(MemoryEntry e) async {
    try {
      await context.read<AppState>().api.requestJson<void>(
          '/api/memory/${e.key}',
          method: 'DELETE',
          fromJson: (_) {});
      _load();
    } on ApiError catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err.detail)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPaletteScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Koç Hafızası')),
      body: _entries == null
          ? Center(
              child: _error != null
                  ? Text(_error!,
                      style: TextStyle(color: palette.destructive))
                  : const CircularProgressIndicator())
          : _entries!.isEmpty
              ? const EmptyLedger(
                  icon: Icons.psychology_outlined,
                  title: 'Koç henüz bir şey hatırlamıyor',
                  message:
                      'Sohbet ettikçe koç tercihlerini ve alışkanlıklarını '
                      'burada saklar. İstediğini silebilirsin.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _entries!.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final e = _entries![i];
                    return LedgerCard(
                      ledgerLines: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: StampLabel(e.key,
                                    rotate: false, fontSize: 9.5),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(Icons.delete_outline,
                                    size: 18,
                                    color: palette.destructive),
                                onPressed: () => _delete(e),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            e.displayValue,
                            style: const TextStyle(
                                fontSize: 13.5, height: 1.4),
                          ),
                          if (e.updatedAt != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Güncellendi: '
                              '${formatDateTimeTR(e.updatedAt)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.mutedForeground,
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
