import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

/// Grafik garis penjualan 7 hari (Bezier halus + gradien isian + titik hari ini berdenyut + label hari).
class SalesChartView extends StatefulWidget {
  final List<double> values;
  final List<String>? dayLabels;
  final int playTrigger;
  final bool hostActive;
  final double chartHeight;

  const SalesChartView({
    super.key,
    required this.values,
    this.dayLabels,
    required this.playTrigger,
    this.hostActive = true,
    this.chartHeight = 56.0,
  });

  @override
  State<SalesChartView> createState() => _SalesChartViewState();
}

class _SalesChartViewState extends State<SalesChartView>
    with TickerProviderStateMixin {
  late final AnimationController _lineController;
  late final Animation<double> _lineAnim;
  late final AnimationController _dotController;
  late final Animation<double> _dotAnim;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnim;
  int _delayGen = 0;

  @override
  void initState() {
    super.initState();
    _lineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _lineAnim = CurvedAnimation(
      parent: _lineController,
      curve: Curves.easeInOut,
    );

    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _dotAnim = CurvedAnimation(
      parent: _dotController,
      curve: Curves.easeOutBack,
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _pulseAnim = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeOut,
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
    final int gen = ++_delayGen;
    _lineController.stop();
    _dotController.stop();

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _lineController.value = 1.0;
      _dotController.value = 1.0;
      _pulseController.stop();
      return;
    }

    _lineController.value = 0.0;
    _dotController.value = 0.0;
    Future<void>.delayed(const Duration(milliseconds: 200), () {
      if (!mounted || gen != _delayGen) return;
      _lineController.forward(from: 0.0).whenComplete(() {
        if (!mounted || gen != _delayGen) return;
        _dotController.forward(from: 0.0);
        _syncPulse();
      });
    });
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
    _delayGen++;
    _lineController.dispose();
    _dotController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<String>? labels =
        widget.dayLabels != null && widget.dayLabels!.length == 7
            ? widget.dayLabels
            : null;
    final double totalHeight =
        labels != null ? widget.chartHeight + 24.0 : widget.chartHeight;

    return SizedBox(
      width: double.infinity,
      height: totalHeight,
      child: AnimatedBuilder(
        animation: Listenable.merge([_lineAnim, _dotAnim, _pulseAnim]),
        builder: (context, _) {
          return CustomPaint(
            painter: _SalesSparklinePainter(
              values: widget.values,
              dayLabels: labels,
              chartHeight: widget.chartHeight,
              lineProgress: _lineAnim.value,
              dotScale: _dotAnim.value,
              pulseProgress: _pulseAnim.value,
              pulseActive: _pulseController.isAnimating,
            ),
          );
        },
      ),
    );
  }
}

class _SalesSparklinePainter extends CustomPainter {
  final List<double> values;
  final List<String>? dayLabels;
  final double chartHeight;
  final double lineProgress;
  final double dotScale;
  final double pulseProgress;
  final bool pulseActive;

  const _SalesSparklinePainter({
    required this.values,
    required this.dayLabels,
    required this.chartHeight,
    required this.lineProgress,
    required this.dotScale,
    required this.pulseProgress,
    required this.pulseActive,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || chartHeight <= 0 || values.length < 7) return;

    const double padX = 12.0;
    final double usableW = (size.width - padX * 2).clamp(1.0, size.width);
    final double topPad = chartHeight * 0.14;
    final double bottomPad = chartHeight * 0.14;
    final double usableH =
        (chartHeight - topPad - bottomPad).clamp(1.0, chartHeight);

    double minV = values[0];
    double maxV = values[0];
    for (int i = 1; i < 7; i++) {
      if (values[i] < minV) minV = values[i];
      if (values[i] > maxV) maxV = values[i];
    }

    final double span = maxV - minV;
    final bool allZero = maxV <= 0.0 && minV <= 0.0;

    final List<Offset> pts = List<Offset>.generate(7, (i) {
      final double x = padX + (usableW * (i / 6.0));
      final double y;
      if (allZero) {
        y = chartHeight - bottomPad;
      } else if (span <= 0.0001) {
        y = topPad + usableH * 0.5;
      } else {
        final double norm = (values[i] - minV) / span;
        y = topPad + usableH * (1.0 - norm);
      }
      return Offset(x, y);
    });

    // Kurva Bezier halus melewati 7 titik
    final Path fullLine = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (int i = 0; i < 6; i++) {
      final Offset p0 = pts[i];
      final Offset p1 = pts[i + 1];
      final double midX = (p0.dx + p1.dx) * 0.5;
      fullLine.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    // Ekstrak sebagian kurva sesuai progres animasi (PathMeasure)
    final double clampedProg = lineProgress.clamp(0.0, 1.0);
    if (clampedProg > 0.0) {
      final Path partialLine = Path();
      Offset lastPoint = pts[0];
      for (final PathMetric metric in fullLine.computeMetrics()) {
        final double len = metric.length * clampedProg;
        if (len > 0.0) {
          partialLine.addPath(metric.extractPath(0.0, len), Offset.zero);
          final Tangent? tangent = metric.getTangentForOffset(len);
          if (tangent != null) {
            lastPoint = tangent.position;
          }
        }
      }

      // Isian gradien accent 25% -> 0% memudar masuk di bawah kurva
      final Path fillPath = Path.from(partialLine)
        ..lineTo(lastPoint.dx, chartHeight)
        ..lineTo(pts[0].dx, chartHeight)
        ..close();

      final Paint fillPaint = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            WahanaColors.logoGreenBright.withValues(alpha: 0.28 * clampedProg),
            WahanaColors.logoGreenBright.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, chartHeight));
      canvas.drawPath(fillPath, fillPaint);

      // Garis kurva 3 dp hijau cerah logo, ujung & sambungan bulat
      final Paint linePaint = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = WahanaColors.logoGreenBright;
      canvas.drawPath(partialLine, linePaint);
    }

    // Titik hari ini (indeks ke-6): lingkaran putih radius 6 dp + cincin 2 dp hijau logo + denyut
    final Offset todayPt = pts[6];
    if (dotScale > 0.01) {
      if (pulseActive) {
        final double ringScale = 1.0 + 0.6 * pulseProgress;
        final double ringAlpha = (1.0 - pulseProgress).clamp(0.0, 1.0) * 0.75;
        final Paint pulsePaint = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = WahanaColors.logoGreenBright.withValues(alpha: ringAlpha);
        canvas.drawCircle(todayPt, 6.0 * ringScale, pulsePaint);
      }

      final double r = 6.0 * dotScale;
      final Paint dotFill = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.fill
        ..color = WahanaColors.white;
      canvas.drawCircle(todayPt, r, dotFill);

      final Paint dotRing = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = WahanaColors.logoGreenBright;
      canvas.drawCircle(todayPt, r, dotRing);
    }

    // Label 7 hari di bawah grafik sejajar titiknya
    if (dayLabels != null) {
      final double labelTop = chartHeight + 6.0;
      for (int i = 0; i < 7; i++) {
        final bool isToday = i == 6;
        final TextPainter tp = TextPainter(
          text: TextSpan(
            text: dayLabels![i],
            style: TextStyle(
              fontSize: 12.0,
              fontWeight: isToday ? FontWeight.w600 : FontWeight.w400,
              color: isToday ? WahanaColors.onHero : WahanaColors.onHero70,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout();
        final double x =
            (pts[i].dx - tp.width * 0.5).clamp(0.0, size.width - tp.width);
        tp.paint(canvas, Offset(x, labelTop));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SalesSparklinePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.dayLabels != dayLabels ||
        oldDelegate.lineProgress != lineProgress ||
        oldDelegate.dotScale != dotScale ||
        oldDelegate.pulseProgress != pulseProgress ||
        oldDelegate.pulseActive != pulseActive;
  }
}
