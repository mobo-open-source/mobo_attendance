import 'package:flutter/material.dart';

import '../../core/security/app_lock.dart';

/// Hides [child] behind a lock screen while [lock] requires it.
///
/// [child] stays mounted, so unlocking returns to the same screen.
class AppLockOverlay extends StatelessWidget {
  final Widget child;
  final AppLock lock;

  const AppLockOverlay({super.key, required this.child, required this.lock});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: lock,
      builder: (context, _) => Stack(
        children: [
          ExcludeFocus(
            excluding: lock.isHidden,
            child: ExcludeSemantics(excluding: lock.isHidden, child: child),
          ),
          if (lock.isHidden) Positioned.fill(child: _lockScreen(context)),
        ],
      ),
    );
  }

  Widget _lockScreen(BuildContext context) {
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline_rounded, size: 64),
            const SizedBox(height: 16),
            if (lock.hasFailed) ...[
              const Text('Authentication failed. Please try again.'),
              const SizedBox(height: 16),
            ],
            if (lock.isLocked)
              ElevatedButton(
                onPressed: lock.isAuthenticating ? null : lock.unlock,
                child: const Text('Unlock'),
              ),
          ],
        ),
      ),
    );
  }
}
