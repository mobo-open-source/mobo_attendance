import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/language/translate_widget.dart';
import '../../globals.dart';

/// Mobo-style confirmation popup (centred tinted icon, title, message,
/// outlined Cancel on the left and filled action on the right).
///
/// Resolves to `true` when the user confirms, otherwise `false`/`null`.
Future<bool?> showMoboConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? itemName,
  String confirmLabel = 'Delete',
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  const accent = AppStyle.primaryColor;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));

  return showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  HugeIcons.strokeRoundedAlert02,
                  size: 26,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(height: 12),
            tr(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            if (itemName != null && itemName.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                itemName,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ],
            const SizedBox(height: 8),
            tr(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      minimumSize: const Size(0, 48),
                      side: const BorderSide(color: accent, width: 1.5),
                      shape: shape,
                    ),
                    child: tr(
                      'Cancel',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 48),
                      shape: shape,
                    ),
                    child: tr(
                      confirmLabel,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
