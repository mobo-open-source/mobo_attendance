import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../globals.dart';

/// Mobo Rental's outlined button (`MoboButton.outlined`): 50 tall, 12px
/// radius, a 1.5px brand outline, brand label in Manrope 15 / w600, 20px
/// horizontal padding. Used for "Clear All Filters" and other secondary
/// actions.
abstract final class MoboOutlinedStyle {
  static final ButtonStyle button = OutlinedButton.styleFrom(
    foregroundColor: AppStyle.primaryColor,
    backgroundColor: Colors.transparent,
    minimumSize: const Size(0, 50),
    padding: const EdgeInsets.symmetric(horizontal: 20),
    side: BorderSide(color: AppStyle.primaryColor, width: 1.5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  static final TextStyle label = GoogleFonts.manrope(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppStyle.primaryColor,
  );
}
