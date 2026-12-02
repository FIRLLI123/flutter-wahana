import 'dart:math' as math;

/// Port 1:1 dari SpringValue.java:
/// Solusi analitik eksak pegas teredam (underdamped spring) per frame.
class SpringValue {
  double value;
  double velocity = 0.0;
  double target;
  double omega;
  double zeta;

  SpringValue({
    required double initialValue,
    required this.omega,
    required this.zeta,
  })  : value = initialValue,
        target = initialValue;

  void setParams(double newOmega, double newZeta) {
    omega = newOmega;
    zeta = newZeta;
  }

  void setTarget(double newTarget) {
    target = newTarget;
  }

  void snapTo(double targetValue) {
    value = targetValue;
    target = targetValue;
    velocity = 0.0;
  }

  bool get isSettled =>
      (value - target).abs() < 0.001 && velocity.abs() < 0.01;

  bool step(double dtSeconds) {
    final double dt = dtSeconds.clamp(0.0, 0.064);
    if (dt == 0.0) {
      return isSettled;
    }

    final double w = omega;
    final double z = zeta;
    final double x = value - target;
    final double wd = w * math.sqrt(math.max(1e-6, 1.0 - z * z));
    final double e = math.exp(-z * w * dt);
    final double b = (velocity + z * w * x) / wd;
    final double c = math.cos(wd * dt);
    final double n = math.sin(wd * dt);

    value = target + e * (x * c + b * n);
    velocity = e * ((b * wd - z * w * x) * c - (x * wd + z * w * b) * n);

    if (isSettled) {
      value = target;
      velocity = 0.0;
      return true;
    }
    return false;
  }
}
