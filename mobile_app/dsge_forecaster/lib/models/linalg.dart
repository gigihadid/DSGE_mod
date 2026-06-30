/// Minimal dense linear algebra on `List<List<double>>` matrices.
///
/// Deliberately dependency-free: the on-device DSGE solver only needs small
/// matrices (a handful of variables), so readable Gaussian elimination is more
/// than fast enough and keeps the app free of native numeric packages.
library;

typedef Mat = List<List<double>>;
typedef Vec = List<double>;

Mat zeros(int r, int c) =>
    List.generate(r, (_) => List<double>.filled(c, 0.0));

Mat identity(int n) {
  final m = zeros(n, n);
  for (var i = 0; i < n; i++) {
    m[i][i] = 1.0;
  }
  return m;
}

Mat clone(Mat a) => [for (final row in a) List<double>.from(row)];

Mat matmul(Mat a, Mat b) {
  final r = a.length, k = b.length, c = b[0].length;
  final out = zeros(r, c);
  for (var i = 0; i < r; i++) {
    final ai = a[i];
    final oi = out[i];
    for (var t = 0; t < k; t++) {
      final av = ai[t];
      if (av == 0.0) continue;
      final bt = b[t];
      for (var j = 0; j < c; j++) {
        oi[j] += av * bt[j];
      }
    }
  }
  return out;
}

Mat matadd(Mat a, Mat b) => [
      for (var i = 0; i < a.length; i++)
        [for (var j = 0; j < a[0].length; j++) a[i][j] + b[i][j]]
    ];

Mat matsub(Mat a, Mat b) => [
      for (var i = 0; i < a.length; i++)
        [for (var j = 0; j < a[0].length; j++) a[i][j] - b[i][j]]
    ];

Mat scale(Mat a, double s) => [
      for (final row in a) [for (final v in row) v * s]
    ];

Vec matvec(Mat a, Vec v) => [
      for (var i = 0; i < a.length; i++)
        () {
          var s = 0.0;
          for (var j = 0; j < v.length; j++) {
            s += a[i][j] * v[j];
          }
          return s;
        }()
    ];

/// Gauss–Jordan inverse with partial pivoting. Throws if [m] is singular.
Mat inverse(Mat m) {
  final n = m.length;
  // augment [m | I]
  final a = List.generate(n, (i) {
    final row = List<double>.filled(2 * n, 0.0);
    for (var j = 0; j < n; j++) {
      row[j] = m[i][j];
    }
    row[n + i] = 1.0;
    return row;
  });

  for (var col = 0; col < n; col++) {
    var piv = col;
    var best = a[col][col].abs();
    for (var r = col + 1; r < n; r++) {
      final v = a[r][col].abs();
      if (v > best) {
        best = v;
        piv = r;
      }
    }
    if (best < 1e-14) {
      throw StateError('singular matrix during inversion');
    }
    if (piv != col) {
      final tmp = a[col];
      a[col] = a[piv];
      a[piv] = tmp;
    }
    final pv = a[col][col];
    for (var j = 0; j < 2 * n; j++) {
      a[col][j] /= pv;
    }
    for (var r = 0; r < n; r++) {
      if (r == col) continue;
      final f = a[r][col];
      if (f == 0.0) continue;
      for (var j = 0; j < 2 * n; j++) {
        a[r][j] -= f * a[col][j];
      }
    }
  }
  return [for (var i = 0; i < n; i++) a[i].sublist(n)];
}

/// Power-iteration estimate of the dominant |eigenvalue| of [p].
/// Used to confirm the solved policy matrix is stable (spectral radius < 1).
double spectralRadius(Mat p, {int iters = 500}) {
  final n = p.length;
  var v = List<double>.filled(n, 1.0);
  var lambda = 0.0;
  for (var k = 0; k < iters; k++) {
    final w = matvec(p, v);
    var nv = 0.0;
    for (final x in w) {
      if (x.abs() > nv) nv = x.abs();
    }
    if (nv == 0.0) return 0.0;
    v = [for (final x in w) x / nv];
    lambda = nv;
  }
  return lambda;
}
