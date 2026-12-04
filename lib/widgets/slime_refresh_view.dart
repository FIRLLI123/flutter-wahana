import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../theme/wahana_colors.dart';

enum _SlimeRefreshPhase {
  idle,
  pulling,
  refreshing,
  done,
  retracting,
}

/// Callback refresh yang mengembalikan `true` bila sinkronisasi server berhasil,
/// atau `false` bila memakai fallback lokal / gagal koneksi.
typedef SlimeRefreshCallback = Future<bool> Function();

class _SlimePullBridge {
  bool Function() canAcceptPull = () => false;
  double Function() currentRawPull = () => 0.0;
  void Function(double deltaDown) onPullDown = (_) {};
  double Function(double deltaUp) onPushUp = (_) => 0.0;
}

/// Custom ScrollPhysics agar seluruh tab (termasuk tab pendek seperti Notifikasi)
/// selalu bisa ditarik ke bawah untuk memunculkan maskot Slime tanpa menggeser isi
/// secara liar ketika pengguna menarik turun lalu mendorong naik kembali.
class _SlimeRefreshScrollPhysics extends ScrollPhysics {
  final _SlimePullBridge bridge;

  const _SlimeRefreshScrollPhysics({
    required this.bridge,
    super.parent,
  });

  @override
  _SlimeRefreshScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _SlimeRefreshScrollPhysics(
      bridge: bridge,
      parent: buildParent(ancestor),
    );
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) => true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (!bridge.canAcceptPull()) {
      return super.applyPhysicsToUserOffset(position, offset);
    }

    // offset > 0 artinya jari menarik ke BAWAH (menuju bagian atas halaman)
    if (offset > 0.0) {
      if (position.pixels > 0.0) {
        if (offset <= position.pixels) {
          return super.applyPhysicsToUserOffset(position, offset);
        }
        final double toTop = position.pixels;
        final double extraDown = offset - toTop;
        bridge.onPullDown(extraDown);
        return toTop;
      }
      bridge.onPullDown(offset);
      return 0.0;
    }

    // offset < 0 artinya jari mendorong ke ATAS
    if (offset < 0.0 && bridge.currentRawPull() > 0.0) {
      final double upAmount = -offset;
      final double consumed = bridge.onPushUp(upAmount);
      final double leftover = upAmount - consumed;
      if (leftover <= 0.001) {
        return 0.0;
      }
      return super.applyPhysicsToUserOffset(position, -leftover);
    }

    return super.applyPhysicsToUserOffset(position, offset);
  }
}

/// Widget Pull-to-Refresh (Swipe Refresh) bergaya maskot Slime jelly maroon
/// selaras 1:1 dengan maskot pada halaman Login WAHANA POS.
class SlimeRefreshView extends StatefulWidget {
  final bool enabled;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry padding;
  final SlimeRefreshCallback onRefresh;
  final Widget child;

  const SlimeRefreshView({
    super.key,
    required this.onRefresh,
    required this.child,
    this.enabled = true,
    this.scrollController,
    this.padding = EdgeInsets.zero,
  });

  @override
  State<SlimeRefreshView> createState() => _SlimeRefreshViewState();
}

class _SlimeRefreshViewState extends State<SlimeRefreshView>
    with SingleTickerProviderStateMixin {
  static const double _triggerExtent = 80.0;
  static const double _holdExtent = 94.0;
  static const double _maxExtent = 132.0;
  static const int _maxParticles = 28;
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

  final _SlimePullBridge _bridge = _SlimePullBridge();
  final math.Random _rnd = math.Random();
  final Stopwatch _clock = Stopwatch();
  late final Ticker _ticker;

  _SlimeRefreshPhase _phase = _SlimeRefreshPhase.idle;
  int _activePointers = 0;

  double _rawPull = 0.0;
  double _displayExtent = 0.0;
  double _targetExtent = 0.0;
  bool _armedHapticFired = false;
  bool _lastRefreshSuccess = true;

  // Variabel fisika jelly Slime
  double _lastNowS = 0.0;
  double _phaseStartS = 0.0;
  double _st = 0.0;
  double _sv = 0.0;
  double _jumpY = 0.0;
  double _jst = 0.0;
  double _tilt = 0.0;
  double _shakeX = 0.0;
  double _armsUp = 0.0;
  double _moodOk = 0.0;
  double _moodErr = 0.0;
  double _nextBlinkS = 1.8;
  double _blinkStartS = -100.0;
  double _nextOrbitSparkleS = 0.0;

  // Partikel confetti & bintang mini
  final List<double> _px = List<double>.filled(_maxParticles, 0.0);
  final List<double> _py = List<double>.filled(_maxParticles, 0.0);
  final List<double> _pvx = List<double>.filled(_maxParticles, 0.0);
  final List<double> _pvy = List<double>.filled(_maxParticles, 0.0);
  final List<double> _prot = List<double>.filled(_maxParticles, 0.0);
  final List<double> _pvr = List<double>.filled(_maxParticles, 0.0);
  final List<double> _psz = List<double>.filled(_maxParticles, 0.0);
  final List<double> _plife = List<double>.filled(_maxParticles, 0.0);
  final List<double> _pmax = List<double>.filled(_maxParticles, 1.0);
  final List<double> _pgrav = List<double>.filled(_maxParticles, 0.0);
  final List<Color> _pcol =
      List<Color>.filled(_maxParticles, Colors.transparent);
  final List<int> _ptype = List<int>.filled(_maxParticles, 0);

  double get _nowSeconds => _clock.elapsedMicroseconds / 1000000.0;

  @override
  void initState() {
    super.initState();
    _bridge
      ..canAcceptPull = _canAcceptPull
      ..currentRawPull = (() => _rawPull)
      ..onPullDown = _handlePullDown
      ..onPushUp = _handlePushUp;

    _ticker = createTicker(_onTick);
  }

  bool _canAcceptPull() {
    if (!widget.enabled) return false;
    return _phase == _SlimeRefreshPhase.idle ||
        _phase == _SlimeRefreshPhase.pulling ||
        _phase == _SlimeRefreshPhase.retracting;
  }

  void _ensureTickerRunning() {
    if (!_clock.isRunning) {
      _clock.start();
    }
    if (!_ticker.isActive) {
      _lastNowS = 0.0;
      _ticker.start();
    }
  }

  void _stopTickerCleanly() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
    _clock.stop();
    _clock.reset();
    _lastNowS = 0.0;
  }

  static double _rubberBandExtent(double raw) {
    if (raw <= 0.0) return 0.0;
    return _maxExtent * (1.0 - math.exp(-raw / 120.0));
  }

  void _handlePullDown(double delta) {
    if (delta <= 0.0 || !_canAcceptPull()) return;

    if (_phase == _SlimeRefreshPhase.idle ||
        _phase == _SlimeRefreshPhase.retracting) {
      _phase = _SlimeRefreshPhase.pulling;
      _phaseStartS = _nowSeconds;
      _moodOk = 0.0;
      _moodErr = 0.0;
    }

    _rawPull = (_rawPull + delta).clamp(0.0, 520.0);
    _displayExtent = _rubberBandExtent(_rawPull);
    _targetExtent = _displayExtent;

    final bool nowArmed = _displayExtent >= _triggerExtent;
    if (nowArmed && !_armedHapticFired) {
      _armedHapticFired = true;
      _sv = (_sv - 3.2).clamp(-6.0, 6.0);
      HapticFeedback.selectionClick();
    } else if (!nowArmed && _armedHapticFired) {
      _armedHapticFired = false;
    }

    _ensureTickerRunning();
    if (mounted) setState(() {});
  }

  double _handlePushUp(double upAmount) {
    if (_rawPull <= 0.0 || upAmount <= 0.0) return 0.0;
    final double consumed = math.min(_rawPull, upAmount);
    _rawPull -= consumed;
    _displayExtent = _rubberBandExtent(_rawPull);
    _targetExtent = _displayExtent;

    if (_displayExtent < _triggerExtent) {
      _armedHapticFired = false;
    }
    if (_rawPull <= 0.01 && _phase == _SlimeRefreshPhase.pulling) {
      _rawPull = 0.0;
      _displayExtent = 0.0;
      _targetExtent = 0.0;
    }
    if (mounted) setState(() {});
    return consumed;
  }

  void _handleFingerReleased() {
    if (_phase != _SlimeRefreshPhase.pulling) return;

    if (_displayExtent >= _triggerExtent) {
      _startRefreshing();
    } else {
      _startRetracting();
    }
  }

  Future<void> _startRefreshing() async {
    _phase = _SlimeRefreshPhase.refreshing;
    _rawPull = 0.0;
    _targetExtent = _holdExtent;
    _armedHapticFired = false;
    _phaseStartS = _nowSeconds;
    _nextOrbitSparkleS = _phaseStartS + 0.12;
    _sv = -3.8;
    _ensureTickerRunning();
    HapticFeedback.lightImpact();
    if (mounted) setState(() {});

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Stopwatch minWatch = Stopwatch()..start();

    bool ok = true;
    try {
      ok = await widget.onRefresh();
    } catch (_) {
      ok = false;
    }

    if (!mounted) return;

    // Pastikan animasi lompat jelly Slime sempat terlihat manis minimal 650 ms
    final int minMs = disableAnimations ? 0 : 650;
    final int elapsedMs = minWatch.elapsedMilliseconds;
    if (elapsedMs < minMs) {
      await Future<void>.delayed(Duration(milliseconds: minMs - elapsedMs));
    }
    if (!mounted) return;

    _lastRefreshSuccess = ok;
    _phase = _SlimeRefreshPhase.done;
    _phaseStartS = _nowSeconds;
    if (ok) {
      _sv = -3.4;
      _spawnCelebrationBurst();
    } else {
      _sv = -4.2;
    }
    if (mounted) setState(() {});

    final int doneHoldMs = disableAnimations ? 0 : 380;
    if (doneHoldMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: doneHoldMs));
    }
    if (!mounted) return;

    _startRetracting();
  }

  void _startRetracting() {
    _phase = _SlimeRefreshPhase.retracting;
    _rawPull = 0.0;
    _targetExtent = 0.0;
    _armedHapticFired = false;
    _phaseStartS = _nowSeconds;

    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnimations || _displayExtent <= 0.5) {
      _resetToIdle();
      return;
    }
    _ensureTickerRunning();
    if (mounted) setState(() {});
  }

  void _resetToIdle() {
    _phase = _SlimeRefreshPhase.idle;
    _rawPull = 0.0;
    _displayExtent = 0.0;
    _targetExtent = 0.0;
    _armedHapticFired = false;
    _st = 0.0;
    _sv = 0.0;
    _jumpY = 0.0;
    _jst = 0.0;
    _tilt = 0.0;
    _shakeX = 0.0;
    _armsUp = 0.0;
    _moodOk = 0.0;
    _moodErr = 0.0;
    for (int i = 0; i < _maxParticles; i++) {
      _plife[i] = 0.0;
    }
    _stopTickerCleanly();
    if (mounted) setState(() {});
  }

  void _spawnParticle({
    required int type,
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double grav,
    required double size,
    required Color color,
    required double life,
    required double vr,
  }) {
    for (int i = 0; i < _maxParticles; i++) {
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

  void _spawnCelebrationBurst() {
    for (int i = 0; i < 14; i++) {
      final double a = -math.pi / 2.0 + (_rnd.nextDouble() - 0.5) * 2.4;
      final double sp = 65.0 + _rnd.nextDouble() * 105.0;
      _spawnParticle(
        type: i % 3 == 0 ? _pStar : _pRect,
        x: 0.0,
        y: -28.0,
        vx: math.cos(a) * sp,
        vy: math.sin(a) * sp,
        grav: 230.0,
        size: 1.9 + _rnd.nextDouble() * 1.8,
        color: _confettiColors[i % _confettiColors.length],
        life: 0.85,
        vr: (_rnd.nextDouble() - 0.5) * 14.0,
      );
    }
  }

  void _onTick(Duration elapsed) {
    final double nowS = elapsed.inMicroseconds / 1000000.0;
    final double dt =
        _lastNowS == 0.0 ? 0.016 : math.min(nowS - _lastNowS, 0.05);
    _lastNowS = nowS;

    // 1. Transisi tinggi panggung header
    if (_phase == _SlimeRefreshPhase.refreshing ||
        _phase == _SlimeRefreshPhase.done) {
      _displayExtent +=
          (_targetExtent - _displayExtent) * (1.0 - math.exp(-dt * 14.0));
    } else if (_phase == _SlimeRefreshPhase.retracting) {
      _displayExtent += (0.0 - _displayExtent) * (1.0 - math.exp(-dt * 15.0));
      if (_displayExtent < 0.8) {
        _resetToIdle();
        return;
      }
    } else if (_phase == _SlimeRefreshPhase.pulling &&
        _rawPull <= 0.01 &&
        _activePointers == 0) {
      _resetToIdle();
      return;
    }

    final double phaseT = nowS - _phaseStartS;
    final double pullRatio = (_displayExtent / _triggerExtent).clamp(0.0, 1.35);

    // 2. Pegas squash-and-stretch badan jelly
    final double acc = -190.0 * _st - 14.5 * _sv;
    _sv += acc * dt;
    _st += _sv * dt;

    // 3. Mood warna & ekspresi
    final double targetOk =
        (_phase == _SlimeRefreshPhase.done && _lastRefreshSuccess) ? 1.0 : 0.0;
    final double targetErr =
        (_phase == _SlimeRefreshPhase.done && !_lastRefreshSuccess) ? 1.0 : 0.0;
    _moodOk += (targetOk - _moodOk) * (1.0 - math.exp(-dt * 9.0));
    _moodErr += (targetErr - _moodErr) * (1.0 - math.exp(-dt * 9.0));

    // 4. Gerakan lompat gembira saat refreshing & goyang saat gagal jaringan
    _jumpY = 0.0;
    _jst = 0.0;
    if (_phase == _SlimeRefreshPhase.refreshing) {
      const double per = 0.54;
      final double p = (phaseT % per) / per;
      _jumpY = math.sin(math.pi * p) * 12.5;
      _jst = 0.14 * math.cos(math.pi * p) - 0.18 * math.exp(-p * per / 0.065);
      _tilt = 0.09 * math.sin(phaseT * _tau / (per * 2.0));
      _shakeX *= math.max(0.0, 1.0 - dt * 10.0);

      // Bintang kecil mengambang manis saat loading
      if (nowS >= _nextOrbitSparkleS) {
        _nextOrbitSparkleS = nowS + 0.22;
        final double side = _rnd.nextBool() ? 1.0 : -1.0;
        _spawnParticle(
          type: _pStar,
          x: side * (22.0 + _rnd.nextDouble() * 14.0),
          y: -18.0 - _rnd.nextDouble() * 18.0,
          vx: side * (8.0 + _rnd.nextDouble() * 14.0),
          vy: -26.0 - _rnd.nextDouble() * 20.0,
          grav: 18.0,
          size: 2.2 + _rnd.nextDouble() * 1.4,
          color: _rnd.nextBool()
              ? const Color(0xFFEE3124)
              : const Color(0xFFFF8FA3),
          life: 0.65,
          vr: (_rnd.nextDouble() - 0.5) * 6.0,
        );
      }
    } else if (_phase == _SlimeRefreshPhase.done && _lastRefreshSuccess) {
      final double p = (phaseT / 0.36).clamp(0.0, 1.0);
      _jumpY = math.sin(math.pi * p) * 10.0;
      _jst = 0.10 * math.cos(math.pi * p);
      _tilt *= math.max(0.0, 1.0 - dt * 10.0);
    } else if (_phase == _SlimeRefreshPhase.done && !_lastRefreshSuccess) {
      final double dec = math.exp(-phaseT * 3.0);
      _shakeX = math.sin(phaseT * 36.0) * dec * 7.5;
      _tilt = math.sin(phaseT * 36.0) * dec * 0.09;
    } else if (_phase == _SlimeRefreshPhase.pulling) {
      final double targetTilt = 0.10 * math.sin(pullRatio * math.pi);
      _tilt += (targetTilt - _tilt) * (1.0 - math.exp(-dt * 10.0));
      _shakeX *= math.max(0.0, 1.0 - dt * 10.0);
    } else {
      _tilt *= math.max(0.0, 1.0 - dt * 10.0);
      _shakeX *= math.max(0.0, 1.0 - dt * 10.0);
    }

    // 5. Angkatan tangan antusias
    double armTarget = 0.0;
    if (_phase == _SlimeRefreshPhase.pulling) {
      armTarget = ((pullRatio - 0.35) / 0.65).clamp(0.0, 1.0);
    } else if (_phase == _SlimeRefreshPhase.refreshing) {
      armTarget = 0.65 + 0.35 * math.sin(phaseT * 11.6).abs();
    } else if (_phase == _SlimeRefreshPhase.done && _lastRefreshSuccess) {
      armTarget = 1.0;
    }
    _armsUp += (armTarget - _armsUp) * (1.0 - math.exp(-dt * 12.0));

    // 6. Kedipan mata alami
    if (nowS > _nextBlinkS) {
      _blinkStartS = nowS;
      _nextBlinkS = nowS + 2.2 + _rnd.nextDouble() * 2.2;
    }

    // 7. Update partikel
    for (int i = 0; i < _maxParticles; i++) {
      if (_plife[i] <= 0.0) continue;
      _plife[i] -= dt;
      _px[i] += _pvx[i] * dt;
      _py[i] += _pvy[i] * dt;
      _pvy[i] += _pgrav[i] * dt;
      _prot[i] += _pvr[i] * dt;
    }

    if (mounted) setState(() {});
  }

  String _statusCaption() {
    switch (_phase) {
      case _SlimeRefreshPhase.pulling:
        return _displayExtent >= _triggerExtent
            ? 'Lepas untuk segarkan!'
            : 'Tarik untuk segarkan';
      case _SlimeRefreshPhase.refreshing:
        return 'Menyegarkan data…';
      case _SlimeRefreshPhase.done:
      case _SlimeRefreshPhase.retracting:
        return _lastRefreshSuccess
            ? 'Data berhasil diperbarui'
            : 'Mode offline • data tersimpan';
      case _SlimeRefreshPhase.idle:
        return '';
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool showStage = _displayExtent > 0.5;
    final double pullProgress =
        (_displayExtent / _triggerExtent).clamp(0.0, 1.25);
    final bool animEnabled =
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        _activePointers++;
      },
      onPointerUp: (_) {
        _activePointers = math.max(0, _activePointers - 1);
        if (_activePointers == 0) {
          _handleFingerReleased();
        }
      },
      onPointerCancel: (_) {
        _activePointers = math.max(0, _activePointers - 1);
        if (_activePointers == 0) {
          _handleFingerReleased();
        }
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (ScrollNotification notification) {
          if (notification.depth == 0 &&
              notification is ScrollEndNotification &&
              _activePointers == 0 &&
              _phase == _SlimeRefreshPhase.pulling) {
            _handleFingerReleased();
          }
          return false;
        },
        child: Column(
          children: [
            if (showStage)
              ClipRect(
                child: SizedBox(
                  width: double.infinity,
                  height: _displayExtent,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          WahanaColors.shadowDark.withValues(alpha: 0.22),
                          WahanaColors.bg,
                        ],
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: _SlimeRefreshPainter(
                                nowS: _nowSeconds,
                                animEnabled: animEnabled,
                                phase: _phase,
                                pullProgress: pullProgress,
                                st: _st,
                                sv: _sv,
                                jumpY: _jumpY,
                                jst: _jst,
                                tilt: _tilt,
                                shakeX: _shakeX,
                                armsUp: _armsUp,
                                moodOk: _moodOk,
                                moodErr: _moodErr,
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
                        if (_displayExtent >= 38.0)
                          Positioned(
                            bottom: 4.0,
                            child: Opacity(
                              opacity:
                                  ((_displayExtent - 38.0) / 24.0).clamp(0.0, 1.0),
                              child: Text(
                                _statusCaption(),
                                style: TextStyle(
                                  fontSize: 11.0,
                                  fontWeight: (_phase ==
                                                  _SlimeRefreshPhase.pulling &&
                                              _displayExtent >=
                                                  _triggerExtent) ||
                                          _phase == _SlimeRefreshPhase.done
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: (_phase == _SlimeRefreshPhase.pulling &&
                                              _displayExtent >=
                                                  _triggerExtent) ||
                                          (_phase == _SlimeRefreshPhase.done &&
                                              _lastRefreshSuccess)
                                      ? WahanaColors.maroon
                                      : WahanaColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: SingleChildScrollView(
                controller: widget.scrollController,
                physics: _SlimeRefreshScrollPhysics(
                  bridge: _bridge,
                  parent: const ClampingScrollPhysics(),
                ),
                padding: widget.padding,
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlimeRefreshPainter extends CustomPainter {
  // Ukuran asli SlimeView (discale proporsional agar pas di area header refresh)
  static const double _a = 60.0;
  static const double _b = 80.0;
  static const double _fb = 0.30;
  static const double _h = _b * (1.0 + _fb);
  static const double _eyeX = _a * 0.36;
  static const double _eyeY = -_h * 0.54;
  static const double _eyeR = 9.8;
  static const double _mouthY = -_h * 0.36;
  static const int _n = 72;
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
  final _SlimeRefreshPhase phase;
  final double pullProgress;
  final double st;
  final double sv;
  final double jumpY;
  final double jst;
  final double tilt;
  final double shakeX;
  final double armsUp;
  final double moodOk;
  final double moodErr;
  final double blinkStartS;

  final List<double> px;
  final List<double> py;
  final List<double> prot;
  final List<double> psz;
  final List<double> plife;
  final List<double> pmax;
  final List<Color> pcol;
  final List<int> ptype;

  const _SlimeRefreshPainter({
    required this.nowS,
    required this.animEnabled,
    required this.phase,
    required this.pullProgress,
    required this.st,
    required this.sv,
    required this.jumpY,
    required this.jst,
    required this.tilt,
    required this.shakeX,
    required this.armsUp,
    required this.moodOk,
    required this.moodErr,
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

  Color _bodyColor(int idx) {
    final Color c1 = Color.lerp(_baseCols[idx], _errCols[idx], moodErr)!;
    return Color.lerp(c1, _okCols[idx], moodOk)!;
  }

  Path _buildBody(double wob, double t) {
    final List<double> pts = List<double>.filled(_n * 2, 0.0);
    for (int i = 0; i < _n; i++) {
      final double th = i * _tau / _n;
      final double s = math.sin(th);
      final double c = math.cos(th);
      double x = _a * c;
      double y;
      if (s >= 0.0) {
        y = _b * s;
        x *= 1.0 - 0.06 * s * s;
      } else {
        y = _b * s * _fb;
        x *= 1.0 + 0.10 * (-s);
        y += wob * math.sin(c * 6.0 + t * 2.8) * (-s) * 1.7;
        x += wob * 0.6 * math.sin(s * 5.0 + t * 2.3);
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
    double ly,
    Paint fillPaint,
    Paint strokePaint,
  ) {
    const double r = _eyeR;
    if (kind == 1) {
      // Mata bahagia ^ ^
      strokePaint
        ..color = _dark
        ..strokeWidth = 3.4;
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
      // Mata > < saat offline
      strokePaint
        ..color = _dark
        ..strokeWidth = 3.4;
      final double dd = side < 0 ? 1.0 : -1.0;
      final Path p = Path()
        ..moveTo(x - dd * r * 0.8, y - r * 0.8)
        ..lineTo(x + dd * r * 0.7, y)
        ..lineTo(x - dd * r * 0.8, y + r * 0.8);
      c.drawPath(p, strokePaint);
      return;
    }

    final double ey = y + ly * 3.8;
    fillPaint.color = _dark;
    final double ry = math.max(0.8, r * 1.14 * open);
    c.drawOval(Rect.fromLTRB(x - r, ey - ry, x + r, ey + ry), fillPaint);

    if (open > 0.35) {
      fillPaint.color = const Color(0xF2FFFFFF);
      c.drawCircle(
        Offset(x - r * 0.32, ey - r * 0.38),
        r * 0.35,
        fillPaint,
      );
      c.drawCircle(
        Offset(x + r * 0.32, ey + r * 0.28),
        r * 0.17,
        fillPaint,
      );
    }
  }

  void _drawMouth(
    Canvas c,
    int kind,
    bool excitedPull,
    Paint fillPaint,
    Paint strokePaint,
  ) {
    const double my = _mouthY;
    strokePaint
      ..color = _dark
      ..strokeWidth = 2.8;
    fillPaint.color = _dark;

    if (kind == 1) {
      // Senyum lebar bahagia + lidah pink
      const Rect mRect = Rect.fromLTRB(-10.5, my - 14.0, 10.5, my + 6.5);
      final Path mPath = Path()
        ..arcTo(mRect, 0.0, math.pi, true)
        ..close();
      c.drawPath(mPath, fillPaint);
      c.save();
      c.clipPath(mPath);
      fillPaint.color = const Color(0xFFFF7C93);
      c.drawOval(
        const Rect.fromLTRB(-6.5, my + 1.0, 6.5, my + 11.0),
        fillPaint,
      );
      c.restore();
    } else if (kind == 2) {
      final Path mPath = Path()
        ..moveTo(-8.0, my + 2.0)
        ..quadraticBezierTo(-4.0, my - 5.0, 0.0, my + 1.0)
        ..quadraticBezierTo(4.0, my + 7.0, 8.0, my);
      c.drawPath(mPath, strokePaint);
    } else if (excitedPull) {
      // Mulut bulat antusias 'o' saat ditarik penuh / melompat
      c.drawOval(
        const Rect.fromLTRB(-4.6, my - 4.4, 4.6, my + 4.4),
        fillPaint,
      );
    } else {
      c.drawArc(
        const Rect.fromLTRB(-6.5, my - 8.5, 6.5, my + 3.5),
        27.0 * math.pi / 180.0,
        126.0 * math.pi / 180.0,
        false,
        strokePaint,
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 4) return;

    final double t = nowS % 10000.0;
    final double cx = size.width * 0.5;
    final double captionReserve = size.height >= 38.0 ? 22.0 : 6.0;
    final double baseY = size.height - captionReserve;

    // Skala muncul mulus mengikuti jarak tarikan jari
    final double emergeScale = phase == _SlimeRefreshPhase.pulling
        ? (0.24 + 0.23 * pullProgress.clamp(0.0, 1.08))
        : (0.47 * (size.height / 94.0).clamp(0.35, 1.04));

    // Efek tarik cairan jelly saat ditarik turun
    final double pullStretch = phase == _SlimeRefreshPhase.pulling
        ? ((pullProgress - 0.45) * 0.16).clamp(-0.08, 0.16)
        : 0.0;
    final double breath = animEnabled ? 0.025 * math.sin(t * 2.6) : 0.0;
    final double stt = st + jst + breath + pullStretch;
    final double sx = 1.0 - stt * 0.52;
    final double sy = 1.0 + stt;

    final Paint fillPaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.fill;
    final Paint strokePaint = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Tetesan penghubung jelly di plafon atas saat awal ditarik
    if (phase == _SlimeRefreshPhase.pulling && pullProgress < 0.92) {
      final double tetherAlpha =
          ((1.0 - pullProgress / 0.92) * 0.55).clamp(0.0, 0.55);
      fillPaint.color = const Color(0xFFB72C47).withValues(alpha: tetherAlpha);
      final double dripW = 14.0 * (1.0 - pullProgress * 0.72);
      final double dripH = (size.height * 0.24).clamp(0.0, 16.0);
      final Path drip = Path()
        ..moveTo(cx - dripW, 0.0)
        ..quadraticBezierTo(cx, dripH * 1.5, cx + dripW, 0.0)
        ..close();
      canvas.drawPath(drip, fillPaint);
    }

    // Bayangan lantai di bawah Slime
    final double sa = 0.22 * (1.0 - (jumpY / 35.0).clamp(0.0, 0.75));
    fillPaint.color = const Color(0xFF5A0F23).withValues(alpha: sa);
    final double srx =
        _a * emergeScale * 0.92 * (1.0 - (jumpY / 80.0).clamp(0.0, 0.4));
    final double sry = 3.2 * (1.0 - (jumpY / 90.0).clamp(0.0, 0.4));
    canvas.drawOval(
      Rect.fromLTRB(
        cx + shakeX * 0.5 - srx,
        baseY + 1.5 - sry,
        cx + shakeX * 0.5 + srx,
        baseY + 1.5 + sry,
      ),
      fillPaint,
    );

    canvas.save();
    canvas.translate(cx + shakeX, baseY - jumpY);
    canvas.rotate(tilt);
    canvas.scale(emergeScale * sx, emergeScale * sy);

    // Badan jelly maroon 72-titik
    final Path bodyPath = _buildBody(
      1.3 +
          (phase == _SlimeRefreshPhase.refreshing ? 1.8 : 0.0) +
          sv.abs() * 0.28,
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
      ..strokeWidth = 2.2
      ..color = const Color(0x61460616);
    canvas.drawPath(bodyPath, outlinePaint);

    // Kilau specular kaca jelly
    canvas.save();
    canvas.translate(-_a * 0.42, -_h * 0.80);
    canvas.rotate(-31.5 * math.pi / 180.0);
    fillPaint.color = const Color(0x78FFFFFF);
    canvas.drawOval(
      const Rect.fromLTRB(-_a * 0.2, -_h * 0.085, _a * 0.2, _h * 0.085),
      fillPaint,
    );
    canvas.restore();
    fillPaint.color = const Color(0xB3FFFFFF);
    canvas.drawCircle(const Offset(-_a * 0.16, -_h * 0.90), 3.1, fillPaint);

    // Pipi merona
    final double blushBoost =
        (pullProgress >= 1.0 || phase == _SlimeRefreshPhase.refreshing)
            ? 0.18
            : 0.0;
    fillPaint.color = const Color(0xFFFF8CA5)
        .withValues(alpha: (0.44 + blushBoost + 0.25 * moodOk).clamp(0.0, 1.0));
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

    // Mata & mulut ekspresif
    double open = 1.0;
    if (animEnabled) {
      final double bt = nowS - blinkStartS;
      if (bt >= 0.0 && bt < 0.15) {
        open = 1.0 - math.sin(bt / 0.15 * math.pi);
      }
    }
    final int kind = moodOk > 0.45 ? 1 : (moodErr > 0.45 ? 2 : 0);
    final double ly = phase == _SlimeRefreshPhase.pulling
        ? (-0.45 + 0.75 * pullProgress.clamp(0.0, 1.0))
        : -0.18;
    _drawEye(canvas, -_eyeX, _eyeY, kind, open, -1, ly, fillPaint, strokePaint);
    _drawEye(canvas, _eyeX, _eyeY, kind, open, 1, ly, fillPaint, strokePaint);

    final bool excitedMouth =
        (phase == _SlimeRefreshPhase.pulling && pullProgress >= 0.85) ||
            (phase == _SlimeRefreshPhase.refreshing && jumpY > 5.0);
    _drawMouth(canvas, kind, excitedMouth, fillPaint, strokePaint);

    // Tangan kecil melambai gembira
    const double hr = _eyeR * 1.26;
    final Color armCol = _bodyColor(1);
    final Color handHi = _bodyColor(0);

    for (int s = -1; s <= 1; s += 2) {
      final double shx = s * _a * 0.78;
      const double shy = -_h * 0.30;
      final double restX = s * _a * 1.02 + math.sin(t * 2.2 + s) * 1.4;
      final double restY = -_h * 0.18 + math.sin(t * 2.6 + s) * 1.6;
      final double cheerX = s * _a * 1.14;
      final double cheerY = -_h * 0.64;

      final double hx = restX + (cheerX - restX) * armsUp;
      final double hy = restY + (cheerY - restY) * armsUp;

      strokePaint
        ..color = armCol
        ..strokeWidth = hr * 1.05;
      final Path armPath = Path()
        ..moveTo(shx, shy)
        ..quadraticBezierTo(
          (shx + hx) * 0.5 + s * 4.0,
          (shy + hy) * 0.5 + 3.0,
          hx,
          hy,
        );
      canvas.drawPath(armPath, strokePaint);

      fillPaint.color = armCol;
      canvas.drawCircle(Offset(hx, hy), hr, fillPaint);

      fillPaint.color = handHi.withValues(alpha: 0.6);
      canvas.drawCircle(
        Offset(hx - hr * 0.25, hy - hr * 0.3),
        hr * 0.60,
        fillPaint,
      );

      strokePaint
        ..color = const Color(0x61460616)
        ..strokeWidth = 1.8;
      canvas.drawCircle(Offset(hx, hy), hr, strokePaint);
    }

    // Keringat kecil bila gagal koneksi (offline)
    if (moodErr > 0.2) {
      final double dy = (t * 26.0) % 30.0;
      const double sxp = _a * 0.68;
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

    // Partikel confetti & bintang mini (koordinat relatif terhadap cx, baseY)
    for (int i = 0; i < px.length; i++) {
      if (plife[i] <= 0.0) continue;
      final double alpha = math.min(1.0, (plife[i] / pmax[i]) * 2.6);
      fillPaint.color = pcol[i].withValues(alpha: alpha.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(cx + px[i], baseY + py[i]);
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
  bool shouldRepaint(covariant _SlimeRefreshPainter oldDelegate) => true;
}
