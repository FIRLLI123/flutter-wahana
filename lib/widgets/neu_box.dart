import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/wahana_colors.dart';

enum NeuStyle {
  raised,
  inset,
  accent,
  dark,
  logo,
  gradient,
  gradientLogo,
}

/// Port 1:1 dari NeuLayout.java (raised, inset, accent, dark, logo, gradient, gradientLogo)
/// lengkap dengan dual shadow, inner shadow cekung (inset & active press), top sheen, dan gutter.
class NeuBox extends StatefulWidget {
  final NeuStyle style;
  final double? radius;
  final double? customDepth;
  final bool interactive;
  final bool enabled;
  final double shadowProgress;
  final bool useGutter;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final AlignmentGeometry? alignment;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final Widget? child;

  const NeuBox({
    super.key,
    this.style = NeuStyle.raised,
    this.radius,
    this.customDepth,
    this.interactive = false,
    this.enabled = true,
    this.shadowProgress = 1.0,
    this.useGutter = true,
    this.padding = EdgeInsets.zero,
    this.margin,
    this.width,
    this.height,
    this.alignment,
    this.onTap,
    this.semanticLabel,
    this.child,
  });

  static double defaultRadiusFor(NeuStyle style) {
    switch (style) {
      case NeuStyle.inset:
        return 16.0;
      case NeuStyle.dark:
        return 24.0;
      case NeuStyle.logo:
      case NeuStyle.gradientLogo:
        return 40.0;
      case NeuStyle.accent:
      case NeuStyle.gradient:
      case NeuStyle.raised:
        return 18.0;
    }
  }

  static double baseOffsetFor(NeuStyle style, double? customDepth) {
    if (customDepth != null && customDepth >= 0) {
      return customDepth;
    }
    switch (style) {
      case NeuStyle.inset:
        return 4.0;
      case NeuStyle.logo:
      case NeuStyle.gradientLogo:
        return 8.0;
      case NeuStyle.raised:
      case NeuStyle.accent:
      case NeuStyle.dark:
      case NeuStyle.gradient:
        return 5.0;
    }
  }

  static double baseBlurFor(NeuStyle style, double? customDepth) {
    if (customDepth != null && customDepth >= 0) {
      return customDepth * 2.0;
    }
    switch (style) {
      case NeuStyle.inset:
        return 6.0;
      case NeuStyle.logo:
      case NeuStyle.gradientLogo:
        return 15.0;
      case NeuStyle.raised:
      case NeuStyle.accent:
      case NeuStyle.dark:
      case NeuStyle.gradient:
        return 10.0;
    }
  }

  static double gutterFor(NeuStyle style, double? customDepth, bool useGutter) {
    if (!useGutter || style == NeuStyle.inset) {
      return 0.0;
    }
    if (style == NeuStyle.logo || style == NeuStyle.gradientLogo) {
      return 20.0;
    }
    final offset = baseOffsetFor(style, customDepth);
    return (offset * 2.2).roundToDouble();
  }

  @override
  State<NeuBox> createState() => _NeuBoxState();
}

class _NeuBoxState extends State<NeuBox> {
  bool _pressed = false;

  bool get _canPress =>
      widget.enabled && (widget.interactive || widget.onTap != null);

  void _handleTapDown(TapDownDetails _) {
    if (!_canPress) return;
    setState(() => _pressed = true);
  }

  void _handleTapUp(TapUpDetails _) {
    if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  void _handleTapCancel() {
    if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final double effectiveRadius =
        widget.radius ?? NeuBox.defaultRadiusFor(widget.style);
    final double gutter = NeuBox.gutterFor(
      widget.style,
      widget.customDepth,
      widget.useGutter,
    );

    Widget content = CustomPaint(
      painter: _NeuBoxPainter(
        style: widget.style,
        cornerRadius: effectiveRadius,
        customDepth: widget.customDepth,
        shadowProgress: widget.shadowProgress.clamp(0.0, 1.0),
        gutter: gutter,
        activePress: _pressed && _canPress,
      ),
      child: Container(
        width: widget.width,
        height: widget.height,
        alignment: widget.alignment,
        padding: EdgeInsets.all(gutter).add(widget.padding),
        child: widget.child,
      ),
    );

    if (widget.onTap != null || widget.interactive) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _canPress ? _handleTapDown : null,
        onTapUp: _canPress ? _handleTapUp : null,
        onTapCancel: _canPress ? _handleTapCancel : null,
        onTap: (widget.enabled && widget.onTap != null) ? widget.onTap : null,
        child: content,
      );
    }

    if (widget.semanticLabel != null) {
      content = Semantics(
        button: widget.onTap != null,
        label: widget.semanticLabel,
        child: content,
      );
    }

    if (widget.margin != null) {
      content = Padding(
        padding: widget.margin!,
        child: content,
      );
    }

    return content;
  }
}

class _NeuBoxPainter extends CustomPainter {
  final NeuStyle style;
  final double cornerRadius;
  final double? customDepth;
  final double shadowProgress;
  final double gutter;
  final bool activePress;

  const _NeuBoxPainter({
    required this.style,
    required this.cornerRadius,
    required this.customDepth,
    required this.shadowProgress,
    required this.gutter,
    required this.activePress,
  });

  static double _blurToSigma(double radius) {
    return radius <= 0 ? 0.0 : radius * 0.57735 + 0.5;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final Rect rect = Rect.fromLTRB(
      gutter,
      gutter,
      size.width - gutter,
      size.height - gutter,
    );
    if (rect.width <= 0 || rect.height <= 0) return;

    if (style == NeuStyle.inset || (style == NeuStyle.raised && activePress)) {
      _drawInset(canvas, rect, cornerRadius);
    } else if (style == NeuStyle.gradient || style == NeuStyle.gradientLogo) {
      _drawGradientBox(canvas, rect, cornerRadius);
    } else {
      _drawOuter(canvas, rect, cornerRadius);
    }
  }

  void _drawGradientBox(Canvas canvas, Rect rect, double radius) {
    final double offset =
        NeuBox.baseOffsetFor(style, customDepth) * shadowProgress;
    final double blur = NeuBox.baseBlurFor(style, customDepth) * shadowProgress;
    final RRect rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    if (shadowProgress > 0.01 && blur > 0.1) {
      final Paint lightShadow = Paint()
        ..isAntiAlias = true
        ..color = WahanaColors.shadowLight
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          _blurToSigma(blur * 0.9),
        );
      canvas.drawRRect(
        rrect.shift(Offset(-offset * 0.7, -offset * 0.7)),
        lightShadow,
      );

      final Paint glowShadow = Paint()
        ..isAntiAlias = true
        ..color = WahanaColors.pillGlow
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          _blurToSigma(blur * 1.15),
        );
      canvas.drawRRect(
        rrect.shift(Offset(0, offset * 0.85)),
        glowShadow,
      );
    }

    final Paint surfacePaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
      ).createShader(rect);
    canvas.drawRRect(rrect, surfacePaint);

    // Kilau dimensi atas (top sheen)
    final Paint sheenPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x38FFFFFF), Color(0x00FFFFFF), Color(0x14000000)],
        stops: [0.0, 0.5, 1.0],
      ).createShader(rect);
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRect(rect, sheenPaint);
    canvas.restore();

    const double rimInset = 0.5;
    final RRect rimRRect = RRect.fromRectAndRadius(
      rect.deflate(rimInset),
      Radius.circular(math.max(0.0, radius - rimInset)),
    );
    final Paint rimPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0x38FFFFFF);
    canvas.drawRRect(rimRRect, rimPaint);
  }

  void _drawOuter(Canvas canvas, Rect rect, double radius) {
    Color fillColor;
    bool useAccentGrad = false;
    if (style == NeuStyle.accent) {
      fillColor =
          activePress ? WahanaColors.maroonPressed : WahanaColors.maroon;
      useAccentGrad = !activePress;
    } else if (style == NeuStyle.dark) {
      fillColor = WahanaColors.cardDark;
    } else {
      fillColor = WahanaColors.bg;
    }

    final double offset =
        NeuBox.baseOffsetFor(style, customDepth) * shadowProgress;
    final double blur = NeuBox.baseBlurFor(style, customDepth) * shadowProgress;
    final RRect rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    if (shadowProgress > 0.01 && blur > 0.1) {
      final Paint lightShadow = Paint()
        ..isAntiAlias = true
        ..color = WahanaColors.shadowLight
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, _blurToSigma(blur));
      canvas.drawRRect(rrect.shift(Offset(-offset, -offset)), lightShadow);

      final Paint darkShadow = Paint()..isAntiAlias = true;
      if (style == NeuStyle.accent) {
        darkShadow
          ..color = WahanaColors.pillGlow
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            _blurToSigma(blur * 1.1),
          );
        canvas.drawRRect(rrect.shift(Offset(0, offset * 0.85)), darkShadow);
      } else {
        darkShadow
          ..color = WahanaColors.shadowDark
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, _blurToSigma(blur));
        canvas.drawRRect(rrect.shift(Offset(offset, offset)), darkShadow);
      }
    }

    final Paint surfacePaint = Paint()..isAntiAlias = true;
    if (useAccentGrad) {
      surfacePaint.shader = const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [WahanaColors.maroon, WahanaColors.accentEnd],
      ).createShader(rect);
    } else {
      surfacePaint.color = fillColor;
    }
    canvas.drawRRect(rrect, surfacePaint);
  }

  void _drawInset(Canvas canvas, Rect rect, double radius) {
    const double offset = 4.0;
    const double blur = 6.0;
    const double spread = 32.0;
    final RRect rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    canvas.save();
    canvas.clipRRect(rrect);

    final Paint bgPaint = Paint()..color = WahanaColors.bg;
    canvas.drawRect(rect, bgPaint);

    final Path darkRing = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(spread))
      ..addRRect(rrect.shift(const Offset(offset, offset)));
    final Paint darkInsetPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.shadowDark
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, _blurToSigma(blur));
    canvas.drawPath(darkRing, darkInsetPaint);

    final Path lightRing = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(spread))
      ..addRRect(rrect.shift(const Offset(-offset, -offset)));
    final Paint lightInsetPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.shadowLight
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, _blurToSigma(blur));
    canvas.drawPath(lightRing, lightInsetPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NeuBoxPainter oldDelegate) {
    return oldDelegate.style != style ||
        oldDelegate.cornerRadius != cornerRadius ||
        oldDelegate.customDepth != customDepth ||
        oldDelegate.shadowProgress != shadowProgress ||
        oldDelegate.gutter != gutter ||
        oldDelegate.activePress != activePress;
  }
}
