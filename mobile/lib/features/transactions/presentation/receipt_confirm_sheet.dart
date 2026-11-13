import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/format/date_format.dart';
import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/finance_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/receipt_tape.dart';
import 'package:cuzdan_kocu/features/transactions/application/transaction_rules.dart';
import 'package:cuzdan_kocu/features/transactions/application/transactions_controller.dart';
import 'package:cuzdan_kocu/features/transactions/data/transactions_repository.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_form_parts.dart';
import 'package:cuzdan_kocu/features/transactions/presentation/transaction_format.dart';

/// Review step for a parsed receipt. Nothing is written until the user confirms.
/// Resolves with the saved transaction, or null when the sheet is dismissed.
Future<Transaction?> showReceiptConfirmSheet(
  BuildContext context, {
  required ReceiptCandidate candidate,
  required Uint8List imageBytes,
}) {
  return showModalBottomSheet<Transaction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    useRootNavigator: true,
    builder: (_) => _ReceiptConfirmSheet(candidate: candidate, imageBytes: imageBytes),
  );
}

class _ReceiptConfirmSheet extends ConsumerStatefulWidget {
  const _ReceiptConfirmSheet({required this.candidate, required this.imageBytes});

  final ReceiptCandidate candidate;
  final Uint8List imageBytes;

  @override
  ConsumerState<_ReceiptConfirmSheet> createState() => _ReceiptConfirmSheetState();
}

class _ReceiptConfirmSheetState extends ConsumerState<_ReceiptConfirmSheet> {
  late final TextEditingController _merchant;
  late final TextEditingController _amount;
  late final TextEditingController _description;
  late DateTime _occurredAt;
  String? _categoryId;
  String? _error;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final candidate = widget.candidate;
    _merchant = TextEditingController(text: candidate.merchant ?? '');
    _amount = TextEditingController(text: amountInputText(candidate.amount));
    _description = TextEditingController(text: candidate.description);
    final parsed = tryParseApi(candidate.occurredAt);
    _occurredAt = parsed == null ? istanbulNow() : wallOf(parsed);
    _categoryId = candidate.categoryId;
  }

  @override
  void dispose() {
    _merchant.dispose();
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final candidate = widget.candidate;
    final categories =
        visibleSnapshot(ref.watch(transactionsControllerProvider))?.categories ??
        const <Category>[];
    final menu = categoryMenuItems(
      categories: categories,
      type: expenseType,
      selectedId: _categoryId,
    );
    final confidence = (double.tryParse(candidate.confidence) ?? 0) * 100;

    return PopScope(
      canPop: !_isSubmitting,
      child: TransactionSheetFrame(
        title: 'Fişi onayla',
        description: 'İşleme yazılmadan önce tutarı, tarihi ve kategoriyi kontrol et.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(palette.radius),
              child: ColoredBox(
                color: palette.muted,
                child: Image.memory(
                  widget.imageBytes,
                  height: 200,
                  fit: BoxFit.contain,
                  semanticLabel: 'Fiş önizlemesi',
                ),
              ),
            ),
            const SizedBox(height: 14),
            ReceiptTape(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'OCR GÜVENİ',
                        style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                      ),
                      const Spacer(),
                      Text(
                        '%${confidence.isFinite ? confidence.round() : 0}',
                        style: textTheme.titleMedium?.copyWith(color: palette.primary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (candidate.items.isEmpty)
                    Text(
                      'Satır kalemi bulunamadı.',
                      style: textTheme.bodyMedium?.copyWith(color: palette.mutedForeground),
                    )
                  else
                    for (final item in candidate.items.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              item.amount == null ? '' : Money.formatApi(item.amount!),
                              style: textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            LabeledField(
              label: 'Satıcı',
              child: TextField(
                controller: _merchant,
                decoration: const InputDecoration(hintText: 'Satıcı adı'),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Tutar',
              child: TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(hintText: 'Tutar gir'),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Tarih ve saat',
              child: PickerField(
                text: wallDateTimeLabel(_occurredAt),
                placeholder: '',
                icon: Icons.event_outlined,
                onTap: _pickDate,
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Kategori',
              child: SelectField<String?>(
                value: menu.value,
                items: menu.items,
                onChanged: (value) => setState(() => _categoryId = value),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Not',
              child: TextField(
                controller: _description,
                decoration: const InputDecoration(hintText: 'Kısa açıklama'),
              ),
            ),
            const SizedBox(height: 14),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(palette.radius),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Önerilen kayıt: ${candidate.merchant ?? 'Fiş'} / ${formatApiDate(candidate.occurredAt)}',
                  style: textTheme.labelMedium?.copyWith(color: palette.foreground),
                ),
              ),
            ),
            if (_error case final message?) ...<Widget>[
              const SizedBox(height: 14),
              FormErrorNote(message: message),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _isSubmitting ? null : _submit,
              child: Text(_isSubmitting ? 'İşleme yazılıyor...' : 'Fişi işleme dönüştür'),
            ),
          ],
        ),
      ),
    );
  }

  void _fail(String message) => setState(() => _error = message);

  Future<void> _pickDate() async {
    final picked = await pickWallDateTime(context, _occurredAt);
    if (picked == null || !mounted) return;
    setState(() => _occurredAt = picked);
  }

  Future<void> _submit() async {
    final kurus = parseAmountKurus(_amount.text);
    if (kurus == null) {
      _fail('Tutarı 1250,50 biçiminde girer misin?');
      return;
    }
    final merchant = _merchant.text.trim();
    if (merchant.isEmpty) {
      _fail('Satıcı zorunlu.');
      return;
    }
    final candidate = widget.candidate;
    final categories = ref.read(transactionsControllerProvider.notifier).visibleCategories;
    final categoryId = categoryMenuItems(
      categories: categories,
      type: expenseType,
      selectedId: _categoryId,
    ).value;
    final description = _description.text.trim();
    setState(() {
      _error = null;
      _isSubmitting = true;
    });
    try {
      final created = await ref
          .read(transactionsControllerProvider.notifier)
          .createTransaction(
            TransactionInput(
              amount: Money.toApi(kurus),
              type: expenseType,
              occurredAt: toApiDateTime(_occurredAt),
              categoryId: categoryId,
              merchant: merchant,
              description: description.isEmpty ? null : description,
              source: 'receipt_ocr',
              receiptImageUrl: candidate.receiptImageUrl,
              rawOcrData: candidate.rawOcrData,
            ),
          );
      if (mounted) Navigator.of(context).pop(created);
    } on Exception catch (error) {
      if (mounted) {
        _fail(transactionErrorText(error, 'Fiş işleme yazılamadı, tekrar dener misin?'));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}
