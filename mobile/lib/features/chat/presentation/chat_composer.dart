import 'dart:async';

import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/chat/presentation/chat_receipt_picker.dart';
import 'package:cuzdan_kocu/features/voice/presentation/voice_composer_controls.dart';
import 'package:cuzdan_kocu/features/voice/presentation/voice_composer_footer.dart';

const Duration _hintInterval = Duration(milliseconds: 4200);
const String _attachLabel = 'Fiş ekle';
const String _removeReceiptTooltip = 'Fişi kaldır';
const String _sendTooltip = 'Mesaj gönder';

/// The message composer. A receipt row sits above a toolbar (receipt, voice mic and
/// voice session) and the multiline field with the send button. The field's hint
/// rotates through the starter questions, as the web placeholder does.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.suggestions,
    required this.busy,
    required this.onAttachReceipt,
    required this.onRemoveReceipt,
    required this.onSubmit,
    this.receipt,
    this.receiptError,
  });

  final TextEditingController controller;
  final List<String> suggestions;
  final bool busy;
  final ChatReceiptDraft? receipt;
  final String? receiptError;
  final VoidCallback onAttachReceipt;
  final VoidCallback onRemoveReceipt;
  final VoidCallback onSubmit;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  Timer? _hintTimer;
  int _hintIndex = 0;

  @override
  void initState() {
    super.initState();
    _hintTimer = Timer.periodic(_hintInterval, (_) {
      if (mounted) setState(() => _hintIndex++);
    });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final receipt = widget.receipt;
    final receiptError = widget.receiptError;
    final hint = widget.suggestions.isEmpty
        ? ''
        : widget.suggestions[_hintIndex % widget.suggestions.length];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (receipt != null || receiptError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (receipt != null)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 240),
                    child: InputChip(
                      avatar: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                      label: Text(receipt.filename, overflow: TextOverflow.ellipsis),
                      onDeleted: widget.busy ? null : widget.onRemoveReceipt,
                      deleteButtonTooltipMessage: _removeReceiptTooltip,
                    ),
                  ),
                if (receiptError != null)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.destructive.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      child: Text(receiptError, style: textTheme.bodySmall),
                    ),
                  ),
              ],
            ),
          ),
        const VoiceHintBubble(),
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(palette.radiusLarge),
            border: Border.all(color: palette.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const VoiceComposerFooter(),
                const SizedBox(height: 4),
                Row(
                  children: <Widget>[
                    TextButton.icon(
                      onPressed: widget.busy ? null : widget.onAttachReceipt,
                      icon: const Icon(Icons.add_photo_alternate_outlined, size: 20),
                      label: const Text(_attachLabel),
                    ),
                    const VoiceMicButton(),
                    const VoiceSessionButton(),
                  ],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: widget.controller,
                        enabled: !widget.busy,
                        minLines: 1,
                        maxLines: 4,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: hint,
                          filled: true,
                          fillColor: palette.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: _fieldBorder(palette.radius),
                          enabledBorder: _fieldBorder(palette.radius),
                          focusedBorder: _fieldBorder(palette.radius),
                          disabledBorder: _fieldBorder(palette.radius),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: widget.controller,
                      builder: (context, value, child) {
                        final canSend = !widget.busy && value.text.trim().isNotEmpty;
                        return IconButton.filled(
                          tooltip: _sendTooltip,
                          onPressed: canSend ? widget.onSubmit : null,
                          icon: widget.busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send_rounded),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

OutlineInputBorder _fieldBorder(double radius) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(radius), borderSide: BorderSide.none);
