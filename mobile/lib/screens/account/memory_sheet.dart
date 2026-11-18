// Coach Memory inspection & deletion bottom sheet mirroring `MemoryClient.tsx`
// (`GET /api/memory` + `DELETE /api/memory/{key}`).

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';

Future<void> showCoachMemorySheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (BuildContext ctx) => const _CoachMemorySheet(),
  );
}

class _CoachMemorySheet extends StatefulWidget {
  const _CoachMemorySheet();

  @override
  State<_CoachMemorySheet> createState() => _CoachMemorySheetState();
}

class _CoachMemorySheetState extends State<_CoachMemorySheet> {
  List<MemoryEntry> _entries = <MemoryEntry>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMemory());
  }

  Future<void> _loadMemory() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await state.api.listMemory();
      if (!mounted) return;
      setState(() {
        _entries = list;
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = err.toString();
      });
    }
  }

  Future<void> _deleteKey(String key) async {
    final state = AppStateScope.of(context);
    try {
      await state.api.deleteMemory(key);
      if (!mounted) return;
      setState(() {
        _entries = _entries.where((MemoryEntry e) => e.key != key).toList();
      });
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text('"$key" hafıza kaydı silindi.')));
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      expand: false,
      builder: (BuildContext context, ScrollController scrollCtrl) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('ŞEFFAF HAFIZA', style: context.eyebrowStyle()),
                        const SizedBox(height: 2),
                        Text(
                          'Koçun hatırladıkları',
                          style: context.displayStyle(fontSize: 22),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Kapat',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                ErrorBanner(message: _error!, onRetry: _loadMemory)
              else if (_entries.isEmpty)
                const Expanded(
                  child: Center(
                    child: EmptyStateCard(
                      icon: Icons.psychology_outlined,
                      title: 'Kayıtlı koç hafızası yok',
                      description: 'Sohbet sırasında koçun senin için not aldığı tercih ve hedefler burada görünür; dilediğini silebilirsin.',
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    controller: scrollCtrl,
                    itemCount: _entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int idx) {
                      final item = _entries[idx];
                      final prettyVal = const JsonEncoder.withIndent('  ')
                          .convert(item.value);
                      return Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: tokens.muted.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: tokens.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    item.key,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatDateTR(item.updatedAt),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: tokens.mutedForeground,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Sil',
                                  onPressed: () => _deleteKey(item.key),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: tokens.destructive,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              prettyVal,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                color: tokens.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
