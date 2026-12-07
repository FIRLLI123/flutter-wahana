import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/wahana_colors.dart';
import 'spring_value.dart';
import 'wahana_icons.dart';

/// Floating Tab Bar dengan gerak pegas ganda (omega 19 depan, omega 11 belakang),
/// tampilan kartu putih mengambang (alpha 94%, radius 24 dp), pil gradien marun (#8A1538 -> #650D2B),
/// label tab (Beranda, Statistik, Notifikasi, Profil), serta lencana notifikasi beranimasi.
class GlassTabBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final int unreadNotifCount;

  const GlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    this.unreadNotifCount = 0,
  });

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar>
    with TickerProviderStateMixin {
  static const double _barHeight = 62.0;
  static const double _barRadius = 31.0;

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

  late final AnimationController _badgeController;
  late final Animation<double> _badgeScaleAnim;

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

    _badgeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: widget.unreadNotifCount > 0 ? 1.0 : 0.0,
    );
    _badgeScaleAnim = CurvedAnimation(
      parent: _badgeController,
      curve: Curves.easeOutBack,
    );
  }

  @override
  void didUpdateWidget(covariant GlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != _internalIndex) {
      _animateToTab(widget.selectedIndex, notify: false);
    }
    if (widget.unreadNotifCount != oldWidget.unreadNotifCount) {
      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (widget.unreadNotifCount > 0) {
        if (disableAnimations) {
          _badgeController.value = 1.0;
        } else if (widget.unreadNotifCount > oldWidget.unreadNotifCount) {
          _badgeController.forward(from: 0.0);
        } else {
          _badgeController.value = 1.0;
        }
      } else {
        _badgeController.value = 0.0;
      }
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
    final double dt = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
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

  @override
  void dispose() {
    _ticker.dispose();
    _badgeController.dispose();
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
        final double barWidth = math.min(availableWidth, 440.0);

        return Center(
          child: Container(
            width: barWidth,
            height: _barHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_barRadius),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x26252938),
                  blurRadius: 18.0,
                  offset: Offset(0.0, 6.0),
                ),
                BoxShadow(
                  color: Color(0x10252938),
                  blurRadius: 4.0,
                  offset: Offset(0.0, 1.5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(_barRadius),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: WahanaColors.card.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(_barRadius),
                    border: Border.all(
                      color: const Color(0xD9FFFFFF),
                      width: 1.0,
                    ),
                  ),
                  child: Stack(
                    children: [
                      // Pil gradien marun berpegas ganda
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _badgeScaleAnim,
                          builder: (context, _) {
                            return RepaintBoundary(
                              child: CustomPaint(
                                painter: _FloatingTabBarPainter(
                                  leftPos: _leftSpring.value,
                                  rightPos: _rightSpring.value,
                                  unreadNotifCount: widget.unreadNotifCount,
                                  badgeScale: _badgeScaleAnim.value,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      // Area sentuh 4 tab (pakai Expanded agar tidak overflow oleh border 1px)
                      Row(
                        children: List<Widget>.generate(4, (i) {
                          return Expanded(
                            child: SizedBox(
                              height: _barHeight,
                              child: Semantics(
                                button: true,
                                selected: i == _internalIndex,
                                label: i == 2 && widget.unreadNotifCount > 0
                                    ? '${_tabLabels[i]}, ${widget.unreadNotifCount} belum dibaca'
                                    : _tabLabels[i],
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => _animateToTab(i, notify: true),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FloatingTabBarPainter extends CustomPainter {
  static const List<WahanaIconType> _tabIcons = [
    WahanaIconType.home,
    WahanaIconType.chart,
    WahanaIconType.bell,
    WahanaIconType.user,
  ];

  static const List<String> _tabLabels = [
    WahanaStrings.tabHome,
    WahanaStrings.tabStats,
    WahanaStrings.tabNotif,
    WahanaStrings.tabProfile,
  ];

  final double leftPos;
  final double rightPos;
  final int unreadNotifCount;
  final double badgeScale;

  const _FloatingTabBarPainter({
    required this.leftPos,
    required this.rightPos,
    required this.unreadNotifCount,
    required this.badgeScale,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final double tabW = size.width / 4.0;
    final double hPad = 5.0;
    final double vPad = 5.0;

    final double posL = math.min(leftPos, rightPos);
    final double posR = math.max(leftPos, rightPos);

    final double pillLeft = (posL * tabW + hPad).clamp(hPad, size.width - tabW + hPad);
    final double pillRight = ((posR + 1.0) * tabW - hPad).clamp(tabW - hPad, size.width - hPad);
    final double basePillW = math.max(24.0, tabW - hPad * 2);
    final double curPillW = math.max(basePillW, pillRight - pillLeft);
    final double stretch = ((curPillW - basePillW) / basePillW).clamp(0.0, 1.0);
    final double pillH = (size.height - vPad * 2) * (1.0 - 0.08 * stretch);
    final double pillTop = (size.height - pillH) * 0.5;
    final double pillMidX = 0.5 * (pillLeft + pillRight);

    final Rect pillRect = Rect.fromLTRB(
      pillLeft,
      pillTop,
      pillRight,
      pillTop + pillH,
    );
    final RRect pillRRect = RRect.fromRectAndRadius(
      pillRect,
      Radius.circular(pillH * 0.5),
    );

    // 1. Soft glow + pil gradien marun
    final Paint glowPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.pillGlow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0);
    canvas.drawRRect(pillRRect.shift(const Offset(0.0, 2.5)), glowPaint);

    final Paint pillPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [WahanaColors.primary, WahanaColors.primaryDark],
      ).createShader(pillRect);
    canvas.drawRRect(pillRRect, pillPaint);

    // Top sheen halus
    final Paint sheenPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x2EFFFFFF), Color(0x00FFFFFF), Color(0x14000000)],
        stops: [0.0, 0.45, 1.0],
      ).createShader(pillRect);
    canvas.save();
    canvas.clipRRect(pillRRect);
    canvas.drawRect(pillRect, sheenPaint);
    canvas.restore();

    // 2. Ikon + label 4 tab
    const double iconSize = 21.0;
    final double iconCenterY = size.height * 0.37;
    final double labelTopY = size.height * 0.59;

    for (int i = 0; i < 4; i++) {
      final double cx = (i + 0.5) * tabW;
      final double mix =
          (1.0 - (pillMidX - cx).abs() / (tabW * 0.72)).clamp(0.0, 1.0);
      final Color iconColor = Color.lerp(
        WahanaColors.textPrimary,
        WahanaColors.white,
        mix,
      )!;
      final Color labelColor = Color.lerp(
        WahanaColors.textSecondary,
        WahanaColors.white,
        mix,
      )!;

      final Rect iconBounds = Rect.fromCenter(
        center: Offset(cx, iconCenterY),
        width: iconSize,
        height: iconSize,
      );
      WahanaIconPainter.drawOnCanvas(canvas, _tabIcons[i], iconBounds, iconColor);

      // Lencana notifikasi pada ikon lonceng (tab indeks 2)
      if (i == 2 && unreadNotifCount > 0 && badgeScale > 0.01) {
        final String badgeText =
            unreadNotifCount > 9 ? '9+' : '$unreadNotifCount';
        final Offset badgeCenter = Offset(cx + 10.0, iconCenterY - 8.5);
        final double radius = 8.0 * badgeScale;

        canvas.save();
        final Paint borderPaint = Paint()
          ..isAntiAlias = true
          ..color = WahanaColors.white;
        canvas.drawCircle(badgeCenter, radius + 1.5 * badgeScale, borderPaint);

        final Paint badgeBg = Paint()
          ..isAntiAlias = true
          ..color = WahanaColors.badge;
        canvas.drawCircle(badgeCenter, radius, badgeBg);

        if (badgeScale > 0.4) {
          final TextPainter tpBadge = TextPainter(
            text: TextSpan(
              text: badgeText,
              style: TextStyle(
                color: WahanaColors.white,
                fontSize: (badgeText.length > 1 ? 8.5 : 9.5) * badgeScale,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          tpBadge.paint(
            canvas,
            Offset(
              badgeCenter.dx - tpBadge.width * 0.5,
              badgeCenter.dy - tpBadge.height * 0.5,
            ),
          );
        }
        canvas.restore();
      }

      // Label teks 11 sp di bawah ikon
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: _tabLabels[i],
          style: TextStyle(
            color: labelColor,
            fontSize: 11.0,
            fontWeight: mix > 0.5 ? FontWeight.w700 : FontWeight.w500,
            height: 1.1,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: tabW - 6.0);

      tp.paint(
        canvas,
        Offset(cx - tp.width * 0.5, labelTopY),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FloatingTabBarPainter oldDelegate) {
    return oldDelegate.leftPos != leftPos ||
        oldDelegate.rightPos != rightPos ||
        oldDelegate.unreadNotifCount != unreadNotifCount ||
        oldDelegate.badgeScale != badgeScale;
  }
}
