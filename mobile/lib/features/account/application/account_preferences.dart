import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/storage/app_preferences.dart';

const String _emailSummaryKey = 'cuzdan-kocu.email-summary.enabled';

/// Weekly e-mail summary switch. It is a device-only preference: nothing is sent yet.
class EmailSummaryController extends Notifier<bool> {
  @override
  bool build() {
    ref.watch(activeScopeProvider);
    return ref.read(sharedPreferencesProvider).getBool(_emailSummaryKey) ?? false;
  }

  void set(bool enabled) {
    state = enabled;
    unawaited(ref.read(sharedPreferencesProvider).setBool(_emailSummaryKey, enabled));
  }
}

final emailSummaryProvider = NotifierProvider<EmailSummaryController, bool>(
  EmailSummaryController.new,
);
