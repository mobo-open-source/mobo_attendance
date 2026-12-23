import 'package:flutter/material.dart';

/// Global navigator key used for navigation without BuildContext.
/// Enables routing actions like push or pop from services or managers.
/// Useful for app-wide navigation handling.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// The navigator key that is actually attached to the app's `MaterialApp`
/// (see `main.dart`). Use it to navigate from code that has no BuildContext,
/// such as the forced sign-out after Odoo ends a session.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Global scaffold messenger key used to show SnackBars globally.
/// Allows showing messages without direct access to BuildContext.
/// Useful for global error or success notifications.
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
