import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'account_screen.dart' show prettyJson;
import 'shell.dart';

/// View / delete the coach's long-term memory for the active profile.
/// Web parity: `MemoryViewer` on `/account/memory`.
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  bool _loading = true;
  String? _error;
  List<MemoryEntry> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final entries = await context
          .read<AuthStore>()
          .guard(() => context.read<AuthStore>().api.memory());
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _loading = false;
      });
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _delete(MemoryEntry entry) async {
    final confirmed = await confirmDelete(
      context,
      title: 'Hafıza kaydı silinsin mi?',
      body: entry.key,
    );
    if (!confirmed) return;
    try {
      // ignore: use_build_context_synchronously
      await context.read<AuthStore>().api.deleteMemory(entry.key);
      await _load();
    } on ApiError catch (e) {
      // ignore: use_build_context_synchronously
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CkAppBar(title: 'Koçun hafızası'),
      body: _loading
          ? const LoadingView(label: 'Hafıza yükleniyor…')
          : _error != null
              ? ErrorView(message: _error!, onRetry: _load)
              : _entries.isEmpty
                  ? const EmptyView(
                      icon: Icons.psychology_outlined,
                      title: 'Koçun henüz bir şey hatırlamıyor',
                      body:
                          'Sohbet ettikçe senin hakkında öğrendiklerini burada göreceksin.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _entries.length,
                        itemBuilder: (context, index) {
                          final entry = _entries[index];
                          return LedgerCard(
                            margin:
                                const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.key,
                                        style: const TextStyle(
                                            fontWeight:
                                                FontWeight.w800),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Kaydı sil',
                                      icon: Icon(
                                        Icons.delete_outline,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error,
                                      ),
                                      onPressed: () =>
                                          _delete(entry),
                                    ),
                                  ],
                                ),
                                Container(
                                  width: double.infinity,
                                  padding:
                                      const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                        .withValues(alpha: 0.5),
                                    borderRadius:
                                        BorderRadius.circular(
                                            12),
                                  ),
                                  child: Text(
                                    prettyJson(entry.value),
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Güncellendi: ${formatDateTimeTR(entry.updatedAt)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
