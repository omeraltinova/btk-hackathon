import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth_controller.dart';

/// Kid lite mode is driven by `age_status == minor` on the visible identity
/// (the active child profile, or the signed-in account). `role == child` alone
/// is not enough: adult children keep the classic UI.
final isKidModeProvider = Provider<bool>(
  (ref) => ref.watch(authControllerProvider.select((state) => state.identity?.isMinor ?? false)),
);
