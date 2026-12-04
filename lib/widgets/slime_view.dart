import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

enum SlimeMode {
  idle,
  user,
  pass,
  error,
  success,
}

class SlimeController extends ChangeNotifier {
  SlimeMode _mode = SlimeMode.idle;
  SlimeMode _baseMode = SlimeMode.idle;
  bool _peek = false;
  bool _hasTarget = false;
  Offset _targetGlobal = Offset.zero;
  double _lastTypeTimeS = -100.0;
  int _pokeSignal = 0;
  int _modeChangeSignal = 0;
  int _typingPulseSignal = 0;

  SlimeMode get mode => _mode;
  SlimeMode get baseMode => _baseMode;
  bool get peek => _peek;
  bool get hasTarget => _hasTarget;
  Offset get targetGlobal => _targetGlobal;
  double get lastTypeTimeS => _lastTypeTimeS;
  int get pokeSignal => _pokeSignal;
  int get modeChangeSignal => _modeChangeSignal;
  int get typingPulseSignal => _typingPulseSignal;

  void setMode(SlimeMode newMode) {
    if (_mode == newMode) return;
    _mode = newMode;
    _modeChangeSignal++;
    notifyListeners();
  }

  void setBaseMode(SlimeMode base) {
    _baseMode = base;
  }

  void setPeek(bool value) {
    if (_peek == value) return;
    _peek = value;
    notifyListeners();
  }

  void markTyping(double nowSeconds) {
    _lastTypeTimeS = nowSeconds;
    _typingPulseSignal++;
    notifyListeners();
  }

  void poke() {
    _pokeSignal++;
    notifyListeners();
  }

  void lookAtGlobal(Offset globalPosition) {
    _hasTarget = true;
    _targetGlobal = globalPosition;
  }

  void forceResetModeToBase() {
    _mode = _baseMode;
  }
}

/// Port 1:1 dari SlimeView.java:
/// Maskot jelly maroon 84 titik, lirikan mata mengikuti sentuhan & kursor teks,
/// tangan menutup mata saat ketik password + intip (peek), goyang error + keringat,
/// dan lompat selebrasi + 54 partikel confetti & bintang saat login sukses.
class SlimeView extends StatefulWidget {
  final SlimeController controller;

  const SlimeView({
    super.key,
    required this.controller,
  });

  @override
  State<SlimeView> createState() => _SlimeViewState();
}

class _SlimeViewState extends State<SlimeView>
    with SingleTickerProviderStateMixin {
  static const double _b = 80.0;
  static const double _fb = 0.30;
  static const double _h = _b * (1.0 + _fb);
  static const double _eyeY = -_h * 0.54;
  static const double _viewHDp = 184.0;
  static const double _bottomPadDp = 16.0;
  static const int _maxP = 64;
  static const int _pRect = 0;
  static const int _pStar = 1;
  static const double _tau = math.pi * 2.0;

  static const List<Color> _confettiColors = [
    Color(0xFFA0243C),
    Color(0xFFEE3124),
    Color(0xFFFF8FA3),
    Color(0xFF7A1730),
    Color(0xFFD62B38),
    Color(0xFFFFC2CC),
  ];

  final GlobalKey _boxKey = GlobalKey();
  final math.Random _rnd = math.Random();
  final Stopwatch _clock = Stopwatch();
  late final Ticker _ticker;

  double _lastNowS = 0.0;
  double _modeStartS = 0.0;
  double _st = 0.0;
  double _sv = 0.0;
  double _lx = 0.0;
  double _ly = 0.0;
  double _arms = 0.0;
  double _peekV = 0.0;
  double _userPeek = 0.0;
  double _moodErr = 0.0;
  double _moodOk = 0.0;
  double _shakeX = 0.0;
  double _tilt = 0.0;
  double _jumpY = 0.0;
  double _jst = 0.0;
  double _nextBlinkS = 2.5;
  double _blinkStartS = -100.0;

  int _handledModeSignal = 0;
  int _handledPokeSignal = 0;
  int _handledTypingSignal = 0;

  final List<double> _px = List<double>.filled(_maxP, 0.0);
  final List<double> _py = List<double>.filled(_maxP, 0.0);
  final List<double> _pvx = List<double>.filled(_maxP, 0.0);
  final List<double> _pvy = List<double>.filled(_maxP, 0.0);
  final List<double> _prot = List<double>.filled(_maxP, 0.0);
  final List<double> _pvr = List<double>.filled(_maxP, 0.0);
  final List<double> _psz = List<double>.filled(_maxP, 0.0);
  final List<double> _plife = List<double>.filled(_maxP, 0.0);
  final List<double> _pmax = List<double>.filled(_maxP, 1.0);
  final List<double> _pgrav = List<double>.filled(_maxP, 0.0);
  final List<Color> _pcol = List<Color>.filled(_maxP, Colors.transparent);
  final List<int> _ptype = List<int>.filled(_maxP, 0);

  double get currentSeconds => _clock.elapsedMicroseconds / 1000000.0;

  @override
  void initState() {
    super.initState();
    _clock.start();
    _modeStartS = 0.0;
    _nextBlinkS = 2.5;
    widget.controller.addListener(_onControllerNotification);
    _ticker = createTicker(_onTick)..start();
  }

  void _onControllerNotification() {
    final double nowS = currentSeconds;
    if (_handledPokeSignal != widget.controller.pokeSignal) {
      _handledPokeSignal = widget.controller.pokeSignal;
      _sv -= 3.0;
    }
    if (_handledTypingSignal != widget.controller.typingPulseSignal) {
      _handledTypingSignal = widget.controller.typingPulseSignal;
      // Denyut kecil antusias ("kepo") setiap huruf diketik di kolom Email
      if (widget.controller.mode == SlimeMode.user) {
        _sv = (_sv + 1.15).clamp(-6.0, 5.0);
      }
    }
    if (_handledModeSignal != widget.controller.modeChangeSignal) {
      _handledModeSignal = widget.controller.modeChangeSignal;
      _applyModeImpulse(widget.controller.mode, nowS);
    }
  }

  void _applyModeImpulse(SlimeMode m, double nowS) {
    _modeStartS = nowS;
    if (m == SlimeMode.user) {
      _sv += 3.2;
    } else if (m == SlimeMode.pass) {
      _sv -= 2.6;
    } else if (m == SlimeMode.error) {
      _sv -= 5.0;
    } else if (m == SlimeMode.success) {
      _burst();
    }
  }

  void _spawn(
    int type,
    double x,
    double y,
    double vx,
    double vy,
    double grav,
    double size,
    Color color,
    double life,
    double vr,
  ) {
    for (int i = 0; i < _maxP; i++) {
      if (_plife[i] <= 0.0) {
        _ptype[i] = type;
        _px[i] = x;
        _py[i] = y;
        _pvx[i] = vx;
        _pvy[i] = vy;
        _pgrav[i] = grav;
        _psz[i] = size;
        _pcol[i] = color;
        _plife[i] = life;
        _pmax[i] = life;
        _prot[i] = _rnd.nextDouble() * _tau;
        _pvr[i] = vr;
        return;
      }
    }
  }

  void _burst() {
    final RenderBox? rb =
        _boxKey.currentContext?.findRenderObject() as RenderBox?;
    final double width = rb?.hasSize == true ? rb!.size.width : 240.0;
    final double height = rb?.hasSize == true ? rb!.size.height : _viewHDp;
    final double ox = width * 0.5;
    final double oy = height - _bottomPadDp - _h * 0.7;

    for (int i = 0; i < 46; i++) {
      final double a = -math.pi / 2.0 + (_rnd.nextDouble() - 0.5) * 2.3;
      final double sp = 110.0 + _rnd.nextDouble() * 190.0;
      _spawn(
        _pRect,
        ox,
        oy,
        math.cos(a) * sp,
        math.sin(a) * sp,
        360.0,
        2.5 + _rnd.nextDouble() * 2.5,
        _confettiColors[i % _confettiColors.length],
        2.2,
        (_rnd.nextDouble() - 0.5) * 16.0,
      );
    }
    for (int i = 0; i < 8; i++) {
      final double a = _rnd.nextDouble() * _tau;
      final double sp = 60.0 + _rnd.nextDouble() * 120.0;
      _spawn(
        _pStar,
        ox,
        oy,
        math.cos(a) * sp,
        math.sin(a) * sp - 60.0,
        160.0,
        3.0 + _rnd.nextDouble() * 3.5,
        _rnd.nextBool() ? const Color(0xFFEE3124) : const Color(0xFFFF8FA3),
        1.4,
        (_rnd.nextDouble() - 0.5) * 10.0,
      );
    }
  }

  static double _tanh(double x) {
    if (x > 20.0) return 1.0;
    if (x < -20.0) return -1.0;
    final double e2x = math.exp(2.0 * x);
    return (e2x - 1.0) / (e2x + 1.0);
  }

  void _onTick(Duration elapsed) {
    final double nowS = elapsed.inMicroseconds / 1000000.0;
    final double dt =
        _lastNowS == 0.0 ? 0.016 : math.min(nowS - _lastNowS, 0.05);
    _lastNowS = nowS;

    SlimeMode mode = widget.controller.mode;
    double modeT = nowS - _modeStartS;
    if (mode == SlimeMode.error && modeT > 2.4) {
      widget.controller.forceResetModeToBase();
      mode = widget.controller.mode;
      _modeStartS = nowS;
      modeT = 0.0;
    }

    double tx = 0.0;
    double ty = 0.0;
    final bool useTarget = widget.controller.hasTarget &&
        (mode == SlimeMode.idle ||
            mode == SlimeMode.user ||
            (mode == SlimeMode.pass && _peekV > 0.1));

    if (useTarget) {
      final RenderBox? rb =
          _boxKey.currentContext?.findRenderObject() as RenderBox?;
      if (rb != null && rb.hasSize && rb.attached) {
        final Offset topLeft = rb.localToGlobal(Offset.zero);
        final double eyeSx = topLeft.dx + rb.size.width * 0.5;
        final double eyeSy =
            topLeft.dy + rb.size.height - _bottomPadDp + _eyeY;
        final Offset target = widget.controller.targetGlobal;
        tx = ((target.dx - eyeSx) / 100.0).clamp(-1.0, 1.0);
        ty = ((target.dy - eyeSy) / 120.0).clamp(-1.0, 1.0);
      }
    } else if (mode == SlimeMode.user) {
      tx = -0.55;
      ty = 0.85;
    } else if (mode == SlimeMode.pass) {
      ty = 0.3;
    } else if (mode == SlimeMode.success) {
      ty = -0.2;
    }

    final double kl = 1.0 - math.exp(-dt * 9.0);
    _lx += (tx - _lx) * kl;
    _ly += (ty - _ly) * kl;

    final double armT = mode == SlimeMode.pass ? 1.0 : 0.0;
    _arms +=
        (armT - _arms) * (1.0 - math.exp(-dt * (armT > _arms ? 13.0 : 8.0)));

    final double peekTarget =
        (widget.controller.peek && mode == SlimeMode.pass) ? 1.0 : 0.0;
    _peekV += (peekTarget - _peekV) * (1.0 - math.exp(-dt * 10.0));

    final bool typingUser = mode == SlimeMode.user &&
        (nowS - widget.controller.lastTypeTimeS < 0.95);
    // Saat fokus di Email, langsung masuk pose kepo penuh (0.88 -> 1.0 saat aktif mengetik)
    final double userPeekT =
        mode == SlimeMode.user ? (typingUser ? 1.0 : 0.88) : 0.0;
    _userPeek += (userPeekT - _userPeek) *
        (1.0 - math.exp(-dt * (mode == SlimeMode.user ? 10.0 : 6.0)));

    _moodErr +=
        ((mode == SlimeMode.error ? 1.0 : 0.0) - _moodErr) *
        (1.0 - math.exp(-dt * 5.0));
    _moodOk +=
        ((mode == SlimeMode.success ? 1.0 : 0.0) - _moodOk) *
        (1.0 - math.exp(-dt * 6.0));

    final double acc = -180.0 * _st - 14.0 * _sv;
    _sv += acc * dt;
    _st += _sv * dt;

    if (mode == SlimeMode.error) {
      final double dec = math.exp(-modeT * 2.4);
      _shakeX = math.sin(modeT * 34.0) * dec * 13.0;
      _tilt = math.sin(modeT * 34.0) * dec * 0.09;
    } else {
      final double k = math.max(0.0, 1.0 - dt * 10.0);
      _shakeX *= k;
      double tiltTarget = 0.0;
      if (_userPeek > 0.01) {
        // Gestur miring mengintip ("kepo"): miring jelas ~14-18 derajat mengikuti arah bacaan,
        // tetap punya kemiringan penasaran walau kursor berada di tengah layar + goyangan halus.
        final double gazeBias = _tanh(_lx * 2.2 - 0.35);
        final double minCock = gazeBias >= 0.0
            ? math.max(0.20, gazeBias * 0.30)
            : math.min(-0.22, gazeBias * 0.30);
        final double curiousSway = 0.03 * math.sin(nowS * 3.4);
        tiltTarget = _userPeek * (minCock + curiousSway);
      }
      _tilt += (tiltTarget - _tilt) * (1.0 - math.exp(-dt * 8.5));
    }

    _jumpY = 0.0;
    _jst = 0.0;
    if (mode == SlimeMode.success && modeT < 3.1) {
      const double per = 0.62;
      final double p = (modeT % per) / per;
      final double hj = 36.0 * math.exp(-modeT * 0.42);
      _jumpY = math.sin(math.pi * p) * hj;
      _jst = 0.12 * math.cos(math.pi * p) - 0.2 * math.exp(-p * per / 0.07);
    }

    if (nowS > _nextBlinkS) {
      _blinkStartS = nowS;
      _nextBlinkS = nowS + 2.6 + _rnd.nextDouble() * 2.6;
    }

    for (int i = 0; i < _maxP; i++) {
      if (_plife[i] <= 0.0) continue;
      _plife[i] -= dt;
      _px[i] += _pvx[i] * dt;
      _py[i] += _pvy[i] * dt;
      _pvy[i] += _pgrav[i] * dt;
      _prot[i] += _pvr[i] * dt;
      _pvx[i] *= (1.0 - dt * 0.4);
    }

    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerNotification);
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool animEnabled =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final double nowS = currentSeconds;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => widget.controller.poke(),
      child: SizedBox(
        key: _boxKey,
        width: double.infinity,
        height: _viewHDp,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _SlimePainter(
              nowS: nowS,
              animEnabled: animEnabled,
              mode: widget.controller.mode,
              lastTypeS: widget.controller.lastTypeTimeS,
              st: _st,
              sv: _sv,
              lx: _lx,
              ly: _ly,
              arms: _arms,
              peekV: _peekV,
              userPeek: _userPeek,
              moodErr: _moodErr,
              moodOk: _moodOk,
              shakeX: _shakeX,
              tilt: _tilt,
              jumpY: _jumpY,
              jst: _jst,
              blinkStartS: _blinkStartS,
              px: _px,
              py: _py,
              prot: _prot,
              psz: _psz,
              plife: _plife,
              pmax: _pmax,
              pcol: _pcol,
              ptype: _ptype,
            ),
          ),
        ),
      ),
    );
  }
}

class _SlimePainter extends CustomPainter {
  static const double _a = 60.0;
  static const double _b = 80.0;
  static const double _fb = 0.30;
  static const double _h = _b * (1.0 + _fb);
  static const double _eyeX = _a * 0.36;
  static const double _eyeY = -_h * 0.54;
  static const double _eyeR = 9.5;
  static const double _mouthY = -_h * 0.36;
  static const double _bottomPadDp = 16.0;
  static const int _n = 84;
  static const double _tau = math.pi * 2.0;

  static const List<Color> _baseCols = [
    Color(0xFFE8556B),
    Color(0xFFB72C47),
    Color(0xFF7C1630),
  ];
  static const List<Color> _errCols = [
    Color(0xFF8F3F52),
    Color(0xFF6B2437),
    Color(0xFF481424),
  ];
  static const List<Color> _okCols = [
    Color(0xFFF46C80),
    Color(0xFFD8283F),
    Color(0xFF9E1F3A),
  ];
  static const List<double> _stops = [0.0, 0.45, 1.0];
  static const Color _dark = Color(0xFF2B0E18);

  final double nowS;
  final bool animEnabled;
  final SlimeMode mode;
  final double lastTypeS;
  final double st;
  final double sv;
  final double lx;
  final double ly;
  final double arms;
  final double peekV;
  final double userPeek;
  final double moodErr;
  final double moodOk;
  final double shakeX;
  final double tilt;
  final double jumpY;
  final double jst;
  final double blinkStartS;

  final List<double> px;
  final List<double> py;
  final List<double> prot;
  final List<double> psz;
  final List<double> plife;
  final List<double> pmax;
  final List<Color> pcol;
  final List<int> ptype;

  const _SlimePainter({
    required this.nowS,
    required this.animEnabled,
    required this.mode,
    required this.lastTypeS,
    required this.st,
    required this.sv,
    required this.lx,
    required this.ly,
    required this.arms,
    required this.peekV,
    required this.userPeek,
    required this.moodErr,
    required this.moodOk,
    required this.shakeX,
    required this.tilt,
    required this.jumpY,
    required this.jst,
    required this.blinkStartS,
    required this.px,
    required this.py,
    required this.prot,
    required this.psz,
    required this.plife,
    required this.pmax,
    required this.pcol,
    required this.ptype,
  });

  static double _smooth(double k) => k * k * (3.0 - 2.0 * k);

  Color _bodyColor(int idx) {
    final Color c1 = Color.lerp(_baseCols[idx], _errCols[idx], moodErr)!;
    return Color.lerp(c1, _okCols[idx], moodOk)!;
  }

  Path _buildBody(double wob, double t) {
    final List<double> pts = List<double>.filled(_n * 2, 0.0);
    // Lengkungan badan bagian atas ("melongok kepo") condong ke arah teks yang diintip
    final double neckArchX = userPeek * (lx * 9.5 + tilt * 18.0);
    for (int i = 0; i < _n; i++) {
      final double th = i * _tau / _n;
      final double s = math.sin(th);
      final double c = math.cos(th);
      double x = _a * c;
      double y;
      if (s >= 0.0) {
        y = _b * s;
        x *= 1.0 - 0.06 * s * s;
        x += neckArchX * s * s;
      } else {
        y = _b * s * _fb;
        x *= 1.0 + 0.10 * (-s);
        y += wob * math.sin(c * 6.0 + t * 2.4) * (-s) * 1.6;
        x += wob * 0.6 * math.sin(s * 5.0 + t * 2.0);
      }
      pts[i * 2] = x;
      pts[i * 2 + 1] = -(y + _fb * _b);
    }

    final Path bodyPath = Path();
    bodyPath.moveTo(
      (pts[0] + pts[(_n - 1) * 2]) * 0.5,
      (pts[1] + pts[(_n - 1) * 2 + 1]) * 0.5,
    );
    for (int i = 0; i < _n; i++) {
      final int j = (i + 1) % _n;
      bodyPath.quadraticBezierTo(
        pts[i * 2],
        pts[i * 2 + 1],
        (pts[i * 2] + pts[j * 2]) * 0.5,
        (pts[i * 2 + 1] + pts[j * 2 + 1]) * 0.5,
      );
    }
    bodyPath.close();
    return bodyPath;
  }

  void _drawEye(
    Canvas c,
    double x,
    double y,
    int kind,
    double open,
    int side,
    Paint fillPaint,
    Paint strokePaint,
  ) {
    const double r = _eyeR;
    if (kind == 1) {
      // happy ^ (198deg, sweep 144deg)
      strokePaint
        ..color = _dark
        ..strokeWidth = 3.0;
      final Rect rect = Rect.fromLTRB(
        x - r * 0.85,
        y + r * 0.45 - r * 0.85,
        x + r * 0.85,
        y + r * 0.45 + r * 0.85,
      );
      c.drawArc(
        rect,
        198.0 * math.pi / 180.0,
        144.0 * math.pi / 180.0,
        false,
        strokePaint,
      );
      return;
    }
    if (kind == 2) {
      // > <
      strokePaint
        ..color = _dark
        ..strokeWidth = 3.0;
      final double dd = side < 0 ? 1.0 : -1.0;
      final Path p = Path()
        ..moveTo(x - dd * r * 0.8, y - r * 0.8)
        ..lineTo(x + dd * r * 0.7, y)
        ..lineTo(x - dd * r * 0.8, y + r * 0.8);
      c.drawPath(p, strokePaint);
      return;
    }

    final double lookBoostX = 4.0 + 4.2 * userPeek;
    final double lookBoostY = 3.2 + 3.6 * userPeek;
    final double ex = x + lx * lookBoostX;
    final double ey = y + ly * lookBoostY + userPeek * 2.2;

    // Saat mode kepo, satu mata sedikit membelalak penasaran & satu mata sedikit menyipit fokus
    final double curiousScale = userPeek > 0.01
        ? (side > 0 ? 1.0 + 0.14 * userPeek : 1.0 - 0.06 * userPeek)
        : 1.0;
    final double erx = r * curiousScale;
    fillPaint.color = _dark;
    final double ry = math.max(0.6, erx * 1.12 * open);
    c.drawOval(Rect.fromLTRB(ex - erx, ey - ry, ex + erx, ey + ry), fillPaint);

    if (open > 0.35) {
      fillPaint.color = const Color(0xF2FFFFFF);
      c.drawCircle(
        Offset(ex - erx * 0.32, ey - erx * 0.38),
        erx * 0.34,
        fillPaint,
      );
      c.drawCircle(
        Offset(ex + erx * 0.32, ey + erx * 0.28),
        erx * 0.16,
        fillPaint,
      );
    }

    // Alis penasaran ("kepo"): satu alis terangkat tinggi melengkung, satu alis miring mengamati
    if (userPeek > 0.05) {
      strokePaint
        ..color = _dark.withValues(alpha: (userPeek * 0.92).clamp(0.0, 1.0))
        ..strokeWidth = 2.4;
      final Path brow = Path();
      if (side > 0) {
        // Alis kanan terangkat tinggi penasaran
        final double by = ey - erx * 1.48 - 2.6 * userPeek;
        brow
          ..moveTo(ex - erx * 0.78, by + 2.2)
          ..quadraticBezierTo(ex, by - 4.2, ex + erx * 0.82, by + 1.0);
      } else {
        // Alis kiri sedikit turun fokus mengintip
        final double by = ey - erx * 1.25 - 0.6 * userPeek;
        brow
          ..moveTo(ex - erx * 0.78, by - 0.5)
          ..quadraticBezierTo(ex, by - 2.2, ex + erx * 0.78, by + 2.0);
      }
      c.drawPath(brow, strokePaint);
    }
  }

  void _drawMouth(
    Canvas c,
    double t,
    bool talking,
    Paint fillPaint,
    Paint strokePaint,
  ) {
    const double my = _mouthY;
    strokePaint
      ..color = _dark
      ..strokeWidth = 2.4;
    fillPaint.color = _dark;

    if (mode == SlimeMode.success) {
      final Rect mRect = const Rect.fromLTRB(-10.0, my - 14.0, 10.0, my + 6.0);
      final Path mPath = Path()
        ..arcTo(mRect, 0.0, math.pi, true)
        ..close();
      c.drawPath(mPath, fillPaint);
      c.save();
      c.clipPath(mPath);
      fillPaint.color = const Color(0xFFFF7C93);
      c.drawOval(
        const Rect.fromLTRB(-6.0, my + 1.0, 6.0, my + 11.0),
        fillPaint,
      );
      c.restore();
    } else if (mode == SlimeMode.error) {
      final Path mPath = Path()
        ..moveTo(-8.0, my + 2.0)
        ..quadraticBezierTo(-4.0, my - 5.0, 0.0, my + 1.0)
        ..quadraticBezierTo(4.0, my + 7.0, 8.0, my);
      c.drawPath(mPath, strokePaint);
    } else if (mode == SlimeMode.user) {
      final double mx = lx * 3.2 * userPeek;
      final double myShift = my + userPeek * 2.0;
      final double ry = 3.4 + (talking ? 2.0 * math.sin(t * 18.0).abs() : 0.6);
      final double rx = 3.8 + (talking ? 0.8 * math.cos(t * 18.0) : 0.2);
      c.drawOval(
        Rect.fromLTRB(mx - rx, myShift - ry, mx + rx, myShift + ry),
        fillPaint,
      );
    } else {
      c.drawArc(
        const Rect.fromLTRB(-6.0, my - 8.5, 6.0, my + 3.5),
        27.0 * math.pi / 180.0,
        126.0 * math.pi / 180.0,
        false,
        strokePaint,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final double t = nowS % 10000.0;
    final double cx = size.width * 0.5;
    final double baseY = size.height - _bottomPadDp;

    final double breath = animEnabled ? 0.022 * math.sin(t * 2.3) : 0.0;
    // Saat kepo: badan memanjang melongok (+0.075) dan condong maju mendekati kotak Email (+5.5 dp)
    final double stt = st + jst + breath + userPeek * 0.075;
    final double sx = 1.0 - stt * 0.55;
    final double sy = 1.0 + stt;
    final double leanX = mode == SlimeMode.error
        ? 0.0
        : (tilt * 26.0 + userPeek * lx * 16.0);
    final double leanDownY = userPeek * 5.5;

    final Paint fillPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;
    final Paint strokePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Bayangan lantai
    final double sa = 0.24 * (1.0 - (jumpY / 60.0).clamp(0.0, 0.8));
    fillPaint.color = const Color(0xFF5A0F23).withValues(alpha: sa);
    final double srx = _a * 0.92 * (1.0 - jumpY / 130.0);
    final double sry = 6.5 * (1.0 - jumpY / 150.0);
    final double shCx = cx + (shakeX * 0.6 + leanX * 0.55);
    canvas.drawOval(
      Rect.fromLTRB(
        shCx - srx,
        baseY + leanDownY + 3.0 - sry,
        shCx + srx,
        baseY + leanDownY + 3.0 + sry,
      ),
      fillPaint,
    );

    canvas.save();
    canvas.translate(cx + shakeX + leanX, baseY + leanDownY - jumpY);
    canvas.rotate(tilt);
    canvas.scale(sx, sy);

    // Badan jelly
    final Path bodyPath = _buildBody(
      1.2 + moodOk * 1.4 + sv.abs() * 0.25,
      t,
    );
    const Rect bodyGradRect = Rect.fromLTRB(-_a, -_h, _a, 0.0);

    final Paint bodyPaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: _baseCols,
        stops: _stops,
      ).createShader(bodyGradRect);
    canvas.drawPath(bodyPath, bodyPaint);

    if (moodErr > 0.01) {
      final Paint errPaint = Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _errCols
              .map((col) => col.withValues(alpha: moodErr.clamp(0.0, 1.0)))
              .toList(),
          stops: _stops,
        ).createShader(bodyGradRect);
      canvas.drawPath(bodyPath, errPaint);
    }

    if (moodOk > 0.01) {
      final Paint okPaint = Paint()
        ..isAntiAlias = true
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _okCols
              .map((col) => col.withValues(alpha: moodOk.clamp(0.0, 1.0)))
              .toList(),
          stops: _stops,
        ).createShader(bodyGradRect);
      canvas.drawPath(bodyPath, okPaint);
    }

    final Paint shadePaint = Paint()
      ..isAntiAlias = true
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00460514), Color(0x4D460514)],
      ).createShader(const Rect.fromLTRB(-_a, -_h * 0.4, _a, 0.0));
    canvas.drawPath(bodyPath, shadePaint);

    final Paint lightPaint = Paint()
      ..isAntiAlias = true
      ..shader = const RadialGradient(
        colors: [Color(0x38FFFFFF), Color(0x00FFFFFF)],
      ).createShader(
        Rect.fromCircle(
          center: const Offset(-_a * 0.3, -_h * 0.78),
          radius: _a,
        ),
      );
    canvas.drawPath(bodyPath, lightPaint);

    final Paint outlinePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0x61460616);
    canvas.drawPath(bodyPath, outlinePaint);

    // Kilau specular
    canvas.save();
    canvas.translate(-_a * 0.42, -_h * 0.80);
    canvas.rotate(-31.5 * math.pi / 180.0);
    fillPaint.color = const Color(0x75FFFFFF);
    canvas.drawOval(
      const Rect.fromLTRB(-_a * 0.2, -_h * 0.085, _a * 0.2, _h * 0.085),
      fillPaint,
    );
    canvas.restore();
    fillPaint.color = const Color(0xB3FFFFFF);
    canvas.drawCircle(const Offset(-_a * 0.16, -_h * 0.90), 2.8, fillPaint);

    // Pipi merona
    fillPaint.color = const Color(0xFFFF8CA5)
        .withValues(alpha: (0.42 + 0.28 * moodOk).clamp(0.0, 1.0));
    for (int s = -1; s <= 1; s += 2) {
      final double bxp = s * (_eyeX + _eyeR * 1.55);
      const double byp = _eyeY + _eyeR * 1.55;
      canvas.drawOval(
        Rect.fromLTRB(
          bxp - _eyeR,
          byp - _eyeR * 0.55,
          bxp + _eyeR,
          byp + _eyeR * 0.55,
        ),
        fillPaint,
      );
    }

    // Mata & mulut
    double open = 1.0;
    if (animEnabled) {
      final double bt = nowS - blinkStartS;
      if (bt >= 0.0 && bt < 0.16) {
        open = 1.0 - math.sin(bt / 0.16 * math.pi);
      }
    }
    final int kind =
        mode == SlimeMode.success ? 1 : (mode == SlimeMode.error ? 2 : 0);
    _drawEye(canvas, -_eyeX, _eyeY, kind, open, -1, fillPaint, strokePaint);
    _drawEye(canvas, _eyeX, _eyeY, kind, open, 1, fillPaint, strokePaint);
    _drawMouth(canvas, t, (nowS - lastTypeS) < 0.3, fillPaint, strokePaint);

    // Tangan
    final double e = _smooth(arms.clamp(0.0, 1.0));
    const double hr = _eyeR * 1.75;
    final Color armCol = _bodyColor(1);
    final Color handHi = _bodyColor(0);

    for (int s = -1; s <= 1; s += 2) {
      final double shx = s * _a * 0.78;
      const double shy = -_h * 0.30;
      final double rx = s * _a * 1.0 + math.sin(t * 2.0 + s) * 1.2;
      final double ry = -_h * 0.17 + math.sin(t * 2.4 + s) * 1.6;
      final double cx2 = s * _eyeX + s * 1.5;
      const double cy2 = _eyeY + 1.0;
      double hx = rx + (cx2 - rx) * e;
      double hy = ry + (cy2 - ry) * e;

      // Saat kepo di kolom Email (dan bukan sedang menutup mata di Password):
      // satu tangan naik menempel di dekat pipi/dagu ("hmm nulis siapa nih?"), tangan satunya menyeimbangkan badan!
      final double curiousHand = userPeek * (1.0 - e);
      if (curiousHand > 0.01) {
        final int chinSide = tilt >= 0.0 ? -1 : 1;
        if (s == chinSide) {
          final double chinX = s * (_a * 0.34) + lx * 3.0;
          final double chinY = _mouthY + 6.5;
          hx = hx + (chinX - hx) * curiousHand;
          hy = hy + (chinY - hy) * curiousHand;
        } else {
          final double balX = s * (_a * 1.08);
          final double balY = -_h * 0.26 - tilt.abs() * 18.0;
          hx = hx + (balX - hx) * curiousHand;
          hy = hy + (balY - hy) * curiousHand;
        }
      }
      if (s < 0) {
        hx -= peekV * hr * 1.6;
        hy += peekV * hr * 0.6;
      }

      final double rad = hr * 0.72 + (hr - hr * 0.72) * e;
      strokePaint
        ..color = armCol
        ..strokeWidth = rad * 1.05;
      final Path armPath = Path()
        ..moveTo(shx, shy)
        ..quadraticBezierTo(
          (shx + hx) * 0.5 + s * 6.0 * e,
          (shy + hy) * 0.5 + 4.0,
          hx,
          hy,
        );
      canvas.drawPath(armPath, strokePaint);

      fillPaint.color = armCol;
      canvas.drawCircle(Offset(hx, hy), rad, fillPaint);

      fillPaint.color = handHi.withValues(alpha: 150 / 255.0);
      canvas.drawCircle(
        Offset(hx - rad * 0.25, hy - rad * 0.3),
        rad * 0.62,
        fillPaint,
      );

      strokePaint
        ..color = const Color(0x61460616)
        ..strokeWidth = 1.3;
      canvas.drawCircle(Offset(hx, hy), rad, strokePaint);

      fillPaint.color = const Color(0x66FFFFFF);
      canvas.save();
      canvas.translate(hx - rad * 0.3, hy - rad * 0.4);
      canvas.rotate(-28.0 * math.pi / 180.0);
      canvas.drawOval(
        Rect.fromLTRB(
          -rad * 0.28,
          -rad * 0.17,
          rad * 0.28,
          rad * 0.17,
        ),
        fillPaint,
      );
      canvas.restore();
    }

    // Tetes keringat saat error
    if (moodErr > 0.15) {
      final double dy = (t * 26.0) % 34.0;
      const double sxp = _a * 0.66;
      final double syp = -_h * 0.78 + dy;
      fillPaint.color =
          const Color(0xFFBFD2F2).withValues(alpha: moodErr.clamp(0.0, 1.0));
      final Path sweatPath = Path()
        ..moveTo(sxp, syp - 9.0)
        ..quadraticBezierTo(sxp + 7.0, syp + 1.0, sxp, syp + 5.0)
        ..quadraticBezierTo(sxp - 7.0, syp + 1.0, sxp, syp - 9.0);
      canvas.drawPath(sweatPath, fillPaint);
    }

    canvas.restore();

    // Partikel confetti & bintang
    for (int i = 0; i < px.length; i++) {
      if (plife[i] <= 0.0) continue;
      final double alpha = math.min(1.0, (plife[i] / pmax[i]) * 3.0);
      fillPaint.color = pcol[i].withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(px[i], py[i]);
      canvas.rotate(prot[i]);
      final double s = psz[i];
      if (ptype[i] == 0) {
        canvas.drawRect(Rect.fromLTRB(-s, -s * 0.5, s, s * 0.5), fillPaint);
      } else {
        final Path starPath = Path()
          ..moveTo(0.0, -s * 1.6)
          ..quadraticBezierTo(0.0, 0.0, s * 1.6, 0.0)
          ..quadraticBezierTo(0.0, 0.0, 0.0, s * 1.6)
          ..quadraticBezierTo(0.0, 0.0, -s * 1.6, 0.0)
          ..quadraticBezierTo(0.0, 0.0, 0.0, -s * 1.6);
        canvas.drawPath(starPath, fillPaint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _SlimePainter oldDelegate) => true;
}
