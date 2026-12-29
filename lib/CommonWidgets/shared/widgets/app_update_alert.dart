import 'package:flutter/material.dart';
import 'package:upgrader/upgrader.dart';

import '../../globals.dart';

/// One Upgrader for the whole app, so the store check runs once per launch.
/// No store link is set: it finds the listing from the package ID / bundle ID.
final Upgrader appUpgrader = Upgrader(
  durationUntilAlertAgain: const Duration(days: 3), // "Maybe Later" = 3 days
);

/// Shows the "Update Required" dialog when a newer version is on the Play
/// Store / App Store. To force an update, add
/// `[Minimum supported app version: x.y.z]` to the store description.
class AppUpdateAlert extends UpgradeAlert {
  AppUpdateAlert({super.key, Upgrader? upgrader, super.child})
    : super(
        upgrader: upgrader ?? appUpgrader,
        showIgnore: false, // no "Ignore" button
        barrierDismissible: false, // tapping outside doesn't close it
      );

  @override
  UpgradeAlertState createState() => _AppUpdateAlertState();
}

class _AppUpdateAlertState extends UpgradeAlertState {
  // Back button can't close a forced update.
  @override
  bool onCanPop() => !widget.upgrader.blocked();

  @override
  Widget alertDialog(
    Key? key,
    String title,
    String message,
    String? releaseNotes,
    BuildContext context,
    bool cupertino,
    UpgraderMessages messages,
  ) {
    // true when the installed version is below the store's minimum version
    final forced = widget.upgrader.blocked();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Dialog(
      key: key,
      backgroundColor: isDark ? const Color(0xFF212121) : Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset(
                'assets/update_logo.gif',
                width: 110,
                height: 110,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Update Required',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 24,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'A new version of Mobo is available with improved performance, '
              'bug fixes and new features.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                fontSize: 14,
                height: 1.5,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => onUserUpdated(context, !forced), // opens store
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppStyle.primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Update Now',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            if (!forced) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => onUserLater(context, true), // hides 3 days
                child: Text(
                  'Maybe Later',
                  style: TextStyle(
                    color: AppStyle.primaryColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
