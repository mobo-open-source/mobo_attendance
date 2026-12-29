import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_attendance/CommonWidgets/globals.dart';

/// Dialog shown when user is about to lose unsaved data.
///
/// Common use cases:
/// • Leaving form without saving
/// • Navigating away with unsaved edits
/// • Switching company / workspace with pending changes
///
/// Returns:
/// • true  → User confirmed action (Leave / Discard)
/// • false → User cancelled action (Stay / Keep Editing)
/// • null  → Dialog dismissed (rare case)
class DataLossWarningDialog extends StatelessWidget {
  final String title;
  final String message;

  /// Text shown on confirm action button.
  final String confirmText;

  /// Text shown on cancel button.
  final String cancelText;

  const DataLossWarningDialog({
    super.key,
    required this.title,
    required this.message,
    this.confirmText = 'Leave',
    this.cancelText = 'Stay',
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppStyle.primaryColor;

    // Same design as the Mobo Events "back" dialog.
    return Dialog(
      backgroundColor: isDark ? Colors.grey[850] : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              height: 60,
              width: 60,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.orangeAccent
                    : Colors.orangeAccent.withAlpha(30),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(12),
              child: HugeIcon(
                icon: HugeIcons.strokeRoundedAlert02,
                color: isDark ? Colors.white : Colors.orangeAccent,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.white : Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(120, 40),
                      backgroundColor: isDark ? Colors.grey[850] : Colors.white,
                      side: BorderSide(color: primaryColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      cancelText,
                      style: TextStyle(color: primaryColor),
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(120, 40),
                      backgroundColor: primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      confirmText,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Helper method to show dialog easily.
  ///
  /// Example:
  /// ```dart
  /// final shouldLeave = await DataLossWarningDialog.show(
  ///   context: context,
  ///   title: "Discard Changes?",
  ///   message: "You have unsaved changes.",
  /// );
  /// ```
  static Future<bool?> show({
    required BuildContext context,
    required String title,
    required String message,
    String confirmText = 'Discard',
    String cancelText = 'Keep Editing',
  }) {
    return showDialog<bool>(
      context: context,

      /// Prevents closing dialog by tapping outside
      barrierDismissible: false,
      builder: (_) => DataLossWarningDialog(
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
      ),
    );
  }
}
