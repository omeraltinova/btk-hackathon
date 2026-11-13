import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/widgets/cash_envelope.dart';
import 'package:cuzdan_kocu/core/widgets/stamp_label.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_labels.dart';
import 'package:cuzdan_kocu/features/chat/application/chat_state.dart';

/// Approval card for a mutating tool (web `ApprovalCard`): the summary, details
/// and action input, with Onayla and Reddet while the decision is pending.
class ChatApprovalCard extends StatelessWidget {
  const ChatApprovalCard({
    super.key,
    required this.approval,
    required this.disabled,
    required this.onDecision,
  });

  final ChatApprovalRequest approval;
  final bool disabled;
  final void Function(bool approved) onDecision;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isPending = approval.status == ChatApprovalStatus.pending;
    final inputText = chatApprovalInputText(approval.input);
    final muted = textTheme.bodyMedium?.copyWith(color: palette.mutedForeground);
    return CashEnvelope(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      upperTr('Onay fişi'),
                      style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                    ),
                    const SizedBox(height: 4),
                    Text(approval.actionLabel, style: textTheme.titleMedium),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StampLabel(
                upperTr(_statusText(approval.status)),
                color: isPending ? palette.accentForeground : palette.primary,
                tilt: false,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            approval.summary,
            style: textTheme.bodyMedium?.copyWith(
              fontVariations: const <FontVariation>[FontVariation('wght', 600)],
            ),
          ),
          if (approval.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            for (final detail in approval.details)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('-', style: muted),
                    const SizedBox(width: 8),
                    Expanded(child: Text(detail, style: muted)),
                  ],
                ),
              ),
          ],
          if (inputText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.background.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(palette.radius),
                border: Border.all(color: palette.border.withValues(alpha: 0.65)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Text(inputText, style: textTheme.bodySmall),
              ),
            ),
          ],
          if (isPending) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: disabled ? null : () => onDecision(true),
                  icon: disabled
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check),
                  label: const Text('Onayla'),
                ),
                OutlinedButton.icon(
                  onPressed: disabled ? null : () => onDecision(false),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Reddet'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

String _statusText(ChatApprovalStatus status) => switch (status) {
  ChatApprovalStatus.approved => 'Onaylandı',
  ChatApprovalStatus.rejected => 'Reddedildi',
  ChatApprovalStatus.pending => 'Onay bekliyor',
};
