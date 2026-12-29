import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

/// Selected-employee card, laid out like the Mobo Billing "Create Invoice"
/// selected-customer tile: flat white card (elevation 1, 12px radius, 16px
/// padding), avatar + name + × on the first row, grey info pills beneath.
class MoboEmployeeTile extends StatelessWidget {
  final Widget avatar; // should be sized for radius 20 (40px)
  final String name;
  final String? job;
  final String? email;
  final VoidCallback? onRemove;

  const MoboEmployeeTile({
    super.key,
    required this.avatar,
    required this.name,
    this.job,
    this.email,
    this.onRemove,
  });

  bool _ok(String? s) =>
      s != null &&
      s.isNotEmpty &&
      s.toLowerCase() != 'false' &&
      s.toLowerCase() != 'null';

  Widget _chip(IconData icon, String value, bool isDark) {
    return Container(
      margin: const EdgeInsets.only(right: 8, bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HugeIcon(
            icon: icon,
            size: 14,
            color: isDark ? Colors.grey[400]! : Colors.grey[600]!,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: EdgeInsets.zero,
      // Billing's theme gives every Card a transparent shadow and surface
      // tint, so its tile reads flat on the form card.
      elevation: 1,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: isDark ? Colors.grey[800] : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: ClipOval(
                    child: FittedBox(fit: BoxFit.cover, child: avatar),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    icon: HugeIcon(
                      icon: HugeIcons.strokeRoundedCancel01,
                      // This app's hugeicons (icon-font) glyph fills more of
                      // its box than billing's SVG one, so it is drawn a
                      // little smaller and softer to match the thin × there.
                      size: 20,
                      color: isDark ? Colors.white70 : Colors.grey[700]!,
                    ),
                    onPressed: onRemove,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              children: [
                if (_ok(job)) _chip(HugeIcons.strokeRoundedWork, job!, isDark),
                if (_ok(email))
                  _chip(HugeIcons.strokeRoundedMail01, email!, isDark),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
