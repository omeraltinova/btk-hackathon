// Cash-envelope budget management screen (`EnvelopeBudgetClient.tsx` parity):
// - Displays total monthly envelope budget, spent, and safe remaining balance
// - Creates new envelopes (`POST /api/categories/envelopes`)
// - Updates monthly limit (`PATCH /api/categories/envelopes/{slug}`)
// - Closes/deletes envelopes (`DELETE /api/categories/envelopes/{slug}`)

import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../widgets/ledger_primitives.dart';

class EnvelopesView extends StatefulWidget {
  const EnvelopesView({super.key});

  @override
  State<EnvelopesView> createState() => _EnvelopesViewState();
}

class _EnvelopesViewState extends State<EnvelopesView> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _budgetCtrl = TextEditingController();
  TransactionSummary? _summary;
  int? _loadedRevision;
  bool _loading = true;
  bool _creating = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppStateScope.of(context);
    if (_loadedRevision != state.profileRevision) {
      _loadedRevision = state.profileRevision;
      _loadEnvelopes();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _budgetCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadEnvelopes() async {
    final state = AppStateScope.of(context);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final summary = await state.api.getTransactionSummary();
      if (!mounted) return;
      setState(() {
        _summary = summary;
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

  Future<void> _createEnvelope() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Zarf adı en az 2 karakter olmalıdır.')),
      );
      return;
    }
    final normalized = normalizeAmountInput(_budgetCtrl.text);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Geçerli bir aylık limit girer misin?')),
      );
      return;
    }

    final state = AppStateScope.of(context);
    setState(() => _creating = true);
    try {
      await state.api.createEnvelope(name: name, budgetMonthly: normalized);
      if (!mounted) return;
      _nameCtrl.clear();
      _budgetCtrl.clear();
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text('"$name" zarfı oluşturuldu.')));
      await _loadEnvelopes();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _editEnvelopeLimit(TransactionBudgetEnvelope env) async {
    final ctrl = TextEditingController(text: amountToEditableInput(env.budget));
    final nextVal = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          title: Text('${env.categoryName} zarf limiti'),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Aylık limit (₺)',
              hintText: 'Örn. 5000',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text),
              child: const Text('Güncelle'),
            ),
          ],
        );
      },
    );
    if (nextVal == null || !mounted) return;

    final normalized = normalizeAmountInput(nextVal);
    if (!isValidNormalizedAmount(normalized) ||
        amountToKurus(normalized) <= 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Geçerli bir limit girer misin?')),
      );
      return;
    }

    final state = AppStateScope.of(context);
    try {
      await state.api.updateEnvelope(slug: env.slug, budgetMonthly: normalized);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Zarf limiti güncellendi.')),
      );
      await _loadEnvelopes();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  Future<void> _deleteEnvelope(TransactionBudgetEnvelope env) async {
    final state = AppStateScope.of(context);
    try {
      await state.api.deleteEnvelope(env.slug);
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('"${env.categoryName}" zarfı kapatıldı.')),
      );
      await _loadEnvelopes();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(err.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ledger;
    final state = AppStateScope.of(context);

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: ErrorBanner(message: _error!, onRetry: _loadEnvelopes),
      );
    }

    final summary = _summary;
    final envelopes = summary?.envelopes ?? const <TransactionBudgetEnvelope>[];
    final highlightedSlug = state.selectedEnvelopeSlug;

    return RefreshIndicator(
      onRefresh: _loadEnvelopes,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: CashEnvelopeCard(
                  eyebrow: 'Toplam zarf bütçesi',
                  value: formatAmountString(summary?.budgetedMonth),
                  subtitle:
                      'Harcanan: ${formatAmountString(summary?.spentMonth)}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CashEnvelopeCard(
                  eyebrow: 'Kalan zarf limiti',
                  value: formatAmountString(summary?.remainingBudget),
                  valueColor: amountToKurus(summary?.remainingBudget) >= 0
                      ? tokens.primary
                      : tokens.destructive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ReceiptTapeCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const StampBadge(
                  label: 'Yeni Zarf Aç',
                  icon: Icons.mail_outline_rounded,
                ),
                const SizedBox(height: 8),
                Text(
                  'Kategoriye aylık üst limit belirle',
                  style: context.displayStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      flex: 3,
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Kategori / zarf adı',
                          hintText: 'Örn. Market, Ulaşım, Fatura',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _budgetCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Aylık limit (₺)',
                          hintText: '4500',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _creating ? null : _createEnvelope,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(_creating ? 'Açılıyor...' : 'Zarfı oluştur'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (envelopes.isEmpty)
            const EmptyStateCard(
              icon: Icons.mail_outline_rounded,
              title: 'Açık bütçe zarfı bulunmuyor',
              description: 'Market, fatura veya ulaşım gibi gider kalemlerine ay başından üst limit koyarak harcamayı kontrol altında tutabilirsin.',
            )
          else
            ...envelopes.map((TransactionBudgetEnvelope env) {
              final used =
                  double.tryParse(
                    (env.usedPercent ?? '0').replaceAll(',', '.'),
                  ) ??
                  0.0;
              final statusColor = switch (env.status) {
                'over' => tokens.destructive,
                'watch' => tokens.accent,
                _ => tokens.primary,
              };
              final statusText = switch (env.status) {
                'over' => 'Limit aşıldı',
                'watch' => 'Dikkat',
                _ => 'Güvenli aralık',
              };
              final isHighlighted = highlightedSlug == env.slug;

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: isHighlighted
                        ? tokens.primary.withValues(alpha: 0.08)
                        : tokens.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isHighlighted ? tokens.primary : tokens.border,
                      width: isHighlighted ? 1.8 : 1.0,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              env.categoryName,
                              style: context.displayStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          StampBadge(
                            label: statusText,
                            color: statusColor,
                            tilted: false,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: (used / 100.0).clamp(0.02, 1.0),
                          minHeight: 9,
                          backgroundColor: tokens.muted,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            statusColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: <Widget>[
                          Text(
                            'Harcanan: ${formatAmountString(env.spent)} / ${formatAmountString(env.budget)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Kalan: ${formatAmountString(env.remaining)}',
                            style: TextStyle(
                              fontSize: 13,
                              color: tokens.mutedForeground,
                            ),
                          ),
                          Text(
                            'Günlük güvenli: ${formatAmountString(env.safeDailyAmount)} (${env.daysLeftInMonth} gün)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: tokens.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: () => _editEnvelopeLimit(env),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Limiti düzenle'),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Zarfı kapat',
                            onPressed: () => _deleteEnvelope(env),
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              color: tokens.destructive,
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
      ),
    );
  }
}
