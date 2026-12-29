part of 'attendance_dashboard_bloc.dart';

/// Immutable state class for the Attendance Dashboard screen.
///
/// Holds UI-relevant data such as:
/// - Loading & error states
/// - Current user check-in status & times
/// - Today's worked hours (live updating) & monthly summary
/// - Recent check-in/out timeline
/// - Admin / Leave Manager-specific statistics (staff counts, punctuality, absenteeism)
/// - Pending leave requests (for Leave Manager roles)
/// - Profile information
///
/// Uses [Equatable] for efficient state comparison in the BLoC pattern.
class AttendanceDashboardState extends Equatable {
  final bool isLoading;
  final bool isCheckInLoading;
  final bool isTimerLoading;
  final bool isCheckIn;

  /// False when the server could not say whether the employee is checked in.
  /// [isCheckIn] is meaningless then, and no punch button may be offered.
  final bool isStatusKnown;

  final String? userName;
  final Uint8List? profileImageBytes;

  /// First check-in of today.
  final String checkInTime;

  /// Check-in of the open attendance, if any.
  final String activeCheckInTime;
  final String lastCheckOutTime;
  final String workedHoursText;
  final String monthlyHoursText;
  final List<Map<String, String>> recentActivity;
  final bool accessForAdmin;
  final bool accessForLeaveManager;
  final bool leaveAction;
  final bool catchError;
  final bool connectionError;
  final bool isAppNotInstalled;
  final bool permissionError;

  final int? staffCount;
  final int? staffPresentCount;
  final int? staffAbsentCount;
  final int? leavePendingCount;
  final int? staffOnTimeCount;
  final int? staffLateInCount;
  final int? staffEarlyInCount;
  final List<Map<String, dynamic>> pendingLeaves;
  final AttendanceStatus? attendanceStatus;

  final String? errorMessage;
  final String? successMessage;

  final List<int>? staffPresentIds;
  final List<int>? staffAbsentIds;
  final List<int>? onTimeIds;
  final List<int>? lateInIds;
  final List<int>? earlyInIds;
  final List<Map<String, dynamic>> last7DaysAbsenteeismTrend;

  const AttendanceDashboardState({
    this.isLoading = true,
    this.leaveAction = false,
    this.isCheckInLoading = false,
    this.isTimerLoading = false,
    this.isCheckIn = false,
    this.isStatusKnown = false,
    this.userName,
    this.profileImageBytes,
    this.checkInTime = "--:--",
    this.activeCheckInTime = "--:--",
    this.lastCheckOutTime = "--:--",
    this.workedHoursText = "--:--:--",
    this.monthlyHoursText = "--",
    this.recentActivity = const [],
    this.accessForAdmin = false,
    this.accessForLeaveManager = false,
    this.staffCount,
    this.staffPresentCount,
    this.staffAbsentCount,
    this.leavePendingCount,
    this.staffOnTimeCount,
    this.staffLateInCount,
    this.staffEarlyInCount,
    this.pendingLeaves = const [],
    this.attendanceStatus,
    this.errorMessage,
    this.successMessage,
    this.staffPresentIds,
    this.staffAbsentIds,
    this.onTimeIds,
    this.lateInIds,
    this.earlyInIds,
    this.last7DaysAbsenteeismTrend = const [],
    this.catchError = false,
    this.connectionError = false,
    this.isAppNotInstalled = false,
    this.permissionError = false,
  });

  /// Creates a new state instance with some fields overridden.
  AttendanceDashboardState copyWith({
    bool? isLoading,
    bool? leaveAction,
    bool? isCheckInLoading,
    bool? isTimerLoading,
    bool? isCheckIn,
    bool? isStatusKnown,
    String? userName,
    Uint8List? profileImageBytes,
    String? checkInTime,
    String? activeCheckInTime,
    String? lastCheckOutTime,
    String? workedHoursText,
    String? monthlyHoursText,
    List<Map<String, String>>? recentActivity,
    bool? accessForAdmin,
    bool? accessForLeaveManager,
    int? staffCount,
    int? staffPresentCount,
    int? staffAbsentCount,
    int? leavePendingCount,
    int? staffOnTimeCount,
    int? staffLateInCount,
    int? staffEarlyInCount,
    List<Map<String, dynamic>>? pendingLeaves,
    AttendanceStatus? attendanceStatus,
    String? errorMessage,
    String? successMessage,
    List<int>? staffPresentIds,
    List<int>? staffAbsentIds,
    List<int>? onTimeIds,
    List<int>? lateInIds,
    List<int>? earlyInIds,
    List<Map<String, dynamic>>? last7DaysAbsenteeismTrend,
    bool? catchError,
    bool? connectionError,
    bool? isAppNotInstalled,
    bool? permissionError,
    // When true, stat fields that are null are reset instead of keeping the
    // previous value (used on full reloads / account switches).
    bool clearStats = false,
    // Drops the cached profile image (null otherwise means "keep current").
    bool clearProfileImage = false,
  }) {
    return AttendanceDashboardState(
      isLoading: isLoading ?? this.isLoading,
      leaveAction: leaveAction ?? this.leaveAction,
      isCheckInLoading: isCheckInLoading ?? this.isCheckInLoading,
      isTimerLoading: isTimerLoading ?? this.isTimerLoading,
      isCheckIn: isCheckIn ?? this.isCheckIn,
      isStatusKnown: isStatusKnown ?? this.isStatusKnown,
      userName: userName ?? this.userName,
      profileImageBytes: clearProfileImage
          ? null
          : (profileImageBytes ?? this.profileImageBytes),
      checkInTime: checkInTime ?? this.checkInTime,
      activeCheckInTime: activeCheckInTime ?? this.activeCheckInTime,
      lastCheckOutTime: lastCheckOutTime ?? this.lastCheckOutTime,
      workedHoursText: workedHoursText ?? this.workedHoursText,
      monthlyHoursText: monthlyHoursText ?? this.monthlyHoursText,
      recentActivity: recentActivity ?? this.recentActivity,
      accessForAdmin: accessForAdmin ?? this.accessForAdmin,
      accessForLeaveManager:
          accessForLeaveManager ?? this.accessForLeaveManager,
      staffCount: clearStats ? staffCount : (staffCount ?? this.staffCount),
      staffPresentCount: clearStats
          ? staffPresentCount
          : (staffPresentCount ?? this.staffPresentCount),
      staffAbsentCount: clearStats
          ? staffAbsentCount
          : (staffAbsentCount ?? this.staffAbsentCount),
      leavePendingCount: clearStats
          ? leavePendingCount
          : (leavePendingCount ?? this.leavePendingCount),
      staffOnTimeCount: clearStats
          ? staffOnTimeCount
          : (staffOnTimeCount ?? this.staffOnTimeCount),
      staffLateInCount: clearStats
          ? staffLateInCount
          : (staffLateInCount ?? this.staffLateInCount),
      staffEarlyInCount: clearStats
          ? staffEarlyInCount
          : (staffEarlyInCount ?? this.staffEarlyInCount),
      pendingLeaves: pendingLeaves ?? this.pendingLeaves,
      attendanceStatus: clearStats
          ? attendanceStatus
          : (attendanceStatus ?? this.attendanceStatus),
      errorMessage: errorMessage,
      successMessage: successMessage,
      staffPresentIds: clearStats
          ? staffPresentIds
          : (staffPresentIds ?? this.staffPresentIds),
      staffAbsentIds: clearStats
          ? staffAbsentIds
          : (staffAbsentIds ?? this.staffAbsentIds),
      onTimeIds: clearStats ? onTimeIds : (onTimeIds ?? this.onTimeIds),
      lateInIds: clearStats ? lateInIds : (lateInIds ?? this.lateInIds),
      earlyInIds: clearStats ? earlyInIds : (earlyInIds ?? this.earlyInIds),
      last7DaysAbsenteeismTrend:
          last7DaysAbsenteeismTrend ?? this.last7DaysAbsenteeismTrend,
      catchError: catchError ?? this.catchError,
      connectionError: connectionError ?? this.connectionError,
      isAppNotInstalled: isAppNotInstalled ?? this.isAppNotInstalled,
      permissionError: permissionError ?? this.permissionError,
    );
  }

  @override
  List<Object?> get props => [
    isLoading,
    leaveAction,
    isCheckInLoading,
    isTimerLoading,
    isCheckIn,
    isStatusKnown,
    userName,
    profileImageBytes,
    checkInTime,
    activeCheckInTime,
    lastCheckOutTime,
    workedHoursText,
    monthlyHoursText,
    recentActivity,
    accessForAdmin,
    accessForLeaveManager,
    staffCount,
    staffPresentCount,
    staffAbsentCount,
    leavePendingCount,
    staffOnTimeCount,
    staffLateInCount,
    staffEarlyInCount,
    pendingLeaves,
    attendanceStatus,
    errorMessage,
    successMessage,
    staffPresentIds,
    staffAbsentIds,
    onTimeIds,
    lateInIds,
    earlyInIds,
    catchError,
    connectionError,
    isAppNotInstalled,
    permissionError,
  ];
}
