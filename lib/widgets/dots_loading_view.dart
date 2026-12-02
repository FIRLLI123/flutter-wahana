import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

/// Port 1:1 dari DotsLoadingView.java (64x20 dp, diameter 10 dp, gap 9 dp, siklus 900 ms).
class DotsLoadingView extends StatefulWidget {
  final Color color;

  const DotsLoadingView({
    super.key,
    this.color = WahanaColors.maroon,
  });

  @override
  State<DotsLoadingView> createState() => _DotsLoadingViewState();
}

class _DotsLoadingViewState extends State<DotsLoadingView>
    with SingleTickerProviderStateMixin {
  static const int _cycleMs = 900;
  static const List<int> _delaysMs = [0, 150, 300];

  late final AnimationController _controller;
  final Stopwatch _stopwatch = Stopwatch();

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _cycleMs),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _stopwatch.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: WahanaStrings.loading,
      child: SizedBox(
        width: 64,
        height: 20,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _DotsPainter(
                color: widget.color,
                elapsedMs: _stopwatch.elapsedMilliseconds,
                delaysMs: _delaysMs,
                cycleMs: _cycleMs,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DotsPainter extends CustomPainter {
  final Color color;
  final int elapsedMs;
  final List<int> delaysMs;
  final int cycleMs;

  const _DotsPainter({
    required this.color,
    required this.elapsedMs,
    required this.delaysMs,
    required this.cycleMs,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    const double baseRadius = 5.0; // diameter 10 dp
    const double gap = 9.0; // jarak tepi 9 dp
    const double step = (baseRadius * 2.0) + gap; // 19 dp jarak pusat
    final double centerX = size.width * 0.5;
    final double centerY = size.height * 0.5;

    final Paint paint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;

    for (int i = 0; i < 3; i++) {
      final double cx = centerX + (i - 1) * step;
      double wave = 0.0;
      if (elapsedMs >= delaysMs[i]) {
        final double phase = ((elapsedMs - delaysMs[i]) % cycleMs) / cycleMs;
        wave = 0.5 * (1.0 - math.cos(2.0 * math.pi * phase));
      }
      final double scale = 0.55 + 0.45 * wave;
      final double alpha = 0.40 + 0.60 * wave;

      paint.color = color.withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.drawCircle(Offset(cx, centerY), baseRadius * scale, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DotsPainter oldDelegate) {
    return oldDelegate.elapsedMs != elapsedMs || oldDelegate.color != color;
  }
}
