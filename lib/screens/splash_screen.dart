import 'package:flutter/material.dart';

import '../api/session_manager.dart';
import '../config/app_version.dart';
import '../theme/wahana_colors.dart';
import '../widgets/force_update_dialog.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';

/// Splash "Velocity Slash" Velo Force:
/// 1) Tiga bilah huruf W (merah, merah, hijau) menebas masuk satu per satu
/// 2) Dua garis kecepatan tipis melintas
/// 3) Judul "Velo Force" muncul per huruf, lalu tagline perusahaan
/// 4) Progress bar tipis merah->hijau, lalu navigasi otomatis sesuai sesi login.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const double _timelineSpanMs = 2700.0;
  static const int _playbackDurationMs = 2900;

  static const Curve _easeOut = Cubic(0.0, 0.0, 0.58, 1.0);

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

    // Cek Force Update APK sebelum masuk Login / Dashboard
    final bool canProceed = await ForceUpdateDialog.showIfNeeded(context);
    if (!mounted || !canProceed) return;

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

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WahanaColors.bg,
      body: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final double t = _controller.value * _timelineSpanMs;

          final double tagK = _easeOut.transform(_progress(t, 1650.0, 600.0));
          final double barK = Curves.easeInOut.transform(
            _progress(t, 300.0, 2300.0),
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              // Garis kecepatan tipis melintas
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _StreakPainter(timeMs: t)),
                ),
              ),

              SafeArea(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 150.0,
                        height: 150.0 * 220.0 / 410.0,
                        child: CustomPaint(painter: _SlashLogoPainter(timeMs: t)),
                      ),
                      const SizedBox(height: 22.0),
                      _StaggerTitleText(
                        text: WahanaStrings.splashTitle,
                        timeMs: t,
                        curve: _easeOut,
                      ),
                      const SizedBox(height: 8.0),
                      Opacity(
                        opacity: (tagK * 0.85).clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0.0, (1.0 - tagK) * 10.0),
                          child: const Text(
                            'PT. WAHANA PUTRA YUDHA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.0,
                              letterSpacing: 2.0,
                              color: WahanaColors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Progress bar tipis merah -> hijau + teks versi kecil di bawah
              Positioned(
                left: 56.0,
                right: 56.0,
                bottom: MediaQuery.of(context).padding.bottom + 24.0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3.0),
                      child: Container(
                        height: 3.0,
                        color: const Color(0x33687386),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: barK,
                          child: Container(
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFFD41F1A), Color(0xFF6CB33F)],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12.0),
                    Text(
                      AppVersion.shortLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.8,
                        color: WahanaColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Tiga bilah huruf W yang menebas masuk (offset dari kiri-atas + sedikit overshoot).
class _SlashLogoPainter extends CustomPainter {
  final double timeMs;

  const _SlashLogoPainter({required this.timeMs});

  static const List<double> _startMs = [150.0, 320.0, 500.0];
  static const double _slashMs = 550.0;

  static const List<List<Offset>> _polys = [
    [Offset(5, 5), Offset(100, 5), Offset(170, 210), Offset(65, 210)],
    [Offset(140, 5), Offset(235, 5), Offset(300, 210), Offset(195, 210)],
    [
      Offset(270, 75),
      Offset(315, 5),
      Offset(385, 5),
      Offset(400, 30),
      Offset(310, 180),
    ],
  ];
  static const List<Color> _colors = [
    Color(0xFFD41F1A),
    Color(0xFFD41F1A),
    Color(0xFF6CB33F),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final double scale = size.width / 410.0;

    for (int i = 0; i < _polys.length; i++) {
      final double p =
          ((timeMs - _startMs[i]) / _slashMs).clamp(0.0, 1.0).toDouble();
      if (p <= 0.0) continue;

      final double k = Curves.easeOutBack.transform(p);
      final double dx = (1.0 - k) * -60.0;
      final double dy = (1.0 - k) * -30.0;
      final double alpha = (p * 1.8).clamp(0.0, 1.0).toDouble();

      final Path path = Path();
      final pts = _polys[i];
      path.moveTo(pts[0].dx * scale + dx, pts[0].dy * scale + dy);
      for (int j = 1; j < pts.length; j++) {
        path.lineTo(pts[j].dx * scale + dx, pts[j].dy * scale + dy);
      }
      path.close();

      canvas.drawPath(
        path,
        Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.fill
          ..color = _colors[i].withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SlashLogoPainter oldDelegate) =>
      oldDelegate.timeMs != timeMs;
}

/// Dua garis kecepatan tipis yang melintas horizontal saat bilah W masuk.
class _StreakPainter extends CustomPainter {
  final double timeMs;

  const _StreakPainter({required this.timeMs});

  @override
  void paint(Canvas canvas, Size size) {
    _drawStreak(canvas, size, size.height * 0.42, 100.0, 700.0);
    _drawStreak(canvas, size, size.height * 0.47, 300.0, 700.0);
  }

  void _drawStreak(
    Canvas canvas,
    Size size,
    double y,
    double startMs,
    double durMs,
  ) {
    final double p = ((timeMs - startMs) / durMs).clamp(0.0, 1.0).toDouble();
    if (p <= 0.0 || p >= 1.0) return;

    const double len = 110.0;
    final double x = -len + (size.width + len) * Curves.easeOut.transform(p);
    final double alpha = (p < 0.3 ? p / 0.3 : (1.0 - p) / 0.7).clamp(0.0, 1.0);

    final Rect rect = Rect.fromLTWH(x, y, len, 2.0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0x00D41F1A),
            Color.fromRGBO(212, 31, 26, 0.55 * alpha),
            const Color(0x00D41F1A),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _StreakPainter oldDelegate) =>
      oldDelegate.timeMs != timeMs;
}

class _StaggerTitleText extends StatelessWidget {
  static const double _startBaseMs = 1000.0;
  static const double _stepPerCharMs = 60.0;
  static const double _charDurationMs = 450.0;

  final String text;
  final double timeMs;
  final Curve curve;

  const _StaggerTitleText({
    required this.text,
    required this.timeMs,
    required this.curve,
  });

  @override
  Widget build(BuildContext context) {
    const TextStyle style = TextStyle(
      fontSize: 28.0,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.6,
      color: WahanaColors.ink,
    );

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List<Widget>.generate(text.length, (i) {
            final String ch = text[i] == ' ' ? '\u00A0' : text[i];
            final double start = _startBaseMs + _stepPerCharMs * i;
            final double rawP =
                ((timeMs - start) / _charDurationMs).clamp(0.0, 1.0);
            final double k = curve.transform(rawP);

            return Opacity(
              opacity: k.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0.0, (1.0 - k) * 12.0),
                child: Text(ch, style: style),
              ),
            );
          }),
        ),
      ),
    );
  }
}
