/// Turn a solved model into the two things the UI plots: impulse responses and
/// baseline forecasts.
library;

import 'linalg.dart';
import 'model_def.dart';
import 're_solver.dart';

class ForecastSeries {
  final String varKey;
  final String label;
  final String sector;
  final List<double> values; // one point per horizon period
  ForecastSeries(this.varKey, this.label, this.sector, this.values);
}

class ForecastResult {
  final List<ForecastSeries> series;
  final int horizon;
  final bool stable;
  final bool converged;
  final double spectralRadius;
  final String? warning;

  ForecastResult({
    required this.series,
    required this.horizon,
    required this.stable,
    required this.converged,
    required this.spectralRadius,
    this.warning,
  });
}

class ForecastEngine {
  final ModelDef model;
  late final SolveResult _sol;
  late final Map<String, double> params;

  ForecastEngine(this.model, this.params) {
    final m = model.builder(params);
    _sol = solveModel(m.a, m.b, m.c, m.d);
  }

  bool get stable => _sol.stable;
  double get spectralRadius => _sol.spectralRadius;

  String? _warning() {
    if (!_sol.converged) {
      return 'The solver did not converge for this calibration — try values '
          'closer to the defaults.';
    }
    if (!_sol.stable) {
      return 'This calibration has an explosive root (spectral radius '
          '${_sol.spectralRadius.toStringAsFixed(2)} ≥ 1), so no stable '
          'forecast exists. Move the parameters back toward the defaults.';
    }
    // Honesty note: the on-device solver returns the stable (minimum-state-
    // variable) solution when one exists, but does not certify uniqueness.
    // Determinacy (e.g. the Taylor principle φπ > 1 in the NK model) is the
    // user's responsibility; we do not run a Blanchard–Kahn root count.
    return null;
  }

  /// Impulse response to a one-standard-deviation shock.
  ForecastResult impulseResponse(String shockKey, {int horizon = 16}) {
    final shockIdx = model.shocks.indexWhere((s) => s.key == shockKey);
    final eps = List<double>.filled(model.shocks.length, 0.0);
    if (shockIdx >= 0) eps[shockIdx] = 1.0;

    var x = matvec(_sol.q, eps); // impact period
    final paths = [x];
    for (var t = 0; t < horizon; t++) {
      x = matvec(_sol.p, x);
      paths.add(x);
    }
    return _assemble(paths, horizon);
  }

  /// Baseline forecast from a starting state, with no future shocks (the
  /// model's own mean-reversion). [initialState] maps variable keys to their
  /// current deviation from steady state.
  ForecastResult forecast(Map<String, double> initialState,
      {int horizon = 16}) {
    var x = List<double>.filled(model.variables.length, 0.0);
    initialState.forEach((k, v) {
      final idx = model.indexOfVar(k);
      if (idx >= 0) x[idx] = v;
    });
    final paths = [List<double>.from(x)];
    for (var t = 0; t < horizon; t++) {
      x = matvec(_sol.p, x);
      paths.add(List<double>.from(x));
    }
    return _assemble(paths, horizon);
  }

  ForecastResult _assemble(List<Vec> paths, int horizon) {
    final series = <ForecastSeries>[];
    for (var vi = 0; vi < model.variables.length; vi++) {
      final v = model.variables[vi];
      series.add(ForecastSeries(
        v.key,
        v.label,
        v.sector,
        [for (final p in paths) p[vi]],
      ));
    }
    return ForecastResult(
      series: series,
      horizon: horizon,
      stable: _sol.stable,
      converged: _sol.converged,
      spectralRadius: _sol.spectralRadius,
      warning: _warning(),
    );
  }
}
