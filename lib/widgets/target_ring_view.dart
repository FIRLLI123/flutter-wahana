import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

/// Port 1:1 dari TargetRingView.java & AnimatedBarView.java.
class TargetRingView extends StatefulWidget {
  final int targetPercent;
  final int playTrigger;
  final double size;
  final double strokeWidth;

  const TargetRingView({
    super.key,
    required this.targetPercent,
    required this.playTrigger,
    this.size = 56.0,
    this.strokeWidth = 6.0,
  });

  @override
  State<TargetRingView> createState() => _TargetRingViewState();
}

class _TargetRingViewState extends State<TargetRingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curveAnim;
  int _delayGeneration = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _curveAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.decelerate,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playMotion();
    });
  }

  @override
  void didUpdateWidget(covariant TargetRingView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playTrigger != oldWidget.playTrigger ||
        widget.targetPercent != oldWidget.targetPercent) {
      _playMotion();
    }
  }

  void _playMotion() {
    final int gen = ++_delayGeneration;
    _controller.stop();

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.value = 1.0;
      return;
    }

    _controller.value = 0.0;
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      if (!mounted || gen != _delayGeneration) return;
      _controller.forward(from: 0.0);
    });
  }

  @override
  void dispose() {
    _delayGeneration++;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int actualPct = widget.targetPercent < 0 ? 0 : widget.targetPercent;
    final int clampedRing = actualPct.clamp(0, 100);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _curveAnim,
        builder: (context, _) {
          final double sweepDeg =
              360.0 * (clampedRing / 100.0) * _curveAnim.value;
          final int shownPct = (actualPct * _curveAnim.value).round();
          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TargetRingPainter(
                    sweepDegrees: sweepDeg,
                    strokeWidth: widget.strokeWidth,
                  ),
                ),
              ),
              Text(
                '$shownPct%',
                style: const TextStyle(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w700,
                  color: WahanaColors.textPrimary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TargetRingPainter extends CustomPainter {
  final double sweepDegrees;
  final double strokeWidth;

  const _TargetRingPainter({
    required this.sweepDegrees,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double minSide = math.min(size.width, size.height);
    if (minSide <= 0) return;

    final double radiusPx = (minSide - strokeWidth) * 0.5;
    final Rect arcRect = Rect.fromCircle(
      center: Offset(size.width * 0.5, size.height * 0.5),
      radius: radiusPx,
    );

    final Paint trackPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = WahanaColors.ringTrack;
    canvas.drawOval(arcRect, trackPaint);

    if (sweepDegrees > 0.1) {
      final Paint fillPaint = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..shader = const SweepGradient(
          startAngle: -math.pi / 2.0,
          endAngle: math.pi * 1.5,
          colors: [
            WahanaColors.primary,
            WahanaColors.logoGreen,
            WahanaColors.primary,
          ],
          stops: [0.0, 0.72, 1.0],
        ).createShader(arcRect);
      canvas.drawArc(
        arcRect,
        -math.pi / 2.0,
        sweepDegrees * math.pi / 180.0,
        false,
        fillPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TargetRingPainter oldDelegate) {
    return oldDelegate.sweepDegrees != sweepDegrees ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class AnimatedBarView extends StatefulWidget {
  final int targetPercent;
  final int playTrigger;
  final Duration duration;
  final Duration startDelay;
  final double height;

  const AnimatedBarView({
    super.key,
    required this.targetPercent,
    required this.playTrigger,
    this.duration = const Duration(milliseconds: 1000),
    this.startDelay = Duration.zero,
    this.height = 9.0,
  });

  @override
  State<AnimatedBarView> createState() => _AnimatedBarViewState();
}

class _AnimatedBarViewState extends State<AnimatedBarView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _curveAnim;
  int _delayGeneration = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _curveAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.decelerate,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playMotion();
    });
  }

  @override
  void didUpdateWidget(covariant AnimatedBarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playTrigger != oldWidget.playTrigger ||
        widget.targetPercent != oldWidget.targetPercent) {
      _playMotion();
    }
  }

  void _playMotion() {
    final int gen = ++_delayGeneration;
    _controller.stop();

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.value = 1.0;
      return;
    }

    _controller.value = 0.0;
    if (widget.startDelay == Duration.zero) {
      _controller.forward(from: 0.0);
    } else {
      Future<void>.delayed(widget.startDelay, () {
        if (!mounted || gen != _delayGeneration) return;
        _controller.forward(from: 0.0);
      });
    }
  }

  @override
  void dispose() {
    _delayGeneration++;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double targetFrac = (widget.targetPercent / 100.0).clamp(0.0, 1.0);
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _curveAnim,
        builder: (context, _) {
          return CustomPaint(
            painter: _AnimatedBarPainter(
              fraction: targetFrac * _curveAnim.value,
            ),
          );
        },
      ),
    );
  }
}

class _AnimatedBarPainter extends CustomPainter {
  final double fraction;

  const _AnimatedBarPainter({required this.fraction});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final Radius r = Radius.circular(size.height * 0.5);
    final RRect trackRRect = RRect.fromRectAndRadius(Offset.zero & size, r);

    final Paint trackPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.skeleton;
    canvas.drawRRect(trackRRect, trackPaint);

    final double fillW = size.width * fraction;
    if (fillW > 0.5) {
      final Paint fillPaint = Paint()
        ..isAntiAlias = true
        ..color = WahanaColors.maroon;
      canvas.save();
      canvas.clipRRect(trackRRect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(0.0, 0.0, fillW, size.height), r),
        fillPaint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedBarPainter oldDelegate) {
    return oldDelegate.fraction != fraction;
  }
}
