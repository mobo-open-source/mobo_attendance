import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/shared/utils/odoo_datetime.dart';
import 'package:mobo_attendance/MainScreens/Dashboard/AttendanceDashboard/services/attendance_dashboard_service.dart';

/// An Odoo record for local times in December 2025.
Map<String, dynamic> record(DateTime checkIn, DateTime? checkOut, num hours) =>
    {
      'check_in': toOdooDateTime(checkIn),
      'check_out': checkOut == null ? false : toOdooDateTime(checkOut),
      'worked_hours': hours,
    };

DateTime at(int day, int hour) => DateTime(2025, 12, day, hour);

Map<String, dynamic> summarize(
  List<Map<String, dynamic>> records, {
  String? activeCheckIn,
}) => AttendanceDashboardService.summarizeAttendance(
  records: records,
  activeCheckIn: activeCheckIn,
  now: at(29, 15),
);

void main() {
  test('earlier days are left out of today figures', () {
    final today = record(at(29, 9), at(29, 12), 3);
    final result = summarize([record(at(25, 7), at(25, 15), 8), today]);

    expect(result['totalWorkedHours'], 3);
    expect(result['firstCheckIn'], today['check_in']);
    expect(result['lastCheckOut'], today['check_out']);
    expect(result['records'], hasLength(2));
  });

  test('nothing today gives empty figures', () {
    final result = summarize([record(at(28, 9), at(28, 17), 8)]);

    expect(result['totalWorkedHours'], 0);
    expect(result['firstCheckIn'], isNull);
    expect(result['lastCheckOut'], isNull);
  });

  test('an overnight shift counts only the hours after midnight', () {
    final result = summarize([record(at(28, 22), at(29, 2), 4)]);

    expect(result['totalWorkedHours'], closeTo(2, 0.001));
    expect(result['firstCheckIn'], isNull);
  });

  test('a shift still open from yesterday starts today at midnight', () {
    final open = record(at(28, 22), null, 0);
    final result = summarize([open], activeCheckIn: open['check_in']);

    expect(result['totalWorkedHours'], 0);
    expect(result['firstCheckIn'], toOdooDateTime(at(29, 0)));
  });
}
