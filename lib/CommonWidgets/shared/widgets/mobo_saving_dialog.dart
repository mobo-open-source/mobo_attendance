import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

import '../../core/language/translate_widget.dart';
import '../../globals.dart';

/// Mobo "please wait" popup (as in Mobo Events' `loadingDialog`): a centred
/// card with a tinted circle holding the four-rotating-dots animation, a bold
/// title and a grey message.
///
/// Drop it anywhere in a widget tree (e.g. inside a `Stack`) and drive it with
/// [isSaving]: the popup opens when it turns true and closes when it turns
/// false (or when the widget leaves the tree). It renders nothing itself.
class MoboSavingGate extends StatefulWidget {
  final bool isSaving;
  final String title;
  final String message;

  const MoboSavingGate({
    super.key,
    required this.isSaving,
    this.title = 'Updating',
    this.message = 'Please wait',
  });

  @override
  State<MoboSavingGate> createState() => _MoboSavingGateState();
}

class _MoboSavingGateState extends State<MoboSavingGate> {
  Route<void>? _route;
  NavigatorState? _navigator;

  @override
  void initState() {
    super.initState();
    if (widget.isSaving) _scheduleShow();
  }

  @override
  void didUpdateWidget(MoboSavingGate old) {
    super.didUpdateWidget(old);
    if (widget.isSaving && !old.isSaving) {
      _scheduleShow();
    } else if (!widget.isSaving && old.isSaving) {
      _hide();
    }
  }

  void _scheduleShow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.isSaving || _route != null) return;
      final navigator = Navigator.of(context, rootNavigator: true);
      final route = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: _MoboSavingCard(title: widget.title, message: widget.message),
        ),
      );
      _navigator = navigator;
      _route = route;
      navigator.push(route);
    });
  }

  /// Removes only our own route, so it is safe even if the page underneath
  /// navigates in the same frame.
  void _hide() {
    final route = _route;
    final navigator = _navigator;
    _route = null;
    _navigator = null;
    if (route != null && route.isActive) navigator?.removeRoute(route);
  }

  @override
  void dispose() {
    _hide();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _MoboSavingCard extends StatelessWidget {
  final String title;
  final String message;

  const _MoboSavingCard({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primary = AppStyle.primaryColor;

    return Dialog(
      backgroundColor: isDark ? Colors.grey[900] : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              height: 60,
              width: 60,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? primary.withOpacity(0.25)
                    : primary.withAlpha(30),
                shape: BoxShape.circle,
              ),
              child: LoadingAnimationWidget.fourRotatingDots(
                color: isDark ? Colors.white : primary,
                size: 30,
              ),
            ),
            const SizedBox(height: 20),
            tr(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 10),
            tr(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: isDark ? Colors.white70 : Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
