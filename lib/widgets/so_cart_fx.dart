import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/wahana_colors.dart';

/// Easing & fungsi pegas sesuai spesifikasi `so_cehckout.prompt`.
class SoCheckoutMath {
  SoCheckoutMath._();

  static double seg(double x, double a, double b) {
    if (b <= a) return x >= b ? 1.0 : 0.0;
    return ((x - a) / (b - a)).clamp(0.0, 1.0);
  }

  static double easeOut(double k) {
    final double u = 1.0 - k.clamp(0.0, 1.0);
    return 1.0 - u * u * u;
  }

  static double easeInOut(double k) {
    final double x = k.clamp(0.0, 1.0);
    return x < 0.5
        ? 4.0 * x * x * x
        : 1.0 - math.pow(-2.0 * x + 2.0, 3) / 2.0;
  }

  static double back(double k) {
    final double x = k.clamp(0.0, 1.0) - 1.0;
    return 1.0 + 2.9 * x * x * x + 1.9 * x * x;
  }

  /// Spring x(t) = 1 − e^(−ζω₀t)·(cos ω_d t + (ζω₀/ω_d)·sin ω_d t), ω₀=22, ζ=0.45
  static double springValue(double t, {double w0 = 22.0, double zeta = 0.45}) {
    if (t <= 0.0) return 0.0;
    if (t >= 0.65) return 1.0;
    final double wd = w0 * math.sqrt(1.0 - zeta * zeta);
    final double env = math.exp(-zeta * w0 * t);
    return 1.0 -
        env * (math.cos(wd * t) + ((zeta * w0) / wd) * math.sin(wd * t));
  }

  static Offset quadBezier(Offset p0, Offset p1, Offset p2, double t) {
    final double u = 1.0 - t;
    return Offset(
      u * u * p0.dx + 2.0 * u * t * p1.dx + t * t * p2.dx,
      u * u * p0.dy + 2.0 * u * t * p1.dy + t * t * p2.dy,
    );
  }
}

/// Ikon ubin produk (Perdana / Voucher / Modem) dengan gradien hangat selaras tema WAHANA POS,
/// sekaligus dipakai sebagai objek yang terbang melengkung menuju keranjang.
class SoProductTileBadge extends StatelessWidget {
  final String typeKey;
  final double size;
  final bool isExpired;

  const SoProductTileBadge({
    super.key,
    required this.typeKey,
    this.size = 54.0,
    this.isExpired = false,
  });

  static List<Color> colorsForType(String typeKey) {
    final String k = typeKey.toUpperCase();
    if (k.contains('EXPIRED')) {
      return const [Color(0xFF9CA3AF), Color(0xFF6B7280)];
    }
    if (k.contains('PERDANA') || k.contains('SA') || k.contains('STARTER')) {
      return const [Color(0xFFA0243C), Color(0xFF5D1325)];
    }
    if (k.contains('VOUCHER') || k.contains('VCR')) {
      return const [Color(0xFFD62B38), Color(0xFF7E1A2A)];
    }
    if (k.contains('MODEM') || k.contains('MDM') || k.contains('DEVICE') || k.contains('ORBIT')) {
      return const [Color(0xFF393E4E), Color(0xFF23252E)];
    }
    return const [Color(0xFF821D31), Color(0xFF47101C)];
  }

  static IconData iconForType(String typeKey) {
    final String k = typeKey.toUpperCase();
    if (k.contains('EXPIRED')) return Icons.event_busy_rounded;
    if (k.contains('PERDANA') || k.contains('SA') || k.contains('STARTER')) {
      return Icons.sim_card_rounded;
    }
    if (k.contains('VOUCHER') || k.contains('VCR')) {
      return Icons.confirmation_number_rounded;
    }
    if (k.contains('MODEM') || k.contains('MDM') || k.contains('DEVICE') || k.contains('ORBIT')) {
      return Icons.router_rounded;
    }
    return Icons.inventory_2_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final cols = isExpired
        ? const [Color(0xFF9CA3AF), Color(0xFF6B7280)]
        : colorsForType(typeKey);
    final double radius = size * 0.26;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: cols,
        ),
        border: Border.all(
          color: const Color(0x24FFFFFF),
          width: 1.2,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: size * 0.13,
            top: size * 0.18,
            bottom: size * 0.18,
            child: Container(
              width: size * 0.08,
              decoration: BoxDecoration(
                color: const Color(0x26FFFFFF),
                borderRadius: BorderRadius.circular(4.0),
              ),
            ),
          ),
          Icon(
            iconForType(typeKey),
            size: size * 0.46,
            color: WahanaColors.white,
          ),
        ],
      ),
    );
  }
}

/// Tombol Keranjang di kanan atas dengan ikon vektor kustom (roda berjari-jari berputar),
/// efek goyang/bump saat barang mendarat, dan badge jumlah dengan pantulan `back`.
class SoAnimatedCartButton extends StatefulWidget {
  final int totalCount;
  final int bumpSignal;
  final VoidCallback onTap;

  const SoAnimatedCartButton({
    super.key,
    required this.totalCount,
    required this.bumpSignal,
    required this.onTap,
  });

  @override
  State<SoAnimatedCartButton> createState() => _SoAnimatedCartButtonState();
}

class _SoAnimatedCartButtonState extends State<SoAnimatedCartButton>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final Stopwatch _clock = Stopwatch();

  int _handledBump = 0;
  double _bumpStartS = -10.0;
  double _wheelAngle = 0.0;
  double _cartScale = 1.0;
  double _cartRot = 0.0;
  double _badgeScale = 1.0;

  @override
  void initState() {
    super.initState();
    _handledBump = widget.bumpSignal;
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant SoAnimatedCartButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.bumpSignal != _handledBump) {
      _handledBump = widget.bumpSignal;
      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (!disableAnimations) {
        if (!_clock.isRunning) _clock.start();
        _bumpStartS = _clock.elapsedMicroseconds / 1000000.0;
        if (!_ticker.isActive) {
          _ticker.start();
        }
      }
    }
  }

  void _onTick(Duration elapsed) {
    final double nowS = _clock.elapsedMicroseconds / 1000000.0;
    final double tau = nowS - _bumpStartS;

    if (tau < 0.0 || tau > 0.85) {
      _cartScale = 1.0;
      _cartRot = 0.0;
      _badgeScale = 1.0;
      _ticker.stop();
      if (mounted) setState(() {});
      return;
    }

    // Sesuai so_cehckout.prompt:
    // scale = 1 + 0.22·sin(17τ)·e^(−6τ)
    // rot   = 0.12·sin(13τ)·e^(−5τ)
    _cartScale = 1.0 + 0.22 * math.sin(17.0 * tau) * math.exp(-6.0 * tau);
    _cartRot = 0.12 * math.sin(13.0 * tau) * math.exp(-5.0 * tau);
    _wheelAngle = tau * 9.0;

    final double badgeSeg = SoCheckoutMath.seg(tau, 0.0, 0.32);
    _badgeScale = SoCheckoutMath.back(badgeSeg);

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 52.0,
        height: 52.0,
        decoration: BoxDecoration(
          color: WahanaColors.bg,
          borderRadius: BorderRadius.circular(16.0),
          boxShadow: const [
            BoxShadow(
              color: WahanaColors.shadowDark,
              offset: Offset(4.0, 4.0),
              blurRadius: 9.0,
            ),
            BoxShadow(
              color: WahanaColors.shadowLight,
              offset: Offset(-4.0, -4.0),
              blurRadius: 9.0,
            ),
          ],
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: _cartRot,
              child: Transform.scale(
                scale: _cartScale,
                child: SizedBox(
                  width: 28.0,
                  height: 28.0,
                  child: CustomPaint(
                    painter: _PromptCartIconPainter(
                      color: WahanaColors.maroon,
                      wheelAngle: _wheelAngle,
                    ),
                  ),
                ),
              ),
            ),
            if (widget.totalCount > 0)
              Positioned(
                top: -4.0,
                right: -4.0,
                child: Transform.scale(
                  scale: _badgeScale,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 21.0,
                      minHeight: 21.0,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5.5,
                      vertical: 2.0,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                      ),
                      borderRadius: BorderRadius.circular(11.0),
                      boxShadow: const [
                        BoxShadow(
                          color: WahanaColors.pillGlow,
                          blurRadius: 9.0,
                          offset: Offset(0.0, 2.0),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${widget.totalCount}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: WahanaColors.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Menggambar polyline keranjang & roda berjari-jari persis koordinat `so_cehckout.prompt`.
class _PromptCartIconPainter extends CustomPainter {
  final Color color;
  final double wheelAngle;

  const _PromptCartIconPainter({
    required this.color,
    required this.wheelAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double s = size.width;
    final Offset c = Offset(size.width * 0.5, size.height * 0.5);

    final Paint stroke = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.15
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    // handle (−0.50, −0.38) → (−0.35, −0.38) → (−0.20, 0.20) → (0.36, 0.20)
    final Path handle = Path()
      ..moveTo(c.dx - 0.50 * s, c.dy - 0.38 * s)
      ..lineTo(c.dx - 0.35 * s, c.dy - 0.38 * s)
      ..lineTo(c.dx - 0.20 * s, c.dy + 0.20 * s)
      ..lineTo(c.dx + 0.36 * s, c.dy + 0.20 * s);
    canvas.drawPath(handle, stroke);

    // basket (−0.29, −0.20) → (0.46, −0.20) → (0.36, 0.14) → (−0.20, 0.14)
    final Path basket = Path()
      ..moveTo(c.dx - 0.29 * s, c.dy - 0.20 * s)
      ..lineTo(c.dx + 0.46 * s, c.dy - 0.20 * s)
      ..lineTo(c.dx + 0.36 * s, c.dy + 0.14 * s)
      ..lineTo(c.dx - 0.20 * s, c.dy + 0.14 * s);
    canvas.drawPath(basket, stroke);

    // two wheels: radius 0.075 at (−0.12, 0.36) & (0.30, 0.36) + rotating spoke
    final double wr = 0.08 * s;
    final Paint spokePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round
      ..color = color;

    for (final double wx in [-0.12, 0.30]) {
      final Offset wc = Offset(c.dx + wx * s, c.dy + 0.36 * s);
      canvas.drawCircle(wc, wr, stroke);
      canvas.drawLine(
        wc,
        Offset(
          wc.dx + math.cos(wheelAngle) * wr,
          wc.dy + math.sin(wheelAngle) * wr,
        ),
        spokePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PromptCartIconPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.wheelAngle != wheelAngle;
  }
}

/// Tombol "Tambah" berpegas `ω₀=22, ζ=0.45`, kilau miring (sheared shine),
/// dan animasi centang putih yang menggambar dirinya sendiri saat ditekan.
class SoSpringAddButton extends StatefulWidget {
  final bool enabled;
  final void Function(Offset tapGlobalPosition) onAddTap;

  const SoSpringAddButton({
    super.key,
    required this.onAddTap,
    this.enabled = true,
  });

  @override
  State<SoSpringAddButton> createState() => _SoSpringAddButtonState();
}

class _SoSpringAddButtonState extends State<SoSpringAddButton>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final Stopwatch _clock = Stopwatch();
  final GlobalKey _btnKey = GlobalKey();

  double _tapStartS = -10.0;
  double _scale = 1.0;
  double _checkProgress = 0.0;
  double _shineProgress = -1.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  void _triggerTap() {
    if (!widget.enabled) return;

    Offset globalCenter = Offset.zero;
    final RenderBox? rb =
        _btnKey.currentContext?.findRenderObject() as RenderBox?;
    if (rb != null && rb.hasSize && rb.attached) {
      globalCenter = rb.localToGlobal(rb.size.center(Offset.zero));
    }

    widget.onAddTap(globalCenter);

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) return;

    if (!_clock.isRunning) _clock.start();
    _tapStartS = _clock.elapsedMicroseconds / 1000000.0;
    if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final double nowS = _clock.elapsedMicroseconds / 1000000.0;
    final double t = nowS - _tapStartS;

    if (t > 1.15) {
      _scale = 1.0;
      _checkProgress = 0.0;
      _shineProgress = -1.0;
      _ticker.stop();
      if (mounted) setState(() {});
      return;
    }

    // Press ke 92% selama 0.08s lalu memantul pegas ω₀=22, ζ=0.45
    const double pressSize = 0.92;
    if (t < 0.08) {
      _scale = 1.0 - (1.0 - pressSize) * (t / 0.08);
    } else {
      final double x = SoCheckoutMath.springValue(t - 0.08);
      _scale = 1.0 - (1.0 - pressSize) * (1.0 - x);
    }

    // Centang menggambar diri (0.12..0.34), bertahan sebentar, lalu kembali ke "Tambah" (0.78..1.02)
    if (t < 0.78) {
      _checkProgress =
          SoCheckoutMath.easeOut(SoCheckoutMath.seg(t, 0.10, 0.34));
    } else {
      _checkProgress =
          1.0 - SoCheckoutMath.easeOut(SoCheckoutMath.seg(t, 0.78, 1.02));
    }

    // Sapuan kilau putih miring (shine) melintas dari kiri ke kanan
    if (t >= 0.30 && t <= 0.85) {
      _shineProgress =
          SoCheckoutMath.easeInOut(SoCheckoutMath.seg(t, 0.30, 0.85));
    } else {
      _shineProgress = -1.0;
    }

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: _btnKey,
      onTap: widget.enabled ? _triggerTap : null,
      child: Transform.scale(
        scale: _scale,
        child: Opacity(
          opacity: widget.enabled ? 1.0 : 0.45,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20.0),
            child: Container(
              width: 90.0,
              height: 36.0,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [WahanaColors.pillStart, WahanaColors.pillEnd],
                ),
              ),
              child: CustomPaint(
                foregroundPainter: _ButtonCheckAndShinePainter(
                  checkProgress: _checkProgress,
                  shineProgress: _shineProgress,
                ),
                child: Center(
                  child: Opacity(
                    opacity: (1.0 - _checkProgress).clamp(0.0, 1.0),
                    child: const Text(
                      '+ Tambah',
                      style: TextStyle(
                        fontSize: 12.0,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ButtonCheckAndShinePainter extends CustomPainter {
  final double checkProgress;
  final double shineProgress;

  const _ButtonCheckAndShinePainter({
    required this.checkProgress,
    required this.shineProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Kilau miring -0.4 horizontal
    if (shineProgress >= 0.0 && shineProgress <= 1.0) {
      final double h = size.height;
      final double bandW = 1.2 * h;
      final double cx = -h + (size.width + 2.0 * h) * shineProgress;

      canvas.save();
      canvas.translate(cx, h * 0.5);
      final Matrix4 shear = Matrix4.identity()..setEntry(0, 1, -0.4);
      canvas.transform(shear.storage);
      final Rect bandRect =
          Rect.fromCenter(center: Offset.zero, width: bandW, height: h * 1.4);
      final Paint shinePaint = Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0x00FFFFFF),
            Color(0x59FFFFFF),
            Color(0x00FFFFFF),
          ],
        ).createShader(bandRect);
      canvas.drawRect(bandRect, shinePaint);
      canvas.restore();
    }

    // 2. Self-drawing white checkmark: (−0.30, 0.02) → (−0.09, 0.23) → (0.32, −0.20)
    if (checkProgress > 0.01) {
      const double cs = 22.0;
      final Offset mid = Offset(size.width * 0.5, size.height * 0.5);
      final Path fullCheck = Path()
        ..moveTo(mid.dx - 0.30 * cs, mid.dy + 0.02 * cs)
        ..lineTo(mid.dx - 0.09 * cs, mid.dy + 0.23 * cs)
        ..lineTo(mid.dx + 0.32 * cs, mid.dy - 0.20 * cs);

      final Paint checkPaint = Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = WahanaColors.white;

      for (final ui.PathMetric metric in fullCheck.computeMetrics()) {
        final Path sub = metric.extractPath(
          0.0,
          metric.length * checkProgress.clamp(0.0, 1.0),
        );
        canvas.drawPath(sub, checkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ButtonCheckAndShinePainter oldDelegate) {
    return oldDelegate.checkProgress != checkProgress ||
        oldDelegate.shineProgress != shineProgress;
  }
}

class _FlyingJob {
  final String typeKey;
  final Offset startLocal;
  final Offset endLocal;
  final Offset tapLocal;
  final double startTimeS;
  bool arrivedNotified = false;

  _FlyingJob({
    required this.typeKey,
    required this.startLocal,
    required this.endLocal,
    required this.tapLocal,
    required this.startTimeS,
  });
}

/// Controller untuk meluncurkan animasi produk terbang melengkung + 3 bayangan ekor (ghosts)
/// + lingkaran ripple sentuhan menuju ikon keranjang.
class SoFlightController {
  void Function({
    required String typeKey,
    required Offset startGlobal,
    required Offset endGlobal,
    required Offset tapGlobal,
    required VoidCallback onArrive,
  })? _launcher;

  void launch({
    required String typeKey,
    required Offset startGlobal,
    required Offset endGlobal,
    required Offset tapGlobal,
    required VoidCallback onArrive,
  }) {
    final fn = _launcher;
    if (fn != null) {
      fn(
        typeKey: typeKey,
        startGlobal: startGlobal,
        endGlobal: endGlobal,
        tapGlobal: tapGlobal,
        onArrive: onArrive,
      );
    } else {
      onArrive();
    }
  }
}

class SoFlightOverlayStage extends StatefulWidget {
  final SoFlightController controller;
  final Widget child;

  const SoFlightOverlayStage({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  State<SoFlightOverlayStage> createState() => _SoFlightOverlayStageState();
}

class _SoFlightOverlayStageState extends State<SoFlightOverlayStage>
    with SingleTickerProviderStateMixin {
  final GlobalKey _stageKey = GlobalKey();
  final Stopwatch _clock = Stopwatch();
  late final Ticker _ticker;

  final List<(_FlyingJob job, VoidCallback onArrive)> _activeJobs = [];

  @override
  void initState() {
    super.initState();
    widget.controller._launcher = _handleLaunch;
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant SoFlightOverlayStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._launcher = null;
      widget.controller._launcher = _handleLaunch;
    }
  }

  void _handleLaunch({
    required String typeKey,
    required Offset startGlobal,
    required Offset endGlobal,
    required Offset tapGlobal,
    required VoidCallback onArrive,
  }) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final RenderBox? stageBox =
        _stageKey.currentContext?.findRenderObject() as RenderBox?;

    if (disableAnimations || stageBox == null || !stageBox.hasSize) {
      onArrive();
      return;
    }

    if (!_clock.isRunning) _clock.start();
    final double nowS = _clock.elapsedMicroseconds / 1000000.0;

    final Offset startLocal = stageBox.globalToLocal(startGlobal);
    final Offset endLocal = stageBox.globalToLocal(endGlobal);
    final Offset tapLocal = stageBox.globalToLocal(tapGlobal);

    _activeJobs.add((
      _FlyingJob(
        typeKey: typeKey,
        startLocal: startLocal,
        endLocal: endLocal,
        tapLocal: tapLocal,
        startTimeS: nowS,
      ),
      onArrive,
    ));

    if (!_ticker.isActive) {
      _ticker.start();
    }
    if (mounted) setState(() {});
  }

  void _onTick(Duration elapsed) {
    final double nowS = _clock.elapsedMicroseconds / 1000000.0;

    for (int i = _activeJobs.length - 1; i >= 0; i--) {
      final entry = _activeJobs[i];
      final job = entry.$1;
      final double elapsedJob = nowS - job.startTimeS;

      // Penerbangan utama selesai pada 0.45s -> picu bump keranjang!
      if (!job.arrivedNotified && elapsedJob >= 0.45) {
        job.arrivedNotified = true;
        entry.$2();
      }

      // Seluruh ekor ghost selesai pada 0.60s
      if (elapsedJob >= 0.62) {
        _activeJobs.removeAt(i);
      }
    }

    if (_activeJobs.isEmpty) {
      _ticker.stop();
    }

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller._launcher = null;
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double nowS = _clock.elapsedMicroseconds / 1000000.0;

    return Stack(
      key: _stageKey,
      children: [
        widget.child,
        if (_activeJobs.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _FlightStagePainter(
                  jobs: _activeJobs.map((e) => e.$1).toList(),
                  nowS: nowS,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FlightStagePainter extends CustomPainter {
  static const List<double> _ghostDelays = [0.12, 0.08, 0.04];
  static const List<double> _ghostAlphas = [0.09, 0.14, 0.28];

  final List<_FlyingJob> jobs;
  final double nowS;

  const _FlightStagePainter({
    required this.jobs,
    required this.nowS,
  });

  void _drawFlyingTile(
    Canvas canvas, {
    required Offset center,
    required double scale,
    required double rotation,
    required double alpha,
    required bool withGlow,
    required List<Color> cols,
  }) {
    const double baseSize = 52.0;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(scale);

    final RRect rrect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: baseSize,
        height: baseSize,
      ),
      const Radius.circular(14.0),
    );

    if (withGlow) {
      final Paint glowPaint = Paint()
        ..color = WahanaColors.pillGlow.withValues(alpha: 0.52 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
      canvas.drawRRect(rrect, glowPaint);
    }

    final Paint bodyPaint = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          cols[0].withValues(alpha: alpha),
          cols[1].withValues(alpha: alpha),
        ],
      ).createShader(rrect.outerRect);
    canvas.drawRRect(rrect, bodyPaint);

    // Strip kilau putih kecil di dalam kartu terbang
    final Paint hiPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28 * alpha);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-18.0, -14.0, 5.0, 28.0),
        const Radius.circular(2.5),
      ),
      hiPaint,
    );

    // Titik simbol putih di tengah
    final Paint dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.90 * alpha);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 18.0, height: 14.0),
        const Radius.circular(4.0),
      ),
      dotPaint,
    );

    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    for (final job in jobs) {
      final double elapsed = nowS - job.startTimeS;
      final Offset p0 = job.startLocal;
      final Offset p2 = job.endLocal;
      final Offset ctrl = Offset(
        (p0.dx + p2.dx) * 0.54,
        math.min(p0.dy, p2.dy) - 95.0,
      );
      final List<Color> cols = SoProductTileBadge.colorsForType(job.typeKey);

      // 1. Ghosts (terjauh digambar paling belakang, sesuai so_cehckout.prompt)
      for (int g = 0; g < _ghostDelays.length; g++) {
        final double gt =
            SoCheckoutMath.seg(elapsed - _ghostDelays[g], 0.0, 0.45);
        if (gt > 0.0 && gt < 1.0) {
          final double ge = SoCheckoutMath.easeInOut(gt);
          final Offset pos = SoCheckoutMath.quadBezier(p0, ctrl, p2, ge);
          final double sc = 1.0 + (0.18 - 1.0) * ge;
          _drawFlyingTile(
            canvas,
            center: pos,
            scale: sc,
            rotation: 0.5 * ge,
            alpha: _ghostAlphas[g],
            withGlow: false,
            cols: cols,
          );
        }
      }

      // 2. Kartu terbang utama (0.0 -> 0.45s)
      final double mainSeg = SoCheckoutMath.seg(elapsed, 0.0, 0.45);
      if (mainSeg > 0.0 && mainSeg < 1.0) {
        final double e = SoCheckoutMath.easeInOut(mainSeg);
        final Offset pos = SoCheckoutMath.quadBezier(p0, ctrl, p2, e);
        final double sc = 1.0 + (0.18 - 1.0) * e;
        _drawFlyingTile(
          canvas,
          center: pos,
          scale: sc,
          rotation: 0.5 * e,
          alpha: 1.0,
          withGlow: true,
          cols: cols,
        );
      }

      // 3. Lingkaran ripple & indikator tap pada tombol Add (0 -> 0.38s)
      if (elapsed >= 0.0 && elapsed <= 0.38 && job.tapLocal != Offset.zero) {
        final double ripK = (elapsed / 0.38).clamp(0.0, 1.0);
        final double ripRadius = 16.0 + (38.0 - 16.0) * ripK;
        final Paint ripPaint = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..color = WahanaColors.maroon.withValues(alpha: 0.55 * (1.0 - ripK));
        canvas.drawCircle(job.tapLocal, ripRadius, ripPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FlightStagePainter oldDelegate) => true;
}
