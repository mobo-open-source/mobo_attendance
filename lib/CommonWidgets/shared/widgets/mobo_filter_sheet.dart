import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../core/language/translate_widget.dart';
import '../../globals.dart';

/// A selectable filter chip. Options sharing a [group] are listed together
/// under that heading (e.g. "Status", "Stages"); ungrouped options form one
/// untitled row.
class MoboFilterOption {
  const MoboFilterOption({required this.id, required this.label, this.group});
  final String id;
  final String label;
  final String? group;
}

/// A group-by choice. [subOptions] (e.g. date units) are shown as a nested
/// radio list while this option is selected.
class MoboGroupOption {
  const MoboGroupOption({
    required this.id,
    required this.label,
    this.description,
    this.subOptions = const [],
    this.defaultSubOption,
  });
  final String id;
  final String label;
  final String? description;
  final List<MoboFilterOption> subOptions;
  final String? defaultSubOption;
}

class MoboFilterResult {
  const MoboFilterResult({
    required this.filterIds,
    required this.groupBy,
    required this.subOption,
  });
  final List<String> filterIds;
  final String? groupBy;
  final String? subOption;
}

/// Filter & Group By bottom sheet, identical in layout to mobo_crm's
/// `PremiumFilterBottomSheet`: 80%-height sheet with drag handle, Filter /
/// Group By tabs, "Active Filters" chips, grouped choice chips, a radio list
/// for grouping, and Clear All / Apply buttons.
///
/// Everything is a draft until Apply. Pass an empty [groupBys] to get a
/// filter-only sheet (no tab bar). [extraFilterBuilder] appends custom content
/// to the Filter tab; it receives a setState for the sheet.
Future<void> showMoboFilterSheet({
  required BuildContext context,
  required List<MoboFilterOption> filters,
  required List<MoboGroupOption> groupBys,
  required List<String> selectedFilterIds,
  required String? groupBy,
  String? subOption,
  required ValueChanged<MoboFilterResult> onApply,
  required VoidCallback onClearAll,
  String title = 'Filter & Group By',
  String groupByHeading = 'Group by',
  Widget Function(BuildContext context, StateSetter setSheetState)?
  extraFilterBuilder,
}) {
  return showModalBottomSheet<void>(
    isScrollControlled: true,
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => _MoboFilterSheet(
      filters: filters,
      groupBys: groupBys,
      selectedFilterIds: selectedFilterIds,
      groupBy: groupBy,
      subOption: subOption,
      onApply: onApply,
      onClearAll: onClearAll,
      title: title,
      groupByHeading: groupByHeading,
      extraFilterBuilder: extraFilterBuilder,
    ),
  );
}

class _MoboFilterSheet extends StatefulWidget {
  const _MoboFilterSheet({
    required this.filters,
    required this.groupBys,
    required this.selectedFilterIds,
    required this.groupBy,
    required this.subOption,
    required this.onApply,
    required this.onClearAll,
    required this.title,
    required this.groupByHeading,
    required this.extraFilterBuilder,
  });

  final List<MoboFilterOption> filters;
  final List<MoboGroupOption> groupBys;
  final List<String> selectedFilterIds;
  final String? groupBy;
  final String? subOption;
  final ValueChanged<MoboFilterResult> onApply;
  final VoidCallback onClearAll;
  final String title;
  final String groupByHeading;
  final Widget Function(BuildContext, StateSetter)? extraFilterBuilder;

  @override
  State<_MoboFilterSheet> createState() => _MoboFilterSheetState();
}

class _MoboFilterSheetState extends State<_MoboFilterSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() {
      if (mounted) setState(() {});
    });

  late Set<String> _filterIds = {...widget.selectedFilterIds};
  late String? _groupBy = widget.groupBy;
  late String? _subOption = widget.subOption;

  bool get _hasGroupBy => widget.groupBys.isNotEmpty;
  Color get _primary => AppStyle.primaryColor;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _toggle(String id) => setState(() {
    if (!_filterIds.remove(id)) _filterIds.add(id);
  });

  /// One side inset for everything in the sheet (as in Mobo Events): title,
  /// tabs, chips, headings, Group By rows and footer all start on one line.
  static const double _inset = 16;

  Color _wash(bool isDark) =>
      isDark ? Colors.grey[700]! : const Color(0xFFFAEFF2);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E1E1E) : Colors.grey[50];

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: const EdgeInsets.symmetric(horizontal: _inset),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle.
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            _header(isDark),
            if (_hasGroupBy) ...[const SizedBox(height: 8), _tabBar(isDark)],
            Expanded(
              child: (!_hasGroupBy || _tabs.index == 0)
                  ? _filtersTab(isDark)
                  : _groupByTab(isDark),
            ),
            _bottomActions(isDark),
          ],
        ),
      ),
    );
  }

  Widget _header(bool isDark) {
    return Row(
      children: [
        Expanded(
          child: tr(
            widget.title,
            maxLines: 1,
            style: TextStyle(
              color: isDark ? Colors.white : const Color(0xFF101010),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedCancel01,
            size: 20,
            color: isDark ? Colors.white : const Color(0xFF101010),
          ),
        ),
      ],
    );
  }

  Widget _tabBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: TabBar(
        controller: _tabs,
        indicator: BoxDecoration(
          color: _primary,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorPadding: const EdgeInsets.all(4),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: isDark ? Colors.grey[400] : Colors.grey[600],
        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 14,
        ),
        splashFactory: NoSplash.splashFactory,
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        tabs: [
          Tab(height: 48, child: tr('Filter')),
          Tab(height: 48, child: tr('Group By')),
        ],
      ),
    );
  }

  // ---- Filter tab ---------------------------------------------------------

  /// Options bucketed by [MoboFilterOption.group], in first-seen order.
  Map<String?, List<MoboFilterOption>> get _byGroup {
    final out = <String?, List<MoboFilterOption>>{};
    for (final f in widget.filters) {
      out.putIfAbsent(f.group, () => []).add(f);
    }
    return out;
  }

  Widget _filtersTab(bool isDark) {
    final groups = _byGroup;
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _activeSelections(isDark, groups),
          for (final entry in groups.entries) _filterGroup(isDark, entry),
          if (widget.extraFilterBuilder != null)
            widget.extraFilterBuilder!(context, (fn) => setState(fn)),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _activeSelections(
    bool isDark,
    Map<String?, List<MoboFilterOption>> groups,
  ) {
    final chips = <Widget>[];
    groups.forEach((title, options) {
      final selected = options.where((o) => _filterIds.contains(o.id)).toList();
      if (selected.isEmpty) return;
      if (title == null) {
        // Untitled group: one chip per ticked option.
        for (final o in selected) {
          chips.add(
            _activeChip(isDark, o.label, () => _toggle(o.id), translate: true),
          );
        }
      } else {
        chips.add(
          _activeChip(
            isDark,
            '$title (${selected.length})',
            () => setState(() {
              for (final o in options) {
                _filterIds.remove(o.id);
              }
            }),
          ),
        );
      }
    });
    if (chips.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 12),
          child: tr(
            'Active Filters',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _primary,
            ),
          ),
        ),
        Wrap(spacing: 8, runSpacing: 8, children: chips),
      ],
    );
  }

  Widget _activeChip(
    bool isDark,
    String label,
    VoidCallback onRemove, {
    bool translate = false,
  }) {
    final style = TextStyle(
      fontSize: 12,
      color: _primary,
      fontWeight: FontWeight.w500,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Color.alphaBlend(
                _primary.withOpacity(0.3),
                const Color(0xFF1E1E1E),
              )
            : const Color(0xFFFAEFF2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _primary.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          translate ? tr(label, style: style) : Text(label, style: style),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: onRemove,
            child: HugeIcon(
              icon: HugeIcons.strokeRoundedMultiplicationSign,
              size: 14,
              color: _primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterGroup(
    bool isDark,
    MapEntry<String?, List<MoboFilterOption>> g,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (g.key != null)
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 12),
            child: tr(
              g.key!,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          )
        else
          const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final o in g.value) _chipOption(isDark, o)],
        ),
      ],
    );
  }

  /// Option chip as in Mobo Events: 7×11 padding inside a 1px outline, 8px
  /// corners, 13px text.
  Widget _chipOption(bool isDark, MoboFilterOption option) {
    final selected = _filterIds.contains(option.id);
    final Color fill;
    final Color outline;
    final Color text;
    if (selected) {
      fill = _primary;
      outline = _primary;
      text = Colors.white;
    } else if (isDark) {
      fill = Colors.grey[700]!;
      outline = Colors.grey[600]!;
      text = Colors.white;
    } else {
      fill = _wash(isDark);
      outline = Colors.grey[300]!;
      text = Colors.black87;
    }
    return GestureDetector(
      onTap: () => _toggle(option.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 11),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: outline),
        ),
        child: tr(
          option.label,
          style: TextStyle(
            color: text,
            fontSize: 13,
            fontWeight: selected || isDark ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  // ---- Group By tab -------------------------------------------------------

  /// Spaced as in Mobo Events: 20 above the heading and below it, 16 above
  /// and below each option's text, and 10 either side of the rule under None.
  Widget _groupByTab(bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          tr(
            widget.groupByHeading,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey[200] : Colors.grey[800],
            ),
          ),
          const SizedBox(height: 20),
          _radio(
            isDark,
            title: 'None',
            description: 'Display as a simple list',
            selected: _groupBy == null,
            onTap: () => setState(() {
              _groupBy = null;
              _subOption = null;
            }),
          ),
          const SizedBox(height: 10),
          Divider(
            color: isDark ? Colors.grey[700] : Colors.grey[300],
            thickness: 1,
            height: 1,
          ),
          const SizedBox(height: 10),
          for (final g in widget.groupBys) ...[
            _radio(
              isDark,
              title: g.label,
              description: g.description ?? 'Group by ${g.label.toLowerCase()}',
              selected: _groupBy == g.id,
              onTap: () => setState(() {
                _groupBy = g.id;
                _subOption = g.subOptions.isEmpty
                    ? null
                    : (_subOption ?? g.defaultSubOption);
              }),
            ),
            if (_groupBy == g.id && g.subOptions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 36),
                child: Column(
                  children: [
                    for (final sub in g.subOptions)
                      _radio(
                        isDark,
                        title: sub.label,
                        selected: _subOption == sub.id,
                        dense: true,
                        onTap: () => setState(() => _subOption = sub.id),
                      ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  /// A group-by choice: a drawn radio, a title and a line saying what it does.
  /// The whole row is the tap target.
  Widget _radio(
    bool isDark, {
    required String title,
    String? description,
    required bool selected,
    required VoidCallback onTap,
    bool dense = false,
  }) {
    final secondary = isDark ? Colors.grey[400]! : Colors.grey[600]!;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: dense ? 10 : 16),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeInOut,
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? _primary : secondary,
                    width: selected ? 2 : 1.5,
                  ),
                ),
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeInOut,
                  scale: selected ? 1 : 0,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    tr(
                      title,
                      style: TextStyle(
                        fontSize: dense ? 14 : 16,
                        fontWeight: dense ? FontWeight.w400 : FontWeight.w500,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    if (description != null) ...[
                      const SizedBox(height: 3),
                      tr(
                        description,
                        style: TextStyle(fontSize: 12, color: secondary),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Actions ------------------------------------------------------------

  Widget _bottomActions(bool isDark) {
    // Both buttons are built the Mobo Events way (MoboButton): fixed 48px
    // height, 20×12 inner padding, 12px corners and the same 16px bold,
    // single-line label, so the pair sits level and edge to edge.
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const padding = EdgeInsets.symmetric(horizontal: 20, vertical: 12);
    const minimumSize = Size(0, 48);

    Widget label(String text) => tr(
      text,
      maxLines: 1,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(
          height: 1,
          thickness: 1,
          color: isDark ? Colors.grey[800] : Colors.grey.shade200,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    widget.onClearAll();
                    Navigator.pop(context);
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primary,
                    backgroundColor: Colors.transparent,
                    minimumSize: minimumSize,
                    padding: padding,
                    side: BorderSide(color: _primary, width: 1.5),
                    shape: shape,
                  ),
                  child: label('Clear All'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    widget.onApply(
                      MoboFilterResult(
                        filterIds: _filterIds.toList(),
                        groupBy: _groupBy,
                        subOption: _subOption,
                      ),
                    );
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    minimumSize: minimumSize,
                    padding: padding,
                    shape: shape,
                  ),
                  child: label('Apply'),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16 + MediaQuery.of(context).padding.bottom),
      ],
    );
  }
}
