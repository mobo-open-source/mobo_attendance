import '../../../../CommonWidgets/core/company/session/company_session_manager.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../CommonWidgets/core/company/infrastructure/company_refresh_bus.dart';
import '../../../../CommonWidgets/core/face/face_match_service.dart';
import '../../../../CommonWidgets/shared/utils/odoo_datetime.dart';
import '../../../../LoginPages/credetials/services/app_install_check.dart';
import '../services/attendance_dashboard_service.dart';

part 'attendance_dashboard_event.dart';

part 'attendance_dashboard_state.dart';

/// Manages the attendance dashboard state using the BLoC pattern.
///
/// Handles check-in/check-out logic, live worked hours timer,
/// admin/Leave Manager statistics, profile data, recent activity timeline,
/// and periodic refresh when company context changes.
class AttendanceDashboardBloc
    extends Bloc<AttendanceDashboardEvent, AttendanceDashboardState> {
  final AttendanceDashboardService _service;
  Timer? _timer;
  DateTime? _todayCheckInDateTime;
  bool timerLoading = false;
  bool _isPunching = false;
  late final StreamSubscription companySub;

  AttendanceDashboardBloc(this._service)
    : super(const AttendanceDashboardState()) {
    on<LoadDashboardData>(_onLoadDashboardData);
    on<CheckInRequested>(_onCheckIn);
    on<CheckOutRequested>(_onCheckOut);
    on<RefreshDashboard>(_onRefresh);
    on<_InternalUpdateWorkedHours>(_onInternalUpdateWorkedHours);

    // Listen to company refresh events (usually triggered by organization switch)
    companySub = CompanyRefreshBus.stream.listen((_) {
      _timer?.cancel();
      _todayCheckInDateTime = null;
      add(LoadDashboardData());
    });
  }

  Uint8List? decodeOdooImage(dynamic value) {
    // Odoo 20 wraps binary fields as {'content': <base64>, ...}
    if (value is Map) value = value['content'];
    if (value is String && value.isNotEmpty) {
      return base64Decode(value);
    }
    return null;
  }

  /// Loads all dashboard data including:
  ///   - User profile & image
  ///   - Check-in status & today's attendance record
  ///   - Worked hours (current day + monthly)
  ///   - Admin/Leave Manager statistics (if permitted)
  ///   - Pending leaves (if Leave Manager role)
  ///   - Recent activity timeline
  Future<void> _onLoadDashboardData(
    LoadDashboardData event,
    Emitter<AttendanceDashboardState> emit,
  ) async {
    emit(
      state.copyWith(
        isLoading: true,
        errorMessage: null,
        catchError: false,
        connectionError: false,
        permissionError: false,
      ),
    );

    // Odoo may have ended this device's session (Preferences > Security >
    // Devices > Log out, a password change, or db_name moving the server).
    // Sign out now instead of showing an empty dashboard.
    if (await CompanySessionManager.verifySession()) {
      emit(state.copyWith(isLoading: false));
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final userName = prefs.getString('userName') ?? 'User';

      // Each of these is an independent piece of dashboard data — a single
      // flaky call (e.g. a transient RPC hiccup) shouldn't take down the
      // whole dashboard when the rest of the data loaded fine.
      List<Map<String, dynamic>> profileList = [];
      try {
        profileList = await _service.loadProfile();
      } catch (_) {}

      bool accessForAdmin = false;
      try {
        accessForAdmin = await _service.isAdmin();
      } catch (_) {}

      bool isAppNotInstalled = false;
      bool accessForLeaveManager = false;
      try {
        bool success = await AppInstallCheck().checkLeaveModule();
        if (!success) {
          isAppNotInstalled = true;
        } else {
          isAppNotInstalled = false;
          accessForLeaveManager = await _service.isHrLeaveManager();
        }
      } catch (_) {}

      // Null means unknown, which is not the same as "not checked in".
      final bool? isCheckedIn = await _fetchCheckInStatus();

      double monthlyHours = 0.0;
      try {
        monthlyHours = await _service.getCurrentMonthWorkedHours();
      } catch (_) {}

      Uint8List? profileImageBytes;

      if (profileList.isNotEmpty) {
        profileImageBytes = decodeOdooImage(profileList[0]['image_1920']);
      }

      int? staffCount,
          staffPresentCount,
          staffAbsentCount,
          leavePendingCount,
          staffOnTimeCount,
          staffLateInCount,
          staffEarlyInCount;

      List<Map<String, dynamic>> pendingLeaves = [];

      List<int>? staffPresentIds,
          staffAbsentIds,
          onTimeIds,
          lateInIds,
          earlyInIds;

      AttendanceStatus? attendanceStatus;
      List<Map<String, dynamic>> last7DaysAbsenteeismTrend = [];

      // Leave Manager permissions
      if (!accessForAdmin && accessForLeaveManager) {
        try {
          leavePendingCount = await _service.pendingLeaveCount();
          pendingLeaves = await _service.pendingLeaves();
          isAppNotInstalled = false;
        } catch (e) {
          bool success = await AppInstallCheck().checkLeaveModule();
          if (!success) {
            isAppNotInstalled = true;
          } else {
            leavePendingCount = 0;
            pendingLeaves = [];
            isAppNotInstalled = false;
          }
        }
      }

      // Admin-only statistics — each stat is independent, so one failing
      // shouldn't blank out the others.
      if (accessForAdmin) {
        try {
          staffCount = await _service.staffCount();
        } catch (_) {}

        try {
          last7DaysAbsenteeismTrend = await _service
              .getAbsenteeismTrendLast7Days();
        } catch (_) {}

        try {
          final presentEmployee = await _service.getPresentEmployees();
          staffPresentCount = presentEmployee['count'];
          staffPresentIds = List<int>.from(
            presentEmployee['employeeIds'] ?? [],
          );
        } catch (_) {}

        // Without the present list, everyone would be counted as absent.
        if (staffPresentIds != null) {
          try {
            final absentEmployee = await _service.getAbsentEmployees(
              staffPresentIds,
            );
            staffAbsentCount = absentEmployee['count'];
            staffAbsentIds = List<int>.from(
              absentEmployee['employeeIds'] ?? [],
            );
          } catch (_) {}
        }

        try {
          leavePendingCount = await _service.pendingLeaveCount();
          pendingLeaves = await _service.pendingLeaves();
          isAppNotInstalled = false;
        } catch (e) {
          try {
            bool success = await AppInstallCheck().checkLeaveModule();
            if (!success) {
              isAppNotInstalled = true;
            } else {
              leavePendingCount = 0;
              pendingLeaves = [];
              isAppNotInstalled = false;
            }
          } catch (_) {}
        }

        try {
          attendanceStatus = await _service.getTodayAttendanceStatusCounts();
          staffOnTimeCount = attendanceStatus.onTime;
          staffLateInCount = attendanceStatus.lateIn;
          staffEarlyInCount = attendanceStatus.earlyIn;

          onTimeIds = attendanceStatus.onTimeIds;
          lateInIds = attendanceStatus.lateInIds;
          earlyInIds = attendanceStatus.earlyInIds;
        } catch (_) {}
      }

      dynamic record;
      try {
        record = await _service.checkInDetails();
      } catch (_) {}

      String checkInTime = "00:00";
      String lastCheckOutTime = "--:--";
      String activeCheckInTime = "--:--";
      String workedHoursText = "--:--:--";
      List<Map<String, String>> recentActivity = [];

      if (record != null) {
        recentActivity = _formatAttendanceTimeline(record['records']);

        if (record['firstCheckIn'] != null) {
          final dt = DateTime.parse('${record['firstCheckIn']}Z').toLocal();
          checkInTime = DateFormat('hh:mm a').format(dt);
        }

        if (record['lastCheckOut'] != null && record['lastCheckOut'] != false) {
          final dt = DateTime.parse('${record['lastCheckOut']}Z').toLocal();
          lastCheckOutTime = DateFormat('hh:mm a').format(dt);
        }

        final totalWorkedHours = (record['totalWorkedHours'] ?? 0.0).toDouble();
        final activeCheckIn = record['activeCheckIn'];

        if (activeCheckIn != null) {
          timerLoading = true;

          final activeDT = DateTime.parse('$activeCheckIn' + 'Z').toLocal();
          activeCheckInTime = _formatStamp(activeDT);
          final todayMidnight = DateTime(
            DateTime.now().year,
            DateTime.now().month,
            DateTime.now().day,
          );
          _todayCheckInDateTime = activeDT.isBefore(todayMidnight)
              ? todayMidnight
              : activeDT;
          _startTimer(totalWorkedHours);
        } else {
          _timer?.cancel();
          _todayCheckInDateTime = null;
          timerLoading = false;
          final duration = Duration(seconds: (totalWorkedHours * 3600).round());
          workedHoursText = _formatDuration(duration);
        }
      }

      emit(
        state.copyWith(
          isLoading: false,
          catchError: false,
          connectionError: false,
          permissionError: false,
          leaveAction: false,
          isTimerLoading: timerLoading,
          userName: userName,
          profileImageBytes: profileImageBytes,
          clearProfileImage: profileImageBytes == null,
          isCheckIn: isCheckedIn ?? false,
          isStatusKnown: isCheckedIn != null,
          checkInTime: checkInTime,
          lastCheckOutTime: lastCheckOutTime,
          activeCheckInTime: activeCheckInTime,
          workedHoursText: workedHoursText,
          monthlyHoursText: monthlyHours.toStringAsFixed(2),
          recentActivity: recentActivity,
          accessForAdmin: accessForAdmin,
          accessForLeaveManager: accessForLeaveManager,
          clearStats: true,
          staffCount: staffCount,
          staffPresentCount: staffPresentCount,
          staffAbsentCount: staffAbsentCount,
          leavePendingCount: leavePendingCount,
          staffOnTimeCount: staffOnTimeCount,
          staffLateInCount: staffLateInCount,
          staffEarlyInCount: staffEarlyInCount,
          pendingLeaves: pendingLeaves,
          isAppNotInstalled: isAppNotInstalled,
          staffPresentIds: staffPresentIds,
          staffAbsentIds: staffAbsentIds,
          onTimeIds: onTimeIds,
          lateInIds: lateInIds,
          earlyInIds: earlyInIds,
          attendanceStatus: attendanceStatus,
          last7DaysAbsenteeismTrend: last7DaysAbsenteeismTrend,
        ),
      );
    } on SocketException catch (_) {
      emit(
        state.copyWith(
          isLoading: false,
          leaveAction: false,
          catchError: false,
          connectionError: true,
          isStatusKnown: false,
        ),
      );
    } catch (e) {
      // The account is missing the Odoo HR access rights (e.g. a newly
      // created user not yet assigned to the "Officer"/"User" role), so
      // reading employee-linked data raises an AccessError. Surface this
      // distinctly instead of the generic error state.
      if (e.toString().contains('AccessError')) {
        emit(
          state.copyWith(
            isLoading: false,
            leaveAction: false,
            catchError: false,
            permissionError: true,
            isStatusKnown: false,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          isLoading: false,
          leaveAction: false,
          catchError: true,
          isStatusKnown: false,
        ),
      );
    }
  }

  /// Starts a periodic timer that updates the currently worked hours
  /// every second when the employee is checked in.
  void _startTimer(double baseWorkedHours) {
    _timer?.cancel();
    _timerBaseHours = baseWorkedHours;
    final baseDuration = Duration(seconds: (baseWorkedHours * 3600).round());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_todayCheckInDateTime == null) return;
      final elapsed = DateTime.now().difference(_todayCheckInDateTime!);
      final total = baseDuration + elapsed;
      add(_InternalUpdateWorkedHours(_formatDuration(total)));
    });
  }

  double _timerBaseHours = 0;

  /// Stops the per-second ticker (called when the app goes to background).
  void pauseTimer() => _timer?.cancel();

  /// Restarts the ticker after a short background stay, if still checked in.
  void resumeTimer() {
    if (_todayCheckInDateTime != null) _startTimer(_timerBaseHours);
  }

  /// Internal event handler — updates only the worked hours display.
  void _onInternalUpdateWorkedHours(
    _InternalUpdateWorkedHours event,
    Emitter<AttendanceDashboardState> emit,
  ) {
    emit(
      state.copyWith(workedHoursText: event.hoursText, isTimerLoading: false),
    );
  }

  /// Converts raw attendance records into a timeline of Check In / Check Out
  /// events, oldest first.
  List<Map<String, String>> _formatAttendanceTimeline(List<dynamic> records) {
    final events = <(DateTime, String, String)>[];

    for (var att in records) {
      final checkIn = parseOdooDateTime(att['check_in']);
      final checkOut = parseOdooDateTime(att['check_out']);
      if (checkIn != null) {
        events.add((checkIn, 'Check In', att['in_mode']?.toString() ?? '--'));
      }
      if (checkOut != null) {
        events.add((
          checkOut,
          'Check Out',
          att['out_mode']?.toString() ?? '--',
        ));
      }
    }

    // Sorted on the instant: formatted 12-hour text doesn't order by time.
    events.sort((a, b) => a.$1.compareTo(b.$1));

    return [
      for (final (time, type, mode) in events)
        {
          'type': type,
          'time': _formatStamp(time),
          'mode': mode[0].toUpperCase() + mode.substring(1),
        },
    ];
  }

  /// Formats a local time, adding the date when it is not today.
  String _formatStamp(DateTime time) {
    final isToday = DateUtils.isSameDay(time, DateTime.now());
    return DateFormat(isToday ? 'hh:mm a' : 'dd/MM hh:mm a').format(time);
  }

  /// Formats Duration object into HH:mm:ss string (with leading zeros).
  String _formatDuration(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return "$hours:$minutes:$seconds";
  }

  /// Handles check-in request
  Future<void> _onCheckIn(
    CheckInRequested event,
    Emitter<AttendanceDashboardState> emit,
  ) => _punch(
    emit,
    checkingIn: true,
    method: event.method,
    qrValue: event.qrValue,
    selfieBytes: event.selfieBytes,
  );

  /// Handles check-out request
  Future<void> _onCheckOut(
    CheckOutRequested event,
    Emitter<AttendanceDashboardState> emit,
  ) => _punch(
    emit,
    checkingIn: false,
    method: event.method,
    qrValue: event.qrValue,
    selfieBytes: event.selfieBytes,
  );

  /// Returns whether the employee is checked in, or null if unknown.
  Future<bool?> _fetchCheckInStatus() async {
    try {
      return await _service.isEmployeeAlreadyCheckedIn();
    } catch (_) {
      return null;
    }
  }

  /// Sends one check-in or check-out.
  ///
  /// The server endpoint only flips the current state, so the state is read
  /// just before (to never flip the wrong way) and just after (to report what
  /// was actually recorded).
  Future<void> _punch(
    Emitter<AttendanceDashboardState> emit, {
    required bool checkingIn,
    required AttendanceMethod method,
    String? qrValue,
    Uint8List? selfieBytes,
  }) async {
    // A second tap while one is in flight would flip the state back.
    if (_isPunching) return;
    _isPunching = true;

    final action = checkingIn ? 'Check-in' : 'Check-out';
    const genericError = "Something went wrong, Please try again later.";

    emit(state.copyWith(isCheckInLoading: true));
    try {
      final verifyError = await _verifyEvent(method, qrValue, selfieBytes);
      if (verifyError != null) {
        emit(state.copyWith(errorMessage: verifyError));
        return;
      }
      final info = await getLocation();
      final prefix = checkingIn ? 'in' : 'out';
      final data = {
        checkingIn ? 'check_in' : 'check_out': _normalizeDate(
          _getCurrentDateTime(),
        ),
        '${prefix}_mode': 'systray',
        '${prefix}_latitude': info["latitude"],
        '${prefix}_longitude': info["longitude"],
        '${prefix}_browser': 'Flutter App',
      };

      // Checked last, right before the call that flips the state.
      final before = await _fetchCheckInStatus();
      if (before == null) {
        emit(
          state.copyWith(
            isStatusKnown: false,
            errorMessage:
                "Couldn't confirm your attendance status. Nothing was recorded.",
          ),
        );
        add(RefreshDashboard());
        return;
      }
      if (before == checkingIn) {
        emit(
          state.copyWith(
            isCheckIn: before,
            isStatusKnown: true,
            errorMessage:
                "You are already checked ${checkingIn ? 'in' : 'out'}. Nothing was changed.",
          ),
        );
        add(RefreshDashboard());
        return;
      }

      // A failed call may still have reached the server (e.g. a timeout), so
      // keep the reason and let the state check below decide the outcome.
      String? failure;
      try {
        final sent = checkingIn
            ? await _service.createAttendanceDetails(data)
            : await _service.writeAttendanceDetails(data);
        if (!sent) failure = "$action failed";
      } on AttendanceActionException catch (e) {
        failure = e.message;
      } catch (_) {
        failure = genericError;
      }

      final after = await _fetchCheckInStatus();
      if (after == checkingIn) {
        if (selfieBytes != null) {
          await _service.attachSelfie(selfieBytes);
        }
        if (!checkingIn) {
          _timer?.cancel();
          _todayCheckInDateTime = null;
        }
        emit(
          state.copyWith(
            isCheckIn: after,
            isStatusKnown: true,
            successMessage: "$action successful",
          ),
        );
      } else {
        emit(
          state.copyWith(
            isStatusKnown: after != null,
            errorMessage:
                failure ??
                (after == null
                    ? "$action was sent but could not be confirmed. Refresh before trying again."
                    : "$action was not recorded. Please try again."),
          ),
        );
      }
      add(RefreshDashboard());
    } catch (e) {
      emit(state.copyWith(errorMessage: genericError));
    } finally {
      _isPunching = false;
      emit(state.copyWith(isCheckInLoading: false));
    }
  }

  /// Verifies the chosen method. For selfie, the face must match the
  /// employee's profile photo; anything else blocks the punch.
  Future<String?> _verifyEvent(
    AttendanceMethod method,
    String? qrValue,
    Uint8List? selfieBytes,
  ) async {
    if (method == AttendanceMethod.selfie) {
      if (selfieBytes == null) return 'No selfie captured';
      var profileBytes = state.profileImageBytes;
      if (profileBytes == null) {
        final profile = await _service.loadProfile();
        if (profile.isNotEmpty) {
          profileBytes = decodeOdooImage(profile[0]['image_1920']);
        }
      }
      final outcome = await FaceMatchService.verify(
        profileBytes: profileBytes,
        selfieBytes: selfieBytes,
      );
      return FaceMatchService.messageFor(outcome);
    }
    return _service.verifyMethod(method, qrValue);
  }

  /// Simple refresh trigger — reloads all dashboard data
  void _onRefresh(
    RefreshDashboard event,
    Emitter<AttendanceDashboardState> emit,
  ) {
    add(LoadDashboardData());
  }

  /// Collects the current GPS position, used to geo-tag attendance records.
  @visibleForTesting
  Future<Map<String, dynamic>> getLocation() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception("Location permission denied");
      }
    }

    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    return {"latitude": position.latitude, "longitude": position.longitude};
  }

  /// Returns current date-time in backend-expected format (without seconds)
  String _getCurrentDateTime() {
    final now = DateTime.now();
    return "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} "
        "${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}";
  }

  /// Ensures date string has seconds component (adds :00 if missing)
  String _normalizeDate(String date) => date.length == 16 ? "$date:00" : date;

  @override
  Future<void> close() {
    _timer?.cancel();
    return super.close();
  }
}

class _InternalUpdateWorkedHours extends AttendanceDashboardEvent {
  final String hoursText;

  const _InternalUpdateWorkedHours(this.hoursText);

  @override
  List<Object> get props => [hoursText];
}
