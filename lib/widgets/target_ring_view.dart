import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

/// Port 1:1 dari TargetRingView.java & AnimatedBarView.java.
class TargetRingView extends StatefulWidget {
  final int targetPercent;
  final int playTrigger;

  const TargetRingView({
    super.key,
    required this.targetPercent,
    required this.playTrigger,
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
      duration: const Duration(milliseconds: 1400),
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
    final int clamped = widget.targetPercent.clamp(0, 100);
    return SizedBox(
      width: 76.0,
      height: 76.0,
      child: AnimatedBuilder(
        animation: _curveAnim,
        builder: (context, _) {
          final double sweepDeg = 360.0 * (clamped / 100.0) * _curveAnim.value;
          final int shownPct = ((sweepDeg / 360.0) * 100.0).round();
          return Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _TargetRingPainter(sweepDegrees: sweepDeg),
                ),
              ),
              Text(
                '$shownPct%',
                style: const TextStyle(
                  fontSize: 15.0,
                  fontWeight: FontWeight.w500,
                  color: WahanaColors.ink,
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
  static const double _stageSize = 80.0;
  static const double _ringRadius = 32.0;
  static const double _ringStroke = 9.0;

  final double sweepDegrees;

  const _TargetRingPainter({required this.sweepDegrees});

  @override
  void paint(Canvas canvas, Size size) {
    final double minSide = math.min(size.width, size.height);
    if (minSide <= 0) return;

    final double scale = minSide / _stageSize;
    final double strokePx = _ringStroke * scale;
    final double radiusPx = _ringRadius * scale;
    final Rect arcRect = Rect.fromCircle(
      center: Offset(size.width * 0.5, size.height * 0.5),
      radius: radiusPx,
    );

    final Paint trackPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokePx
      ..color = WahanaColors.skeleton;
    canvas.drawOval(arcRect, trackPaint);

    if (sweepDegrees > 0.1) {
      final Paint fillPaint = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokePx
        ..strokeCap = StrokeCap.round
        ..color = WahanaColors.maroon;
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
    return oldDelegate.sweepDegrees != sweepDegrees;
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
