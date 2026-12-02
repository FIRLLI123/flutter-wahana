import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

/// Port 1:1 dari SkeletonView.java (tinggi 536 dp, siklus kilau putih 1.200 ms linear).
class SkeletonView extends StatefulWidget {
  const SkeletonView({super.key});

  @override
  State<SkeletonView> createState() => _SkeletonViewState();
}

class _SkeletonViewState extends State<SkeletonView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Semantics(
      label: WahanaStrings.loading,
      child: SizedBox(
        width: double.infinity,
        height: 536.0,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _SkeletonPainter(
                shimmerFraction: disableAnimations ? 0.0 : _controller.value,
                showShimmer: !disableAnimations,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SkeletonPainter extends CustomPainter {
  final double shimmerFraction;
  final bool showShimmer;

  const _SkeletonPainter({
    required this.shimmerFraction,
    required this.showShimmer,
  });

  Path _buildBlocksPath(double viewWidth) {
    final Path blocksPath = Path();
    if (viewWidth <= 0) return blocksPath;

    const double padH = 14.0;
    const double padV = 24.0;
    const Radius r = Radius.circular(16.0);
    final double contentW = math.max(0.0, viewWidth - 2.0 * padH);

    double y = padV;

    // Baris 1: 55% x 20 dp
    blocksPath.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(padH, y, contentW * 0.55, 20.0),
        r,
      ),
    );
    y += 20.0;

    // Baris 2: 40% x 14 dp, jarak atas 12, bawah 28 dp
    y += 12.0;
    blocksPath.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(padH, y, contentW * 0.40, 14.0),
        r,
      ),
    );
    y += 14.0 + 28.0;

    // Kartu utama: tinggi 130 dp
    blocksPath.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(padH, y, contentW, 130.0),
        r,
      ),
    );
    y += 130.0;

    // Grid 3x2: tinggi 80 dp, jarak 16 dp, margin vertikal 26 dp
    y += 26.0;
    const double gap = 16.0;
    final double cellW = math.max(0.0, (contentW - 2.0 * gap) / 3.0);
    const double cellH = 80.0;

    for (int row = 0; row < 2; row++) {
      final double rowTop = y + row * (cellH + gap);
      for (int col = 0; col < 3; col++) {
        final double colLeft = padH + col * (cellW + gap);
        blocksPath.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(colLeft, rowTop, cellW, cellH),
            r,
          ),
        );
      }
    }
    y += 2.0 * cellH + gap + 26.0;

    // Baris akhir: tinggi 56 dp
    blocksPath.addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(padH, y, contentW, 56.0),
        r,
      ),
    );

    return blocksPath;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final Path blocksPath = _buildBlocksPath(size.width);
    final Paint basePaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.skeleton;
    canvas.drawPath(blocksPath, basePaint);

    if (showShimmer) {
      final double bandWidth = size.width * 0.55;
      final double translateX =
          -bandWidth + shimmerFraction * (size.width + 2.0 * bandWidth);

      final Paint shimmerPaint = Paint()
        ..isAntiAlias = true
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0x00FFFFFF),
            Color(0x99FFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: [0.0, 0.5, 1.0],
        ).createShader(Rect.fromLTWH(translateX, 0.0, bandWidth, size.height));

      canvas.save();
      canvas.clipPath(blocksPath);
      canvas.drawRect(Offset.zero & size, shimmerPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SkeletonPainter oldDelegate) {
    return oldDelegate.shimmerFraction != shimmerFraction ||
        oldDelegate.showShimmer != showShimmer;
  }
}
