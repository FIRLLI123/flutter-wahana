import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

enum WahanaIconType {
  logo,
  perdana,
  voucher,
  orbit,
  user,
  lock,
  eye,
  eyeOff,
  home,
  chart,
  bell,
  logout,
  cart,
  packageBox,
  pnl,
  history,
  outlet,
}

/// Widget ikon vektor 24x24 yang menggambar path persis 1:1 dari res/drawable/*.xml Android Native.
class WahanaIcon extends StatelessWidget {
  final WahanaIconType type;
  final double size;
  final Color? color;

  const WahanaIcon(
    this.type, {
    super.key,
    this.size = 24.0,
    this.color,
  });

  Color _defaultColor() {
    switch (type) {
      case WahanaIconType.user:
      case WahanaIconType.eye:
      case WahanaIconType.eyeOff:
      case WahanaIconType.home:
      case WahanaIconType.chart:
      case WahanaIconType.bell:
        return WahanaColors.ink;
      default:
        return WahanaColors.maroon;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: WahanaIconPainter(
          type: type,
          color: color ?? _defaultColor(),
        ),
      ),
    );
  }
}

class WahanaIconPainter extends CustomPainter {
  final WahanaIconType type;
  final Color color;

  const WahanaIconPainter({
    required this.type,
    required this.color,
  });

  static void drawOnCanvas(
    Canvas canvas,
    WahanaIconType type,
    Rect bounds,
    Color color,
  ) {
    if (bounds.width <= 0 || bounds.height <= 0) return;
    final double sx = bounds.width / 24.0;
    final double sy = bounds.height / 24.0;
    final double scale = (sx + sy) * 0.5;

    final Paint paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth = 1.8 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.save();
    canvas.translate(bounds.left, bounds.top);
    canvas.scale(sx, sy);

    final Path p = _buildPath(type);
    // Kembalikan skala stroke murni karena canvas sudah di-scale(sx, sy)
    paint.strokeWidth = 1.8;
    canvas.drawPath(p, paint);
    canvas.restore();
  }

  static Path _buildPath(WahanaIconType type) {
    final Path p = Path();
    switch (type) {
      case WahanaIconType.logo:
        // M5,3 H19 V21 L16,19 L14,21 L12,19 L10,21 L8,19 L5,21 Z M9,8 H15 M9,12 H15
        p.moveTo(5, 3);
        p.lineTo(19, 3);
        p.lineTo(19, 21);
        p.lineTo(16, 19);
        p.lineTo(14, 21);
        p.lineTo(12, 19);
        p.lineTo(10, 21);
        p.lineTo(8, 19);
        p.lineTo(5, 21);
        p.close();
        p.moveTo(9, 8);
        p.lineTo(15, 8);
        p.moveTo(9, 12);
        p.lineTo(15, 12);
        break;

      case WahanaIconType.perdana:
        // M6,3 H14 L18,7 V21 H6 Z M9,12 H15 V18 H9 Z
        p.moveTo(6, 3);
        p.lineTo(14, 3);
        p.lineTo(18, 7);
        p.lineTo(18, 21);
        p.lineTo(6, 21);
        p.close();
        p.moveTo(9, 12);
        p.lineTo(15, 12);
        p.lineTo(15, 18);
        p.lineTo(9, 18);
        p.close();
        break;

      case WahanaIconType.voucher:
        // M3,7 H21 V10 C18.5,10 18.5,14 21,14 V17 H3 V14 C5.5,14 5.5,10 3,10 Z M14,9 V15
        p.moveTo(3, 7);
        p.lineTo(21, 7);
        p.lineTo(21, 10);
        p.cubicTo(18.5, 10, 18.5, 14, 21, 14);
        p.lineTo(21, 17);
        p.lineTo(3, 17);
        p.lineTo(3, 14);
        p.cubicTo(5.5, 14, 5.5, 10, 3, 10);
        p.close();
        p.moveTo(14, 9);
        p.lineTo(14, 15);
        break;

      case WahanaIconType.orbit:
        // M5,14 H19 V20 H5 Z M8,14 V6 M16,14 V6 M8,17 h0.1
        p.moveTo(5, 14);
        p.lineTo(19, 14);
        p.lineTo(19, 20);
        p.lineTo(5, 20);
        p.close();
        p.moveTo(8, 14);
        p.lineTo(8, 6);
        p.moveTo(16, 14);
        p.lineTo(16, 6);
        p.moveTo(8, 17);
        p.lineTo(8.1, 17);
        break;

      case WahanaIconType.user:
        // M12,4 a4,4 0 1 1 0,8 a4,4 0 1 1 0,-8 Z M5,20 C5,16.5 8,15 12,15 S19,16.5 19,20
        p.addOval(Rect.fromCircle(center: const Offset(12, 8), radius: 4));
        p.moveTo(5, 20);
        p.cubicTo(5, 16.5, 8, 15, 12, 15);
        p.cubicTo(16, 15, 19, 16.5, 19, 20);
        break;

      case WahanaIconType.lock:
        // M6,11 H18 V20 H6 Z M8,11 V8 C8,2.8 16,2.8 16,8 V11
        p.moveTo(6, 11);
        p.lineTo(18, 11);
        p.lineTo(18, 20);
        p.lineTo(6, 20);
        p.close();
        p.moveTo(8, 11);
        p.lineTo(8, 8);
        p.cubicTo(8, 2.8, 16, 2.8, 16, 8);
        p.lineTo(16, 11);
        break;

      case WahanaIconType.eye:
      case WahanaIconType.eyeOff:
        // M3,12 C6,6.5 18,6.5 21,12 C18,17.5 6,17.5 3,12 Z M12,9.5 c3.3,0 3.3,5 0,5 s-3.3,-5 0,-5 Z
        p.moveTo(3, 12);
        p.cubicTo(6, 6.5, 18, 6.5, 21, 12);
        p.cubicTo(18, 17.5, 6, 17.5, 3, 12);
        p.close();
        p.addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 2.5));
        if (type == WahanaIconType.eyeOff) {
          p.moveTo(4, 4);
          p.lineTo(20, 20);
        }
        break;

      case WahanaIconType.home:
        // M4,11 L12,4 L20,11 M6,10 V20 H18 V10 M10,20 V14 H14 V20
        p.moveTo(4, 11);
        p.lineTo(12, 4);
        p.lineTo(20, 11);
        p.moveTo(6, 10);
        p.lineTo(6, 20);
        p.lineTo(18, 20);
        p.lineTo(18, 10);
        p.moveTo(10, 20);
        p.lineTo(10, 14);
        p.lineTo(14, 14);
        p.lineTo(14, 20);
        break;

      case WahanaIconType.chart:
        // M5,20 V12 M12,20 V5 M19,20 V9
        p.moveTo(5, 20);
        p.lineTo(5, 12);
        p.moveTo(12, 20);
        p.lineTo(12, 5);
        p.moveTo(19, 20);
        p.lineTo(19, 9);
        break;

      case WahanaIconType.bell:
        // M6,17 V11 C6,7 8.5,5 12,5 S18,7 18,11 V17 Z M4,17 H20 M10,20 H14
        p.moveTo(6, 17);
        p.lineTo(6, 11);
        p.cubicTo(6, 7, 8.5, 5, 12, 5);
        p.cubicTo(15.5, 5, 18, 7, 18, 11);
        p.lineTo(18, 17);
        p.close();
        p.moveTo(4, 17);
        p.lineTo(20, 17);
        p.moveTo(10, 20);
        p.lineTo(14, 20);
        break;

      case WahanaIconType.logout:
        // M10,5 H5 V19 H10 M10,12 H20 M16,8 L20,12 L16,16
        p.moveTo(10, 5);
        p.lineTo(5, 5);
        p.lineTo(5, 19);
        p.lineTo(10, 19);
        p.moveTo(10, 12);
        p.lineTo(20, 12);
        p.moveTo(16, 8);
        p.lineTo(20, 12);
        p.lineTo(16, 16);
        break;

      case WahanaIconType.cart:
        // M3,4 H5 L7.5,15 H18 L20.5,7 H6 M9,19 h0.1 M17,19 h0.1
        p.moveTo(3, 4);
        p.lineTo(5, 4);
        p.lineTo(7.5, 15);
        p.lineTo(18, 15);
        p.lineTo(20.5, 7);
        p.lineTo(6, 7);
        p.moveTo(9, 19);
        p.lineTo(9.1, 19);
        p.moveTo(17, 19);
        p.lineTo(17.1, 19);
        break;

      case WahanaIconType.packageBox:
        // M4,8 L12,4 L20,8 V16 L12,20 L4,16 Z M4,8 L12,12 L20,8 M12,12 V20
        p.moveTo(4, 8);
        p.lineTo(12, 4);
        p.lineTo(20, 8);
        p.lineTo(20, 16);
        p.lineTo(12, 20);
        p.lineTo(4, 16);
        p.close();
        p.moveTo(4, 8);
        p.lineTo(12, 12);
        p.lineTo(20, 8);
        p.moveTo(12, 12);
        p.lineTo(12, 20);
        break;

      case WahanaIconType.pnl:
        // M4,5 V19 H20 M7,14 L11,10 L14,13 L19,7 M16,7 H19 V10
        p.moveTo(4, 5);
        p.lineTo(4, 19);
        p.lineTo(20, 19);
        p.moveTo(7, 14);
        p.lineTo(11, 10);
        p.lineTo(14, 13);
        p.lineTo(19, 7);
        p.moveTo(16, 7);
        p.lineTo(19, 7);
        p.lineTo(19, 10);
        break;

      case WahanaIconType.history:
        // M5,8 C6.5,5.5 9,4 12,4 C16.4,4 20,7.6 20,12 S16.4,20 12,20 C8,20 4.8,17 4.1,13.5 M5,4 V8 H9 M12,8 V12 L15,14
        p.moveTo(5, 8);
        p.cubicTo(6.5, 5.5, 9, 4, 12, 4);
        p.cubicTo(16.4, 4, 20, 7.6, 20, 12);
        p.cubicTo(20, 16.4, 16.4, 20, 12, 20);
        p.cubicTo(8, 20, 4.8, 17, 4.1, 13.5);
        p.moveTo(5, 4);
        p.lineTo(5, 8);
        p.lineTo(9, 8);
        p.moveTo(12, 8);
        p.lineTo(12, 12);
        p.lineTo(15, 14);
        break;

      case WahanaIconType.outlet:
        // M4,9 L5.5,4 H18.5 L20,9 M4,9 C4,10.6 5.3,12 7,12 C8.7,12 10,10.6 10,9 C10,10.6 11.3,12 13,12 C14.7,12 16,10.6 16,9 C16,10.6 17.3,12 19,12 C19.4,12 19.7,11.9 20,11.7 M5,12 V20 H19 V12 M10,20 V15 H14 V20
        p.moveTo(4, 9);
        p.lineTo(5.5, 4);
        p.lineTo(18.5, 4);
        p.lineTo(20, 9);
        p.moveTo(4, 9);
        p.cubicTo(4, 10.6, 5.3, 12, 7, 12);
        p.cubicTo(8.7, 12, 10, 10.6, 10, 9);
        p.cubicTo(10, 10.6, 11.3, 12, 13, 12);
        p.cubicTo(14.7, 12, 16, 10.6, 16, 9);
        p.cubicTo(16, 10.6, 17.3, 12, 19, 12);
        p.cubicTo(19.4, 12, 19.7, 11.9, 20, 11.7);
        p.moveTo(5, 12);
        p.lineTo(5, 20);
        p.lineTo(19, 20);
        p.lineTo(19, 12);
        p.moveTo(10, 20);
        p.lineTo(10, 15);
        p.lineTo(14, 15);
        p.lineTo(14, 20);
        break;
    }
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    drawOnCanvas(canvas, type, Offset.zero & size, color);
  }

  @override
  bool shouldRepaint(covariant WahanaIconPainter oldDelegate) {
    return oldDelegate.type != type || oldDelegate.color != color;
  }
}
