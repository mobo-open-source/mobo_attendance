import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

/// Summary row shown under [CustomSearchTextField], styled after mobo_rental's
/// `MoboActiveFiltersBadge`, `MoboGroupByPill` and `paginationWidget`.
class MoboListSummaryRow extends StatelessWidget {
  const MoboListSummaryRow({
    super.key,
    required this.filterCount,
    required this.activeLabel,
    required this.noFiltersLabel,
    this.groupByLabel,
    this.rangeText,
    this.canGoPrevious = false,
    this.canGoNext = false,
    this.onPrevious,
    this.onNext,
  });

  final int filterCount;

  /// Already-formatted text for the count badge, e.g. "2 Active".
  final String activeLabel;
  final String noFiltersLabel;
  final String? groupByLabel;

  /// e.g. "1-16/16". Null hides the pagination pill.
  final String? rangeText;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final fill = isDark ? Colors.white : Colors.black;
    final onFill = isDark ? Colors.black : Colors.white;
    final hasGroup = groupByLabel != null && groupByLabel!.isNotEmpty;
    final disabled = theme.colorScheme.onSurface.withAlpha(72);

    TextStyle meta(Color c) =>
        TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c);

    Widget pill(Widget child) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(15),
      ),
      child: child,
    );

    Widget arrow(IconData icon, bool enabled, VoidCallback? onTap) => InkWell(
      onTap: enabled ? onTap : null,
      customBorder: const CircleBorder(),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: HugeIcon(
          icon: icon,
          size: 20,
          color: enabled ? theme.colorScheme.primary : disabled,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minWidth: MediaQuery.sizeOf(context).width - 32,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (filterCount > 0)
                    pill(
                      Text(
                        activeLabel,
                        style: TextStyle(fontSize: 14, color: onFill),
                      ),
                    )
                  else if (!hasGroup)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        noFiltersLabel,
                        style: meta(
                          theme.colorScheme.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  if (hasGroup) ...[
                    if (filterCount > 0) const SizedBox(width: 6),
                    pill(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.layers, size: 14, color: onFill),
                          const SizedBox(width: 4),
                          Text(groupByLabel!, style: meta(onFill)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              if (rangeText != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2B2B2B)
                            : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : Colors.black.withValues(alpha: 0.05),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: isDark
                                ? Colors.black.withValues(alpha: 0.25)
                                : Colors.black.withValues(alpha: 0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Text(
                        rangeText!,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (canGoPrevious || canGoNext) ...[
                      const SizedBox(width: 12),
                      arrow(
                        HugeIcons.strokeRoundedArrowLeft01,
                        canGoPrevious,
                        onPrevious,
                      ),
                      const SizedBox(width: 3),
                      arrow(
                        HugeIcons.strokeRoundedArrowRight01,
                        canGoNext,
                        onNext,
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
