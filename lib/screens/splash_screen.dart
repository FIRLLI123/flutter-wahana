import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../api/session_manager.dart';
import '../theme/wahana_colors.dart';
import '../widgets/neu_box.dart';
import '../widgets/wahana_icons.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

/// Port 1:1 dari SplashActivity.java & activity_splash.xml:
/// - Timeline 0..3.600 ms (diputar 4.200 ms):
///   1) Tiga kartu produk (Perdana, Voucher, Orbit) terbang melengkung, berjajar, menyatu ke tengah
///   2) Berubah menjadi Logo timbul + kilau miring 100°
///   3) Judul "WAHANA POS" muncul per huruf (stagger 60 ms/huruf)
///   4) Tagline & teks loading muncul halus, lalu navigasi otomatis sesuai sesi SharedPreferences.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const double _timelineSpanMs = 3600.0;
  static const int _playbackDurationMs = 4200;

  static const List<double> _cardDelayMs = [0.0, 120.0, 240.0];
  static const List<double> _cardStartXDp = [-220.0, 0.0, 220.0];
  static const List<double> _cardStartYDp = [-160.0, 220.0, -160.0];
  static const List<double> _cardRowXDp = [-76.0, 0.0, 76.0];
  static const List<WahanaIconType> _cardIcons = [
    WahanaIconType.perdana,
    WahanaIconType.voucher,
    WahanaIconType.orbit,
  ];

  static const Cubic _easeInOut = Cubic(0.42, 0.0, 0.58, 1.0);
  static const Cubic _ease = Cubic(0.25, 0.1, 0.25, 1.0);
  static const Cubic _easeOut = Cubic(0.0, 0.0, 0.58, 1.0);

  late final AnimationController _controller;
  bool _navigated = false;
  bool _checkedReducedMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _playbackDurationMs),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _navigateToNextScreen();
        }
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedReducedMotion) {
      _checkedReducedMotion = true;
      final bool disableAnimations =
          MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (disableAnimations) {
        _controller.value = 1.0;
        Future<void>.delayed(
          const Duration(milliseconds: 1000),
          _navigateToNextScreen,
        );
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  Future<void> _navigateToNextScreen() async {
    if (_navigated || !mounted) return;
    _navigated = true;

    final bool loggedIn = await SessionManager.isLoggedIn();
    if (!mounted) return;

    final Widget target =
        loggedIn ? const DashboardScreen() : const LoginScreen();

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => target,
        transitionsBuilder: (_, animation, __, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  static double _progress(double t, double start, double duration) {
    if (duration <= 0.0) return t >= start ? 1.0 : 0.0;
    return ((t - start) / duration).clamp(0.0, 1.0);
  }

  static double _lerp(double a, double b, double k) => a + (b - a) * k;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ukuran kartu permukaan 64x84 + gutter 11 = 86x106 dp
    // Ukuran logo permukaan 124x124 + gutter 20 = 164x164 dp
    const double cardTotalW = 64.0 + 11.0 * 2;
    const double cardTotalH = 84.0 + 11.0 * 2;
    const double logoTotal = 124.0 + 20.0 * 2;
    const double riseOffsetDp = 16.0;

    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: constraints.maxWidth,
                  minHeight: constraints.maxHeight,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        final double t = _controller.value * _timelineSpanMs;

                        // Logo timeline (1584 -> 1936 -> 2200 ms)
                        double logoScale;
                        double logoAlpha;
                        double logoShadow;
                        if (t <= 1584.0) {
                          logoScale = 0.3;
                          logoAlpha = 0.0;
                          logoShadow = 0.0;
                        } else {
                          logoShadow =
                              _ease.transform(_progress(t, 1584.0, 616.0));
                          if (t <= 1936.0) {
                            final double k =
                                _ease.transform(_progress(t, 1584.0, 352.0));
                            logoScale = _lerp(0.3, 1.08, k);
                            logoAlpha = _lerp(0.0, 1.0, k);
                          } else if (t < 2200.0) {
                            final double k =
                                _ease.transform(_progress(t, 1936.0, 264.0));
                            logoScale = _lerp(1.08, 1.0, k);
                            logoAlpha = 1.0;
                          } else {
                            logoScale = 1.0;
                            logoAlpha = 1.0;
                          }
                        }

                        final bool shimmerActive = t > 2400.0 && t < 3400.0;
                        final double shimmerK = shimmerActive
                            ? _easeInOut.transform(_progress(t, 2400.0, 1000.0))
                            : 0.0;

                        final double tagK =
                            _easeOut.transform(_progress(t, 2500.0, 600.0));
                        final double loadK =
                            _easeOut.transform(_progress(t, 2400.0, 500.0));

                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                          SizedBox(
                            width: 230.0,
                            height: 130.0,
                            child: Stack(
                              clipBehavior: Clip.none,
                              alignment: Alignment.center,
                              children: [
                                for (int i = 0; i < 3; i++)
                                  _buildAnimatedCard(
                                    index: i,
                                    t: t,
                                    width: cardTotalW,
                                    height: cardTotalH,
                                  ),
                                Opacity(
                                  opacity: logoAlpha.clamp(0.0, 1.0),
                                  child: Transform.scale(
                                    scale: logoScale,
                                    child: SizedBox(
                                      width: logoTotal,
                                      height: logoTotal,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          NeuBox(
                                            style: NeuStyle.gradientLogo,
                                            radius: 40.0,
                                            width: logoTotal,
                                            height: logoTotal,
                                            shadowProgress: logoShadow,
                                            alignment: Alignment.center,
                                            child: const WahanaIcon(
                                              WahanaIconType.logo,
                                              size: 64.0,
                                              color: WahanaColors.white,
                                            ),
                                          ),
                                          if (shimmerActive)
                                            SizedBox(
                                              width: 124.0,
                                              height: 124.0,
                                              child: CustomPaint(
                                                painter: _LogoShimmerPainter(
                                                  progressK: shimmerK,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 26.0),
                          _StaggerTitleText(
                            text: WahanaStrings.splashTitle,
                            timeMs: t,
                            riseOffset: riseOffsetDp,
                            curve: _easeOut,
                          ),
                          const SizedBox(height: 4.0),
                          Opacity(
                            opacity: tagK.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(0.0, (1.0 - tagK) * riseOffsetDp),
                              child: const Text(
                                WahanaStrings.splashTagline,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.textSecondary,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 34.0),
                          Opacity(
                            opacity: loadK.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(0.0, (1.0 - loadK) * riseOffsetDp),
                              child: const Text(
                                WahanaStrings.splashLoading,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 12.0,
                                  color: WahanaColors.textSecondary,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildAnimatedCard({
    required int index,
    required double t,
    required double width,
    required double height,
  }) {
    final double u = t - _cardDelayMs[index];
    double tx;
    double ty;
    double rotDeg;
    double scale;
    double alpha;

    if (u <= 0.0) {
      tx = _cardStartXDp[index];
      ty = _cardStartYDp[index];
      rotDeg = -25.0;
      scale = 0.6;
      alpha = 0.0;
    } else if (u <= 660.0) {
      final double k = _easeInOut.transform(_progress(u, 0.0, 660.0));
      tx = _lerp(_cardStartXDp[index], _cardRowXDp[index], k);
      ty = _lerp(_cardStartYDp[index], 0.0, k);
      rotDeg = _lerp(-25.0, 0.0, k);
      scale = _lerp(0.6, 1.0, k);
      alpha = _lerp(0.0, 1.0, k);
    } else if (u <= 1210.0) {
      tx = _cardRowXDp[index];
      ty = 0.0;
      rotDeg = 0.0;
      scale = 1.0;
      alpha = 1.0;
    } else if (u <= 1716.0) {
      final double k = _easeInOut.transform(_progress(u, 1210.0, 506.0));
      tx = _lerp(_cardRowXDp[index], 0.0, k);
      ty = 0.0;
      rotDeg = 0.0;
      scale = _lerp(1.0, 0.7, k);
      alpha = 1.0;
    } else if (u < 2200.0) {
      final double k = _easeInOut.transform(_progress(u, 1716.0, 484.0));
      tx = 0.0;
      ty = 0.0;
      rotDeg = 0.0;
      scale = _lerp(0.7, 0.4, k);
      alpha = _lerp(1.0, 0.0, k);
    } else {
      tx = 0.0;
      ty = 0.0;
      rotDeg = 0.0;
      scale = 0.4;
      alpha = 0.0;
    }

    if (alpha <= 0.002) {
      return const SizedBox.shrink();
    }

    return Opacity(
      opacity: alpha.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(tx, ty),
        child: Transform.rotate(
          angle: rotDeg * math.pi / 180.0,
          child: Transform.scale(
            scale: scale,
            child: NeuBox(
              style: NeuStyle.gradient,
              radius: 16.0,
              width: width,
              height: height,
              alignment: Alignment.center,
              child: WahanaIcon(
                _cardIcons[index],
                size: 30.0,
                color: WahanaColors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StaggerTitleText extends StatelessWidget {
  static const double _startBaseMs = 1900.0;
  static const double _stepPerCharMs = 60.0;
  static const double _charDurationMs = 500.0;

  final String text;
  final double timeMs;
  final double riseOffset;
  final Curve curve;

  const _StaggerTitleText({
    required this.text,
    required this.timeMs,
    required this.riseOffset,
    required this.curve,
  });

  @override
  Widget build(BuildContext context) {
    const TextStyle style = TextStyle(
      fontSize: 26.0,
      fontWeight: FontWeight.w500,
      letterSpacing: 26.0 * 0.08,
      color: WahanaColors.ink,
    );

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(text.length, (i) {
            final String ch = text[i];
            final double start = _startBaseMs + _stepPerCharMs * i;
            final double rawP =
                ((timeMs - start) / _charDurationMs).clamp(0.0, 1.0);
            final double k = curve.transform(rawP);

            return Opacity(
              opacity: k.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0.0, (1.0 - k) * riseOffset),
                child: Text(ch, style: style),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _LogoShimmerPainter extends CustomPainter {
  final double progressK;

  const _LogoShimmerPainter({required this.progressK});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final Rect bounds = Offset.zero & size;
    final RRect clipRRect =
        RRect.fromRectAndRadius(bounds, const Radius.circular(40.0));

    final double bandW = 0.40 * size.width;
    const double rad = 10.0 * math.pi / 180.0;
    final double endX = bandW * math.cos(rad);
    final double endY = bandW * math.sin(rad);
    final double tx = (-0.60 + 1.90 * progressK) * size.width;

    final Paint paint = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: const [
          Color(0x00FFFFFF),
          Color(0x99FFFFFF),
          Color(0x00FFFFFF),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromLTWH(tx, 0.0, endX, endY == 0 ? 1.0 : endY));

    canvas.save();
    canvas.clipRRect(clipRRect);
    canvas.drawRect(bounds, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoShimmerPainter oldDelegate) {
    return oldDelegate.progressK != progressK;
  }
}
