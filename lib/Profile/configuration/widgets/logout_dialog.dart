import 'dart:async';
import '../../../CommonWidgets/core/network/odoo_server_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../CommonWidgets/core/company/services/connectivity_service.dart';
import '../../../CommonWidgets/core/company/session/company_session_manager.dart';
import '../../../CommonWidgets/core/language/translate_widget.dart';
import '../../../CommonWidgets/core/security/secure_storage_service.dart';
import '../../../CommonWidgets/globals.dart';
import '../../../CommonWidgets/shared/widgets/snackbar.dart';
import '../../../LoginPages/credetials/services/storage_service.dart';
import '../services/app_shutdown_manager.dart';

/// Confirmation dialog shown when user taps "Logout".
///
/// Features:
/// - Clean dark/light theme support
/// - Non-dismissible loading overlay during logout process
/// - Preserves essential preferences (language, URL history, get-started flag, biometrics)
/// - Clears session, accounts, secure storage, cached data, and all major BLoCs
/// - Navigates back to login screen and shows success snackbar
class LogoutDialog extends StatefulWidget {
  final StorageService storageService;

  const LogoutDialog({required this.storageService});

  @override
  _LogoutDialogState createState() => _LogoutDialogState();
}

class _LogoutDialogState extends State<LogoutDialog> {
  bool isLogoutLoading = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isLogoutLoading) {
      return PopScope(canPop: false, child: _buildLoadingDialog(isDark));
    }
    // Laid out exactly like Mobo Events' CommonDialog.confirm: radius-20
    // dialog, 20px padding, 18/w700 title, 14px message, then a 48px-high
    // outlined Cancel and filled action, 12px apart.
    final primary = AppStyle.primaryColor;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tr(
              'Confirm Logout',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            tr(
              'Are you sure you want to log out? Your session will be ended.',
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      backgroundColor: Colors.transparent,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      side: BorderSide(color: primary, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: tr(
                      'Cancel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      await _performLogout(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: tr(
                      'Log Out',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Loading content shown in place of the confirmation while logging out.
  Widget _buildLoadingDialog(bool isDark) {
    // Mobo Rental's loading popup (MoboLoadingDialogBox): 16 radius, 25
    // padding, 230 wide, a 60px brand-tinted circle (12 padding) holding a
    // 30px four-dots animation, a bold 14px title and a 14px grey line.
    final primary = AppStyle.primaryColor;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: isDark ? Colors.grey[900] : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: SizedBox(
          width: 230,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                height: 60,
                width: 60,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: isDark ? 0.25 : 0.12),
                  shape: BoxShape.circle,
                ),
                child: LoadingAnimationWidget.fourRotatingDots(
                  color: primary,
                  size: 30,
                ),
              ),
              const SizedBox(height: 20),
              tr(
                "Logging out...",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              const SizedBox(height: 10),
              tr(
                "Please wait while we process your request.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white70 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Performs the full logout sequence:
  /// 1. Shows non-dismissible loading dialog
  /// 2. Clears connectivity server URL
  /// 3. Preserves essential prefs (language, URL history, get-started, biometrics)
  /// 4. Clears all other shared preferences
  /// 5. Clears secure storage accounts
  /// 6. Clears session cache
  /// 7. Deletes all saved passwords
  /// 8. Closes all major BLoCs via AppShutdownManager
  /// 9. Navigates to login screen and removes previous routes
  /// 10. Shows success snackbar
  Future<void> _performLogout(BuildContext context) async {
    setState(() => isLogoutLoading = true);

    // The loading UI replaces this dialog's content (see build) instead of
    // stacking a second dialog on top, which left a gray edge showing.

    // Remember which sessions to end on the server: the current one under
    // the id it has now (Odoo re-issues the id of an active session, so the
    // id it signed in with may already be dead) and every saved account this
    // logout removes. Collected before the phone is cleared.
    final endingSessions = <(String, String)>[];
    {
      final p = await SharedPreferences.getInstance();
      final currentUrl = p.getString('url') ?? '';
      final currentId =
          CompanySessionManager.liveSessionId ??
          await SessionSecureStorage.getSessionId();
      if (currentUrl.isNotEmpty && (currentId ?? '').isNotEmpty) {
        endingSessions.add((currentUrl, currentId!));
      }
      for (final account in await widget.storageService.getAccounts()) {
        final id = (account['sessionId'] ?? '').toString();
        final accountUrl = (account['url'] ?? '').toString();
        if (id.isNotEmpty && accountUrl.isNotEmpty) {
          endingSessions.add((accountUrl, id));
        }
      }
    }

    // Start ending them on the server right away. This runs during the
    // loading delay below, so it adds no waiting for the user.
    final serverLogout = Future.wait(
      endingSessions.map(
        (s) => CompanySessionManager.destroyServerSession(s.$1, s.$2),
      ),
    );

    // Artificial delay to ensure user sees loading (UX polish)
    await Future.delayed(const Duration(seconds: 2));

    // Give the server a few more seconds to confirm, but never hold the user.
    var serverConfirmed = true;
    try {
      final results = await serverLogout.timeout(const Duration(seconds: 5));
      serverConfirmed = results.every((ended) => ended);
    } catch (_) {
      serverConfirmed = false;
    }

    // ── Clear runtime state ──────────────────────────────────────────────────
    ConnectivityService.instance.setCurrentServerUrl(null);

    // ── Preserve essential user preferences ──────────────────────────────────
    final prefs = await SharedPreferences.getInstance();
    List<String> urlHistory = prefs.getStringList('urlHistory') ?? [];
    bool isGetStarted = prefs.getBool('hasSeenGetStarted') ?? false;
    bool _biometricEnabled = prefs.getBool('biometricEnabled') ?? false;
    final languageCode = prefs.getString('languageCode') ?? 'en';

    // Clear everything else
    await OdooServerDatabase.clearPreferencesKeepingDatabases(prefs);

    // Restore preserved values
    await prefs.setString('languageCode', languageCode);
    await prefs.setStringList('urlHistory', urlHistory);
    await prefs.setBool('hasSeenGetStarted', isGetStarted);
    await prefs.setBool('biometricEnabled', _biometricEnabled);

    // ── Clear secure storage and accounts ────────────────────────────────────
    await widget.storageService.clearAccounts();
    await CompanySessionManager.clearSessionCache();
    await SecureStorageService().deleteAllPasswords();

    // Purge any lingering 2FA "trust this device" cookie so the next login
    // is not able to silently bypass the TOTP step.
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}

    // ── Shut down all major BLoCs ────────────────────────────────────────────
    AppShutdownManager.resetAllBlocs();

    // ── Navigate to login and clean stack ────────────────────────────────────
    if (context.mounted) {
      Navigator.pop(context);
      Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
      if (serverConfirmed) {
        CustomSnackbar.showSuccess(context, 'Logged out successfully');
      } else {
        CustomSnackbar.showWarning(
          context,
          'Logged out on this phone, but the server did not confirm ending '
          'the session. You can log this device out in Odoo under '
          'Preferences > Security > Devices.',
        );
      }
    }

    // isLogoutLoading is deliberately left true: the dialog route is already
    // popping, and resetting it here would rebuild the exiting dialog back
    // into the "Confirm Logout" card for a frame (the flicker).
  }
}
