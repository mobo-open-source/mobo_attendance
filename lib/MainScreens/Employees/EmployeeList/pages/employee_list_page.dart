import 'package:mobo_attendance/CommonWidgets/shared/widgets/mobo_outlined_style.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

import '../../../../CommonWidgets/core/company/infrastructure/company_refresh_bus.dart';
import '../../../../CommonWidgets/core/company/providers/company_provider.dart';
import '../../../../CommonWidgets/core/language/translate_widget.dart';
import '../../../../CommonWidgets/core/providers/language_provider.dart';
import '../../../../CommonWidgets/globals.dart';
import '../../../../CommonWidgets/shared/widgets/custom_search_textfield.dart';
import '../../../../CommonWidgets/shared/widgets/snackbar.dart';
import '../../../AppBars/infrastructure/profile_refresh_bus.dart';
import '../../../../CommonWidgets/shared/widgets/mobo_filter_sheet.dart';
import '../../EmployeeCreate/pages/employee_create_page.dart';
import '../../EmployeeForm/Form/pages/employee_form_page.dart';
import '../bloc/employee_list_bloc.dart';

/// Main screen displaying the list of employees with search, filter, group-by, pagination,
/// and quick actions (archive/delete if permitted).
///
/// Features:
/// - Real-time search by name
/// - Filter chips + group-by dropdown (via bottom sheet)
/// - Horizontal pagination controls
/// - Pull-to-refresh with company/profile refresh on error
/// - Grouped or flat list view
/// - Floating action button to create new employee (if permitted)
/// - Error/empty/connection states with Lottie animations
/// - Locale-aware number formatting for Arabic/Persian/etc.
class EmployeeListPage extends StatelessWidget {
  const EmployeeListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const EmployeeListView();
  }
}

class EmployeeListView extends StatelessWidget {
  const EmployeeListView({super.key});

  static const int itemsPerPage = 40;

  /// Mapping of Latin digits to native script digits for supported locales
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

  /// Converts Latin digits to native script digits based on current locale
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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final translationService = context.watch<LanguageProvider>();
    final locale = translationService.currentCode;

    return BlocConsumer<EmployeeListBloc, EmployeeListState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          CustomSnackbar.showError(context, state.errorMessage!);
        }
        if (state.warningMessage != null) {
          final bloc = context.read<EmployeeListBloc>();
          final blockedId = bloc.blockedDeleteEmployeeId;
          if (blockedId != null) {
            bloc.blockedDeleteEmployeeId = null;
            _offerArchive(
              context,
              bloc,
              blockedId,
              state.warningMessage!,
              isDark,
            );
          } else {
            CustomSnackbar.showWarning(context, state.warningMessage!);
          }
        }
      },
      builder: (context, state) {
        final bloc = context.read<EmployeeListBloc>();
        final isPreFiltered = state.preFilteredEmployeeIds != null;

        return Scaffold(
          backgroundColor: isDark ? AppStyle.darkScaffold : Colors.grey[50],
          // AppBar only shown when coming from filtered view
          appBar: isPreFiltered
              ? AppBar(
                  backgroundColor: isDark
                      ? AppStyle.darkScaffold
                      : Colors.grey[50],
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  surfaceTintColor: Colors.transparent,
                  leading: IconButton(
                    icon: Icon(
                      HugeIcons.strokeRoundedArrowLeft01,
                      color: isDark ? Colors.white : Colors.black,
                      size: 28,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  title: tr(
                    state.currentFilterTitle ?? "Filtered Employees",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                )
              : null,
          body: Stack(
            children: [
              RefreshIndicator(
                color: AppStyle.primaryColor,
                onRefresh: () async {
                  final bloc = context.read<EmployeeListBloc>();
                  final currentState = bloc.state;

                  if (currentState.catchError || currentState.permissionError) {
                    await context.read<CompanyProvider>().initialize();
                    ProfileRefreshBus.notifyProfileRefresh();
                    CompanyRefreshBus.notify();
                  } else {
                    bloc.add(
                      FetchEmployees(
                        page: 0,
                        searchQuery: currentState.searchQuery,
                        isUserPagination: true,
                      ),
                    );
                  }
                },
                child: Column(
                  children: [
                    // Search + filter bar
                    Padding(
                      padding: const EdgeInsets.only(
                        top: 0.0,
                        left: 16.0,
                        right: 16.0,
                        bottom: 16.0,
                      ),
                      child: CustomSearchTextField(
                        text: state.searchQuery,
                        hintText:
                            translationService.getCached('Search by name') ??
                            'Search by name',
                        filterTooltip: translationService.getCached(
                          'Filter & Group By',
                        ),
                        onFilterTap: () => _openFilterGroupBySheet(context),
                        onChanged: (value) {
                          bloc.add(
                            FetchEmployees(
                              page: 0,
                              searchQuery: value,
                              isUserPagination: true,
                            ),
                          );
                        },
                      ),
                    ),

                    // Filter/Group chips + pagination controls
                    if (!state.catchError && !state.permissionError)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minWidth: MediaQuery.of(context).size.width - 32,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Builder(
                                  builder: (context) {
                                    final hasFilters =
                                        state.selectedFilters.isNotEmpty;
                                    final hasGroupBy =
                                        (state.selectedGroupBy?.isNotEmpty ??
                                        false);

                                    if (!hasFilters && !hasGroupBy) {
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 6,
                                        ),
                                        child: tr(
                                          "No filters applied",
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isDark
                                                ? Colors.white70
                                                : Colors.black54,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      );
                                    }

                                    String? groupDisplayName;
                                    if (hasGroupBy) {
                                      final groupMap = state.accessForAction
                                          ? {
                                              "Manager": "manager",
                                              "Department": "department",
                                              "Job": "job",
                                              "Skills": "skills",
                                              "Tags": "tags",
                                              "Start Date": "start_date",
                                            }
                                          : {
                                              "Manager": "manager",
                                              "Department": "department",
                                              "Job": "job",
                                              "Start Date": "start_date",
                                            };

                                      groupDisplayName = groupMap.keys
                                          .firstWhere(
                                            (key) =>
                                                groupMap[key] ==
                                                state.selectedGroupBy,
                                            orElse: () => state.selectedGroupBy!
                                                .replaceAll('_', ' '),
                                          );
                                    }

                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (hasFilters)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white
                                                  : Colors.black,
                                              borderRadius:
                                                  BorderRadius.circular(15),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  localeNumber(
                                                    state.selectedFilters.length
                                                        .toString(),
                                                    locale,
                                                  ),
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    color: isDark
                                                        ? Colors.black
                                                        : Colors.white,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                tr(
                                                  "Active",
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    color: isDark
                                                        ? Colors.black
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        if (hasGroupBy) ...[
                                          if (hasFilters)
                                            const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? Colors.white70
                                                  : Colors.black,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  HugeIcons.strokeRoundedLayer,
                                                  size: 16,
                                                  color: isDark
                                                      ? Colors.black
                                                      : Colors.white,
                                                ),
                                                const SizedBox(width: 6),
                                                tr(
                                                  groupDisplayName ?? "Group",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: isDark
                                                        ? Colors.black
                                                        : Colors.white,
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.grey[800]
                                            : Colors.grey[100],
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: isDark
                                              ? Colors.grey[700]!
                                              : Colors.grey[300]!,
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            localeNumber(
                                              _getPageRange(
                                                state.currentPage,
                                                itemsPerPage,
                                                state.totalCount,
                                              ),
                                              locale,
                                            ),
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white70
                                                  : Colors.black87,
                                              fontSize: 14,
                                              fontWeight: FontWeight.normal,
                                            ),
                                          ),
                                          Text(
                                            ' / ',
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white70
                                                  : Colors.black87,
                                              fontSize: 14,
                                              fontWeight: FontWeight.normal,
                                            ),
                                          ),
                                          Text(
                                            '${localeNumber(state.totalCount.toString(), locale)}',
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white70
                                                  : Colors.black87,
                                              fontSize: 14,
                                              fontWeight: FontWeight.normal,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 4.0,
                                      ),
                                      child: InkWell(
                                        onTap: state.currentPage > 0
                                            ? () => bloc.add(
                                                FetchEmployees(
                                                  page: state.currentPage - 1,
                                                  searchQuery:
                                                      state.searchQuery,
                                                  isUserPagination: true,
                                                ),
                                              )
                                            : null,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8.0,
                                            horizontal: 4,
                                          ),
                                          child: Icon(
                                            HugeIcons.strokeRoundedArrowLeft01,
                                            size: 20,
                                            color: state.currentPage > 0
                                                ? (isDark
                                                      ? Colors.white
                                                      : Colors.black87)
                                                : (isDark
                                                      ? Colors.grey[600]
                                                      : Colors.grey[400]),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 4.0,
                                      ),
                                      child: InkWell(
                                        onTap:
                                            (state.currentPage + 1) *
                                                    itemsPerPage <
                                                state.totalCount
                                            ? () => bloc.add(
                                                FetchEmployees(
                                                  page: state.currentPage + 1,
                                                  searchQuery:
                                                      state.searchQuery,
                                                  isUserPagination: true,
                                                ),
                                              )
                                            : null,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8.0,
                                            horizontal: 4,
                                          ),
                                          child: Icon(
                                            HugeIcons.strokeRoundedArrowRight01,
                                            size: 20,
                                            color:
                                                state.displayedCount <
                                                    state.totalCount
                                                ? (isDark
                                                      ? Colors.white
                                                      : Colors.black87)
                                                : (isDark
                                                      ? Colors.grey[600]
                                                      : Colors.grey[400]),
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
                      ),

                    // Main content area
                    Expanded(
                      child:
                          (state.isLoading ||
                              state.pageLoading ||
                              state.filterLoading)
                          ? _buildShimmerList(isDark)
                          : state.permissionError
                          ? _buildPermissionErrorState(isDark, context)
                          : state.catchError
                          ? _buildErrorState(isDark, context)
                          : state.connectionError
                          ? _buildConnectionErrorState(isDark, context)
                          : state.employees.isEmpty
                          ? _buildEmptyState(
                              isDark,
                              state.selectedFilters.isNotEmpty ||
                                  (state.selectedGroupBy?.isNotEmpty ?? false),
                              context,
                            )
                          : _buildEmployeeList(context, state, isDark),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // FAB to create new employee (only if permitted and not in filtered view)
          floatingActionButton: state.accessForAction && !isPreFiltered
              ? FloatingActionButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (_, __, ___) => EmployeeCreatePage(),
                        transitionDuration: const Duration(milliseconds: 300),
                        reverseTransitionDuration: const Duration(
                          milliseconds: 300,
                        ),
                        transitionsBuilder: (_, animation, _, child) {
                          return FadeTransition(
                            opacity: animation,
                            child: child,
                          );
                        },
                      ),
                    ).then((_) => bloc.add(ReloadEmployeeList()));
                  },
                  backgroundColor: AppStyle.primaryColor,
                  child: Icon(
                    HugeIcons.strokeRoundedAdd01,
                    size: 25,
                    color: Colors.white,
                  ),
                  tooltip: translationService.getCached('Add Employee'),
                )
              : null,
        );
      },
    );
  }

  /// Returns formatted page range string (e.g. "1-40")
  String _getPageRange(int currentPage, int itemsPerPage, int totalCount) {
    if (totalCount == 0) return '0-0';
    final start = currentPage * itemsPerPage + 1;
    final end = (start + itemsPerPage - 1).clamp(start, totalCount);
    return '$start-$end';
  }

  /// Shimmer loading placeholder for employee list
  Widget _buildShimmerList(bool isDark) {
    final baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    final highlightColor = isDark ? Colors.grey[700]! : Colors.grey[100]!;

    return ListView.builder(
      itemCount: 10,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: baseColor,
          highlightColor: highlightColor,
          child: Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              title: Container(height: 16, width: 100, color: Colors.white),
              subtitle: Container(
                margin: const EdgeInsets.only(top: 8),
                height: 14,
                width: 150,
                color: Colors.white,
              ),
              trailing: Container(height: 20, width: 60, color: Colors.white),
            ),
          ),
        );
      },
    );
  }

  /// Empty state UI with optional "Clear Filters" button
  Widget _buildEmptyState(bool isDark, hasFilters, BuildContext context) {
    return _buildCenteredLottie(
      lottie: 'assets/empty_ghost.json',
      title: 'No Employees found',
      subtitle: hasFilters ? 'Try adjusting your filter' : null,
      isDark: isDark,
      button: hasFilters
          ? OutlinedButton(
              // Same as the Helpdesk app's EmptyLottie "Clear All Filters".
              style: MoboOutlinedStyle.button,
              onPressed: () {
                context.read<EmployeeListBloc>().add(ClearFilters());
              },
              child: tr('Clear All Filters', style: MoboOutlinedStyle.label),
            )
          : null,
    );
  }

  /// Centered Lottie animation + title/subtitle/button helper
  Widget _buildCenteredLottie({
    required String lottie,
    required String title,
    String? subtitle,
    Widget? button,
    required bool isDark,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Lottie.asset(lottie, width: 260),
                  const SizedBox(height: 8),
                  tr(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: lottie.contains('Error')
                          ? AppStyle.primaryColor
                          : (isDark ? Colors.white : const Color(0xFF1A1A1A)),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: tr(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: lottie.contains('Error')
                              ? AppStyle.primaryColor.withOpacity(0.8)
                              : (isDark ? Colors.white60 : Colors.black54),
                        ),
                      ),
                    ),
                  ],
                  if (button != null) ...[const SizedBox(height: 12), button],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Shown when the account lacks employee/HR access rights in Odoo
  /// (e.g. a newly created user not yet assigned the "Officer"/"User" role).
  Widget _buildPermissionErrorState(bool isDark, BuildContext context) {
    return _buildCenteredLottie(
      lottie: 'assets/Error_404.json',
      title: 'Access Restricted',
      subtitle:
          'Your account does not have employee access permissions yet. Please contact your administrator to assign the required user role.',
      isDark: isDark,
      button: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppStyle.primaryColor,
          side: BorderSide(color: AppStyle.primaryColor.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () async {
          await context.read<CompanyProvider>().initialize();
          ProfileRefreshBus.notifyProfileRefresh();
          CompanyRefreshBus.notify();
        },
        child: tr(
          'Retry',
          style: TextStyle(
            color: AppStyle.primaryColor,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }

  /// Error state with retry button
  Widget _buildErrorState(bool isDark, BuildContext context) {
    return _buildCenteredLottie(
      lottie: 'assets/Error_404.json',
      title: 'Something went wrong',
      subtitle: 'Pull to refresh or tap retry',
      isDark: isDark,
      button: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppStyle.primaryColor,
          side: BorderSide(color: AppStyle.primaryColor.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () async {
          await context.read<CompanyProvider>().initialize();
          ProfileRefreshBus.notifyProfileRefresh();
          CompanyRefreshBus.notify();
        },
        child: tr(
          'Retry',
          style: TextStyle(
            color: AppStyle.primaryColor,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }

  /// Connection error state with retry button
  Widget _buildConnectionErrorState(bool isDark, BuildContext context) {
    return _buildCenteredLottie(
      lottie: 'assets/Error_404.json',
      title: 'Connection Refused',
      subtitle: 'Pull to refresh or tap retry after connecting your server',
      isDark: isDark,
      button: OutlinedButton(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppStyle.primaryColor,
          side: BorderSide(color: AppStyle.primaryColor.withOpacity(0.5)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () async {
          await context.read<CompanyProvider>().initialize();
          ProfileRefreshBus.notifyProfileRefresh();
          CompanyRefreshBus.notify();
        },
        child: tr(
          'Retry',
          style: TextStyle(
            color: AppStyle.primaryColor,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    );
  }

  /// Builds the main employee list (grouped or flat)
  Widget _buildEmployeeList(
    BuildContext context,
    EmployeeListState state,
    bool isDark,
  ) {
    final bloc = context.read<EmployeeListBloc>();

    // Grouped view
    if (state.selectedGroupBy != null &&
        state.selectedGroupBy!.isNotEmpty &&
        state.groupedEmployees.isNotEmpty) {
      return ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: state.groupedEmployees.length,
        itemBuilder: (context, index) {
          final group = state.groupedEmployees[index];
          final groupName = group["group"] as String;
          final groupEmployees =
              group["employees"] as List<Map<String, dynamic>>;
          final isExpanded = state.groupExpanded[groupName] ?? true;

          // One card per group, header and employees alike — laid out like
          // the events app's ExpandableGroupList: a header (name over count,
          // chevron), a hairline, then the employee cards inset 16 from the
          // group's edges with 16 above the first and a little below the last.
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[850] : Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  blurRadius: 16,
                  spreadRadius: 2,
                  offset: const Offset(0, 6),
                  color: Colors.black.withOpacity(0.08),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Material(
                color: Colors.transparent,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: () => bloc.add(ToggleGroupExpanded(groupName)),
                      splashColor: Colors.transparent,
                      highlightColor: Colors.transparent,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    groupName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${groupEmployees.length} employee${groupEmployees.length != 1 ? 's' : ''}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isDark
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AnimatedRotation(
                              turns: isExpanded ? 0.5 : 0,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeInOut,
                              child: Icon(
                                Icons.keyboard_arrow_down,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded) ...[
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: isDark ? Colors.grey[700] : Colors.grey[200],
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                        child: Column(
                          children: [
                            for (final emp in groupEmployees)
                              InkWell(
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => EmployeeFormPage(
                                        employeeId: emp['id'],
                                        employeeName: emp['name'],
                                        preAppliedEmployeeIds:
                                            state.preFilteredEmployeeIds,
                                        preAppliedFilterName:
                                            state.currentFilterTitle,
                                      ),
                                    ),
                                  );
                                },
                                child: _employeeCard(
                                  context,
                                  emp,
                                  state.accessForAction,
                                  bloc,
                                  isDark,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    // Flat list view
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: state.employees.length,
      itemBuilder: (context, index) {
        final emp = state.employees[index];
        return InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EmployeeFormPage(
                  employeeId: emp['id'],
                  employeeName: emp['name'],
                  preAppliedEmployeeIds: state.preFilteredEmployeeIds,
                  preAppliedFilterName: state.currentFilterTitle,
                ),
              ),
            );
          },
          child: _employeeCard(
            context,
            emp,
            state.accessForAction,
            bloc,
            isDark,
          ),
        );
      },
    );
  }

  /// Renders a single employee card (avatar + name + job + dept + contact)
  Widget _employeeCard(
    BuildContext context,
    Map<String, dynamic> emp,
    bool accessForAction,
    EmployeeListBloc bloc,
    bool isDark,
  ) {
    final isArchivedView = bloc.state.selectedFilters.contains("archived");
    final name = emp["name"] ?? "Unknown";
    final job = (emp["job_id"] is List && emp["job_id"].length > 1)
        ? emp["job_id"][1]
        : null;
    final dept =
        (emp["department_id"] is List && emp["department_id"].length > 1)
        ? emp["department_id"][1]
        : null;
    final phone =
        (emp["work_phone"] is String && emp["work_phone"].toString().isNotEmpty)
        ? emp["work_phone"]
        : (emp["mobile"] is String && emp["mobile"].toString().isNotEmpty)
        ? emp["mobile"]
        : null;
    final email =
        (emp["work_email"] is String && emp["work_email"].toString().isNotEmpty)
        ? emp["work_email"]
        : null;
    final imageUrl = emp["image_128"] is String
        ? emp["image_128"]
        : (emp["image_1920"] is String
              ? emp["image_1920"]
              : (emp["avatar_128"] is String ? emp["avatar_128"] : null));

    return Container(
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
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(5.0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _buildImage(imageUrl, name: name),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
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
                            const SizedBox(height: 5),
                            if (job != null)
                              Text(
                                job,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark
                                      ? Colors.white60
                                      : Colors.black54,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (accessForAction)
                        // Fixed to the name's line height (as the helpdesk app's
                        // CustomListTile does) so the dots sit level with the
                        // name instead of centred in a 48px touch target.
                        SizedBox(
                          width: 48,
                          height: 18,
                          child: PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            position: PopupMenuPosition.under,
                            icon: Icon(
                              Icons.more_vert,
                              color: isDark
                                  ? Colors.grey[400]
                                  : Colors.grey[600],
                              size: 20,
                            ),
                            color: isDark ? Colors.grey[900] : Colors.white,
                            elevation: 8,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            onSelected: (value) async {
                              if (value == 'unarchive') {
                                _showLoader(context, 'Restoring employee...');
                                bloc.add(UnarchiveEmployee(emp['id']));
                                Navigator.pop(context);
                                if (bloc.state.errorMessage == null &&
                                    bloc.state.warningMessage == null) {
                                  CustomSnackbar.showSuccess(
                                    context,
                                    'Employee unarchived successfully',
                                  );
                                }
                              } else if (value == 'archive') {
                                _showLoader(context, 'Archiving employee...');
                                bloc.add(ArchiveEmployee(emp['id']));
                                Navigator.pop(context);
                                if (bloc.state.errorMessage == null &&
                                    bloc.state.warningMessage == null) {
                                  CustomSnackbar.showSuccess(
                                    context,
                                    'Employee archived successfully',
                                  );
                                }
                              } else if (value == 'delete') {
                                final confirmed = await _confirmDelete(
                                  context,
                                  emp['name']?.toString() ?? '',
                                  isDark,
                                );
                                if (confirmed != true || !context.mounted)
                                  return;
                                _showLoader(context, 'Deleting employee...');
                                bloc.add(DeleteEmployee(emp['id']));
                                Navigator.pop(context);
                                if (bloc.state.errorMessage == null &&
                                    bloc.state.warningMessage == null) {
                                  CustomSnackbar.showSuccess(
                                    context,
                                    'Employee deleted successfully',
                                  );
                                }
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: isArchivedView ? 'unarchive' : 'archive',
                                child: Row(
                                  children: [
                                    Icon(
                                      isArchivedView
                                          ? HugeIcons.strokeRoundedUnarchive03
                                          : HugeIcons.strokeRoundedArchive03,
                                      color: isDark
                                          ? Colors.grey[300]
                                          : Colors.grey[800],
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    tr(
                                      isArchivedView
                                          ? 'Unarchive Employee'
                                          : 'Archive Employee',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black87,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    const HugeIcon(
                                      icon: HugeIcons.strokeRoundedDelete02,
                                      color: Color(0xFFEF4444),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    tr(
                                      'Delete Employee',
                                      style: TextStyle(
                                        color: Colors.red[400]!,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (dept != null)
                    Text(
                      dept,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  if (phone != null)
                    Text(
                      phone,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  if (email != null)
                    Text(
                      email,
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Renders employee avatar — supports base64, network URL, or fallback placeholder
  Widget _buildImage(String? img, {String? name}) {
    if (img == null || img.isEmpty) return _placeholder(name);

    final bool isBase64 = img.startsWith("data:image") || img.length > 500;
    if (isBase64) {
      try {
        final base64String = img.contains(",") ? img.split(",").last : img;
        final bytes = base64Decode(base64String);
        // Odoo's generated avatars (no photo set) are SVG, not raster.
        if (bytes.length > 4 &&
            String.fromCharCodes(bytes.take(256)).contains('<svg')) {
          return SvgPicture.memory(
            bytes,
            height: 55,
            width: 55,
            fit: BoxFit.cover,
            placeholderBuilder: (_) => _placeholder(name),
          );
        }
        return Image.memory(
          bytes,
          height: 55,
          width: 55,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _placeholder(name),
        );
      } catch (e) {
        return _placeholder(name);
      }
    }
    return Image.network(
      img,
      height: 55,
      width: 55,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _placeholder(name),
    );
  }

  /// Fallback circular avatar with first letter or person icon
  Widget _placeholder(String? name) {
    final firstLetter = name?.isNotEmpty == true ? name![0].toUpperCase() : "";
    return Container(
      height: 55,
      width: 55,
      decoration: BoxDecoration(
        color:
            ThemeData.estimateBrightnessForColor(AppStyle.primaryColor) ==
                Brightness.dark
            ? Colors.white.withOpacity(0.2)
            : AppStyle.primaryColor.withOpacity(0.2),
        borderRadius: BorderRadius.circular(27.5),
      ),
      alignment: Alignment.center,
      child: firstLetter.isNotEmpty
          ? Text(
              firstLetter,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppStyle.primaryColor,
              ),
            )
          : const Icon(Icons.person, size: 30, color: AppStyle.primaryColor),
    );
  }

  /// Shown when an employee can't be deleted because other records reference
  /// them: explains why and offers to archive the employee instead.
  void _offerArchive(
    BuildContext context,
    EmployeeListBloc bloc,
    int employeeId,
    String message,
    bool isDark,
  ) {
    const accent = AppStyle.primaryColor;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    showDialog<void>(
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
                    HugeIcons.strokeRoundedArchive03,
                    size: 26,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              tr(
                'Cannot Delete Employee',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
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
                      onPressed: () => Navigator.of(ctx).pop(),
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
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        bloc.add(ArchiveEmployee(employeeId));
                        CustomSnackbar.showSuccess(
                          context,
                          'Employee archived successfully',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size(0, 48),
                        shape: shape,
                      ),
                      child: tr(
                        'Archive',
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

  /// Warning dialog shown before an employee is permanently deleted.
  /// Styled like the Mobo `CommonDialog`: centred tinted icon, centred title
  /// and message, outlined Cancel on the left and filled action on the right.
  Future<bool?> _confirmDelete(BuildContext context, String name, bool isDark) {
    const accent = AppStyle.primaryColor;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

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
                'Delete Employee?',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              if (name.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  name,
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
                'This will permanently delete the employee and cannot be '
                'undone. Consider archiving instead if you may need this '
                'record later.',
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
                        'Delete',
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

  /// Shows a non-dismissible loading dialog
  void _showLoader(BuildContext context, String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey[900]
            : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              tr(message),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens bottom sheet for filter & group-by selection
  void _openFilterGroupBySheet(BuildContext context) {
    final translationService = context.read<LanguageProvider>();
    final bloc = context.read<EmployeeListBloc>();
    final currentState = bloc.state;

    List<String> tempFilters = List.from(currentState.selectedFilters);
    String? tempGroupBy = currentState.selectedGroupBy;
    String? tempStartDateUnit = currentState.selectedStartDateUnit;

    final Map<String, String> filterTechnicalNames = {
      "My Team": "my_team",
      "My Department": "my_department",
      "Newly Hired": "newly_hired",
      "Archived": "archived",
    };

    final Map<String, String> groupTechnicalNamesForEmployee = {
      "Manager": "manager",
      "Department": "department",
      "Job": "job",
      "Start Date": "start_date",
    };

    final Map<String, String> groupTechnicalNamesForManagers = {
      "Manager": "manager",
      "Department": "department",
      "Job": "job",
      "Skills": "skills",
      "Tags": "tags",
      "Start Date": "start_date",
    };

    final Map<String, String> startDateUnits = {
      "Year": "year",
      "Quarter": "quarter",
      "Month": "month",
      "Week": "week",
      "Day": "day",
    };

    final groupMap = currentState.accessForAction
        ? groupTechnicalNamesForManagers
        : groupTechnicalNamesForEmployee;

    showMoboFilterSheet(
      context: context,
      filters: [
        for (final e in filterTechnicalNames.entries)
          MoboFilterOption(id: e.value, label: e.key),
      ],
      groupBys: [
        for (final e in groupMap.entries)
          MoboGroupOption(
            id: e.value,
            label: e.key,
            description: 'Group by ${e.key.toLowerCase()}',
            subOptions: e.key == "Start Date"
                ? [
                    for (final u in startDateUnits.entries)
                      MoboFilterOption(id: u.value, label: u.key),
                  ]
                : const [],
            defaultSubOption: e.key == "Start Date" ? "day" : null,
          ),
      ],
      selectedFilterIds: tempFilters,
      groupBy: tempGroupBy,
      subOption: tempStartDateUnit,
      groupByHeading: 'Group employees by',
      onApply: (r) => bloc.add(
        ApplyFiltersAndGroupBy(
          filters: r.filterIds,
          groupBy: r.groupBy,
          startDateUnit: r.subOption,
        ),
      ),
      onClearAll: () => bloc.add(ClearFilters()),
    );
  }
}
