/// Zarf bütçesi screen — mobile port of the web `EnvelopeBudgetClient`.
///
/// Exposes two widgets: [EnvelopeBoard] (the reusable board, embedded in
/// the goals page's Zarflar tab) and [EnvelopesPage] (the standalone
/// `/envelopes` route with its own page header).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/format.dart';
import '../../core/money_input.dart';
import '../../data/api_client.dart';
import '../../data/category_groups.dart';
import '../../data/models.dart';
import '../../data/services.dart';
import '../../data/session.dart';
import '../../shared/widgets.dart';

// ---------------------------------------------------------------------------
// Helpers (web parity: `money-input.ts` + envelope ordering/status helpers).
// ---------------------------------------------------------------------------

/// Backend decimal string -> comma-decimal display text.
String _amountInput(String value) => value.replaceAll('.', ',');

String _friendlyError(Object err, String fallback) =>
    err is ApiException ? err.detail : fallback;

/// Formats a used-percent string as `%45,5 kullanıldı` (max 1 fraction digit).
String _formatUsedPercent(String? value) {
  final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
  if (parsed == null) return 'Limit yok';
  final formatted = parsed == parsed.roundToDouble()
      ? parsed.toInt().toString()
      : NumberFormat('0.0', 'tr_TR').format(parsed);
  return '%$formatted kullanıldı';
}

bool _isClosedEnvelope(TransactionBudgetEnvelope envelope) =>
    amountToKurus(envelope.budget) <= 0;

/// Sort priority: over -> watch -> savings -> safe -> closed (stable).
int _envelopePriority(TransactionBudgetEnvelope envelope) {
  if (_isClosedEnvelope(envelope)) return 4;
  if (envelope.status == 'over') return 0;
  if (envelope.status == 'watch') return 1;
  if (envelope.isSavingsGoal) return 2;
  return 3;
}

List<TransactionBudgetEnvelope> _orderedEnvelopes(
  List<TransactionBudgetEnvelope> source,
) {
  final entries = <MapEntry<int, TransactionBudgetEnvelope>>[
    for (var i = 0; i < source.length; i++) MapEntry(i, source[i]),
  ];
  entries.sort((a, b) {
    final byPriority = _envelopePriority(
      a.value,
    ).compareTo(_envelopePriority(b.value));
    return byPriority != 0 ? byPriority : a.key.compareTo(b.key);
  });
  return [for (final entry in entries) entry.value];
}

String _envelopeStatusLabel(TransactionBudgetEnvelope envelope) {
  if (_isClosedEnvelope(envelope)) return 'Kapalı';
  if (envelope.isSavingsGoal) return 'Birikim';
  if (envelope.status == 'over') return 'Aşıldı';
  if (envelope.status == 'watch') return 'Dikkat';
  return 'Rahat';
}

String _envelopeActionText(TransactionBudgetEnvelope envelope) =>
    _isClosedEnvelope(envelope) ? 'Zarfı aç' : 'Limiti güncelle';

String _envelopeDetailNote(TransactionBudgetEnvelope envelope) {
  if (_isClosedEnvelope(envelope)) {
    return 'Bu zarf görünür listede değil. Yeni limit verirsen tekrar oluşturulur.';
  }
  if (envelope.isSavingsGoal) {
    return 'Bu zarf harcama uyarısı değil; ay içindeki birikim hedefini görünür tutar.';
  }
  if (envelope.status == 'over') {
    return 'Bu zarf aylık sınırı geçti. Yeni gider eklemeden önce son kayıtları kontrol etmek iyi olur.';
  }
  if (envelope.status == 'watch') {
    return 'Bu zarf sınıra yaklaştı. Ay sonuna kadar güvenli günlük tutarı referans alabilirsin.';
  }
  return 'Bu zarf şu an rahat görünüyor. Kalan tutar ay sonuna kadar kullanılabilir.';
}

double _envelopeProgress(TransactionBudgetEnvelope envelope) {
  final budget = amountToKurus(envelope.budget);
  if (budget <= 0) return 0;
  return (amountToKurus(envelope.spent) / budget).clamp(0.0, 1.0);
}

String _baseEnvelopeName(TransactionBudgetEnvelope envelope) =>
    envelope.label.endsWith(' zarfı')
    ? envelope.label.substring(0, envelope.label.length - 6)
    : envelope.label;

/// Compact stat tile used in envelope rows.
class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _MiniStat({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.6)),
        color: scheme.onSurface.withValues(alpha: 0.03),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: valueColor ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable envelope budget board — embedded by the goals page.
class EnvelopeBoard extends ConsumerStatefulWidget {
  final String? selectedSlug;
  final void Function(String slug)? onSelect;

  const EnvelopeBoard({super.key, this.selectedSlug, this.onSelect});

  @override
  ConsumerState<EnvelopeBoard> createState() => _EnvelopeBoardState();
}

class _EnvelopeBoardState extends ConsumerState<EnvelopeBoard> {
  TransactionSummary? _summary;
  Map<String, String> _budgetDrafts = {};
  String? _selectedSlug;
  String? _savingSlug;
  bool _isCreating = false;
  bool _isLoading = true;
  String? _error;
  int _profileGeneration = 0;
  int _loadGeneration = 0;

  late final TextEditingController _nameController;
  late final TextEditingController _budgetController;
  late final TextEditingController _limitController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _budgetController = TextEditingController();
    _limitController = TextEditingController();
    _selectedSlug = widget.selectedSlug;
    ref.listenManual(sessionUserIdProvider, (previous, next) {
      if (previous == next) return;
      _profileGeneration++;
      setState(() {
        _summary = null;
        _budgetDrafts = {};
        _selectedSlug = null;
        _savingSlug = null;
        _isCreating = false;
        _isLoading = true;
        _error = null;
        _nameController.clear();
        _budgetController.clear();
        _limitController.clear();
      });
      _loadSummary();
    });
    _loadSummary();
  }

  @override
  void didUpdateWidget(covariant EnvelopeBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedSlug != null &&
        widget.selectedSlug != oldWidget.selectedSlug) {
      _selectedSlug = widget.selectedSlug;
      _syncLimitField();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _budgetController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  /// Open envelopes (budget > 0) in tracking order.
  List<TransactionBudgetEnvelope> get _envelopes => _orderedEnvelopes(
    _summary?.envelopes ?? const [],
  ).where((envelope) => amountToKurus(envelope.budget) > 0).toList();

  TransactionBudgetEnvelope? get _selectedEnvelope {
    final envelopes = _envelopes;
    if (envelopes.isEmpty) return null;
    for (final envelope in envelopes) {
      if (envelope.slug == _selectedSlug) return envelope;
    }
    return envelopes.first;
  }

  // -------------------------------------------------------------------------
  // Data loading + selection.
  // -------------------------------------------------------------------------

  bool _sameProfile(String userId, int generation) {
    if (!mounted || generation != _profileGeneration) return false;
    final session = ref.read(sessionProvider);
    return session.isLoggedIn && session.effectiveUser.id == userId;
  }

  Future<void> _loadSummary() async {
    if (!mounted) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final load = ++_loadGeneration;
    try {
      final next = await ref.read(transactionServiceProvider).summary();
      if (!_sameProfile(userId, profile) || load != _loadGeneration) return;
      setState(() {
        _summary = next;
        _error = null;
        _isLoading = false;
        final drafts = {..._budgetDrafts};
        for (final envelope in next.envelopes) {
          drafts.putIfAbsent(
            envelope.slug,
            () => _amountInput(envelope.budget),
          );
        }
        _budgetDrafts = drafts;
      });
      _syncLimitField();
    } catch (err) {
      if (!_sameProfile(userId, profile) || load != _loadGeneration) return;
      setState(() {
        _error = _friendlyError(
          err,
          'Zarf bütçesi yüklenemedi, biraz sonra tekrar dener misin?',
        );
        _isLoading = false;
      });
    }
  }

  void _syncLimitField() {
    final selected = _selectedEnvelope;
    _limitController.text = selected == null
        ? ''
        : (_budgetDrafts[selected.slug] ?? _amountInput(selected.budget));
  }

  void _selectEnvelope(String slug) {
    setState(() => _selectedSlug = slug);
    _syncLimitField();
    widget.onSelect?.call(slug);
  }

  // -------------------------------------------------------------------------
  // Actions.
  // -------------------------------------------------------------------------

  Future<void> _createEnvelope() async {
    if (_isCreating || _savingSlug != null) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final name = _nameController.text.trim();
    final normalized = normalizeAmountInput(_budgetController.text);
    if (name.length < 2) {
      setState(() => _error = 'Zarf adını en az 2 karakter yazar mısın?');
      return;
    }
    if (!isValidAmount(normalized) || amountToKurus(normalized) <= 0) {
      setState(
        () => _error =
            "Yeni zarf limitini 1250,50 biçiminde ve 0'dan büyük girer misin?",
      );
      return;
    }
    setState(() {
      _isCreating = true;
      _loadGeneration++;
      _error = null;
    });
    try {
      final category = await ref
          .read(categoryServiceProvider)
          .createEnvelope(name, normalized);
      if (!_sameProfile(userId, profile)) return;
      final nextSummary = await ref.read(transactionServiceProvider).summary();
      if (!_sameProfile(userId, profile)) return;
      TransactionBudgetEnvelope? created;
      for (final envelope in nextSummary.envelopes) {
        if (trLower(envelope.categoryName) == trLower(category.name)) {
          created = envelope;
          break;
        }
      }
      setState(() {
        _summary = nextSummary;
        _isLoading = false;
        _nameController.clear();
        _budgetController.clear();
        if (created != null) {
          _budgetDrafts = {
            ..._budgetDrafts,
            created.slug: _amountInput(created.budget),
          };
          _selectedSlug = created.slug;
        }
      });
      _syncLimitField();
      if (created != null) widget.onSelect?.call(created.slug);
    } catch (err) {
      if (!_sameProfile(userId, profile)) return;
      setState(
        () => _error = _friendlyError(
          err,
          'Zarf eklenemedi, tekrar dener misin?',
        ),
      );
    } finally {
      if (_sameProfile(userId, profile)) {
        setState(() {
          _isCreating = false;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveEnvelopeBudget(TransactionBudgetEnvelope envelope) async {
    if (_savingSlug != null || _isCreating) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final normalized = normalizeAmountInput(_budgetDrafts[envelope.slug] ?? '');
    if (!isValidAmount(normalized)) {
      setState(() => _error = 'Zarf limitini 1250,50 biçiminde girer misin?');
      return;
    }
    setState(() {
      _savingSlug = envelope.slug;
      _loadGeneration++;
      _error = null;
    });
    try {
      await ref
          .read(categoryServiceProvider)
          .updateEnvelope(envelope.slug, normalized);
      if (!_sameProfile(userId, profile)) return;
      final nextSummary = await ref.read(transactionServiceProvider).summary();
      if (!_sameProfile(userId, profile)) return;
      setState(() {
        _summary = nextSummary;
        _isLoading = false;
        _budgetDrafts = {
          ..._budgetDrafts,
          envelope.slug: _amountInput(normalized),
        };
        _selectedSlug = envelope.slug;
      });
      _syncLimitField();
      widget.onSelect?.call(envelope.slug);
    } catch (err) {
      if (!_sameProfile(userId, profile)) return;
      setState(
        () => _error = _friendlyError(
          err,
          'Zarf limiti güncellenemedi, tekrar dener misin?',
        ),
      );
    } finally {
      if (_sameProfile(userId, profile)) {
        setState(() {
          _savingSlug = null;
          _isLoading = false;
        });
      }
    }
  }

  Future<bool> _confirmDelete(String message) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _deleteEnvelope(TransactionBudgetEnvelope envelope) async {
    if (_savingSlug != null || _isCreating) return;
    final session = ref.read(sessionProvider);
    if (!session.isLoggedIn) return;
    final userId = session.effectiveUser.id;
    final profile = _profileGeneration;
    final confirmed = await _confirmDelete(
      '${envelope.label} silinsin mi? Zarf listeden kaldırılır; mevcut '
      'gelir/gider kayıtların silinmez.',
    );
    if (!confirmed || !_sameProfile(userId, profile)) return;
    setState(() {
      _savingSlug = envelope.slug;
      _loadGeneration++;
      _error = null;
    });
    try {
      await ref.read(categoryServiceProvider).deleteEnvelope(envelope.slug);
      if (!_sameProfile(userId, profile)) return;
      final nextSummary = await ref.read(transactionServiceProvider).summary();
      if (!_sameProfile(userId, profile)) return;
      final nextEnvelopes = _orderedEnvelopes(
        nextSummary.envelopes,
      ).where((item) => amountToKurus(item.budget) > 0).toList();
      final nextSelectedSlug = nextEnvelopes.isEmpty
          ? null
          : nextEnvelopes.first.slug;
      setState(() {
        _summary = nextSummary;
        _isLoading = false;
        final drafts = {..._budgetDrafts};
        drafts.remove(envelope.slug);
        _budgetDrafts = drafts;
        _selectedSlug = nextSelectedSlug;
      });
      _syncLimitField();
    } catch (err) {
      if (!_sameProfile(userId, profile)) return;
      setState(
        () => _error = _friendlyError(
          err,
          'Zarf silinemedi, tekrar dener misin?',
        ),
      );
    } finally {
      if (_sameProfile(userId, profile)) {
        setState(() {
          _savingSlug = null;
          _isLoading = false;
        });
      }
    }
  }

  // -------------------------------------------------------------------------
  // Build.
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final envelopes = _envelopes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildForms(envelopes),
        if (_error != null) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: _error!, onRetry: _loadSummary),
        ],
        const SizedBox(height: 12),
        if (_isLoading)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outline.withValues(alpha: 0.7),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  'Zarflar yükleniyor.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          )
        else if (envelopes.isEmpty)
          EmptyState(
            icon: Icons.savings_rounded,
            title: 'Henüz zarf görünmüyor.',
            description:
                'Kategori bütçeleri oluşunca zarf listesi burada görünecek.',
          )
        else ...[
          _buildTrackingHeader(),
          const SizedBox(height: 10),
          for (final envelope in envelopes) ...[
            _buildEnvelopeRow(envelope),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }

  Widget _fieldLabel(String text, {Color? color}) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: color ?? scheme.onSurface.withValues(alpha: 0.55),
      ),
    );
  }

  Widget _buildForms(List<TransactionBudgetEnvelope> envelopes) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selectedEnvelope;
    final totalBudget = amountToKurus(_summary?.budgetedMonth ?? '0');
    final totalRemaining = amountToKurus(_summary?.remainingBudget ?? '0');
    final activeCount = envelopes.length;

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StampChip('Yeni zarf ekle'),
          const SizedBox(height: 10),
          Text(
            'Harcama zarfı oluştur',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Zarf adını ve aylık limitini yaz. Hazır zarflardan birinin adını '
            'kullanırsan o zarfın limiti açılır; farklı ad yazarsan özel zarf '
            'oluşturulur. Aynı kategoride gider eklediğinde zarfın harcanan '
            'tutarı otomatik güncellenir.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: scheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Toplam limit',
                  value: formatKurus(totalBudget),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  label: 'Kalan',
                  value: formatKurus(totalRemaining),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(label: 'Açık zarf', value: '$activeCount'),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Create form.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
              color: scheme.primary.withValues(alpha: 0.06),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('ZARF ADI', color: scheme.primary),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameController,
                  enabled: !_isCreating && _savingSlug == null,
                  decoration: const InputDecoration(
                    hintText: 'Örn. Evcil hayvan',
                  ),
                ),
                if (envelopes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final envelope in envelopes)
                        ActionChip(
                          label: Text(_baseEnvelopeName(envelope)),
                          onPressed: () => setState(
                            () => _nameController.text = _baseEnvelopeName(
                              envelope,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                _fieldLabel('AYLIK LİMİT', color: scheme.primary),
                const SizedBox(height: 6),
                TextField(
                  controller: _budgetController,
                  enabled: !_isCreating && _savingSlug == null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(hintText: '2500,00'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _isCreating || _savingSlug != null
                      ? null
                      : _createEnvelope,
                  icon: _isCreating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.savings_rounded, size: 18),
                  label: const Text('Zarf ekle'),
                ),
                const SizedBox(height: 10),
                Text(
                  'Örnekler: Market, Fatura, Okul, Ulaşım, Harçlık, Birikim veya kendi zarf adın.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: scheme.primary.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Edit form.
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('MEVCUT ZARFI DÜZENLE'),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  // Key forces a rebuild when the selection changes from a
                  // tracking-row tap (deprecated `value` was used before).
                  key: ValueKey('envelope-select-${selected?.slug}'),
                  initialValue: selected?.slug,
                  items: [
                    for (final envelope in envelopes)
                      DropdownMenuItem(
                        value: envelope.slug,
                        child: Text(envelope.label),
                      ),
                  ],
                  onChanged: envelopes.isEmpty || _isLoading
                      ? null
                      : (value) {
                          if (value != null) _selectEnvelope(value);
                        },
                ),
                const SizedBox(height: 12),
                _fieldLabel('YENİ LİMİT'),
                const SizedBox(height: 6),
                TextField(
                  controller: _limitController,
                  enabled:
                      selected != null && !_isCreating && _savingSlug == null,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(hintText: '2500,00'),
                  onChanged: (value) {
                    final slug = _selectedEnvelope?.slug;
                    if (slug != null) {
                      _budgetDrafts = {..._budgetDrafts, slug: value};
                    }
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed:
                          selected == null || _isCreating || _savingSlug != null
                          ? null
                          : () => _saveEnvelopeBudget(selected),
                      icon: _savingSlug != null && _savingSlug == selected?.slug
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.edit_rounded, size: 18),
                      label: Text(
                        selected == null
                            ? 'Zarfı kaydet'
                            : _envelopeActionText(selected),
                      ),
                    ),
                    TextButton.icon(
                      onPressed:
                          selected == null ||
                              _isClosedEnvelope(selected) ||
                              _isCreating ||
                              _savingSlug != null
                          ? null
                          : () => _deleteEnvelope(selected),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: scheme.error,
                      ),
                      label: Text(
                        'Zarfı sil',
                        style: TextStyle(color: scheme.error),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Silmek zarfı listeden kaldırır; mevcut gelir/gider kayıtların '
                  'silinmez. Aynı adla yeniden limit verirsen zarf tekrar oluşturulur.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingHeader() {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Mevcut zarflar'),
        const SizedBox(height: 4),
        Text(
          'Takip listesi',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Limitini değiştirmek için zarfı seç; yeni zarf eklemek için üstteki yeşil formu kullan.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: scheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildEnvelopeRow(TransactionBudgetEnvelope envelope) {
    final scheme = Theme.of(context).colorScheme;
    final budget = amountToKurus(envelope.budget);
    final spent = amountToKurus(envelope.spent);
    final remaining = amountToKurus(envelope.remaining);
    final safeDaily = amountToKurus(envelope.safeDailyAmount);
    final closed = _isClosedEnvelope(envelope);
    final selected = _selectedEnvelope?.slug == envelope.slug;

    final Color tone;
    if (envelope.isSavingsGoal) {
      tone = scheme.primary;
    } else if (envelope.status == 'over') {
      tone = scheme.error;
    } else if (envelope.status == 'watch') {
      tone = scheme.tertiary;
    } else {
      tone = scheme.onSurface.withValues(alpha: 0.6);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _selectEnvelope(envelope.slug),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? (envelope.isSavingsGoal
                      ? scheme.primary.withValues(alpha: 0.65)
                      : scheme.onSurface.withValues(alpha: 0.35))
                : scheme.outline.withValues(alpha: 0.7),
            width: selected ? 1.6 : 1,
          ),
          color: scheme.surface,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                StampChip(_envelopeStatusLabel(envelope), color: tone),
                if (selected)
                  StampChip(
                    'Seçili',
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              envelope.label,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${envelope.categoryName} kategorisi',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 12),
            UsageBar(percent: _envelopeProgress(envelope), color: tone),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _formatUsedPercent(envelope.usedPercent),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: scheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ),
                Text(
                  closed
                      ? 'Limit bekliyor'
                      : 'Ay sonuna ${envelope.daysLeftInMonth} gün',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final tiles = [
                  _MiniStat(label: 'Limit', value: formatKurus(budget)),
                  _MiniStat(
                    label: envelope.isSavingsGoal ? 'Biriken' : 'Harcanan',
                    value: formatKurus(spent),
                  ),
                  _MiniStat(
                    label: 'Kalan',
                    value: formatKurus(remaining),
                    valueColor: remaining < 0 ? scheme.error : null,
                  ),
                  _MiniStat(
                    label: envelope.isSavingsGoal
                        ? 'Günlük hedef'
                        : 'Güvenli günlük',
                    value: formatKurus(safeDaily),
                  ),
                ];
                final width = constraints.maxWidth >= 360
                    ? (constraints.maxWidth - 8) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tile in tiles)
                      SizedBox(width: width, child: tile),
                  ],
                );
              },
            ),
            if (selected) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: scheme.outline.withValues(alpha: 0.7),
                  ),
                  color: scheme.onSurface.withValues(alpha: 0.03),
                ),
                child: Text(
                  _envelopeDetailNote(envelope),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: scheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Standalone `/envelopes` route: page header + [EnvelopeBoard].
class EnvelopesPage extends ConsumerStatefulWidget {
  const EnvelopesPage({super.key});

  @override
  ConsumerState<EnvelopesPage> createState() => _EnvelopesPageState();
}

class _EnvelopesPageState extends ConsumerState<EnvelopesPage> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Eyebrow('Zarf bütçesi'),
            const SizedBox(height: 8),
            Text(
              'Zarflar',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Aylık harcama sınırlarını zarf zarf izle; limitler aşıldığında '
              'uyarı alırsın, kayıtların asla silinmez.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: scheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const EnvelopeBoard(),
        const SizedBox(height: 24),
      ],
    );
  }
}
