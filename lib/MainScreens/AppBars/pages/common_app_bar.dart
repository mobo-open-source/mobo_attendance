import '../../../CommonWidgets/shared/widgets/app_update_alert.dart';
import '../../../CommonWidgets/shared/widgets/mobo_calendar_icon.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import 'package:flutter_snake_navigationbar/flutter_snake_navigationbar.dart';
import 'package:flutter_svg/svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_attendance/MainScreens/AppBars/infrastructure/profile_refresh_bus.dart';
import 'package:provider/provider.dart';
import '../../../CommonWidgets/core/company/infrastructure/company_refresh_bus.dart';
import '../../../CommonWidgets/core/company/providers/company_provider.dart';
import '../../../CommonWidgets/core/company/session/company_session_manager.dart';
import '../../../CommonWidgets/core/company/widgets/company_selector_widget.dart';
import '../../../CommonWidgets/core/language/translate_widget.dart';
import '../../../CommonWidgets/core/providers/language_provider.dart';
import '../../../CommonWidgets/globals.dart';
import '../../../CommonWidgets/shared/widgets/snackbar.dart';
import '../../../LoginPages/credetials/services/storage_service.dart';
import '../../../LoginPages/login/models/session_model.dart';
import '../../../Profile/configuration/pages/configuration.dart';
import '../../../Profile/profile/models/profile.dart';
import '../../../Profile/profile/services/profile_service.dart';
import '../../../Rating/review_service.dart';
import '../../Attendance/AttendanceList/pages/attendance_list_page.dart';
import '../../Calendar/pages/calendar_page.dart';
import '../../Dashboard/AttendanceDashboard/bloc/attendance_dashboard_bloc.dart';
import '../../Dashboard/AttendanceDashboard/pages/attendance_dashboard_page.dart';
import '../../Employees/EmployeeList/pages/employee_list_page.dart';
import '../services/app_bootstrapper.dart';

/// A common app scaffold with a top AppBar and bottom navigation bar.
///
/// Features:
/// - Bottom navigation between Dashboard, Employees, Attendances, and Calendar pages.
/// - Shows user profile picture and name, supports editing via Configuration page.
/// - Allows switching companies with live refresh.
/// - Listens for profile and company updates to refresh UI.
/// - Supports translations and reduced motion for transitions.
class CommonAppBar extends StatefulWidget {
  final int initialIndex;

  const CommonAppBar({super.key, this.initialIndex = 0});

  @override
  State<CommonAppBar> createState() => _CommonAppBarState();
}

class _CommonAppBarState extends State<CommonAppBar>
    with WidgetsBindingObserver {
  DateTime? _backgroundedAt;

  int _currentIndex = 0;
  Uint8List? profileImageBytes;
  String? mail;
  String? userName;
  List<dynamic> loggedInUsers = [];
  late StorageService storageService;
  List<Profile> profiles = [];
  String profileImageUrl = '';
  late final StreamSubscription _profileSub;
  late final StreamSubscription _companySub;

  final List<Map<String, dynamic>> pages = [
    {'title': 'Dashboard', 'widget': AttendanceDashboardPage()},
    {'title': 'Employees', 'widget': EmployeeListPage()},
    {'title': 'Attendances', 'widget': AttendanceListPage()},
    {'title': 'Calendar', 'widget': CalendarPage()},
  ];

  /// Initializes state, loads profile, company data,
  /// and listens to profile & company refresh events.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    storageService = StorageService();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await loadProfile();
      if (!mounted) return;

      await context.read<CompanyProvider>().initialize();

      if (!mounted) return;
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) {
          ReviewService().checkAndShowRating(context);
        }
      });
    });

    _profileSub = ProfileRefreshBus.onProfileRefresh.listen((_) {
      if (!mounted) return;
      loadProfile();
    });

    _companySub = CompanyRefreshBus.stream.listen((_) async {
      if (!mounted) return;
      await context.read<CompanyProvider>().initialize();
      if (!mounted) return;
      AppBootstrapper.reloadAppBlocs(context);
    });

    _currentIndex = widget.initialIndex;
  }

  /// Stops the 1-second worked-hours timer while the app is in the
  /// background, and reloads the dashboard when it returns after a while so
  /// the check-in state and today's data are not stale.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final bloc = context.read<AttendanceDashboardBloc>();
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
      bloc.pauseTimer();
    } else if (state == AppLifecycleState.resumed) {
      // The session may have been ended in Odoo while the app was away
      // (Preferences > Security > Devices > Log out): land on login now
      // rather than at the next refresh.
      unawaited(CompanySessionManager.verifySession());
      final since = _backgroundedAt;
      _backgroundedAt = null;
      if (since != null &&
          DateTime.now().difference(since) > const Duration(minutes: 1)) {
        bloc.add(RefreshDashboard());
      } else if (since != null) {
        bloc.resumeTimer();
      }
    }
  }

  /// Cancels subscriptions to profile and company updates when disposing.
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _profileSub.cancel();
    _companySub.cancel();
    super.dispose();
  }

  /// Returns a cached translation for a given key, or the key itself if not found.
  String catchTranslate(BuildContext context, String key) {
    final service = Provider.of<LanguageProvider>(context, listen: false);
    return service.getCached(key) ?? key;
  }

  /// Loads user profile, updates profile image, name, email,
  /// and stores account info locally.
  Future<void> loadProfile() async {
    try {
      final profileService = ProfileService();
      profiles = await profileService.loadProfile();
    } catch (e) {
      profiles = [];
      if (mounted && e.toString().contains('AccessError')) {
        CustomSnackbar.showWarning(
          context,
          'Your account does not have employee access permissions yet. Please contact your administrator to assign the required user role.',
        );
      }
    }

    final storedAccounts = await storageService.getAccounts();
    if (!mounted) return;
    setState(() {
      loggedInUsers = storedAccounts;
    });

    if (profiles.isNotEmpty) {
      final profile = profiles.first;
      final base64Image = profile.image;

      mail = profile.mail;
      userName = profile.name;

      final currentAccounts = await storageService.getAccounts();

      // user ids repeat across servers/databases, so match the active
      // account on url + database + userId, not userId alone.
      final prefs = await SharedPreferences.getInstance();
      final activeUrl = prefs.getString('url') ?? '';
      final activeDb = prefs.getString('database') ?? '';

      final existing = currentAccounts.firstWhere(
        (a) =>
            a['userId'] == profile.id &&
            a['url'] == activeUrl &&
            a['database'] == activeDb,
        orElse: () => {},
      );

      // Only update an account that is already stored; saving a bare
      // {image} map would create a nameless, login-less entry.
      if (existing.isNotEmpty) {
        await storageService.saveAccount({...existing, 'image': base64Image});
      }

      if (base64Image.isNotEmpty) {
        Uint8List imageBytes = base64Decode(base64Image);
        if (!mounted) return;
        setState(() {
          profileImageBytes = imageBytes;
        });
      }
    }
  }

  /// Checks if a given Base64 string contains SVG content.
  bool isSvgBase64(String data) {
    try {
      final decoded = utf8.decode(base64Decode(data), allowMalformed: true);
      return decoded.contains('<svg');
    } catch (_) {
      return false;
    }
  }

  /// Checks if a given byte array contains SVG content.
  bool isSvgBytes(Uint8List bytes) {
    final str = utf8.decode(bytes, allowMalformed: true);
    return str.contains('<svg');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final translationService = Provider.of<LanguageProvider>(
      context,
      listen: false,
    );

    return WillPopScope(
      onWillPop: () async {
        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
          return false;
        }
        SystemNavigator.pop();
        return true;
      },
      child: AppUpdateAlert(
        child: Scaffold(
          backgroundColor: isDark ? AppStyle.darkScaffold : Colors.grey[50],
          appBar: AppBar(
            title: tr(
              pages[_currentIndex]['title'],
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            backgroundColor: isDark ? AppStyle.darkScaffold : Colors.grey[50],
            // Keep the bar a flat colour while content scrolls under it.
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            actions: [
              CompanySelectorWidget(
                onCompanyChanged: () async {
                  if (!mounted) return;
                  final provider = context.read<CompanyProvider>();
                  final companyName =
                      provider.selectedCompany?['name']?.toString() ??
                      'company';
                  await loadProfile();
                  CompanyRefreshBus.notify();

                  CustomSnackbar.showSuccess(
                    context,
                    'Switched to $companyName',
                  );
                },
              ),
              SizedBox(width: 10),
              GestureDetector(
                onTap: () async {
                  await Navigator.push(
                    context,
                    PageRouteBuilder(
                      pageBuilder: (_, __, ___) => Configuration(
                        refreshProfile: loadProfile,
                        profileImageBytes: profileImageBytes,
                        userName: (userName?.isNotEmpty ?? false)
                            ? userName!
                            : catchTranslate(context, "Unknown"),
                        mail: (mail?.isNotEmpty ?? false)
                            ? mail!
                            : catchTranslate(context, "Unknown"),
                      ),
                      transitionDuration: const Duration(milliseconds: 300),
                      reverseTransitionDuration: const Duration(
                        milliseconds: 300,
                      ),
                      transitionsBuilder:
                          (context, animation, secondaryAnimation, child) {
                            return FadeTransition(
                              opacity: animation,
                              child: child,
                            );
                          },
                    ),
                  );
                },
                child: CircleAvatar(
                  radius: 15,
                  backgroundColor: AppStyle.primaryColor,
                  child: profileImageBytes != null
                      ? isSvgBytes(profileImageBytes!)
                            ? ClipOval(
                                child: SvgPicture.memory(
                                  profileImageBytes!,
                                  width: 30,
                                  height: 30,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : ClipOval(
                                child: Image.memory(
                                  profileImageBytes!,
                                  width: 30,
                                  height: 30,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Icon(
                                    HugeIcons.strokeRoundedUser,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                      : Icon(
                          HugeIcons.strokeRoundedUser,
                          color: Colors.white,
                          size: 18,
                        ),
                ),
              ),
              const SizedBox(width: 12),
            ],
          ),
          body: pages[_currentIndex]['widget'],
          bottomNavigationBar: SnakeNavigationBar.color(
            behaviour: SnakeBarBehaviour.pinned,
            snakeShape: SnakeShape.indicator,
            padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
            backgroundColor: isDark ? Colors.grey[900] : Colors.white,
            selectedItemColor: AppStyle.primaryColor,
            unselectedItemColor: isDark ? Colors.grey[400] : Colors.black,
            showSelectedLabels: true,
            showUnselectedLabels: true,
            currentIndex: _currentIndex,
            onTap: (index) {
              setState(() {
                _currentIndex = index;
              });
            },

            items: [
              BottomNavigationBarItem(
                icon: Icon(HugeIcons.strokeRoundedDashboardSquare02),
                label: translationService.getCached("Dashboard") ?? "Dashboard",
              ),
              BottomNavigationBarItem(
                icon: Icon(HugeIcons.strokeRoundedUserMultiple),
                label: translationService.getCached("Employees") ?? "Employees",
              ),
              BottomNavigationBarItem(
                icon: Icon(HugeIcons.strokeRoundedTask01),
                label:
                    translationService.getCached("Attendances") ??
                    "Attendances",
              ),
              BottomNavigationBarItem(
                icon: MoboCalendarIcon(),
                label: translationService.getCached("Calendar") ?? "Calendar",
              ),
            ],
            snakeViewColor: AppStyle.primaryColor,
            unselectedLabelStyle: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[400]! : Colors.grey[600]!,
            ),
            selectedLabelStyle: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppStyle.primaryColor,
            ),
            shadowColor: isDark ? Colors.black26 : Colors.grey[200]!,
            elevation: 8,
            height: 70,
          ),
        ),
      ),
    );
  }

  /// Switches the current session to another account and reloads the app.
  Future<void> switchAccount(Map<String, dynamic> user) async {
    final storageService = StorageService();

    await storageService.saveSession(
      SessionModel(
        sessionId: user['sessionId'],
        userName: user['userName'],
        userLogin: user['userLogin'],
        userId: user['userId'],
        serverVersion: user['serverVersion'],
        userLang: user['userLang'],
        partnerId: user['partnerId'],
        userTimezone: user['userTimezone'],
        companyId: user['companyId'],
        companyName: user['companyName'],
        isSystem: user['isSystem'] ?? false,
      ),
    );

    await storageService.saveLoginState(
      isLoggedIn: true,
      database: user['database'],
      url: user['url'],
    );

    // The session manager caches the session/client in memory and won't
    // re-read the storage we just updated, so the old account's session
    // would otherwise silently keep being used until an app restart.
    await CompanySessionManager.clearSessionCache();
    await CompanySessionManager.forceRefreshFromPrefs();

    if (context.mounted) {
      AppBootstrapper.reloadAppBlocs(context);
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const CommonAppBar(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
        (route) => false,
      );
    }
  }
}
