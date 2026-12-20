import 'package:flutter/material.dart';
import '../core/app_colors.dart';

class StripedProgressBar extends StatelessWidget {
  const StripedProgressBar({super.key, required this.value, this.height = 10, this.color = AppColors.primary});
  final double value;
  final double height;
  final Color color;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(height: height, child: CustomPaint(painter: _StripePainter(value: value.clamp(0, 1).toDouble(), color: color), size: Size.infinite)),
      );
}

class _StripePainter extends CustomPainter {
  _StripePainter({required this.value, required this.color});
  final double value;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color.withValues(alpha: 0.12));
    final width = size.width * value;
    canvas.drawRect(Rect.fromLTWH(0, 0, width, size.height), Paint()..color = color);
    final stripes = Paint()..color = Colors.white.withValues(alpha: 0.25)..strokeWidth = 2;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, width, size.height));
    for (double x = -size.height; x < width + size.height; x += 9) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripes);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _StripePainter oldDelegate) => value != oldDelegate.value || color != oldDelegate.color;
}
