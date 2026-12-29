import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/shared/utils/odoo_datetime.dart';
import 'package:mobo_attendance/MainScreens/Dashboard/AttendanceDashboard/bloc/attendance_dashboard_bloc.dart';
import 'package:mobo_attendance/MainScreens/Dashboard/AttendanceDashboard/services/attendance_dashboard_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockAttendanceDashboardService extends Mock
    implements AttendanceDashboardService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('recent activity is ordered by time, not by 12-hour text', () async {
    final mockService = MockAttendanceDashboardService();
    final now = DateTime.now();
    String odoo(int daysAgo, int hour) =>
        toOdooDateTime(DateTime(now.year, now.month, now.day - daysAgo, hour));
    when(() => mockService.checkInDetails()).thenAnswer(
      (_) async => {
        'records': [
          {'check_in': odoo(1, 14), 'check_out': odoo(1, 15)},
          {'check_in': odoo(0, 9), 'check_out': odoo(0, 13)},
        ],
      },
    );
    when(
      () => mockService.isEmployeeAlreadyCheckedIn(),
    ).thenAnswer((_) async => false);
    SharedPreferences.setMockInitialValues({});

    final bloc = AttendanceDashboardBloc(mockService);
    addTearDown(bloc.close);
    bloc.add(LoadDashboardData());
    final state = await bloc.stream.firstWhere((s) => !s.isLoading);
    final times = state.recentActivity.map((e) => e['time']!).toList();

    expect(times[0], endsWith('02:00 PM'));
    expect(times[1], endsWith('03:00 PM'));
    expect(times.sublist(2), ['09:00 AM', '01:00 PM']);
  });
}
