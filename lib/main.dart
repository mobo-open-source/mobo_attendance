import 'CommonWidgets/core/network/device_user_agent.dart';
import 'package:flutter/foundation.dart' show kReleaseMode;
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:intl/intl.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'CommonWidgets/core/company/providers/company_provider.dart';
import 'CommonWidgets/core/language/translation_strings.dart';
import 'CommonWidgets/core/navigation/global_keys.dart';
import 'CommonWidgets/core/providers/language_provider.dart';
import 'CommonWidgets/core/providers/locale_provider.dart';
import 'CommonWidgets/core/providers/theme_provider.dart';
import 'CommonWidgets/core/security/app_lock.dart';
import 'CommonWidgets/shared/widgets/app_lock_overlay.dart';
import 'LoginPages/login/pages/login_screen.dart';
import 'LoginPages/startPages/splash_screen.dart';
import 'MainScreens/AppBars/services/app_bootstrapper.dart';
import 'MainScreens/Attendance/AttendanceCreate/bloc/create_attendance_bloc.dart';
import 'MainScreens/Attendance/AttendanceCreate/services/attendance_create_service.dart';
import 'MainScreens/Attendance/AttendanceForm/bloc/attendance_form_bloc.dart';
import 'MainScreens/Attendance/AttendanceList/bloc/attendance_list_bloc.dart';
import 'MainScreens/Attendance/AttendanceList/services/attendance_list_service.dart';
import 'MainScreens/Calendar/bloc/calendar_bloc.dart';
import 'MainScreens/Calendar/bloc/calendar_event.dart';
import 'MainScreens/Dashboard/AttendanceDashboard/bloc/attendance_dashboard_bloc.dart';
import 'MainScreens/Dashboard/AttendanceDashboard/services/attendance_dashboard_service.dart';
import 'MainScreens/Dashboard/LeaveHistory/bloc/leave_history_bloc.dart';
import 'MainScreens/Dashboard/PendingLeaves/bloc/pending_leave_bloc.dart';
import 'MainScreens/Dashboard/Report/bloc/report_bloc.dart';
import 'MainScreens/Dashboard/Report/bloc/report_event.dart';
import 'MainScreens/Dashboard/RequestAbsence/bloc/request_absence_bloc.dart';
import 'MainScreens/Dashboard/RequestAbsence/bloc/request_absence_event.dart';
import 'MainScreens/Employees/EmployeeCreate/bloc/employee_create_bloc.dart';
import 'MainScreens/Employees/EmployeeCreate/bloc/employee_create_event.dart';
import 'MainScreens/Employees/EmployeeForm/Form/bloc/employee_form_bloc.dart';
import 'MainScreens/Employees/EmployeeForm/SmartTabs/PrivateInfo/bloc/private_info_bloc.dart';
import 'MainScreens/Employees/EmployeeForm/SmartTabs/PrivateInfo/bloc/private_info_event.dart';
import 'MainScreens/Employees/EmployeeForm/SmartTabs/WorkInfo/bloc/work_info_bloc.dart';
import 'MainScreens/Employees/EmployeeList/bloc/employee_list_bloc.dart';
import 'Profile/settings/services/settings_storage_service.dart';

final GlobalKey<NavigatorState> navigatorKey = appNavigatorKey;

/// Entry point of the application.
///
/// Responsibilities:
///   • Ensures Flutter bindings are initialized
///   • Initializes date formatting for intl
///   • Loads saved language and preloads translations if needed
///   • Loads reduce motion preference
///   • Initializes and plays splash video
///   • Sets up all global providers (Theme, Language, Motion, Company, etc.)
///   • Registers all BLoCs used across the app (loaded on first use)
///   • Starts the app with [LoginApp] as root widget
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsBinding.instance.addObserver(AppLock.instance);

  // Last-resort handlers: an uncaught async error must not kill the app, and
  // a widget build failure should show a clean message, not a grey screen.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) => true;
  ErrorWidget.builder = (details) => kReleaseMode
      ? const Material(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Something went wrong. Please go back and try again.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        )
      : ErrorWidget(details.exception);

  // Read the phone model once so Odoo's Devices list names this phone.
  await DeviceUserAgent.init();

  // Initialize locale-specific date/number formatting
  await initializeDateFormatting();

  // Initialize persistent storage service
  final settingsStorageService = SettingsStorageService();
  await settingsStorageService.initialize();

  // Load saved language (fallback to English)
  final languageCode =
      await settingsStorageService.getString('languageCode') ?? 'en';

  // Set up translation provider and preload common strings if cache missing
  final translationService = LanguageProvider();
  await translationService.initializeTranslator(languageCode);
  if (!settingsStorageService.exists('translation_cache_$languageCode')) {
    await translationService.preload(TranslationStrings.preloadKeys);
  }

  // Initialize and start splash screen background video
  final VideoPlayerController videoController = VideoPlayerController.asset(
    'assets/Attendance.mp4',
  );
  await videoController.initialize();
  videoController.setLooping(false);
  videoController.play();

  runApp(
    MultiProvider(
      providers: [
        // Language & localization
        ChangeNotifierProvider.value(value: translationService),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),

        // Theme & appearance
        ChangeNotifierProvider(create: (_) => ThemeProvider()),

        // Company/session data
        ChangeNotifierProvider(
          create: (_) {
            final p = CompanyProvider();
            p.initialize();
            return p;
          },
        ),

        // Splash video controller (accessible app-wide if needed)
        ListenableProvider<VideoPlayerController>.value(value: videoController),
      ],
      child: MultiBlocProvider(
        providers: [
          // Only the dashboard (the landing screen) is created at launch. The
          // rest load when their screen is first opened.
          BlocProvider<AttendanceDashboardBloc>(
            create: (_) => AppBootstrapper.track(
              AttendanceDashboardBloc(AttendanceDashboardService())
                ..add(LoadDashboardData()),
            ),
            lazy: false,
          ),
          BlocProvider<ReportBloc>(
            create: (_) =>
                AppBootstrapper.track(ReportBloc()..add(InitializeReport())),
          ),
          BlocProvider<LeaveHistoryBloc>(
            create: (_) => AppBootstrapper.track(
              LeaveHistoryBloc()..add(InitializeLeaveHistory()),
            ),
          ),
          BlocProvider<PendingLeaveBloc>(
            create: (_) => AppBootstrapper.track(
              PendingLeaveBloc()..add(InitializePendingLeave()),
            ),
          ),
          BlocProvider<RequestAbsenceBloc>(
            create: (_) => AppBootstrapper.track(
              RequestAbsenceBloc()..add(InitializeRequestAbsence()),
            ),
          ),

          // Employee & attendance related BLoCs
          BlocProvider<EmployeeListBloc>(
            create: (_) => AppBootstrapper.track(
              EmployeeListBloc()..add(InitializeEmployeeList()),
            ),
          ),
          BlocProvider<AttendanceListBloc>(
            create: (_) => AppBootstrapper.track(
              AttendanceListBloc(AttendanceListService())
                ..add(const LoadAttendance(page: 0)),
            ),
          ),
          BlocProvider<CalendarBloc>(
            create: (_) => AppBootstrapper.track(
              CalendarBloc()..add(
                LoadCalendarData(
                  month: DateFormat.MMMM().format(DateTime.now()),
                  year: DateTime.now().year,
                ),
              ),
            ),
          ),

          // Form & creation BLoCs
          BlocProvider<EmployeeCreateBloc>(
            create: (_) => AppBootstrapper.track(
              EmployeeCreateBloc()..add(InitializeCreateEmployee()),
            ),
          ),
          BlocProvider<CreateAttendanceBloc>(
            create: (_) => AppBootstrapper.track(
              CreateAttendanceBloc(AttendanceCreateService()),
            ),
          ),
          BlocProvider<EmployeeFormBloc>(
            create: (_) => AppBootstrapper.track(
              EmployeeFormBloc()..add(LoadEmployeeDetails()),
            ),
          ),
          BlocProvider<AttendanceFormBloc>(
            create: (_) => AppBootstrapper.track(AttendanceFormBloc()),
          ),
          BlocProvider<PrivateInfoBloc>(
            create: (_) => AppBootstrapper.track(
              PrivateInfoBloc()..add(LoadPrivateInfoDetails()),
            ),
          ),
          BlocProvider<WorkInfoBloc>(
            create: (_) => AppBootstrapper.track(
              WorkInfoBloc()..add(LoadWorkInfoDetails()),
            ),
          ),
        ],
        child: LoginApp(),
      ),
    ),
  );
}

/// Root widget of the application after providers are set up.
///
/// Handles:
///   • Theme switching (light/dark)
///   • Motion reduction (accessibility)
///   • Navigation key for global routing
///   • Custom page transitions (fade or instant based on reduce motion)
///   • Initial route handling (splash → login)
class LoginApp extends StatefulWidget {
  @override
  _LoginAppState createState() => _LoginAppState();
}

class _LoginAppState extends State<LoginApp> {
  @override
  void initState() {
    super.initState();

    // Load saved locale & track app open for review prompt logic
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LocaleProvider>().loadSavedLocale();
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'Login Page',
      theme: themeProvider.lightTheme,
      darkTheme: themeProvider.darkTheme,
      themeMode: themeProvider.themeMode,
      debugShowCheckedModeBanner: false,

      // Above the navigator, so the app lock covers every screen and dialog.
      builder: (context, child) =>
          AppLockOverlay(lock: AppLock.instance, child: child!),

      // Global keys for navigation & snackbars
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey,

      initialRoute: '/',
      onGenerateRoute: (settings) {
        WidgetBuilder builder;

        switch (settings.name) {
          case '/':
            builder = (context) => SplashScreen();
            break;
          case '/login':
            builder = (context) => LoginScreen();
            break;
          default:
            builder = (context) => SplashScreen();
        }

        return PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionDuration: const Duration(milliseconds: 300),
          reverseTransitionDuration: const Duration(milliseconds: 300),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        );
      },
    );
  }
}
