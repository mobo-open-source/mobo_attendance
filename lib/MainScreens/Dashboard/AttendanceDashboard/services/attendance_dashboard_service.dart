import '../../../../CommonWidgets/shared/utils/odoo_datetime.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../CommonWidgets/core/company/session/company_session_manager.dart';

/// Thrown when a check-in / check-out is rejected, carrying a user-facing
/// explanation.
class AttendanceActionException implements Exception {
  final String message;
  AttendanceActionException(this.message);

  @override
  String toString() => message;
}

/// Method used to verify a check-in / check-out.
enum AttendanceMethod { gps, qr, selfie }

/// Service layer responsible for all backend communication related to the
/// attendance dashboard.
///
/// Handles:
/// - Odoo RPC calls (via CompanySessionManager)
/// - Version-aware logic (differences between Odoo 17 / 18+)
/// - Employee check-in / check-out
/// - Statistics (present/absent counts, punctuality, pending leaves)
/// - Trends (absenteeism last 7 days)
/// - Profile image loading
class AttendanceDashboardService {
  /// Extracts the major version number from Odoo's server_version string
  /// (e.g. "18.0" → 18, "16.0+e" → 16)
  int parseMajorVersion(String serverVersion) {
    final match = RegExp(r'\d+').firstMatch(serverVersion);
    if (match != null) {
      return int.tryParse(match.group(0)!) ?? 0;
    }
    return 0;
  }

  /// Checks whether current user belongs to the Attendance Manager group
  /// (`hr_attendance.group_hr_attendance_manager`)
  ///
  /// Uses version-aware argument order (Odoo 18+ requires user_id as first arg)
  Future<bool> isAdmin() async {
    final prefs = await SharedPreferences.getInstance();
    final String version = prefs.getString('serverVersion') ?? '0';
    final int userId = prefs.getInt('userId') ?? 0;
    final int majorVersion = parseMajorVersion(version);

    if (majorVersion >= 18) {
      return await CompanySessionManager.callKwWithCompany({
            'model': 'res.users',
            'method': 'has_group',
            'args': [userId, 'hr_attendance.group_hr_attendance_manager'],
            'kwargs': {},
          }) ==
          true;
    } else {
      return await CompanySessionManager.callKwWithCompany({
            'model': 'res.users',
            'method': 'has_group',
            'args': ['hr_attendance.group_hr_attendance_manager'],
            'kwargs': {},
          }) ==
          true;
    }
  }

  /// An open attendance older than this is taken to be a forgotten check-out,
  /// not a shift still in progress. Matches the 16 hours the "errors" filters use.
  static const maxShift = Duration(hours: 16);

  /// IDs of the employees who attended on the local day [day].
  ///
  /// That is anyone with a check-in or check-out on that day, plus, for the
  /// current day, anyone still on a shift that started the evening before.
  @visibleForTesting
  static Set<int> presentOn(List<dynamic> records, DateTime day, DateTime now) {
    final start = DateTime(day.year, day.month, day.day);
    final end = DateTime(day.year, day.month, day.day + 1);
    final isToday = !now.isBefore(start) && now.isBefore(end);

    final ids = <int>{};
    for (final record in records) {
      final employee = record['employee_id'];
      final checkIn = parseOdooDateTime(record['check_in']);
      if (employee is! List || employee.isEmpty || checkIn == null) continue;
      if (!checkIn.isBefore(end)) continue;

      final checkOut = parseOdooDateTime(record['check_out']);
      final attended =
          !checkIn.isBefore(start) ||
          (checkOut != null
              ? checkOut.isAfter(start)
              : isToday && now.difference(checkIn) < maxShift);
      if (attended) ids.add(employee.first as int);
    }
    return ids;
  }

  /// Attendance records that could count towards any day from [from] on.
  Future<List<dynamic>> _attendancesFrom(DateTime from) async {
    final since = toOdooDateTime(from);
    return await CompanySessionManager.callKwWithCompany({
          'model': 'hr.attendance',
          'method': 'search_read',
          'args': [
            [
              '|',
              '|',
              ['check_in', '>=', since],
              ['check_out', '>=', since],
              ['check_out', '=', false],
            ],
          ],
          'kwargs': {
            'fields': ['employee_id', 'check_in', 'check_out'],
          },
        })
        as List<dynamic>;
  }

  /// Returns last 7 days absenteeism trend (count + employee IDs per day):
  /// the employees who did not attend on each day.
  Future<List<Map<String, dynamic>>> getAbsenteeismTrendLast7Days() async {
    try {
      final now = DateTime.now();
      final days = List.generate(
        7,
        (i) => DateTime(now.year, now.month, now.day - 6 + i),
      );

      final employees =
          await CompanySessionManager.callKwWithCompany({
                'model': 'hr.employee',
                'method': 'search_read',
                'args': [[]],
                'kwargs': {
                  'fields': ['id'],
                },
              })
              as List<dynamic>;
      final records = await _attendancesFrom(days.first);

      return days.map((day) {
        final present = presentOn(records, day, now);
        final absent = [
          for (final employee in employees)
            if (!present.contains(employee['id'])) employee['id'] as int,
        ];
        return {
          'date': day.toIso8601String().split('T')[0],
          'absentCount': absent.length,
          'absentEmployeeIds': absent,
        };
      }).toList();
    } catch (e) {
      return [];
    }
  }

  /// Determines if current user has HR Leave Manager rights
  /// (`hr_holidays.group_hr_holidays_user`)
  Future<bool> isHrLeaveManager() async {
    final prefs = await SharedPreferences.getInstance();
    final String version = prefs.getString('serverVersion') ?? '0';
    final int userId = prefs.getInt('userId') ?? 0;

    final int majorVersion = parseMajorVersion(version);

    if (majorVersion >= 18) {
      return await CompanySessionManager.callKwWithCompany({
            'model': 'res.users',
            'method': 'has_group',
            'args': [userId, 'hr_holidays.group_hr_holidays_user'],
            'kwargs': {},
          }) ==
          true;
    } else {
      return await CompanySessionManager.callKwWithCompany({
            'model': 'res.users',
            'method': 'has_group',
            'args': ['hr_holidays.group_hr_holidays_user'],
            'kwargs': {},
          }) ==
          true;
    }
  }

  /// Returns total number of employees (hr.employee records)
  Future<int> staffCount() async {
    try {
      final employeeCount = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.employee',
        'method': 'search_count',
        'args': [[]],
        'kwargs': {},
      });
      return employeeCount ?? 0;
    } catch (e) {
      throw Exception('Failed to count Employees: $e');
    }
  }

  /// Returns count and IDs of employees who attended today
  Future<Map<String, dynamic>> getPresentEmployees() async {
    try {
      // search_read + dedupe instead of read_group: Odoo 20 changed the
      // read_group signature/return shape, which broke this count.
      final now = DateTime.now();
      final records = await _attendancesFrom(
        DateTime(now.year, now.month, now.day),
      );
      final employeeIds = presentOn(records, now, now).toList();

      return {'count': employeeIds.length, 'employeeIds': employeeIds};
    } catch (e) {
      throw Exception('Failed to get present employees: $e');
    }
  }

  /// Returns count and IDs of employees NOT present today
  /// (all employees minus currently present ones)
  Future<Map<String, dynamic>> getAbsentEmployees(List<int> ids) async {
    try {
      final result =
          await CompanySessionManager.callKwWithCompany({
                'model': 'hr.employee',
                'method': 'search_read',
                'args': [
                  [
                    ['id', 'not in', ids],
                  ],
                ],
                'kwargs': {
                  'fields': ['id', 'name'],
                },
              })
              as List<dynamic>;

      final List<int> employeeIds = result
          .map<int>((e) => e['id'] as int)
          .toList();

      return {'count': result.length, 'employeeIds': employeeIds};
    } catch (e) {
      throw Exception('Failed to get absent employees: $e');
    }
  }

  /// Number of leave requests that are not yet validated, refused or draft
  Future<int> pendingLeaveCount() async {
    try {
      final count = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.leave',
        'method': 'search_count',
        'args': [
          [
            [
              'state',
              'not in',
              ['validate', 'draft', 'refuse'],
            ],
          ],
        ],
        'kwargs': {},
      });

      return count ?? 0;
    } catch (e) {
      throw Exception('Failed to count pending leaves: $e');
    }
  }

  /// Returns list of pending leave requests with relevant fields
  Future<List<Map<String, dynamic>>> pendingLeaves() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String version = prefs.getString('serverVersion') ?? '0';
      final int majorVersion = parseMajorVersion(version);

      List<String> fields;
      if (majorVersion >= 18) {
        fields = [
          'name',
          'employee_id',
          'request_date_from',
          'request_date_to',
          'state',
          'holiday_status_id',
        ];
      } else {
        fields = [
          'name',
          'employee_id',
          'request_date_from',
          'request_date_to',
          'state',
          'holiday_status_id',
          'number_of_days_display',
        ];
      }

      final records = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.leave',
        'method': 'search_read',
        'args': [
          [
            [
              'state',
              'not in',
              ['validate', 'draft', 'refuse'],
            ],
          ],
        ],
        'kwargs': {'fields': fields, 'order': 'request_date_from desc'},
      });

      return (records as List)
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (e) {
      throw Exception('Failed to load non-validated leaves: $e');
    }
  }

  /// Creates a new attendance record (check-in)
  ///
  /// Also calls the systray attendance endpoint for real-time tracking
  Future<bool> createAttendanceDetails(Map<String, dynamic> data) async {
    Object? failure;
    try {
      final result = await CompanySessionManager.callSystrayAttendance(
        latitude: data['in_latitude'],
        longitude: data['in_longitude'],
      );
      if (result is Map && result['error'] != null) {
        failure = result['error'];
      } else {
        return true;
      }
    } catch (e) {
      failure = e;
    }
    throw AttendanceActionException(await _explainFailure(failure, 'Check-in'));
  }

  /// Updates the current open attendance record (check-out)
  Future<bool> writeAttendanceDetails(Map<String, dynamic> data) async {
    Object? failure;
    try {
      final result = await CompanySessionManager.callSystrayAttendance(
        latitude: data['out_latitude'],
        longitude: data['out_longitude'],
      );
      if (result is Map && result['error'] != null) {
        failure = result['error'];
      } else {
        return true;
      }
    } catch (e) {
      failure = e;
    }
    throw AttendanceActionException(
      await _explainFailure(failure, 'Check-out'),
    );
  }

  /// Builds a user-facing reason for a failed check-in / check-out.
  ///
  /// The server resolves the employee from the session user, so the most
  /// common cause is a login with no employee record; it is checked first.
  Future<String> _explainFailure(Object? failure, String action) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId') ?? 0;
      final employees = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.employee',
        'method': 'search_read',
        'args': [
          [
            ['user_id', '=', userId],
          ],
        ],
        'kwargs': {
          'fields': ['id'],
          'limit': 1,
          'context': {'active_test': false},
        },
      });
      if (employees == null || employees.isEmpty) {
        return 'No employee is linked to this user, so $action is not '
            'possible. Please contact your administrator.';
      }
    } catch (_) {}

    if (failure is OdooException) {
      final text = failure.message.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return '$action failed. Please try again.';
  }

  /// Validates the chosen check-in/out method before the punch is sent.
  ///
  /// Returns an error message, or null when the method is verified.
  /// GPS needs no extra check; QR must match the employee badge barcode.
  Future<String?> verifyMethod(AttendanceMethod method, String? qrValue) async {
    if (method != AttendanceMethod.qr) return null;
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('userId') ?? 0;
    final result = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.employee',
      'method': 'search_read',
      'args': [
        [
          ['user_id', '=', userId],
        ],
      ],
      'kwargs': {
        'fields': ['barcode'],
        'limit': 1,
      },
    });
    final barcode = (result is List && result.isNotEmpty)
        ? result[0]['barcode']
        : null;
    if (barcode is! String || barcode.isEmpty) {
      return 'No badge ID is configured for your employee profile';
    }
    if (qrValue == null || qrValue.trim() != barcode.trim()) {
      return 'Invalid QR code. Please scan your own badge code';
    }
    return null;
  }

  /// Attaches a selfie photo to the employee's latest attendance record.
  /// Best effort: the punch itself has already succeeded.
  Future<void> attachSelfie(Uint8List bytes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId = prefs.getInt('userId') ?? 0;
      final employee = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.employee',
        'method': 'search_read',
        'args': [
          [
            ['user_id', '=', userId],
          ],
        ],
        'kwargs': {
          'fields': ['id'],
          'limit': 1,
        },
      });
      if (employee == null || employee.isEmpty) return;
      final attendance = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.attendance',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'domain': [
            ['employee_id', '=', employee[0]['id']],
          ],
          'fields': ['id'],
          'order': 'id desc',
          'limit': 1,
        },
      });
      if (attendance == null || attendance.isEmpty) return;
      final id = attendance[0]['id'];
      await CompanySessionManager.callKwWithCompany({
        'model': 'ir.attachment',
        'method': 'create',
        'args': [
          {
            'name': 'attendance_selfie_$id.jpg',
            'datas': base64Encode(bytes),
            'res_model': 'hr.attendance',
            'res_id': id,
            'mimetype': 'image/jpeg',
          },
        ],
        'kwargs': {},
      });
    } catch (_) {}
  }

  /// Checks if the current user has an open attendance record (check_out = false)
  Future<bool> isEmployeeAlreadyCheckedIn() async {
    final prefs = await SharedPreferences.getInstance();
    int userId = prefs.getInt('userId') ?? 0;

    final employeeResult = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.employee',
      'method': 'search_read',
      'args': [
        [
          ['user_id', '=', userId],
        ],
      ],
      'kwargs': {
        'fields': ['id', 'name'],
        'limit': 1,
      },
    });

    if (employeeResult == null || employeeResult.isEmpty) {
      return false;
    }
    final employeeId = employeeResult[0]['id'];
    final result = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.attendance',
      'method': 'search_read',
      'args': [],
      'kwargs': {
        'domain': [
          ['employee_id', '=', employeeId],
          ['check_out', '=', false],
        ],
        'fields': ['id'],
        'limit': 1,
      },
    });

    return result != null && result.isNotEmpty;
  }

  /// Returns detailed information about today's (and recent) attendance records
  ///
  /// Includes:
  /// - total worked hours
  /// - first check-in time
  /// - active check-in (if open)
  /// - last check-out time
  /// - list of all recent records
  Future<dynamic> checkInDetails() async {
    final prefs = await SharedPreferences.getInstance();
    int userId = prefs.getInt('userId') ?? 0;
    final String version = prefs.getString('serverVersion') ?? '0';
    final int majorVersion = parseMajorVersion(version);

    final employeeResult = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.employee',
      'method': 'search_read',
      'args': [
        [
          ['user_id', '=', userId],
        ],
      ],
      'kwargs': {
        'fields': ['id'],
        'limit': 1,
      },
    });
    if (employeeResult == null || employeeResult.isEmpty) {
      return null;
    }

    final employeeId = employeeResult[0]['id'];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Five days are fetched for Recent Activity; the figures use today only.
    final fiveDaysAgo = today.subtract(const Duration(days: 4));

    final tomorrow = today.add(const Duration(days: 1));

    final start = toOdooDateTime(fiveDaysAgo);
    final end = toOdooDateTime(tomorrow);

    List<String> fields;
    if (majorVersion >= 19) {
      fields = [
        'id',
        'check_in',
        'check_out',
        'worked_hours',
        'in_mode',
        'out_mode',
      ];
    } else {
      fields = [
        'id',
        'check_in',
        'check_out',
        'worked_hours',
        'in_mode',
        'out_mode',
        'in_country_name',
        'out_country_name',
      ];
    }

    final recentRecords = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.attendance',
      'method': 'search_read',
      'args': [],
      'kwargs': {
        'domain': [
          ['employee_id', '=', employeeId],
          ['check_in', '>=', start],
          ['check_in', '<', end],
        ],
        'fields': fields,
        'order': 'check_in asc',
      },
    });

    final activeAttendance = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.attendance',
      'method': 'search_read',
      'args': [],
      'kwargs': {
        'domain': [
          ['employee_id', '=', employeeId],
          ['check_out', '=', false],
        ],
        'fields': ['check_in'],
        'limit': 1,
      },
    });

    final String? activeCheckIn =
        activeAttendance != null && activeAttendance.isNotEmpty
        ? activeAttendance[0]['check_in']
        : null;

    return summarizeAttendance(
      records: recentRecords ?? [],
      activeCheckIn: activeCheckIn,
      now: now,
    );
  }

  /// Works out today's figures from recent attendance [records].
  ///
  /// Only time falling on the local day of [now] is counted, so a shift that
  /// started yesterday contributes just its hours since midnight. The open
  /// attendance is not counted here; the dashboard timer adds it.
  @visibleForTesting
  static Map<String, dynamic> summarizeAttendance({
    required List<dynamic> records,
    required String? activeCheckIn,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);

    double totalWorkedHours = 0.0;
    String? firstCheckIn;
    String? lastCheckOut;

    // [records] are ordered by check-in, oldest first.
    for (final att in records) {
      final checkIn = parseOdooDateTime(att['check_in']);
      final checkOut = parseOdooDateTime(att['check_out']);
      if (checkIn == null) continue;

      if (!checkIn.isBefore(today)) firstCheckIn ??= att['check_in'];

      if (checkOut == null || !checkOut.isAfter(today)) continue;
      lastCheckOut = att['check_out'];

      double worked = (att['worked_hours'] as num?)?.toDouble() ?? 0.0;
      if (checkIn.isBefore(today)) {
        // Keep the share of the server's figure that falls after midnight.
        worked *=
            checkOut.difference(today).inSeconds /
            checkOut.difference(checkIn).inSeconds;
      }
      totalWorkedHours += worked;
    }

    final activeSince = parseOdooDateTime(activeCheckIn);
    if (activeSince != null && activeSince.isBefore(today)) {
      firstCheckIn ??= toOdooDateTime(today);
    }

    return {
      "totalWorkedHours": totalWorkedHours,
      "firstCheckIn": firstCheckIn,
      "activeCheckIn": activeCheckIn,
      "lastCheckOut": lastCheckOut,
      "records": records,
    };
  }

  /// Loads base64-encoded profile image (image_1920 field) of current user
  Future<List<Map<String, dynamic>>> loadProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      int userId = prefs.getInt('userId') ?? 0;

      final response = await CompanySessionManager.callKwWithCompany({
        'model': 'res.users',
        'method': 'search_read',
        'args': [
          [
            ['id', '=', userId],
          ],
        ],
        'kwargs': {
          'fields': ['image_1920'],
        },
      });

      if (response != null) {
        return List<Map<String, dynamic>>.from(response);
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  /// Calculates total worked hours in the current calendar month
  Future<double> getCurrentMonthWorkedHours() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      int userId = prefs.getInt('userId') ?? 0;

      final employeeResult = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.employee',
        'method': 'search_read',
        'args': [
          [
            ['user_id', '=', userId],
          ],
        ],
        'kwargs': {
          'fields': ['id'],
          'limit': 1,
        },
      });

      if (employeeResult == null || employeeResult.isEmpty) {
        return 0.0;
      }

      final employeeId = employeeResult[0]['id'];

      final now = DateTime.now();
      final firstDay = DateTime(now.year, now.month, 1);
      final nextMonth = DateTime(now.year, now.month + 1, 1);

      final start = toOdooDateTime(firstDay);
      final end = toOdooDateTime(nextMonth);

      final records = await CompanySessionManager.callKwWithCompany({
        'model': 'hr.attendance',
        'method': 'search_read',
        'args': [],
        'kwargs': {
          'domain': [
            ['employee_id', '=', employeeId],
            ['check_in', '>=', start],
            ['check_in', '<', end],
          ],
          'fields': ['worked_hours'],
          'order': 'check_in asc',
        },
      });

      if (records == null || records.isEmpty) {
        return 0.0;
      }

      double monthlyHours = 0.0;
      for (var att in records) {
        monthlyHours += (att['worked_hours'] ?? 0.0);
      }

      return monthlyHours;
    } catch (e) {
      return 0.0;
    }
  }

  /// Each employee's first check-in of today, used to judge punctuality.
  Future<List<Map<String, dynamic>>> getPresentEmployeesToday() async {
    final now = DateTime.now();
    final result = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.attendance',
      'method': 'search_read',
      'args': [
        [
          [
            'check_in',
            '>=',
            toOdooDateTime(DateTime(now.year, now.month, now.day)),
          ],
        ],
      ],
      'kwargs': {
        'fields': ['employee_id', 'check_in'],
        'order': 'check_in asc',
      },
    });

    return firstPerEmployee(List<Map<String, dynamic>>.from(result));
  }

  /// Keeps the first of each employee's [records].
  @visibleForTesting
  static List<Map<String, dynamic>> firstPerEmployee(
    List<Map<String, dynamic>> records,
  ) {
    final seen = <dynamic>{};
    return [
      for (final record in records)
        if (seen.add((record['employee_id'] as List).first)) record,
    ];
  }

  Future<Map<int, int>> getEmployeeCalendars(List<int> employeeIds) async {
    final result = await CompanySessionManager.callKwWithCompany({
      'model': 'hr.employee',
      'method': 'search_read',
      'args': [
        [
          ['id', 'in', employeeIds],
        ],
      ],
      'kwargs': {
        'fields': ['id', 'resource_calendar_id'],
      },
    });

    final map = <int, int>{};

    for (final emp in result) {
      if (emp['resource_calendar_id'] != false) {
        map[emp['id']] = (emp['resource_calendar_id'] as List).first;
      }
    }

    return map;
  }

  Future<Map<int, List<Map<String, dynamic>>>> getCalendarAttendances(
    Set<int> calendarIds,
  ) async {
    final result = await CompanySessionManager.callKwWithCompany({
      'model': 'resource.calendar.attendance',
      'method': 'search_read',
      'args': [
        [
          ['calendar_id', 'in', calendarIds.toList()],
        ],
      ],
      'kwargs': {
        'fields': [
          'calendar_id',
          'dayofweek',
          'hour_from',
          'hour_to',
          'day_period',
        ],
      },
    });

    final map = <int, List<Map<String, dynamic>>>{};

    for (final att in result) {
      final calId = (att['calendar_id'] as List).first;
      map.putIfAbsent(calId, () => []).add(att);
    }

    return map;
  }

  /// Returns today's punctuality classification (on time, late, early)
  /// based on resource calendar rules
  Future<AttendanceStatus> getTodayAttendanceStatusCounts({
    int graceMinutes = 0,
  }) async {
    int onTime = 0;
    int lateIn = 0;
    int earlyIn = 0;

    List<int> onTimeIds = [];
    List<int> lateInIds = [];
    List<int> earlyInIds = [];

    final present = await getPresentEmployeesToday();

    if (present.isEmpty) {
      return AttendanceStatus(
        onTime: 0,
        lateIn: 0,
        earlyIn: 0,
        onTimeIds: [],
        lateInIds: [],
        earlyInIds: [],
      );
    }

    final List<int> employeeIds = present
        .map<int>((e) => (e['employee_id'] as List).first as int)
        .toList();

    final employeeCalendars = await getEmployeeCalendars(employeeIds);

    final calendarAttendances = await getCalendarAttendances(
      employeeCalendars.values.toSet(),
    );

    final today = DateTime.now();
    final todayWeekday = (today.weekday - 1).toString();

    for (final attendance in present) {
      final empId = (attendance['employee_id'] as List).first;
      final checkIn = DateTime.parse("${attendance['check_in']}Z").toLocal();

      final calendarId = employeeCalendars[empId];

      double hourFrom = 9.0;

      if (calendarId != null) {
        final rules = calendarAttendances[calendarId] ?? [];

        if (rules.isNotEmpty) {
          final todayRule = rules.firstWhere(
            (r) => r['dayofweek'] == todayWeekday,
            orElse: () => {},
          );

          if (todayRule.isNotEmpty) {
            hourFrom = (todayRule['hour_from'] as num).toDouble();
          } else {
            hourFrom = rules.first['hour_from'];
          }
        }
      }

      final scheduledTime = DateTime(
        today.year,
        today.month,
        today.day,
        hourFrom.floor(),
        ((hourFrom % 1) * 60).round(),
      );

      final diffMinutes = checkIn.difference(scheduledTime).inMinutes;

      if (diffMinutes.abs() <= graceMinutes) {
        onTime++;
        onTimeIds.add(empId);
      } else if (diffMinutes > 0) {
        lateIn++;
        lateInIds.add(empId);
      } else {
        earlyIn++;
        earlyInIds.add(empId);
      }
    }

    return AttendanceStatus(
      onTime: onTime,
      lateIn: lateIn,
      earlyIn: earlyIn,
      onTimeIds: onTimeIds,
      lateInIds: lateInIds,
      earlyInIds: earlyInIds,
    );
  }

  /// Attempts to extract human-readable message from Odoo ValidationError
  String? extractOdooValidationError(OdooException e) {
    final text = e.toString();

    final match = RegExp(
      r'ValidationError:\s*([\s\S]*?)(?=, message:|, arguments:|, context:|\}$)',
    ).firstMatch(text);

    if (match != null) {
      return match.group(1)!.trim();
    }
    return null;
  }
}

/// DTO / model class for today's attendance punctuality breakdown
class AttendanceStatus {
  final int onTime;
  final int lateIn;
  final int earlyIn;
  final List<int> onTimeIds;
  final List<int> lateInIds;
  final List<int> earlyInIds;

  AttendanceStatus({
    required this.onTime,
    required this.lateIn,
    required this.earlyIn,
    required this.onTimeIds,
    required this.lateInIds,
    required this.earlyInIds,
  });
}
