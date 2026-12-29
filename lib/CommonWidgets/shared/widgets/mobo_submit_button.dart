import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

import '../../core/language/translate_widget.dart';
import '../../globals.dart';

/// The save button of a create/edit form, ported from Mobo Rental's
/// `MoboSubmitButton` (the "Create Rental" / "Creating Rental Order" button).
///
/// Full-width, 48px, brand colour, optional leading icon. It goes grey while
/// the form isn't ready ([onPressed] null). While a save runs it stays brand
/// coloured, blocks further taps, and swaps the icon/label for a white wave of
/// dots plus a bold progress message ([loadingLabel]).
class MoboSubmitButton extends StatelessWidget {
  const MoboSubmitButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.loadingLabel,
  });

  final String label;

  /// Null greys the button out and disables it.
  final VoidCallback? onPressed;

  final IconData? icon;

  /// Blocks the tap and shows [loadingLabel] with animated dots.
  final bool isLoading;

  /// What the button says while saving. Defaults to [label].
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onPressed != null && !isLoading;
    final idle = isDark ? Colors.grey[700]! : Colors.grey[400]!;

    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppStyle.primaryColor,
          foregroundColor: Colors.white,
          // Grey when the form is not ready, but not while saving, when the
          // button is blocked yet still the thing doing the work.
          disabledBackgroundColor: isLoading ? AppStyle.primaryColor : idle,
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              LoadingAnimationWidget.staggeredDotsWave(
                color: Colors.white,
                size: 20,
              )
            else if (icon != null)
              Icon(icon, color: Colors.white, size: 20),
            SizedBox(width: isLoading ? 10 : (icon != null ? 8 : 0)),
            Flexible(
              child: tr(
                isLoading ? (loadingLabel ?? label) : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: isLoading ? FontWeight.bold : FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
