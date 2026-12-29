import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The biometric app lock, used on cold start and on return from the
/// background.
///
/// Register [instance] as a binding observer before `runApp`, so that it sees
/// the back button before the navigator does.
class AppLock extends ChangeNotifier with WidgetsBindingObserver {
  AppLock({Future<bool> Function()? authenticate, DateTime Function()? now})
    : _authenticate = authenticate ?? _deviceAuthentication,
      _now = now ?? DateTime.now;

  static final AppLock instance = AppLock();

  /// Shorter trips don't lock, so taking a selfie or picking a file doesn't
  /// end in a biometric prompt.
  static const gracePeriod = Duration(seconds: 30);

  final Future<bool> Function() _authenticate;
  final DateTime Function() _now;

  DateTime? _pausedAt;
  Completer<void>? _unlocked;
  bool _covered = false;
  bool _authenticating = false;
  bool _failed = false;

  /// True until the user authenticates.
  bool get isLocked => _unlocked != null;

  /// True when app content must not be shown.
  bool get isHidden => isLocked || _covered;

  bool get isAuthenticating => _authenticating;

  /// True when the last prompt was cancelled or rejected.
  bool get hasFailed => _failed;

  /// Locks the app and prompts. Completes once the user has authenticated,
  /// however many attempts that takes.
  Future<void> requireUnlock() {
    final pending = _unlocked;
    if (pending != null) return pending.future;
    final completer = _unlocked = Completer<void>();
    unlock();
    return completer.future;
  }

  /// Shows the authentication prompt. Also the retry action.
  Future<void> unlock() async {
    if (!isLocked || _authenticating) return;
    _authenticating = true;
    _failed = false;
    notifyListeners();

    bool success = false;
    try {
      success = await _authenticate();
    } catch (_) {}

    _authenticating = false;
    if (success) {
      final completer = _unlocked;
      _unlocked = null;
      _covered = false;
      completer?.complete();
    } else {
      _failed = true;
    }
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The system prompt itself can pause the app; that is not "leaving".
    if (_authenticating) return;
    if (state == AppLifecycleState.paused) {
      _onPaused();
    } else if (state == AppLifecycleState.resumed) {
      _onResumed();
    }
  }

  Future<void> _onPaused() async {
    _pausedAt = _now();
    if (isLocked) return;
    final prefs = await SharedPreferences.getInstance();
    final enabled =
        (prefs.getBool('biometricEnabled') ?? false) &&
        (prefs.getBool('isLoggedIn') ?? false);
    // Cover now so content isn't visible for a moment on return.
    if (enabled && _pausedAt != null) {
      _covered = true;
      notifyListeners();
    }
  }

  void _onResumed() {
    final since = _pausedAt;
    _pausedAt = null;
    if (since == null) return;
    if (isLocked) {
      unlock();
    } else if (_covered) {
      if (_now().difference(since) >= gracePeriod) {
        requireUnlock();
      } else {
        _covered = false;
        notifyListeners();
      }
    }
  }

  /// Swallows the back button while hidden.
  @override
  Future<bool> didPopRoute() async => isHidden;

  static Future<bool> _deviceAuthentication() async {
    final auth = LocalAuthentication();
    final supported =
        await auth.canCheckBiometrics || await auth.isDeviceSupported();
    if (!supported) {
      // The screen lock was removed from the phone, so the app lock could
      // never succeed. Turn it off instead of leaving the user stuck.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('biometricEnabled', false);
      return true;
    }
    return auth.authenticate(
      localizedReason: 'Authenticate to access the app',
      options: const AuthenticationOptions(
        // Same as when enabling the lock: the device PIN is accepted too.
        biometricOnly: false,
        stickyAuth: true,
      ),
    );
  }
}
