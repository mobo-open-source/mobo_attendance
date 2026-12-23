import 'package:flutter/material.dart';

/// A grey rule that always lands on whole device pixels.
///
/// A plain [Divider] inside a centred dialog sits on a fractional pixel, so
/// its 1px line is anti-aliased over two rows and looks fainter than the
/// rule under a card heading. This paints the same line, snapped to the pixel
/// grid, so it renders crisp and in exactly the same colour.
class PixelSnappedDivider extends StatelessWidget {
  final Color color;
  const PixelSnappedDivider({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _SnapPainter(color, dpr)),
    );
  }
}

class _SnapPainter extends CustomPainter {
  final Color color;
  final double dpr;
  _SnapPainter(this.color, this.dpr);

  @override
  void paint(Canvas canvas, Size size) {
    final m = canvas.getTransform();
    final sy = m[5]; // y scale (device px per logical px)
    final ty = m[13]; // y translation in device px
    final scale = sy == 0 ? dpr : sy;
    final snappedTop = ty.roundToDouble();
    final top = (snappedTop - ty) / scale;
    final thickness = (scale.roundToDouble().clamp(1, 4)) / scale;
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.width, thickness),
      Paint()
        ..color = color
        ..isAntiAlias = false,
    );
  }

  @override
  bool shouldRepaint(_SnapPainter old) => old.color != color || old.dpr != dpr;
}
