import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/ledger_tokens.dart';

/// Persistent banner shown when a parent is viewing/managing a child profile.
/// Mirrors `frontend/components/ActiveProfileBanner.tsx`.
class ActiveProfileBanner extends StatelessWidget {
  const ActiveProfileBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    if (!appState.isSwitchedChild) return const SizedBox.shrink();

    final child = appState.activeUser!;
    final palette = context.ledger;

    return Material(
      color: palette.primary,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.child_care_rounded, size: 18, color: palette.onPrimary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Aktif çocuk profili: ${child.name}${child.isKid ? ' (Çocuk Modu)' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: palette.onPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: () => appState.returnToParentProfile(),
                style: FilledButton.styleFrom(
                  backgroundColor: palette.onPrimary,
                  foregroundColor: palette.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.arrow_back_rounded, size: 15),
                label: const Text('Dön'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
