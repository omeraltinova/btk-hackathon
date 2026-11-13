import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cuzdan_kocu/core/auth/auth_controller.dart';
import 'package:cuzdan_kocu/core/models/misc_models.dart';
import 'package:cuzdan_kocu/features/account/data/memory_repository.dart';

/// Koç hafızası rows for the visible profile. Refetches when the profile changes.
class MemoryController extends AsyncNotifier<List<MemoryEntry>> {
  @override
  Future<List<MemoryEntry>> build() async {
    ref.watch(activeScopeProvider);
    return MemoryRepository(ref.read(apiClientProvider)).list();
  }

  /// Deletes one row on the server, then drops it from the list.
  Future<void> remove(String key) async {
    await MemoryRepository(ref.read(apiClientProvider)).delete(key);
    final current = state.value;
    if (current == null || !ref.mounted) return;
    state = AsyncData(current.where((entry) => entry.key != key).toList(growable: false));
  }
}

final memoryProvider = AsyncNotifierProvider<MemoryController, List<MemoryEntry>>(
  MemoryController.new,
);
