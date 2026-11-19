import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Human-in-the-loop (HITL) approval receipt card matching `ApprovalCard.tsx`.
class ApprovalReceiptCard extends StatelessWidget {
  const ApprovalReceiptCard({
    super.key,
    required this.approval,
    required this.disabled,
    this.onApprove,
    this.onReject,
  });

  final ApprovalRequestItem approval;
  final bool disabled;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isPending = approval.status == 'pending';
    final isApproved = approval.status == 'approved';

    final stampText = isPending
        ? 'Onay bekliyor'
        : isApproved
        ? 'Onaylandı'
        : 'Vazgeçildi';

    return ReceiptTapeCard(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              StampLabel(text: stampText),
              const Spacer(),
              Icon(
                isPending
                    ? LucideIcons.shieldCheck
                    : isApproved
                    ? LucideIcons.circleCheck
                    : LucideIcons.circleX,
                size: 18,
                color: isPending
                    ? c.primary
                    : isApproved
                    ? c.primary
                    : c.destructive,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            approval.actionLabel,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            approval.summary,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: c.mutedForeground, height: 1.45),
          ),
          if (approval.details.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.background.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border.withValues(alpha: 0.75)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: approval.details.map((line) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '• ',
                          style: TextStyle(
                            color: c.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            line,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
          if (isPending) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: disabled ? null : onReject,
                    icon: const Icon(LucideIcons.x, size: 15),
                    label: const Text('Vazgeç'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: disabled ? null : onApprove,
                    icon: const Icon(LucideIcons.check, size: 15),
                    label: const Text('Onayla'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
