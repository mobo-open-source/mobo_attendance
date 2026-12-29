import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/shared/utils/odoo_datetime.dart';
import 'package:mobo_attendance/MainScreens/Dashboard/AttendanceDashboard/services/attendance_dashboard_service.dart';

DateTime at(int day, int hour) => DateTime(2025, 12, day, hour);

Map<String, dynamic> record(int employee, DateTime checkIn, [DateTime? out]) =>
    {
      'employee_id': [employee, 'Employee $employee'],
      'check_in': toOdooDateTime(checkIn),
      'check_out': out == null ? false : toOdooDateTime(out),
    };

Set<int> presentOn(int day, List<Map<String, dynamic>> records) =>
    AttendanceDashboardService.presentOn(records, at(day, 0), at(29, 10));

void main() {
  test('a forgotten check-out from an earlier day is not present', () {
    expect(
      presentOn(29, [record(1, at(26, 9)), record(2, at(28, 9))]),
      isEmpty,
    );
  });

  test('a night shift still in progress is present', () {
    expect(presentOn(29, [record(1, at(28, 22))]), {1});
  });

  test('checked in or out today counts, even after leaving', () {
    final records = [
      record(1, at(29, 8), at(29, 9)),
      record(2, at(28, 22), at(29, 6)),
      record(3, at(28, 9), at(28, 17)),
    ];
    expect(presentOn(29, records), {1, 2});
  });

  test('a past day counts who attended, not who never checked out', () {
    final records = [
      record(1, at(27, 9), at(27, 17)),
      record(2, at(27, 9)),
      record(3, at(29, 9)),
    ];
    expect(presentOn(27, records), {1, 2});
    expect(presentOn(28, records), isEmpty);
  });

  test('punctuality uses each employee\'s first check-in', () {
    final first = record(1, at(29, 8), at(29, 12));
    expect(
      AttendanceDashboardService.firstPerEmployee([
        first,
        record(1, at(29, 13)),
      ]),
      [first],
    );
  });
}
