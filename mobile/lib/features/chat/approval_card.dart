/// Tool approval receipt card — Flutter port of the `ApprovalCard` section
/// in the web's ChatStream.tsx. Renders the action the coach wants to take
/// and, while pending, Onayla/Reddet buttons.
library;

import 'package:flutter/material.dart';

import '../../shared/widgets.dart';

class ApprovalCard extends StatelessWidget {
  final String approvalId;
  final String toolName;
  final String actionLabel;
  final String summary;
  final List<String> details;
  final Map<String, dynamic> input;
  final String status; // pending | approved | rejected

  /// Disables the decision buttons (while a response is streaming).
  final bool disabled;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const ApprovalCard({
    super.key,
    required this.approvalId,
    required this.toolName,
    required this.actionLabel,
    required this.summary,
    required this.details,
    required this.input,
    required this.status,
    this.disabled = false,
    required this.onApprove,
    required this.onReject,
  });

  static String _statusText(String status) {
    switch (status) {
      case 'approved':
        return 'Onaylandı';
      case 'rejected':
        return 'Reddedildi';
      default:
        return 'Onay bekliyor';
    }
  }

  static Color _statusColor(BuildContext context, String status) {
    final scheme = Theme.of(context).colorScheme;
    return status == 'pending' ? scheme.tertiary : scheme.primary;
  }

  /// Web parity for `renderApprovalInput`: `key: value` entries joined with
  /// " · ", skipping null values and the `message` key.
  static String renderApprovalInput(Map<String, dynamic> input) {
    final parts = <String>[];
    for (final entry in input.entries) {
      if (entry.value == null || entry.key == 'message') continue;
      parts.add('${entry.key}: ${entry.value}');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pending = status == 'pending';
    final inputText = renderApprovalInput(input);

    return LedgerCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Eyebrow('Onay fişi'),
                    const SizedBox(height: 4),
                    Text(
                      actionLabel,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StampChip(
                _statusText(status),
                color: _statusColor(context, status),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            summary,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: scheme.onSurface,
            ),
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final detail in details)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('-  '),
                        Expanded(child: Text(detail)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
          if (inputText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: scheme.outline.withValues(alpha: 0.65)),
                color: scheme.surface.withValues(alpha: 0.55),
              ),
              child: Text(
                inputText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  color: scheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: disabled ? null : onApprove,
                  icon: disabled
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Onayla'),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: disabled ? null : onReject,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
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
