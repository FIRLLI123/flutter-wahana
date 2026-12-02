import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

/// Port 1:1 dari SalesChartView.java (rasio 300 x 52):
/// - Garis chartLine (#FF7A90) tebal 2.5 stage, ujung bulat
/// - Animasi garis tergambar 1.600 ms ease-out
/// - Titik hari ini (indeks ke-6) lingkaran putih radius 4 + denyut (skala 1->3, alpha 0.7->0, 1.800 ms).
class SalesChartView extends StatefulWidget {
  final List<double> values;
  final int playTrigger;
  final bool hostActive;

  const SalesChartView({
    super.key,
    required this.values,
    required this.playTrigger,
    this.hostActive = true,
  });

  @override
  State<SalesChartView> createState() => _SalesChartViewState();
}

class _SalesChartViewState extends State<SalesChartView>
    with TickerProviderStateMixin {
  late final AnimationController _lineController;
  late final Animation<double> _lineAnim;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _lineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _lineAnim = CurvedAnimation(
      parent: _lineController,
      curve: Curves.decelerate,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _pulseAnim = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.decelerate,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playMotion();
    });
  }

  @override
  void didUpdateWidget(covariant SalesChartView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playTrigger != oldWidget.playTrigger) {
      _playMotion();
    } else if (widget.hostActive != oldWidget.hostActive) {
      _syncPulse();
    }
  }

  void _playMotion() {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _lineController.value = 1.0;
      _pulseController.stop();
    } else {
      _lineController.forward(from: 0.0);
      _syncPulse();
    }
  }

  void _syncPulse() {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.hostActive && !disableAnimations) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _lineController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 300.0 / 52.0,
      child: AnimatedBuilder(
        animation: Listenable.merge([_lineAnim, _pulseAnim]),
        builder: (context, _) {
          return CustomPaint(
            painter: _SalesChartPainter(
              values: widget.values,
              lineProgress: _lineAnim.value,
              pulseProgress: _pulseAnim.value,
              pulseActive: _pulseController.isAnimating,
            ),
          );
        },
      ),
    );
  }
}

class _SalesChartPainter extends CustomPainter {
  static const double _stageWidth = 300.0;
  static const double _stageHeight = 52.0;
  static const List<double> _stageX = [
    8.0,
    55.0,
    103.0,
    150.0,
    198.0,
    245.0,
    292.0,
  ];

  final List<double> values;
  final double lineProgress;
  final double pulseProgress;
  final bool pulseActive;

  const _SalesChartPainter({
    required this.values,
    required this.lineProgress,
    required this.pulseProgress,
    required this.pulseActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || values.length < 7) return;

    final double scale = size.width / _stageWidth;
    final double scaleY = size.height / _stageHeight;

    double minV = values[0];
    double maxV = values[0];
    for (int i = 1; i < 7; i++) {
      if (values[i] < minV) minV = values[i];
      if (values[i] > maxV) maxV = values[i];
    }

    final double span = maxV - minV;
    final List<Offset> pts = List<Offset>.generate(7, (i) {
      final double stageY =
          span == 0.0 ? 26.0 : (42.0 - ((values[i] - minV) / span) * 32.0);
      return Offset(_stageX[i] * scale, stageY * scaleY);
    });

    final Path fullPath = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < 7; i++) {
      fullPath.lineTo(pts[i].dx, pts[i].dy);
    }

    final Paint linePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..color = WahanaColors.chartLine
      ..strokeWidth = 2.5 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    if (lineProgress >= 0.999) {
      canvas.drawPath(fullPath, linePaint);
    } else if (lineProgress > 0.0) {
      final PathMetrics metrics = fullPath.computeMetrics();
      for (final PathMetric metric in metrics) {
        final Path partial =
            metric.extractPath(0.0, metric.length * lineProgress);
        canvas.drawPath(partial, linePaint);
        break;
      }
    }

    final double dotVisibility =
        ((lineProgress - 0.82) / 0.18).clamp(0.0, 1.0);
    if (dotVisibility > 0.0) {
      final Offset today = pts[6];
      final double baseDotRadius = 4.0 * scale;

      if (pulseActive && lineProgress >= 0.95) {
        final double pulseScale = 1.0 + 2.0 * pulseProgress;
        final double pulseAlpha =
            (0.7 * (1.0 - pulseProgress)).clamp(0.0, 1.0);
        if (pulseAlpha > 0.005) {
          final Paint pulsePaint = Paint()
            ..isAntiAlias = true
            ..color = WahanaColors.chartLine.withValues(alpha: pulseAlpha);
          canvas.drawCircle(
            today,
            baseDotRadius * pulseScale,
            pulsePaint,
          );
        }
      }

      final Paint dotPaint = Paint()
        ..isAntiAlias = true
        ..color = WahanaColors.white;
      canvas.drawCircle(today, baseDotRadius * dotVisibility, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SalesChartPainter oldDelegate) {
    return oldDelegate.lineProgress != lineProgress ||
        oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.pulseActive != pulseActive ||
        oldDelegate.values != values;
  }
}
