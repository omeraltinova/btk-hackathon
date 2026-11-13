import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/api/api_exception.dart';
import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/feedback.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_sheet.dart';
import 'package:cuzdan_kocu/core/widgets/section_header.dart';
import 'package:cuzdan_kocu/core/widgets/state_views.dart';
import 'package:cuzdan_kocu/features/goals/data/envelope_providers.dart';
import 'package:cuzdan_kocu/features/goals/data/envelope_repository.dart';
import 'package:cuzdan_kocu/features/goals/presentation/envelope_format.dart';
import 'package:cuzdan_kocu/features/goals/presentation/envelope_widgets.dart';

// SHARED API (owned by the envelopes feature). The zarf (envelope) budget view
// embedded in the Hedefler/Zarflar screen. `selectedSlug` opens one envelope.
// The tab owns its scroll view, so the parent must give it a bounded height.
class EnvelopesTab extends StatelessWidget {
  const EnvelopesTab({super.key, this.selectedSlug});

  final String? selectedSlug;

  @override
  Widget build(BuildContext context) {
    return _EnvelopesView(selectedSlug: selectedSlug);
  }
}

class _EnvelopesView extends ConsumerStatefulWidget {
  const _EnvelopesView({this.selectedSlug});

  final String? selectedSlug;

  @override
  ConsumerState<_EnvelopesView> createState() => _EnvelopesViewState();
}

class _EnvelopesViewState extends ConsumerState<_EnvelopesView> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _budgetController = TextEditingController();
  final FocusNode _nameFocus = FocusNode();

  /// Limit drafts per zarf slug, so an unsaved edit survives switching cards.
  final Map<String, TextEditingController> _limitControllers =
      <String, TextEditingController>{};
  final Map<String, GlobalKey<State<StatefulWidget>>> _cardKeys =
      <String, GlobalKey<State<StatefulWidget>>>{};

  String? _selectedSlug;
  bool _revealPending = false;
  bool _reloading = false;
  bool _creating = false;
  String? _savingSlug;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedSlug = widget.selectedSlug;
    _revealPending = widget.selectedSlug != null;
  }

  @override
  void didUpdateWidget(covariant _EnvelopesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSlug != widget.selectedSlug) {
      _selectedSlug = widget.selectedSlug;
      _revealPending = widget.selectedSlug != null;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocus.dispose();
    _budgetController.dispose();
    for (final controller in _limitControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(activeScopeProvider, (previous, next) {
      // A profile switch can reach this listener while another widget builds, and setState
      // is not allowed there, so the reset waits until the frame has finished.
      scheduleMicrotask(() {
        if (mounted) _resetForScope();
      });
    });
    final async = ref.watch(envelopeSummaryProvider);
    // A plain Column, not a lazy list: the list is bounded, and every card must be
    // built so the selected one can be scrolled into view.
    return RefreshIndicator(
      onRefresh: _refresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: _buildBody(async),
      ),
    );
  }

  Widget _buildBody(AsyncValue<TransactionSummary> async) {
    final summary = async.value;
    if (summary == null) {
      if (async.hasError && !async.isLoading) {
        return ErrorState(message: _loadErrorMessage(async.error), onRetry: _refresh);
      }
      return const _LoadingNote();
    }
    // A profile switch keeps the old value while refetching; hide it until the new one arrives.
    if (async.isLoading && !_reloading) return const _LoadingNote();
    return _buildLoaded(
      summary,
      loadError: async.hasError ? _loadErrorMessage(async.error) : null,
    );
  }

  Widget _buildLoaded(TransactionSummary summary, {String? loadError}) {
    final visible = visibleEnvelopes(summary.envelopes);
    final selected = selectedEnvelopeFor(visible, _selectedSlug);
    if (selected != null && _revealPending) {
      _revealPending = false;
      final slug = selected.slug;
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealCard(slug));
    }
    final message = _error ?? loadError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        EnvelopeSummaryCard(
          summary: summary,
          openCount: visible.length,
          safeDailyKurus: envelopeSafeDailyKurus(visible),
        ),
        const SizedBox(height: 14),
        EnvelopeCreateForm(
          nameController: _nameController,
          budgetController: _budgetController,
          busy: _creating,
          nameFocus: _nameFocus,
          onSubmit: _createEnvelope,
          suggestions: envelopeNameSuggestions(visible),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: 14),
          _ErrorBanner(message: message),
        ],
        const SizedBox(height: 20),
        ..._buildList(visible, selected),
      ],
    );
  }

  List<Widget> _buildList(
    List<TransactionBudgetEnvelope> visible,
    TransactionBudgetEnvelope? selected,
  ) {
    if (visible.isEmpty) {
      return const <Widget>[
        LedgerSheet(
          padding: EdgeInsets.zero,
          child: EmptyState(
            icon: Icons.savings_outlined,
            title: 'Henüz zarf görünmüyor.',
            message: 'Kategori bütçeleri oluşunca zarf listesi burada görünecek.',
          ),
        ),
      ];
    }
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return <Widget>[
      const SectionHeader(eyebrow: 'Mevcut zarflar', title: 'Takip listesi'),
      const SizedBox(height: 6),
      Text(
        'Limitini değiştirmek için zarfı seç; yeni zarf eklemek için üstteki yeşil formu kullan.',
        style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
      ),
      const SizedBox(height: 14),
      for (final envelope in visible)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: EnvelopeBudgetCard(
            key: _cardKey(envelope.slug),
            envelope: envelope,
            isSelected: envelope.slug == selected?.slug,
            onSelect: () => _selectEnvelope(envelope.slug),
            editor: envelope.slug == selected?.slug ? _editorFor(envelope) : null,
          ),
        ),
    ];
  }

  Widget _editorFor(TransactionBudgetEnvelope envelope) {
    return EnvelopeLimitEditor(
      controller: _limitControllerFor(envelope),
      saving: _savingSlug == envelope.slug,
      onSave: () => _saveBudget(envelope),
      onDelete: () => _deleteEnvelope(envelope),
    );
  }

  void _selectEnvelope(String slug) {
    setState(() => _selectedSlug = slug);
  }

  GlobalKey<State<StatefulWidget>> _cardKey(String slug) =>
      _cardKeys.putIfAbsent(slug, () => GlobalKey<State<StatefulWidget>>());

  void _revealCard(String slug) {
    final cardContext = _cardKeys[slug]?.currentContext;
    if (cardContext == null) return;
    unawaited(
      Scrollable.ensureVisible(
        cardContext,
        alignment: 0.08,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  TextEditingController _limitControllerFor(TransactionBudgetEnvelope envelope) =>
      _limitControllers.putIfAbsent(
        envelope.slug,
        () => TextEditingController(text: budgetInputText(envelope.budget)),
      );

  void _syncLimitText(String slug, String apiAmount) {
    final controller = _limitControllers[slug];
    if (controller != null) controller.text = budgetInputText(apiAmount);
  }

  void _releaseLimitController(String slug) {
    final controller = _limitControllers.remove(slug);
    if (controller != null) _disposeAfterFrame(<TextEditingController>[controller]);
  }

  void _releaseAllLimitControllers() {
    _disposeAfterFrame(_limitControllers.values.toList(growable: false));
    _limitControllers.clear();
  }

  // The field showing a released controller is rebuilt in the same frame, so
  // disposing after the frame avoids using a disposed controller.
  void _disposeAfterFrame(List<TextEditingController> controllers) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controller in controllers) {
        controller.dispose();
      }
    });
  }

  void _resetForScope() {
    setState(() {
      _selectedSlug = null;
      _revealPending = false;
      _error = null;
      _releaseAllLimitControllers();
    });
  }

  Future<void> _refresh() async {
    setState(() => _error = null);
    await _reload();
  }

  /// Drops the cached summary and waits for the fresh one. Failures stay in the
  /// provider state and are shown by [_buildBody], so this never throws.
  Future<TransactionSummary?> _reload() async {
    if (!mounted) return null;
    setState(() => _reloading = true);
    ref.invalidate(envelopeSummaryProvider);
    final summary = await ref
        .read(envelopeSummaryProvider.future)
        .then<TransactionSummary?>((value) => value, onError: (Object _) => null);
    if (mounted) setState(() => _reloading = false);
    return summary;
  }

  Future<void> _createEnvelope() async {
    if (_creating) return;
    final name = _nameController.text.trim();
    final budget = parseEnvelopeAmount(_budgetController.text);
    if (name.length < 2) {
      setState(() => _error = 'Zarf adını en az 2 karakter yazar mısın?');
      return;
    }
    if (budget == null || budget <= 0) {
      setState(
        () => _error = "Yeni zarf limitini 1250,50 biçiminde ve 0'dan büyük girer misin?",
      );
      return;
    }
    setState(() {
      _creating = true;
      _error = null;
    });
    String? failure;
    TransactionBudgetEnvelope? created;
    try {
      final category = await ref
          .read(envelopeRepositoryProvider)
          .createEnvelope(name: name, budgetMonthly: Money.toApi(budget));
      final summary = await _reload();
      if (summary != null) {
        created = envelopeForCategoryName(summary.envelopes, category.name);
      }
    } on Exception catch (error) {
      failure = _messageFor(error, 'Zarf eklenemedi, tekrar dener misin?');
    }
    if (!mounted) return;
    final createdEnvelope = created;
    setState(() {
      _creating = false;
      _error = failure;
      if (failure == null) {
        _nameController.clear();
        _budgetController.clear();
      }
      if (createdEnvelope != null) {
        _selectedSlug = createdEnvelope.slug;
        _revealPending = true;
        _syncLimitText(createdEnvelope.slug, createdEnvelope.budget);
      }
    });
  }

  Future<void> _saveBudget(TransactionBudgetEnvelope envelope) async {
    if (_savingSlug != null) return;
    final budget = parseEnvelopeAmount(_limitControllerFor(envelope).text);
    if (budget == null || budget < 0) {
      setState(() => _error = 'Zarf limitini 1250,50 biçiminde girer misin?');
      return;
    }
    final amount = Money.toApi(budget);
    setState(() {
      _savingSlug = envelope.slug;
      _error = null;
    });
    String? failure;
    try {
      await ref
          .read(envelopeRepositoryProvider)
          .updateBudget(slug: envelope.slug, budgetMonthly: amount);
      await _reload();
    } on Exception catch (error) {
      failure = _messageFor(error, 'Zarf limiti güncellenemedi, tekrar dener misin?');
    }
    if (!mounted) return;
    setState(() {
      _savingSlug = null;
      _error = failure;
      if (failure == null) _syncLimitText(envelope.slug, amount);
    });
  }

  Future<void> _deleteEnvelope(TransactionBudgetEnvelope envelope) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Zarfı sil',
      message:
          '${envelope.label} silinsin mi? Zarf listeden kaldırılır; mevcut gelir/gider kayıtların silinmez.',
      confirmLabel: 'Zarfı sil',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _savingSlug = envelope.slug;
      _error = null;
    });
    String? failure;
    try {
      await ref.read(envelopeRepositoryProvider).deleteEnvelope(envelope.slug);
      await _reload();
    } on Exception catch (error) {
      failure = _messageFor(error, 'Zarf silinemedi, tekrar dener misin?');
    }
    if (!mounted) return;
    setState(() {
      _savingSlug = null;
      _error = failure;
      if (failure == null) {
        _selectedSlug = null;
        _releaseLimitController(envelope.slug);
      }
    });
  }

  String _messageFor(Object error, String fallback) =>
      error is ApiException ? error.message : fallback;

  String _loadErrorMessage(Object? error) => error is ApiException
      ? error.message
      : 'Zarf bütçesi yüklenemedi, biraz sonra tekrar dener misin?';
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.destructive.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(message, style: Theme.of(context).textTheme.titleSmall),
      ),
    );
  }
}

class _LoadingNote extends StatelessWidget {
  const _LoadingNote();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Text(
            'Zarflar yükleniyor.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: palette.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}
