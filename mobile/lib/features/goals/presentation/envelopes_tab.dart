import 'package:flutter/material.dart';

// SHARED API (owned by the envelopes feature). The zarf (envelope) budget view
// embedded in the Hedefler/Zarflar screen. `selectedSlug` opens one envelope.
class EnvelopesTab extends StatelessWidget {
  const EnvelopesTab({super.key, this.selectedSlug});

  final String? selectedSlug;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
