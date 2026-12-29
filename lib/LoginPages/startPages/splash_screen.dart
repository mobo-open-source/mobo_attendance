import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

import '../../CommonWidgets/core/security/app_lock.dart';
import '../../Rating/review_service.dart';
import '../credetials/controllers/auth_controller.dart';
import '../credetials/services/auth_service.dart';
import '../credetials/services/storage_service.dart';

/// A splash screen that shows a video or logo while checking authentication.
///
/// Waits for the app lock if enabled, and navigates
/// the user to the appropriate screen based on login status.
class SplashScreen extends StatefulWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late AuthController _authController;
  @override
  void initState() {
    super.initState();

    _authController = AuthController(
      authService: AuthService(),
      storageService: StorageService(),
    );

    _startAuthCheck();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(seconds: 2), () {
        ReviewService().trackAppOpen();
      });
    });
  }

  /// Starts the authentication check after a delay.
  ///
  /// Waits for the app lock if it is enabled, verifies login status using
  /// AuthController, and navigates accordingly.
  Future<void> _startAuthCheck() async {
    final prefs = await SharedPreferences.getInstance();
    final lockEnabled = prefs.getBool('biometricEnabled') ?? false;
    await Future.delayed(const Duration(seconds: 3));
    final authModel = await _authController.checkLoginStatus();
    // Completes only after a successful unlock; the lock screen offers retry.
    if (lockEnabled) await AppLock.instance.requireUnlock();
    if (!mounted) return;
    await _authController.handleAuthentication(context, authModel);
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// Builds the splash screen UI.
  ///
  /// Shows a video if initialized, otherwise shows a circular logo.
  @override
  Widget build(BuildContext context) {
    final videoController = Provider.of<VideoPlayerController>(context);

    return Scaffold(
      body: videoController.value.isInitialized
          ? SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: videoController.value.size.width,
                  height: videoController.value.size.height,
                  child: VideoPlayer(videoController),
                ),
              ),
            )
          : Center(
              child: ClipOval(
                child: Image.asset(
                  'assets/icon.png',
                  width: 200,
                  height: 200,
                  fit: BoxFit.cover,
                ),
              ),
            ),
    );
  }
}
