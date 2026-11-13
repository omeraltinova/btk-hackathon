import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/features/notifications/application/notifications_controller.dart';
import 'package:cuzdan_kocu/features/notifications/application/seen_insights_controller.dart';
import 'package:cuzdan_kocu/features/notifications/presentation/notifications_sheet.dart';

/// Bell button for app bars. The badge counts unread coach notes (web NotificationBell).
/// Tapping it opens [showNotificationsSheet].
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final insights = ref.watch(notificationsProvider).value ?? const <ProactiveInsight>[];
    final seen = ref.watch(seenInsightIdsProvider);
    final unread = insights.where((insight) => !seen.contains(insight.id)).length;
    return IconButton(
      tooltip: unread > 0 ? 'Bildirimler, $unread yeni' : 'Bildirimler',
      onPressed: () => showNotificationsSheet(context),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        backgroundColor: palette.primary,
        textColor: palette.primaryForeground,
        child: const Icon(Icons.notifications_none),
      ),
    );
  }
}

/// Opens the "Koç notları" panel as a bottom sheet.
Future<void> showNotificationsSheet(BuildContext context) {
  final height = MediaQuery.sizeOf(context).height * 0.72;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SizedBox(height: height, child: const NotificationsSheet()),
  );
}
