import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

class LoginBackgroundController extends ChangeNotifier {
  double _energy = 0.0;

  double get energy => _energy;

  void pulse() {
    _energy = 1.0;
    notifyListeners();
  }

  void decay(double dt) {
    if (_energy > 0.0) {
      _energy = math.max(0.0, _energy - dt * 0.45);
    }
  }
}

/// Port 1:1 dari LoginBackgroundView.java:
/// 9 garis kontur tipis bergelombang mengalir di atas gradien Light Neumorphism + wash merah kanan atas.
class LoginBackgroundView extends StatefulWidget {
  final LoginBackgroundController controller;

  const LoginBackgroundView({
    super.key,
    required this.controller,
  });

  @override
  State<LoginBackgroundView> createState() => _LoginBackgroundViewState();
}

class _LoginBackgroundViewState extends State<LoginBackgroundView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration? _lastElapsed;
  double _timeSeconds = 0.0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onPulse);
    _ticker = createTicker(_onTick)..start();
  }

  void _onPulse() {
    if (mounted) setState(() {});
  }

  void _onTick(Duration elapsed) {
    final double dt = _lastElapsed == null
        ? 0.033
        : math.min(
            (elapsed - _lastElapsed!).inMicroseconds / 1000000.0,
            0.1,
          );
    _lastElapsed = elapsed;
    _timeSeconds = (elapsed.inMicroseconds / 1000000.0) % 10000.0;
    widget.controller.decay(dt);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onPulse);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _LoginBackgroundPainter(
          timeSeconds: disableAnimations ? 0.0 : _timeSeconds,
          energy: widget.controller.energy,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _LoginBackgroundPainter extends CustomPainter {
  static const int _lines = 9;

  final double timeSeconds;
  final double energy;

  const _LoginBackgroundPainter({
    required this.timeSeconds,
    required this.energy,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    if (w <= 0 || h <= 0) return;

    final Rect fullRect = Offset.zero & size;

    final Paint basePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF2F4FA), Color(0xFFE2E7F2)],
      ).createShader(fullRect);
    canvas.drawRect(fullRect, basePaint);

    final double washAlpha = (0.11 + 0.06 * energy).clamp(0.0, 1.0);
    final Paint washPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: const Alignment(-1.0, 0.3),
        colors: [
          const Color(0xFFEE3124).withValues(alpha: washAlpha),
          const Color(0x00EE3124),
        ],
      ).createShader(fullRect);
    canvas.drawRect(fullRect, washPaint);

    // Sentuhan soft green wash logo di pojok kiri bawah
    final double greenWashAlpha = (0.12 + 0.05 * energy).clamp(0.0, 1.0);
    final Paint greenWashPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: const Alignment(0.8, -0.2),
        colors: [
          const Color(0xFF6CB33F).withValues(alpha: greenWashAlpha),
          const Color(0x006CB33F),
        ],
      ).createShader(fullRect);
    canvas.drawRect(fullRect, greenWashPaint);

    const double step = 10.0;
    final double fScale = 264.0 / w;
    final Paint linePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final Path path = Path();
    for (int i = 0; i < _lines; i++) {
      final double y0 = h * (0.05 + i * 0.105);
      final double amp =
          (10.0 + 5.0 * math.sin(i * 1.7) + energy * 9.0) * 1.2;
      final double f = (0.016 + 0.002 * i) * fScale;
      final double sp = 0.5 + 0.07 * i;

      path.reset();
      for (double x = 0.0; x <= w + step; x += step) {
        final double y = y0 +
            math.sin(x * f + timeSeconds * sp + i) * amp +
            math.sin(x * f * 2.3 - timeSeconds * sp * 0.7) * amp * 0.35;
        if (x == 0.0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }

      final double alpha =
          (0.07 + 0.015 * (i % 3) + 0.06 * energy).clamp(0.0, 1.0);
      final Color waveColor = i >= 6
          ? const Color(0xFF6CB33F)
          : const Color(0xFFA0243C);
      linePaint.color = waveColor.withValues(alpha: i >= 6 ? (alpha * 1.45).clamp(0.0, 1.0) : alpha);
      canvas.drawPath(path, linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LoginBackgroundPainter oldDelegate) {
    return oldDelegate.timeSeconds != timeSeconds ||
        oldDelegate.energy != energy;
  }
}
