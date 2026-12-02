import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/wahana_colors.dart';
import 'spring_value.dart';
import 'wahana_icons.dart';

/// Port 1:1 dari GlassTabBar.java:
/// Geometri stage 470 x 108, wadah Light Neumorphism raised + rim putih halus,
/// dan indikator Gradient Pill (#A0243C -> #EE3124) berpegas ganda (omega 19 depan, omega 11 belakang).
class GlassTabBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;

  const GlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
  });

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar>
    with SingleTickerProviderStateMixin {
  static const double _stageWidth = 470.0;
  static const double _stageHeight = 108.0;
  static const double _maxStageWidthDp = 480.0;

  static const double _centerY = 54.0;
  static const double _tabFirstX = 81.0;
  static const double _tabSpanX = 308.0;
  static const double _touchWidth = 96.0;
  static const double _touchHeight = 84.0;

  static const double _omegaFront = 19.0;
  static const double _zetaFront = 0.55;
  static const double _omegaBack = 11.0;
  static const double _zetaBack = 0.72;

  static const List<String> _tabLabels = [
    WahanaStrings.tabHome,
    WahanaStrings.tabStats,
    WahanaStrings.tabNotif,
    WahanaStrings.tabProfile,
  ];

  late final SpringValue _leftSpring;
  late final SpringValue _rightSpring;
  late final Ticker _ticker;
  Duration? _lastElapsed;
  int _internalIndex = 0;

  @override
  void initState() {
    super.initState();
    _internalIndex = widget.selectedIndex.clamp(0, 3);
    _leftSpring = SpringValue(
      initialValue: _internalIndex.toDouble(),
      omega: _omegaBack,
      zeta: _zetaBack,
    );
    _rightSpring = SpringValue(
      initialValue: _internalIndex.toDouble(),
      omega: _omegaFront,
      zeta: _zetaFront,
    );
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant GlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != _internalIndex) {
      _animateToTab(widget.selectedIndex, notify: false);
    }
  }

  void _animateToTab(int index, {required bool notify}) {
    if (index < 0 || index >= 4) return;
    if (index == _internalIndex) return;

    final double currentMid = 0.5 * (_leftSpring.value + _rightSpring.value);
    final bool movingRight =
        index > currentMid || (index == currentMid && index > _internalIndex);

    if (movingRight) {
      _rightSpring.setParams(_omegaFront, _zetaFront);
      _leftSpring.setParams(_omegaBack, _zetaBack);
    } else {
      _leftSpring.setParams(_omegaFront, _zetaFront);
      _rightSpring.setParams(_omegaBack, _zetaBack);
    }

    _internalIndex = index;
    _leftSpring.setTarget(index.toDouble());
    _rightSpring.setTarget(index.toDouble());

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _leftSpring.snapTo(index.toDouble());
      _rightSpring.snapTo(index.toDouble());
      _stopSpringLoop();
      setState(() {});
    } else {
      _startSpringLoop();
    }

    if (notify) {
      widget.onTabSelected(index);
    }
  }

  void _startSpringLoop() {
    if (!_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    }
  }

  void _stopSpringLoop() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _lastElapsed = null;
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == null) {
      _lastElapsed = elapsed;
      return;
    }
    final double dt =
        (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;

    final bool leftDone = _leftSpring.step(dt);
    final bool rightDone = _rightSpring.step(dt);

    if (mounted) {
      setState(() {});
    }

    if (leftDone && rightDone) {
      _stopSpringLoop();
    }
  }

  static double _tabCenterXStage(double tabIndex) {
    return _tabFirstX + tabIndex * (_tabSpanX / 3.0);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth = constraints.maxWidth.isFinite &&
                constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final double maxStageWidth =
            math.min(availableWidth, _maxStageWidthDp);
        final double scale = maxStageWidth / _stageWidth;
        final double stageOffsetX = (availableWidth - maxStageWidth) * 0.5;
        final double height = (_stageHeight * scale).roundToDouble();

        final double touchW = math.max(48.0, _touchWidth * scale);
        final double touchH = math.max(48.0, _touchHeight * scale);
        final double cy = _centerY * scale;

        return SizedBox(
          width: availableWidth,
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _GlassTabBarPainter(
                      scale: scale,
                      stageOffsetX: stageOffsetX,
                      leftPos: _leftSpring.value,
                      rightPos: _rightSpring.value,
                    ),
                  ),
                ),
              ),
              for (int i = 0; i < 4; i++)
                Positioned(
                  left: stageOffsetX +
                      _tabCenterXStage(i.toDouble()) * scale -
                      touchW * 0.5,
                  top: cy - touchH * 0.5,
                  width: touchW,
                  height: touchH,
                  child: Semantics(
                    button: true,
                    selected: i == _internalIndex,
                    label: _tabLabels[i],
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _animateToTab(i, notify: true),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _GlassTabBarPainter extends CustomPainter {
  static const double _barLeft = 30.0;
  static const double _barRight = 440.0;
  static const double _barHeight = 84.0;
  static const double _barRadius = 42.0;
  static const double _centerY = 54.0;

  static const double _pillMinX = 38.0;
  static const double _pillMaxX = 432.0;
  static const double _pillBaseWidth = 86.0;
  static const double _pillHalfWidth = 43.0;
  static const double _pillBaseHeight = 64.0;

  static const double _tabFirstX = 81.0;
  static const double _tabSpanX = 308.0;
  static const double _iconSize = 30.0;
  static const double _iconMixDist = 76.0;

  static const List<WahanaIconType> _tabIcons = [
    WahanaIconType.home,
    WahanaIconType.chart,
    WahanaIconType.bell,
    WahanaIconType.user,
  ];

  final double scale;
  final double stageOffsetX;
  final double leftPos;
  final double rightPos;

  const _GlassTabBarPainter({
    required this.scale,
    required this.stageOffsetX,
    required this.leftPos,
    required this.rightPos,
  });

  static double _blurToSigma(double radius) =>
      radius <= 0 ? 0.0 : radius * 0.57735 + 0.5;

  double _tabCenterXStage(double tabIndex) =>
      _tabFirstX + tabIndex * (_tabSpanX / 3.0);

  double _stageXToPx(double stageX) => stageOffsetX + stageX * scale;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0 || scale <= 0.0) return;

    final double barTopPx = (_centerY - _barHeight * 0.5) * scale;
    final double barBottomPx = (_centerY + _barHeight * 0.5) * scale;
    final Rect barRect = Rect.fromLTRB(
      _stageXToPx(_barLeft),
      barTopPx,
      _stageXToPx(_barRight),
      barBottomPx,
    );
    final double barRadiusPx = _barRadius * scale;
    final RRect barRRect =
        RRect.fromRectAndRadius(barRect, Radius.circular(barRadiusPx));

    // 1. Wadah Bar Light Neumorphism raised (#ECEFF6) + rim putih halus
    final double shadowOffset = 5.0 * scale;
    final double shadowBlur = 10.0 * scale;

    final Paint lightShadow = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.shadowLight
      ..maskFilter =
          MaskFilter.blur(BlurStyle.normal, _blurToSigma(shadowBlur));
    canvas.drawRRect(
      barRRect.shift(Offset(-shadowOffset, -shadowOffset)),
      lightShadow,
    );

    final Paint darkShadow = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.shadowDark
      ..maskFilter =
          MaskFilter.blur(BlurStyle.normal, _blurToSigma(shadowBlur));
    canvas.drawRRect(
      barRRect.shift(Offset(shadowOffset, shadowOffset)),
      darkShadow,
    );

    final Paint barFill = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.bg;
    canvas.drawRRect(barRRect, barFill);

    final double rimInset = 0.5 * scale;
    final RRect rimRRect = RRect.fromRectAndRadius(
      barRect.deflate(rimInset),
      Radius.circular(math.max(0.0, barRadiusPx - rimInset)),
    );
    final Paint rimPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = scale
      ..color = const Color(0xB3FFFFFF);
    canvas.drawRRect(rimRRect, rimPaint);

    // 2. Highlight Pill Gradien (#A0243C -> #EE3124) + Soft Glow
    final double posL = math.min(leftPos, rightPos);
    final double posR = math.max(leftPos, rightPos);

    final double leftStage =
        math.max(_pillMinX, _tabCenterXStage(posL) - _pillHalfWidth);
    final double rightStage =
        math.min(_pillMaxX, _tabCenterXStage(posR) + _pillHalfWidth);
    final double wStage = math.max(24.0, rightStage - leftStage);
    final double s =
        ((wStage - _pillBaseWidth) / _pillBaseWidth).clamp(0.0, 1.0);
    final double hStage = _pillBaseHeight * (1.0 - 0.1 * s);
    final double pillMidStage = 0.5 * (leftStage + rightStage);

    final Rect pillRect = Rect.fromLTRB(
      _stageXToPx(leftStage),
      (_centerY - hStage * 0.5) * scale,
      _stageXToPx(rightStage),
      (_centerY + hStage * 0.5) * scale,
    );
    final double pillRadiusPx = (hStage * 0.5) * scale;
    final RRect pillRRect =
        RRect.fromRectAndRadius(pillRect, Radius.circular(pillRadiusPx));

    final Paint glowPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.pillGlow
      ..maskFilter =
          MaskFilter.blur(BlurStyle.normal, _blurToSigma(13.5 * scale));
    canvas.drawRRect(pillRRect.shift(Offset(0.0, 3.2 * scale)), glowPaint);

    final Paint pillPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
      ).createShader(pillRect);
    canvas.drawRRect(pillRRect, pillPaint);

    // 3. Top sheen di dalam clip pill
    final Paint sheenPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x38FFFFFF), Color(0x00FFFFFF), Color(0x14000000)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(pillRect);
    canvas.save();
    canvas.clipRRect(pillRRect);
    canvas.drawRect(pillRect, sheenPaint);
    canvas.restore();

    // 4. Ikon tab di atas pill (transisi mulus #585E70 -> putih #FFFFFF)
    final double halfIconPx = (_iconSize * 0.5) * scale;
    final double cyPx = _centerY * scale;
    for (int i = 0; i < 4; i++) {
      final double tabStageX = _tabCenterXStage(i.toDouble());
      final double c =
          (1.0 - (pillMidStage - tabStageX).abs() / _iconMixDist)
              .clamp(0.0, 1.0);
      final Color iconColor = Color.lerp(
        WahanaColors.textSecondary,
        WahanaColors.white,
        c,
      )!;
      final double cxPx = _stageXToPx(tabStageX);
      final Rect iconBounds = Rect.fromLTRB(
        cxPx - halfIconPx,
        cyPx - halfIconPx,
        cxPx + halfIconPx,
        cyPx + halfIconPx,
      );
      WahanaIconPainter.drawOnCanvas(canvas, _tabIcons[i], iconBounds, iconColor);
    }
  }

  @override
  bool shouldRepaint(covariant _GlassTabBarPainter oldDelegate) {
    return oldDelegate.leftPos != leftPos ||
        oldDelegate.rightPos != rightPos ||
        oldDelegate.scale != scale ||
        oldDelegate.stageOffsetX != stageOffsetX;
  }
}
