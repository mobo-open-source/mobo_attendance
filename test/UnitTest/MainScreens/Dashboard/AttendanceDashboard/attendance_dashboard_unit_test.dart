import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/MainScreens/Dashboard/AttendanceDashboard/bloc/attendance_dashboard_bloc.dart';
import 'package:mobo_attendance/MainScreens/Dashboard/AttendanceDashboard/services/attendance_dashboard_service.dart';
import 'package:mocktail/mocktail.dart';

class TestAttendanceDashboardBloc extends AttendanceDashboardBloc {
  TestAttendanceDashboardBloc(super.service);

  @override
  Future<Map<String, dynamic>> getLocation() async {
    return {"latitude": 10.0, "longitude": 20.0};
  }
}

class MockAttendanceDashboardService extends Mock
    implements AttendanceDashboardService {}

void main() {
  late MockAttendanceDashboardService mockService;
  late AttendanceDashboardBloc bloc;

  setUpAll(() => registerFallbackValue(AttendanceMethod.gps));

  setUp(() {
    mockService = MockAttendanceDashboardService();
    // Check-in/out verify the chosen method first; null means it passed.
    when(
      () => mockService.verifyMethod(any(), any()),
    ).thenAnswer((_) async => null);
    bloc = TestAttendanceDashboardBloc(mockService);
  });

  /// Answers the status query in order: before the punch, then after it.
  /// A null entry makes that query fail.
  void stubStatus(List<bool?> answers) {
    final queue = [...answers];
    when(() => mockService.isEmployeeAlreadyCheckedIn()).thenAnswer((_) async {
      final next = queue.length > 1 ? queue.removeAt(0) : queue.first;
      if (next == null) throw Exception('status query failed');
      return next;
    });
  }

  group('AttendanceDashboardBloc - Check-in', () {
    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'emits loading states when check-in succeeds',
      build: () {
        stubStatus([false, true]);
        when(
          () => mockService.createAttendanceDetails(any()),
        ).thenAnswer((_) async => true);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      expect: () => [
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading start',
          true,
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.successMessage,
          'successMessage',
          'Check-in successful',
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading end',
          false,
        ),
        // The dashboard refresh that follows a successful punch.
        isA<AttendanceDashboardState>(),
      ],
      verify: (_) {
        verify(
          () => mockService.createAttendanceDetails(
            any(that: containsPair('in_mode', 'systray')),
          ),
        ).called(1);
      },
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'emits loading states and errorMessage when check-in fails',
      build: () {
        stubStatus([false, false]);
        when(
          () => mockService.createAttendanceDetails(any()),
        ).thenAnswer((_) async => false);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      expect: () => [
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading start',
          true,
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.errorMessage,
          'errorMessage',
          'Check-in failed',
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading end',
          false,
        ),
        isA<AttendanceDashboardState>(),
      ],
      verify: (_) {
        verify(
          () => mockService.createAttendanceDetails(
            any(that: containsPair('in_mode', 'systray')),
          ),
        ).called(1);
      },
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'emits loading states and errorMessage when check-in throws an exception',
      build: () {
        stubStatus([false, false]);
        when(
          () => mockService.createAttendanceDetails(any()),
        ).thenThrow(Exception('Network error'));
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      expect: () => [
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading start',
          true,
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.errorMessage,
          'errorMessage',
          'Something went wrong, Please try again later.',
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading end',
          false,
        ),
        isA<AttendanceDashboardState>(),
      ],
      verify: (_) {
        verify(
          () => mockService.createAttendanceDetails(
            any(that: containsPair('in_mode', 'systray')),
          ),
        ).called(1);
      },
    );
  });

  group('AttendanceDashboardBloc - Check-out', () {
    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'emits loading states when check-out succeeds',
      build: () {
        stubStatus([true, false]);
        when(
          () => mockService.writeAttendanceDetails(any()),
        ).thenAnswer((_) async => true);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckOutRequested()),
      expect: () => [
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading start',
          true,
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.successMessage,
          'successMessage',
          'Check-out successful',
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading end',
          false,
        ),
        // The dashboard refresh that follows a successful punch.
        isA<AttendanceDashboardState>(),
      ],
      verify: (_) {
        verify(
          () => mockService.writeAttendanceDetails(
            any(that: containsPair('out_mode', 'systray')),
          ),
        ).called(1);
      },
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'emits loading states and errorMessage when check-out fails',
      build: () {
        stubStatus([true, true]);
        when(
          () => mockService.writeAttendanceDetails(any()),
        ).thenAnswer((_) async => false);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckOutRequested()),
      expect: () => [
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading start',
          true,
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.errorMessage,
          'errorMessage',
          'Check-out failed',
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading end',
          false,
        ),
        isA<AttendanceDashboardState>(),
      ],
      verify: (_) {
        verify(
          () => mockService.writeAttendanceDetails(
            any(that: containsPair('out_mode', 'systray')),
          ),
        ).called(1);
      },
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'emits loading states and errorMessage when check-out throws an exception',
      build: () {
        stubStatus([true, true]);
        when(
          () => mockService.writeAttendanceDetails(any()),
        ).thenThrow(Exception('Network error'));
        return bloc;
      },
      act: (bloc) => bloc.add(CheckOutRequested()),
      expect: () => [
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading start',
          true,
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.errorMessage,
          'errorMessage',
          'Something went wrong, Please try again later.',
        ),
        isA<AttendanceDashboardState>().having(
          (s) => s.isCheckInLoading,
          'loading end',
          false,
        ),
        isA<AttendanceDashboardState>(),
      ],
      verify: (_) {
        verify(
          () => mockService.writeAttendanceDetails(
            any(that: containsPair('out_mode', 'systray')),
          ),
        ).called(1);
      },
    );
  });

  group('AttendanceDashboardBloc - punch safety', () {
    void verifyNoPunch() {
      verifyNever(() => mockService.createAttendanceDetails(any()));
      verifyNever(() => mockService.writeAttendanceDetails(any()));
    }

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'Check In never checks out an employee who is already checked in',
      build: () {
        stubStatus([true]);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      verify: (_) => verifyNoPunch(),
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'Check Out never checks in an employee who is already checked out',
      build: () {
        stubStatus([false]);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckOutRequested()),
      verify: (_) => verifyNoPunch(),
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'nothing is sent when the status cannot be read',
      build: () {
        stubStatus([null]);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      verify: (_) => verifyNoPunch(),
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'no success message when the state after the punch is wrong',
      build: () {
        stubStatus([false, false]);
        when(
          () => mockService.createAttendanceDetails(any()),
        ).thenAnswer((_) async => true);
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      verify: (bloc) => expect(bloc.state.successMessage, isNull),
      expect: () => contains(
        isA<AttendanceDashboardState>().having(
          (s) => s.errorMessage,
          'errorMessage',
          'Check-in was not recorded. Please try again.',
        ),
      ),
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'success when the call failed but the punch was recorded',
      build: () {
        stubStatus([false, true]);
        when(
          () => mockService.createAttendanceDetails(any()),
        ).thenThrow(Exception('timeout'));
        return bloc;
      },
      act: (bloc) => bloc.add(CheckInRequested()),
      expect: () => contains(
        isA<AttendanceDashboardState>().having(
          (s) => s.successMessage,
          'successMessage',
          'Check-in successful',
        ),
      ),
    );

    blocTest<AttendanceDashboardBloc, AttendanceDashboardState>(
      'a double tap sends only one punch',
      build: () {
        stubStatus([false, true]);
        when(
          () => mockService.createAttendanceDetails(any()),
        ).thenAnswer((_) async => true);
        return bloc;
      },
      act: (bloc) => bloc
        ..add(CheckInRequested())
        ..add(CheckInRequested()),
      verify: (_) =>
          verify(() => mockService.createAttendanceDetails(any())).called(1),
    );
  });
}
