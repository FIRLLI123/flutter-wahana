import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';

import '../models/dashboard_summary.dart';
import '../theme/wahana_colors.dart';
import 'sales_chart_view.dart';
import 'spring_value.dart';
import 'target_ring_view.dart';
import 'wahana_icons.dart';

/// Helper format uang: "Rp 1.246.318" (titik ribuan, tanpa desimal).
String formatDashboardRupiah(int amount) {
  final String digits = amount.abs().toString();
  final StringBuffer sb = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      sb.write('.');
    }
    sb.write(digits[i]);
  }
  return 'Rp ${amount < 0 ? '-' : ''}$sb';
}

/// Efek tekan mengecil ke 96% dan kembali dengan pegas SpringValue (omega 22, zeta 0.45).
class SpringPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool excludeSemantics;

  const SpringPressable({
    super.key,
    required this.child,
    this.onTap,
    this.semanticLabel,
    this.excludeSemantics = false,
  });

  @override
  State<SpringPressable> createState() => _SpringPressableState();
}

class _SpringPressableState extends State<SpringPressable>
    with SingleTickerProviderStateMixin {
  late final SpringValue _scaleSpring;
  late final Ticker _ticker;
  Duration? _lastElapsed;

  @override
  void initState() {
    super.initState();
    _scaleSpring = SpringValue(initialValue: 1.0, omega: 22.0, zeta: 0.45);
    _ticker = createTicker(_onTick);
  }

  void _setTarget(double target) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _scaleSpring.snapTo(target);
      _ticker.stop();
      setState(() {});
      return;
    }
    _scaleSpring.setTarget(target);
    if (!_ticker.isActive) {
      _lastElapsed = null;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastElapsed == null) {
      _lastElapsed = elapsed;
      return;
    }
    final double dt = (elapsed - _lastElapsed!).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;
    final bool done = _scaleSpring.step(dt);
    if (mounted) setState(() {});
    if (done) {
      _ticker.stop();
      _lastElapsed = null;
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget body = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _setTarget(0.96),
      onTapUp: widget.onTap == null ? null : (_) => _setTarget(1.0),
      onTapCancel: widget.onTap == null ? null : () => _setTarget(1.0),
      onTap: widget.onTap,
      child: Transform.scale(
        scale: _scaleSpring.value,
        child: widget.child,
      ),
    );

    if (widget.excludeSemantics) return body;
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: body,
    );
  }
}

/// Animasi masuk berurutan: fade 0 -> 1 dan naik 12 dp (380 ms decelerate).
class DashboardSectionStagger extends StatefulWidget {
  final Widget child;
  final int delayMs;
  final int playTrigger;

  const DashboardSectionStagger({
    super.key,
    required this.child,
    required this.delayMs,
    required this.playTrigger,
  });

  @override
  State<DashboardSectionStagger> createState() =>
      _DashboardSectionStaggerState();
}

class _DashboardSectionStaggerState extends State<DashboardSectionStagger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _anim = CurvedAnimation(parent: _controller, curve: Curves.decelerate);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _play();
    });
  }

  @override
  void didUpdateWidget(covariant DashboardSectionStagger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.playTrigger != oldWidget.playTrigger) {
      _play();
    }
  }

  void _play() {
    final int g = ++_gen;
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _controller.value = 1.0;
      return;
    }
    _controller.value = 0.0;
    if (widget.delayMs <= 0) {
      _controller.forward(from: 0.0);
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
        if (!mounted || g != _gen) return;
        _controller.forward(from: 0.0);
      });
    }
  }

  @override
  void dispose() {
    _gen++;
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final double v = _anim.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0.0, 12.0 * (1.0 - v)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 4.1 Header Marun edge-to-edge dengan gelombang putih 14%, logo W resmi, nama perusahaan, tombol keluar.
class DashboardMaroonHeader extends StatelessWidget {
  final String companyName;
  final VoidCallback onLogoutTap;

  const DashboardMaroonHeader({
    super.key,
    required this.companyName,
    required this.onLogoutTap,
  });

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    return ClipRect(
      child: Container(
        width: double.infinity,
        color: WahanaColors.primary,
        child: Stack(
          children: [
            // Gelombang putih dekoratif alpha 14% di sisi kanan
            const Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: CustomPaint(painter: _HeaderWavePainter()),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20.0, topInset + 10.0, 14.0, 14.0),
              child: Row(
                children: [
                  Container(
                    width: 40.0,
                    height: 40.0,
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      color: WahanaColors.white,
                      borderRadius: BorderRadius.circular(11.0),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x28000000),
                          blurRadius: 6.0,
                          offset: Offset(0.0, 2.0),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/images/logo_wahana.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(width: 12.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          WahanaStrings.appName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.72,
                            color: WahanaColors.onHero,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                        Text(
                          companyName.trim().isEmpty
                              ? WahanaStrings.tagline
                              : companyName.trim(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.0,
                            fontWeight: FontWeight.w400,
                            color: WahanaColors.onHero.withValues(alpha: 0.90),
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  // Tombol keluar (visual 36x36, area sentuh 48x48)
                  SpringPressable(
                    semanticLabel: WahanaStrings.logout,
                    onTap: onLogoutTap,
                    child: SizedBox(
                      width: 48.0,
                      height: 48.0,
                      child: Center(
                        child: Container(
                          width: 36.0,
                          height: 36.0,
                          decoration: BoxDecoration(
                            color: WahanaColors.card,
                            borderRadius: BorderRadius.circular(10.0),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x28000000),
                                blurRadius: 6.0,
                                offset: Offset(0.0, 2.0),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: const WahanaIcon(
                            WahanaIconType.logout,
                            size: 18.0,
                            color: WahanaColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderWavePainter extends CustomPainter {
  const _HeaderWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Gelombang lembut pertama (putih transparan 14% sesuai PRD 4.1)
    final Path outer = Path()
      ..moveTo(size.width * 0.56, size.height)
      ..cubicTo(
        size.width * 0.66,
        size.height * 0.68,
        size.width * 0.77,
        size.height * 0.24,
        size.width * 1.02,
        size.height * 0.20,
      )
      ..lineTo(size.width * 1.02, size.height)
      ..close();

    final Paint outerPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.white.withValues(alpha: 0.14);
    canvas.drawPath(outer, outerPaint);

    // Gelombang lembut kedua (putih transparan 22% di sudut kanan bawah header seperti image.png)
    final Path inner = Path()
      ..moveTo(size.width * 0.65, size.height)
      ..cubicTo(
        size.width * 0.76,
        size.height * 0.74,
        size.width * 0.86,
        size.height * 0.36,
        size.width * 1.02,
        size.height * 0.34,
      )
      ..lineTo(size.width * 1.02, size.height)
      ..close();

    final Paint innerPaint = Paint()
      ..isAntiAlias = true
      ..color = WahanaColors.white.withValues(alpha: 0.22);
    canvas.drawPath(inner, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _HeaderWavePainter oldDelegate) => false;
}

/// 4.2 Kartu Penjualan Hari Ini dengan 3D Flip Card (Sisi Depan: Omzet + Grafik 7 Hari, Sisi Belakang: Rincian Fisik/LA/Finpay).
class DashboardHeroSalesCard extends StatefulWidget {
  final String salesName;
  final String salesCode;
  final String clusterLabel;
  final int displayedAmount;
  final int actualAmount;
  final int qtySold;
  final List<double> chartValues;
  final List<String> chartLabels;
  final int playTrigger;
  final bool hostActive;
  final int todayFisikAmount;
  final int todayFisikCount;
  final int todayDepositLaAmount;
  final int todayDepositLaCount;
  final int todayDepositFinpayAmount;
  final int todayDepositFinpayCount;
  final int yesterdayTotalAmount;

  const DashboardHeroSalesCard({
    super.key,
    required this.salesName,
    required this.salesCode,
    required this.clusterLabel,
    required this.displayedAmount,
    required this.actualAmount,
    required this.qtySold,
    required this.chartValues,
    required this.chartLabels,
    required this.playTrigger,
    required this.hostActive,
    this.todayFisikAmount = 0,
    this.todayFisikCount = 0,
    this.todayDepositLaAmount = 0,
    this.todayDepositLaCount = 0,
    this.todayDepositFinpayAmount = 0,
    this.todayDepositFinpayCount = 0,
    this.yesterdayTotalAmount = 0,
  });

  @override
  State<DashboardHeroSalesCard> createState() => _DashboardHeroSalesCardState();
}

class _DashboardHeroSalesCardState extends State<DashboardHeroSalesCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipCtrl;
  late final Animation<double> _flipAnim;
  bool _isFlipped = false;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _flipAnim = CurvedAnimation(
      parent: _flipCtrl,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _toggleFlip() {
    HapticFeedback.selectionClick();
    setState(() => _isFlipped = !_isFlipped);
    if (_isFlipped) {
      _flipCtrl.forward();
    } else {
      _flipCtrl.reverse();
    }
  }

  BoxDecoration _heroDecoration() {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(16.0),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [WahanaColors.heroStart, WahanaColors.primaryDark],
      ),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33650D2B),
          blurRadius: 14.0,
          offset: Offset(0.0, 6.0),
        ),
      ],
    );
  }

  Widget _buildFrontFace() {
    final String formattedActual = formatDashboardRupiah(widget.actualAmount);
    return Container(
      constraints: const BoxConstraints(minHeight: 204.0),
      decoration: _heroDecoration(),
      padding: const EdgeInsets.fromLTRB(16.0, 13.0, 16.0, 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Baris 1: Nama Sales • Kode | Chip Cluster
          LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: widget.salesName,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              color: WahanaColors.onHero,
                            ),
                          ),
                          const TextSpan(
                            text: '  •  ',
                            style: TextStyle(
                              fontSize: 14.0,
                              color: WahanaColors.onHero70,
                            ),
                          ),
                          TextSpan(
                            text: widget.salesCode,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w400,
                              color: WahanaColors.onHero70,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8.0),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.40,
                      minHeight: 28.0,
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11.0,
                        vertical: 5.0,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14.0),
                        border: Border.all(
                          color: WahanaColors.logoGreenBright
                              .withValues(alpha: 0.55),
                          width: 1.0,
                        ),
                        color: WahanaColors.logoGreen.withValues(alpha: 0.22),
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6.0,
                            height: 6.0,
                            margin: const EdgeInsets.only(right: 5.0),
                            decoration: const BoxDecoration(
                              color: WahanaColors.logoGreenBright,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              widget.clusterLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: WahanaColors.onHero,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 9.0),
          Container(height: 1.0, color: WahanaColors.onHero25),
          const SizedBox(height: 9.0),
          // Baris 2: Penjualan hari ini | XX pcs terjual • Rincian ↻
          Row(
            children: [
              const Expanded(
                child: Text(
                  WahanaStrings.salesToday,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.0,
                    fontWeight: FontWeight.w400,
                    color: WahanaColors.onHero70,
                  ),
                ),
              ),
              const SizedBox(width: 6.0),
              Text(
                '${widget.qtySold} pcs',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: WahanaColors.onHero70,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 7.0),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Rincian',
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.onHero,
                      ),
                    ),
                    SizedBox(width: 3.0),
                    Icon(
                      Icons.flip_rounded,
                      size: 11.5,
                      color: WahanaColors.logoGreenBright,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 3.0),
          // Total Penjualan 30 sp tebal putih
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatDashboardRupiah(widget.displayedAmount),
              style: const TextStyle(
                fontSize: 30.0,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: WahanaColors.onHero,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 6.0),
          // Grafik 7 hari + label hari
          Semantics(
            label: 'Grafik penjualan 7 hari, hari ini $formattedActual',
            child: SalesChartView(
              values: widget.chartValues,
              dayLabels: widget.chartLabels,
              playTrigger: widget.playTrigger,
              hostActive: widget.hostActive,
              chartHeight: 54.0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackFace() {
    final int todayCombined = widget.todayFisikAmount +
        widget.todayDepositLaAmount +
        widget.todayDepositFinpayAmount;
    final int yest = widget.yesterdayTotalAmount;

    String deltaText;
    Color deltaColor;
    if (yest > 0) {
      final double pct = ((todayCombined - yest) / yest) * 100.0;
      final String sign = pct >= 0 ? '▲ +' : '▼ ';
      deltaText = '$sign${pct.toStringAsFixed(1)}%';
      deltaColor =
          pct >= 0 ? WahanaColors.logoGreenBright : const Color(0xFFFDA4AF);
    } else if (todayCombined > 0) {
      deltaText = '▲ Aktif hari ini';
      deltaColor = WahanaColors.logoGreenBright;
    } else {
      deltaText = 'Belum ada transaksi';
      deltaColor = WahanaColors.onHero70;
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 204.0),
      decoration: _heroDecoration(),
      padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9.0, vertical: 3.5),
                decoration: BoxDecoration(
                  color: WahanaColors.logoGreen.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(10.0),
                  border: Border.all(
                    color: WahanaColors.logoGreenBright.withValues(alpha: 0.5),
                  ),
                ),
                child: const Text(
                  'Rincian Penjualan Hari Ini',
                  style: TextStyle(
                    fontSize: 11.0,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.logoGreenBright,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10.0),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Grafik',
                      style: TextStyle(
                        fontSize: 10.2,
                        fontWeight: FontWeight.w600,
                        color: WahanaColors.onHero,
                      ),
                    ),
                    SizedBox(width: 3.0),
                    Icon(
                      Icons.flip_rounded,
                      size: 11.5,
                      color: WahanaColors.logoGreenBright,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9.0),
          _buildBreakdownRow(
            title: 'Penjualan Fisik',
            sub: '${widget.todayFisikCount} SO • ${widget.qtySold} pcs',
            amount: widget.todayFisikAmount,
            valColor: WahanaColors.logoGreenBright,
          ),
          const SizedBox(height: 6.0),
          _buildBreakdownRow(
            title: 'Deposit LA',
            sub: '${widget.todayDepositLaCount} transaksi',
            amount: widget.todayDepositLaAmount,
            valColor: const Color(0xFF7DD3FC),
          ),
          const SizedBox(height: 6.0),
          _buildBreakdownRow(
            title: 'Deposit Finpay',
            sub: '${widget.todayDepositFinpayCount} transaksi',
            amount: widget.todayDepositFinpayAmount,
            valColor: const Color(0xFFD8B4FE),
          ),
          const SizedBox(height: 8.0),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Dibanding kemarin',
                style: TextStyle(
                  fontSize: 11.0,
                  color: WahanaColors.onHero70,
                ),
              ),
              Text(
                deltaText,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: deltaColor,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow({
    required String title,
    required String sub,
    required int amount,
    required Color valColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11.0, vertical: 6.5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11.0),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: WahanaColors.onHero,
                  ),
                ),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 10.0,
                    color: WahanaColors.onHero70,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatDashboardRupiah(amount),
            style: TextStyle(
              fontSize: 12.8,
              fontWeight: FontWeight.w800,
              color: valColor,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String formattedActual = formatDashboardRupiah(widget.actualAmount);
    return Semantics(
      label:
          'Penjualan hari ini $formattedActual, ${widget.qtySold} pcs terjual. Ketuk untuk lihat rincian.',
      button: true,
      child: GestureDetector(
        onTap: _toggleFlip,
        child: AnimatedBuilder(
          animation: _flipAnim,
          builder: (context, _) {
            final double angle = _flipAnim.value * math.pi;
            final bool showBack = angle > (math.pi / 2.0);
            final Matrix4 transform = Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle);

            return Transform(
              alignment: Alignment.center,
              transform: transform,
              child: showBack
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.rotationY(math.pi),
                      child: _buildBackFace(),
                    )
                  : _buildFrontFace(),
            );
          },
        ),
      ),
    );
  }
}

/// 4.3 Kartu Target Hari Ini (putih bersih, cincin progres 56 dp, teks sisa target, ikon sasaran).
class DashboardTargetCard extends StatelessWidget {
  final DashboardSummary summary;
  final int playTrigger;
  final VoidCallback? onTap;

  const DashboardTargetCard({
    super.key,
    required this.summary,
    required this.playTrigger,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final int targetPjp = summary.visitTargetPjp;
    final int visited = summary.visitVisitedCount;
    final int ec = summary.visitEcCount;
    final int remaining = summary.visitRemainingCount;
    final bool hasTarget = targetPjp > 0;
    final int pct = hasTarget ? summary.visitPercent.clamp(0, 100) : 0;
    final bool reached = hasTarget && visited >= targetPjp;

    final String titleText = summary.visitIsTeam
        ? 'Kunjungan Tim Hari Ini'
        : 'Target Kunjungan Hari Ini';

    final String primaryLine;
    final String secondaryLine;
    final String semanticText;

    if (!hasTarget) {
      primaryLine = 'Belum ada jadwal PJP';
      secondaryLine = summary.visitDayLabel.isNotEmpty
          ? 'Tidak ada jadwal PJP hari ${summary.visitDayLabel}'
          : 'Tidak ada jadwal kunjungan hari ini';
      semanticText = 'Belum ada jadwal kunjungan PJP hari ini';
    } else if (reached) {
      primaryLine = 'Kunjungan Tercapai!';
      secondaryLine = '$visited/$targetPjp Outlet • $ec Kunjungan Efektif';
      semanticText =
          'Kunjungan $pct persen, $visited dari $targetPjp outlet, $ec kunjungan efektif';
    } else {
      primaryLine = '$visited / $targetPjp Outlet';
      secondaryLine = '$ec Kunjungan Efektif • Sisa $remaining Outlet';
      semanticText =
          'Kunjungan $pct persen, $visited dari $targetPjp outlet, sisa $remaining outlet';
    }

    return Semantics(
      label: semanticText,
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: WahanaColors.card,
            borderRadius: BorderRadius.circular(16.0),
            boxShadow: const [
              BoxShadow(
                color: WahanaColors.cardShadow,
                blurRadius: 10.0,
                offset: Offset(0.0, 3.0),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      titleText,
                      style: const TextStyle(
                        fontSize: 16.0,
                        fontWeight: FontWeight.w700,
                        color: WahanaColors.textPrimary,
                      ),
                    ),
                  ),
                  if (summary.visitDayLabel.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8.0,
                        vertical: 3.0,
                      ),
                      decoration: BoxDecoration(
                        color: WahanaColors.logoGreenSoft,
                        borderRadius: BorderRadius.circular(8.0),
                      ),
                      child: Text(
                        summary.visitDayLabel,
                        style: const TextStyle(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w700,
                          color: WahanaColors.logoGreenDark,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10.0),
              Row(
                children: [
                  TargetRingView(
                    targetPercent: pct,
                    playTrigger: playTrigger,
                    size: 58.0,
                    strokeWidth: 6.5,
                  ),
                  Container(
                    width: 1.0,
                    height: 36.0,
                    margin: const EdgeInsets.symmetric(horizontal: 16.0),
                    color: WahanaColors.textSecondary.withValues(alpha: 0.25),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          primaryLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17.0,
                            fontWeight: FontWeight.w700,
                            color: reached
                                ? WahanaColors.logoGreenDark
                                : WahanaColors.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2.0),
                        Text(
                          secondaryLine,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w500,
                            color: WahanaColors.textSecondary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6.0),
                  Icon(
                    onTap != null
                        ? Icons.chevron_right_rounded
                        : Icons.flag_outlined,
                    size: 22.0,
                    color: WahanaColors.textSecondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4.4 Banner Peringatan Stok Menipis & Info (gaya image.png + animasi slide otomatis 3.5 detik).
class DashboardLowStockBanner extends StatefulWidget {
  final List<LowStockItem> items;
  final List<ActiveProgramBannerItem> activePrograms;
  final int playTrigger;
  final bool hostActive;
  final VoidCallback onTap;
  final VoidCallback? onProgramTap;

  const DashboardLowStockBanner({
    super.key,
    required this.items,
    this.activePrograms = const [],
    required this.playTrigger,
    this.hostActive = true,
    required this.onTap,
    this.onProgramTap,
  });

  @override
  State<DashboardLowStockBanner> createState() =>
      _DashboardLowStockBannerState();
}

class _BannerSlideData {
  final String title;
  final String subtitle;
  final WahanaIconType icon;
  final bool isProgram;

  const _BannerSlideData({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.isProgram = false,
  });
}

class _DashboardLowStockBannerState extends State<DashboardLowStockBanner>
    with TickerProviderStateMixin {
  static const Cubic _slideEase = Cubic(0.25, 0.1, 0.25, 1.0);

  late final AnimationController _tiltController;
  late final AnimationController _slideController;
  late final Animation<double> _slideAnim;
  Timer? _flipTimer;
  int _currentIndex = 0;
  int _previousIndex = 0;

  List<_BannerSlideData> _buildSlides() {
    final List<_BannerSlideData> slides = <_BannerSlideData>[];

    // 1. Slide Program Event Aktif sesuai Cluster / TAP sales (prioritas pertama agar langsung terlihat)
    for (final ActiveProgramBannerItem prog in widget.activePrograms) {
      final parts = <String>[
        if (prog.code.isNotEmpty) prog.code,
        if (prog.itemNamesPreview.isNotEmpty)
          prog.itemNamesPreview
        else if (prog.description.trim().isNotEmpty)
          prog.description.trim(),
        if (prog.endDate != null && prog.endDate!.isNotEmpty)
          's/d ${prog.endDate}',
      ];
      slides.add(
        _BannerSlideData(
          title: 'Program: ${prog.name}',
          subtitle: parts.isNotEmpty
              ? parts.join(' • ')
              : 'Aktif di wilayah Anda, pilih saat buat SO',
          icon: WahanaIconType.voucher,
          isProgram: true,
        ),
      );
    }

    // 2. Slide Peringatan Stok Menipis (hanya jika benar-benar ada stok menipis)
    if (widget.items.isNotEmpty) {
      if (widget.items.length == 1) {
        final LowStockItem first = widget.items.first;
        slides.add(
          _BannerSlideData(
            title: 'Stok ${first.type.toLowerCase()} menipis',
            subtitle: 'Sisa ${first.qty} pcs, segera minta tambahan',
            icon: WahanaIconType.packageBox,
          ),
        );
      } else {
        slides.add(
          _BannerSlideData(
            title: 'Stok menipis di ${widget.items.length} produk',
            subtitle: widget.items
                .take(3)
                .map((e) => '${e.type} ${e.qty}')
                .join(', '),
            icon: WahanaIconType.packageBox,
          ),
        );
      }
    }

    // 3. Fallback bila tidak ada program aktif maupun stok menipis
    if (slides.isEmpty) {
      slides.add(
        const _BannerSlideData(
          title: 'Stok gudang dalam kondisi aman',
          subtitle: 'Ketuk untuk cek rincian stok gudang Anda',
          icon: WahanaIconType.packageBox,
        ),
      );
    }

    return slides;
  }

  @override
  void initState() {
    super.initState();
    _tiltController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: 1.0,
    );
    _slideAnim = CurvedAnimation(parent: _slideController, curve: _slideEase);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _playTilt();
      _syncTimer();
    });
  }

  @override
  void didUpdateWidget(covariant DashboardLowStockBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int len = _buildSlides().length;
    if (_currentIndex >= len) _currentIndex = 0;
    if (_previousIndex >= len) _previousIndex = 0;

    if (widget.playTrigger != oldWidget.playTrigger) {
      _playTilt();
    }
    if (widget.hostActive != oldWidget.hostActive ||
        widget.items.length != oldWidget.items.length ||
        widget.activePrograms.length != oldWidget.activePrograms.length) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    _flipTimer?.cancel();
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.hostActive && !disableAnimations && _buildSlides().length > 1) {
      _flipTimer = Timer.periodic(
        const Duration(milliseconds: 3500),
        (_) => _advanceSlide(),
      );
    }
  }

  void _advanceSlide() {
    if (!mounted) return;
    final List<_BannerSlideData> slides = _buildSlides();
    if (slides.length <= 1) return;
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    setState(() {
      _previousIndex = _currentIndex;
      _currentIndex = (_currentIndex + 1) % slides.length;
    });
    if (disableAnimations) {
      _slideController.value = 1.0;
    } else {
      _slideController.forward(from: 0.0);
      _playTilt();
    }
  }

  void _playTilt() {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations) {
      _tiltController.value = 1.0;
    } else {
      _tiltController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _flipTimer?.cancel();
    _tiltController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Widget _buildSlideBody(_BannerSlideData slide) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(width: 12.0),
        AnimatedBuilder(
          animation: _tiltController,
          builder: (context, child) {
            final double angle = math.sin(
                  _tiltController.value * math.pi * 2.0,
                ) *
                (6.0 * math.pi / 180.0);
            return Transform.rotate(angle: angle, child: child);
          },
          child: WahanaIcon(
            slide.icon,
            size: 24.0,
            color: slide.isProgram
                ? WahanaColors.logoGreenDark
                : WahanaColors.primary,
          ),
        ),
        const SizedBox(width: 11.0),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                slide.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: slide.isProgram
                      ? WahanaColors.logoGreenDark
                      : WahanaColors.primary,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 1.5),
              Text(
                slide.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.0,
                  fontWeight: FontWeight.w400,
                  color: WahanaColors.textSecondary,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<_BannerSlideData> slides = _buildSlides();
    final _BannerSlideData current = slides[_currentIndex % slides.length];
    final _BannerSlideData prev = slides[_previousIndex % slides.length];

    return SpringPressable(
      semanticLabel: '${current.title}. ${current.subtitle}',
      onTap: (current.isProgram && widget.onProgramTap != null)
          ? widget.onProgramTap!
          : widget.onTap,
      child: Container(
        height: 54.0,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.0),
          boxShadow: const [
            BoxShadow(
              color: Color(0x148A1538),
              blurRadius: 8.0,
              offset: Offset(0.0, 2.0),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12.0),
          child: Container(
            decoration: const BoxDecoration(
              color: WahanaColors.bannerBg,
              border: Border(
                left: BorderSide(color: WahanaColors.primary, width: 4.5),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: ClipRect(
                    child: AnimatedBuilder(
                      animation: _slideAnim,
                      builder: (context, _) {
                        final double k = _slideAnim.value;
                        if (k >= 0.999) {
                          return _buildSlideBody(current);
                        }
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: FractionalTranslation(
                                translation: Offset(-k, 0.0),
                                child: Opacity(
                                  opacity: (1.0 - k).clamp(0.0, 1.0),
                                  child: _buildSlideBody(prev),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: FractionalTranslation(
                                translation: Offset(1.0 - k, 0.0),
                                child: Opacity(
                                  opacity: k.clamp(0.0, 1.0),
                                  child: _buildSlideBody(current),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 12.0, left: 6.0),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 22.0,
                    color: WahanaColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 4.6 Baris Transaksi Terakhir (kartu putih radius 14 dp, ikon dokumen, ringkasan, nominal).
class DashboardRecentTransactionTile extends StatelessWidget {
  final RecentTransactionItem item;
  final VoidCallback? onTap;

  const DashboardRecentTransactionTile({
    super.key,
    required this.item,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String formattedAmount = formatDashboardRupiah(item.amount);
    final Widget card = Container(
        constraints: const BoxConstraints(minHeight: 54.0),
        decoration: BoxDecoration(
          color: WahanaColors.card,
          borderRadius: BorderRadius.circular(14.0),
          boxShadow: const [
            BoxShadow(
              color: WahanaColors.cardShadow,
              blurRadius: 8.0,
              offset: Offset(0.0, 2.0),
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 9.0),
        child: Row(
          children: [
            ExcludeSemantics(
              child: Container(
                width: 34.0,
                height: 34.0,
                decoration: BoxDecoration(
                  color: WahanaColors.bannerBg,
                  borderRadius: BorderRadius.circular(8.0),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 18.0,
                  color: WahanaColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 12.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    item.formattedSummary,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w500,
                      color: WahanaColors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2.0),
                  Text(
                    '${item.paymentMethod} • ${item.time}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.0,
                      fontWeight: FontWeight.w400,
                      color: WahanaColors.textSecondary,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10.0),
            Text(
              formattedAmount,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: WahanaColors.primary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );

    if (onTap == null) {
      return card;
    }

    return SpringPressable(
      semanticLabel:
          '${item.formattedSummary}, ${item.paymentMethod} pukul ${item.time}, $formattedAmount',
      onTap: onTap!,
      child: card,
    );
  }
}

/// Kerangka loading khusus Dashboard (header & tab bar tetap tampil normal).
class DashboardHomeSkeleton extends StatefulWidget {
  const DashboardHomeSkeleton({super.key});

  @override
  State<DashboardHomeSkeleton> createState() => _DashboardHomeSkeletonState();
}

class _DashboardHomeSkeletonState extends State<DashboardHomeSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shimmer,
      builder: (context, _) {
        final double t = _shimmer.value;
        final Color heroBar =
            WahanaColors.white.withValues(alpha: 0.12 + 0.08 * t);
        final Color lightBar = Color.lerp(
          const Color(0xFFE6EAF2),
          const Color(0xFFF1F3F8),
          t,
        )!;

        return Padding(
          padding: const EdgeInsets.fromLTRB(18.0, 12.0, 18.0, 0.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Skeleton Kartu Penjualan Marun
              Container(
                height: 185.0,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16.0),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [WahanaColors.heroStart, WahanaColors.primaryDark],
                  ),
                ),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _skBar(140.0, 14.0, heroBar),
                        _skBar(84.0, 24.0, heroBar, radius: 12.0),
                      ],
                    ),
                    const SizedBox(height: 18.0),
                    _skBar(110.0, 12.0, heroBar),
                    const SizedBox(height: 8.0),
                    _skBar(180.0, 28.0, heroBar),
                    const Spacer(),
                    _skBar(double.infinity, 44.0, heroBar, radius: 10.0),
                  ],
                ),
              ),
              const SizedBox(height: 10.0),
              // Skeleton Kartu Target
              Container(
                height: 98.0,
                decoration: BoxDecoration(
                  color: WahanaColors.card,
                  borderRadius: BorderRadius.circular(16.0),
                  boxShadow: const [
                    BoxShadow(
                      color: WahanaColors.cardShadow,
                      blurRadius: 10.0,
                      offset: Offset(0.0, 3.0),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(14.0),
                child: Row(
                  children: [
                    _skBar(56.0, 56.0, lightBar, radius: 28.0),
                    const SizedBox(width: 16.0),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _skBar(150.0, 16.0, lightBar),
                          const SizedBox(height: 8.0),
                          _skBar(110.0, 12.0, lightBar),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16.0),
              _skBar(70.0, 18.0, lightBar),
              const SizedBox(height: 10.0),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 8.0,
                mainAxisSpacing: 8.0,
                childAspectRatio: 1.05,
                children: List<Widget>.generate(
                  8,
                  (_) => Container(
                    decoration: BoxDecoration(
                      color: WahanaColors.card,
                      borderRadius: BorderRadius.circular(14.0),
                    ),
                    padding: const EdgeInsets.all(10.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _skBar(28.0, 28.0, lightBar, radius: 8.0),
                        const SizedBox(height: 6.0),
                        _skBar(42.0, 9.0, lightBar),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16.0),
              _skBar(140.0, 18.0, lightBar),
              const SizedBox(height: 10.0),
              for (int i = 0; i < 2; i++) ...[
                Container(
                  height: 54.0,
                  decoration: BoxDecoration(
                    color: WahanaColors.card,
                    borderRadius: BorderRadius.circular(14.0),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14.0),
                  child: Row(
                    children: [
                      _skBar(32.0, 32.0, lightBar, radius: 8.0),
                      const SizedBox(width: 12.0),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _skBar(130.0, 13.0, lightBar),
                            const SizedBox(height: 5.0),
                            _skBar(80.0, 10.0, lightBar),
                          ],
                        ),
                      ),
                      _skBar(68.0, 14.0, lightBar),
                    ],
                  ),
                ),
                const SizedBox(height: 8.0),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _skBar(double w, double h, Color color, {double radius = 6.0}) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
