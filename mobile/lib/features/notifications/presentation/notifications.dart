import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/widgets/state_views.dart';

/// Bell button for app bars. Opens [showNotificationsSheet].
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Bildirimler',
      icon: const Icon(Icons.notifications_none),
      onPressed: () => showNotificationsSheet(context),
    );
  }
}

Future<void> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => const SafeArea(
      child: EmptyState(icon: Icons.notifications_none, title: 'Bildirimler yakında'),
    ),
  );
}
