/// On-device linear rational-expectations solver.
///
/// Solves models written in the canonical second-order form
///
///     A·E_t x_{t+1} + B·x_t + C·x_{t-1} + D·eps_t = 0
///
/// for the reduced form
///
///     x_t = P·x_{t-1} + Q·eps_t
///
/// using the Binder–Pesaran iteration on the quadratic matrix equation
/// `A P^2 + B P + C = 0`:
///
///     P_{n+1} = -(B + A·P_n)^{-1} · C ,   then   Q = -(A·P + B)^{-1} · D
///
/// This avoids a generalized Schur (QZ) decomposition entirely, so it runs in
/// a few hundred lines of dependency-free Dart. The algorithm and its output
/// were validated in Python against the canonical 3-equation New Keynesian
/// model (see mobile_app/README.md and the repo's scratch validation): a
/// contractionary monetary shock yields i↑, output-gap↓, inflation↓, decaying
/// at the shock's persistence, with spectral radius < 1.
library;

import 'linalg.dart';

class SolveResult {
  final Mat p; // policy matrix  x_t = P x_{t-1} + Q eps_t
  final Mat q; // shock-impact matrix
  final int iterations;
  final bool converged;
  final double spectralRadius;

  SolveResult(this.p, this.q, this.iterations, this.converged,
      this.spectralRadius);

  /// A solution is usable only if the iteration converged AND the implied
  /// dynamics are stable (Blanchard–Kahn: no explosive root).
  bool get stable => converged && spectralRadius < 1.0 + 1e-6;
}

/// Solve the quadratic matrix equation A P^2 + B P + C = 0 for the stable P.
Mat solveQme(Mat a, Mat b, Mat c,
    {int maxIter = 5000, double tol = 1e-12}) {
  final n = a.length;
  var p = zeros(n, n);
  for (var it = 0; it < maxIter; it++) {
    final m = matadd(b, matmul(a, p)); // B + A P
    final pn = scale(matmul(inverse(m), c), -1.0); // -(B+AP)^{-1} C
    var diff = 0.0;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final d = (pn[i][j] - p[i][j]).abs();
        if (d > diff) diff = d;
      }
    }
    p = pn;
    if (diff < tol) {
      return p;
    }
  }
  return p; // return best effort; caller checks convergence via residual
}

double _qmeResidual(Mat a, Mat b, Mat c, Mat p) {
  final r = matadd(matadd(matmul(a, matmul(p, p)), matmul(b, p)), c);
  var m = 0.0;
  for (final row in r) {
    for (final v in row) {
      if (v.abs() > m) m = v.abs();
    }
  }
  return m;
}

SolveResult solveModel(Mat a, Mat b, Mat c, Mat d) {
  final p = solveQme(a, b, c);
  final residual = _qmeResidual(a, b, c, p);
  final converged = residual < 1e-8;
  final q = scale(matmul(inverse(matadd(matmul(a, p), b)), d), -1.0);
  final rho = spectralRadius(p);
  return SolveResult(p, q, 0, converged, rho);
}
