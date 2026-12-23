import 'package:mobo_attendance/CommonWidgets/shared/widgets/mobo_outlined_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:lottie/lottie.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../CommonWidgets/core/language/translate_widget.dart';
import '../../../../CommonWidgets/core/providers/language_provider.dart';
import '../../../../CommonWidgets/globals.dart';
import '../../../../CommonWidgets/shared/widgets/custom_search_textfield.dart';
import '../../../../CommonWidgets/shared/widgets/mobo_filter_sheet.dart';
import '../../../../CommonWidgets/shared/widgets/mobo_list_summary_row.dart';
import '../../../../Rating/review_service.dart';
import '../bloc/pending_leave_bloc.dart';

/// Entry point widget for the Pending Leaves approval screen (HR/Manager view).
///
/// Delegates rendering to the stateful [PendingLeaveView].
class PendingLeavePage extends StatelessWidget {
  const PendingLeavePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const PendingLeaveView();
  }
}

/// Stateful UI for displaying and managing pending leave requests.
///
/// Features:
/// - Search by name, date, or leave type
/// - Filter by approval stage (First Approval, Second Approval)
/// - Group by type / status / start date (with time unit selection)
/// - Pagination (prev/next arrows + range display)
/// - Pull-to-refresh
/// - Collapsible grouped sections
/// - Approve / Validate / Refuse buttons per leave (with loading state)
/// - Empty state with animation + "clear filters" suggestion
/// - Shimmer loading placeholder
class PendingLeaveView extends StatefulWidget {
  const PendingLeaveView({super.key});

  @override
  State<PendingLeaveView> createState() => _PendingLeaveViewState();
}

class _PendingLeaveViewState extends State<PendingLeaveView> {
  final TextEditingController _searchController = TextEditingController();

  /// Maps user-friendly filter labels → technical filter keys used in bloc
  final Map<String, String> filterTechnicalNames = {
    "First Approval": "first_Approval",
    "Second Approval": "second_Approval",
  };

  /// Maps user-friendly group labels → technical group keys
  final Map<String, String> groupTechnicalNames = {
    "Type": "type",
    "Status": "status",
    "Start Date": "start_date",
  };

  /// Available granularity options when grouping by start date
  final Map<String, String> startDateUnits = {
    "Year": "year",
    "Quarter": "quarter",
    "Month": "month",
    "Week": "week",
    "Day": "day",
  };

  static Map<String, Map<String, String>> _digitMaps = {
    'ar': {
      '0': '٠',
      '1': '١',
      '2': '٢',
      '3': '٣',
      '4': '٤',
      '5': '٥',
      '6': '٦',
      '7': '٧',
      '8': '٨',
      '9': '٩',
    },
    'fa': {
      '0': '۰',
      '1': '۱',
      '2': '۲',
      '3': '۳',
      '4': '۴',
      '5': '۵',
      '6': '۶',
      '7': '۷',
      '8': '۸',
      '9': '۹',
    },
    'ur': {
      '0': '۰',
      '1': '۱',
      '2': '۲',
      '3': '۳',
      '4': '۴',
      '5': '۵',
      '6': '۶',
      '7': '۷',
      '8': '۸',
      '9': '۹',
    },
    'bn': {
      '0': '০',
      '1': '১',
      '2': '২',
      '3': '৩',
      '4': '৪',
      '5': '৫',
      '6': '৬',
      '7': '৭',
      '8': '৮',
      '9': '৯',
    },
    'th': {
      '0': '๐',
      '1': '๑',
      '2': '๒',
      '3': '๓',
      '4': '๔',
      '5': '๕',
      '6': '๖',
      '7': '๗',
      '8': '๘',
      '9': '๙',
    },
    'my': {
      '0': '၀',
      '1': '၁',
      '2': '၂',
      '3': '၃',
      '4': '၄',
      '5': '၅',
      '6': '၆',
      '7': '၇',
      '8': '၈',
      '9': '၉',
    },
  };

  /// Converts Latin digits (0-9) to locale-specific native digits
  String localeNumber(String input, String locale) {
    final code = locale.split('_').first.toLowerCase();
    final map = _digitMaps[code];
    if (map == null) return input;

    map.forEach((latin, native) {
      input = input.replaceAll(latin, native);
    });
    return input;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Pull-to-refresh handler — reloads from page 0
  Future<void> _onRefresh() async {
    context.read<PendingLeaveBloc>().add(
      const FetchPendingLeaves(page: 0, isPagination: true),
    );
  }

  /// Opens the shared Filter & Group By sheet (draft until Apply).
  void _openFilterGroupBySheet(BuildContext context) {
    final bloc = context.read<PendingLeaveBloc>();
    final s = bloc.state;
    bloc.add(
      InitializeTempFilters(
        filters: s.selectedFilters,
        groupBy: s.selectedGroupBy,
        startDateUnit: s.selectedStartDateUnit,
      ),
    );

    showMoboFilterSheet(
      context: context,
      filters: [
        for (final e in filterTechnicalNames.entries)
          MoboFilterOption(id: e.value, label: e.key),
      ],
      groupBys: [
        for (final e in groupTechnicalNames.entries)
          MoboGroupOption(
            id: e.value,
            label: e.key,
            subOptions: e.value == 'start_date'
                ? [
                    for (final u in startDateUnits.entries)
                      MoboFilterOption(id: u.value, label: u.key),
                  ]
                : const [],
            defaultSubOption: e.value == 'start_date'
                ? s.selectedStartDateUnit
                : null,
          ),
      ],
      selectedFilterIds: s.selectedFilters,
      groupBy: s.selectedGroupBy.isEmpty ? null : s.selectedGroupBy,
      subOption: s.selectedGroupBy == 'start_date'
          ? s.selectedStartDateUnit
          : null,
      onApply: (result) {
        bloc.add(UpdateTempFilters(result.filterIds));
        // Empty groupBy means "none" in the bloc.
        final groupBy = result.groupBy ?? '';
        bloc.add(
          UpdateTempGroupBy(
            groupBy: groupBy,
            startDateUnit: groupBy == 'start_date' ? result.subOption : null,
          ),
        );
        bloc.add(ApplyFiltersAndGroupBy());
      },
      onClearAll: () => bloc.add(ClearAllPendingFiltersAndGroupBy()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final translationService = context.read<LanguageProvider>();
    final locale = translationService.currentCode;

    return Scaffold(
      backgroundColor: isDark ? AppStyle.darkScaffold : Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        leading: IconButton(
          icon: Icon(
            HugeIcons.strokeRoundedArrowLeft01,
            color: isDark ? Colors.white : Colors.black,
            size: 28,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: tr(
          "Pending Leaves",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : Colors.black,
          ),
        ),
      ),
      body: BlocConsumer<PendingLeaveBloc, PendingLeaveState>(
        listener: (context, state) {
          if (state is ShowRatingDialog) {
            ReviewService().trackSignificantEvent();
            ReviewService().checkAndShowRating(context);
          }
        },
        builder: (context, state) {
          return Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 17,
                      vertical: 10,
                    ),
                    child: CustomSearchTextField(
                      controller: _searchController,
                      hintText: translationService.getCached(
                        'Search by Name, Date and Time-off type',
                      ),
                      filterTooltip: translationService.getCached(
                        'Filter & Group By',
                      ),
                      onFilterTap: () => _openFilterGroupBySheet(context),
                      onChanged: (value) {
                        context.read<PendingLeaveBloc>().add(
                          UpdatePendingSearchQuery(value),
                        );
                      },
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final groupDisplayMap = {
                        "type": "Type",
                        "status": "Status",
                        "start_date": "Start Date",
                      };
                      String? groupLabel;
                      if (state.selectedGroupBy.isNotEmpty) {
                        groupLabel =
                            groupDisplayMap[state.selectedGroupBy] ??
                            state.selectedGroupBy.replaceAll('_', ' ');
                        if (state.selectedGroupBy == "start_date" &&
                            state.selectedStartDateUnit.isNotEmpty) {
                          final unitMap = {
                            "year": "Year",
                            "quarter": "Quarter",
                            "month": "Month",
                            "week": "Week",
                            "day": "Day",
                          };
                          final unitDisplay =
                              unitMap[state.selectedStartDateUnit] ??
                              state.selectedStartDateUnit;
                          groupLabel = "Start Date ($unitDisplay)";
                        }
                        groupLabel =
                            translationService.getCached(groupLabel) ??
                            groupLabel;
                      }
                      final hasNext =
                          (state.currentPage + 1) * state.itemsPerPage <
                          state.totalCount;
                      return MoboListSummaryRow(
                        filterCount: state.selectedFilters.length,
                        activeLabel:
                            '${localeNumber(state.selectedFilters.length.toString(), locale)} ${translationService.getCached('Active') ?? 'Active'}',
                        noFiltersLabel:
                            translationService.getCached(
                              'No filters applied',
                            ) ??
                            'No filters applied',
                        groupByLabel: groupLabel,
                        rangeText:
                            "${localeNumber(state.pageRange.toString(), locale)}/${localeNumber(state.totalCount.toString(), locale)}",
                        canGoPrevious: state.currentPage > 0,
                        canGoNext: hasNext,
                        onPrevious: () => context.read<PendingLeaveBloc>().add(
                          FetchPendingLeaves(
                            page: state.currentPage - 1,
                            isPagination: true,
                          ),
                        ),
                        onNext: () => context.read<PendingLeaveBloc>().add(
                          FetchPendingLeaves(
                            page: state.currentPage + 1,
                            isPagination: true,
                          ),
                        ),
                      );
                    },
                  ),
                  Expanded(
                    child: state.isLoading
                        ? _buildShimmerList(isDark)
                        : state.leaves.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Lottie.asset(
                                  'assets/empty_ghost.json',
                                  width: 300,
                                  height: 300,
                                  fit: BoxFit.contain,
                                  repeat: true,
                                  animate: true,
                                ),
                                tr(
                                  'No leaves found',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF1A1A1A),
                                  ),
                                ),
                                if (state.selectedFilters.isNotEmpty ||
                                    (state.selectedGroupBy.isNotEmpty)) ...[
                                  const SizedBox(height: 8),
                                  tr(
                                    'Try adjusting your filter',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.normal,
                                      color: isDark
                                          ? Colors.white60
                                          : Colors.black54,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  OutlinedButton(
                                    onPressed: () {
                                      context.read<PendingLeaveBloc>().add(
                                        ClearAllPendingFiltersAndGroupBy(),
                                      );
                                    },
                                    style: MoboOutlinedStyle.button,
                                    child: tr(
                                      'Clear All Filters',
                                      style: MoboOutlinedStyle.label,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : _buildLeavesList(context, state, isDark),
                  ),
                ],
              ),
              if (state.isPageLoading)
                Center(
                  child: LoadingAnimationWidget.staggeredDotsWave(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : AppStyle.primaryColor,
                    size: 50,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  /// Shimmer placeholder shown during initial or full data load
  Widget _buildShimmerList(bool isDark) {
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    final highlightColor = isDark ? Colors.grey[700]! : Colors.grey[100]!;

    return ListView.builder(
      itemCount: 10,
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: ListTile(
            title: Container(height: 16, color: Colors.white),
            subtitle: Container(
              height: 14,
              margin: EdgeInsets.only(top: 8),
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  /// Main list builder — flat list or grouped collapsible cards
  Widget _buildLeavesList(
    BuildContext context,
    PendingLeaveState state,
    bool isDark,
  ) {
    if (state.selectedGroupBy.isEmpty) {
      return RefreshIndicator(
        onRefresh: _onRefresh,
        color: AppStyle.primaryColor,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: state.leaves.length,
          itemBuilder: (_, index) => _leaveCard(state.leaves[index], isDark),
        ),
      );
    }
    final grouped = state.groupedLeaves;
    if (grouped.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Lottie.asset(
              'assets/empty_ghost.json',
              width: 300,
              height: 300,
              fit: BoxFit.contain,
              repeat: true,
              animate: true,
            ),
            tr(
              'No leaves found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
            if (state.selectedFilters.isNotEmpty ||
                (state.selectedGroupBy.isNotEmpty)) ...[
              const SizedBox(height: 8),
              tr(
                'Try adjusting your filter',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.normal,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () {
                  context.read<PendingLeaveBloc>().add(
                    ClearAllPendingFiltersAndGroupBy(),
                  );
                },
                style: MoboOutlinedStyle.button,
                child: tr('Clear All Filters', style: MoboOutlinedStyle.label),
              ),
            ],
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: AppStyle.primaryColor,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: grouped.length,
        itemBuilder: (_, index) {
          final group = grouped[index];
          final groupName = group["group"] as String;
          final leaves = group["leave"] as List<Map<String, dynamic>>;
          final expanded = state.groupExpanded[groupName] ?? true;

          return Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[900] : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark
                    ? Colors.white.withOpacity(0.08)
                    : Colors.black.withOpacity(0.06),
              ),
              boxShadow: [
                if (!isDark)
                  BoxShadow(
                    blurRadius: 16,
                    spreadRadius: 2,
                    offset: const Offset(0, 6),
                    color: Colors.black.withOpacity(0.08),
                  ),
              ],
            ),
            margin: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Material(
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () {
                        final newMap = Map<String, bool>.from(
                          state.groupExpanded,
                        );
                        newMap[groupName] = !expanded;
                        context.read<PendingLeaveBloc>().emit(
                          state.copyWith(groupExpanded: newMap),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                groupName,
                                style: TextStyle(
                                  color: isDark ? Colors.white : Colors.black,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Icon(
                              expanded
                                  ? Icons.keyboard_arrow_up
                                  : Icons.keyboard_arrow_down,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (expanded)
                      ...leaves.map(
                        (leave) => Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: _leaveCard(leave, isDark),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Calculates number of days between start and end dates (inclusive)
  double _calculateLeaveDays(String from, String to) {
    try {
      final start = DateTime.parse(from.split(' ')[0]);
      final end = DateTime.parse(to.split(' ')[0]);

      return end.difference(start).inDays.abs() + 1;
    } catch (_) {
      return 0;
    }
  }

  /// Renders a single pending leave request card with:
  /// - Employee name, leave type, description
  /// - Date range + calculated days
  /// - Status badge
  /// - Action buttons (Approve / Validate / Refuse) based on current state
  /// - Per-leave loading overlay
  Widget _leaveCard(Map<String, dynamic> leave, bool isDark) {
    final String status = leave["state"] is String ? leave["state"] : "unknown";

    final String name = leave["display_name"] is String
        ? leave["display_name"]
        : "Unknown";

    final String description = leave["name"] is String ? leave["name"] : "";

    final String type =
        (leave["holiday_status_id"] is List &&
            leave["holiday_status_id"].length > 1 &&
            leave["holiday_status_id"][1] is String)
        ? leave["holiday_status_id"][1]
        : "Unknown";

    final String startDate = leave["request_date_from"] is String
        ? leave["request_date_from"]
        : "-";

    final String endDate = leave["request_date_to"] is String
        ? leave["request_date_to"]
        : "-";
    final double days = _calculateLeaveDays(startDate, endDate);

    bool showApprove = status == "confirm";
    bool showValidate = status == "validate1";
    bool showRefuse = status == "confirm" || status == "validate1";

    final isLoading =
        context.read<PendingLeaveBloc>().state.leaveLoading[leave['id']] ==
        true;
    final translationService = context.read<LanguageProvider>();

    return Stack(
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[850] : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isDark ? Colors.grey[850]! : Colors.grey[200]!,
              width: 0.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF000000).withOpacity(0.05),
                offset: const Offset(0, 6),
                blurRadius: 16,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppStyle.primaryColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  type,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.white60 : Colors.black54,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                  ),
                ],
                const SizedBox(height: 3),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "$startDate → $endDate",
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                    Text(
                      "$days ${translationService.getCached('days')}",
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),
                if (showApprove || showValidate || showRefuse)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (showApprove)
                        ElevatedButton(
                          onPressed: () => context.read<PendingLeaveBloc>().add(
                            ApproveLeave(leave['id']),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppStyle.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: tr(
                            "Approve",
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      if (showValidate)
                        ElevatedButton(
                          onPressed: () => context.read<PendingLeaveBloc>().add(
                            ValidateLeave(leave['id']),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppStyle.primaryColor,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: tr(
                            "Validate",
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      if (showRefuse)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: OutlinedButton(
                            onPressed: () => context
                                .read<PendingLeaveBloc>()
                                .add(RejectLeave(leave['id'])),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppStyle.primaryColor,
                              side: BorderSide(color: AppStyle.primaryColor),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: tr(
                              "Refuse",
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: AppStyle.primaryColor,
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
        // No visual loader; just block repeat taps while the action runs.
        if (isLoading) const Positioned.fill(child: AbsorbPointer()),
      ],
    );
  }
}
