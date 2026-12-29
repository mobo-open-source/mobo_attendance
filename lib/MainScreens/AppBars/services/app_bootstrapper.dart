import 'package:flutter/material.dart';
import 'package:bloc/bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../MainScreens/Attendance/AttendanceList/bloc/attendance_list_bloc.dart';
import '../../../MainScreens/Calendar/bloc/calendar_bloc.dart';
import '../../../MainScreens/Calendar/bloc/calendar_event.dart';
import '../../../MainScreens/Dashboard/AttendanceDashboard/bloc/attendance_dashboard_bloc.dart';
import '../../../MainScreens/Dashboard/LeaveHistory/bloc/leave_history_bloc.dart';
import '../../../MainScreens/Dashboard/PendingLeaves/bloc/pending_leave_bloc.dart';
import '../../../MainScreens/Dashboard/Report/bloc/report_bloc.dart';
import '../../../MainScreens/Dashboard/Report/bloc/report_event.dart';
import '../../../MainScreens/Dashboard/RequestAbsence/bloc/request_absence_bloc.dart';
import '../../../MainScreens/Dashboard/RequestAbsence/bloc/request_absence_event.dart';
import '../../../MainScreens/Employees/EmployeeCreate/bloc/employee_create_bloc.dart';
import '../../../MainScreens/Employees/EmployeeCreate/bloc/employee_create_event.dart';
import '../../../MainScreens/Employees/EmployeeForm/Form/bloc/employee_form_bloc.dart';
import '../../../MainScreens/Employees/EmployeeForm/SmartTabs/PrivateInfo/bloc/private_info_bloc.dart';
import '../../../MainScreens/Employees/EmployeeForm/SmartTabs/PrivateInfo/bloc/private_info_event.dart';
import '../../../MainScreens/Employees/EmployeeForm/SmartTabs/WorkInfo/bloc/work_info_bloc.dart';
import '../../../MainScreens/Employees/EmployeeList/bloc/employee_list_bloc.dart';
import 'package:intl/intl.dart';

/// Utility class to reload all BLoCs in the app to refresh data.
///
/// Typically used after switching company, logging in, or when global state needs resetting.
class AppBootstrapper {
  static final Map<Type, Bloc> _created = {};

  /// Records a BLoC as it is created, so that reloading doesn't have to create
  /// (and so load) the ones whose screens were never opened.
  static T track<T extends Bloc>(T bloc) {
    _created[T] = bloc;
    return bloc;
  }

  static void _reload<T extends Bloc>(Object event) {
    final bloc = _created[T];
    if (bloc != null && !bloc.isClosed) bloc.add(event);
  }

  /// Dispatches initialization events to every BLoC created so far.
  ///
  /// This forces them to reload their data, including:
  /// - Dashboard and reports
  /// - Attendance lists
  /// - Employee lists, forms, and private/work info
  /// - Calendar data
  ///
  /// The attendance create and edit forms load each time they are opened.
  static void reloadAppBlocs(BuildContext context) {
    // Reading the dashboard creates it if it doesn't exist yet.
    context.read<AttendanceDashboardBloc>().add(LoadDashboardData());
    _reload<ReportBloc>(InitializeReport());
    _reload<LeaveHistoryBloc>(InitializeLeaveHistory());
    _reload<PendingLeaveBloc>(InitializePendingLeave());
    _reload<RequestAbsenceBloc>(InitializeRequestAbsence());
    _reload<EmployeeListBloc>(InitializeEmployeeList());
    _reload<AttendanceListBloc>(const LoadAttendance(page: 0));
    _reload<CalendarBloc>(
      LoadCalendarData(
        month: DateFormat.MMMM().format(DateTime.now()),
        year: DateTime.now().year,
      ),
    );
    _reload<EmployeeCreateBloc>(InitializeCreateEmployee());
    _reload<EmployeeFormBloc>(LoadEmployeeDetails());
    _reload<PrivateInfoBloc>(LoadPrivateInfoDetails());
    _reload<WorkInfoBloc>(LoadWorkInfoDetails());
  }
}
