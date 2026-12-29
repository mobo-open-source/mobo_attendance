import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/MainScreens/Attendance/AttendanceCreate/bloc/create_attendance_bloc.dart';
import 'package:mobo_attendance/MainScreens/Attendance/AttendanceCreate/services/attendance_create_service.dart';
import 'package:mobo_attendance/MainScreens/Attendance/AttendanceForm/bloc/attendance_form_bloc.dart';
import 'package:mobo_attendance/MainScreens/Attendance/AttendanceForm/services/attendance_form_service.dart';
import 'package:mocktail/mocktail.dart';

class MockCreateService extends Mock implements AttendanceCreateService {}

class MockFormService extends Mock implements AttendanceFormService {}

const employees = [
  {'id': 1, 'name': 'Demo'},
];

void main() {
  test('opening the create form loads employees and a check-in time', () async {
    final service = MockCreateService();
    when(() => service.initializeClient()).thenAnswer((_) async {});
    when(() => service.fetchEmployees()).thenAnswer((_) async => employees);
    final bloc = CreateAttendanceBloc(service);
    addTearDown(bloc.close);

    bloc.add(InitializeCreateAttendance());
    final state =
        await bloc.stream.firstWhere((s) => s is CreateAttendanceLoaded)
            as CreateAttendanceLoaded;

    expect(state.employees, employees);
    expect(state.checkIn, isNotEmpty);
  });

  test(
    'opening a record loads it together with the employee choices',
    () async {
      final service = MockFormService();
      when(() => service.canManageSkills()).thenAnswer((_) async => true);
      when(() => service.fetchAttendance(5)).thenAnswer(
        (_) async => [
          {'id': 5, 'worked_hours': 1.0},
        ],
      );
      when(() => service.fetchEmployees()).thenAnswer((_) async => employees);
      final bloc = AttendanceFormBloc(service: service);
      addTearDown(bloc.close);

      bloc.add(
        const InitializeAttendance(attendanceId: 5, workingHours: '01:00'),
      );
      final state =
          await bloc.stream.firstWhere((s) => s is AttendanceFormLoaded)
              as AttendanceFormLoaded;

      expect(state.record?['id'], 5);
      expect(state.employees, employees);
    },
  );
}
